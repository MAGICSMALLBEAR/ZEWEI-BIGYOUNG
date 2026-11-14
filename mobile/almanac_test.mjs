// 農民曆宜忌：與 Flutter 版對跑（app/fixtures/almanac_days.json 由 flutter_app/tool/export_almanac.dart 產生）
// 另檢查幾個傳統規則：交節當天換月、建除在交節日重複前一天、破日與月建相沖。用法：node almanac_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const A = require('./almanac.js');
const read = (u) => JSON.parse(readFileSync(new URL(u, import.meta.url), 'utf8'));
A.load(read('./almanac.json'));
const DATA = read('../app/fixtures/almanac_days.json');
const app = read('../flutter_app/assets/almanac.json');

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);

check(eq(app, read('./almanac.json')), 'App 與 PWA 的 almanac.json 應相同');
for (const [date, exp] of DATA.days) {
  const [y, m, d] = date.split('-').map(Number);
  const got = A.day(y, m, d);
  const g = { month: got.month, day: got.day, zhiXing: got.zhiXing, tianShen: got.tianShen, huangDao: got.huangDao, chong: got.chong, sha: got.sha, yi: got.yi, ji: got.ji, fit: got.fit };
  check(eq(g, exp), date + '：' + JSON.stringify(g) + ' ≠ ' + JSON.stringify(exp));
}
// 傳統規則
let prev = null, repeats = 0, monthChanges = 0;
for (const [date, exp] of DATA.days) {
  if (prev && prev[1].month !== exp.month) {
    monthChanges++;
    if (prev[1].zhiXing === exp.zhiXing) repeats++;
  }
  if (exp.zhiXing === '破') {
    const zhi = '子丑寅卯辰巳午未申酉戌亥';
    check((zhi.indexOf(exp.day[1]) - zhi.indexOf(exp.month[1]) + 12) % 12 === 6, date + ' 破日應與月建相沖');
  }
  check(exp.yi.length > 0 && exp.ji.length > 0, date + ' 宜忌不應為空');
  prev = [date, exp];
}
check(monthChanges >= 35 && repeats === monthChanges, '交節日建除應重複前一天：' + repeats + '/' + monthChanges);
check(A.day(2026, 11, 7).month === '己亥' && A.day(2026, 11, 6).month === '戊戌', '2026 立冬（11/7）當天換亥月');
check(A.day(2026, 2, 4).month === '庚寅' && A.day(2026, 2, 3).month === '己丑', '2026 立春（2/4）當天換寅月');
check(A.day(2026, 11, 14).day === '壬辰', '2026-11-14 壬辰日');

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 農民曆 ' + n + ' 項（' + DATA.days.length + ' 天與 Flutter 版一致）');
