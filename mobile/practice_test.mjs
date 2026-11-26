// 講義範例盤練習：規則檢查＋產生兩端共用基準檔 app/fixtures/practice.json
// （node practice_test.mjs --write 重寫；flutter_app/test/practice_test.dart 讀同一份）
import { createRequire } from 'module';
import fs from 'fs';
import assert from 'assert/strict';
const require = createRequire(import.meta.url);
const P = require('./practice.js');
const Q = require('./quiz.js');
const RS = require('./research.js');

const FX = new URL('../app/fixtures/practice.json', import.meta.url);
const EX = JSON.parse(fs.readFileSync(new URL('./jian_examples.json', import.meta.url), 'utf8')).examples;
// UTC 03:00：台灣（UTC+8）與 CI（UTC）都是同一天，到期日與時間字串兩邊一致
const now = new Date(Date.UTC(2026, 10, 26, 3, 0));

const examples = EX.map((ex) => {
  const chart = P.chartOf(ex);
  const f = P.focusIndex(chart, ex);
  const points = P.keyPoints(chart, f);
  // 範例結論：提到前兩則重點的關鍵字（測比對）
  const sample = points.slice(0, 2).map((p) => p.groups.map((g) => g[0]).join('')).join('，') + '，要再看流年。';
  return {
    id: ex.id, ming: chart.mingIndex, focus: f, diffs: P.diffs(chart),
    checkpoints: P.checkpoints(chart, ex), points, sample, match: P.match(points, sample),
  };
});
const ex0 = EX.find((e) => e.id === 'ch11-26-36');
const pts0 = examples.find((e) => e.id === ex0.id).points;
const rec1 = P.record(null, { conclusion: '夫妻宮有忌', answers: [1, null, 2, 0, 3], score: 3, total: 5 }, now, true);
const rec2 = P.record(rec1, { conclusion: '夫妻宮有忌', answers: [1, null, 2, 0, 3], score: 3, total: 5, self: '不會', after: '  課程說要看流年夫妻  ' }, now, false);
const rec3 = P.record(rec2, { conclusion: '重做', answers: [0, 0, 0, 0, 0], score: 5, total: 5, self: '會' }, now, true);
const card = P.cardOf(ex0, pts0, rec2, now);
const valid = [rec1, rec2, { ...rec1, self: '還好' }, { ...rec1, score: 6 }, { ...rec1, answers: [4] }, { ...rec1, attempts: 0 }, [1]].map(P.validRecord);
const status = [P.status({ [P.keyOf(ex0)]: rec2 }, ex0), P.status({}, ex0)];
const fixture = { now: now.toISOString(), examples, rec1, rec2, rec3, card, valid, status };

// ---------------------------------------------------------------- 規則檢查
assert.equal(EX.length, 60);
for (const e of examples) {
  assert.ok(e.checkpoints.length >= 4, e.id + ' 至少 4 題檢核題');
  for (const q of e.checkpoints) assert.equal(new Set(q.options).size, 4, e.id + ' ' + q.prompt);
  assert.ok(e.points.length >= 2, e.id + ' 至少兩則重點');
  assert.ok(e.match.hit.length >= 2, e.id + ' 範例結論提到前兩則：' + JSON.stringify(e.match) + ' ' + e.sample);
}
// 檢核題都問重點宮位（生年四化除外）
const ex36 = examples.find((e) => e.id === 'ch11-26-36');
assert.ok(ex36.checkpoints.filter((q) => q.type !== 'birthHua').every((q) => q.prompt.startsWith('夫妻宮')), '正桃花題問夫妻宮');
// 講義派別差異：辛年 3 張、天梁在巳 6 張（同 app/test_stars.py）
assert.equal(examples.filter((e) => e.diffs.some((d) => d.startsWith('辛年'))).length, 3);
assert.equal(examples.filter((e) => e.diffs.some((d) => d.startsWith('天梁'))).length, 6);
// 雙胞胎次胎盤以遷移立極：命宮與一般排法不同
const twin = EX.find((e) => e.twin === 2);
if (twin) assert.notEqual(P.chartOf(twin).mingIndex, P.chartOf({ ...twin, twin: 1 }).mingIndex, '次胎命宮移位');
// 比對：空白與換行不影響、每組都要提到
assert.deepEqual(P.match([{ label: 'a', groups: [['太陽', '太陰'], ['忌']] }], '太 陰\n化忌'), { hit: ['a'], miss: [] });
assert.deepEqual(P.match([{ label: 'a', groups: [['太陽'], ['忌']] }], '太陽化祿'), { hit: [], miss: ['a'] });
assert.deepEqual([rec1.attempts, rec2.attempts, rec3.attempts], [1, 1, 2], '翻開才算一次');
assert.equal(rec2.after, '課程說要看流年夫妻');
assert.deepEqual(rec1.answers, [1, -1, 2, 0, 3], '沒答的記 -1');
assert.equal(rec3.self, '會');
assert.ok(RS.validCard(card), '範例盤複習卡格式正確');
assert.ok(card.answer.includes('看完課程後的正解：課程說要看流年夫妻'));
assert.deepEqual(valid, [true, true, false, false, false, false, false]);
assert.equal(RS.validLearningEntry(P.keyOf(ex0), rec2), true, '練習紀錄走學習資料檢查');
assert.equal(RS.validLearningEntry(P.keyOf(ex0), { ...rec2, score: 9 }), false);
assert.deepEqual(status[0], { done: true, score: 3, total: 5, self: '不會', attempts: 1 });
assert.ok(Q.question(P.chartOf(ex0), 'flank', 1, { focus: 0 }), '指定宮位的夾宮題一定出得了（沒夾時正解是沒有成對相夾）');

// ---------------------------------------------------------------- 基準檔
const json = JSON.stringify(fixture, null, 1) + '\n';
if (process.argv.includes('--write')) {
  fs.writeFileSync(FX, json);
  console.log('已寫入 app/fixtures/practice.json');
} else {
  assert.equal(fs.readFileSync(FX, 'utf8'), json, '基準檔與目前結果不同（規則改了就 --write 重寫，並讓 App 測試跟上）');
}
console.log('practice_test: 全部通過（60 張範例盤，檢核題 ' + examples.reduce((a, e) => a + e.checkpoints.length, 0) + ' 題）');
