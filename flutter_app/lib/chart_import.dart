import 'dart:math';

import 'library_data.dart';
import 'organizer.dart';
import 'research_tools.dart';
import 'xlsx_reader.dart';

typedef CsvPlace = ({String id, String name});
typedef CsvEntry = ({
  int line,
  OrganizerRow? record,
  OrganizerRow? place,
  String? error
});

class ChartImport {
  static const template = '姓名,出生日期,出生時間,性別,出生地,UTC時差,經度,時辰不詳,分類,標籤,備註\r\n'
      '範例,1990-07-12,08:30,女,台北,,,,家人,範例|待查,此列可刪除\r\n';

  static const fields = {
    'name': ['姓名', '名字', 'name'],
    'date': ['出生日期', '生日', '出生年月日', 'date', 'birthdate'],
    'time': ['出生時間', '時間', 'time', 'birthtime'],
    'gender': ['性別', 'gender', 'sex'],
    'place': ['出生地', '城市', 'place', 'city'],
    'offset': ['utc時差', '時差', 'utcoffset', 'offset'],
    'longitude': ['經度', 'longitude'],
    'unknown': ['時辰不詳', '未知時辰', 'hourunknown'],
    'category': ['分類', 'category'],
    'tags': ['標籤', 'tags'],
    'notes': ['備註', '筆記', 'notes'],
    'relationship': ['關係', 'relationship'],
  };

  static List<({int line, List<String> cells})> _parse(String input) {
    if (input.length > 1000000) throw const FormatException('CSV 超過 100 萬字元');
    final text = input
        .replaceFirst(RegExp(r'^\uFEFF'), '')
        .replaceAll(RegExp(r'\r\n?'), '\n');
    final rows = <({int line, List<String> cells})>[];
    var cells = <String>[], field = StringBuffer(), line = 1, rowLine = 1;
    var quoted = false, closed = false;
    void finishField() {
      cells.add(field.toString());
      field = StringBuffer();
      closed = false;
    }

    void finishRow() {
      finishField();
      if (cells.any((c) => c.trim().isNotEmpty)) {
        rows.add((line: rowLine, cells: cells));
      }
      if (rows.length > 1001) throw const FormatException('每次最多匯入 1000 筆');
      cells = [];
    }

    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (quoted) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            quoted = false;
            closed = true;
          }
        } else {
          field.write(c);
          if (c == '\n') line++;
        }
      } else if (c == ',') {
        finishField();
      } else if (c == '\n') {
        finishRow();
        rowLine = ++line;
      } else if (c == '"' && field.isEmpty && !closed) {
        quoted = true;
      } else if (closed || c == '"') {
        throw FormatException('第 $line 行的引號格式不正確');
      } else {
        field.write(c);
      }
    }
    if (quoted) throw FormatException('第 $rowLine 行的引號未結束');
    finishRow();
    return rows;
  }

  static String _name(Object? text) =>
      '${text ?? ''}'.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  static String _birthKey(Map r) => Organizer.canonical([
        r['date'],
        r['hourUnknown'] == true ? '' : r['time'],
        r['gender'],
        r['place'] ?? '',
        r['twinOrder'] ?? 1,
      ]);
  static String importKey(Map r) =>
      Organizer.canonical([_name(r['name']), _birthKey(r)]);

  static const fieldLabels = <String, String>{
    'name': '姓名',
    'date': '出生日期 *',
    'time': '出生時間',
    'gender': '性別 *',
    'place': '出生地',
    'offset': 'UTC時差',
    'longitude': '經度',
    'unknown': '時辰不詳',
    'category': '分類',
    'tags': '標籤',
    'notes': '備註',
    'relationship': '關係',
  };

  static Map<String, int> autoMapColumns(List<String> header,
      {bool throwOnDuplicate = true}) {
    final index = <String, int>{};
    for (var i = 0; i < header.length; i++) {
      final label = _name(header[i]).replaceAll(RegExp(r'[\s_-]+'), '');
      for (final entry in fields.entries) {
        if (!entry.value.contains(label)) continue;
        if (index.containsKey(entry.key)) {
          if (throwOnDuplicate) throw FormatException('欄名重複：${header[i]}');
          continue;
        }
        index[entry.key] = i;
      }
    }
    return index;
  }

  static List<CsvEntry> preview(String input, List<OrganizerRow> records,
      CsvPlace? Function(String place) resolvePlace) {
    final rows = _parse(input);
    if (rows.length < 2) throw const FormatException('CSV 需要欄名及至少一筆資料');
    return previewRows(rows, records, resolvePlace, strictWidth: true);
  }

  static List<CsvEntry> previewRows(
    List<({int line, List<String> cells})> rows,
    List<OrganizerRow> records,
    CsvPlace? Function(String place) resolvePlace, {
    Map<String, int>? columnMap,
    bool date1904 = false,
    bool strictWidth = false,
  }) {
    if (rows.length < 2) throw const FormatException('表格需要欄名及至少一筆資料');
    final header = rows.first.cells;
    final index = columnMap != null
        ? Map<String, int>.from(columnMap)
        : autoMapColumns(header);
    if (!index.containsKey('date') || !index.containsKey('gender')) {
      throw const FormatException('至少需要「出生日期」與「性別」欄');
    }
    final seen = records.map(importKey).toSet();
    return [
      for (final row in rows.skip(1))
        _row(row.line, row.cells, header.length, index, seen, resolvePlace,
            date1904: date1904, strictWidth: strictWidth),
    ];
  }

  static CsvEntry _row(
      int line,
      List<String> cells,
      int width,
      Map<String, int> index,
      Set<String> seen,
      CsvPlace? Function(String) resolvePlace,
      {bool date1904 = false,
      bool strictWidth = true}) {
    String value(String key) {
      final i = index[key];
      return i == null || i >= cells.length ? '' : cells[i].trim();
    }

    try {
      if (strictWidth && cells.length > width) {
        throw const FormatException('欄位數超過標題列');
      }
      var rawDate = value('date');
      var rawTime = value('time');
      // 支援未設日期格式的 Excel 數字序號（例如 33066 或 33066.354166）
      final dateSerial = double.tryParse(rawDate);
      if (dateSerial != null && dateSerial >= 1 && dateSerial < 300000) {
        final hasFrac = (dateSerial - dateSerial.floor()).abs() > 1e-6;
        if (hasFrac) {
          final dtStr =
              XlsxReader.formatExcelDateTime(dateSerial, date1904: date1904);
          final parts = dtStr.split(' ');
          rawDate = parts[0];
          if (rawTime.isEmpty && parts.length > 1) rawTime = parts[1];
        } else {
          rawDate = XlsxReader.formatExcelDate(dateSerial, date1904: date1904);
        }
      } else {
        final dtMatch = RegExp(
                r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})[ T]([01]?\d|2[0-3]):([0-5]\d)(?::\d{2})?$')
            .firstMatch(rawDate);
        if (dtMatch != null) {
          rawDate = '${dtMatch[1]}-${dtMatch[2]}-${dtMatch[3]}';
          if (rawTime.isEmpty) {
            rawTime = '${dtMatch[4]!.padLeft(2, '0')}:${dtMatch[5]}';
          }
        }
      }
      final day = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})$')
          .firstMatch(rawDate);
      final date = day == null
          ? ''
          : '${day[1]}-${day[2]!.padLeft(2, '0')}-${day[3]!.padLeft(2, '0')}';
      if (!Organizer.dateOK(date)) {
        throw const FormatException('出生日期須為有效公曆 YYYY-MM-DD');
      }
      final timeFlag = _name(value('unknown'));
      const yes = ['1', 'true', 'yes', '是', '不詳', '未知'];
      const no = ['0', 'false', 'no', '否'];
      if (timeFlag.isNotEmpty && ![...yes, ...no].contains(timeFlag)) {
        throw const FormatException('時辰不詳欄請填「是」或「否」');
      }
      // 支援 Excel 時間小數序號（0.0–1.0）或 HH:mm:ss
      final timeSerial = double.tryParse(rawTime);
      if (timeSerial != null && timeSerial >= 0 && timeSerial < 1) {
        rawTime = XlsxReader.formatExcelTime(timeSerial);
      } else {
        final hms =
            RegExp(r'^([01]?\d|2[0-3]):([0-5]\d):[0-5]\d$').firstMatch(rawTime);
        if (hms != null) {
          rawTime = '${hms[1]!.padLeft(2, '0')}:${hms[2]}';
        }
      }
      final unknown =
          yes.contains(timeFlag) || (rawTime.isEmpty && !no.contains(timeFlag));
      final parsedTime =
          RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(rawTime);
      if (parsedTime == null && (rawTime.isNotEmpty || !unknown)) {
        throw const FormatException('出生時間須為 24 小時制 HH:mm');
      }
      final time = parsedTime == null
          ? '12:00'
          : '${parsedTime[1]!.padLeft(2, '0')}:${parsedTime[2]}';
      final gender = switch (_name(value('gender'))) {
        '男' || '男性' || 'm' || 'male' => '男',
        '女' || '女性' || 'f' || 'female' => '女',
        _ => throw const FormatException('性別須為男或女'),
      };
      OrganizerRow? addedPlace;
      final place = value('place'),
          offset = value('offset'),
          longitude = value('longitude');
      CsvPlace resolved = (id: '', name: '');
      if (offset.isNotEmpty || longitude.isNotEmpty) {
        final match = RegExp(r'^(?:UTC)?([+-])(\d{1,2})(?::(\d{2}))?$',
                caseSensitive: false)
            .firstMatch(offset);
        if (match == null ||
            !RegExp(r'^[+-]?\d{1,3}(?:\.\d{1,6})?$').hasMatch(longitude)) {
          throw const FormatException('固定時區需同時填 UTC 時差與經度');
        }
        final h = int.parse(match[2]!), m = int.parse(match[3] ?? '0');
        final minutes = (match[1] == '-' ? -1 : 1) * (h * 60 + m);
        final lon = double.parse(longitude);
        if (m >= 60 ||
            minutes < -720 ||
            minutes > 840 ||
            lon < -180 ||
            lon > 180) {
          throw const FormatException('UTC 時差或經度超出範圍');
        }
        final id = 'csv-place:$minutes:${(lon * 1000000).round()}';
        final display = place.isEmpty
            ? 'UTC${offset.replaceFirst(RegExp(r'^UTC', caseSensitive: false), '')}・$longitude°'
            : place;
        addedPlace = {
          'id': id,
          'name': display,
          'longitude': lon,
          'offsetMinutes': minutes
        };
        resolved = (id: id, name: display);
      } else if (place.isNotEmpty) {
        resolved = resolvePlace(place) ??
            (throw const FormatException('出生地找不到或不唯一，可改填固定 UTC 時差與經度'));
      }
      final tags = value('tags')
          .split(RegExp(r'[|、;；]'))
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toSet()
          .toList();
      final record = LibraryData.record({
        'name': value('name'),
        'date': date,
        'time': time,
        'gender': gender,
        'place': resolved.id,
        'placeName': resolved.name,
        if (unknown) 'hourUnknown': true,
        'category': value('category'),
        'tags': tags,
        'notes': value('notes'),
        'relationship': value('relationship'),
      });
      if (!seen.add(importKey(record))) {
        throw const FormatException('相同命盤已存在或在本次名單重複');
      }
      return (line: line, record: record, place: addedPlace, error: null);
    } on FormatException catch (e) {
      return (line: line, record: null, place: null, error: e.message);
    }
  }

  static void apply(
      LibraryData data, List<CsvEntry> entries, Map<String, dynamic> school) {
    final seen = data.records.map(importKey).toSet();
    final knownPlaces = data.places.map((p) => p['id']).toSet();
    final newRecords = <OrganizerRow>[], newPlaces = <OrganizerRow>[];
    final now = DateTime.now().toUtc();
    final rand = Random.secure();
    for (final entry in entries) {
      final row = entry.record;
      if (row == null) continue;
      if (!seen.add(importKey(row))) {
        throw const FormatException('命盤庫已有相同資料，請重新預覽');
      }
      final place = entry.place;
      if (place != null && knownPlaces.add(place['id'])) newPlaces.add(place);
      newRecords.add({
        ...row,
        'id':
            'csv-${now.microsecondsSinceEpoch}-${rand.nextInt(1 << 32).toRadixString(16)}',
        'savedAt': now.toIso8601String(),
        'school': school,
      });
    }
    if (data.records.length + newRecords.length > 10000 ||
        data.places.length + newPlaces.length > 10000) {
      throw const FormatException('命盤庫或出生地超過 10000 筆上限');
    }
    data.records = [...data.records, ...newRecords];
    data.places = [...data.places, ...newPlaces];
  }

  static List<List<OrganizerRow>> duplicates(List<OrganizerRow> records) {
    final byName = <String, List<OrganizerRow>>{},
        byBirth = <String, List<OrganizerRow>>{};
    for (final row in records) {
      if (_name(row['name']).isNotEmpty) {
        byName
            .putIfAbsent(Organizer.canonical([_name(row['name']), row['date']]),
                () => [])
            .add(row);
      }
      if (row['hourUnknown'] != true) {
        byBirth.putIfAbsent(_birthKey(row), () => []).add(row);
      }
    }
    final seen = <String>{};
    return [
      for (final group in [...byName.values, ...byBirth.values])
        if (group.length > 1 &&
            seen.add(
                Organizer.canonical(group.map(LibraryData.identity).toList())))
          group,
    ];
  }

  static LibraryData mergeDuplicate(
      LibraryData data, Map keepPreview, Map otherPreview) {
    final keepId = Organizer.keyOf('records', keepPreview),
        otherId = Organizer.keyOf('records', otherPreview);
    final keep = data.records
        .where((r) => LibraryData.identity(r) == keepId)
        .firstOrNull;
    final other = data.records
        .where((r) => LibraryData.identity(r) == otherId)
        .firstOrNull;
    if (keepId == otherId ||
        keep == null ||
        other == null ||
        !Organizer.same(keep, keepPreview) ||
        !Organizer.same(other, otherPreview)) {
      throw const FormatException('命盤已變更，請重新比較');
    }
    final ownerKeys = ResearchTools.owners(other, data.records);
    String combined(Object? a, Object? b) => [
          for (final t in {'${a ?? ''}'.trim(), '${b ?? ''}'.trim()})
            if (t.isNotEmpty) t,
        ].join('\n\n');
    final a = (keep['palaceNotes'] as Map?) ?? {},
        b = (other['palaceNotes'] as Map?) ?? {};
    final merged = LibraryData.record({
      ...keep,
      for (final k in ['name', 'category', 'relationship'])
        if ('${keep[k] ?? ''}'.trim().isEmpty && other[k] != null) k: other[k],
      'notes': combined(keep['notes'], other['notes']),
      'centerNote': combined(keep['centerNote'], other['centerNote']),
      'palaceNotes': {
        for (final k in {...a.keys, ...b.keys}) k: combined(a[k], b[k])
      },
      'tags': {
        ...(keep['tags'] as List? ?? []),
        ...(other['tags'] as List? ?? [])
      }.toList(),
    });
    final next = Organizer.copy(data.toJson());
    next['records'] = [
      for (final row in data.records)
        if (LibraryData.identity(row) != otherId)
          LibraryData.identity(row) == keepId ? merged : row,
    ];
    for (final key in ['events', 'snapshots', 'assessments', 'divinations']) {
      next[key] = Organizer.rows(next, key)
          .map((r) =>
              ownerKeys.contains(r['profile']) ? {...r, 'profile': keepId} : r)
          .toList();
    }
    final captured = Organizer.capture(data.toJson(), next);
    for (final entry in captured['recovery'] as List) {
      if (entry['id'] == 'records/$otherId') {
        entry['mergedInto'] = keepId;
      }
    }
    return LibraryData.fromJson(captured);
  }
}
