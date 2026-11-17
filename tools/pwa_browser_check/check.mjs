// PWA 真瀏覽器檢查（手動執行，不在 run_tests.py 內）：teachers.js 延遲載入、宮位面板等待教材、新版提示橫條。
// 用法：node tools/pwa_browser_check/check.mjs [瀏覽器路徑]
// 會把 mobile/ 複製到暫存資料夾再測（測試會改 sw.js 版號）；測試伺服器故意延遲 teachers.js 2.5 秒模擬慢網路。
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
setTimeout(() => { console.log('GLOBAL TIMEOUT'); process.exit(1); }, 120000);
const here = path.dirname(fileURLToPath(import.meta.url));
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ziwei-pwa-'));
const www = path.join(tmp, 'www');
if (path.dirname(path.resolve(tmp)) !== path.resolve(os.tmpdir()) || !path.basename(tmp).startsWith('ziwei-pwa-')) throw new Error('unexpected temporary directory');
// 不用 fs.cpSync：Node 24 在 Windows 中文路徑下會無訊息結束（exit 127）
const copyDir = (from, to) => {
  fs.mkdirSync(to, { recursive: true });
  for (const e of fs.readdirSync(from, { withFileTypes: true })) {
    if (e.isDirectory()) copyDir(path.join(from, e.name), path.join(to, e.name));
    else fs.writeFileSync(path.join(to, e.name), fs.readFileSync(path.join(from, e.name)));
  }
};
copyDir(path.join(here, '..', '..', 'mobile'), www);
const chromePath = process.argv[2] || ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Google/Chrome/Application/chrome.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome'].find((p) => fs.existsSync(p));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const srv = spawn(process.execPath, [path.join(here, 'serve.mjs'), www, '8765'], { stdio: 'inherit' });
const prof = path.join(tmp, 'profile');
const ch = spawn(chromePath, ['--headless=new', '--remote-debugging-port=9333', '--user-data-dir=' + prof, '--no-first-run', 'about:blank'], { stdio: 'ignore' });
let ws, id = 0; const pend = {};
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend[i] = res; ws.send(JSON.stringify({ id: i, method, params })); setTimeout(() => rej(new Error('timeout ' + method + ' ' + JSON.stringify(params).slice(0, 120))), 25000); });
const ev = async (expr) => (await send('Runtime.evaluate', { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
const results = [];
const check = (name, ok, extra = '') => { results.push(ok); console.log((ok ? 'PASS ' : 'FAIL ') + name + (extra ? '  ' + extra : '')); };
try {
  console.log('start'); await sleep(3000);
  const tabs = await (await fetch('http://127.0.0.1:9333/json')).json();
  ws = new WebSocket(tabs.find((t) => t.type === 'page').webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r)); console.log('ws open');
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend[d.id]) { pend[d.id](d); delete pend[d.id]; } };
  await send('Runtime.enable'); await send('Page.enable');
  const go = async () => { await send('Page.navigate', { url: 'http://127.0.0.1:8765/index.html' }); await sleep(250); };

  // 1. 一開頁：沒有同步載入 teachers.js；馬上點宮位 → 先顯示「載入中」，載完自動換成三師說法
  await go();
  const early = await ev(`new Promise(r => { const t = () => document.querySelector('.cell') ? r({ teachers: !!window.TEACHERS, tag: [...document.scripts].some(s => /teachers\.js/.test(s.src)) }) : setTimeout(t, 20); t(); })`);
  check('啟動時未載入 teachers.js', early && early.teachers === false && early.tag === false, JSON.stringify(early));
  const ph = await ev(`(() => { const cells = [...document.querySelectorAll('.cell')]; cells[0].click(); return new Promise(r => setTimeout(() => { cells[0].click(); setTimeout(() => r({ loading: !!document.getElementById('tchLoading'), teachers: !!window.TEACHERS, sheet: (document.getElementById('sheet')||{}).style?.display }), 300); }, 450)); })()`);
  check('教材未就緒時宮位面板顯示「載入中」', ph && ph.loading === true, JSON.stringify(ph));
  const after = await ev(`new Promise(r => { let n = 0; const t = () => (window.TEACHERS || ++n > 150) ? setTimeout(() => r({ teachers: !!window.TEACHERS, loading: !!document.getElementById('tchLoading'), tch: document.querySelectorAll('.tch').length, waited: n * 100 }), 200) : setTimeout(t, 100); t(); })`);
  check('載完後占位換成三師說法', after.teachers && !after.loading && after.tch > 0, JSON.stringify(after));
  const perf = await ev(`(() => { const t = performance.getEntriesByType('resource').find(e => /teachers\.js/.test(e.name)); const nav = performance.getEntriesByType('navigation')[0]; return { teachersStart: t && Math.round(t.startTime), domContentLoaded: Math.round(nav.domContentLoadedEventEnd) }; })()`);
  check('teachers.js 在 DOMContentLoaded 之後才下載', perf.teachersStart > perf.domContentLoaded, JSON.stringify(perf));

  // 2. 第一次安裝 SW 不跳提示
  await sleep(1500);
  await go(); await sleep(1500);
  const ctl = await ev(`({ controlled: !!navigator.serviceWorker.controller, bar: !!document.getElementById('updateBar') })`);
  check('SW 接手、第一次安裝不顯示新版提示', ctl.controlled && !ctl.bar, JSON.stringify(ctl));

  // 3. 改 sw.js 版號 → 檢查更新 → 出現提示；按重新整理 → 提示消失
  const ancient = await ev(`(() => { document.getElementById('date').value='1600-01-01'; document.getElementById('time').value='12:00'; document.getElementById('place').value=''; document.getElementById('year').value='2026'; document.getElementById('form').dispatchEvent(new Event('submit', {bubbles:true,cancelable:true})); return {year:document.getElementById('year').value,hint:document.getElementById('hint').textContent,cells:document.querySelectorAll('.cell').length}; })()`);
  check('1600 年古例可排盤並回到出生農曆年', ancient.year === '1599' && ancient.cells === 12 && ancient.hint.includes('歷代官曆'), JSON.stringify(ancient));
  const multi = await ev(`(() => { document.getElementById('schoolBtn').click(); document.getElementById('schTwin').value='3'; document.getElementById('schChildhood').value='小限'; document.getElementById('schMultiPalace').value='夫妻'; document.getElementById('schTwin').dispatchEvent(new Event('change')); return {child:localStorage.getItem('ziwei.childhood'),palace:localStorage.getItem('ziwei.multipleBirthPalace'),center:document.getElementById('center').textContent}; })()`);
  check('第三胎立極與童限設定可操作並保存', multi.child === '小限' && multi.palace === '夫妻' && multi.center.includes('第 3 胎') && multi.center.includes('起運前小限'));
  const swp = www + '/sw.js';
  const beforeSw = fs.readFileSync(swp, 'utf8');
  const beforeCache = /const CACHE = '([^']+)'/.exec(beforeSw)[1];
  const nextCache = beforeCache + '-test';
  fs.writeFileSync(swp, beforeSw.replace("'" + beforeCache + "'", "'" + nextCache + "'"));
  await ev(`navigator.serviceWorker.getRegistration().then(r => r.update())`);
  const bar = await ev(`new Promise(r => { let n = 0; const t = () => document.getElementById('updateBar') ? r(document.getElementById('updateBar').textContent) : (++n > 400 ? r(null) : setTimeout(t, 50)); t(); })`);
  check('部署新版後出現「有新版本」提示', !!bar && bar.includes('有新版本'), String(bar));
  await ev(`document.getElementById('updateReload').click()`); await sleep(5000);
  const re = await ev(`({ bar: !!document.getElementById('updateBar'), cache: caches.keys() })`);
  const keys = await ev(`caches.keys().then(k => k.filter(x => x.startsWith('ziwei')))`);
  check('按重新整理後提示消失、只剩新快取', !re.bar && keys.length === 1 && keys[0] === nextCache, JSON.stringify(keys));
} catch (e) { console.log('ERROR', e); results.push(false); }
finally { ch.kill(); srv.kill(); setTimeout(() => fs.rmSync(tmp, { recursive: true, force: true, maxRetries: 5 }), 1000); }
setTimeout(() => process.exit(results.every(Boolean) ? 0 : 1), 1500);
console.log(results.every(Boolean) ? 'ALL PASS' : 'SOME FAILED');
