// mobile/time_stack_test.mjs - 時間疊盤解析文字：PWA 產生的解析與 app/fixtures/time_stack_reading.json 相同；
// Flutter 的 time_stack_test.dart 對同一份檔案比對，兩端文字逐字一致。
// 用法：node time_stack_test.mjs（比對）；node time_stack_test.mjs --write（重寫基準檔）
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const TS = require('./time_stack.js');

const KB = JSON.parse(readFileSync(new URL('../knowledge/base.json', import.meta.url), 'utf8'));
const byId = Object.fromEntries(KB.entries.map((e) => [e.id, e]));
const full = (p) => (p === '命宮' || p.endsWith('宮') ? p : p + '宮');
const meaning = (p) => (byId['palace.' + full(p)] || {}).summary || p;
const starPalace = (s, p) => (byId['star.' + s + '.' + full(p)] || {}).summary || '';
// 輔星老師說法（與 App assets/teachers.json、PWA teachers.js 同一份）與進階班疊宮規則
const TEACH = JSON.parse(readFileSync(new URL('../flutter_app/assets/teachers.json', import.meta.url), 'utf8')).entries;
const RULES = JSON.parse(readFileSync(new URL('../knowledge/overlay_rules.json', import.meta.url), 'utf8'));
const auxPalace = (s, p) => TS.stackAuxText(TEACH.filter((e) => e.type === 'star_palace' && (e.stars ? e.stars.length === 1 && e.stars[0] === s : e.star === s) && e.palace === p));
const extra = (chart, i) => ({ natalStars: chart.palaces[i].stars, auxPalace, rules: RULES });

// [出生, 性別, 年, 農曆月, 日, 時支, 尺度, 宮位（null＝最上層命宮）]
const CASES = [
  [[1960, 1, 15, 13, 0], '男', 2028, null, null, null, '流年', 4],   // 進階班 p9 範例
  [[1990, 7, 12, 4, 56], '男', 2026, 5, 12, 6, '大限', null],
  [[1990, 7, 12, 4, 56], '男', 2026, 5, 12, 6, '流月', null],
  [[1983, 6, 14, 16, 19], '男', 2026, 3, 8, 2, '流日', null],
  [[1975, 11, 13, 23, 20], '女', 2030, 9, 21, 10, '流時', null],
];

const got = CASES.map(([b, g, year, m, d, hz, scale, focus]) => {
  const chart = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, g);
  const ts = TS.timeStack(chart, scale, TS.stackPeriods(chart, year, m, d, hz));
  const idx = focus != null ? focus : ts.cells.find((c) => c.layers[c.layers.length - 1].name === '命宮').index;
  const hl = ts.highlights.length ? ts.highlights[0] : idx;
  return {
    input: { birth: b, gender: g, year, month: m, day: d, hourZhi: hz, scale, focus },
    index: idx,
    lines: TS.stackReading(ts, idx, meaning, starPalace, null, extra(chart, idx)),
    highlight: hl,
    highlightLines: TS.stackReading(ts, hl, meaning, starPalace, null, extra(chart, hl)),
  };
});

const FILE = new URL('../app/fixtures/time_stack_reading.json', import.meta.url);
if (process.argv.includes('--write')) {
  writeFileSync(FILE, JSON.stringify(got, null, 1) + '\n');
  console.log('寫出 time_stack_reading.json', got.length, '例');
  process.exit(0);
}
const exp = JSON.parse(readFileSync(FILE, 'utf8'));
const fails = [];
const check = (c, m) => { if (!c) fails.push(m); };
check(JSON.stringify(got) === JSON.stringify(exp), '解析文字與基準檔不同（改了組句請執行 --write 並確認內容）');
const p9 = got[0].lines.map((l) => l[1]);
check(p9[0] === '流年財帛（辰）疊 大限官祿、本命夫妻', '進階班 p9 範例標題：' + p9[0]);
check(p9.some((t) => t.startsWith('流年財帛疊大限官祿：在乎的是「理財態度、賺錢與花錢的方式」')), '流年財帛疊大限官祿');
check(p9.some((t) => t.startsWith('大限官祿疊本命夫妻：')), '大限官祿疊本命夫妻');
check(p9.some((t) => t.startsWith('貪狼在財帛（流年）：')) && p9.some((t) => t.startsWith('貪狼在夫妻（本命）：')), '星曜依各層宮名篩選解讀');
check(p9.some((t) => t.startsWith('小限')), '流年尺度附小限');
check(got[1].lines.every((l) => !l[1].startsWith('小限')), '大限尺度不列小限');
check(got.every((x) => x.lines[x.lines.length - 1][0] === 'src'), '每段都標依據');
// 進階班 p9 範例：流年財帛疊大限官祿、大限官祿疊本命夫妻、流年財帛疊本命夫妻（貪狼）三條原句都列出
const rules = got[0].lines.filter((l) => l[0] === 'rule').map((l) => l[1]);
check(rules.length === 3 && rules.some((t) => t.startsWith('進階班疊宮（流年財帛疊大限官祿）')) &&
  rules.some((t) => t.startsWith('進階班疊宮（流年財帛疊本命夫妻）')), '進階班 p9 疊宮原句：' + rules.join(' / '));
check(got.every((x) => x.lines.filter((l) => l[0] === 'rule').every((l) => /p\d/.test(l[1]))), '疊宮原句附頁碼');
check(got.some((x) => x.lines.concat(x.highlightLines).some((l) => l[0] === 'aux' && l[1].includes('簡少年：'))), '輔星老師說法');
check(got[1].lines.every((l) => l[0] !== 'rule' || !l[1].includes('流年')), '大限尺度不列流年的疊宮原句');
console.log(`${fails.length ? 'FAIL' : 'PASS'}  time_stack_test ${fails.length} problems / ${got.length} 例`);
fails.forEach((f) => console.log(' -', f));
process.exit(fails.length ? 1 : 0);
