import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/chart_import.dart';
import 'package:ziwei/xlsx_reader.dart';

Uint8List _buildZip(Map<String, String> entries) {
  final localParts = BytesBuilder();
  final cdParts = BytesBuilder();
  var offset = 0;
  for (final e in entries.entries) {
    final nameBytes = utf8.encode(e.key);
    final raw = utf8.encode(e.value);
    final comp = ZLibEncoder(raw: true).convert(raw);
    final local = ByteData(30 + nameBytes.length);
    local.setUint32(0, 0x04034b50, Endian.little);
    local.setUint16(4, 20, Endian.little);
    local.setUint16(8, 8, Endian.little);
    local.setUint32(18, comp.length, Endian.little);
    local.setUint32(22, raw.length, Endian.little);
    local.setUint16(26, nameBytes.length, Endian.little);
    final localBytes = local.buffer.asUint8List();
    localBytes.setRange(30, 30 + nameBytes.length, nameBytes);
    localParts.add(localBytes);
    localParts.add(comp);

    final cd = ByteData(46 + nameBytes.length);
    cd.setUint32(0, 0x02014b50, Endian.little);
    cd.setUint16(4, 20, Endian.little);
    cd.setUint16(6, 20, Endian.little);
    cd.setUint16(10, 8, Endian.little);
    cd.setUint32(20, comp.length, Endian.little);
    cd.setUint32(24, raw.length, Endian.little);
    cd.setUint16(28, nameBytes.length, Endian.little);
    cd.setUint32(42, offset, Endian.little);
    final cdBytes = cd.buffer.asUint8List();
    cdBytes.setRange(46, 46 + nameBytes.length, nameBytes);
    cdParts.add(cdBytes);
    offset += localBytes.length + comp.length;
  }
  final cdAll = cdParts.takeBytes();
  final eocd = ByteData(22);
  eocd.setUint32(0, 0x06054b50, Endian.little);
  eocd.setUint16(8, entries.length, Endian.little);
  eocd.setUint16(10, entries.length, Endian.little);
  eocd.setUint32(12, cdAll.length, Endian.little);
  eocd.setUint32(16, offset, Endian.little);
  final out = BytesBuilder();
  out.add(localParts.takeBytes());
  out.add(cdAll);
  out.add(eocd.buffer.asUint8List());
  return out.takeBytes();
}

void main() {
  test('解析多工作表 .xlsx、SharedStrings、日期時間序號與自訂欄位對應', () {
    final bytes = _buildZip({
      'xl/workbook.xml': '''<?xml version="1.0" encoding="UTF-8"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets>
    <sheet name="說明" sheetId="1" r:id="rId1"/>
    <sheet name="命盤名單" sheetId="2" r:id="rId2"/>
  </sheets>
</workbook>''',
      'xl/_rels/workbook.xml.rels': '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>
</Relationships>''',
      'xl/sharedStrings.xml': '''<?xml version="1.0" encoding="UTF-8"?>
<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <si><t>學員稱呼</t></si>
  <si><t>西曆生日</t></si>
  <si><t>出生時間</t></si>
  <si><t>性別</t></si>
  <si><t>出生地</t></si>
  <si><r><t>林</t></r><r><t>小明</t></r></si>
  <si><t>男</t></si>
  <si><t>台北</t></si>
  <si><t>陳小華</t></si>
  <si><t>女</t></si>
</sst>''',
      'xl/styles.xml': '''<?xml version="1.0" encoding="UTF-8"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy/mm/dd"/></numFmts>
  <cellXfs count="3"><xf numFmtId="0"/><xf numFmtId="164"/><xf numFmtId="20"/></cellXfs>
</styleSheet>''',
      'xl/worksheets/sheet1.xml':
          '<worksheet><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>封面</t></is></c></row></sheetData></worksheet>',
      'xl/worksheets/sheet2.xml': '''<worksheet><sheetData>
        <row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c><c r="C1" t="s"><v>2</v></c><c r="D1" t="s"><v>3</v></c><c r="E1" t="s"><v>4</v></c></row>
        <row r="2"><c r="A2" t="s"><v>5</v></c><c r="B2" s="1"><v>33066</v></c><c r="C2" s="2"><v>0.3541666667</v></c><c r="D2" t="s"><v>6</v></c><c r="E2" t="s"><v>7</v></c></row>
        <row r="3"><c r="A3" t="s"><v>8</v></c><c r="B3"><v>35000.625</v></c><c r="D3" t="s"><v>9</v></c></row>
      </sheetData></worksheet>''',
    });

    final wb = XlsxReader.parse(bytes);
    expect(wb.sheets.length, 2);
    expect(wb.sheets[1].name, '命盤名單');
    expect(wb.sheets[1].rows[1].cells, ['林小明', '1990-07-12', '08:30', '男', '台北']);

    final autoMap = ChartImport.autoMapColumns(wb.sheets[1].rows.first.cells,
        throwOnDuplicate: false);
    final customMap = {...autoMap, 'name': 0, 'date': 1};
    final rows = ChartImport.previewRows(
      wb.sheets[1].rows,
      const [],
      (p) => p == '台北' ? (id: '台北', name: '台北') : null,
      columnMap: customMap,
      date1904: wb.date1904,
    );
    expect(rows.length, 2);
    expect(rows[0].error, isNull);
    expect(rows[0].record!['name'], '林小明');
    expect(rows[0].record!['date'], '1990-07-12');
    expect(rows[0].record!['time'], '08:30');
    expect(rows[1].error, isNull);
    expect(rows[1].record!['name'], '陳小華');
    expect(rows[1].record!['date'], '1995-10-28');
    expect(rows[1].record!['time'], '15:00');
  });

  test('支援 1904 日期制並拒絕非法檔案', () {
    expect(XlsxReader.formatExcelDate(0, date1904: true), '1904-01-01');
    expect(XlsxReader.formatExcelDate(31604, date1904: true), '1990-07-12');
    expect(() => XlsxReader.parse(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<FormatException>()));
  });
}
