/// 零外部套件 .xlsx（OOXML / ZIP）解析器，供命盤名單批次匯入使用。
/// 支援標準未加密 .xlsx（Method 0 Stored / Method 8 Deflate）、多工作表、SharedStrings、
/// 內聯字串與 1900／1904 Excel 日期時間序號換算。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class XlsxSheet {
  const XlsxSheet({required this.name, required this.rows});
  final String name;

  /// 每列為 (1-based Excel 列號, 儲存格文字陣列)
  final List<({int line, List<String> cells})> rows;
}

class XlsxWorkbook {
  const XlsxWorkbook({required this.sheets, required this.date1904});
  final List<XlsxSheet> sheets;
  final bool date1904;
}

class XlsxReader {
  static const maxArchiveBytes = 10 * 1024 * 1024;
  static const maxEntryBytes = 20 * 1024 * 1024;
  static const maxRows = 1005;

  static XlsxWorkbook parse(Uint8List bytes) {
    if (bytes.length > maxArchiveBytes) {
      throw const FormatException('.xlsx 檔案超過 10 MB 上限');
    }
    if (bytes.length < 22 ||
        bytes[0] != 0x50 ||
        bytes[1] != 0x4b ||
        (bytes[2] != 0x03 && bytes[2] != 0x05)) {
      throw const FormatException('不是有效的 .xlsx 檔案（若為舊版 .xls 請先另存為 .xlsx 或 UTF-8 CSV）');
    }
    final entries = _unzip(bytes);
    final wbBytes = entries['xl/workbook.xml'];
    if (wbBytes == null) {
      throw const FormatException('找不到工作簿內容（xl/workbook.xml），檔案可能已損毀或受密碼保護');
    }
    final wbXml = utf8.decode(wbBytes, allowMalformed: true);
    final date1904 =
        RegExp(r'<[^>]*workbookPr\b[^>]*date1904\s*=\s*"(1|true)"', caseSensitive: false)
            .hasMatch(wbXml);

    final relsMap = <String, String>{};
    final relsBytes = entries['xl/_rels/workbook.xml.rels'];
    if (relsBytes != null) {
      final relsXml = utf8.decode(relsBytes, allowMalformed: true);
      for (final m in RegExp(r'<[^>]*Relationship\b([^>]*)/?>', caseSensitive: false)
          .allMatches(relsXml)) {
        final attrs = m.group(1)!;
        final id = _attr(attrs, 'Id');
        final target = _attr(attrs, 'Target');
        if (id != null && target != null) {
          var path = target.replaceAll('\\', '/');
          if (path.startsWith('/')) {
            path = path.substring(1);
          } else if (!path.startsWith('xl/')) {
            path = 'xl/$path';
          }
          relsMap[id] = _normalizePath(path);
        }
      }
    }

    final sharedStrings = <String>[];
    final ssBytes = entries['xl/sharedStrings.xml'];
    if (ssBytes != null) {
      final ssXml = utf8.decode(ssBytes, allowMalformed: true);
      for (final m in RegExp(r'<si\b[^>]*>([\s\S]*?)</si>').allMatches(ssXml)) {
        final buf = StringBuffer();
        for (final tm in RegExp(r'<t\b[^>]*>([\s\S]*?)</t>').allMatches(m.group(1)!)) {
          buf.write(_unescapeXml(tm.group(1)!));
        }
        sharedStrings.add(buf.toString());
      }
    }

    final cellFormats = _parseStyles(entries['xl/styles.xml']);
    final sheets = <XlsxSheet>[];
    var fallbackIdx = 1;
    for (final m in RegExp(r'<[^>]*sheet\b([^>]*)/?>', caseSensitive: false)
        .allMatches(wbXml)) {
      final attrs = m.group(1)!;
      final name = _attr(attrs, 'name');
      if (name == null) continue;
      final rId = _attr(attrs, 'r:id') ?? _attr(attrs, 'id');
      final targetPath = (rId != null ? relsMap[rId] : null) ??
          'xl/worksheets/sheet$fallbackIdx.xml';
      fallbackIdx++;
      final sheetBytes = entries[targetPath];
      if (sheetBytes == null) continue;
      final sheetXml = utf8.decode(sheetBytes, allowMalformed: true);
      final rows = _parseSheet(sheetXml, sharedStrings, cellFormats, date1904);
      sheets.add(XlsxSheet(name: _unescapeXml(name), rows: rows));
    }
    if (sheets.isEmpty) {
      throw const FormatException('.xlsx 內沒有可讀取的工作表');
    }
    return XlsxWorkbook(sheets: sheets, date1904: date1904);
  }

  static String formatExcelDate(double serial, {bool date1904 = false}) {
    final days = serial.floor();
    final base = date1904
        ? DateTime.utc(1904, 1, 1)
        : (days >= 60 ? DateTime.utc(1899, 12, 30) : DateTime.utc(1899, 12, 31));
    final d = base.add(Duration(days: days));
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String formatExcelTime(double serial) {
    final frac = serial - serial.floor();
    final totalMinutes = (frac * 1440).round() % 1440;
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  static String formatExcelDateTime(double serial, {bool date1904 = false}) {
    final frac = serial - serial.floor();
    var totalMinutes = (frac * 1440).round();
    var dayAdjust = 0;
    if (totalMinutes >= 1440) {
      dayAdjust = 1;
      totalMinutes -= 1440;
    }
    final date = formatExcelDate(serial.floor() + dayAdjust.toDouble(),
        date1904: date1904);
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return '$date ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  /// 回傳每個 cellXfs 索引的格式種類：'date' | 'time' | 'datetime' | ''
  static List<String> _parseStyles(Uint8List? styleBytes) {
    if (styleBytes == null) return const [];
    final xml = utf8.decode(styleBytes, allowMalformed: true);
    final customFmts = <int, String>{};
    for (final m in RegExp(r'<numFmt\b([^>]*)/?>').allMatches(xml)) {
      final attrs = m.group(1)!;
      final id = int.tryParse(_attr(attrs, 'numFmtId') ?? '');
      final code = _attr(attrs, 'formatCode');
      if (id != null && code != null) customFmts[id] = _unescapeXml(code);
    }
    final xfsMatch = RegExp(r'<cellXfs\b[^>]*>([\s\S]*?)</cellXfs>').firstMatch(xml);
    if (xfsMatch == null) return const [];
    final out = <String>[];
    for (final m in RegExp(r'<xf\b([^>]*)(?:/>|>[\s\S]*?</xf>)')
        .allMatches(xfsMatch.group(1)!)) {
      final id = int.tryParse(_attr(m.group(1)!, 'numFmtId') ?? '') ?? 0;
      out.add(_classifyNumFmt(id, customFmts[id]));
    }
    return out;
  }

  static String _classifyNumFmt(int id, String? code) {
    if (code != null && code.isNotEmpty) {
      final cleaned = code
          .replaceAll(RegExp(r'"[^"]*"'), '')
          .replaceAll(RegExp(r'\[[^\]]*\]'), '')
          .replaceAll(RegExp(r'\\.'), '')
          .toLowerCase();
      final hasDate = cleaned.contains('y') || cleaned.contains('d');
      final hasTime = cleaned.contains('h') || cleaned.contains('s');
      if (hasDate && hasTime) return 'datetime';
      if (hasDate) return 'date';
      if (hasTime) return 'time';
    }
    if ((id >= 14 && id <= 17) || (id >= 27 && id <= 36) || (id >= 50 && id <= 58)) {
      return 'date';
    }
    if ((id >= 18 && id <= 21) || (id >= 45 && id <= 47)) return 'time';
    if (id == 22) return 'datetime';
    return '';
  }

  static List<({int line, List<String> cells})> _parseSheet(
    String xml,
    List<String> sharedStrings,
    List<String> cellFormats,
    bool date1904,
  ) {
    final rows = <({int line, List<String> cells})>[];
    var fallbackRow = 0;
    for (final rm in RegExp(r'<row\b([^>]*)>([\s\S]*?)</row>').allMatches(xml)) {
      fallbackRow++;
      final rowNum = int.tryParse(_attr(rm.group(1)!, 'r') ?? '') ?? fallbackRow;
      final rowBody = rm.group(2)!;
      final cells = <String>[];
      var nextCol = 0;
      for (final cm in RegExp(r'<c\b([^>]*)(?:/>|>([\s\S]*?)</c>)')
          .allMatches(rowBody)) {
        final attrs = cm.group(1)!;
        final body = cm.group(2) ?? '';
        final ref = _attr(attrs, 'r');
        final col = ref != null ? _colIndex(ref) : nextCol;
        nextCol = col + 1;
        while (cells.length <= col) {
          cells.add('');
        }
        final type = _attr(attrs, 't') ?? '';
        final styleIdx = int.tryParse(_attr(attrs, 's') ?? '');
        String val = '';
        if (type == 'inlineStr') {
          final buf = StringBuffer();
          for (final tm in RegExp(r'<t\b[^>]*>([\s\S]*?)</t>').allMatches(body)) {
            buf.write(_unescapeXml(tm.group(1)!));
          }
          val = buf.toString();
        } else {
          final vm = RegExp(r'<v\b[^>]*>([\s\S]*?)</v>').firstMatch(body);
          final raw = vm == null ? '' : _unescapeXml(vm.group(1)!);
          if (type == 's') {
            final idx = int.tryParse(raw);
            val = (idx != null && idx >= 0 && idx < sharedStrings.length)
                ? sharedStrings[idx]
                : '';
          } else if (type == 'b') {
            val = raw == '1' ? '是' : '否';
          } else if (type == 'str' || type == 'e') {
            val = raw;
          } else if (raw.isNotEmpty) {
            final numVal = double.tryParse(raw);
            final kind = (styleIdx != null &&
                    styleIdx >= 0 &&
                    styleIdx < cellFormats.length)
                ? cellFormats[styleIdx]
                : '';
            if (numVal != null && kind == 'date' && numVal >= 1) {
              val = formatExcelDate(numVal, date1904: date1904);
            } else if (numVal != null && kind == 'time' && numVal >= 0) {
              val = formatExcelTime(numVal);
            } else if (numVal != null && kind == 'datetime' && numVal >= 1) {
              val = formatExcelDateTime(numVal, date1904: date1904);
            } else {
              val = raw;
            }
          }
        }
        cells[col] = val;
      }
      while (cells.isNotEmpty && cells.last.isEmpty) {
        cells.removeLast();
      }
      if (cells.any((c) => c.trim().isNotEmpty)) {
        rows.add((line: rowNum, cells: cells));
        if (rows.length > maxRows) {
          throw const FormatException('工作表超過每次最多 1000 筆匯入上限');
        }
      }
    }
    return rows;
  }

  static int _colIndex(String ref) {
    var col = 0;
    for (var i = 0; i < ref.length; i++) {
      final code = ref.codeUnitAt(i);
      if (code >= 65 && code <= 90) {
        col = col * 26 + (code - 64);
      } else if (code >= 97 && code <= 122) {
        col = col * 26 + (code - 96);
      } else {
        break;
      }
    }
    return col > 0 ? col - 1 : 0;
  }

  static String? _attr(String attrs, String name) {
    final m = RegExp('(?:^|\\s)$name\\s*=\\s*"([^"]*)"').firstMatch(attrs);
    return m?.group(1);
  }

  static String _unescapeXml(String s) => s
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'),
          (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
      .replaceAllMapped(RegExp(r'&#(\d+);'),
          (m) => String.fromCharCode(int.parse(m.group(1)!)))
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');

  static String _normalizePath(String p) {
    final out = <String>[];
    for (final seg in p.split('/')) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..' && out.isNotEmpty) {
        out.removeLast();
      } else {
        out.add(seg);
      }
    }
    return out.join('/');
  }

  static Map<String, Uint8List> _unzip(Uint8List bytes) {
    final bd = ByteData.sublistView(bytes);
    // 找 End of Central Directory (0x06054b50)
    var eocd = -1;
    final minOff = bytes.length > 65557 ? bytes.length - 65557 : 0;
    for (var i = bytes.length - 22; i >= minOff; i--) {
      if (bd.getUint32(i, Endian.little) == 0x06054b50) {
        eocd = i;
        break;
      }
    }
    if (eocd < 0) throw const FormatException('.xlsx 壓縮結構不完整或檔案已損毀');
    final cdSize = bd.getUint32(eocd + 12, Endian.little);
    final cdOffset = bd.getUint32(eocd + 16, Endian.little);
    if (cdOffset + cdSize > bytes.length) {
      throw const FormatException('.xlsx 目錄區段損毀');
    }
    final files = <String, Uint8List>{};
    var pos = cdOffset;
    final end = cdOffset + cdSize;
    while (pos + 46 <= end) {
      if (bd.getUint32(pos, Endian.little) != 0x02014b50) break;
      final flags = bd.getUint16(pos + 8, Endian.little);
      final method = bd.getUint16(pos + 10, Endian.little);
      final compSize = bd.getUint32(pos + 20, Endian.little);
      final uncompSize = bd.getUint32(pos + 24, Endian.little);
      final nameLen = bd.getUint16(pos + 28, Endian.little);
      final extraLen = bd.getUint16(pos + 30, Endian.little);
      final commentLen = bd.getUint16(pos + 32, Endian.little);
      final localOff = bd.getUint32(pos + 42, Endian.little);
      if ((flags & 1) != 0) {
        throw const FormatException('不支援已加密或受密碼保護的 .xlsx 檔案');
      }
      final name = utf8.decode(
          Uint8List.sublistView(bytes, pos + 46, pos + 46 + nameLen),
          allowMalformed: true);
      pos += 46 + nameLen + extraLen + commentLen;
      if (name.endsWith('/')) continue;
      if (uncompSize > maxEntryBytes || compSize > maxArchiveBytes) {
        throw const FormatException('.xlsx 內容過大，超出安全限制');
      }
      if (localOff + 30 > bytes.length ||
          bd.getUint32(localOff, Endian.little) != 0x04034b50) {
        throw const FormatException('.xlsx 檔案標頭損毀');
      }
      final lNameLen = bd.getUint16(localOff + 26, Endian.little);
      final lExtraLen = bd.getUint16(localOff + 28, Endian.little);
      final dataStart = localOff + 30 + lNameLen + lExtraLen;
      if (dataStart + compSize > bytes.length) {
        throw const FormatException('.xlsx 壓縮資料截斷');
      }
      final slice = Uint8List.sublistView(bytes, dataStart, dataStart + compSize);
      if (method == 0) {
        files[_normalizePath(name)] = slice;
      } else if (method == 8) {
        final decoded = Uint8List.fromList(ZLibDecoder(raw: true).convert(slice));
        if (decoded.length > maxEntryBytes) {
          throw const FormatException('.xlsx 解壓內容超出安全限制');
        }
        files[_normalizePath(name)] = decoded;
      } else {
        throw FormatException('不支援的 .xlsx 壓縮方式（method $method）');
      }
    }
    return files;
  }
}
