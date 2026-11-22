import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { create, JOURNAL, StorageError } = require('./storage.js');
const memory = (data = {}) => ({ data: { ...data }, getItem(k) { return this.data[k] ?? null; }, setItem(k, v) { this.data[k] = String(v); }, removeItem(k) { delete this.data[k]; } });
{
  const storage = memory({ 'ziwei.a': 'old-a', 'ziwei.b': 'old-b' });
  const disk = create(() => storage);
  const original = storage.setItem.bind(storage);
  storage.setItem = (k, v) => { if (k === 'ziwei.b' && v === 'new-b') throw new Error('QuotaExceededError'); original(k, v); };
  assert.throws(() => disk.batch({ 'ziwei.a': 'new-a', 'ziwei.b': 'new-b' }), StorageError);
  assert.equal(disk.read('ziwei.a'), 'old-a');
  assert.equal(disk.read('ziwei.b'), 'old-b');
  assert.equal(storage.getItem(JOURNAL), null);
  storage.setItem = () => { throw new Error('SecurityError'); };
  assert.throws(() => disk.write('ziwei.a', 'lost'), StorageError);
  assert.equal(disk.read('ziwei.a'), 'old-a');
}
{
  const storage = memory({ 'ziwei.a': 'half-written', [JOURNAL]: JSON.stringify([['ziwei.a', 'old'], ['ziwei.new', null]]) });
  storage.data['ziwei.new'] = 'partial';
  const disk = create(() => storage);
  assert.equal(disk.read('ziwei.a'), 'old');
  assert.equal(disk.recover(), true);
  assert.equal(storage.getItem('ziwei.a'), 'old');
  assert.equal(storage.getItem('ziwei.new'), null);
}
{
  const storage = memory({ 'ziwei.a': 'half-written', [JOURNAL]: JSON.stringify([['ziwei.a', 'old']]) });
  const original = storage.setItem.bind(storage);
  storage.setItem = () => { throw new Error('blocked'); };
  const disk = create(() => storage);
  assert.equal(disk.recover(), false);
  assert.equal(disk.read('ziwei.a'), 'old');
  assert.throws(() => disk.write('ziwei.other', 'no'), StorageError);
  storage.setItem = original;
  assert.equal(disk.recover(), true);
  disk.write('ziwei.a', 'committed');
  assert.equal(storage.getItem('ziwei.a'), 'committed');
}
{
  const handlers = {}, deleted = [], writes = [];
  const scope = 'https://example.test/ziwei/';
  const cache = { match: async (key) => String(key).endsWith('index.html') ? new Response('app-shell') : undefined,
    put: async (...args) => writes.push(args) };
  let fetchImpl = async () => new Response('', { status: 404 });
  const ctx = { URL, Response, self: { registration: { scope }, clients: { claim: async () => {} }, addEventListener: (name, fn) => { handlers[name] = fn; } },
    caches: { keys: async () => ['ziwei-%2Fziwei%2F-v1', 'ziwei-%2Fother%2F-v1', 'other-app-cache'], delete: async (k) => deleted.push(k), open: async () => cache },
    fetch: (...args) => fetchImpl(...args) };
  vm.runInNewContext(fs.readFileSync(new URL('./sw.js', import.meta.url), 'utf8'), ctx);
  let activate;
  handlers.activate({ waitUntil: (p) => { activate = p; } });
  await activate;
  assert.deepEqual(deleted, ['ziwei-%2Fziwei%2F-v1']);
  const invoke = (url, mode = 'cors') => {
    let result;
    handlers.fetch({ request: { method: 'GET', url, mode }, respondWith: (p) => { result = p; }, waitUntil: () => {} });
    return result;
  };
  assert.equal(invoke('https://external.test/a.js'), undefined);
  assert.equal((await invoke(scope + 'app.js')).status, 404);
  assert.equal(writes.length, 0);
  fetchImpl = async () => { throw new Error('offline'); };
  assert.equal((await invoke(scope + 'app.js')).type, 'error');
  assert.equal(await (await invoke(scope + 'nested', 'navigate')).text(), 'app-shell');
}
{
  const Z = require('./ziwei.js');
  const ai = require('./learn.js').make({ Z });
  const chart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
  const options = { chart, prompt: 'test', apiKey: 'test', chartDoc: 'test', timeoutMs: 20 };
  assert.match(await ai.askGemini({ ...options, fetch: () => new Promise(() => {}) }), /逾時/);
  assert.match(await ai.askGemini({ ...options, fetch: async () => ({ status: 200, text: () => new Promise(() => {}) }) }), /逾時/);
  const controller = new AbortController();
  const result = ai.askGemini({ ...options, timeoutMs: 1000, signal: controller.signal, fetch: () => new Promise(() => {}) });
  controller.abort();
  assert.match(await result, /取消/);
  const response = new Response('x'.repeat(50));
  assert.match(await ai.askGemini({ ...options, maxBytes: 10, fetch: async () => response }), /大小/);
}
// IndexedDB 大容量儲存：自動遷移、清空 localStorage 後還原、超量溢出、純 IDB 模式與寫入錯誤回復
{
  function makeFakeIdb(backing = new Map(), opts = {}) {
    return {
      open() {
        const req = {};
        queueMicrotask(() => {
          const db = {
            objectStoreNames: { contains: () => true },
            createObjectStore() {},
            transaction(_name, mode) {
              const tx = { oncomplete: null, onerror: null, onabort: null };
              const ops = [];
              tx.objectStore = () => ({
                getAll() {
                  const r = {};
                  queueMicrotask(() => {
                    r.result = [...backing.entries()].map(([k, v]) => ({ k, v }));
                    if (r.onsuccess) r.onsuccess();
                  });
                  return r;
                },
                put(obj) { ops.push(['put', obj.k, obj.v]); },
                delete(k) { ops.push(['del', k]); },
              });
              if (mode === 'readwrite') {
                queueMicrotask(() => {
                  if (opts.failWrite) {
                    tx.error = new Error('IDB QuotaExceeded');
                    if (tx.onerror) tx.onerror();
                    return;
                  }
                  for (const op of ops) {
                    if (op[0] === 'put') backing.set(op[1], op[2]);
                    else backing.delete(op[1]);
                  }
                  if (tx.oncomplete) tx.oncomplete();
                });
              }
              return tx;
            },
          };
          req.result = db;
          if (req.onupgradeneeded) req.onupgradeneeded();
          if (req.onsuccess) req.onsuccess();
        });
        return req;
      },
    };
  }

  const backing = new Map();
  const idbOpts = { failWrite: false };
  const fakeIdb = makeFakeIdb(backing, idbOpts);
  const ls = memory({ 'ziwei.history': '[{"name":"舊資料"}]', 'ziwei.geng': '大耕' });
  const errs = [];
  const disk1 = create(() => ls, (e) => errs.push(e), { indexedDB: fakeIdb, spillThresholdBytes: 64 });
  const h1 = await disk1.hydrate();
  assert.equal(h1.engine, 'hybrid');
  assert.equal(h1.migrated, 2);
  assert.equal(backing.get('ziwei.history'), '[{"name":"舊資料"}]');

  // 模擬超量資料撞到 localStorage QuotaExceededError -> 自動無痛溢出至 IndexedDB
  const bigValue = 'X'.repeat(120);
  const origSet = ls.setItem.bind(ls);
  ls.setItem = (k, v) => {
    if (String(v).length > 80) { const e = new Error('QuotaExceededError'); e.name = 'QuotaExceededError'; throw e; }
    origSet(k, v);
  };
  assert.equal(disk1.write('ziwei.big', bigValue), true);
  await disk1.flush();
  assert.equal(disk1.read('ziwei.big'), bigValue);
  assert.equal(backing.get('ziwei.big'), bigValue);
  assert.equal(errs.length, 0);

  // 模擬重開頁面且 localStorage 已被清空 -> hydrate() 從 IndexedDB 完整還原
  const emptyLs = memory({});
  const disk2 = create(() => emptyLs, (e) => errs.push(e), { indexedDB: fakeIdb, spillThresholdBytes: 64 });
  const h2 = await disk2.hydrate();
  assert.equal(h2.hydrated, 3);
  assert.equal(disk2.read('ziwei.history'), '[{"name":"舊資料"}]');
  assert.equal(disk2.read('ziwei.big'), bigValue);

  // 切換純 IndexedDB 大容量模式 -> 驗證並清理 localStorage，且失敗寫入會回復快取並通知錯誤
  const ls3 = memory({ 'ziwei.history': '[{"name":"甲"}]' });
  const disk3 = create(() => ls3, (e) => errs.push(e), { indexedDB: fakeIdb });
  await disk3.hydrate();
  const info3 = await disk3.enableIdbOnly();
  assert.equal(info3.engine, 'idb-only');
  assert.equal(ls3.getItem('ziwei.history'), null);
  assert.equal(disk3.read('ziwei.history'), '[{"name":"甲"}]');
  idbOpts.failWrite = true;
  disk3.write('ziwei.history', '[{"name":"寫不進去的資料"}]');
  await disk3.flush();
  assert.equal(errs.length, 1);
  assert.equal(disk3.read('ziwei.history'), '[{"name":"甲"}]');
}
console.log('PASS storage recovery, IndexedDB migration/spillover, cache isolation, AI timeout/cancellation/body limit');
