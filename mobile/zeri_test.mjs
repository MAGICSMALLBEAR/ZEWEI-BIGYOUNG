// 擇日：與 Flutter 版對跑（app/fixtures/zeri.json 由 flutter_app/tool/export_zeri.dart 產生）
// 用法：node zeri_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const R = require('./zeri.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/zeri.json', import.meta.url), 'utf8'));

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);

check(eq(R.EVENTS, DATA.events), '事項清單與 Flutter 版不一致');
check(eq([...Array(12).keys()].map(R.hourText), DATA.hourText), '時辰文字不一致');
for (const cs of DATA.cases) {
  const b = cs.input;
  const c = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5], cs.school);
  const [y, m, d, len] = cs.range;
  const days = R.range(c, cs.event, y, m, d, len);
  const tag = b.join(' ') + ' ' + cs.school.geng + ' ' + cs.event + ' ' + y + '-' + m;
  days.forEach((x, k) => {
    const exp = cs.days[k];
    const got = [x.dateText, x.period.label, x.score, x.grade, x.reasons, x.hours.map((h) => [h.hourZhi, h.score]), x.bestHours.map((h) => h.reasons)];
    for (let f = 0; f < exp.length; f++) check(eq(got[f], exp[f]), tag + ' ' + exp[0] + ' 欄位 ' + f + '：' + JSON.stringify(got[f]) + ' ≠ ' + JSON.stringify(exp[f]));
  });
  check(eq(R.best(days, 10).map((x) => x.dateText), cs.best), tag + ' 最佳日不符');
}
if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 擇日 ' + n + ' 項與 Flutter 版一致（' + DATA.cases.length + ' 組）');
