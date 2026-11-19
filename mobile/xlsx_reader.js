/* 零外部套件 .xlsx（OOXML / ZIP）解析器（對應 flutter_app/lib/xlsx_reader.dart）
   - Node 使用內建 zlib.inflateRawSync；現代瀏覽器使用 DecompressionStream('deflate-raw')。
   - 支援多工作表、SharedStrings、內聯字串、1900／1904 Excel 日期時間序號換算。
   瀏覽器：window.ZiweiXlsx；node：module.exports。 */
(function (root) {
  'use strict';

  const MAX_ARCHIVE_BYTES = 10 * 1024 * 1024;
  const MAX_ENTRY_BYTES = 20 * 1024 * 1024;
  const MAX_ROWS = 1005;
  const dec = new TextDecoder('utf-8');
  const nodeZlib = (typeof process !== 'undefined' && process.versions && process.versions.node && typeof require === 'function')
    ? require('zlib') : null;

  function pad2(n) { return String(n).padStart(2, '0'); }

  function formatExcelDate(serial, date1904) {
    const days = Math.floor(serial);
    const baseMs = date1904
      ? Date.UTC(1904, 0, 1)
      : (days >= 60 ? Date.UTC(1899, 11, 30) : Date.UTC(1899, 11, 31));
    const d = new Date(baseMs + days * 86400000);
    return String(d.getUTCFullYear()).padStart(4, '0') + '-' + pad2(d.getUTCMonth() + 1) + '-' + pad2(d.getUTCDate());
  }

  function formatExcelTime(serial) {
    const frac = serial - Math.floor(serial);
    const total = Math.round(frac * 1440) % 1440;
    return pad2(Math.floor(total / 60)) + ':' + pad2(total % 60);
  }

  function formatExcelDateTime(serial, date1904) {
    const frac = serial - Math.floor(serial);
    let total = Math.round(frac * 1440);
    let adj = 0;
    if (total >= 1440) { adj = 1; total -= 1440; }
    const date = formatExcelDate(Math.floor(serial) + adj, date1904);
    return date + ' ' + pad2(Math.floor(total / 60)) + ':' + pad2(total % 60);
  }

  function unescapeXml(s) {
    return s
      .replace(/&#x([0-9a-fA-F]+);/g, (_, h) => String.fromCharCode(parseInt(h, 16)))
      .replace(/&#(\d+);/g, (_, d) => String.fromCharCode(parseInt(d, 10)))
      .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"')
      .replace(/&apos;/g, "'").replace(/&amp;/g, '&');
  }

  function attr(attrs, name) {
    const re = new RegExp('(?:^|\\s)' + name.replace(':', '\\:') + '\\s*=\\s*"([^"]*)"');
    const m = re.exec(attrs);
    return m ? m[1] : null;
  }

  function normalizePath(p) {
    const out = [];
    for (const seg of p.replace(/\\/g, '/').split('/')) {
      if (!seg || seg === '.') continue;
      if (seg === '..' && out.length) out.pop();
      else out.push(seg);
    }
    return out.join('/');
  }

  function colIndex(ref) {
    let col = 0;
    for (let i = 0; i < ref.length; i++) {
      const c = ref.charCodeAt(i);
      if (c >= 65 && c <= 90) col = col * 26 + (c - 64);
      else if (c >= 97 && c <= 122) col = col * 26 + (c - 96);
      else break;
    }
    return col > 0 ? col - 1 : 0;
  }

  async function inflateRaw(slice) {
    if (nodeZlib) return new Uint8Array(nodeZlib.inflateRawSync(slice));
    if (typeof root.DecompressionStream === 'function') {
      const ds = new root.DecompressionStream('deflate-raw');
      const writer = ds.writable.getWriter();
      writer.write(slice);
      writer.close();
      const reader = ds.readable.getReader();
      const chunks = [];
      let total = 0;
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        total += value.length;
        if (total > MAX_ENTRY_BYTES) throw new Error('.xlsx 解壓內容超出安全限制');
        chunks.push(value);
      }
      const out = new Uint8Array(total);
      let off = 0;
      for (const ch of chunks) { out.set(ch, off); off += ch.length; }
      return out;
    }
    throw new Error('此瀏覽器不支援直接解壓 .xlsx，請改匯入 UTF-8 CSV');
  }

  async function unzip(bytes) {
    const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    let eocd = -1;
    const minOff = Math.max(0, bytes.length - 65557);
    for (let i = bytes.length - 22; i >= minOff; i--) {
      if (dv.getUint32(i, true) === 0x06054b50) { eocd = i; break; }
    }
    if (eocd < 0) throw new Error('.xlsx 壓縮結構不完整或檔案已損毀');
    const cdSize = dv.getUint32(eocd + 12, true);
    const cdOffset = dv.getUint32(eocd + 16, true);
    if (cdOffset + cdSize > bytes.length) throw new Error('.xlsx 目錄區段損毀');
    const files = {};
    let pos = cdOffset;
    const end = cdOffset + cdSize;
    while (pos + 46 <= end) {
      if (dv.getUint32(pos, true) !== 0x02014b50) break;
      const flags = dv.getUint16(pos + 8, true);
      const method = dv.getUint16(pos + 10, true);
      const compSize = dv.getUint32(pos + 20, true);
      const uncompSize = dv.getUint32(pos + 24, true);
      const nameLen = dv.getUint16(pos + 28, true);
      const extraLen = dv.getUint16(pos + 30, true);
      const commentLen = dv.getUint16(pos + 32, true);
      const localOff = dv.getUint32(pos + 42, true);
      if (flags & 1) throw new Error('不支援已加密或受密碼保護的 .xlsx 檔案');
      const name = dec.decode(bytes.subarray(pos + 46, pos + 46 + nameLen));
      pos += 46 + nameLen + extraLen + commentLen;
      if (name.endsWith('/')) continue;
      if (uncompSize > MAX_ENTRY_BYTES || compSize > MAX_ARCHIVE_BYTES) throw new Error('.xlsx 內容過大，超出安全限制');
      if (localOff + 30 > bytes.length || dv.getUint32(localOff, true) !== 0x04034b50) throw new Error('.xlsx 檔案標頭損毀');
      const lNameLen = dv.getUint16(localOff + 26, true);
      const lExtraLen = dv.getUint16(localOff + 28, true);
      const dataStart = localOff + 30 + lNameLen + lExtraLen;
      if (dataStart + compSize > bytes.length) throw new Error('.xlsx 壓縮資料截斷');
      const slice = bytes.subarray(dataStart, dataStart + compSize);
      if (method === 0) files[normalizePath(name)] = slice;
      else if (method === 8) files[normalizePath(name)] = await inflateRaw(slice);
      else throw new Error('不支援的 .xlsx 壓縮方式（method ' + method + '）');
    }
    return files;
  }

  function classifyNumFmt(id, code) {
    if (code) {
      const cleaned = code.replace(/"[^"]*"/g, '').replace(/\[[^\]]*\]/g, '').replace(/\\./g, '').toLowerCase();
      const hasDate = cleaned.includes('y') || cleaned.includes('d');
      const hasTime = cleaned.includes('h') || cleaned.includes('s');
      if (hasDate && hasTime) return 'datetime';
      if (hasDate) return 'date';
      if (hasTime) return 'time';
    }
    if ((id >= 14 && id <= 17) || (id >= 27 && id <= 36) || (id >= 50 && id <= 58)) return 'date';
    if ((id >= 18 && id <= 21) || (id >= 45 && id <= 47)) return 'time';
    if (id === 22) return 'datetime';
    return '';
  }

  function parseStyles(bytes) {
    if (!bytes) return [];
    const xml = dec.decode(bytes);
    const custom = {};
    for (const m of xml.matchAll(/<numFmt\b([^>]*)\/?>/g)) {
      const id = Number(attr(m[1], 'numFmtId'));
      const code = attr(m[1], 'formatCode');
      if (Number.isInteger(id) && code != null) custom[id] = unescapeXml(code);
    }
    const xfs = /<cellXfs\b[^>]*>([\s\S]*?)<\/cellXfs>/.exec(xml);
    if (!xfs) return [];
    const out = [];
    for (const m of xfs[1].matchAll(/<xf\b([^>]*)(?:\/>|>[\s\S]*?<\/xf>)/g)) {
      const id = Number(attr(m[1], 'numFmtId') || 0);
      out.push(classifyNumFmt(id, custom[id]));
    }
    return out;
  }

  function parseSheet(xml, sharedStrings, cellFormats, date1904) {
    const rows = [];
    let fallbackRow = 0;
    for (const rm of xml.matchAll(/<row\b([^>]*)>([\s\S]*?)<\/row>/g)) {
      fallbackRow++;
      const rowNum = Number(attr(rm[1], 'r')) || fallbackRow;
      const cells = [];
      let nextCol = 0;
      for (const cm of rm[2].matchAll(/<c\b([^>]*)(?:\/>|>([\s\S]*?)<\/c>)/g)) {
        const attrs = cm[1], body = cm[2] || '';
        const ref = attr(attrs, 'r');
        const col = ref ? colIndex(ref) : nextCol;
        nextCol = col + 1;
        while (cells.length <= col) cells.push('');
        const type = attr(attrs, 't') || '';
        const styleIdx = attr(attrs, 's') != null ? Number(attr(attrs, 's')) : -1;
        let val = '';
        if (type === 'inlineStr') {
          for (const tm of body.matchAll(/<t\b[^>]*>([\s\S]*?)<\/t>/g)) val += unescapeXml(tm[1]);
        } else {
          const vm = /<v\b[^>]*>([\s\S]*?)<\/v>/.exec(body);
          const raw = vm ? unescapeXml(vm[1]) : '';
          if (type === 's') {
            const idx = Number(raw);
            val = Number.isInteger(idx) && idx >= 0 && idx < sharedStrings.length ? sharedStrings[idx] : '';
          } else if (type === 'b') {
            val = raw === '1' ? '是' : '否';
          } else if (type === 'str' || type === 'e') {
            val = raw;
          } else if (raw !== '') {
            const num = Number(raw);
            const kind = styleIdx >= 0 && styleIdx < cellFormats.length ? cellFormats[styleIdx] : '';
            if (Number.isFinite(num) && kind === 'date' && num >= 1) val = formatExcelDate(num, date1904);
            else if (Number.isFinite(num) && kind === 'time' && num >= 0) val = formatExcelTime(num);
            else if (Number.isFinite(num) && kind === 'datetime' && num >= 1) val = formatExcelDateTime(num, date1904);
            else val = raw;
          }
        }
        cells[col] = val;
      }
      while (cells.length && !cells[cells.length - 1]) cells.pop();
      if (cells.some(c => c.trim())) {
        rows.push({ line: rowNum, cells });
        if (rows.length > MAX_ROWS) throw new Error('工作表超過每次最多 1000 筆匯入上限');
      }
    }
    return rows;
  }

  async function parse(input) {
    const bytes = input instanceof Uint8Array ? input : new Uint8Array(input);
    if (bytes.length > MAX_ARCHIVE_BYTES) throw new Error('.xlsx 檔案超過 10 MB 上限');
    if (bytes.length < 22 || bytes[0] !== 0x50 || bytes[1] !== 0x4b || (bytes[2] !== 0x03 && bytes[2] !== 0x05)) {
      throw new Error('不是有效的 .xlsx 檔案（若為舊版 .xls 請先另存為 .xlsx 或 UTF-8 CSV）');
    }
    const entries = await unzip(bytes);
    const wbBytes = entries['xl/workbook.xml'];
    if (!wbBytes) throw new Error('找不到工作簿內容（xl/workbook.xml），檔案可能已損毀或受密碼保護');
    const wbXml = dec.decode(wbBytes);
    const date1904 = /<[^>]*workbookPr\b[^>]*date1904\s*=\s*"(1|true)"/i.test(wbXml);
    const relsMap = {};
    if (entries['xl/_rels/workbook.xml.rels']) {
      const relsXml = dec.decode(entries['xl/_rels/workbook.xml.rels']);
      for (const m of relsXml.matchAll(/<[^>]*Relationship\b([^>]*)\/?>/gi)) {
        const id = attr(m[1], 'Id'), target = attr(m[1], 'Target');
        if (id && target) {
          let p = target.replace(/\\/g, '/');
          if (p.startsWith('/')) p = p.slice(1);
          else if (!p.startsWith('xl/')) p = 'xl/' + p;
          relsMap[id] = normalizePath(p);
        }
      }
    }
    const sharedStrings = [];
    if (entries['xl/sharedStrings.xml']) {
      const ssXml = dec.decode(entries['xl/sharedStrings.xml']);
      for (const m of ssXml.matchAll(/<si\b[^>]*>([\s\S]*?)<\/si>/g)) {
        let s = '';
        for (const tm of m[1].matchAll(/<t\b[^>]*>([\s\S]*?)<\/t>/g)) s += unescapeXml(tm[1]);
        sharedStrings.push(s);
      }
    }
    const cellFormats = parseStyles(entries['xl/styles.xml']);
    const sheets = [];
    let fallbackIdx = 1;
    for (const m of wbXml.matchAll(/<[^>]*sheet\b([^>]*)\/?>/gi)) {
      const name = attr(m[1], 'name');
      if (!name) continue;
      const rId = attr(m[1], 'r:id') || attr(m[1], 'id');
      const targetPath = (rId && relsMap[rId]) || ('xl/worksheets/sheet' + fallbackIdx + '.xml');
      fallbackIdx++;
      if (!entries[targetPath]) continue;
      sheets.push({
        name: unescapeXml(name),
        rows: parseSheet(dec.decode(entries[targetPath]), sharedStrings, cellFormats, date1904),
      });
    }
    if (!sheets.length) throw new Error('.xlsx 內沒有可讀取的工作表');
    return { sheets, date1904 };
  }

  const api = { parse, formatExcelDate, formatExcelTime, formatExcelDateTime };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiXlsx = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
