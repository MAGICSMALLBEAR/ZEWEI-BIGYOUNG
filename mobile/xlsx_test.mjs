// .xlsx 直接匯入測試：真實 Deflate ZIP 工作簿、多工作表、SharedStrings、Excel 日期時間序號、欄位對應與錯誤處理
import assert from 'node:assert/strict';
import zlib from 'node:zlib';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const X = require('./xlsx_reader.js');
const I = require('./chart_import.js');

/** 建立標準 PKZIP（Method 8 Deflate）二進位檔 */
function buildZip(entries) {
  const localParts = [], cdParts = [];
  let offset = 0;
  for (const [name, content] of Object.entries(entries)) {
    const nameBuf = Buffer.from(name, 'utf8');
    const raw = Buffer.from(content, 'utf8');
    const comp = zlib.deflateRawSync(raw);
    const local = Buffer.alloc(30 + nameBuf.length);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0, 6);
    local.writeUInt16LE(8, 8); // deflate
    local.writeUInt32LE(comp.length, 18);
    local.writeUInt32LE(raw.length, 22);
    local.writeUInt16LE(nameBuf.length, 26);
    nameBuf.copy(local, 30);
    localParts.push(local, comp);

    const cd = Buffer.alloc(46 + nameBuf.length);
    cd.writeUInt32LE(0x02014b50, 0);
    cd.writeUInt16LE(20, 4);
    cd.writeUInt16LE(20, 6);
    cd.writeUInt16LE(0, 8);
    cd.writeUInt16LE(8, 10);
    cd.writeUInt32LE(comp.length, 20);
    cd.writeUInt32LE(raw.length, 24);
    cd.writeUInt16LE(nameBuf.length, 28);
    cd.writeUInt32LE(offset, 42);
    nameBuf.copy(cd, 46);
    cdParts.push(cd);
    offset += local.length + comp.length;
  }
  const cdBuf = Buffer.concat(cdParts);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(Object.keys(entries).length, 8);
  eocd.writeUInt16LE(Object.keys(entries).length, 10);
  eocd.writeUInt32LE(cdBuf.length, 12);
  eocd.writeUInt32LE(offset, 16);
  return new Uint8Array(Buffer.concat([...localParts, cdBuf, eocd]));
}

const sampleXlsx = buildZip({
  'xl/workbook.xml': `<?xml version="1.0" encoding="UTF-8"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets>
    <sheet name="說明" sheetId="1" r:id="rId1"/>
    <sheet name="命盤名單" sheetId="2" r:id="rId2"/>
  </sheets>
</workbook>`,
  'xl/_rels/workbook.xml.rels': `<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>
</Relationships>`,
  'xl/sharedStrings.xml': `<?xml version="1.0" encoding="UTF-8"?>
<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="12" uniqueCount="12">
  <si><t>學員稱呼</t></si>
  <si><t>西曆生日</t></si>
  <si><t>出生時間</t></si>
  <si><t>性別</t></si>
  <si><t>出生地</t></si>
  <si><t>標籤</t></si>
  <si><r><t>林</t></r><r><t>小明</t></r></si>
  <si><t>男</t></si>
  <si><t>台北</t></si>
  <si><t>家人|範例</t></si>
  <si><t>陳小華</t></si>
  <si><t>女</t></si>
</sst>`,
  'xl/styles.xml': `<?xml version="1.0" encoding="UTF-8"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy/mm/dd"/></numFmts>
  <cellXfs count="3">
    <xf numFmtId="0"/>
    <xf numFmtId="164"/>
    <xf numFmtId="20"/>
  </cellXfs>
</styleSheet>`,
  'xl/worksheets/sheet1.xml': `<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>僅作封面</t></is></c></row></sheetData>
</worksheet>`,
  'xl/worksheets/sheet2.xml': `<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
    <row r="1">
      <c r="A1" t="s"><v>0</v></c>
      <c r="B1" t="s"><v>1</v></c>
      <c r="C1" t="s"><v>2</v></c>
      <c r="D1" t="s"><v>3</v></c>
      <c r="E1" t="s"><v>4</v></c>
      <c r="F1" t="s"><v>5</v></c>
    </row>
    <row r="2">
      <c r="A2" t="s"><v>6</v></c>
      <c r="B2" s="1"><v>33066</v></c>
      <c r="C2" s="2"><v>0.3541666667</v></c>
      <c r="D2" t="s"><v>7</v></c>
      <c r="E2" t="s"><v>8</v></c>
      <c r="F2" t="s"><v>9</v></c>
    </row>
    <row r="3">
      <c r="A3" t="s"><v>10</v></c>
      <c r="B3"><v>35000.625</v></c>
      <c r="D3" t="s"><v>11</v></c>
    </row>
  </sheetData>
</worksheet>`,
});

const wb = await X.parse(sampleXlsx);
assert.equal(wb.sheets.length, 2);
assert.equal(wb.sheets[0].name, '說明');
assert.equal(wb.sheets[1].name, '命盤名單');
assert.equal(wb.sheets[1].rows.length, 3);
assert.equal(wb.sheets[1].rows[1].cells[0], '林小明', '應合併富文字共享字串');
assert.equal(wb.sheets[1].rows[1].cells[1], '1990-07-12', 'Excel 1900 日期序號 33066 應轉為 1990-07-12');
assert.equal(wb.sheets[1].rows[1].cells[2], '08:30', 'Excel 時間小數序號應轉為 08:30');

// 非標準欄名「學員稱呼」「西曆生日」透過手動欄位對應匯入
const autoMap = I.autoMapColumns(wb.sheets[1].rows[0].cells, false);
assert.equal(autoMap.gender, 3);
assert.equal(autoMap.date, undefined, '非標準欄名「西曆生日」不會自動誤對應');
const customMap = { ...autoMap, name: 0, date: 1 };
const preview = I.previewRows(wb.sheets[1].rows, [], (p) => p === '台北' ? { id: '台北', name: '台北' } : null, { columnMap: customMap, date1904: wb.date1904 });
assert.equal(preview.length, 2);
assert.equal(preview[0].error, undefined);
assert.equal(preview[0].record.name, '林小明');
assert.equal(preview[0].record.date, '1990-07-12');
assert.equal(preview[0].record.time, '08:30');
assert.equal(preview[0].record.place, '台北');
assert.deepEqual(preview[0].record.tags, ['家人', '範例']);
// 第 3 列未設樣式的浮點序號 35000.625 應自動拆出日期與 15:00 時間
assert.equal(preview[1].error, undefined);
assert.equal(preview[1].record.name, '陳小華');
assert.equal(preview[1].record.date, '1995-10-28');
assert.equal(preview[1].record.time, '15:00');
assert.equal(preview[1].record.hourUnknown, undefined);

// 1904 Mac 日期制與非法檔案檢查
assert.equal(X.formatExcelDate(0, true), '1904-01-01');
assert.equal(X.formatExcelDate(31604, true), '1990-07-12');
await assert.rejects(() => X.parse(new Uint8Array([1, 2, 3, 4])), /不是有效的 \.xlsx/);

console.log('PASS xlsx_test (多工作表、SharedStrings、1900/1904 序號、欄位對應與錯誤處理)');
