// 事件回驗閉環（規則命中率）：與 App 對跑（app/fixtures/rule_hits.json 由 flutter_app/tool/export_rule_hits.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const R = require('./rule_hits.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/rule_hits.json', import.meta.url), 'utf8'));
const PAT = JSON.parse(readFileSync(new URL('../flutter_app/assets/patterns.json', import.meta.url), 'utf8'));

let fails = 0;
const assert = (c, m) => { if (!c) { console.error('FAIL:', m); fails++; } };
const charts = {};
for (const [k, b] of Object.entries(DATA.births)) charts[k] = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5]);
const chartOf = (p) => charts[p] || null;

function same(label, got, want) {
  const a = JSON.stringify(got), b = JSON.stringify(want);
  if (a === b) return;
  // 找出第一個不同的地方
  for (const key of Object.keys(want)) {
    if (JSON.stringify(got[key]) !== JSON.stringify(want[key])) {
      const gs = JSON.stringify(got[key]), ws = JSON.stringify(want[key]);
      let i = 0; while (i < gs.length && gs[i] === ws[i]) i++;
      assert(false, label + '.' + key + ' 與 App 不同，位置 ' + i + '\n  JS  …' + gs.slice(Math.max(0, i - 80), i + 120) + '\n  App …' + ws.slice(Math.max(0, i - 80), i + 120));
      return;
    }
  }
  assert(false, label + ' 與 App 不同');
}

same('report', R.report(DATA.events, chartOf, { patData: PAT }), DATA.report);
same('noPattern', R.report(DATA.events.slice(0, 10), chartOf, { window: 3 }), DATA.noPattern);

// 規則本身的性質
const rep = DATA.report;
assert(rep.skipped.map((s) => s.id).sort().join(',') === 'x1,x2,x3,x4,x6', '缺欄位、沒命盤、出生前、吉凶不明要略過：' + JSON.stringify(rep.skipped));
assert(rep.events.some((e) => e.id === 'x5' && e.palace === '交友'), '宮名別寫（僕役宮）正規化為交友');
const month = rep.rules.find((r) => r.id === 'month');
assert(month.applicable === rep.events.filter((e) => e.month != null).length, '流月規則只算有月份的事件');
for (const r of rep.rules) {
  assert(r.fired <= r.applicable && r.eventIds.length === r.fired, r.id + ' 筆數一致');
  if (r.kind) assert(r.applicable === rep.events.filter((e) => e.direction === r.kind).length, r.id + ' 格局只對同吉凶事件適用');
  assert(r.enough === (r.applicable >= rep.minSample), r.id + ' 樣本門檻');
}
assert(rep.teachers.some((t) => t.teacher === '大耕') && rep.rules.some((r) => r.group === '格局'), '要有大耕三代論與格局規則');
assert(JSON.stringify(R.report([], chartOf)) === JSON.stringify({ window: 10, minSample: 5, events: [], rules: R.report([], chartOf).rules, teachers: R.report([], chartOf).teachers, skipped: [] }), '沒有事件時不出錯');

if (fails) { console.error(fails + ' 項失敗'); process.exit(1); }
console.log('PASS 事件回驗閉環 ' + rep.events.length + ' 筆事件、' + rep.rules.length + ' 條規則與 App 一致');
