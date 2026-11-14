// 每日流日提醒與命盤連結：與 Flutter 版對跑
// （app/fixtures/daily.json、link.json 由 flutter_app/tool/export_daily.dart 產生）
// 用法：node daily_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const D = require('./daily.js');
const L = require('./link.js');
const read = (f) => JSON.parse(readFileSync(new URL('../app/fixtures/' + f, import.meta.url), 'utf8'));
const DAILY = read('daily.json');
const LINK = read('link.json');

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);

for (const cs of DAILY.cases) {
  const b = cs.input;
  const c = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5], { ...Z.DEFAULT_SCHOOL, ...cs.school });
  const [y, m, d, len] = cs.range;
  const list = D.briefs(c, y, m, d, len);
  list.forEach((x, k) => {
    const got = [x.dateKey, x.title, x.body, x.score, x.grade, x.yi, x.ji];
    const exp = cs.days[k];
    for (let f = 0; f < exp.length; f++) check(eq(got[f], exp[f]), b.join(' ') + ' ' + exp[0] + ' 欄位 ' + f + '：' + JSON.stringify(got[f]) + ' ≠ ' + JSON.stringify(exp[f]));
  });
  const ics = D.ics(list.slice(0, 3), { hour: 7, minute: 5, uidPrefix: 'case', name: b[0] === 1990 ? '測試' : '' });
  check(ics === cs.ics, b.join(' ') + ' .ics 內容不一致');
}

for (const cs of LINK.cases) {
  const parsed = L.parse(cs.url);
  // 由解析結果再編回去要得到同一段代碼
  check(L.encode(parsed) === cs.code, '連結重新編碼不一致：' + JSON.stringify(cs.link));
  check(eq(L.toJson(parsed), cs.link), '連結解析結果不一致：' + JSON.stringify(L.toJson(parsed)) + ' ≠ ' + JSON.stringify(cs.link));
  check(L.parse(cs.code).date === cs.link.d, '只有代碼也要能解析');
  check(L.parse('看看這張盤 ' + cs.url + ' 謝謝').time === cs.link.t, '夾在文字裡的連結要能解析');
}
for (const bad of LINK.bad) {
  let threw = false;
  try { L.parse(bad); } catch (e) { threw = true; }
  check(threw, '壞連結應該報錯：' + bad);
}

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 每日提醒與命盤連結 ' + n + ' 項與 Flutter 版一致');
