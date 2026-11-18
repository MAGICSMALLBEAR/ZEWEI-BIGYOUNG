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
console.log('PASS storage recovery, cache isolation, AI timeout/cancellation/body limit');
