// 講解錄音時間軸（evaluateAt 對跑、ZIP 封裝與 IndexedDB/備份隔離測試）
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const LR = require('./lesson_recording.js');
const LS = require('./storage.js');
const BK = require('./backup.js');

// 1. 與 app/fixtures/lesson_recording.json 對跑（須與 Dart evaluateRecordingAt 0 差異）
const fixture = JSON.parse(readFileSync(new URL('../app/fixtures/lesson_recording.json', import.meta.url), 'utf8'));
const session = LR.sessionOf(fixture.session);
assert.ok(session, 'fixture session 應可解析');

for (const c of fixture.cases) {
  const f = LR.evaluateAt(session, c.atMs);
  assert.equal(f.palace, c.palace, `${c.name}: palace`);
  assert.equal(f.year, c.year, `${c.name}: year`);
  assert.equal(f.month, c.month, `${c.name}: month`);
  assert.equal(f.monthLeap, c.monthLeap === true, `${c.name}: monthLeap`);
  assert.equal(f.reveal, c.reveal, `${c.name}: reveal`);
  assert.equal(f.lessonStep, c.lessonStep, `${c.name}: lessonStep`);
  assert.deepEqual(f.hiddenLayers, c.hiddenLayers, `${c.name}: hiddenLayers`);
  assert.equal(f.strokes.length, c.strokeCount, `${c.name}: strokeCount`);
  if (c.firstStrokeEnd) {
    const pts = f.strokes[0].p;
    const last = pts[pts.length - 1];
    assert.ok(Math.abs(last[0] - c.firstStrokeEnd[0]) < 1e-4, `${c.name}: x=${last[0]}`);
    assert.ok(Math.abs(last[1] - c.firstStrokeEnd[1]) < 1e-4, `${c.name}: y=${last[1]}`);
  }
  assert.equal(f.laser != null, c.hasLaser === true, `${c.name}: hasLaser`);
  assert.ok(Math.abs(f.laserAlpha - c.laserAlpha) < 1e-3, `${c.name}: laserAlpha=${f.laserAlpha}`);
}

// 2. ZIP Store-mode 封裝驗證
const zip = LR.buildZipArchive({
  'timeline.json': new TextEncoder().encode(JSON.stringify(session)),
  'rec_fixture_001.m4a': new Uint8Array([1, 2, 3, 4, 5]),
  '../bad.txt': new Uint8Array([9]), // 應被略過
});
assert.deepEqual([...zip.slice(0, 4)], [0x50, 0x4b, 0x03, 0x04]);
const eocd = zip.slice(zip.length - 22);
assert.deepEqual([...eocd.slice(0, 4)], [0x50, 0x4b, 0x05, 0x06]);
const view = new DataView(zip.buffer, zip.byteOffset + zip.length - 22, 22);
assert.equal(view.getUint16(8, true), 2, '應只寫入 2 個合法檔案（略過 ..）');

// 3. Storage recordings 隔離與備份絕不包含錄音
const map = new Map();
const fakeLocal = {
  get length() { return map.size; },
  key: (i) => [...map.keys()][i] || null,
  getItem: (k) => (map.has(k) ? map.get(k) : null),
  setItem: (k, v) => map.set(k, String(v)),
  removeItem: (k) => map.delete(k),
};
const disk = LS.create(() => fakeLocal);
disk.write('ziwei.history', JSON.stringify([{ id: 'r1', name: '甲同學', date: '1990-07-12', time: '04:56', gender: '男' }]));
await disk.recPut({
  id: 'rec_01',
  recordId: 'r1',
  title: '分段錄音',
  createdAt: '2026-12-04T10:00:00Z',
  durationMs: 3200,
  mimeType: 'audio/webm',
  audioBlob: new Uint8Array([7, 8, 9]),
  timeline: session,
});
const list = await disk.recList('r1');
assert.equal(list.length, 1);
assert.equal((await disk.recGet('rec_01')).title, '分段錄音');

const backupJson = JSON.stringify(BK.toBackup(fakeLocal));
assert.ok(!backupJson.includes('rec_01'), '備份不可包含錄音 ID');
assert.ok(!backupJson.includes('audioBlob'), '備份不可包含音訊資料');
assert.ok(!backupJson.includes('timeline'), '備份不可包含時間軸');

await disk.recDelete('rec_01');
assert.equal((await disk.recList('r1')).length, 0);

console.log(`PASS lesson_recording_test (${fixture.cases.length} parity cases + zip + backup isolation)`);
