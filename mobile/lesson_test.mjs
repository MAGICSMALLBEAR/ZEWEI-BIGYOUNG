// 講解步驟（lessonSteps）：與 Flutter 版對跑
// 對照資料 app/fixtures/lesson.json 由 flutter_app/tool/export_lesson.dart 產生。
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const L = require('./lesson.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/lesson.json', import.meta.url), 'utf8'));
const fails = [];
let n = 0;
const eq = (got, want, tag) => { n++; if (JSON.stringify(got) !== JSON.stringify(want)) fails.push(tag + '：' + JSON.stringify(got) + ' ≠ ' + JSON.stringify(want)); };
const ZHI = '子丑寅卯辰巳午未申酉戌亥';
const label = (i) => '第' + (i + 1) + '宮（' + ZHI[i] + '）';

DATA.cases.forEach((c, k) => {
  const steps = L.stepsOf(c.raw);
  eq(steps.map(L.stepJson), c.json, '#' + k + ' 存檔 JSON');
  eq(steps.map((s) => L.summary(s, label)), c.summary, '#' + k + ' 摘要');
  eq(L.script('測試命盤', steps, label), c.script, '#' + k + ' 講稿');
});
eq(L.stepsOf(Array.from({ length: 70 }, (_, i) => ({ note: 'n' + i }))).length, DATA.longCount, '最多步數');
eq(L.stepOf({ note: 'a'.repeat(2100) }).note.length, DATA.noteMax, '講稿長度上限');
if (fails.length) { console.log('FAIL ' + fails.length + '/' + n); fails.forEach((f) => console.log(' - ' + f)); process.exit(1); }
console.log('PASS 講解步驟 ' + n + ' 項與 App 一致');
