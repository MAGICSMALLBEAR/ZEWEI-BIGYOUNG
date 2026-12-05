// PWA 真瀏覽器檢查（手動執行，不在 run_tests.py 內）：teachers.js 延遲載入、宮位面板等待教材、新版提示橫條。
// 用法：node tools/pwa_browser_check/check.mjs [瀏覽器路徑]
// 會把 mobile/ 複製到暫存資料夾再測（測試會改 sw.js 版號）；測試伺服器故意延遲 teachers.js 2.5 秒模擬慢網路。
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const deadline = setTimeout(() => { console.log('GLOBAL TIMEOUT'); process.exit(1); }, 120000);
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
if (!chromePath) throw new Error('No Chrome/Edge available for browser verification');
const srv = spawn(process.execPath, [path.join(here, 'serve.mjs'), www, '0'], { stdio: ['ignore', 'pipe', 'inherit'], windowsHide: true });
let serverPort;
srv.stdout.on('data', (data) => { const match = /PORT:(\d+)/.exec(String(data)); if (match) serverPort = Number(match[1]); });
const prof = path.join(tmp, 'profile');
const ch = spawn(chromePath, ['--headless=new', ...(process.env.CI ? ['--no-sandbox'] : []), '--remote-debugging-port=0', '--user-data-dir=' + prof, '--no-first-run', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'], windowsHide: true });
let browserError = '';
ch.stderr.on('data', (data) => { browserError = (browserError + data).slice(-2000); });
ch.on('error', (e) => { browserError = e.message; });
let ws, id = 0; const pend = {};
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend[i] = res; ws.send(JSON.stringify({ id: i, method, params })); setTimeout(() => rej(new Error('timeout ' + method + ' ' + JSON.stringify(params).slice(0, 120))), 25000); });
const ev = async (expr) => (await send('Runtime.evaluate', { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
const results = [];
const check = (name, ok, extra = '') => { results.push(ok); console.log((ok ? 'PASS ' : 'FAIL ') + name + (extra ? '  ' + extra : '')); };
try {
  console.log('start');
  const portFile = path.join(prof, 'DevToolsActivePort');
  for (let n = 0; n < 150 && (!serverPort || !fs.existsSync(portFile)); n++) {
    if (ch.exitCode !== null) throw new Error('Browser exited: ' + browserError);
    await sleep(200);
  }
  if (!serverPort || !fs.existsSync(portFile)) throw new Error('Browser/server did not start: ' + browserError);
  const debugPort = Number(fs.readFileSync(portFile, 'utf8').split('\n')[0]);
  const tabs = await (await fetch(`http://127.0.0.1:${debugPort}/json`)).json();
  ws = new WebSocket(tabs.find((t) => t.type === 'page').webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r)); console.log('ws open');
  // CSP 違規：瀏覽器主控台的安全訊息（跨換頁累積）＋頁內 securitypolicyviolation 事件
  const cspLog = [];
  ws.onmessage = (m) => {
    const d = JSON.parse(m.data);
    if (d.id && pend[d.id]) { pend[d.id](d); delete pend[d.id]; return; }
    const text = d.method === 'Log.entryAdded' ? d.params.entry.text : '';
    if (/Content Security Policy/i.test(text || '')) cspLog.push(text.slice(0, 240));
  };
  await send('Runtime.enable'); await send('Page.enable'); await send('Log.enable');
  await send('Page.addScriptToEvaluateOnNewDocument', { source: "window.__cspViolations = []; document.addEventListener('securitypolicyviolation', (e) => window.__cspViolations.push(e.violatedDirective + ' ' + e.blockedURI + ' ' + (e.sourceFile || '') + ':' + (e.lineNumber || 0)));" });
  const go = async () => { await send('Page.navigate', { url: `http://127.0.0.1:${serverPort}/index.html` }); await sleep(250); };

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
  // T3：排盤由 Dart 引擎編譯版提供（CSP 下可執行），農曆直排仍為手寫版；盤面與手寫版相同
  const eng = await ev(`(() => { const c = Ziwei.chartFromSolar({ y: 1990, m: 7, d: 12, h: 8, mi: 30 }, '男'); return { engine: Ziwei.engine, dart: typeof window.ziweiDartEngine, lunarHand: !String(Ziwei.chartFromLunar).includes('engine('), ming: c.palaces[c.mingIndex].stars.join(','), bureau: c.bureau, cells: document.querySelectorAll('.cell').length }; })()`);
  check('排盤引擎為 Dart 編譯版（ziwei_dart.js）且盤面正常', eng && eng.engine === 'dart' && eng.dart === 'function' && eng.lunarHand && eng.bureau === '土五局' && eng.ming === '天相,天喜,地劫,咸池' && eng.cells === 12, JSON.stringify(eng));

  // 2. 第一次安裝 SW 不跳提示
  await sleep(1500);
  await go(); await sleep(1500);
  const ctl = await ev(`({ controlled: !!navigator.serviceWorker.controller, bar: !!document.getElementById('updateBar') })`);
  check('SW 接手、第一次安裝不顯示新版提示', ctl.controlled && !ctl.bar, JSON.stringify(ctl));

  // 占卦走正式 HTML 入口與 SW，檢查數字輸入、存檔和重開後的兩派對照。
  const zigua = await ev(`(async () => {
    const click = (act, value) => document.querySelector('[data-act="' + act + '"]' +
      (value ? '[data-v="' + value + '"]' : '')).click();
    document.querySelector('#dock [data-g="2"]').click();
    document.querySelector('[data-tool="divineBtn"]').click();
    click('zgMethod', 'number');
    document.getElementById('zgQ').value = '瀏覽器占卦測試';
    const number = document.getElementById('zgNum');
    number.value = '789';
    number.dispatchEvent(new Event('input'));
    const steps = document.getElementById('zgSteps').textContent;
    click('zgCast');
    for (let i = 0; !document.querySelector('[data-zg="board"]') && i < 100; i++)
      await new Promise(resolve => setTimeout(resolve, 50));
    const board = () => document.querySelector('[data-zg="board"]').innerHTML;
    const original = board();
    click('zgSave');
    click('dsSave');
    click('zgRecords');
    click('dvOpen');
    click('dvBoard');
    click('zgCompare');
    const result = {
      steps, sameBoard: board() === original,
      twoReadings: document.querySelectorAll('[data-zg^="reading-"]').length === 2,
      cached: !!await caches.match(new URL('zigua.js', location.href)),
    };
    document.getElementById('close').click();
    return result;
  })()`);
  check('真瀏覽器可起卦、重開原卦比較兩派，並快取新版引擎',
    zigua?.steps === '789 → 24 → 6，從子位數到巳' && zigua.sameBoard && zigua.twoReadings && zigua.cached, JSON.stringify(zigua));

  // 大耕命盤起卦（進階班 p16）：只在大耕版；用目前盤面的命盤，運限官祿宮起卦（2026 流年官祿在戌）並存檔、重開
  const natalCast = await ev(`(async () => { let step = 'start'; try {
    const click = (act, value) => { step = act + ' ' + (value == null ? '' : value); document.querySelector('[data-act="' + act + '"]' + (value != null ? '[data-v="' + value + '"]' : '')).click(); };
    const has = (sel) => !!document.querySelector(sel);
    document.querySelector('#dock [data-g="2"]').click();
    document.querySelector('[data-tool="divineBtn"]').click();
    click('zgSchool', 'jian');
    const jianHasNatal = has('[data-act="zgMethod"][data-v="natal"]');
    click('zgSchool', 'dageng');
    click('zgMethod', 'natal');
    document.getElementById('zgQ').value = '瀏覽器命盤起卦測試';
    click('zgNatalMode', 'career');
    click('zgNatalLayer', '流年');
    document.getElementById('zgNatalYear').value = '2026';
    click('zgCast');
    if (has('[data-act="zgRepeatGo"]')) click('zgRepeatGo');
    for (let i = 0; !has('[data-zg="reading-dageng"]') && i < 100; i++) await new Promise(r => setTimeout(r, 50));
    const methodText = (document.querySelector('[data-zg="method"]') || {}).textContent || '';
    const reading = (document.querySelector('[data-zg="reading-dageng"]') || {}).textContent || '';
    click('zgSave');
    click('dsSave');
    click('zgRecords');
    const rec = [...document.querySelectorAll('[data-act="dvOpen"]')].find((b) => b.textContent.includes('瀏覽器命盤起卦測試'));
    if (rec) rec.click();
    if (has('[data-act="dvBoard"]')) click('dvBoard');
    const reopened = (document.querySelector('[data-zg="method"]') || {}).textContent || '';
    document.getElementById('close').click();
    return { jianHasNatal, methodText, checks: reading.includes('檢查（'), overlay: reading.includes('流年四化（丙干）'), reopened };
  } catch (e) { return { error: String(e), step, sheet: (document.getElementById('sheetContent') || {}).textContent?.slice(0, 300) }; } })()`);
  check('真瀏覽器大耕命盤起卦：只在大耕版，運限官祿宮起卦（2026 流年官祿在戌），存檔後可重開',
    natalCast && !natalCast.error && !natalCast.jianHasNatal && natalCast.methodText.includes('運限官祿宮起卦：2026年的流年官祿宮（戌），卦盤命宮在戌') &&
    natalCast.checks && natalCast.overlay && natalCast.reopened.includes('卦盤命宮在戌'), JSON.stringify(natalCast));

  // 紫微牌卡「內外雙主星」（《超準紫微牌 1》p016）：感情桃花外顯夫妻、內心官祿；想的數字決定洗幾次；不挑牌直接抽 5 張與合論
  const innerOuter = await ev(`(async () => {
    const wait = async (fn) => { for (let i = 0; !fn() && i < 100; i++) await new Promise(r => setTimeout(r, 50)); return fn(); };
    const sheet = () => document.getElementById('sheetContent');
    document.querySelector('#dock [data-g="2"]').click();
    document.querySelector('[data-tool="cardsBtn"]').click();
    sheet().querySelector('.card-spread-tab[data-m="innerOuter"]').click();
    sheet().querySelector('.card-topic-btn[data-t="感情桃花"]').click();
    const hint = (sheet().querySelector('[data-zc-inner-outer]') || {}).textContent || '';
    const times = document.getElementById('cardTimes');
    times.value = '7';
    times.dispatchEvent(new Event('input'));
    document.getElementById('cardQuickBtn').click();
    await wait(() => sheet().querySelector('[data-zc-inner-outer-summary]'));
    const h = sheet().innerHTML;
    const result = {
      hint: hint.includes('外顯看夫妻宮、內心看官祿宮'),
      tabCount: (sheet().querySelector('.card-spread-tab[data-m="innerOuter"]') || {}).textContent || '',
      times: (sheet().querySelector('[data-zc-times]') || {}).textContent || '',
      thumbs: (h.match(/data-zc-thumb="/g) || []).length,
      summary: (sheet().querySelector('[data-zc-inner-outer-summary]') || {}).textContent || '',
    };
    document.getElementById('close').click();
    return result;
  })()`);
  check('真瀏覽器內外雙主星：外顯夫妻、內心官祿，洗 7 次、抽 5 張並出現合論',
    innerOuter?.hint && innerOuter.tabCount.includes('5張') && innerOuter.times.includes('7 次') && innerOuter.thumbs === 5 &&
    innerOuter.summary.includes('外顯（夫妻宮）') && innerOuter.summary.includes('內心（官祿宮）'), JSON.stringify(innerOuter));

  // 畫筆（0.71.0）：真 Pointer Events 畫飛化箭頭（吸附宮位、四化標籤）、雷射筆約 2 秒淡掉、只用觸控筆時手指不畫、觸控筆照畫
  const annoCase = await ev(`(async () => {
    const sleep = (ms) => new Promise(r => setTimeout(r, ms));
    const grid = document.getElementById('grid');
    grid.scrollIntoView({ block: 'center' });
    document.querySelector('#zoomBar [data-z="draw"]').click();
    const layer = document.getElementById('annoLayer');
    const bar = () => document.getElementById('drawBar');
    const pick = (draw, v) => bar().querySelector('[data-draw="' + draw + '"]' + (v != null ? '[data-v="' + v + '"]' : '')).click();
    const at = (c, r) => { const g = grid.getBoundingClientRect(); return [g.left + g.width * (c + 0.5) / 4, g.top + g.height * (r + 0.5) / 4]; };
    const stroke = (from, to, type, id) => {
      const opt = (p) => ({ clientX: p[0], clientY: p[1], pointerId: id, pointerType: type, bubbles: true, cancelable: true, isPrimary: true });
      layer.dispatchEvent(new PointerEvent('pointerdown', opt(from)));
      for (let i = 1; i <= 4; i++) layer.dispatchEvent(new PointerEvent('pointermove', opt([from[0] + (to[0] - from[0]) * i / 4, from[1] + (to[1] - from[1]) * i / 4])));
      layer.dispatchEvent(new PointerEvent('pointerup', opt(to)));
    };
    const count = (re) => (layer.innerHTML.match(re) || []).length;
    pick('tool', 'fly'); pick('hua', '權');
    stroke(at(0, 0), at(3, 2), 'mouse', 11);
    const fly = { label: layer.innerHTML.includes('>權</text>'), color: layer.innerHTML.includes('#7a209e') };
    pick('tool', 'laser');
    stroke(at(0, 3), at(2, 3), 'mouse', 12);
    const laserOn = layer.innerHTML.includes('stroke-opacity="0.28"');
    // 雷射筆約 1.2 秒後開始淡出；機器忙時計時器會延後，最多等 5 秒
    let laserOff = false;
    for (let t = 0; t < 50 && !laserOff; t++) { await sleep(t < 20 ? 120 : 100); laserOff = !layer.innerHTML.includes('stroke-opacity="0.28"'); }
    pick('stylus');
    pick('tool', 'pen');
    const before = count(/<polyline/g);
    stroke(at(1, 0), at(2, 0), 'touch', 13);
    const fingerNoDraw = count(/<polyline/g) === before;
    stroke(at(1, 0), at(2, 0), 'pen', 14);
    const penDraws = count(/<polyline/g) === before + 1;
    const stylusHint = bar().textContent.includes('手指一指捲動');
    pick('stylus');
    const layersRow = !!bar().querySelector('[data-draw="layerAdd"]') && !!bar().querySelector('[data-draw="layer"][data-v="0"]');
    pick('done');
    // 0.75.0：筆跡回放控制列（播放／暫停、單步、倍速、結束）
    document.querySelector('#zoomBar [data-z="annoReplay"]').click();
    const replayBarOn = !!document.getElementById('annoReplayBar');
    bar().querySelector('[data-draw="rpNext"]').click();
    const replayStatus = document.getElementById('annoReplayStatus')?.textContent || '';
    bar().querySelector('[data-draw="rpSpeed"][data-v="2"]').click();
    bar().querySelector('[data-draw="rpClose"]').click();
    const replayBarOff = !document.getElementById('annoReplayBar');
    return { fly, laserOn, laserOff, fingerNoDraw, penDraws, stylusHint, layersRow, replayBarOn, replayStatus, replayBarOff, stylusPref: JSON.parse(localStorage.getItem('ziwei.prefs') || '{}').annoStylusOnly };
  })()`);
  check('真瀏覽器畫筆：飛化箭頭吸附宮位與四化標籤、雷射筆約 2 秒淡掉、只用觸控筆時手指不畫、觸控筆照畫、圖層列、筆跡回放',
    annoCase?.fly?.label && annoCase.fly.color && annoCase.laserOn && annoCase.laserOff && annoCase.fingerNoDraw && annoCase.penDraws &&
    annoCase.stylusHint && annoCase.layersRow && annoCase.replayBarOn && annoCase.replayStatus.includes('筆') && annoCase.replayBarOff &&
    annoCase.stylusPref === false, JSON.stringify(annoCase));

  // 3. 改 sw.js 版號 → 檢查更新 → 出現提示；按重新整理 → 提示消失
  const ancient = await ev(`(() => { document.getElementById('date').value='1600-01-01'; document.getElementById('time').value='12:00'; document.getElementById('place').value=''; document.getElementById('year').value='2026'; document.getElementById('form').dispatchEvent(new Event('submit', {bubbles:true,cancelable:true})); return {year:document.getElementById('year').value,hint:document.getElementById('hint').textContent,cells:document.querySelectorAll('.cell').length}; })()`);
  check('1600 年古例可排盤並回到出生農曆年', ancient.year === '1599' && ancient.cells === 12 && ancient.hint.includes('歷代官曆'), JSON.stringify(ancient));
  const multi = await ev(`(() => { document.getElementById('schoolBtn').click(); document.getElementById('schTwin').value='3'; document.getElementById('schChildhood').value='小限'; document.getElementById('schMultiPalace').value='夫妻'; document.getElementById('schTwin').dispatchEvent(new Event('change')); return {child:localStorage.getItem('ziwei.childhood'),palace:localStorage.getItem('ziwei.multipleBirthPalace'),center:document.getElementById('center').textContent}; })()`);
  check('第三胎立極與童限設定可操作並保存', multi.child === '小限' && multi.palace === '夫妻' && multi.center.includes('第 3 胎') && multi.center.includes('起運前小限'));
  const failedSave = await ev(`(() => {
    document.getElementById('close').click();
    document.getElementById('saveBtn').click();
    document.getElementById('svName').value = 'browser-save-retry';
    window.__beforeSave = localStorage.getItem('ziwei.history');
    window.__storageWrite = Storage.prototype.setItem;
    Storage.prototype.setItem = () => { throw new DOMException('full', 'QuotaExceededError'); };
    document.querySelector('[data-act="svSave"]').click();
    return { same: localStorage.getItem('ziwei.history') === window.__beforeSave,
      input: document.getElementById('svName').value, warning: !!document.getElementById('storageWarning'),
      message: document.getElementById('hint').textContent, open: document.getElementById('sheet').classList.contains('open') };
  })()`);
  check('儲存空間不足時保留表單與資料並顯示錯誤', failedSave.same && failedSave.input === 'browser-save-retry' && failedSave.warning && failedSave.open && failedSave.message.includes('未儲存'), JSON.stringify(failedSave));
  const retrySave = await ev(`(() => {
    Storage.prototype.setItem = window.__storageWrite;
    document.querySelector('[data-act="svSave"]').click();
    return JSON.parse(localStorage.getItem('ziwei.history')).some(r => r.saved && r.name === 'browser-save-retry');
  })()`);
  check('解除儲存限制後可在原表單重試', retrySave === true);
  const schoolComparison = await ev(`(() => {
    document.getElementById('close').click();
    document.getElementById('date').value='1990-07-12'; document.getElementById('time').value='13:45'; document.getElementById('place').value='';
    document.getElementById('form').dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
    const before=localStorage.getItem('ziwei.geng');
    document.querySelector('#dock [data-g="1"]').click(); document.querySelector('[data-tool="schoolCompareBtn"]').click();
    document.getElementById('compareField').value='chartMode'; document.getElementById('compareField').dispatchEvent(new Event('change'));
    document.getElementById('compareValue').value='地盤'; document.getElementById('compareValue').dispatchEvent(new Event('change'));
    document.getElementById('schoolPresetName').value='瀏覽器方案'; document.querySelector('[data-act="schoolPresetSave"]').click();
    return {unchanged:localStorage.getItem('ziwei.geng')===before,diff:document.getElementById('sheetContent').textContent.includes('宮名'),preset:JSON.parse(localStorage.getItem('ziwei.appExtra')).settings.schoolPresets[0].name};
  })()`);
  check('門派比較先預覽宮星差異並可另存方案', schoolComparison.unchanged && schoolComparison.diff && schoolComparison.preset === '瀏覽器方案', JSON.stringify(schoolComparison));
  const boundaryComparison = await ev(`(() => {
    document.getElementById('close').click(); document.querySelector('#dock [data-g="1"]').click(); document.querySelector('[data-tool="boundaryBtn"]').click();
    const count=document.querySelectorAll('[data-act="boundaryPick"]').length;
    const before=document.getElementById('time').value;
    document.querySelector('[data-act="boundaryPick"][data-v="2"]').click();
    const unchanged=document.getElementById('time').value===before;
    document.querySelector('[data-act="boundaryApply"]').click();
    return {count,unchanged,after:document.getElementById('time').value};
  })()`);
  check('時辰比較保留原輸入直到明確套用', boundaryComparison.count === 3 && boundaryComparison.unchanged && boundaryComparison.after === '15:01', JSON.stringify(boundaryComparison));
  const batchManagement = await ev(`(() => {
    document.querySelector('#dock [data-g="4"]').click(); document.querySelector('[data-tool="batchLibraryBtn"]').click();
    document.querySelector('[data-act="batchAll"]').click();
    document.getElementById('batchCategory').value='瀏覽器批次'; document.getElementById('batchAdd').value='研究';
    document.querySelector('[data-act="batchApply"]').click();
    return JSON.parse(localStorage.getItem('ziwei.history')).filter(r=>r.saved).every(r=>r.category==='瀏覽器批次' && r.tags.includes('研究'));
  })()`);
  check('真瀏覽器批次分類與標籤可保存', batchManagement === true);
  await ev(`(() => {
    document.getElementById('close').click(); document.querySelector('#dock [data-g="3"]').click(); document.querySelector('[data-tool="aiBtn"]').click();
    document.querySelector('[data-act="aiTab"][data-v="gemini"]').click();
    document.getElementById('aiKey').value='browser-test-only'; document.getElementById('aiRefs').checked=false; document.getElementById('aiInsights').checked=true;
    document.getElementById('aiQ').value='瀏覽器快照測試';
    window.__realFetch=window.fetch;
    window.__aiWire=[];
    window.fetch=(url,options)=>{
      if (!String(url).includes('generativelanguage.googleapis.com')) return window.__realFetch(url,options);
      window.__aiWire.push(JSON.parse(options.body).contents);
      return Promise.resolve(new Response(JSON.stringify({candidates:[{content:{parts:[{text:'快照測試回答'}]}}]}),{status:200}));
    };
    document.querySelector('[data-act="aiAsk"]').click();
  })()`);
  await ev(`new Promise(resolve=>{let n=0;const poll=()=>document.querySelector('[data-act="aiSaveSnapshot"]')?resolve(true):++n>100?resolve(false):setTimeout(poll,50);poll();})`);
  const privacy = await ev(`(() => {
    const insights=document.getElementById('aiInsights');insights.checked=false;insights.dispatchEvent(new Event('change'));
    document.getElementById('aiQ').value='改用新脈絡';document.querySelector('[data-act="aiPreview"]').click();
    const preview=document.getElementById('aiPreviewOut').textContent;
    const before=window.__aiWire.length, previousVisible=document.getElementById('aiOut').textContent.includes('瀏覽器快照測試');
    document.querySelector('[data-act="aiAsk"]').click();
    return {preview:preview.includes('改用新脈絡')&&!preview.includes('瀏覽器快照測試'),before,previousVisible,
      fresh:window.__aiWire[1]?.length===1 && !JSON.stringify(window.__aiWire[1]).includes('瀏覽器快照測試')};
  })()`);
  check('真瀏覽器 AI 預覽留在本機，關閉附帶資料後只送新脈絡',privacy.preview && privacy.before===1 && privacy.previousVisible && privacy.fresh,JSON.stringify(privacy));
  const snapshots = await ev(`(() => {
    window.fetch=window.__realFetch; document.querySelector('[data-act="aiSaveSnapshot"]').click();
    document.getElementById('close').click(); document.querySelector('#dock [data-g="4"]').click(); document.querySelector('[data-tool="snapshotsBtn"]').click();
    document.querySelector('[data-act="snapOpen"]').click(); document.getElementById('snapshotOutcome').value='應驗'; document.getElementById('snapshotNote').value='真瀏覽器回驗'; document.querySelector('[data-act="snapSaveReview"]').click();
    const s=JSON.parse(localStorage.getItem('ziwei.appExtra')).snapshots[0];
    document.getElementById('time').value='08:00'; document.getElementById('form').dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
    document.querySelector('[data-act="snapOpen"]').click(); document.querySelector('[data-act="snapEvents"]').click();
    return {answer:s.answer,review:s.review.status,note:s.review.note,keyLeaked:JSON.stringify(s).includes('browser-test-only'),preserved:document.getElementById('time').value==='08:00' && document.getElementById('sheetContent').textContent.includes('快照當時命盤'),effectiveBirth:s.effectiveBirth};
  })()`);
  check('AI 快照保存原回答、回驗且排除金鑰', snapshots.answer === '快照測試回答' && snapshots.review === '應驗' && snapshots.note === '真瀏覽器回驗' && !snapshots.keyLeaked && snapshots.preserved && !!snapshots.effectiveBirth, JSON.stringify(snapshots));
  const recovery = await ev(`(() => {
    document.getElementById('close').click(); document.getElementById('saveBtn').click(); document.getElementById('svName').value='瀏覽器回收測試'; document.querySelector('[data-act="svSave"]').click();
    document.getElementById('saveBtn').click(); document.querySelector('[data-act="svDelete"]').click(); document.querySelector('[data-act="svDelete"]').click();
    const extra=JSON.parse(localStorage.getItem('ziwei.appExtra'));
    const removed=extra.recovery.find(r=>r.type==='delete' && r.before?.name==='瀏覽器回收測試' && r.state==='deleted');
    const missing=!JSON.parse(localStorage.getItem('ziwei.history')).some(r=>r.id===removed.key);
    document.getElementById('close').click();document.querySelector('#dock [data-g="4"]').click();document.querySelector('[data-tool="recoveryBtn"]').click();
    const entries=extra.recovery.filter(r=>['deleted','active'].includes(r.state)).sort((a,b)=>b.at.localeCompare(a.at));
    document.querySelector('[data-act="orgRestore"][data-v="'+entries.findIndex(r=>r.id===removed.id)+'"]').click();
    return {missing,restored:JSON.parse(localStorage.getItem('ziwei.history')).some(r=>r.id===removed.key),state:JSON.parse(localStorage.getItem('ziwei.appExtra')).recovery.find(r=>r.id===removed.id).state};
  })()`);
  check('真瀏覽器刪除命盤後可從回收桶復原', recovery.missing && recovery.restored && recovery.state==='restored',JSON.stringify(recovery));
  await ev(`(() => {document.getElementById('close').click();document.querySelector('#dock [data-g="4"]').click();document.querySelector('[data-tool="unifiedSearchBtn"]').click();})()`);
  await ev(`new Promise(resolve=>{let n=0;const poll=()=>document.getElementById('orgQuery')?resolve(true):++n>100?resolve(false):setTimeout(poll,50);poll();})`);
  const unified = await ev(`(() => {
    document.getElementById('orgQuery').value='大耕'; document.getElementById('orgKind').value='教材';
    document.querySelector('[data-act="orgSearch"]').click();
    document.querySelector('[data-act="orgPage"][data-v="1"]').click();
    document.querySelector('[data-act="orgPage"][data-v="2"]').click();
    const paged=document.getElementById('sheetContent').textContent.includes('第 3／') && document.querySelectorAll('[data-act="orgHit"]').length>0;
    document.getElementById('orgQuery').value='快照測試回答';document.getElementById('orgKind').value='AI 快照';document.getElementById('orgPerson').value='';document.querySelector('[data-act="orgSearch"]').click();
    const count=document.querySelectorAll('[data-act="orgHit"]').length;document.querySelector('[data-act="orgHit"]').click();
    return {paged,count,original:document.getElementById('sheetContent').textContent.includes('快照測試回答'),schedule:!!document.querySelector('[data-act="snapSchedule"]')};
  })()`);
  check('真瀏覽器跨資料搜尋可直達指定 AI 快照',unified.count===1 && unified.original && unified.schedule,JSON.stringify(unified));
  check('真瀏覽器跨資料搜尋可翻到第 100 筆以後',unified.paged);
  const followup = await ev(`(async () => {
    document.querySelector('[data-act="snapSchedule"]').click();document.getElementById('orgDue').value=ZiweiOrganizer.today();document.getElementById('orgTaskNote').value='瀏覽器待回驗';document.getElementById('orgTaskState').value='open';document.querySelector('[data-act="orgScheduleSave"]').click();
    const before=JSON.parse(localStorage.getItem('ziwei.appExtra'));
    const create=URL.createObjectURL, click=HTMLAnchorElement.prototype.click;
    let calendar;
    try {
      URL.createObjectURL=blob=>{calendar=blob;return create(blob);}; HTMLAnchorElement.prototype.click=()=>{};
      document.querySelector('[data-act="orgCalendar"]').click();
    } finally { URL.createObjectURL=create; HTMLAnchorElement.prototype.click=click; }
    const ics=calendar ? await calendar.text() : '';
    // 待辦清單依到期日排序，腳本資料另有一筆較晚到期的待辦；先以筆記搜尋只留剛新增的這筆再點完成
    document.getElementById('orgTaskQuery').value='瀏覽器待回驗';document.querySelector('[data-act="orgTaskFilter"]').click();
    const reminder=document.getElementById('reviewHint').textContent.includes('到期回驗');document.querySelector('[data-act="orgTaskDone"]').click();
    const after=JSON.parse(localStorage.getItem('ziwei.appExtra'));
    const scheduled=(before.followups||[]).find(f=>f.note==='瀏覽器待回驗');
    const updated=(after.followups||[]).find(f=>f.note==='瀏覽器待回驗');
    return {due:scheduled?.due,reminder,done:updated?.state,answer:after.snapshots[0].answer,cleared:!document.getElementById('reviewHint').textContent.includes('到期回驗'),
      calendar:ics.includes('BEGIN:VEVENT') && ics.includes('TRIGGER;RELATED=START:PT9H0M') && !ics.includes('瀏覽器待回驗')};
  })()`);
  check('真瀏覽器回驗到期提醒及完成待辦不改原回答',followup.reminder && followup.done==='done' && followup.answer==='快照測試回答' && followup.cleared,JSON.stringify(followup));
  check('真瀏覽器匯出回驗行事曆含提醒而無私人筆記',followup.calendar);
  const researchFixture = fs.readFileSync(path.join(here, '..', '..', 'app', 'fixtures', 'research_features.json'), 'utf8');
  await ev('window.__researchFixture=' + researchFixture);
  const timeline = await ev(`(() => {
    const data=window.__researchFixture;
    data.learning['study-card:c1'].due=ZiweiOrganizer.today();
    localStorage.setItem('ziwei.history',JSON.stringify(data.records.map(ZiweiBackup.toPwaRecord)));
    localStorage.setItem('ziwei.learning',JSON.stringify(data.learning));
    localStorage.setItem('ziwei.appExtra',JSON.stringify({events:data.events,snapshots:data.snapshots,followups:data.followups}));
    window.__researchClick=act=>document.querySelector('[data-act="'+act+'"]').click();
    window.__researchTool=(group,id)=>{
      document.getElementById('close').click(); document.querySelector('#dock [data-g="'+group+'"]').click();
      document.querySelector('[data-tool="'+id+'"]').click();
    };
    __researchTool(4,'researchTimelineBtn');
    const field=document.getElementById('researchProfile');field.value='duplicate';field.dispatchEvent(new Event('change'));
    const body=document.getElementById('sheetContent').textContent;
    __researchClick('timelineStats');
    const stats=document.getElementById('sheetContent').textContent;
    return {rows:['農曆 5 月','後續核對','工作發展','大限'].every(s=>body.includes(s))&&!body.includes('另一人的事件'),
      stats:stats.includes('test-model')&&stats.includes('部分應驗 1')};
  })()`);
  check('跨年度時間軸依人物呈現事件、快照、待辦與人工統計',timeline?.rows&&timeline?.stats,JSON.stringify(timeline));
  const report = await ev(`(async () => {
    __researchTool(4,'integratedReportBtn');
    const profile=document.getElementById('researchProfile'); profile.value='duplicate'; profile.dispatchEvent(new Event('change'));
    const year=document.getElementById('reportYear'); year.value='2026'; year.dispatchEvent(new Event('change'));
    document.querySelector('input[data-report="snapshots"][value="a1"]').checked=true;
    document.querySelector('input[data-report="topics"]').checked=true;
    __researchClick('reportPreview');
    const text=document.querySelector('#sheetContent pre').textContent;
    const create=URL.createObjectURL, click=HTMLAnchorElement.prototype.click;
    let captured;
    try {
      URL.createObjectURL=blob=>{ captured=blob; return create(blob); };
      HTMLAnchorElement.prototype.click=()=>{};
      __researchClick('reportTxt');
    } finally { URL.createObjectURL=create; HTMLAnchorElement.prototype.click=click; }
    return {masked:text.includes('命盤：某君')&&!text.includes('1990-07-12')&&!text.includes('來源筆記'),
      chapters:text.includes('流年主題')&&text.includes('既有回答'), same:captured && await captured.text()===text};
  })()`);
  check('整合報告逐項選快照與主題，預覽遮蔽且與匯出相同',report?.masked&&report?.chapters&&report?.same,JSON.stringify(report));
  const card = await ev(`(async () => {
    __researchTool(3,'studyCardsBtn'); __researchClick('studyReveal');
    const answer=document.getElementById('sheetContent').textContent.includes('自訂答案');
    __researchClick('studyWrong');
    const filter=document.getElementById('studyFilter');filter.value='錯題本';filter.dispatchEvent(new Event('change'));
    const stored=JSON.parse(localStorage.getItem('ziwei.learning'))['study-card:c1'];
    const listed=document.getElementById('sheetContent').textContent.includes('主星例題');
    __researchClick('studyChoose');
    for(let i=0;i<40&&!document.querySelector('[data-act="studyPick"]');i++) await new Promise(r=>setTimeout(r,50));
    const pick=document.querySelector('[data-act="studyPick"]');
    if (pick) {
      pick.click(); document.getElementById('studyQuestion').value='教材新卡';
      document.getElementById('studyAnswer').value='確認過的答案'; __researchClick('studySave');
    }
    const learning=Object.values(JSON.parse(localStorage.getItem('ziwei.learning')));
    return {answer,listed,added:learning.some(c=>c.question==='教材新卡'&&c.source&&c.answer==='確認過的答案'),
      saved:stored.mistakes===1&&stored.lastResult==='wrong'&&stored.due>ZiweiOrganizer.today()};
  })()`);
  check('教材複習可確認來源建卡，答錯後寫入錯題本及下次日期',card?.added&&card?.answer&&card?.listed&&card?.saved,JSON.stringify(card));
  const csv = await ev(`(async () => {
    __researchTool(4,'chartDataToolsBtn'); document.getElementById('csvInput').value=window.__researchFixture.csv;
    __researchClick('csvPreview');
    for(let i=0;i<40&&!document.querySelector('[data-act="csvCommit"]');i++) await new Promise(r=>setTimeout(r,75));
    const preview=document.getElementById('sheetContent').textContent;
    const unchanged=JSON.parse(localStorage.getItem('ziwei.history')).length===3;
    if (!document.querySelector('[data-act="csvCommit"]')) return {preview};
    __researchClick('csvCommit');
    const history=JSON.parse(localStorage.getItem('ziwei.history'));
    const extra=JSON.parse(localStorage.getItem('ziwei.appExtra'));
    return {lists:preview.includes('可匯入 2 筆，略過 3 筆'),unchanged,
      imported:history.length===5&&history.some(r=>r.name==='丙'&&r.hourUnknown)&&extra.places.some(p=>p.offsetMinutes===330)};
  })()`);
  check('CSV 逐列驗證後匯入有效列，保留固定時差與未知時辰',csv?.lists&&csv?.unchanged&&csv?.imported,JSON.stringify(csv));
  const merge = await ev(`(() => {
    __researchClick('compareGroup'); document.getElementById('mergeConfirmed').checked=true; __researchClick('mergeConfirm');
    const history=JSON.parse(localStorage.getItem('ziwei.history'));
    const extra=JSON.parse(localStorage.getItem('ziwei.appExtra'));
    const kept=history.find(r=>r.id==='retain'), archived=extra.snapshots.find(s=>s.id==='a1');
    return {kept:kept.notes.includes('來源筆記')&&!history.some(r=>r.id==='duplicate'),
      related:archived.profile==='retain'&&archived.input.time==='05:05'&&extra.events.find(e=>e.id==='e1').profile==='retain',
      undo:extra.recovery.some(r=>r.key==='duplicate'&&r.mergedInto==='retain')};
  })()`);
  check('手動合併命盤保留筆記、移轉關聯與快照原始生辰',merge?.kept&&merge?.related&&merge?.undo,JSON.stringify(merge));
  const ocr = await ev(`(async () => {
    __researchTool(4,'chartOcrBtn');
    const modal=document.getElementById('chartOcrModal');
    if(!modal||modal.style.display!=='flex') return {opened:false};
    modal.querySelector('#coSample').click();
    const apply=modal.querySelector('#coApply'), text=modal.textContent;
    const verified=text.includes('盤面驗證')&&text.includes('閏五月二十')&&!apply.disabled&&apply.textContent==='套用排盤';
    apply.click();
    const v=(id)=>document.getElementById(id).value;
    return {opened:true,verified,closed:modal.style.display==='none',
      filled:v('date')==='1990-07-12'&&v('time')==='04:56'&&v('gender')==='男'&&v('place')==='',
      hint:document.getElementById('hint').textContent.includes('「範例」')};
  })()`);
  check('他家命盤匯入：範例文字驗證一致、套用後填入生辰並取消出生地校正',ocr?.opened&&ocr?.verified&&ocr?.closed&&ocr?.filled&&ocr?.hint,JSON.stringify(ocr));
  const ocrAi = await ev(`(async () => {
    let applied = null, sent = null;
    const c = Ziwei.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
    const json = JSON.stringify({ center: '姓名：截圖君\\n陽曆：1990年7月12日 04:56\\n陽男',
      palaces: c.palaces.map((p) => ({ branch: p.zhi, name: p.name, stars: p.stars.filter((s) => Ziwei.MAIN_STARS.includes(s)) })), unreadable: '' });
    const fakeFetch = async (url, init) => {
      sent = { url, headers: init.headers, body: JSON.parse(init.body) };
      return new Response(JSON.stringify({ content: [{ type: 'text', text: json }], stop_reason: 'end_turn' }), { status: 200 });
    };
    const api = ChartOcr.openModal({ ai: { provider: 'anthropic', apiKey: 'browser-test-only' }, fetch: fakeFetch, onApply: (r) => { applied = r; } });
    const canvas = document.createElement('canvas'); canvas.width = 2400; canvas.height = 1200;
    const ctx = canvas.getContext('2d'); ctx.fillStyle = '#abc'; ctx.fillRect(0, 0, 2400, 1200);
    const blob = await new Promise((r) => canvas.toBlob(r, 'image/png'));
    const okLoad = await api.loadImage(new File([blob], 'shot.png', { type: 'image/png' }));
    const thumb = !!document.querySelector('#coThumb');
    const dims = api.state.image && [api.state.image.width, api.state.image.height];
    await api.recognize();
    const text = document.getElementById('chartOcrModal').textContent;
    const img = sent && sent.body.messages[0].content[0];
    const verified = text.includes('AI 讀到 12 宮、14 顆主星') && text.includes('盤面驗證') && document.getElementById('coText').value.includes('截圖君');
    document.getElementById('coApply').click();
    return { okLoad, thumb, dims, url: sent && sent.url, imgType: img && img.type + ':' + img.source.media_type,
      browserHeader: sent && sent.headers['anthropic-dangerous-direct-browser-access'], verified, applied };
  })()`);
  check('他家命盤截圖：真瀏覽器縮圖、送 Claude 照抄、各宮主星驗證後套用',
    ocrAi?.okLoad && ocrAi?.thumb && ocrAi?.dims?.[0] === 1600 && ocrAi?.dims?.[1] === 800 && ocrAi?.url === 'https://api.anthropic.com/v1/messages' &&
    ocrAi?.imgType === 'image:image/jpeg' && ocrAi?.browserHeader === 'true' && ocrAi?.verified && ocrAi?.applied?.date === '1990-07-12' && ocrAi?.applied?.verified,
    JSON.stringify(ocrAi));
  const listText = await ev(`(async () => {
    __researchTool(4,'chartDataToolsBtn');
    __researchClick('listOcr');
    const modal=document.getElementById('chartListModal');
    if(!modal||modal.style.display!=='flex') return {opened:false};
    modal.querySelector('#clText').value='清單甲 男 1987年6月15日 12:37 無\\n清單乙 女 2001年2月30日 1:30 無';
    modal.querySelector('#clParse').click();
    const apply=modal.querySelector('#clApply');
    const blocked=apply.disabled && modal.textContent.includes('缺國曆日期');
    const date=modal.querySelector('[data-row="1"] [data-f="date"]');
    date.value='2001-02-28'; date.dispatchEvent(new Event('input'));
    const cat=modal.querySelector('[data-row="0"] [data-f="category"]'); cat.value='朋友'; cat.dispatchEvent(new Event('change'));
    const enabled=!apply.disabled && apply.textContent.includes('2 筆');
    apply.click();
    for(let i=0;i<40&&!document.querySelector('[data-act="csvCommit"]');i++) await new Promise(r=>setTimeout(r,75));
    const csv=document.getElementById('csvInput')?.value||'';
    return {opened:true,blocked,enabled,closed:modal.style.display==='none',
      preview:document.getElementById('sheetContent').textContent.includes('可匯入 2 筆，略過 0 筆'),
      csv:csv.includes('清單甲,1987-06-15,12:37,男,,,,,朋友,截圖匯入,')&&csv.includes('清單乙,2001-02-28,01:30,女,,,,,其他,截圖匯入,')};
  })()`);
  check('命例清單整批辨識：貼文字、修正錯誤列、逐筆分類後帶入批次匯入預覽',
    listText?.opened && listText?.blocked && listText?.enabled && listText?.closed && listText?.preview && listText?.csv, JSON.stringify(listText));
  const listAi = await ev(`(async () => {
    let csv = null, calls = 0;
    const replies = [
      { rows: [{ name: '截圖甲', gender: '男', birth: '1987年6月15日 12:37', note: '無', unsure: [] },
        { name: '截圖乙', gender: '女', birth: '1970年9月23日 2:30', note: '無', unsure: ['name'] }], unreadable: '' },
      { rows: [{ name: '截圖乙', gender: '女', birth: '1970年9月23日 2:30', note: '無', unsure: [] },
        { name: '截圖丙', gender: '男', birth: '2001年7月14日 15:55', note: '無', unsure: [] }], unreadable: '' },
    ];
    const fakeFetch = async () => new Response(JSON.stringify({ content: [{ type: 'text', text: JSON.stringify(replies[calls++]) }], stop_reason: 'end_turn' }), { status: 200 });
    const api = ChartListImport.openModal({ ai: { provider: 'anthropic', apiKey: 'browser-test-only' }, categories: ['家人', '朋友'], fetch: fakeFetch, onApply: (t) => { csv = t; } });
    const canvas = document.createElement('canvas'); canvas.width = 600; canvas.height = 900;
    canvas.getContext('2d').fillRect(0, 0, 600, 900);
    const blob = await new Promise((r) => canvas.toBlob(r, 'image/png'));
    for (let i = 0; i < 2; i++) await api.loadImage(new File([blob], 'list' + i + '.png', { type: 'image/png' }));
    const modal = document.getElementById('chartListModal');
    const button = modal.querySelector('#clAi').textContent;
    await api.recognize();
    const text = modal.textContent;
    modal.querySelector('#clBulkCat').value = '家人'; modal.querySelector('#clBulkCat').dispatchEvent(new Event('change'));
    modal.querySelector('#clBulkApply').click();
    modal.querySelector('#clApply').click();
    return { calls, button, merged: text.includes('新增 3 筆（1 筆與前面重複'), unsure: text.includes('AI 看不清楚：姓名'),
      rows: csv && csv.trim().split('\\r\\n').slice(1) };
  })()`);
  check('命例清單截圖：兩張截圖送 AI、重疊列略過、整批分類後帶出 CSV',
    listAi?.calls === 2 && listAi?.button?.includes('2 張') && listAi?.merged && listAi?.unsure &&
    JSON.stringify(listAi?.rows) === JSON.stringify(['截圖甲,1987-06-15,12:37,男,,,,,家人,截圖匯入,', '截圖乙,1970-09-23,02:30,女,,,,,家人,截圖匯入,', '截圖丙,2001-07-14,15:55,男,,,,,家人,截圖匯入,']),
    JSON.stringify(listAi));
  const v38 = await ev(`(async () => {
    // 1. 精確節氣交界比較（2026-02-04 04:00 立春前2分）
    document.getElementById('close').click();
    document.getElementById('date').value='2026-02-04'; document.getElementById('time').value='04:00'; document.getElementById('place').value='';
    document.getElementById('form').dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
    document.querySelector('#dock [data-g="1"]').click(); document.querySelector('[data-tool="boundaryBtn"]').click();
    document.querySelector('[data-act="boundaryMode"][data-v="term"]').click();
    const termText = document.getElementById('sheetContent').textContent;
    const termBtn = document.querySelector('[data-act="termLichun"]');
    if (termBtn) termBtn.click();
    const lichunOn = document.getElementById('sheetContent').textContent.includes('☑');
    // 2. 整合報告範本儲存與套用
    __researchTool(4,'integratedReportBtn');
    document.querySelector('input[data-report="topics"]').checked=true;
    document.getElementById('reportTplName').value='瀏覽器常用範本';
    __researchClick('reportTplSave');
    const tplSaved = document.getElementById('sheetContent').textContent.includes('瀏覽器常用範本');
    // 3. 教材複習卡編輯／排程／封存
    __researchTool(3,'studyCardsBtn');
    const filt = document.getElementById('studyFilter'); filt.value='全部'; filt.dispatchEvent(new Event('change'));
    __researchClick('studyEdit');
    document.getElementById('studyIntervals').value='2,5,10';
    __researchClick('studyUpdate');
    const ivText = document.getElementById('sheetContent').textContent.includes('間隔 2/5/10天');
    __researchClick('studyArchive');
    const filt2 = document.getElementById('studyFilter'); filt2.value='已封存'; filt2.dispatchEvent(new Event('change'));
    const archivedVisible = document.getElementById('sheetContent').textContent.includes('解除封存');
    // 4. 密碼加密備份（WebCrypto AES-256-GCM）匯出與錯誤密碼／正確密碼解密
    const create=URL.createObjectURL, click=HTMLAnchorElement.prototype.click;
    let encBlob;
    try {
      URL.createObjectURL=blob=>{ encBlob=blob; return create(blob); };
      HTMLAnchorElement.prototype.click=()=>{};
      __researchTool(4,'exportEncryptedBtn');
      document.getElementById('encPass').value='v38-browser-pw';
      document.getElementById('encPass2').value='v38-browser-pw';
      document.querySelector('[data-act="encExportGo"]').click();
      for(let i=0;i<80&&!encBlob;i++) await new Promise(r=>setTimeout(r,50));
    } finally { URL.createObjectURL=create; HTMLAnchorElement.prototype.click=click; }
    const encText = encBlob ? await encBlob.text() : '';
    const isEnc = ZiweiBackupCrypto.isEncrypted(encText);
    const encIterOk = isEnc && JSON.parse(encText).iterations === 300000;
    let wrongKind = '', decOk = false;
    try { await ZiweiBackupCrypto.decryptBackup(encText, 'wrong-pw'); } catch (e) { wrongKind = e.kind || ''; }
    if (isEnc) {
      const plain = await ZiweiBackupCrypto.decryptBackup(encText, 'v38-browser-pw');
      const restored = ZiweiBackup.parseBackup(plain);
      decOk = restored.kind === 'full' && restored.records.some(r => r.id === 'retain') &&
        restored.snapshots.some(s => s.id === 'a1' && s.answer === '既有回答');
    }
    // 5. PWA 本機自動還原點（方案 A）：立即建立並出現在備份狀態清單
    __researchTool(4, 'backupStatusBtn');
    document.querySelector('[data-act="autoSnapNow"]').click();
    const autoSnapOk = document.getElementById('sheetContent').textContent.includes('已建立本機還原點') &&
      ZiweiAutoBackup.listSnapshots((k) => localStorage.getItem(k)).length >= 1;
    document.getElementById('close').click();
    return { term: termText.includes('最近交節：立春') && termText.includes('2026-02-04 04:02'), lichunOn, tplSaved, ivText, archivedVisible, isEnc, encIterOk, wrongKind, decOk, autoSnapOk };
  })()`);
  check('真瀏覽器精確節氣交界比較顯示立春 04:02 並可切換立春換年預覽', v38?.term && v38?.lichunOn, JSON.stringify(v38));
  check('真瀏覽器整合報告範本保存與複習卡自訂間隔／封存皆正常', v38?.tplSaved && v38?.ivText && v38?.archivedVisible, JSON.stringify(v38));
  check('真瀏覽器 WebCrypto 密碼加密備份（300,000 迭代）可匯出、拒錯密碼、正確解密並建立本機還原點', v38?.isEnc && v38?.encIterOk && v38?.wrongKind === 'wrongPassword' && v38?.decOk && v38?.autoSnapOk, JSON.stringify(v38));
  const pcalUi = await ev(`(async () => {
    document.getElementById('perpetualCalBtn').click();
    const hero = !!document.getElementById('pcalSolarHero');
    const houTl = !!document.getElementById('pcalHouTl');
    const bgStyle = document.querySelector('#pcalSolarHero .pcal-hero-bg')?.style?.backgroundImage || '';
    const mode = document.getElementById('pcalBannerMode');
    mode.value = 'minimal'; mode.dispatchEvent(new Event('change'));
    const minimalOk = document.getElementById('pcalSolarHero')?.classList.contains('minimal') && !document.querySelector('#pcalSolarHero .pcal-hero-bg');
    const mode2 = document.getElementById('pcalBannerMode');
    mode2.value = 'full'; mode2.dispatchEvent(new Event('change'));
    document.querySelector('[data-pcal-tab="1"]').click();
    const ytlCount = document.querySelectorAll('#pcalYearTl [data-pcal-term-idx]').length;
    document.querySelector('#pcalYearTl [data-pcal-term-idx="21"]').click();
    const previewOk = document.getElementById('pcalTermPreview')?.textContent?.includes('立春');
    const thumbOk = document.querySelectorAll('#pcalRoot img.pcal-thumb').length === 24;
    document.getElementById('close').click();
    return { hero, houTl, bgHasWebp: bgStyle.includes('.webp'), minimalOk, ytlCount, previewOk, thumbOk };
  })()`);
  check('真瀏覽器萬年曆節氣風景橫幅、三候進度軸與四季 24 節氣時間軸正常',
    pcalUi?.hero && pcalUi?.houTl && pcalUi?.bgHasWebp && pcalUi?.minimalOk && pcalUi?.ytlCount === 24 && pcalUi?.previewOk && pcalUi?.thumbOk,
    JSON.stringify(pcalUi));
  const encyTextsUi = await ev(`(async () => {
    const encN = window.CLASSICAL_ENCYCLOPEDIA?.patterns?.length || 0;
    const bookN = window.CLASSICAL_TEXTS?.books?.length || 0;
    document.querySelector('#dock [data-g="3"]').click();
    document.querySelector('[data-tool="encyclopediaBtn"]').click();
    await new Promise((r) => setTimeout(r, 80));
    const hasHome = document.getElementById('sheetContent').textContent.includes('古籍原典閱讀');
    document.getElementById('encyGoTexts')?.click();
    const textsOk = document.getElementById('sheetContent').textContent.includes('太微賦');
    document.getElementById('encyBackHub')?.click();
    document.getElementById('encyGoClassics')?.click();
    document.getElementById('encyModeTable')?.click();
    const tableOk = document.getElementById('sheetContent').textContent.includes('定富局');
    document.getElementById('close').click();
    return { encN, bookN, hasHome, textsOk, tableOk };
  })()`);
  check('真瀏覽器紫微百科載入 114 格、3 部古籍原典閱讀與四張格表正常',
    encyTextsUi?.encN === 114 && encyTextsUi?.bookN === 3 && encyTextsUi?.hasHome && encyTextsUi?.textsOk && encyTextsUi?.tableOk,
    JSON.stringify(encyTextsUi));
  const idbSwitch = await ev(`(async () => {
    await window.__ziweiDisk.flush();
    const beforeInfo = window.__ziweiDisk.info();
    const afterInfo = await window.__ziweiDisk.enableIdbOnly();
    const lsEmpty = localStorage.getItem('ziwei.history') === null;
    return { idbReady: beforeInfo.idbReady, engine: afterInfo.engine, lsEmpty, keys: afterInfo.keys };
  })()`);
  await go();
  await ev(`new Promise(r => { let n = 0; const t = () => (window.__ziweiDisk && window.__ziweiDisk.info().engine === 'idb-only' && document.querySelector('.cell')) ? r(true) : (++n > 100 ? r(false) : setTimeout(t, 50)); t(); })`);
  const idbReload = await ev(`(() => {
    const info = window.__ziweiDisk.info();
    const raw = window.__ziweiDisk.read('ziwei.history');
    const hist = raw ? JSON.parse(raw) : [];
    return { engine: info.engine, lsStillEmpty: localStorage.getItem('ziwei.history') === null, restoredCount: hist.length };
  })()`);
  check('真瀏覽器 IndexedDB 純大容量模式可遷移、清空 localStorage 並重整完整還原',
    idbSwitch?.idbReady && idbSwitch?.engine === 'idb-only' && idbSwitch?.lsEmpty &&
    idbReload?.engine === 'idb-only' && idbReload?.lsStillEmpty && idbReload?.restoredCount >= 3,
    JSON.stringify({ idbSwitch, idbReload }));
  const cspPage = await ev(`window.__cspViolations || null`);
  check('整段操作沒有 CSP 違規', Array.isArray(cspPage) && cspPage.length === 0 && cspLog.length === 0, JSON.stringify({ cspPage, cspLog }));
  await ev(`caches.open('other-app-cache')`);
  const swp = www + '/sw.js';
  const beforeSw = fs.readFileSync(swp, 'utf8');
  const beforeCache = /const VERSION = '([^']+)'/.exec(beforeSw)[1];
  const nextCache = beforeCache + '-test';
  fs.writeFileSync(swp, beforeSw.replace("'" + beforeCache + "'", "'" + nextCache + "'"));
  await ev(`navigator.serviceWorker.getRegistration().then(r => r.update())`);
  const bar = await ev(`new Promise(r => { let n = 0; const t = () => document.getElementById('updateBar') ? r(document.getElementById('updateBar').textContent) : (++n > 400 ? r(null) : setTimeout(t, 50)); t(); })`);
  check('部署新版後出現「有新版本」提示', !!bar && bar.includes('有新版本'), String(bar));
  await ev(`document.getElementById('updateReload').click()`); await sleep(5000);
  const re = await ev(`({ bar: !!document.getElementById('updateBar'), cache: caches.keys() })`);
  const keys = await ev(`caches.keys().then(k => k.filter(x => x.startsWith('ziwei')))`);
  check('按重新整理後提示消失、只剩新快取', !re.bar && keys.length === 1 && keys[0].endsWith('-' + nextCache), JSON.stringify(keys));
  check('更新保留其他應用快取', await ev(`caches.has('other-app-cache')`) === true);
} catch (e) { console.log('ERROR', e); results.push(false); }
finally {
  if (ws) ws.close();
  await Promise.all([ch, srv].map(async (child) => {
    if (child.exitCode !== null || child.signalCode !== null) return;
    const closed = new Promise((resolve) => child.once('close', resolve));
    child.kill();
    await Promise.race([closed, sleep(5000)]);
  }));
  try { fs.rmSync(tmp, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); }
  catch (e) { if (e.code === 'EPERM' || e.code === 'EBUSY') console.warn('Temporary browser files remain locked:', tmp); else throw e; }
  clearTimeout(deadline);
}
setTimeout(() => process.exit(results.every(Boolean) ? 0 : 1), 1500);
console.log(results.every(Boolean) ? 'ALL PASS' : 'SOME FAILED');
