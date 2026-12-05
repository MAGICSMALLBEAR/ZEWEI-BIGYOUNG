// 三師說法對照：資料檢查＋與 App 的選取／篩選對跑（app/fixtures/teacher_compare_pick.json 由 export_teacher_compare.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const T = require('./teacher_compare.js');
const read = (p) => JSON.parse(readFileSync(new URL(p, import.meta.url), 'utf8'));
const DATA = read('./teacher_compare.json');
const APP = read('../flutter_app/assets/teacher_compare.json');
const FIX = read('../app/fixtures/teacher_compare_pick.json');

let fails = 0;
const assert = (c, m) => { if (!c) { console.error('FAIL:', m); fails++; } };
assert(JSON.stringify(DATA) === JSON.stringify(APP), 'PWA 與 App 的 teacher_compare.json 要相同（重跑 tools/build_teacher_compare.py）');

const tc = T.make(DATA);
for (const it of tc.items) {
  assert(it.views.length >= 2, it.key + ' 至少兩位老師');
  assert(T.VERDICTS.includes(it.verdict), it.key + ' 結論');
  const tones = it.views.map((v) => v.tone).filter((t) => t !== '中');
  if (it.verdict === '分歧') assert(tones.includes('吉') && tones.includes('凶'), it.key + ' 分歧要同時有偏吉與偏凶');
  if (it.verdict === '一致') assert(tones.length >= 2 && new Set(tones).size === 1, it.key + ' 一致要兩位以上同向');
  for (const v of it.views) {
    assert(v.tone === (v.pos.length - v.neg.length >= 1 ? '吉' : v.pos.length - v.neg.length <= -1 ? '凶' : '中'), it.key + ' ' + v.teacher + ' 吉凶與詞數一致');
  }
}
assert(tc.items.length >= 300, '至少 300 項對照：' + tc.items.length);

for (const p of FIX.picks) {
  const [y, m, d, h, mi, g] = p.input;
  const c = Z.chartFromSolar({ y, m, d, h, mi }, g);
  for (const pal of c.palaces) {
    const got = tc.forPalace(pal.name, pal.stars, pal.sihua).map((it) => it.key);
    assert(JSON.stringify(got) === JSON.stringify(p.palaces[pal.name]), p.input.join(' ') + ' ' + pal.name + '：JS ' + got.join(',') + '｜App ' + p.palaces[pal.name].join(','));
  }
}
for (const f of FIX.filters) {
  const got = tc.filter(f.verdict, f.query).map((it) => it.key);
  assert(JSON.stringify(got) === JSON.stringify(f.keys), '篩選 ' + f.verdict + ' / ' + f.query);
}
if (fails) { console.error(fails + ' 項失敗'); process.exit(1); }
console.log('PASS 三師說法對照 ' + tc.items.length + ' 項，選取與篩選與 App 一致');
