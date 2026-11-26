// 講義書籤劃線、影片筆記：規則測試＋產生兩端共用基準檔 app/fixtures/study_marks.json
// （node study_marks_test.mjs --write 重寫基準檔；flutter_app/test/study_marks_test.dart 讀同一份）
import { createRequire } from 'module';
import fs from 'fs';
import assert from 'assert/strict';
const require = createRequire(import.meta.url);
const SM = require('./study_marks.js');
const R = require('./research.js');
const O = require('./organizer.js');

const FX = new URL('../app/fixtures/study_marks.json', import.meta.url);
const now = new Date('2026-11-26T08:00:00.000Z');
const later = new Date('2026-11-27T08:00:00.000Z');

const page = '化忌的解方\n忌星不怕，怕的是不知道。化忌在命宮，要先看三方四正。\n化忌在命宮時，三方有祿可解。';

const locate = [
  [page, '化忌在命宮', page.indexOf('化忌在命宮')],
  [page, '化忌在命宮', 0],
  [page, '化忌在命宮', page.length],
  [page, '化忌在命宮', page.lastIndexOf('化忌在命宮') - 2],
  [page, '不存在的句子', 3],
  [page, '', 0],
  [page, '化忌', -5],
].map(([text, quote, hint]) => ({ text, quote, hint, out: SM.locate(text, quote, hint) }));

const hl = (quote, start, color, extra = {}) => ({ kind: 'highlight', book: 'ch7-8', page: 12, quote, start, color, updatedAt: now.toISOString(), ...extra });
const segments = [
  { text: page, marks: [] },
  { text: page, marks: [hl('忌星不怕', 6, 'yellow')] },
  { text: page, marks: [hl('三方四正', 40, 'green'), hl('忌星不怕', 6, 'yellow')] },
  { text: page, marks: [hl('忌星不怕，怕的是', 6, 'yellow'), hl('怕的是不知道', 11, 'pink')] },
  { text: page, marks: [hl('化忌在命宮', 0, 'pink'), hl('沒有這段', 0, 'green')] },
  { text: page, marks: [hl('三方有祿可解', 0, 'green', { deleted: true })] },
  { text: '', marks: [hl('a', 0, 'yellow')] },
].map(c => ({ ...c, out: SM.segments(c.text, c.marks).map(s => [s.text, s.color]) }));

const parseTime = ['0:00', '05:10', '5:10', '12:34', '1:02:03', '10:00:00', '10:00:01', '99:59', '1:60:00', '12:60', 'ab', '', null, ' 03:04 ', '123:45']
  .map(s => [s, SM.parseTime(s)]);
const formatTime = [0, 5, 65, 754, 3599, 3600, 3723, 36000].map(n => [n, SM.formatTime(n)]);

const t = now.toISOString();
const valid = [
  ['lecture-mark:ch7-8:12:bm', { kind: 'bookmark', book: 'ch7-8', page: 12, updatedAt: t }],
  ['lecture-mark:ch7-8:12:bm', { kind: 'bookmark', book: 'ch7-8', page: 12, note: '重看', updatedAt: t }],
  ['lecture-mark:ch7-8:12:bm', { kind: 'bookmark', book: 'ch7-8', page: '12', updatedAt: t }],
  ['lecture-mark:ch7-8:12:bm', { kind: 'bookmark', book: '', page: 12, updatedAt: t }],
  ['lecture-mark:ch7-8:12:a', hl('化忌', 0, 'yellow')],
  ['lecture-mark:ch7-8:12:a', hl('化忌', 0, 'blue')],
  ['lecture-mark:ch7-8:12:a', hl('', 0, 'yellow')],
  ['lecture-mark:ch7-8:12:a', hl('化忌', -1, 'yellow')],
  ['lecture-mark:ch7-8:12:a', hl('化'.repeat(301), 0, 'yellow')],
  ['lecture-mark:ch7-8:12:a', hl('化忌', 0, 'yellow', { note: 1 })],
  ['lecture-mark:ch7-8:12:a', hl('化忌', 0, 'yellow', { deleted: false })],
  ['lecture-mark:ch7-8:12:a', hl('化忌', 0, 'yellow', { deleted: true })],
  ['lecture-mark:ch7-8:12:a', hl('化忌', 0, 'yellow', { updatedAt: 'x' })],
  ['lecture-mark:ch7-8:12:a', { kind: 'circle', book: 'ch7-8', page: 12, updatedAt: t }],
  ['lecture-mark:ch7-8:12:a', [1]],
  ['video-note:19:a', { episode: 19, seconds: 610, note: '化忌重點', updatedAt: t }],
  ['video-note:19:a', { episode: 19, seconds: 610, note: '  ', updatedAt: t }],
  ['video-note:19:a', { episode: 19, seconds: 610, updatedAt: t, deleted: true }],
  ['video-note:19:a', { episode: 0, seconds: 610, note: 'x', updatedAt: t }],
  ['video-note:19:a', { episode: 19, seconds: 36001, note: 'x', updatedAt: t }],
  ['video-note:19:a', { episode: 19, seconds: 1.5, note: 'x', updatedAt: t }],
  ['video-note:19:a', { episode: 19, seconds: 10, note: 'x'.repeat(1001), updatedAt: t }],
  ['section:19:10:10', { note: '分節筆記', updatedAt: t }],
  ['study-card:c1', { question: 'q' }],
].map(([key, value]) => ({ key, value, out: SM.validEntry(key, value), learning: R.validLearningEntry(key, value) }));

const L = {
  'lecture-mark:ch9-10:3:bm': { kind: 'bookmark', book: 'ch9-10', page: 3, updatedAt: t },
  'lecture-mark:ch7-8:12:z': hl('三方有祿可解', 50, 'green'),
  'lecture-mark:ch7-8:12:a': hl('忌星不怕', 6, 'yellow'),
  'lecture-mark:ch7-8:12:bm': { kind: 'bookmark', book: 'ch7-8', page: 12, note: '化忌', updatedAt: t },
  'lecture-mark:ch7-8:12:gone': hl('化忌在命宮', 18, 'pink', { deleted: true }),
  'lecture-mark:ch7-8:2:b': hl('化忌', 0, 'pink', { page: 2 }),
  'lecture-mark:ch7-8:12:bad': hl('化忌', 0, 'blue'),
  'video-note:20:b': { episode: 20, seconds: 5, note: '感情', updatedAt: t },
  'video-note:19:b': { episode: 19, seconds: 900, note: '後面', updatedAt: t },
  'video-note:19:a': { episode: 19, seconds: 610, note: '前面', updatedAt: t },
  'video-note:19:c': { episode: 19, seconds: 610, note: '刪掉', updatedAt: t, deleted: true },
  'section:19:10:10': { note: '分節筆記', updatedAt: t },
};
const keys = rows => rows.map(([k]) => k);
const order = {
  learning: L,
  marksOf: keys(SM.marksOf(L, 'ch7-8', 12)),
  allMarks: keys(SM.allMarks(L)),
  videoNotes: keys(SM.videoNotes(L)),
  videoNotes19: keys(SM.videoNotes(L, 19)),
};

// 合併：兩邊都有時較新者勝（含刪除墓碑）；只有一邊有的照舊帶入
const tNew = later.toISOString();
const local = {
  'lecture-mark:ch7-8:12:a': hl('忌星不怕', 6, 'yellow'),
  'lecture-mark:ch7-8:12:b': hl('三方四正', 40, 'green', { updatedAt: tNew }),
  'lecture-mark:ch7-8:12:c': hl('化忌', 0, 'pink'),
  'video-note:19:a': { episode: 19, seconds: 610, note: '本機', updatedAt: t },
  'video-note:19:only-local': { episode: 19, seconds: 1, note: '只有本機', updatedAt: t },
  'section:19:10:10': { note: '本機分節', updatedAt: t },
};
const incoming = {
  'lecture-mark:ch7-8:12:a': SM.removed(local['lecture-mark:ch7-8:12:a'], later),
  'lecture-mark:ch7-8:12:b': SM.removed(local['lecture-mark:ch7-8:12:b'], now),
  'lecture-mark:ch7-8:12:c': hl('化忌', 0, 'green'),
  'video-note:19:a': { episode: 19, seconds: 615, note: '匯入', updatedAt: tNew },
  'video-note:19:only-in': { episode: 19, seconds: 2, note: '只有匯入', updatedAt: t },
  'section:19:10:10': { note: '匯入分節', updatedAt: tNew },
};
const merge = { local, incoming, keep: R.mergeLearning(local, incoming, false), over: R.mergeLearning(local, incoming, true) };

const search = Object.entries(L).map(([key, value]) => ({ key, value, out: SM.searchEntry(key, value) }));
const index = O.index({ learning: L }, [], { 'section:19:10:10': '第 12 節 10:10' })
  .map(r => [r.kind, r.id, r.title, r.text, r.row.source || null]);

const create = {
  bookmark: SM.bookmark('ch7-8', 12, '  重看這頁 ', now),
  bookmarkEmpty: SM.bookmark('ch7-8', 12, '   ', now),
  highlight: SM.highlight(page, 'ch7-8', 12, ' 化忌在命宮 ', page.lastIndexOf('化忌在命宮'), 'pink', ' 第二處 ', now, 'h1'),
  highlightNear: SM.highlight(page, 'ch7-8', 12, '化忌在命宮', 0, 'purple', '', now, 'h2'),
  videoNote: SM.videoNote(19, 610, ' 化忌在命 ', now, 'v1'),
  removedHighlight: SM.removed(hl('化忌', 3, 'yellow', { note: '筆記' }), later),
  removedBookmark: SM.removed({ kind: 'bookmark', book: 'ch7-8', page: 12, note: 'x', updatedAt: t }, later),
  removedVideo: SM.removed({ episode: 19, seconds: 610, note: 'x', updatedAt: t }, later),
};
const errors = [
  () => SM.highlight(page, 'ch7-8', 12, '   ', 0, 'yellow', '', now, 'e'),
  () => SM.highlight(page, 'ch7-8', 12, '沒有這段', 0, 'yellow', '', now, 'e'),
  () => SM.highlight(page, 'ch7-8', 12, '化'.repeat(301), 0, 'yellow', '', now, 'e'),
  () => SM.videoNote(19, 10, '  ', now, 'e'),
  () => SM.videoNote(19, 36001, 'x', now, 'e'),
].map(f => { try { f(); return null; } catch (e) { return e.message; } });

const asText = SM.asText(L);
const fixture = { locate, segments, parseTime, formatTime, valid, order, merge, search, index, create, errors, asText };

// ---------------------------------------------------------------- 規則檢查（手算）
assert.deepEqual(locate[0].out, { status: 'ok', start: page.indexOf('化忌在命宮'), end: page.indexOf('化忌在命宮') + 5 });
assert.equal(locate[1].out.status, 'moved');
assert.equal(locate[1].out.start, page.indexOf('化忌在命宮'), '取離 hint 最近的一處');
assert.equal(locate[2].out.start, page.lastIndexOf('化忌在命宮'));
assert.equal(locate[3].out.start, page.lastIndexOf('化忌在命宮'));
assert.equal(locate[4].out.status, 'changed');
assert.equal(locate[5].out.status, 'changed');
assert.equal(segments[1].out.map(s => s[0]).join(''), page, '分段接起來就是原文');
assert.deepEqual(segments[1].out[1], ['忌星不怕', 'yellow']);
assert.deepEqual(segments[3].out.filter(s => s[1]).map(s => s[0]), ['忌星不怕，怕的是', '不知道'], '重疊時後一段從前一段結尾接著畫');
assert.deepEqual(segments[5].out, [[page, null]], '刪除的劃線不畫');
assert.deepEqual(segments[6].out, [['', null]]);
assert.deepEqual(Object.fromEntries(parseTime.map(([a, b]) => [String(a), b])), {
  '0:00': 0, '05:10': 310, '5:10': 310, '12:34': 754, '1:02:03': 3723, '10:00:00': 36000, '10:00:01': null, '99:59': 5999,
  '1:60:00': null, '12:60': null, ab: null, '': null, null: null, ' 03:04 ': 184, '123:45': 7425,
});
assert.deepEqual(formatTime.map(x => x[1]), ['00:00', '00:05', '01:05', '12:34', '59:59', '1:00:00', '1:02:03', '10:00:00']);
assert.deepEqual(valid.map(v => v.out), [true, true, false, false, true, false, false, false, false, false, false, true, false, false, false,
  true, false, true, false, false, false, false, null, null]);
assert.equal(valid.at(-1).learning, false, '複習卡仍走複習卡檢查');
assert.deepEqual(order.marksOf, ['lecture-mark:ch7-8:12:bm', 'lecture-mark:ch7-8:12:a', 'lecture-mark:ch7-8:12:z']);
assert.deepEqual(order.allMarks, ['lecture-mark:ch7-8:2:b', 'lecture-mark:ch7-8:12:bm', 'lecture-mark:ch7-8:12:a', 'lecture-mark:ch7-8:12:z', 'lecture-mark:ch9-10:3:bm']);
assert.deepEqual(order.videoNotes, ['video-note:19:a', 'video-note:19:b', 'video-note:20:b']);
assert.deepEqual(order.videoNotes19, ['video-note:19:a', 'video-note:19:b']);
for (const m of [merge.keep, merge.over]) {
  assert.equal(m['lecture-mark:ch7-8:12:a'].deleted, true, '較新的刪除勝過舊劃線');
  assert.equal(m['lecture-mark:ch7-8:12:b'].deleted, undefined, '較新的劃線勝過舊的刪除');
  assert.equal(m['video-note:19:a'].note, '匯入');
  assert.ok(m['video-note:19:only-local'] && m['video-note:19:only-in']);
}
assert.equal(merge.keep['lecture-mark:ch7-8:12:c'].color, P_gt(local['lecture-mark:ch7-8:12:c'], incoming['lecture-mark:ch7-8:12:c']), '同時間比 canonical');
assert.equal(merge.keep['section:19:10:10'].note, '本機分節', '其他鍵照舊：保留本機');
assert.equal(merge.over['section:19:10:10'].note, '匯入分節', '其他鍵照舊：以匯入為主');
assert.deepEqual(index.map(r => r[1]).sort(), ['lecture-mark:ch7-8:12:a', 'lecture-mark:ch7-8:12:bm', 'lecture-mark:ch7-8:12:z', 'lecture-mark:ch7-8:2:b',
  'lecture-mark:ch9-10:3:bm', 'section:19:10:10', 'video-note:19:a', 'video-note:19:b', 'video-note:20:b'], '跨資料搜尋：不列刪除與格式錯的');
assert.deepEqual(create.highlight, ['lecture-mark:ch7-8:12:h1', { kind: 'highlight', book: 'ch7-8', page: 12, quote: '化忌在命宮', start: page.lastIndexOf('化忌在命宮'), color: 'pink', note: '第二處', updatedAt: now.toISOString() }]);
assert.equal(create.highlightNear[1].color, 'yellow');
assert.equal(create.highlightNear[1].note, undefined);
assert.deepEqual(errors, ['請選取或輸入要劃線的文字', '這一頁找不到這段文字', '劃線文字最多 300 字', '請輸入筆記', '時間格式不正確']);
assert.equal(asText.split('\n').length, 1 + 5 + 3, '標題＋5 則講義＋3 則影片');
assert.ok(asText.includes('・講義 ch7-8 p12　劃線：忌星不怕'));
for (const r of Object.values(create).filter(x => !Array.isArray(x))) assert.ok(SM.validMark(r) || SM.validVideoNote(r), '墓碑格式有效');

function P_gt(a, b) {
  const P = require('./personal_data.js');
  return (P.canonical(b) > P.canonical(a) ? b : a).color;
}

// ---------------------------------------------------------------- 完整備份往返（PWA）：保留書籤劃線與墓碑，格式錯的擋下
{
  const B = require('./backup.js');
  const good = Object.fromEntries(Object.entries(L).filter(([k]) => k !== 'lecture-mark:ch7-8:12:bad'));
  const back = B.parseBackup(JSON.stringify(B.toBackup({ records: [], learning: good })));
  assert.equal(P_canon(back.learning), P_canon(good), '備份往返保留書籤、劃線、影片筆記與墓碑');
  const bad = JSON.stringify(B.toBackup({ records: [], learning: { ...good, 'video-note:19:x': { episode: 19, seconds: -1, note: 'x', updatedAt: t } } }));
  assert.throws(() => B.parseBackup(bad), /講義書籤或影片筆記格式不正確/);
}
function P_canon(v) { return require('./personal_data.js').canonical(v); }

// ---------------------------------------------------------------- 基準檔
const json = JSON.stringify(fixture, null, 1) + '\n';
if (process.argv.includes('--write')) {
  fs.writeFileSync(FX, json);
  console.log('已寫入 app/fixtures/study_marks.json');
} else {
  assert.equal(fs.readFileSync(FX, 'utf8'), json, '基準檔與目前結果不同（規則改了就 --write 重寫，並讓 App 測試跟上）');
}
console.log('study_marks_test: 全部通過');
