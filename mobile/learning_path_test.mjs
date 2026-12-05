// mobile/learning_path_test.mjs - 學習路徑：兩端同一份 JSON、步驟 id 唯一、每步的功能在 PWA 選單裡、進度切換
import { createRequire } from 'node:module';
import fs from 'node:fs';
const require = createRequire(import.meta.url);
const LP = require('./learning_path.js');

let fails = 0;
const check = (c, m) => { if (!c) { console.error('FAIL:', m); fails++; } };
const read = (rel) => fs.readFileSync(new URL(rel, import.meta.url), 'utf8');
const data = JSON.parse(read('./learning_path.json'));
check(JSON.stringify(data) === JSON.stringify(JSON.parse(read('../flutter_app/assets/learning_path.json'))), 'PWA 與 App 的 learning_path.json 應相同');
const lp = LP.make(data);
check(lp.levels.map((l) => l.title).join('/') === '入門/初階/進階', '三級依序為入門、初階、進階');
const ids = lp.steps.map((s) => s.id);
check(new Set(ids).size === ids.length, '步驟 id 不重複');
check(lp.steps.length === 18, '共 18 步（選單說明寫 18 步）：' + lp.steps.length);
const app = read('./tool_menu.js');
const labels = new Set([...app.matchAll(/\['[A-Za-z]+Btn', '([^']+)'|\['(?:flow|share)', '([^']+)'/g)].map((m) => m[1] || m[2]));
for (const s of lp.steps) {
  check(s.title && s.learn && s.done, s.id + ' 欄位齊全');
  if (s.tool) check(labels.has(s.tool), s.id + ' 的功能「' + s.tool + '」不在 PWA 選單');
}
check(app.includes("'學習路徑', '入門 → 初階 → 進階 " + lp.steps.length + ' 步'), '選單說明的步數與路徑相同');
let p = {};
p = LP.make(data).toggle(p, 'b1', new Date(2026, 11, 5));
check(p.b1 === '2026-12-05' && lp.next(p).id === 'b2', '打勾後下一步是 b2');
p = lp.toggle(p, 'b1');
check(!('b1' in p) && lp.next(p).id === 'b1', '再按一次取消');
check(Object.keys(lp.progress({ b1: '2026-01-01', gone: 'x' })).join() === 'b1', '路徑已不存在的步驟不算');
const all = Object.fromEntries(ids.map((i) => [i, '2026-12-05']));
check(lp.next(all) === null, '全部完成時沒有下一步');
if (fails) { console.error(fails + ' 項失敗'); process.exit(1); }
console.log('PASS 學習路徑 ' + lp.steps.length + ' 步，功能都在選單裡');
