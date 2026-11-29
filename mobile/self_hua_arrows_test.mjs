// 自化箭頭位置（短箭頭、向心跨中宮長線、祿權科忌篩選）與設定正規化：與 Flutter 版對跑
// 對照資料 app/fixtures/self_hua_arrows.json 由 flutter_app/tool/export_self_hua_arrows.dart 產生。
// 用法：node self_hua_arrows_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const T = require('./tools.js');
const F = require('./flying.js');
const PR = require('./prefs.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/self_hua_arrows.json', import.meta.url), 'utf8'));

const GRID = { 5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0], 4: [0, 1], 9: [3, 1], 3: [0, 2], 10: [3, 2], 2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3] };
const rects = {};
Object.keys(GRID).forEach((i) => { const [c, r] = GRID[i]; rects[i] = { x: c * 100, y: r * 125, w: 100, h: 125 }; });
const r2 = (v) => Math.round(v * 100) / 100;
const fails = [];
let longCount = 0;
for (const c of DATA.cases) {
  const [y, m, d, h, mi, g] = c.birth;
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g, {});
  const got = F.selfHuaArrows(T.selfHuaOf(chart), rects, GRID, { long: c.long, hidden: c.hidden })
    .map((a) => [a.palace, a.hua, a.star, !!a.centripetal, !!a.long, r2(a.from[0]), r2(a.from[1]), r2(a.to[0]), r2(a.to[1])]);
  longCount += got.filter((a) => a[4]).length;
  const tag = c.birth.join('-') + (c.long ? ' 長線' : ' 短箭頭') + (c.hidden.length ? ' 隱藏' + c.hidden.join('') : '');
  if (JSON.stringify(got) !== JSON.stringify(c.arrows)) fails.push(tag + ' 箭頭位置不符：\n' + JSON.stringify(got) + '\n≠\n' + JSON.stringify(c.arrows));
}
if (!longCount) fails.push('對照資料沒有任何向心長線');
for (const s of DATA.settings) {
  if (JSON.stringify(PR.hiddenHuaOf(s.in)) !== JSON.stringify(s.hiddenHua)) fails.push('hiddenHuaOf 不符：' + JSON.stringify(s.in));
  if (PR.selfHuaLongOf(s.in) !== s.selfHuaLong) fails.push('selfHuaLongOf 不符：' + JSON.stringify(s.in));
}
// 長線 SVG：半透明、標上 class
const svg = F.selfHuaSvg([{ palace: 0, hua: '祿', star: '天同', centripetal: true, long: true, from: [0, 0], to: [100, 100] }], { w: 400, h: 500 }, () => '#000');
if (!svg.includes('class="sh-long"') || !svg.includes('stroke-opacity="0.78"')) fails.push('長線 SVG 應半透明並標 sh-long');
if (fails.length) {
  console.log(fails.join('\n'));
  process.exit(1);
}
console.log('self_hua_arrows：' + DATA.cases.length + ' 組自化箭頭（含 ' + longCount + ' 支向心長線）與 ' + DATA.settings.length + ' 組設定與 App 一致');
