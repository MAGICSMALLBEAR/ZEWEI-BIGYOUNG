// T3 實驗：Dart 引擎編成 JS（dart compile js）與 PWA 手寫 ziwei.js 比較 —— 結果是否一致、速度、檔案大小
// 用法：
//   cd flutter_app && dart compile js -O2 -o build/engine_js/ziwei_dart.js tool/engine_js/entry.dart
//   node tools/engine_js_bench.mjs [flutter_app/build/engine_js/ziwei_dart.js]
import { readFileSync, statSync } from 'node:fs';
import { createRequire } from 'node:module';
import { gzipSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const require = createRequire(import.meta.url);
const root = new URL('../', import.meta.url);
const compiled = process.argv[2] || fileURLToPath(new URL('flutter_app/build/engine_js/ziwei_dart.js', root));
const Z = require('../mobile/ziwei.js');
globalThis.self = globalThis;
vm.runInThisContext(readFileSync(compiled, 'utf8'), { filename: 'ziwei_dart.js' });
const dartChart = globalThis.ziweiDartChart;
if (typeof dartChart !== 'function') throw new Error('編譯檔沒有匯出 ziweiDartChart');

const cases = JSON.parse(readFileSync(new URL('app/fixtures/expected.json', root), 'utf8')).map((c) => c.input);
const summary = (c) => JSON.stringify({
  lunar: [c.lunar.year, c.lunar.month, c.lunar.day, c.lunar.isLeap],
  yearGz: Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi],
  ming: c.mingIndex, shen: c.shenIndex, bureau: c.bureau, ziwei: c.ziweiIndex,
  palaces: c.palaces.map((p) => ({ name: p.name, gan: p.gan, stars: p.stars.slice().sort(), sihua: p.sihua, decade: p.decade, brightness: p.brightness })),
});
const canon = (v) => Array.isArray(v) ? '[' + v.map(canon).join(',') + ']'
  : v && typeof v === 'object' ? '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + canon(v[k])).join(',') + '}' : JSON.stringify(v);
const hand = (i) => Z.chartFromSolar({ y: i.y, m: i.m, d: i.d, h: i.h, mi: i.mi }, i.g);

// 1. 結果一致
let diff = 0;
for (const i of cases) {
  const a = canon(JSON.parse(summary(hand(i)))), b = canon(JSON.parse(dartChart(i.y, i.m, i.d, i.h, i.mi, i.g)));
  if (a !== b) { diff++; if (diff <= 3) console.error('不一致', JSON.stringify(i)); }
}
// 2. 速度（先暖機；手寫版也算上 summary 序列化，兩邊負擔相同）
const time = (fn, reps) => { for (let r = 0; r < 3; r++) cases.forEach(fn); const t = process.hrtime.bigint(); for (let r = 0; r < reps; r++) cases.forEach(fn); return Number(process.hrtime.bigint() - t) / 1e6 / (reps * cases.length); };
const reps = 30;
const tHand = time((i) => summary(hand(i)), reps);
const tDart = time((i) => dartChart(i.y, i.m, i.d, i.h, i.mi, i.g), reps);
// 3. 大小
const size = (p) => { const b = readFileSync(p); return { raw: statSync(p).size, gz: gzipSync(b, { level: 9 }).length }; };
const sHand = size(new URL('mobile/ziwei.js', root)), sDart = size(compiled);
const kb = (n) => (n / 1024).toFixed(1) + ' KB';
console.log(JSON.stringify({ cases: cases.length, mismatches: diff, msPerChart: { handwritten: +tHand.toFixed(4), dart2js: +tDart.toFixed(4) },
  size: { handwritten: sHand, dart2js: sDart } }));
console.log(`${cases.length} 張盤：不一致 ${diff} 張`);
console.log(`每張盤：手寫 ziwei.js ${tHand.toFixed(3)} ms、Dart 編譯 ${tDart.toFixed(3)} ms（${(tDart / tHand).toFixed(2)} 倍）`);
console.log(`大小：手寫 ${kb(sHand.raw)}（gzip ${kb(sHand.gz)}）、Dart 編譯 ${kb(sDart.raw)}（gzip ${kb(sDart.gz)}）`);
process.exit(diff ? 1 : 0);
