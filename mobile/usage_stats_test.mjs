// mobile/usage_stats_test.mjs - 本機使用統計（與 flutter_app/test/usage_stats_test.dart 共用 app/fixtures/usage_stats_cases.json）
import { createRequire } from 'node:module';
import fs from 'node:fs';
const require = createRequire(import.meta.url);
const U = require('./usage_stats.js');

const fx = JSON.parse(fs.readFileSync(new URL('../app/fixtures/usage_stats_cases.json', import.meta.url), 'utf8'));
let fails = 0;
const eq = (a, b, msg) => { if (JSON.stringify(a) !== JSON.stringify(b)) { console.error('FAIL:', msg, JSON.stringify(a), '≠', JSON.stringify(b)); fails++; } };

let s = fx.initial;
const before = JSON.stringify(s);
for (const [day, label] of fx.steps) {
  const [y, m, d] = day.split('-').map(Number);
  s = U.record(s, label, new Date(y, m - 1, d, 10));
}
eq(JSON.stringify(fx.initial), before, '不改動傳入的統計');
eq(U.ranked(s).map(([k, v]) => [k, v.n, v.first, v.last]), fx.ranked, 'ranked');
eq(U.top(s), fx.top, 'top');
eq(U.top(s, 2, 1), fx.top2min1, 'top n=2 minUses=1');
eq(U.baseLabel('命盤庫（12）'), '命盤庫', 'baseLabel');
eq(U.read(null), {}, 'read null');
if (fails) { console.error(fails + ' 項失敗'); process.exit(1); }
console.log('PASS 使用統計 ' + fx.steps.length + ' 步，排序與常用功能一致');
