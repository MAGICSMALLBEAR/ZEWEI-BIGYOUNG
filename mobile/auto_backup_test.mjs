// PWA 本機自動還原點（方案 A）測試：7 天觸發、雜湊去重、保留 5 份輪替、刪除與還原格式
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const AB = require('./auto_backup.js');
const B = require('./backup.js');

function makeStore() {
  const mem = new Map();
  return (k, v) => {
    if (v === undefined) return mem.get(k) ?? null;
    mem.set(k, String(v));
    return true;
  };
}

function makeBackup(records) {
  return {
    format: B.FORMAT,
    schema: B.SCHEMA,
    createdAt: '2026-12-03T00:00:00.000Z',
    data: {
      records,
      settings: {},
      learning: {},
      events: [],
      partners: [],
      places: [],
      assessments: [],
      divinations: [],
    },
  };
}

const store = makeStore();
const empty = makeBackup([]);
assert.equal(AB.maybeRun(store, empty, { now: '2026-12-03T00:00:00Z' }), null, '空資料不建立還原點');

const b1 = makeBackup([{ id: 'r1', name: '甲', date: '1990-07-12', time: '08:00', gender: '男' }]);
const s1 = AB.maybeRun(store, b1, { now: '2026-12-01T00:00:00Z' });
assert.ok(s1 && s1.records === 1, '首次有資料應建立還原點');
assert.equal(AB.listSnapshots(store).length, 1);

// 3 天後即使有新盤，不到 7 天也不會自動建
const b2 = makeBackup([
  { id: 'r1', name: '甲', date: '1990-07-12', time: '08:00', gender: '男' },
  { id: 'r2', name: '乙', date: '1992-01-02', time: '10:00', gender: '女' },
]);
assert.equal(AB.maybeRun(store, b2, { now: '2026-12-04T00:00:00Z' }), null, '未滿 7 天不觸發');

// 8 天後但內容與 b1 相同（若沒改資料）→ 不重複建
assert.equal(AB.maybeRun(store, b1, { now: '2026-12-09T00:00:00Z' }), null, '內容未變動不重複建立');

// 8 天後且內容有變動 → 自動建立
const s2 = AB.maybeRun(store, b2, { now: '2026-12-09T00:00:00Z' });
assert.ok(s2 && s2.records === 2, '滿 7 天且資料有變動應建立');

// 手動連續建立到超過 5 份，應只保留最近 5 份
for (let i = 3; i <= 7; i++) {
  AB.createSnapshot(store, makeBackup([{ id: 'r' + i, name: 'P' + i, date: '1990-01-01', time: '00:00', gender: '男' }]), {
    now: `2026-12-${String(10 + i).padStart(2, '0')}T00:00:00Z`,
  });
}
const list = AB.listSnapshots(store);
assert.equal(list.length, 5, '最多只保留最近 5 份');
assert.equal(list[0].backup.data.records[0].id, 'r7');

// 還原點內容可被 backup.js parseBackup 正確解析
const parsed = B.parseBackup(JSON.stringify(list[0].backup));
assert.equal(parsed.kind, 'full');
assert.equal(parsed.records[0].id, 'r7');

// 刪除與關閉開關
AB.deleteSnapshot(store, list[0].id);
assert.equal(AB.listSnapshots(store).length, 4);
AB.setEnabled(store, false);
assert.equal(AB.maybeRun(store, b1, { now: '2027-01-01T00:00:00Z' }), null, '關閉開關後不應自動建立');

console.log('PASS auto_backup_test (PWA 本機自動還原點)');
