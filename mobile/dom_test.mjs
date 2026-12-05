/**
 * 無瀏覽器 smoke test：用最小 DOM stub 跑 app.js 的 boot / draw / openSheet，
 * 確認 12 宮與解讀面板都能產生內容、不會拋錯。
 * 用法: node dom_test.mjs
 */
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);

class El {
  constructor(tag = 'div', id = '') {
    this.tagName = tag; this.id = id; this.value = ''; this.children = [];
    this.style = {}; this._html = ''; this.textContent = ''; this.scrollTop = 0;
    this._class = new Set(); this.onclick = null; this.handlers = {}; this.className = '';
    this.classList = {
      add: (c) => this._class.add(c),
      remove: (c) => this._class.delete(c),
      contains: (c) => this._class.has(c),
    };
  }
  set innerHTML(v) { this._html = v; if (v === '') this.children = []; }
  get innerHTML() { return this._html; }
  appendChild(child) { this.children.push(child); return child; }
  addEventListener(type, fn) { this.handlers[type] = fn; }
  setAttribute() {}
  querySelectorAll() { return []; }
  querySelector() { return null; }
  // 畫布：所有繪圖呼叫都忽略（大運走勢圖以 setTimeout 延後繪製）
  getContext() { return new Proxy({}, { get: (t, k) => (k in t ? t[k] : () => ({ width: 0, addColorStop() {} })), set: (t, k, v) => { t[k] = v; return true; } }); }
  getBoundingClientRect() { return { width: 320, height: 200, left: 0, top: 0 }; }
}

const ids = ['grid', 'center', 'sheet', 'sheetBody', 'sheetContent', 'close',
             'share', 'exportBtn', 'importBtn', 'importFile',
             'form', 'date', 'time', 'gender', 'year', 'hint', 'geng', 'topics',
             'place', 'placeQ', 'rectifyBtn', 'synBtn', 'turnBtn', 'reportExportBtn', 'healthBtn', 'histBtn', 'lecBtn', 'schoolBtn',
             'fortuneBtn', 'divineBtn', 'cardsBtn', 'calBtn', 'shenshaBtn'];
const store = {};
ids.forEach((id) => { store[id] = new El('div', id); });

global.window = globalThis;
global.document = {
  readyState: 'complete',
  getElementById: (id) => store[id] || (store[id] = new El('div', id)),   // 面板內動態產生的元素
  createElement: (tag) => new El(tag),
  addEventListener: () => {},
  querySelectorAll: () => [],
  querySelector: () => null,
  // 顯示設定：記下 CSS 變數與 class，檢查字級、字型、深色模式
  documentElement: {
    _cls: new Set(),
    style: { props: {}, setProperty(k, v) { this.props[k] = v; } },
    get classList() { const c = this._cls; return { toggle: (n, on) => (on ? c.add(n) : c.delete(n)), contains: (n) => c.has(n) }; },
  },
};
Object.defineProperty(globalThis, 'navigator', {
  value: { clipboard: { writeText: () => {} } }, configurable: true,
});

global.ZiweiEscape = require('./escape.js');
const Z = require('./ziwei.js');
global.Ziwei = Z;
// 與 index.html 相同：排盤改由 Dart 引擎編譯版（ziwei_dart.js ＋ ziwei_compiled.js）；ZIWEI_ENGINE=hand 時全用手寫版
if (process.env.ZIWEI_ENGINE !== 'hand') {
  globalThis.self = globalThis;
  document.currentScript = null;   // dart2js 啟動時讀這個；真瀏覽器載入完也是 null
  (await import('node:vm')).runInThisContext((await import('node:fs')).readFileSync(new URL('./ziwei_dart.js', import.meta.url), 'utf8'), { filename: 'ziwei_dart.js' });
  if (!require('./ziwei_compiled.js').install(Z, globalThis.ziweiDartEngine)) throw new Error('Dart 排盤引擎載入失敗');
}
require('./kb.js');
require('./patterns.js');
require('./topics.js');
require('./overlay_rules.js');
require('./teachers.js');
require('./lectures.js');
global.ShareImage = require('./share.js');
global.Shensha = require('./shensha.js');
global.Zeri = require('./zeri.js');
global.FortuneCurve = require('./fortune_curve.js');
global.ZiweiZigua = require('./zigua.js');
global.ZiweiExtra = require('./extra.js')(Z);
global.ZiweiRelation = require('./relation.js')(Z, global.ZiweiExtra);
const REL_PREMISE_TEXT = '合盤前提：彼此有密切互動才成立';
const closeSheetIfOpen = () => { if (store.close && store.close.onclick) store.close.onclick(); };
global.ZiweiBoardThemes = require('./board_themes.js');
global.ZiweiTools = require('./tools.js');
global.ZiweiRelations = require('./relations.js');
global.ZiweiStarSystem = global.ZiweiStarSystem || require('./star_system.js');
global.ZiweiJianExamples = JSON.parse(require('node:fs').readFileSync(new URL('./jian_examples.json', import.meta.url), 'utf8'));
global.ZiweiTimeStack = require('./time_stack.js');
global.ZiweiFlying = require('./flying.js');
global.ZiweiAnnotate = require('./annotate.js');
global.ZiweiLesson = require('./lesson.js');
global.ZiweiLessonRecording = require('./lesson_recording.js');
global.ZiweiRuleHits = require('./rule_hits.js');
global.ZiweiTeacherCompare = require('./teacher_compare.js');
global.ZiweiUsageStats = require('./usage_stats.js');
global.ZiweiLearningPath = require('./learning_path.js');
global.ZiweiStudyMarks = require('./study_marks.js');
require('./classical_encyclopedia.js');
require('./classical_texts.js');
global.ZiweiEncyclopedia = require('./encyclopedia.js');
global.ZiweiBackupCrypto = require('./backup_crypto.js');
global.ZiweiCards = require('./cards.js');
global.HealthMap = require('./health.js');
global.FortuneCalendar = require('./calendar.js');
global.ZiweiLecturePages = JSON.parse(require('node:fs').readFileSync(new URL('./lecture_pages.json', import.meta.url), 'utf8'));
globalThis.URL.createObjectURL = () => 'blob:test';
globalThis.URL.revokeObjectURL = () => {};
global.Bazi = require('./bazi.js')(Z);
global.ZiweiQuiz = require('./quiz.js');
global.ZiweiPractice = require('./practice.js');
{
  const P = require('./prefs.js');
  P.center = P.make({ Z, B: global.Bazi, Shensha: global.Shensha, Tools: global.ZiweiTools });
  global.ZiweiPrefs = P;
}
{
  global.ZiweiAiProviders = require('./ai_providers.js');
  const L = require('./learn.js');
  L.ai = L.make({ Z, pn: global.ZiweiPrefs.pn, palaceText: global.ZiweiPrefs.palaceText });
  global.ZiweiLearn = L;
}
global.ZiweiBackup = require('./backup.js');
global.ZiweiDaily = require('./daily.js');
global.ZiweiLink = require('./link.js');
global.qrcode = require('./qrcode.js');
global.ZiweiCities = require('./cities.js');
global.ZiweiCareer = require('./career.js');
require('./natal_topics.js');
global.ZiweiNatal = require('./natal.js');
global.ZiweiChartText = require('./chart_text.js');
global.ZiweiUnknownHour = require('./unknown_hour.js');
global.ZiweiChartType = require('./chart_type.js');
global.ZiweiAiContext = require('./ai_context.js');
global.ZiweiAlmanac = require('./almanac.js');
global.ZiweiCities.load(JSON.parse(require('node:fs').readFileSync(new URL('./cities.json', import.meta.url), 'utf8')));
global.ZiweiAlmanac.load(JSON.parse(require('node:fs').readFileSync(new URL('./almanac.json', import.meta.url), 'utf8')));
global.PerpetualCalendar = require('./perpetual_calendar.js');
const KB = window.KB;

const fails = [];
const check = (cond, msg) => { if (!cond) fails.push(msg); };

store.date.value = '1990-07-12';
store.time.value = '04:56';
store.gender.value = '男';
store.year.value = '2026';

// 下列預期值以示範盤 1990-07-12（農曆閏五月）在「閏月算本月」下寫成，啟動前明確指定
globalThis.localStorage = { _d: { 'ziwei.leap': '本月', 'ziwei.leapRuleVersion': '2' }, getItem(k) { return this._d[k] ?? null; }, setItem(k, v) { this._d[k] = String(v); }, removeItem(k) { delete this._d[k]; } };
global.ZiweiToolMenu = require('./tool_menu.js');
global.ZiweiDarkFlip = require('./dark_flip.js');
global.ZiweiAnnotateUi = require('./annotate_ui.js');
global.ZiweiLessonUi = require('./lesson_ui.js');
global.ZiweiReportUi = require('./report_ui.js');
global.ZiweiInsightUi = require('./insight_ui.js');
require('./app.js');

const grid = store.grid;
check(grid.children.length === 16, `應有 12 宮 + 中央 + 飛星層 + 筆跡層 + 自化箭頭層，實得 ${grid.children.length}`);
const cells = grid.children.filter((c) => c.className === 'cell' || c._class.has('cell'));
check(cells.length === 12, `宮格數 ${cells.length}`);
const all = cells.map((c) => c.innerHTML).join('');
check(all.includes('命宮') && all.includes('七殺'), '宮格內容缺命宮或七殺');
check(all.includes('流年 ') && !all.includes('大限 '), '宮格預設只顯示一層（流年）宮名');
check(store.center.innerHTML.includes('金四局'), '中央資訊缺五行局');
check(store.center.innerHTML.includes('虛歲 37'), '中央資訊缺虛歲');

// 長按命宮看解讀（單擊是顯示飛星，再點一次才看解讀）
const press = (c) => c.oncontextmenu({ preventDefault() {} });
const mingCell = cells.find((c) => c.innerHTML.includes('命宮'));
press(mingCell);
const sheet = store.sheetContent.innerHTML;
check(sheet.includes('七殺'), '解讀面板缺七殺');
check(sheet.includes('獨坐對宮廉貞天府'), `解讀面板缺組合條目：${sheet.slice(0, 80)}`);
check(sheet.includes('補充'), '組合的補充段落未收錄');
check(sheet.includes('簡少年・七殺在命宮'), `命宮應並列簡少年的七殺在命宮：${sheet.slice(0, 60)}`);
check(sheet.includes('星性（'), '應有星性展開區塊');
check(sheet.includes('吳明光・七殺在命宮') && sheet.includes('第 6 集') && sheet.includes('<summary>逐字稿</summary>'),
  '命宮應並列吳明光的七殺在命宮（集數、逐字稿）');
check(store.sheet._class.has('open'), '面板未開啟');
// 本宮全部星曜：盤面放不下的輔星、神煞雜曜與十二神都列在面板
check(sheet.includes('本宮全部星曜') && sheet.includes('<b>神煞雜曜</b>') && sheet.includes('<b>十二神</b>'),
  '宮位面板應列出本宮全部星曜（輔星、神煞雜曜、十二神）');
// 宮位四面：三方四正・三合拱・夾宮・暗合（簡少年 ch11-1）
check(sheet.includes('三方四正・夾宮・暗合') && sheet.includes('加權：祿') && sheet.includes('<b>夾宮 ') && sheet.includes('<b>暗合 '),
  '宮位面板應列出三方四正・夾宮・暗合');
check(/對宮 [子丑寅卯辰巳午未申酉戌亥]・/.test(sheet) && sheet.includes('（50%）'), '三方四正逐宮與權重');
// 欽天自化法象生年、飛星特殊忌格（同 App 宮位面板）：本盤有的宮都要列出
{
  const T = window.ZiweiTools;
  const c0 = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' });
  const fxP = new Set(T.faxiangOf(c0).map((f) => f.palace));
  const sjP = new Set(T.scanSpecialJiPatterns(c0).flatMap((x) => [x.sourcePalace, x.targetPalace]));
  const byIdx = cells.map((c) => { press(c); return store.sheetContent.innerHTML; });
  check(fxP.size > 0, '測試盤應有法象生年');
  const fxSheets = byIdx.filter((h) => h.includes('欽天自化法象生年（因果溯源）'));
  check(fxSheets.length === fxP.size, `法象生年應出現在 ${fxP.size} 宮：${fxSheets.length}`);
  const sjSheets = byIdx.filter((h) => h.includes('>飛星特殊忌格<'));
  check(sjSheets.length === sjP.size, `特殊忌格應出現在 ${sjP.size} 宮：${sjSheets.length}`);
}
// 進階班疊宮：逐格長按，應有宮位顯示疊宮區塊；命中的規則要附講義解讀與進階班頁碼
const ovrSheets = cells.map((c) => { press(c); return store.sheetContent.innerHTML; }).filter((h) => h.includes('疊宮（大耕進階班）'));
check(ovrSheets.length > 0, '應有宮位顯示進階班疊宮區塊');
check(ovrSheets.some((h) => h.includes('流年財帛疊本命夫妻：工作上的追求') && h.includes('data-lec="進階班|9"')),
  '2026 流年財帛疊本命夫妻應顯示 p9 解讀與講義連結');
check(ovrSheets.some((h) => h.includes('暗合') && h.includes('data-lec="進階班|10"')), '應顯示 p10 暗合宮示例');
press(mingCell);

// 格局：逐宮打開，面板中的格局應與引擎結果一致（有流年 2026 時用三層疊盤，含流年才出現的格局）
const ch0 = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' });
const want = Z.findPatterns(ch0, window.PATTERNS, Z.boardTokens(Z.layerItems(Z.overlay(ch0, 2026))), true);
let shown = 0, flowShown = 0, ydShown = 0;
cells.forEach((c) => {
  press(c);
  const h = store.sheetContent.innerHTML;
  shown += (h.match(/class="pat /g) || []).length;
  flowShown += (h.match(/流年格局 /g) || []).length;
  ydShown += (h.match(/判斷式 \d\/4/g) || []).length;
});
check(want.length > 0 && shown === want.length, `面板格局數 ${shown}，引擎 ${want.length}`);
check(flowShown > 0, '有流年時應顯示流年格局');
check(ydShown === 24, `每宮應有吉凶兩組三代判斷式，共 24，實得 ${ydShown}`);
cells.forEach((c) => press(c));

// 切女命 + 關閉流年
store.gender.value = '女';
store.year.value = '';
store.form.handlers.submit({ preventDefault() {} });
check(store.grid.children.length === 16, '第二次排盤宮格數異常');

// 主題報告：沒有流年時不顯示按鈕；設回男命 2026 後應有 14 個主題按鈕（生活、關係兩組）；點「財運」開出報告
check(store.topics.children.filter((c) => c.tagName === 'button').length === 0, '無流年時不應有主題按鈕');
store.gender.value = '男';
store.year.value = '2026';
store.form.handlers.submit({ preventDefault() {} });
const tbtns = store.topics.children.filter((c) => c.tagName === 'button' && c.textContent !== '流月流日');
check(tbtns.length === 14, `主題按鈕應 14 個，實得 ${tbtns.length}`);
check(store.topics.children.filter((c) => c.className === 'tlabel tgroup').map((c) => c.textContent).join() === '生活,關係', '主題列應分生活、關係兩組');
check(tbtns.map((b) => b.textContent).join() === '事業,財運,考試,文書,家運,出外,健康,平安,心靈,感情,親情,子女,人際,合夥', '主題順序：' + tbtns.map((b) => b.textContent).join());
// 0.23.0：流月流日移到運限列；運限列有大限、流年分頁與十年流年選項
check(store.ptabs.innerHTML.includes('data-pt="flow"') && store.ptabs.innerHTML.includes('<b>2026</b>'), '運限列應有流年分頁與流月入口');
check(store.pchips.innerHTML.includes('class="pchip on" data-y="2026"'), '運限列應標出目前流年');
check(store.summary.innerHTML.includes('1990-07-12　04:56　男'), '摘要列應顯示生辰');
const click = (attrs) => ({ target: { closest: () => ({ dataset: attrs }) } });
store.periodBar.onclick(click({ pt: '大限' }));
check(store.pchips.innerHTML.includes('data-k="d"') && store.pchips.innerHTML.includes('44-53'), '大限分頁應列出各大限');
// 童限：金四局 4 歲起大限，虛歲 1–3 為童限
check(store.pchips.innerHTML.includes('童限 1-3'), '大限分頁應列出童限');
store.periodBar.onclick(click({ y: '1990', k: 'd' }));
check(store.year.value === '1990' && store.ptabs.innerHTML.includes('<b>童限</b>') && store.pchips.innerHTML.includes('1992 壬申'), '選童限後應列出童限各年');
store.periodBar.onclick(click({ pt: '大限' }));
store.periodBar.onclick(click({ y: '2033', k: 'd' }));
check(store.year.value === '2033' && store.ptabs.innerHTML.includes('<b>2033</b>') && store.pchips.innerHTML.includes('2042 壬戌'), '選大限後跳到流年分頁並列出十年');
store.year.value = '2026';
store.form.handlers.submit({ preventDefault() {} });
// 底部導覽列：五組；多項的組開清單，單項的組直接開功能
check(store.dock.innerHTML.includes('運勢') && store.dock.innerHTML.includes('我的'), '底部導覽列缺分組');
store.dock.onclick(click({ g: '0' }));
check(store.toolOut.innerHTML.includes('data-tool="calBtn"') && store.toolOut.innerHTML.includes('data-tool="zeriBtn"'), '運勢組應列出日曆與擇日');
store.calBtn.onclick();
check(store.sheetContent.innerHTML.includes('紫微流日運勢日曆'), '點日曆應開啟流日運勢日曆');
check(store.sheetContent.innerHTML.includes('大耕老師流日宜忌建議'), '日曆應有流日宜忌建議');
store.dock.onclick(click({ g: '1' }));
check(store.toolOut.innerHTML.includes('data-tool="healthBtn"') && store.toolOut.innerHTML.includes('🏛 格局與星系'), '分析組應分段並列出全息健康');
store.healthBtn.onclick();
check(store.sheetContent.innerHTML.includes('全息身心健康對照'), '點健康應開啟全息身心健康對照面板');
check(store.sheetContent.innerHTML.includes('生年化忌重點臟腑'), '全息健康應標出生年化忌重點臟腑');
store.dock.onclick(click({ g: '2' }));
check(store.toolOut.innerHTML.includes('紫微牌卡') && store.toolOut.innerHTML.includes('紫微占卦'), '占卜組有兩項，應列出占卦與牌卡');
store.cardsBtn.onclick();
check(store.sheetContent.innerHTML.includes('大耕老師超準紫微牌卡'), '點牌卡應開啟牌卡面板');
check(store.sheetContent.innerHTML.includes('大耕三牌占'), '牌卡應有大耕三牌占選項');
// 圖卡抽牌：洗牌動畫 → 主星牌 39 張牌背攤開；不挑牌直接抽 → 三張翻面與解讀縮圖
store.cardDrawBtn.onclick();
check(store.sheetContent.innerHTML.includes('data-zc-shuffling') && store.sheetContent.innerHTML.includes('誠心感應洗牌中'), '洗牌時應顯示洗牌動畫');
await new Promise((r) => setTimeout(r, 760));
check(store.sheetContent.innerHTML.includes('請抽第 1 張（共 3 張）：主星牌（心態與核心）') &&
  (store.sheetContent.innerHTML.match(/data-zc-pick="/g) || []).length === 39 && store.sheetContent.innerHTML.includes('data-zc-empty="0"'),
  '洗好後主星牌 39 張牌背攤開、牌位空著');
store.cardQuickBtn.onclick();
await new Promise((r) => setTimeout(r, 1500));
{
  const h = store.sheetContent.innerHTML;
  const faces = [...h.matchAll(/data-zc-card="([^"]+)"/g)].map((m) => m[1]);
  check((h.match(/data-zc-thumb="/g) || []).length === 3 && h.includes('class="card-grid"') && !h.includes('data-zc-prompt'),
    '直接抽：三張翻面並出現解讀與縮圖');
  check(faces.some((id) => id.startsWith('main.')) && faces.some((id) => id.startsWith('aux.')) && faces.some((id) => id.startsWith('life.')),
    '大耕三牌占應各抽主星、輔星、長生一張：' + faces.join(','));
  check(h.includes('src="cards/main_') && h.includes('<svg') && h.includes('class="zc-svg"'), '牌面應先載插畫、程式繪製牌面墊底');
}
store.divineBtn.onclick();
check(store.sheetContent.innerHTML.includes('簡少年版（紫卦）') && store.sheetContent.innerHTML.includes('大耕版'), '點占卜應開啟兩派占卦面板');
// 功能選單：「我的」分段、找功能搜尋（名稱＋別名、多詞、跨組）與「飛星」入口
store.dock.onclick(click({ g: '4' }));
check(store.toolOut.innerHTML.includes('💾 備份與還原') && store.toolOut.innerHTML.includes('data-tool="voiceBirthBtn"') &&
  store.toolOut.innerHTML.includes('📄 報告與分享'), '我的組應有備份與還原、報告與分享分段及語音生辰輸入');
check(store.toolOut.innerHTML.includes(process.env.ZIWEI_ENGINE === 'hand' ? '排盤引擎：手寫 JS' : '排盤引擎：Dart 編譯版'), '我的組版本列應標示排盤引擎');
{
  const q = document.getElementById('toolQ');
  const find = (text) => { q.value = text; q.handlers.input(); return store.toolOut.innerHTML; };
  let r = find('備份');
  check(['backupStatusBtn', 'exportBtn', 'exportEncryptedBtn', 'importBtn'].every((id) => r.includes('data-tool="' + id + '"')) && !r.includes('data-tool="calBtn"'),
    '搜尋「備份」應跨組列出四項備份功能');
  r = find('轉宮');
  check(r.includes('data-tool="turnBtn"') && r.includes('data-tool="taijiBtn"') && r.includes('分析・🔀 飛星與宮位'), '搜尋「轉宮」應列出轉宮查詢與六親借宮立極並標出所在分組');
  r = find('時辰 交界');
  check((r.match(/data-tool=/g) || []).length === 1 && r.includes('data-tool="boundaryBtn"'), '多個關鍵字要同時符合');
  r = find('格局');
  check(['patternOverviewBtn', 'starSystemBtn', 'customPatternsBtn', 'searchBtn'].every((id) => r.includes('data-tool="' + id + '"')), '搜尋「格局」應列出格局相關功能');
  r = find('zzz不存在');
  check(r.includes('沒有符合的功能'), '找不到時應提示換個說法');
  find('');
  check(store.toolOut.innerHTML.includes('📁 命盤與資料管理') && !store.toolOut.innerHTML.includes('找到'), '清空搜尋應回到分組清單');
}
// 本機使用統計（U2）：點功能會記次數，用過兩次以上的列在其他組最上方；可停用、清除
{
  const prev = localStorage.getItem('ziwei.prefs');
  localStorage.setItem('ziwei.prefs', '{}');
  const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
  tool('backupStatusBtn'); tool('backupStatusBtn');
  const us = JSON.parse(localStorage.getItem('ziwei.prefs')).usageStats;
  check(us && us['備份狀態'] && us['備份狀態'].n === 2, '點功能要記次數（以功能名稱為鍵，與 App 相同）');
  store.dock.onclick(click({ g: '0' }));
  check(store.toolOut.innerHTML.includes('>常用功能</div>') && store.toolOut.innerHTML.includes('data-tool="backupStatusBtn"'), '其他組最上方列出常用功能');
  store.dock.onclick(click({ g: '4' }));
  check(!store.toolOut.innerHTML.includes('>常用功能</div>'), '常用功能已在本組時不重複列');
  tool('usageStatsBtn');
  check(store.sheetContent.innerHTML.includes('使用統計') && store.sheetContent.innerHTML.includes('備份狀態') && store.sheetContent.innerHTML.includes('不會上傳'), '使用統計頁列出次數與隱私說明');
  check(window.ZiweiBackup.PREF_KEYS.includes('usageStats') && window.ZiweiBackup.PREF_KEYS.includes('usageStatsOff'), '使用統計隨備份與 App 互通');
  document.getElementById('usageOn').checked = false; document.getElementById('usageOn').onchange();
  tool('flyTableBtn');
  check(!JSON.parse(localStorage.getItem('ziwei.prefs')).usageStats['飛化總表'], '停用後不再記錄');
  document.getElementById('usageClear').onclick();
  check(Object.keys(JSON.parse(localStorage.getItem('ziwei.prefs')).usageStats).length === 0, '清除統計');
  localStorage.setItem('ziwei.prefs', prev == null ? '{}' : prev);
  store.dock.onclick(click({ g: '4' }));
}
// 他家命盤匯入：選單入口、帶入門派設定開窗，套用後填表、出生地改不校正並重新排盤
{
  check(store.toolOut.innerHTML.includes('data-tool="chartOcrBtn"'), '我的組應有他家命盤匯入');
  const q = document.getElementById('toolQ');
  q.value = '他家'; q.handlers.input();
  check(store.toolOut.innerHTML.includes('data-tool="chartOcrBtn"'), '搜尋「他家」應找到他家命盤匯入');
  q.value = ''; q.handlers.input();
  const real = window.ChartOcr;
  let opened = null;
  window.ChartOcr = { openModal: (o) => { opened = o; } };
  store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: 'chartOcrBtn' } } : null) } });
  check(opened && opened.school && typeof opened.school.lateZi === 'string' && typeof opened.onApply === 'function', '他家命盤匯入應帶目前門派設定開窗');
  const keep = { date: store.date.value, time: store.time.value, gender: store.gender.value, place: store.place.value };
  opened.onApply({ date: '1985-10-28', time: '15:30', gender: '女', name: '甲', verified: true });
  check(store.date.value === '1985-10-28' && store.time.value === '15:30' && store.gender.value === '女' && store.place.value === '',
    '套用他家命盤應填入日期時間性別並取消出生地校正');
  check(store.hint.textContent.includes('「甲」') && store.hint.textContent.includes('盤面驗證一致'), `套用後應提示帶入結果：${store.hint.textContent}`);
  store.date.value = keep.date; store.time.value = keep.time; store.gender.value = keep.gender; store.place.value = keep.place;
  store.form.handlers.submit({ preventDefault() {} });
  window.ChartOcr = real;
}
store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: 'flyBtn' } } : null) } });
check(store.flyBar.innerHTML.includes('飛星：命宮'), '分析→飛星應從命宮起畫飛星');
store.flyBar.onclick({ target: { closest: () => ({ dataset: { fly: 'clear' } }) } });
const wealth = tbtns.find((b) => b.textContent === '財運');
wealth.onclick();
const rep = store.sheetContent.innerHTML;
const wantRep = Z.topicReport(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' }), 2026, 'wealth',
  window.TOPICS, window.PATTERNS);
check(rep.includes(wantRep.verdict), '財運報告缺結論');
check(rep.includes('流年財帛') && rep.includes('大限財帛') && rep.includes('本命財帛'), '財運報告缺三步驟');
check(rep.includes('田宅'), '財運報告缺庫運（田宅）');
check(rep.includes('財星'), '財運報告缺財星要素');
check(rep.includes('建議（'), '財運報告缺化忌建議');
check(rep.includes('武曲：'), '財運報告缺主星講義解讀');
check(rep.includes('吳明光延伸觀看') && rep.includes('第 24 節'), '財運報告應附吳明光第 24 節延伸觀看');
check(rep.includes('簡少年實戰提示') && rep.includes('如何看「財運」') && rep.includes('data-lec="ch11-26|52"'),
  '財運報告應附簡少年 Ch14 實戰提示與講義頁連結');
check(!rep.includes('如何看健康狀態'), '財運報告不應列健康章的實戰提示');

// 盤面：三層四化標籤、空宮借星、點宮位高亮
const cells2 = store.grid.children.filter((c) => c._class.has('cell') || c.className === 'cell');
const gridHtml = cells2.map((c) => c.innerHTML).join('');
const ov26 = Z.overlay(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' }), 2026);
check((gridHtml.match(/class="hua n"/g) || []).length === 4, '本命四化標籤應 4 個');
check((gridHtml.match(/class="hua d"/g) || []).length === 4, '大限四化標籤應 4 個');
check((gridHtml.match(/class="hua a"/g) || []).length === 4, '流年四化標籤應 4 個');
check(ov26.natal.palaces.some((p) => !p.stars.some((s) => Z.MAIN_STARS.includes(s))) ? gridHtml.includes('空宮（借 ') : true,
  '空宮應顯示借對宮星曜');
check(store.center.innerHTML.includes('class="legend"'), '中央應有四化顏色圖例');
const ming = cells2.find((c) => c.innerHTML.includes('>命宮<'));
press(ming);
check(ming._class.has('hl-self'), '點命宮後命宮應高亮');
const hl = cells2.filter((c) => c._class.has('hl-szz')).length;
check(hl === 3, `三方四正（對宮＋三合）應高亮 3 宮，實得 ${hl}`);
check(cells2.filter((c) => c._class.has('hl-flank')).length === 2, '夾宮應高亮 2 宮');
check(cells2.filter((c) => c._class.has('hl-anhe')).length === 1, '暗合宮應標 1 宮');
store.close.onclick();
check(cells2.every((c) => ![...c._class].some((k) => k.startsWith('hl-'))), '關閉後應清除高亮');

// 庚干門派切換：庚年（1990 庚午）生年四化應隨設定改變
store.geng.value = '陽武陰同';
store.geng.handlers.change();
const sihuaAlt = JSON.stringify(store.grid.children.map((c) => c.innerHTML).join(''));
check(/太陰(<small[^>]*>.<\/small>)?<i class=\\"hua n\\">科<\/i>/.test(sihuaAlt), '陽武陰同：盤面應出現太陰化科（本命標籤）');
store.geng.value = '陽武同相';
store.geng.handlers.change();
const sihuaDef = JSON.stringify(store.grid.children.map((c) => c.innerHTML).join(''));
check(/天相(<small[^>]*>.<\/small>)?<i class=\\"hua n\\">忌<\/i>/.test(sihuaDef), '陽武同相：盤面應出現天相化忌（本命標籤）');

// 階段 8：出生地（真太陽時）
store.place.value = '台北';
store.form.handlers.submit({ preventDefault() {} });
check(store.hint.textContent.startsWith('真太陽時 04:'), `選台北應顯示真太陽時：${store.hint.textContent}`);
// 真太陽時校正步驟（N8；同 App feature_ui_test「真太陽時校正步驟」）
check(store.solarSteps.innerHTML.includes('真太陽時怎麼算？'), '選出生地後有「真太陽時怎麼算？」');
store.solarSteps.onclick();
check(store.sheetContent.innerHTML.includes('1. 出生地鐘錶時間：1990-07-12 04:56（台北），當地時區 UTC+8') &&
  store.sheetContent.innerHTML.includes('UTC+8 的標準經線是東經 120.00°') && store.sheetContent.innerHTML.includes('屬寅時'), '校正步驟逐步列出時區、經度、均時差與時辰');
// 夏令時一鍵切換與 1988/4/10-16 分歧週提醒
{
  const prevDate = store.date.value, prevTime = store.time.value, prevPlace = store.place.value;
  store.date.value = '1988-06-01'; store.time.value = '12:00'; store.place.value = '北京';
  store.place.handlers.change();
  check(store.hint.textContent.includes('日光節約 −60.0') && store.solarSteps.innerHTML.includes('當作未實施夏令時'), '北京 1988 夏令時應提示並提供切換鈕');
  store.solarSteps.onclick({ target: { closest: () => ({ dataset: { dst: 'false' } }) } });
  check(store.hint.textContent.includes('已略過夏令時') && !store.hint.textContent.includes('日光節約'), '一鍵關閉夏令時應不扣 60 分並顯示還原鈕');
  store.date.value = '1988-04-12'; store.place.handlers.change();
  check(store.hint.textContent.includes('1988/4/10–16') && store.solarSteps.innerHTML.includes('改按 4/10 夏令時'), '1988/4/10–16 應提醒中國夏令時分歧並供切換');
  store.solarSteps.onclick({ target: { closest: () => ({ dataset: { dst: 'true' } }) } });
  check(store.hint.textContent.includes('日光節約 −60.0'), '切換 4/10 夏令時應套用 −60.0 分');
  store.date.value = prevDate; store.time.value = prevTime; store.place.value = prevPlace;
  store.place.handlers.change();
}
check(store.place.innerHTML.includes('<option value="高雄">高雄　Kaohsiung</option>'), '出生地選單應列出城市與英文名');
// 出生地可用英文搜尋：Kaohsiung → 只剩高雄並自動選取；Taiwan 列出台灣城市、不含北京
store.placeQ.value = 'kaohsiung'; store.placeQ.handlers.input();
check(store.place.value === '高雄' && !store.place.innerHTML.includes('台中'), '英文 Kaohsiung 應篩出並選取高雄');
store.placeQ.value = 'Taiwan'; store.placeQ.handlers.input();
check(store.place.innerHTML.includes('台中') && !store.place.innerHTML.includes('北京'), 'Taiwan 應列出台灣城市');
store.placeQ.value = 'Hong Kong, China'; store.placeQ.handlers.input();
check(store.place.innerHTML.includes('香港') && store.place.innerHTML.includes('上海'), '「城市, 國家」任一段符合即列出');
store.placeQ.value = 'Atlantis'; store.placeQ.handlers.input();
check(store.place.innerHTML.includes('沒有符合'), '查無城市應提示');
check(ZiweiExtra.placeMatches('西安', "Xi'an") && ZiweiExtra.placeMatches('台北', 'TAI PEI'), '別名比對應忽略大小寫、空白與撇號');
store.placeQ.value = ''; store.placeQ.handlers.input();
store.place.value = '';
store.form.handlers.submit({ preventDefault() {} });
check(!store.hint.textContent.startsWith('真太陽時') && store.hint.textContent.startsWith('時辰交界'),
  `不校正時不顯示真太陽時；04:56 距卯時交界 4 分應提醒：${store.hint.textContent}`);

// 定盤：12 個時辰候選，目前時辰（寅）標示
store.rectifyBtn.onclick();
const rect = store.sheetContent.innerHTML;
check((rect.match(/class="cand/g) || []).length === 12, '定盤應列 12 個時辰');
check(/class="cand cur" data-z="2"/.test(rect), '定盤應標示目前的寅時');

// 合盤：先存一位對象，開面板即自動帶入
globalThis.localStorage = { _d: { ...globalThis.localStorage._d }, getItem(k) { return this._d[k] ?? null; }, setItem(k, v) { this._d[k] = String(v); }, removeItem(k) { delete this._d[k]; } };
localStorage.setItem('ziwei.partner', JSON.stringify({ date: '1992-03-01', time: '10:00', gender: '女', place: '' }));
store.synBtn.onclick();
const syn = store.synOut.innerHTML;
check(syn.includes('對方年柱 壬申') && syn.includes('落在你的'), `合盤結果：${syn.slice(0, 80)}`);
check(syn.includes('壬干化祿：天梁') && syn.includes('壬干化忌：武曲'), '合盤應列對方天干四化');
// 關係判讀（0.58.0）：星系格、互動判斷、提醒、緣分、性格雷達；切換關係類型
{
  const rr = () => store.synRel.innerHTML;
  check(rr().includes('<h3>關係判讀</h3>') && rr().includes('data-rr-systems') && rr().includes('data-rr-balance') && rr().includes('<svg class="rradar"'), '合盤頁有關係判讀（星系格、互動、雷達）');
  check(rr().includes('官非與小人提醒') && rr().includes('緣分判斷：') && !rr().includes('五條線'), '一般類型沒有合夥細節');
  store.syrType.value = 'business';
  store.syrType.onchange();
  check(rr().includes('五條線（你的財務體質）') && rr().includes('value="business" selected') && rr().includes('財帛'), '切換成合夥：五條線與財星');
  store.syrType.value = 'partner';
  store.syrType.onchange();
  check(rr().includes('期待對照：你的夫妻宮') && rr().includes('生肖') === rr().includes('生肖'), '切換成伴侶：期待對照');
}

// 課程大綱
store.lecBtn.onclick();
const lec = store.sheetContent.innerHTML;
check(window.LECTURES.episodes.length === 17 && (lec.match(/<details class="notes">/g) || []).length === 17,
  `課程應列 17 集：${window.LECTURES.episodes.length}`);
check(lec.includes(window.LECTURES.episodes[0].summary), '課程應顯示摘要');
check(lec.includes('命、財、福、田各看什麼') && lec.includes('07:36'), '財運課程應顯示已整理重點與回看時間');
// 文字來源中的比較符號應按文字呈現，不能被當成 HTML 標籤。
const firstEpisode = window.LECTURES.episodes[0];
const originalSummary = firstEpisode.summary;
firstEpisode.summary = '條件 A < B & C > D';
store.lecBtn.onclick();
check(store.sheetContent.innerHTML.includes('條件 A &lt; B &amp; C &gt; D'), '課程文字應正確處理比較符號');
firstEpisode.summary = originalSummary;

// 流月／流日／流時：與引擎計算一致，切換選單會重算
store.year.value = '2026';
store.place.value = '';
store.form.handlers.submit({ preventDefault() {} });
store.periodBar.onclick({ target: { closest: () => ({ dataset: { pt: 'flow' } }) } });
const flowChart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' });
const m1 = Z.monthPeriod(flowChart, 2026, 1, false);
check(store.sheetContent.innerHTML.includes(m1.label) && store.sheetContent.innerHTML.includes('流時'), '流月面板應列出正月與流時');
store.flowMonth.value = '0'; store.flowDay.value = '15'; store.flowHour.value = '3';
store.flowMonth.handlers.change();
const d15 = Z.dayPeriod(flowChart, 2026, 1, 15, false).period;
check(store.sheetContent.innerHTML.includes(d15.label), `切換後應顯示 ${d15.label}`);
check(store.sheetContent.innerHTML.includes(Z.hourPeriod(flowChart, d15, 3).label), '切換後應顯示卯時');

// 門派設定：雙胞胎次胎以遷移宮立極；閏月規則存在本機
store.schoolBtn.onclick();
check(store.sheetContent.innerHTML.includes('閏月') && store.sheetContent.innerHTML.includes('晚子時'), '門派面板應有閏月與晚子時');
store.schGeng.value = '陽武同相'; store.schLateZi.value = '隔日'; store.schLeap.value = '下月'; store.schTwin.value = '2';
store.schTwin.handlers.change();
check(store.center.innerHTML.includes('雙胞胎次胎') && store.center.innerHTML.includes('閏月下月'), '盤中央應標示門派與雙胞胎');
// 範例盤是閏五月生：閏月算下月 → 六月；次胎再以遷移宮立極
const twinChart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '下月', twinOrder: 2 });
const nextMonth = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '下月' });
check(twinChart.mingIndex === (nextMonth.mingIndex + 6) % 12 && twinChart.month === 6, '次胎命宮應在原遷移宮');
check(store.center.innerHTML.includes('<b>命宮</b>' + Z.ZHI[twinChart.mingIndex]), '盤面應改用次胎命宮');
store.schLeap.value = '月中'; store.schTwin.value = '1';
store.schTwin.handlers.change();
check(!store.center.innerHTML.includes('<b>門派</b>'), '回到預設門派（閏月月中）後不顯示門派列');
store.schLeap.value = '本月'; store.schLeap.handlers.change();
check(store.center.innerHTML.includes('閏月本月'), '閏月改本月時盤中央應標示');
// 自訂十干四化（同 App feature_ui_test「自訂十干四化」）：逐干改、重複時不套用、改其他門派項目不會清掉
{
  const cs = (g, quad) => { quad.forEach((v, i) => { document.getElementById('cs_' + g + '_' + i).value = v; }); store.schCustomSihua.onchange({ target: { dataset: { csg: String(g) } } }); };
  check(store.sheetContent.innerHTML.includes('自訂十干四化') && store.sheetContent.innerHTML.includes('id="cs_6_3"'), '門派面板有自訂十干四化');
  cs(6, ['太陽', '武曲', '太陰', '天同']);
  check(localStorage.getItem('ziwei.customSihua') === '庚:太陽,武曲,太陰,天同' && store.center.innerHTML.includes('自訂四化（庚干）'), '改庚干四化：存檔並在盤中央標示');
  const birthMarks = () => store.grid.children.map((c) => c.innerHTML).join('');
  check(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { customSihua: '庚:太陽,武曲,太陰,天同', leap: '本月' }).palaces.some((p) => p.sihua['太陰'] === '科') && birthMarks().includes('太陰'), '庚年生：太陰化科');
  cs(0, ['廉貞', '廉貞', '武曲', '太陽']);
  check(store.schCustomSihua.innerHTML !== '' && document.getElementById('csWarn').textContent.includes('不能重複') && localStorage.getItem('ziwei.customSihua') === '庚:太陽,武曲,太陰,天同', '四顆星重複時不套用');
  store.schLeap.handlers.change();
  check(localStorage.getItem('ziwei.customSihua') === '庚:太陽,武曲,太陰,天同', '改其他門派項目時保留自訂四化');
  store.schCustomSihua.onclick({ target: { closest: () => ({ dataset: { csreset: '6' } }) } });
  check(localStorage.getItem('ziwei.customSihua') === '' && !store.center.innerHTML.includes('自訂四化'), '恢復庚干預設');
}
store.schLabels.value = '2'; store.schLabels.handlers.change();
check(store.grid.children.map((c) => c.innerHTML).join('').includes('大限 '), '設成兩層後宮格應顯示大限宮名');
store.schLabels.value = '1'; store.schLabels.handlers.change();

// 紀錄：按排盤會存
store.form.handlers.submit({ preventDefault() {} });
store.histBtn.onclick();
check(store.sheetContent.innerHTML.includes('1990-07-12 04:56 男'), '紀錄應列出剛才的命盤');

// 一生大運走勢圖測試
store.fortuneBtn.onclick();
check(store.sheetContent.innerHTML.includes('一生大運起伏折線走勢圖'), '大運面板標題缺');
check(store.sheetContent.innerHTML.includes('大限總覽') && store.sheetContent.innerHTML.includes('近10年流年走勢'), '大運面板缺分頁標籤');

// 紫微占卜測試
store.divineBtn.onclick();
check(store.sheetContent.innerHTML.includes('紫微占卦'), '占卜面板標題缺');
check(store.sheetContent.innerHTML.includes('data-act="zgCast"'), '占卜面板缺起卦按鈕');

// 神煞速查測試
store.date.value = '1990-07-12'; store.time.value = '04:56'; store.gender.value = '男'; store.place.value = '';
store.form.handlers.submit({ preventDefault() {} });
store.shenshaBtn.onclick();
check(store.sheetContent.innerHTML.includes('神煞雜曜與十二神速查'), '神煞速查面板標題缺');
{
  // 命主身主、十二神
  const S = global.Shensha;
  const gc = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { geng: store.geng.value, leap: '本月' });
  const g = S.twelveGodsOf(gc);
  const gridHtml = () => store.grid.children.map((c) => c.innerHTML).join('');
  check(store.sheetContent.innerHTML.includes('十二神：' + S.TWELVE_GOD_GROUPS.map((x) => g[x.key][0]).join('、')), '速查面板缺子宮十二神');
  check(!store.center.innerHTML.includes('<b>命主</b>'), '盤心精簡後不放命主身主');
  store.center.onclick();
  check(store.sheetContent.innerHTML.includes('<b>命主</b>' + S.mingZhu(gc) + '　<b>身主</b>' + S.shenZhu(gc)), '點盤心應列出命主身主');
  check(!gridHtml().includes('class="gods"'), '十二神預設不應顯示在宮格');
  store.toggleGodsCb.checked = true; store.toggleGodsCb.onchange();
  check(gridHtml().includes('<span class="gods">' + S.TWELVE_GOD_GROUPS.map((x) => g[x.key][gc.mingIndex]).join(' ')), '開啟後宮格應顯示十二神');
  store.toggleGodsCb.checked = false; store.toggleGodsCb.onchange();
  const T = global.ZiweiTools;
  const lp = gc.palaces[T.laiyinIndex(gc)];
  check(store.sheetContent.innerHTML.includes('<b>來因</b>' + lp.name + '（' + lp.gan + lp.zhi + '）'), '命盤資料缺來因宮');
  store.shenshaBtn.onclick();
  check(gridHtml().includes('<i class="laiyin">因</i>'), '宮格缺來因標記');
  const sh = T.selfHuaOf(gc);
  check(!gridHtml().includes('class="selfhua"'), '自化標記預設不顯示');
  store.toggleSelfHuaCb.checked = true; store.toggleSelfHuaCb.onchange();
  check(sh.length > 0 && sh.every((h) => gridHtml().includes(h.star + (h.centripetal ? '向' : '↻') + h.hua)), '開啟後宮格應標示全部自化');
  store.toggleSelfHuaCb.checked = false; store.toggleSelfHuaCb.onchange();
  check(store.sheetContent.innerHTML.includes('在命盤各宮顯示神煞雜曜'), '神煞速查缺顯示開關');
  // 擇日：面板結果與引擎一致，點選切到該日流日盤；黃曆宜忌與避開忌日篩選
  const R = global.Zeri;
  const A = global.ZiweiAlmanac;
  store.zeriBtn.onclick();
  const now = new Date();
  // App 擇日預設納入生肖／日柱避沖與大限流年連動（advanced），測試用同樣選項
  const zd = R.range(gc, 'contract', now.getFullYear(), now.getMonth() + 1, now.getDate(), 30, { advanced: true });
  const zb = R.best(zd, 10);
  check(store.sheetContent.innerHTML.includes('📅 擇日') && store.sheetContent.innerHTML.includes('<b>' + zb[0].dateText + '</b>'), '擇日面板應列出最佳日');
  check(store.sheetContent.innerHTML.includes('農民曆宜：') && store.sheetContent.innerHTML.includes('避開黃曆忌的日子'), '擇日面板應顯示黃曆宜忌與篩選開關');
  store.zeriEvent.value = 'move'; store.zeriEvent.handlers.change();
  const moveDays = R.range(gc, 'move', now.getFullYear(), now.getMonth() + 1, now.getDate(), 30, { advanced: true });
  const zm = R.best(moveDays, 10);
  check(store.sheetContent.innerHTML.includes('田宅、命宮、疾厄') && store.sheetContent.innerHTML.includes('<b>' + zm[0].dateText + '</b>'), '換事項應重算');
  const skipBtn = document.getElementById('zeriSkipJi');
  skipBtn.checked = true; skipBtn.handlers.change();
  const zmSkip = R.best(moveDays.filter((d) => A.fit(A.day(d.y, d.m, d.d), 'move') !== '忌'), 10);
  check(store.sheetContent.innerHTML.includes('<b>' + zmSkip[0].dateText + '</b>') && !store.sheetContent.innerHTML.includes('黃曆忌</span>'), '避開黃曆忌應排除忌日');
  document.getElementById('zeriSkipJi').checked = false; document.getElementById('zeriSkipJi').handlers.change();
  store.zeriGo0.onclick();
  check(store.sheetContent.innerHTML.includes('流月／流日／流時') && store.sheetContent.innerHTML.includes(zm[0].dateText), '點擇日結果應開該日流日盤');
}

// 0.21.0：四化追蹤鏈
const T = window.ZiweiTools;
const el = (id) => document.getElementById(id);
store.date.value = '1990-07-12'; store.time.value = '04:56'; store.gender.value = '男'; store.place.value = '';
store.form.handlers.submit({ preventDefault() {} });
const trChart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { geng: store.geng.value, leap: '本月' });
el('traceBtn').onclick();
const tr0 = T.trace(trChart, trChart.mingIndex, '忌');
check(store.sheetContent.innerHTML.includes('四化追蹤鏈（忌轉忌）') && store.sheetContent.innerHTML.includes('白話因果'), '追蹤面板標題或白話因果缺');
check((store.sheetContent.innerHTML.match(/class="trstep/g) || []).length === tr0.steps.length, '追蹤步驟數應與引擎一致');
check(store.sheetContent.innerHTML.includes('祿隨忌走'), '追蹤面板缺祿隨忌走');
el('trStart').value = '0'; el('trHua').value = '祿';
el('trHua').onchange();
check(store.sheetContent.innerHTML.includes('祿轉祿') && store.sheetContent.innerHTML.includes(T.trace(trChart, 0, '祿').storySummary.slice(0, 20)),
  '切換起點與化神後應重算');
el('trTopic_wealth').onclick();
check(store.sheetContent.innerHTML.includes(T.traceTopic(trChart, 'wealth').storySummary.replace(/</g, '&lt;').slice(0, 30)), '「錢財漏哪」應以財帛宮忌轉忌');

// 反查尋盤：加兩個條件，分段搜尋完成後結果與引擎一致；點結果即排出該盤
store.searchBtn.onclick();
check(store.sheetContent.innerHTML.includes('反查尋盤') && store.sheetContent.innerHTML.includes('還沒有條件'), '反查面板初始狀態不符');
el('srchType').value = 'starPalace'; el('srchType').onchange();
el('srchStar').value = '紫微'; el('srchPalace').value = '命宮';
el('srchAdd').onclick();
el('srchType').value = 'hua'; el('srchType').onchange();
el('srchStar').value = ''; el('srchHua').value = '祿'; el('srchPalace').value = '財帛';
el('srchAdd').onclick();
check(store.sheetContent.innerHTML.includes('紫微 在命宮') && store.sheetContent.innerHTML.includes('任一星化祿坐財帛'), '條件清單應顯示兩個條件');
el('srchFrom').value = '1990'; el('srchTo').value = '1991'; el('srchGender').value = '男';
el('srchGo').onclick();
for (let k = 0; k < 400 && !el('srchStatus').textContent.startsWith('完成'); k++) await new Promise((r) => setTimeout(r, 5));
check(el('srchStatus').textContent.startsWith('完成'), '反查應在時限內完成：' + el('srchStatus').textContent);
const wantHits = T.runSearch({ criteria: [{ type: 'starPalace', star: '紫微', palace: '命宮' }, { type: 'hua', hua: '祿', palace: '財帛' }],
  fromYear: 1990, toYear: 1991, gender: '男', school: { geng: store.geng.value, leap: localStorage.getItem('ziwei.leap') || '本月' }, patterns: window.PATTERNS }).hits;
check(wantHits.length > 0 && el('srchStatus').textContent.includes('共 ' + wantHits.length + ' 筆'), '反查筆數應與引擎一致：' + el('srchStatus').textContent);
check(el('srchOut').innerHTML.includes(wantHits[0].dateText + '　' + wantHits[0].hourText), '反查結果應列出第一筆');
el('srchHit0').onclick();
check(store.date.value === wantHits[0].dateText && store.center.innerHTML.includes('<b>命宮</b>' + Z.ZHI[
  Z.chartFromSolar({ y: wantHits[0].y, m: wantHits[0].m, d: wantHits[0].d, h: wantHits[0].hour, mi: 30 }, '男', { leap: '本月' }).mingIndex]), '點反查結果應排出該盤');
store.searchBtn.onclick();
el('srchDel0').onclick();
check(!store.sheetContent.innerHTML.includes('紫微 在命宮') && store.sheetContent.innerHTML.includes('任一星化祿坐財帛'), '移除條件後應只剩一個');

// 標籤與統計：存標籤、篩選、換維度；重新排盤標籤不會消失
el('statsBtn').onclick();
check(store.sheetContent.innerHTML.includes('命盤標籤與統計') && store.sheetContent.innerHTML.includes('＋紫微坐命'), '統計面板應建議「紫微坐命」');
el('tagInput').value = '客戶，同事 客戶';
el('tagSave').onclick();
const histNow = JSON.parse(localStorage.getItem('ziwei.history'));
const entry = histNow.find((i) => i.date === wantHits[0].dateText);
check(entry && JSON.stringify(entry.tags) === '["客戶","同事"]', '標籤應整理後存入紀錄：' + JSON.stringify(entry && entry.tags));
el('tagSug0').onclick();
check(JSON.parse(localStorage.getItem('ziwei.history')).find((i) => i.date === wantHits[0].dateText).tags.includes('紫微坐命'), '點建議標籤應加入');
check(store.sheetContent.innerHTML.includes('客戶 1'), '篩選區應列出標籤與數量');
el('tagF0').onclick();
check(store.sheetContent.innerHTML.includes('標籤「客戶」共 1 張盤') && store.sheetContent.innerHTML.includes('符合的命盤（1）'), '依標籤篩選應只剩 1 張');
el('statDim').value = '命宮主星'; el('statDim').onchange();
check(store.sheetContent.innerHTML.includes('<span>紫微</span>') && store.sheetContent.innerHTML.includes('1／1'), '統計應列出紫微 1／1');
store.form.handlers.submit({ preventDefault() {} });
check(JSON.parse(localStorage.getItem('ziwei.history'))[0].tags.includes('客戶'), '重新排盤後標籤應保留');
store.histBtn.onclick();
check(store.sheetContent.innerHTML.includes('🏷 客戶、同事'), '紀錄面板應顯示標籤');

// 儲存命盤、自建分類
const act = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
check(store.saveBtn.textContent === '☆ 儲存', '未儲存時摘要列應顯示「☆ 儲存」：' + store.saveBtn.textContent);
store.saveBtn.onclick();
check(store.sheetContent.innerHTML.includes('儲存命盤') && store.sheetContent.innerHTML.includes('合作夥伴'), '儲存面板應列出內建分類');
el('svName').value = '甲';
el('new_cat').value = '讀書會';
act({ act: 'addcustom', kind: 'cat' });
check(JSON.parse(localStorage.getItem('ziwei.categories')).includes('讀書會') && store.sheetContent.innerHTML.includes('data-v="讀書會">讀書會</button><button type="button" class="chipx"'), '自建分類應記住並可刪除');
check(el('svName').value === '甲', '重繪後姓名應保留');
act({ act: 'svSave' });
const savedH = JSON.parse(localStorage.getItem('ziwei.history')).find((i) => i.saved);
check(savedH && savedH.name === '甲' && savedH.category === '讀書會' && savedH.tags.includes('客戶'), '儲存應寫入姓名與分類並保留標籤');
check(store.saveBtn.textContent === '★ 已存', '儲存後應顯示「★ 已存」');
store.form.handlers.submit({ preventDefault() {} });
check(JSON.parse(localStorage.getItem('ziwei.history'))[0].name === '甲', '重新排盤後姓名、分類應保留');
store.histBtn.onclick();
check(store.sheetContent.innerHTML.includes('★ <b>甲</b>') && store.sheetContent.innerHTML.includes('data-act="hcat" data-v="讀書會"'), '紀錄應顯示姓名與分類篩選');
act({ act: 'hcat', v: '同事' });
check(store.sheetContent.innerHTML.includes('還沒有紀錄'), '分類篩選應生效');
act({ act: 'hcat', v: '' });
store.saveBtn.onclick();
act({ act: 'delcustom', kind: 'cat', v: '讀書會' });
check(!JSON.parse(localStorage.getItem('ziwei.categories')).includes('讀書會'), '自建分類可刪除');
check(store.sheetContent.innerHTML.includes('讀書會'), '已有命盤使用的分類仍列出');

// 占卦紀錄庫
store.divineBtn.onclick();
act({ act: 'zgCast' });
check(store.sheetContent.innerHTML.includes('請先寫下要問的問題'), '占卦必須填寫問題');
act({ act: 'zgSchool', v: 'dageng' });
act({ act: 'zgRange', v: '半年內' });
check(store.sheetContent.innerHTML.includes('data-zg="range-warn"'), '大耕長期問題應提醒');
store.divineBtn.onclick();
check(store.sheetContent.innerHTML.includes('data-zg="notice-dageng"'), '重開面板應記住版本');
act({ act: 'zgSchool', v: 'jian' });
act({ act: 'zgTopic', v: 'work' });
act({ act: 'zgMethod', v: 'number' });
el('zgQ').value = '換工作順利嗎？';
el('zgNum').value = '789';
el('zgNum').oninput();
check(store.zgSteps.textContent.includes('789 → 24 → 6'), '數字應顯示逐步加總');
act({ act: 'zgCast' });
const originalBoard = store.sheetContent.innerHTML.match(/<div data-zg="board">.*?(?=<div class="mean" data-zg="reading-jian")/s)?.[0];
check(originalBoard && (originalBoard.match(/data-zg="cell"/g) || []).length === 12 &&
  !originalBoard.includes('超出大限範圍'), '占卦結果應顯示十二宮且無運限');
act({ act: 'zgCompare' });
check(store.sheetContent.innerHTML.includes('data-zg="reading-dageng"'), '兩派對照應顯示大耕版');
check(!store.sheetContent.innerHTML.includes('簡少年斷曰'), '占卦結果應移除錯誤的教材出處');
check(store.sheetContent.innerHTML.includes('存入占卦紀錄（分類、組別、標籤）'), '起卦後應有存檔按鈕');
act({ act: 'zgSave' });
check(store.sheetContent.innerHTML.includes('官司訴訟') && store.sheetContent.innerHTML.includes('不分組'), '占卦存檔應列出分類與組別');
act({ act: 'pick', kind: 'cat', v: '財富求財' });
el('new_grp').value = '2026 換工作';
act({ act: 'addcustom', kind: 'grp' });
el('dsTags').value = '面試, 重要';
act({ act: 'pick', kind: 'out', v: '應驗' });
act({ act: 'dsSave' });
const dv = JSON.parse(localStorage.getItem('ziwei.divinations'));
check(dv.length === 1 && dv[0].v === 2 && dv[0].chartSchool && dv[0].branch === 5 &&
  dv[0].category === '財富求財' && dv[0].group === '2026 換工作' && dv[0].outcome === '應驗' &&
  dv[0].tags.join() === '面試,重要' && dv[0].verdictTitle, '占卦紀錄應存分類、組別、標籤、應驗：' + JSON.stringify(dv[0]).slice(0, 200));
check(store.sheetContent.innerHTML.includes('已存入占卦紀錄（點此修改）'), '存檔後回到占卦並標示已存');
act({ act: 'zgRecords' });
check(store.sheetContent.innerHTML.includes('占卦紀錄庫（1）') && store.sheetContent.innerHTML.includes('2026 換工作（1）') &&
  store.sheetContent.innerHTML.includes('應驗率 100%'), '紀錄庫應依組別分段並算應驗率');
act({ act: 'dvGrp', v: '' });
check(store.sheetContent.innerHTML.includes('沒有符合條件'), '組別篩選應生效');
act({ act: 'dvGrp', v: '*' });
act({ act: 'dvTag', v: '面試' });
check(store.sheetContent.innerHTML.includes('共 1 筆'), '標籤篩選應生效');
act({ act: 'dvOpen', v: dv[0].id });
check(store.sheetContent.innerHTML.includes('組別 2026 換工作') && store.sheetContent.innerHTML.includes('🗑 刪除'), '應顯示占卦詳細內容');
act({ act: 'dvBoard' });
check(store.sheetContent.innerHTML.includes(originalBoard), '應重開原卦盤');
act({ act: 'zgCompare' });
check(store.sheetContent.innerHTML.includes('data-zg="reading-dageng"'), '已存紀錄也可兩派對照');
act({ act: 'dvCloseBoard' });
act({ act: 'dvEdit' });
act({ act: 'pick', kind: 'grp', v: '' });
act({ act: 'dsSave' });
check(JSON.parse(localStorage.getItem('ziwei.divinations'))[0].group === '' && JSON.parse(localStorage.getItem('ziwei.divinations')).length === 1, '編輯應更新同一筆');
act({ act: 'dvOpen', v: dv[0].id });
act({ act: 'dvDel' });
check(JSON.parse(localStorage.getItem('ziwei.divinations')).length === 1 && store.sheetContent.innerHTML.includes('再按一次確認刪除'), '刪除需再確認');
act({ act: 'dvDel' });
check(JSON.parse(localStorage.getItem('ziwei.divinations')).length === 0, '確認後應刪除');
const legacyDiv = { id: 'legacy-div', question: '舊版問事', time: new Date().toISOString(), topic: '事業工作', category: '事業工作',
  palace: '官祿宮', number: 5, verdict: '吉', verdictTitle: '舊判詞', explanation: '簡少年斷曰：舊文字', outcome: '未回饋' };
localStorage.setItem('ziwei.divinations', JSON.stringify([legacyDiv]));
store.divineBtn.onclick();
act({ act: 'zgTopic', v: 'work' });
act({ act: 'zgMethod', v: 'time' });
el('zgQ').value = legacyDiv.question;
act({ act: 'zgCast' });
check(store.sheetContent.innerHTML.includes('data-zg="repeat"'), '簡少年版應比對未回饋的相似舊紀錄');
act({ act: 'zgRepeatRecord', v: legacyDiv.id });
check(store.sheetContent.innerHTML.includes('舊版時間盤'), '重複提問提醒可打開舊紀錄');
act({ act: 'dvBack' });
act({ act: 'dvToCast' });
check(store.sheetContent.innerHTML.includes('data-zg="repeat"'), '從舊紀錄返回後應保留提醒');
act({ act: 'zgRepeatCancel' });
check(!store.sheetContent.innerHTML.includes('data-zg="board"'), '取消重複提問後不應起卦');
act({ act: 'zgRecords' });
act({ act: 'dvOpen', v: legacyDiv.id });
check(store.sheetContent.innerHTML.includes('舊版時間盤') && store.sheetContent.innerHTML.includes('舊版程式解讀：舊文字') &&
  !store.sheetContent.innerHTML.includes('data-act="dvBoard"'), '舊版紀錄應保留文字並顯示來源');
// 大耕命盤起卦（進階班 p16）：只在大耕版；用目前盤面的命盤立極，太歲入卦與運限官祿宮起卦
store.divineBtn.onclick();
act({ act: 'zgSchool', v: 'jian' });
check(!store.sheetContent.innerHTML.includes('data-v="natal"'), '簡少年版不應有命盤起卦');
act({ act: 'zgSchool', v: 'dageng' });
act({ act: 'zgMethod', v: 'natal' });
check(store.sheetContent.innerHTML.includes('data-zg="natal-note"') && store.sheetContent.innerHTML.includes('data-act="zgNatalMode"'), '命盤起卦應顯示說明與兩種方式');
el('zgQ').value = '新認識的他是什麼樣的人';
act({ act: 'zgCast' });
check(store.sheetContent.innerHTML.includes('請點對方的生肖'), '太歲入卦沒選生肖應提示');
act({ act: 'zgNatalZodiac', v: '馬' });
act({ act: 'zgNatalGan', v: '0' });
act({ act: 'zgCast' });
if (store.sheetContent.innerHTML.includes('data-act="zgRepeatGo"')) act({ act: 'zgRepeatGo' });
check(store.sheetContent.innerHTML.includes('命盤起卦：太歲入卦：對方屬馬、甲年生，卦盤命宮在午') && store.sheetContent.innerHTML.includes('對方生年四化（甲干）'),
  '太歲入卦：對方生肖地支當卦命宮、對方生年四化入卦');
act({ act: 'zgNatalMode', v: 'career' });
act({ act: 'zgNatalLayer', v: '流年' });
el('zgNatalYear').value = '2026';
act({ act: 'zgCast' });
if (store.sheetContent.innerHTML.includes('data-act="zgRepeatGo"')) act({ act: 'zgRepeatGo' });
check(store.sheetContent.innerHTML.includes('運限官祿宮起卦：2026年的流年官祿宮（戌），卦盤命宮在戌') && store.sheetContent.innerHTML.includes('<b>檢查（'),
  '運限官祿宮起卦：2026 流年官祿宮在戌，並列出 p16 檢查項');
act({ act: 'zgSchool', v: 'jian' });
check(!store.sheetContent.innerHTML.includes('data-zg="natal-note"'), '換回簡少年版時起卦方式應回到生肖');
// 占卦第二階段：大耕版數字推算、問 AI、回饋提醒排入待回驗、應驗統計
localStorage.setItem('ziwei.divinations', '[]');
store.divineBtn.onclick();
act({ act: 'zgSchool', v: 'dageng' });
act({ act: 'zgTopic', v: 'income' });
act({ act: 'zgRange', v: '三個月內' });
act({ act: 'zgMethod', v: 'zodiac' });
act({ act: 'zgZodiac', v: '兔' });
el('zgQ').value = '下個月會進多少財？';
act({ act: 'zgCast' });
{
  const html = () => store.sheetContent.innerHTML;
  check(html().includes('data-zg="numbers"') && html().includes('data-act="zgNumPalace" data-v="財帛"') &&
    /data-zg-num="相加 \d \+ \d"/.test(html()), '大耕版應有數字推算，預設取財帛、福德並相加');
  const nOver = () => (html().match(/data-zg="over"/g) || []).length;
  check(nOver() === 0, '沒選單位時不提示超出範圍');
  act({ act: 'zgNumUnit', v: '天' });
  check(nOver() === 0, '三個月內以天計不會超出（洛書數最大 81）');
  act({ act: 'zgNumUnit', v: '月' });
  check(nOver() >= 1 && html().includes('超出「三個月內」（約 3月 以內）'), '以月計應提示超出三個月');
  act({ act: 'zgNumPalace', v: '福德' });
  check(/data-zg-num="本數 \d"/.test(html()) && !html().includes('data-zg-num="相加'), '取消一宮後只剩本數');
  act({ act: 'zgNumUnit', v: '自訂' });
  el('zgNumCustom').value = '件';
  act({ act: 'zgNumUnit', v: '自訂套用' });
  check(/<b>\d = \d件<\/b>/.test(html()), '自訂單位應套用');
  check(html().includes('data-act="zgAskAi"'), '應有問 AI 解卦按鈕');
  act({ act: 'zgSave' });
  check(html().includes('data-zg="remind"') && html().includes('data-act="dsRemind" data-v="90"') &&
    /chip on" data-act="dsRemind" data-v="90"/.test(html()), '存檔預設三個月內 90 天提醒');
  act({ act: 'dsRemind', v: '7' });
  act({ act: 'dsSave' });
  const rec = JSON.parse(localStorage.getItem('ziwei.divinations'))[0];
  const fu = () => (JSON.parse(localStorage.getItem('ziwei.appExtra') || '{}').followups || []).find((x) => x.id === 'divinations/' + rec.id);
  const due7 = new Date(Date.now() + 7 * 86400000);
  check(fu() && fu().state === 'open' && fu().due === [due7.getFullYear(), String(due7.getMonth() + 1).padStart(2, '0'), String(due7.getDate()).padStart(2, '0')].join('-') &&
    fu().title === '占卦回饋：下個月會進多少財？', '回饋提醒應排入待回驗清單：' + JSON.stringify(fu()));
  act({ act: 'zgSave' });
  check(html().includes('data-act="dsRemind" data-v="keep"') && /chip on" data-act="dsRemind" data-v="keep"/.test(html()), '再編輯應預設保留現有提醒');
  act({ act: 'pick', kind: 'out', v: '應驗' });
  check(html().includes('data-zg="remind-done"'), '記下應驗時應說明提醒會完成');
  act({ act: 'dsSave' });
  check(fu().state === 'done', '記下應驗後提醒應自動完成');
  act({ act: 'zgAskAi' });
  check(html().includes('AI 紫微占卦解卦'), '問 AI 應開啟占卦解卦問答');
  act({ act: 'aiTab', v: 'local' });
  // 應驗統計
  store.divineBtn.onclick();
  act({ act: 'zgRecords' });
  check(html().includes('data-act="dvStats"'), '紀錄庫應有應驗統計');
  act({ act: 'dvStats' });
  check(html().includes('已回饋 1 筆・尚未回饋 0 筆') && html().includes('data-zs="dageng"') && html().includes('data-zs="income"') &&
    !html().includes('data-zs="jian"'), '應驗統計應依版本與問題類型分組');
  act({ act: 'zsBack' });
  check(html().includes('占卦紀錄庫（1）'), '統計頁可回紀錄庫');
}
localStorage.removeItem('ziwei.divinations');

// 閏月預設「月中」：1990-07-12 為閏五月二十日 → 算六月，命宮在巳（與 iztro 預設相同）
check(Z.DEFAULT_SCHOOL.leap === '月中' && Z.ZHI[Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', {}).mingIndex] === '巳', '閏月預設應為月中');
check(Z.ZHI[Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' }).mingIndex] === '辰', '閏月算本月時命宮在辰');

// ---------------------------------------------------------- 第 1 批：顯示設定、中宮、宮名、四柱與節氣
{
  const doc = global.document.documentElement;
  const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
  const gridHtml = () => store.grid.children.map((c) => c.innerHTML).join('');
  localStorage.setItem('ziwei.prefs', '{}');
  store.date.value = '1990-07-12';
  store.time.value = '04:56';
  store.gender.value = '男';
  store.year.value = '2026';
  store.form.handlers.submit({ preventDefault() {} });
  check(store.center.innerHTML.includes('<b>四柱</b>庚午 壬午 戊寅 甲寅'), '中宮預設應有四柱');
  check(store.center.innerHTML.includes('紫微斗數命盤') && !store.center.innerHTML.includes('<b>納音</b>'), '中宮預設項目與 App 相同');

  // 命盤資料：四柱、納音、節氣
  store.center.onclick();
  const info = store.sheetContent.innerHTML;
  check(info.includes('<b>四柱</b>') && info.includes('<b>納音</b>路旁土') && info.includes('<b>節氣</b>生於小暑後'), '命盤資料應有四柱、納音、節氣');

  tool('displayBtn');
  check(store.sheetContent.innerHTML.includes('<h2>顯示設定</h2>') && store.sheetContent.innerHTML.includes('霞鶩文楷'), '應開啟顯示設定');
  act({ act: 'dsScale', v: '1.3' });
  check(doc.style.props['--fs'] === '1.3' && doc.style.props['--fs-user'] === '1.3', '字級應套用到 --fs');
  act({ act: 'dsTheme', v: 'dark' });
  check(doc._cls.has('dark'), '應切到深色模式');
  act({ act: 'dsTheme', v: 'light' });
  check(!doc._cls.has('dark'), '應切回淺色');
  // 0.51.0 時間疊盤解析：三張盤一組、切尺度、選宮位
  {
    tool('timeStackBtn');
    const ts = () => store.sheetContent.innerHTML;
    check(ts().includes('<h2>時間疊盤解析</h2>') && ts().includes('疊：流年・大限・本命') && ts().includes('依據：大耕進階班 p7–9'), '應開啟時間疊盤（流年尺度）');
    check(/data-act="tsScale" data-v="流日" disabled/.test(ts()), '沒選流日時流日尺度不能選');
    act({ act: 'tsScale', v: '大限' });
    check(ts().includes('疊：大限・本命') && !ts().includes('ts-small'), '大限尺度兩張盤、不列小限');
    const m = ts().match(/data-act="tsFocus" data-v="(\d+)">財帛</);
    check(!!m, '可選大限財帛');
    if (m) { act({ act: 'tsFocus', v: m[1] }); check(ts().includes('大限財帛（'), '切到大限財帛'); }
    // 0.52.0 頁內選日期：選流月、流日、流時就能看更細的尺度（不改運限列），改回運限列
    check(ts().includes('id="tsMonth"') && /id="tsDay" disabled/.test(ts()), '頁內有流月選單，沒選流月時流日不能選');
    el('tsMonth').handlers.change({ target: { value: '3' } });
    check(ts().includes('疊：流月・流年・大限') && /data-act="tsScale" data-v="流月"/.test(ts()), '選流月後看流月尺度');
    el('tsDay').handlers.change({ target: { value: '8' } });
    check(ts().includes('疊：流日・流月・流年'), '選流日後看流日尺度');
    el('tsHour').handlers.change({ target: { value: '2' } });
    check(ts().includes('疊：流時・流日・流月') && ts().includes('data-act="tsBar"'), '選流時後看流時尺度，可改回運限列');
    act({ act: 'tsBar' });
    check(ts().includes('疊：流年・大限・本命') && !ts().includes('data-act="tsBar"'), '改回運限列');
  }
  // 0.50.0 配色與深淺色：每個主題淺深各一組、四化配色、星曜顏色跟隨主題
  {
    const BTT = global.ZiweiBoardThemes.THEME_COLORS, BTH = global.ZiweiBoardThemes.HUA_COLORS;
    tool('appearanceBtn');
    const ap = () => store.sheetContent.innerHTML;
    check(ap().includes('<h2>配色與深淺色</h2>') && ap().includes('data-pv="light"') && ap().includes('data-pv="dark"'), '配色頁應有淺色與深色預覽');
    check((ap().match(/data-act="apTheme"/g) || []).length === 10, '配色頁應列出 10 個主題');
    act({ act: 'apTheme', v: 'eyecare' });
    check(doc.style.props['--b-tile'] === BTT.eyecare.light.tile && doc.style.props['--bg'] === BTT.eyecare.light.page, '夜間護眼淺色應套到盤面與頁面');
    check(doc.style.props['--star-major'] === BTT.eyecare.light.main, '星曜顏色預設跟隨主題');
    act({ act: 'apMode', v: 'dark' });
    check(doc._cls.has('dark') && doc.style.props['--b-tile'] === BTT.eyecare.dark.tile, '深色時用夜間護眼的深色版');
    check(doc.style.props['--star-major'] === BTT.eyecare.dark.main, '深色星曜色跟隨主題');
    act({ act: 'apHua', v: 'cvd' });
    check(doc.style.props['--h-lu'] === BTH.cvd.dark['hua.祿'] && doc.style.props['--l-n'] === BTH.cvd.dark['layer.本命'], '色弱友善四化配色');
    act({ act: 'apMode', v: 'light' });
    act({ act: 'apStar', v: 'imperial' });
    check(doc.style.props['--star-major'] === '#6a1b9a', '淺色可另選星曜配色盤');
    act({ act: 'apStar', v: 'theme' });
    act({ act: 'apHua', v: 'theme' });
    act({ act: 'apTheme', v: 'default' });
    check(doc.style.props['--b-tile'] === BTT.default.light.tile && doc.style.props['--star-major'] === BTT.default.light.main && doc.style.props['--b-grid'] === '', '恢復預設配色');
    tool('displayBtn');
  }
  act({ act: 'dsFont', v: 'wenkai' });
  check(String(doc.style.props['--font']).startsWith('"LXGW WenKai TC"'), '字型應套用');

  act({ act: 'dsCareer', v: '事業' });
  act({ act: 'dsFriend', v: '僕役' });
  check(gridHtml().includes('class="name">事業') && gridHtml().includes('class="name">僕役') &&
    !gridHtml().includes('class="name">官祿') && !gridHtml().includes('class="name">交友'), '宮格應換成事業、僕役');

  // 中宮：關掉西曆、打開命主、往上移、共用文字與代碼
  const lay = () => window.ZiweiPrefs.centerLayoutOf(JSON.parse(localStorage.getItem('ziwei.prefs')).centerLayout);
  const k = (id) => lay().findIndex((i) => i.id === id);
  act({ act: 'dsToggle', k: String(k('solar')) });
  check(!store.center.innerHTML.includes('<b>西曆</b>'), '關掉西曆後中宮不顯示');
  act({ act: 'dsToggle', k: String(k('mingzhu')) });
  check(store.center.innerHTML.includes('<b>命主</b>'), '打開命主身主');
  const before = k('mingzhu');
  act({ act: 'dsUp', k: String(before) });
  check(k('mingzhu') === before - 1, '▲ 應往上移一格');
  document.getElementById('dsText').value = '大耕工作室 ';
  act({ act: 'dsCode', v: '流年干支' });
  check(JSON.parse(localStorage.getItem('ziwei.prefs')).centerText === '大耕工作室 {流年干支}', '代碼應插入共用文字');
  check(store.center.innerHTML.includes('大耕工作室 丙午'), '中宮共用文字應帶入代碼');
  act({ act: 'dsCenterReset' });
  check(store.center.innerHTML.includes('<b>西曆</b>') && !store.center.innerHTML.includes('<b>命主</b>'), '恢復預設');

  // 這張盤的中宮文字：先存盤，再從命盤資料寫
  store.saveBtn.onclick();
  document.getElementById('svName').value = '甲同學';
  act({ act: 'svSave' });
  store.center.onclick();
  check(store.sheetContent.innerHTML.includes('這張盤的中宮文字') && store.sheetContent.innerHTML.includes('data-act="ciSave"'), '已存盤時可寫中宮文字');
  document.getElementById('ciNote').value = '{姓名} 問：換工作 {虛歲}歲';
  act({ act: 'ciSave' });
  check(store.center.innerHTML.includes('甲同學 問：換工作 37歲'), '中宮應顯示這張盤的文字');
  const rec = JSON.parse(localStorage.getItem('ziwei.history')).find((r) => r.name === '甲同學');
  check(rec && rec.centerNote === '{姓名} 問：換工作 {虛歲}歲', '紀錄應存 centerNote');
  // 重新排盤（remember）後 centerNote 不應遺失
  store.form.handlers.submit({ preventDefault() {} });
  check(JSON.parse(localStorage.getItem('ziwei.history')).find((r) => r.name === '甲同學').centerNote, '重新排盤後 centerNote 保留');

  // 宮名轉換：面板內「官祿宮」都換成「事業宮」，逐字稿（<!--raw-->）保留原文
  localStorage.setItem('ziwei.prefs', JSON.stringify({ palaceCareer: '事業' }));
  store.form.handlers.submit({ preventDefault() {} });
  const cellOf = (name) => store.grid.children.find((c) => c.innerHTML && c.innerHTML.includes('class="name">' + name));
  let rawSeen = 0, leaked = 0;
  store.grid.children.filter((c) => c.className === 'cell').forEach((c) => {
    press(c);
    const html = store.sheetContent.innerHTML;
    const parts = html.split(/(<!--raw-->[\s\S]*?<!--\/raw-->)/);
    parts.forEach((seg) => { if (seg.startsWith('<!--raw-->')) rawSeen++; else if (/官祿宮|官祿(?!主)/.test(seg)) leaked++; });
  });
  check(cellOf('事業') && !cellOf('官祿'), '選事業後宮格應顯示事業');
  check(rawSeen > 0, '宮位面板應有逐字稿原文區段');
  check(leaked === 0, '逐字稿以外不應再出現「官祿」，實得 ' + leaked + ' 段');
  localStorage.setItem('ziwei.prefs', '{}');
  store.form.handlers.submit({ preventDefault() {} });
}

// ---------------------------------------------------------- 第 2 批：流年快捷鍵、飛星連線、箭頭樣式、飛化總表
{
  const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  localStorage.setItem('ziwei.prefs', '{}');
  store.date.value = '1990-07-12';
  store.time.value = '04:56';
  store.gender.value = '男';
  store.year.value = '2026';
  store.form.handlers.submit({ preventDefault() {} });

  // 流年快捷鍵
  const ty = Z.toLunar({ y: new Date().getFullYear(), m: new Date().getMonth() + 1, d: new Date().getDate() }).year;
  const gz = (y) => Z.GAN[((y - 4) % 10 + 10) % 10] + Z.ZHI[((y - 4) % 12 + 12) % 12];
  const pc = store.pchips.innerHTML;
  check(pc.includes('去年 ' + gz(ty - 1)) && pc.includes('今年 ' + gz(ty)) && pc.includes('明年 ' + gz(ty + 1)) && pc.includes('>不疊<'), '流年分頁應有去年／今年／明年／不疊');
  store.periodBar.onclick(click({ y: '' }));
  check(store.year.value === '' && store.ptabs.innerHTML.includes('<b>不疊</b>'), '不疊應關掉流年');
  store.periodBar.onclick(click({ y: String(ty + 1), k: 'q' }));
  check(store.ptabs.innerHTML.includes('<b>' + (ty + 1) + '</b>'), '明年快捷鍵');
  store.year.value = '2026';
  store.form.handlers.submit({ preventDefault() {} });

  // 飛星：單擊顯示、再點看解讀、雙擊隱藏／顯示
  const cellOf = (name) => store.grid.children.find((c) => c.className === 'cell' && c.innerHTML.includes('class="name">' + name));
  const layer = () => store.grid.children.find((c) => c.id === 'flyLayer');
  const ming = cellOf('命宮');
  ming.onclick();
  check(layer().innerHTML.startsWith('<svg') && layer().innerHTML.includes('<path'), '單擊應畫出飛星連線');
  check(store.flyBar.innerHTML.includes('飛星：命宮（'), '提示列應顯示飛星來源（命宮不重複「宮」）');
  store.sheetContent.innerHTML = '';
  ming.onclick();
  await wait(320);
  check(store.sheetContent.innerHTML.includes('<h2>命宮'), '再點同一宮應開解讀');
  ming.onclick(); ming.onclick();
  await wait(10);
  check(layer().innerHTML === '' && store.flyBar.innerHTML.includes('飛星已隱藏'), '雙擊應隱藏飛星');
  ming.onclick(); ming.onclick();
  check(layer().innerHTML.startsWith('<svg'), '再雙擊應顯示飛星');
  const fu = cellOf('夫妻');
  fu.onclick();
  await wait(320);
  check(store.flyBar.innerHTML.includes('飛星：夫妻宮（'), '單擊其他宮應換飛星來源');

  // 箭頭樣式：盤面與預覽跟著換
  tool('displayBtn');
  check(store.sheetContent.innerHTML.includes('data-act="dsTab" data-v="hua"'), '顯示設定應分頁');
  act({ act: 'dsTab', v: 'hua' });
  check(store.sheetContent.innerHTML.includes('宮干飛出箭頭') && store.sheetContent.innerHTML.includes('<svg'), '顯示設定應有箭頭預覽');
  act({ act: 'arPreset', v: '醒目' });
  check(JSON.parse(localStorage.getItem('ziwei.prefs')).arrowStyle.head === 'triangle', '樣式組應存檔');
  check(layer().innerHTML.includes('stroke-width="3.4"'), '盤面線寬應換成粗');
  act({ act: 'arColor', h: '忌', v: String(window.ZiweiPrefs.HUA_PALETTE[4]) });
  check(store.sheetContent.innerHTML.includes('#b3121b'), '預覽應換成新的化忌顏色');
  act({ act: 'arCurved', v: '0' });
  check(!layer().innerHTML.includes(' Q') && layer().innerHTML.includes(' L'), '直線模式');
  act({ act: 'arReset' });
  check(!JSON.parse(localStorage.getItem('ziwei.prefs')).arrowStyle && layer().innerHTML.includes(' Q'), '恢復預設');

  // 飛化總表
  tool('flyTableBtn');
  const ft = store.sheetContent.innerHTML;
  check(ft.includes('十二宮飛化總表') && ft.includes('忌入最多') && (ft.match(/data-act="ftGo"/g) || []).length === 12, '飛化總表應列 12 宮');
  act({ act: 'ftMode', v: 'out' });
  check(store.sheetContent.innerHTML.includes('class="pchip on" data-act="ftMode" data-v="out"'), '切到飛出去向');
  act({ act: 'ftMode', v: 'karma' });
  {
    const kh = store.sheetContent.innerHTML;
    const arch = window.ZiweiTools.evaluateInternalExternalMatrix(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' })).archetype;
    check(kh.includes('class="pchip on" data-act="ftMode" data-v="karma"') && kh.includes('六內（我宮）vs 六外（他宮）體用得失') &&
      kh.includes('飛星特殊忌格（十二忌論）') && kh.includes('欽天自化法象生年') && kh.includes(arch), '因果忌格分頁應有三張卡與體用類型');
    check(!kh.includes('class="ftable"'), '因果忌格分頁不顯示飛入飛出表');
  }
  act({ act: 'ftGo', v: '0' });
  check(store.flyBar.innerHTML.includes('飛星：' + Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' }).palaces[0].name), '點宮名應在盤上顯示該宮飛星');
  store.flyBar.onclick({ target: { closest: () => ({ dataset: { fly: 'clear' } }) } });
  check(store.flyBar.innerHTML === '' && layer().innerHTML === '', '✕ 應清除飛星');

  // 本盤格局總覽（目前盤面疊著流年：本命格局＋疊盤才成立的標「流年」）
  tool('patternOverviewBtn');
  {
    const c0 = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' });
    const natalN = Z.patternOverview(Z.findPatterns(c0, window.PATTERNS, null, true)).total;
    let po = store.sheetContent.innerHTML;
    const num = (re) => +((po.match(re) || [])[1] || -1);
    const total = num(/全部 (\d+)/), ji = num(/吉格 (\d+)/), xiong = num(/凶格 (\d+)/), zhong = Math.max(0, num(/中格 (\d+)/));
    const pals = [...po.matchAll(/data-act="poPal" data-v="(\d+)">[^<]* (\d+)</g)];
    check(po.includes('本盤格局總覽') && total > natalN && ji + xiong + zhong === total, '格局總覽依吉凶中分組，數量加總一致（含流年）');
    check((po.match(/data-act="poGo"/g) || []).length === total && pals.reduce((a, m) => a + +m[2], 0) === total, '每條格局都有「看這一宮」，宮位分布加總一致');
    check((po.match(/・流年/g) || []).length === total - natalN, '只在疊盤成立的格局標「流年」');
    act({ act: 'poKind', v: '凶' });
    po = store.sheetContent.innerHTML;
    check(!po.includes('吉格（') && po.includes('凶格（' + xiong + '）'), '切到凶格只顯示凶格');
    act({ act: 'poKind', v: '' });
    act({ act: 'poPal', v: pals[0][1] });
    po = store.sheetContent.innerHTML;
    check((po.match(/data-act="poGo"/g) || []).length === +pals[0][2], '點宮位只看該宮格局');
    act({ act: 'poGo', v: pals[0][1] });
    check(store.sheetContent.innerHTML.includes('<h2>' + c0.palaces[+pals[0][1]].name), '看這一宮應開宮位詳情');
    // 全部格局一覽與成立條件（N8；同 App feature_ui_test「全部格局一覽」）
    tool('patternOverviewBtn');
    check(store.sheetContent.innerHTML.includes('成立條件（全部符合才算）') && store.sheetContent.innerHTML.includes('data-act="poCatalog"'), '總覽每條格局附成立條件與一覽入口');
    act({ act: 'poCatalog' });
    const list = () => (store.pcList && store.pcList.innerHTML) || store.sheetContent.innerHTML;
    const cnt = (re) => (list().match(re) || []).length;
    const nAll = cnt(/data-pc="/g);
    check(store.sheetContent.innerHTML.includes('全部格局一覽') && nAll === window.PATTERNS.patterns.length, '一覽列出全部 ' + nAll + ' 條規則');
    check(list().includes('・三方四正有沖破（化忌、地空、地劫任一）') && list().includes('ch11-26'), '成立條件文字與講義出處');
    act({ act: 'pcFilter', v: 'hit' });
    const nHit = cnt(/data-pc="/g);
    const natalIds = new Set(Z.findPatterns(c0, window.PATTERNS, null, true).map((h) => h.id));
    check(nHit === natalIds.size && cnt(/✓ 本盤成立：/g) === nHit, '本盤成立 ' + nHit + ' 條（與引擎一致）');
    act({ act: 'pcFilter', v: 'miss' });
    check(cnt(/data-pc="/g) === nAll - nHit && cnt(/本盤未成立/g) === nAll - nHit, '未成立篩選');
    act({ act: 'pcFilter', v: 'all' });
    document.getElementById('pcQ').value = '祿逢沖破';
    document.getElementById('pcQ').oninput();
    check(cnt(/data-pc="/g) === 1 && list().includes('data-pc="lu_feng_chong_po"'), '搜尋格局名稱');
  }

  // 合盤四柱：晚子時「當日」不把日柱往後
  const c23 = Z.chartFromSolar({ y: 1995, m: 12, d: 7, h: 23, mi: 30 }, '女', { lateZi: '當日' });
  const p23 = window.ZiweiExtra.pillars(c23, { y: 1995, m: 12, d: 7, h: 23, mi: 30 });
  check(JSON.stringify(p23) === JSON.stringify(window.Bazi.ziweiPillars(c23)), '合盤四柱應依晚子時門派');
}

// ---------------------------------------------------------- 第 3 批：講義原文、影片跳播、課程收藏筆記、全文搜尋、AI 助教
{
  const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
  const link = (ds) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-lec],[data-vid]' ? { dataset: ds } : null) } });
  const lp = (v) => store.modal.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-lp]' ? { dataset: { lp: v }, disabled: false } : null) } });
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  localStorage.setItem('ziwei.prefs', '{}');
  store.date.value = '1990-07-12';
  store.time.value = '04:56';
  store.gender.value = '男';
  store.year.value = '2026';
  store.form.handlers.submit({ preventDefault() {} });

  // 宮位解讀：講義頁碼與影片連結
  const press = (c) => c.oncontextmenu({ preventDefault() {} });
  const cells = store.grid.children.filter((c) => c.className === 'cell');
  let lecLinks = 0, vidLinks = 0;
  cells.forEach((c) => { press(c); const h = store.sheetContent.innerHTML; lecLinks += (h.match(/data-lec="/g) || []).length; vidLinks += (h.match(/data-vid="/g) || []).length; });
  check(lecLinks > 20 && vidLinks > 5, '宮位解讀應有講義頁碼與影片連結（' + lecLinks + '／' + vidLinks + '）');

  // 講義原文：開頁、下一頁、關閉
  link({ lec: 'ch9-10|104' });
  await wait(5);
  check(store.modal._class.has('open') && store.modalBody.innerHTML.includes('簡少年講義 ch9-10　第 104 頁') && store.modalBody.innerHTML.includes('田宅宮代表家運變動'), '講義原文應開在第 104 頁');
  lp('105');
  await wait(5);
  check(store.modalBody.innerHTML.includes('第 105 頁'), '下一頁');
  lp('close');
  check(!store.modal._class.has('open'), '關閉講義');

  // 講義書籤與劃線（鍵與 App 相同）
  const lm = (ds) => store.modal.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-lm]' ? { dataset: ds } : null) } });
  const learned = () => JSON.parse(localStorage.getItem('ziwei.learning') || '{}');
  link({ lec: 'ch9-10|104' });
  await wait(5);
  check(store.modalBody.innerHTML.includes('data-lm="bm"') && store.modalBody.innerHTML.includes('data-lm="hl"'), '講義頁應有書籤與劃線鈕');
  lm({ lm: 'bm' });
  await wait(5);
  check(learned()['lecture-mark:ch9-10:104:bm']?.kind === 'bookmark' && store.modalBody.innerHTML.includes('🔖 移除書籤'), '加書籤');
  lm({ lm: 'hl' });
  check(store.modalBody.innerHTML.includes('id="lhQuote"'), '劃線表單');
  document.getElementById('lhQuote').value = '不在這一頁的字';
  document.getElementById('lhNote').value = '';
  lm({ lm: 'save' });
  check(document.getElementById('lhErr').textContent === '這一頁找不到這段文字', '劃線文字不在本頁要擋下');
  document.getElementById('lhQuote').value = '田宅宮代表家運變動';
  document.getElementById('lhNote').value = '家運';
  lm({ lm: 'color', v: 'green' });
  check(store.modalBody.innerHTML.includes('data-lm="color" data-v="green"') && /pchip on" data-lm="color" data-v="green"/.test(store.modalBody.innerHTML), '選綠色');
  document.getElementById('lhQuote').value = '田宅宮代表家運變動';
  document.getElementById('lhNote').value = '家運';
  lm({ lm: 'save' });
  await wait(5);
  const hlKey = Object.keys(learned()).find((k) => k.startsWith('lecture-mark:ch9-10:104:') && !k.endsWith(':bm'));
  check(hlKey && learned()[hlKey].color === 'green' && learned()[hlKey].note === '家運' && learned()[hlKey].quote === '田宅宮代表家運變動', '劃線存檔');
  check(store.modalBody.innerHTML.includes('<mark class="hl-green">田宅宮代表家運變動</mark>') && store.modalBody.innerHTML.includes('本頁書籤與劃線'), '講義上畫出劃線與本頁清單');
  lm({ lm: 'edit', k: hlKey });
  check(store.modalBody.innerHTML.includes('劃線附註') && store.modalBody.innerHTML.includes('readonly'), '改附註時不能改劃線文字');
  document.getElementById('lhNote').value = '家運變動要看田宅';
  lm({ lm: 'color', v: 'pink' });
  document.getElementById('lhNote').value = '家運變動要看田宅';
  lm({ lm: 'save' });
  await wait(5);
  check(learned()[hlKey].color === 'pink' && learned()[hlKey].note === '家運變動要看田宅', '改顏色與附註');
  lm({ lm: 'del', k: hlKey });
  await wait(5);
  check(learned()[hlKey].deleted === true && !store.modalBody.innerHTML.includes('<mark'), '刪除劃線留下墓碑、不再畫');
  lp('close');

  // 影片：沒選過檔案先請使用者選；選到對的集數就播放並跳秒
  link({ vid: '6|07:36' });
  check(store.modalBody.innerHTML.includes('選取影片') && store.modalBody.innerHTML.includes('id="vidPick"'), '未選影片時應請使用者選檔');
  document.getElementById('vidPick').handlers.change({ target: { files: [{ name: '05_第5节.mp4' }] } });
  check(store.modalBody.innerHTML.includes('已選的影片裡沒有第 6 集'), '選錯集數應提示');
  document.getElementById('vidPick').handlers.change({ target: { files: [{ name: '06_第6节 紫微斗数主星杀破狼入十二宮_17816.mp4' }] } });
  const player = document.getElementById('vidPlayer');
  check(store.modalBody.innerHTML.includes('<video id="vidPlayer"'), '選到第 6 集應開播放器');
  player.duration = 3600;
  player.play = () => Promise.resolve();
  player.handlers.loadedmetadata();
  check(player.currentTime === 456, '應跳到 07:36（456 秒），實得 ' + player.currentTime);
  lp('close');

  // 課程：收藏、已讀、筆記；篩選
  store.lecBtn.onclick();
  const ep = window.LECTURES.episodes[0], sec = ep.sections[0];
  const key = 'section:' + ep.video + ':' + sec.time;
  check(store.sheetContent.innerHTML.includes('data-act="lcRead"') && store.sheetContent.innerHTML.includes('▶ 播放 ' + sec.time), '課程應有已讀、播放');
  act({ act: 'lcRead', k: key, ep: String(ep.video) });
  act({ act: 'lcFav', k: key, ep: String(ep.video) });
  document.getElementById('note-' + ep.video + '-0').value = '命財官三方要合看';
  act({ act: 'lcNote', k: key, ep: String(ep.video), id: 'note-' + ep.video + '-0' });
  const ln = JSON.parse(localStorage.getItem('ziwei.learning'))[key];
  check(ln.read === true && ln.favorite === true && ln.note === '命財官三方要合看', '已讀、收藏、筆記應存檔（鍵與 App 相同）');
  check(store.sheetContent.innerHTML.includes('已讀 1/' + ep.sections.length) && store.sheetContent.innerHTML.includes('我的筆記：命財官三方要合看'), '課程應顯示已讀數與筆記');
  act({ act: 'lcFilter', v: '收藏' });
  check((store.sheetContent.innerHTML.match(/<details class="notes"/g) || []).length === 1, '收藏篩選只剩一集');
  act({ act: 'lcFilter', v: '全部' });

  // 影片時間筆記：預設帶本節起點、快速調整、存檔後在本節下方，點了從該秒播放
  check(store.sheetContent.innerHTML.includes('data-act="vnAdd"'), '分節應有「記一筆」');
  act({ act: 'vnAdd', ep: String(ep.video), t: sec.time });
  check(store.modalBody.innerHTML.includes('第 ' + ep.video + ' 集　記一筆') && store.modalBody.innerHTML.includes('value="' + sec.time + '"'), '記一筆預設帶入本節起點');
  document.getElementById('vnTime').value = '00:10';
  document.getElementById('vnNote').value = '';
  lm({ lm: 'vnShift', v: '10' });
  check(store.modalBody.innerHTML.includes('value="00:20"'), '+10 秒');
  document.getElementById('vnTime').value = 'abc';
  document.getElementById('vnNote').value = '重點';
  lm({ lm: 'vnSave' });
  check(document.getElementById('vnErr').textContent.includes('時間格式不正確'), '時間打錯要擋下');
  document.getElementById('vnTime').value = '00:20';
  lm({ lm: 'vnSave' });
  const vnKey = Object.keys(learned()).find((k) => k.startsWith('video-note:' + ep.video + ':'));
  check(vnKey && learned()[vnKey].seconds === 20 && learned()[vnKey].note === '重點' && !store.modal._class.has('open'), '影片筆記存檔');
  check(store.sheetContent.innerHTML.includes('data-vid="' + ep.video + '|00:20">▶ 00:20</a> 重點'), '筆記顯示在本節下方、可從該秒播放');

  // 我的書籤與筆記
  tool('studyMarksBtn');
  check(store.sheetContent.innerHTML.includes('我的書籤與筆記') && store.sheetContent.innerHTML.includes('講義書籤 1、劃線 0、影片筆記 1'), '整理頁計數');
  act({ act: 'smFilter', v: '影片' });
  check(store.sheetContent.innerHTML.includes('影片 第 ' + ep.video + ' 集 00:20') && !store.sheetContent.innerHTML.includes('講義 ch9-10 p104'), '只看影片');
  act({ act: 'smFilter', v: '全部' });
  check(store.sheetContent.innerHTML.includes('講義 ch9-10 p104　書籤'), '全部含書籤');
  act({ act: 'smOpen', k: 'lecture-mark:ch9-10:104:bm' });
  await wait(5);
  check(store.modalBody.innerHTML.includes('第 104 頁'), '點書籤開講義頁');
  lp('close');
  act({ act: 'smDel', k: vnKey });
  check(learned()[vnKey].deleted === true && store.sheetContent.innerHTML.includes('影片筆記 0'), '整理頁刪除');
  act({ act: 'smFilter', v: '全部' });

  // 播放影片記住目前秒數，按「⏱ 記一筆」或回到課程記一筆會自動帶入
  store.sheet.handlers.click({ target: { closest: (sel) => (sel === '[data-lec],[data-vid]' ? { dataset: { vid: ep.video + '|' + sec.time } } : null) } });
  check(store.modalBody.innerHTML.includes('選取影片'), '未選檔案時先提示選取影片');
  document.getElementById('vidPick').handlers.change({ target: { files: [{ name: ep.video + '_lesson.mp4' }] } });
  check(store.modalBody.innerHTML.includes('id="vidPlayer"') && store.modalBody.innerHTML.includes('id="vidNoteBtn"'), '播放介面包含記一筆按鈕');
  store.vidPlayer.currentTime = 185;
  store.vidPlayer.handlers.timeupdate();
  store.vidNoteBtn.onclick();
  check(store.modalBody.innerHTML.includes('第 ' + ep.video + ' 集　記一筆') && store.modalBody.innerHTML.includes('value="03:05"'), '播放器內記一筆自動帶入 03:05');
  lp('close');
  tool('lecBtn');
  act({ act: 'vnAdd', ep: String(ep.video), t: sec.time });
  check(store.modalBody.innerHTML.includes('value="03:05"'), '回到課程按記一筆也帶入上次播放秒數');
  lp('close');

  // 看盤題庫（同 App quiz_ui_test）：固定種子，隨機生辰出題 → 答錯進複習卡與統計 → 答對；目前命盤也出得了題
  {
    const Q = window.ZiweiQuiz;
    const escHtmlT = (t) => String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
    window.__quizSeed = 300;
    tool('quizBtn');
    const html = () => store.sheetContent.innerHTML;
    check(html().includes('看盤題庫') && html().includes('開始出題') && html().includes('pchip on" data-act="qzSource" data-v="目前命盤"'), '題庫頁：有目前命盤時預設用它');
    act({ act: 'qzSource', v: '隨機生辰' });
    act({ act: 'qzNext' });
    const allTypes = Q.TYPES.map((t) => t.id), year = new Date().getFullYear();
    const qOf = (seed) => { const b = Q.randomBirth(seed); return Q.next(Z.chartFromSolar({ y: b.y, m: b.m, d: b.d, h: b.h, mi: b.mi }, b.gender), allTypes, seed, { year }); };
    const q1 = qOf(301);
    check(html().includes(escHtmlT(q1.prompt)) && html().includes('id="quizBoard"') && html().includes('隨機生辰<br>'), '出第一題（隨機生辰）');
    const wrong = (q1.answer + 1) % 4;
    act({ act: 'qzPick', v: String(wrong) });
    check(html().includes('答錯了，正解是 ' + 'ABCD'[q1.answer]) && html().includes('依據：' + escHtmlT(q1.basis)), '答錯顯示正解與依據');
    const card = learned()['study-card:quiz-' + q1.type + '-' + q1.seed];
    check(card && require('./research.js').validCard(card) && card.question.startsWith('【隨機生辰】'), '答錯進複習卡（鍵與 App 相同）');
    check(learned()['quiz-stat:' + q1.type].attempts === 1 && learned()['quiz-stat:' + q1.type].correct === 0, '記答題統計');
    act({ act: 'qzPick', v: String(q1.answer) });
    check(learned()['quiz-stat:' + q1.type].attempts === 1, '答過的題不能再答');
    act({ act: 'qzNext' });
    const q2 = qOf(302);
    check(html().includes(escHtmlT(q2.prompt)), '下一題');
    act({ act: 'qzPick', v: String(q2.answer) });
    check(html().includes('答對了') && !learned()['study-card:quiz-' + q2.type + '-' + q2.seed], '答對不加卡');
    // 小盤四化：預設隱藏，打開後化忌的星帶「忌」
    const b2 = Q.randomBirth(302), c2 = Z.chartFromSolar({ y: b2.y, m: b2.m, d: b2.d, h: b2.h, mi: b2.mi }, b2.gender);
    const ji = c2.palaces.flatMap((p) => Object.entries(p.sihua)).find(([, h]) => h === '忌')[0];
    check(!html().includes(ji + '忌</span>'), '小盤預設隱藏四化');
    act({ act: 'qzHide' });
    check(html().includes(ji + '忌</span>'), '打開四化');
    // 只留一種題型；目前命盤
    Q.TYPES.filter((t) => t.id !== 'flank').forEach((t) => act({ act: 'qzType', v: t.id }));
    check((html().match(/pchip on" data-act="qzType"/g) || []).length === 1, '只剩夾宮題');
    act({ act: 'qzType', v: 'flank' });
    check((html().match(/pchip on" data-act="qzType"/g) || []).length === 1, '至少留一種題型');
    act({ act: 'qzSource', v: '目前命盤' });
    act({ act: 'qzNext' });
    check(html().includes('宮被哪些星成對相夾？') || html().includes('出不了'), '目前命盤出夾宮題');
    act({ act: 'qzSource', v: '講義範例盤' });
    act({ act: 'qzNext' });
    check(html().includes('講義 ') && html().includes('id="quizBoard"'), '講義範例盤也能出題');
    check(/最常錯|還沒答過/.test(html()) && html().includes('各題型答對率'), '答對率統計');
    delete window.__quizSeed;
  }

  // 講義範例盤練習（同 App practice_ui_test）
  {
    const PR = window.ZiweiPractice;
    const html = () => store.sheetContent.innerHTML;
    const EXS = window.ZiweiJianExamples.examples;
    tool('practiceBtn');
    await wait(5);
    check(html().includes('講義範例盤練習') && html().includes('60 張範例盤（已做 0 張）') && html().includes('本命盤天同星化祿'), '範例盤清單');
    act({ act: 'prCh', v: 'Ch12 愛情實戰' });
    await wait(5);
    check((html().match(/data-act="prOpen"/g) || []).length === EXS.filter((e) => e.chapter === 'Ch12 愛情實戰').length, '依章節篩選');
    act({ act: 'prOpen', v: 'ch11-26-36' });
    const ex = EXS.find((e) => e.id === 'ch11-26-36'), chart = PR.chartOf(ex), checks = PR.checkpoints(chart, ex);
    check(html().includes('正桃花何時來？') && html().includes('id="quizBoard"') && html().includes('講義 ch11-26 p36'), '開範例盤');
    act({ act: 'prPick', k: '0', v: String((checks[0].answer + 1) % 4) });
    act({ act: 'prPick', k: '1', v: String(checks[1].answer) });
    check(html().includes('✗ ' + checks[0].basis) && html().includes('✓ ' + checks[1].basis), '檢核題馬上看對錯');
    document.getElementById('prConclusion').value = '夫妻宮借紫微、貪狼，宮干化忌入官祿';
    act({ act: 'prReveal' });
    const rec = learned()[PR.keyOf(ex)];
    check(PR.validRecord(rec) && rec.attempts === 1 && rec.score === 1 && rec.answers.join() === [(checks[0].answer + 1) % 4, checks[1].answer, -1, -1, -1].join(), '翻開對照記一次');
    check(html().includes('檢核題 1/5') && html().includes('・夫妻宮主星：紫微、貪狼（借對宮）') && html().includes('可以再看看') &&
      html().includes('data-lec="ch11-26|36"') && html().includes('如何從「夫妻宮」看明年愛情運（p35）'), '結論提示、講義原文、實戰提示');
    act({ act: 'prSelf', v: '不會' });
    document.getElementById('prAfter').value = '課程：先看流年夫妻宮';
    act({ act: 'prSave' });
    const rec2 = learned()[PR.keyOf(ex)], card = learned()[PR.cardKey(ex)];
    check(rec2.attempts === 1 && rec2.self === '不會' && rec2.after === '課程：先看流年夫妻宮', '自評與看完課程後的正解');
    check(card && require('./research.js').validCard(card) && card.answer.includes('看完課程後的正解：課程：先看流年夫妻宮') && html().includes('已存檔，並加入複習卡'), '自評不會進複習卡（鍵與 App 相同）');
    act({ act: 'prBack' });
    await wait(5);
    check(html().includes('做過 1 次・檢核 1/5・自評 不會'), '清單顯示做過的狀態');
  }

  // 全文搜尋
  tool('kbSearchBtn');
  document.getElementById('ksQ').value = '七殺 命宮';
  document.getElementById('ksQ').handlers.input();
  check(store.ksOut.innerHTML.includes('找到 9 筆'), '搜尋「七殺 命宮」應 9 筆（與 App 相同）：' + store.ksOut.innerHTML.slice(0, 40));
  act({ act: 'ksKind', v: '逐字稿' });
  check(store.ksOut.innerHTML.includes('找到 '), '分類篩選');
  const firstHit = /data-v="(\d+)"/.exec(store.ksOut.innerHTML);
  act({ act: 'ksOpen', v: firstHit[1] });
  check(store.sheetContent.innerHTML.includes('<!--raw-->') && store.sheetContent.innerHTML.includes('回搜尋結果'), '搜尋結果應開詳細內容（原文不換宮名）');
  act({ act: 'ksBack' });
  act({ act: 'ksKind', v: '課程' });
  document.getElementById('ksQ').value = '本命盤';
  document.getElementById('ksQ').handlers.input();
  const courseHit = /data-v="(\d+)"/.exec(store.ksOut.innerHTML);
  act({ act: 'ksOpen', v: courseHit[1] });
  check(store.sheetContent.innerHTML.includes('吳明光課程大綱') && store.sheetContent.innerHTML.includes('lsec focus'), '課程結果應開課程並定位分節');
  act({ act: 'lcFilter', v: '全部' });

  // AI 助教
  tool('aiBtn');
  check(store.sheetContent.innerHTML.includes('核心格局') && store.sheetContent.innerHTML.includes('化忌解厄'), 'AI 本地論斷');
  act({ act: 'aiTab', v: 'gemini' });
  document.getElementById('aiKey').value = '';
  document.getElementById('aiQ').value = '我適合創業嗎';
  act({ act: 'aiAsk' });
  check(store.aiOut.innerHTML.includes('請先填寫 Google Gemini 的 API Key'), '沒有金鑰應提示');
  document.getElementById('aiKey').value = 'KEY123';
  document.getElementById('aiModel').value = '';
  document.getElementById('aiRememberKey').checked = true;
  act({ act: 'aiSaveKey' });
  check(JSON.parse(localStorage.getItem('ziwei.gemini')).key === 'KEY123', '金鑰應存在本機');
  document.getElementById('aiRememberKey').checked = false;
  act({ act: 'aiSaveKey' });
  check(!JSON.parse(localStorage.getItem('ziwei.gemini')).key && document.getElementById('aiKey').value === 'KEY123', '取消記住金鑰後應移除持久資料並保留本次使用');
  let sent;
  globalThis.fetch = async (url, init) => { sent = [url, init.headers['x-goog-api-key'], JSON.parse(init.body).contents[0].parts[0].text]; return { status: 200, text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text: '建議先兼職試水溫 [T1]\n引用：T1、T2' }] } }] }) }; };
  act({ act: 'aiQuick', v: '0' });
  await wait(10);
  check(sent && sent[0].includes('gemini-flash-latest:generateContent') && sent[1] === 'KEY123', 'Gemini 請求網址與金鑰');
  check(store.aiOut.innerHTML.includes('建議先兼職試水溫'), 'Gemini 回答應顯示');
  check(sent[2].includes('【相關教材條目】') && sent[2].includes('[T1] ') && sent[2].includes('引用：'), '提問應附上教材條目與引用規則');
  check(sent[2].includes('【紫微斗數命盤】') && sent[2].includes('【十二宮】') && sent[2].includes('父母宮（') && !sent[2].includes('（以上由紫微斗數排盤 App 產生'),
    '提問應附上整張命盤文字（不含給外部 AI 的提示行）');
  check(store.sheetContent.innerHTML.includes('id="aiChartNote"'), 'AI 助教應說明會附上整張命盤');
  check(store.aiOut.innerHTML.includes('引用的教材（2 條）') && store.aiOut.innerHTML.includes('[T2]'), '回答下方應列出引用的教材');
  document.getElementById('aiRefs').checked = false;
  act({ act: 'aiQuick', v: '0' });
  await wait(10);
  check(!sent[2].includes('【相關教材條目】') && !store.aiOut.innerHTML.includes('引用的教材'), '關掉「附上教材」就不附');
  // 多家 AI 服務：快捷晶片、下拉選單與動態教學；切到 Claude，請求送到 Anthropic
  check(store.sheetContent.innerHTML.includes('id="aiProviderChips"') && store.sheetContent.innerHTML.includes('id="aiProvider"') &&
    store.sheetContent.innerHTML.includes('Anthropic Claude') && store.sheetContent.innerHTML.includes('OpenRouter') &&
    store.sheetContent.innerHTML.includes('Perplexity') && store.sheetContent.innerHTML.includes('Ollama'), 'AI 設定應列出多家服務與快捷晶片');
  act({ act: 'aiPickProvider', v: 'qwen' });
  check(document.getElementById('aiProvider').value === 'qwen' && store.aiKeyHelpBtn.style.display === '' &&
    store.aiKeyHelpBtn.textContent === '取得金鑰教學' && store.aiProviderCaps.textContent.includes('支援看圖辨識'), '點快捷晶片可切換到 Qwen 並保留教學鈕');
  act({ act: 'aiKeyHelp' });
  check(store.aiTutorialModal.innerHTML.includes('如何取得 阿里雲 通義千問 Qwen（國際版） 金鑰') &&
    store.aiTutorialModal.innerHTML.includes('modelstudio.console.alibabacloud.com'), '教學彈窗應依目前選的服務顯示');
  act({ act: 'aiPickProvider', v: 'ollama' });
  check(document.getElementById('aiProvider').value === 'ollama' && store.aiKeyHelpBtn.textContent === '設定說明' &&
    store.aiProviderCaps.textContent.includes('免金鑰'), '切到 Ollama 顯示設定說明與免金鑰能力');
  document.getElementById('aiProvider').value = 'anthropic';
  document.getElementById('aiProvider').onchange();
  check(document.getElementById('aiKey').value === '', '換到 Claude 時不沿用 Gemini 的金鑰');
  document.getElementById('aiKey').value = 'sk-ant-test';
  document.getElementById('aiModel').value = '';
  document.getElementById('aiRememberKey').checked = true;
  act({ act: 'aiSaveKey' });
  const aiConf = JSON.parse(localStorage.getItem('ziwei.ai'));
  check(aiConf.provider === 'anthropic' && aiConf.keys.anthropic === 'sk-ant-test' && JSON.parse(localStorage.getItem('ziwei.gemini')).model === '',
    '保存 Claude 設定：記住金鑰且不動 Gemini 設定');
  let claudeReq;
  globalThis.fetch = async (url, init) => { claudeReq = [url, init.headers, JSON.parse(init.body)];
    return { status: 200, text: async () => JSON.stringify({ content: [{ type: 'text', text: 'Claude 的建議' }], stop_reason: 'end_turn' }) }; };
  act({ act: 'aiQuick', v: '1' });
  await wait(10);
  check(claudeReq && claudeReq[0] === 'https://api.anthropic.com/v1/messages' && claudeReq[1]['x-api-key'] === 'sk-ant-test' &&
    claudeReq[1]['anthropic-dangerous-direct-browser-access'] === 'true' && claudeReq[2].model === 'claude-opus-5-5' && claudeReq[2].fallbacks === 'default',
    `Claude 請求網址、標頭與模型：${JSON.stringify(claudeReq && claudeReq[1])}`);
  check(store.aiOut.innerHTML.includes('Claude 的建議'), 'Claude 回答應顯示');
  // 回答裡的宮名可點，點了回盤面標出那一宮（同 App priority_features_test「AI 回答裡的宮名可點」）
  globalThis.fetch = async () => ({ status: 200, text: async () => JSON.stringify({ content: [{ type: 'text', text: '命宮見化祿，夫妻宮要留意溝通。' }], stop_reason: 'end_turn' }) });
  act({ act: 'aiQuick', v: '1' });
  await wait(10);
  {
    const links = [...store.aiOut.innerHTML.matchAll(/class="pal-link"[^>]*data-v="(\d+)"[^>]*>([^<]+)</g)].map((m) => [m[2], +m[1]]);
    check(links.map((l) => l[0]).join() === '命宮,夫妻宮' && store.aiOut.innerHTML.includes('點畫底線的宮名'), 'AI 回答的宮名做成連結（' + links.map((l) => l[0]).join() + '）');
    const fuqi = links.find((l) => l[0] === '夫妻宮');
    act({ act: 'aiPal', v: String(fuqi ? fuqi[1] : -1) });
    const cellsNow = store.grid.children.filter((c) => c.className === 'cell');
    check(fuqi && store.hint.textContent === '已在盤面標出夫妻宮' && cellsNow[fuqi[1]]._class.has('hl-self'), '點宮名回盤面標出夫妻宮');
    tool('aiBtn');
    act({ act: 'aiTab', v: 'gemini' });
  }
  document.getElementById('aiProvider').value = 'gemini';
  document.getElementById('aiProvider').onchange();
  check(document.getElementById('aiKey').value === 'KEY123', '切回 Gemini 帶回 Gemini 的金鑰');
  document.getElementById('aiProvider').value = 'openai';
  document.getElementById('aiProvider').onchange();
  document.getElementById('aiKey').value = 'sk-x';
  document.getElementById('aiModel').value = '';
  document.getElementById('aiQ').value = '我適合創業嗎';
  act({ act: 'aiAsk' });
  check(store.aiOut.innerHTML.includes('請先填寫模型名稱'), 'OpenAI 沒填模型時應提示');
  // 還原：切回 Gemini 並保存（後面的測試預設用 Gemini）
  document.getElementById('aiProvider').value = 'gemini';
  document.getElementById('aiProvider').onchange();
  act({ act: 'aiSaveKey' });
  check(JSON.parse(localStorage.getItem('ziwei.ai')).provider === 'gemini' && JSON.parse(localStorage.getItem('ziwei.ai')).keys.anthropic === 'sk-ant-test',
    '切回 Gemini 保存：目前服務改回 Gemini，Claude 記住的金鑰仍保留');
  delete globalThis.fetch;
}

// ---------------------------------------------------------- 完整備份：匯出、還原 App 備份、再匯出
{
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  let lastBlob = null;
  globalThis.URL.createObjectURL = (b) => { lastBlob = b; return 'blob:test'; };
  global.document.body = { appendChild() {} };
  El.prototype.click = function () {};
  El.prototype.remove = function () {};
  global.FileReader = class { readAsText(f) { this.result = f.text; this.onload(); } };
  const exportNow = async () => { lastBlob = null; store.exportBtn.onclick(); return JSON.parse(await lastBlob.text()); };
  const importNow = (text) => store.importFile.handlers.change({ target: { files: [{ text }], value: 'x' } });

  localStorage.setItem('ziwei.prefs', '{}');
  localStorage.setItem('ziwei.gemini', JSON.stringify({ key: 'AIza-SHOULD-NOT-LEAK' }));
  localStorage.setItem('ziwei.ai', JSON.stringify({ provider: 'gemini', keys: { anthropic: 'sk-ant-SHOULD-NOT-LEAK' } }));
  const out1 = await exportNow();
  const savedNow = JSON.parse(localStorage.getItem('ziwei.history')).filter((i) => i.saved).length;
  check(out1.format === 'tw.dageng.ziwei.backup' && out1.schema === 1 && out1.data.records.length === savedNow && savedNow > 0, '匯出格式與已存命盤數');
  check(!JSON.stringify(out1).includes('SHOULD-NOT-LEAK'), '金鑰不入備份');
  check(store.hint.textContent.includes('已匯出完整備份'), '匯出提示');

  // 還原 App 的備份：預覽 → 合併
  const appText = require('node:fs').readFileSync(new URL('../app/fixtures/app_backup.json', import.meta.url), 'utf8');
  importNow(appText);
  check(store.sheetContent.innerHTML.includes('還原預覽') && store.sheetContent.innerHTML.includes('命盤 3 張') &&
    store.sheetContent.innerHTML.includes('回驗待辦'), '還原預覽應列出各類資料筆數');
  act({ act: 'rsGo' });
  const hist = JSON.parse(localStorage.getItem('ziwei.history'));
  check(hist.some((i) => i.id === 'rec-app-1' && i.saved && i.geng === '陽武陰同'), 'App 命盤應存進 PWA 紀錄');
  check(JSON.parse(localStorage.getItem('ziwei.prefs')).palaceCareer === '事業' &&
    store.grid.children.some((c) => c.className === 'cell' && c.innerHTML.includes('class="name">事業')), '還原的設定應立即套用');
  check(localStorage.getItem('ziwei.lateZi') === '當日' && localStorage.getItem('ziwei.labelLayers') === '2', '門派與盤面設定');
  check(JSON.parse(localStorage.getItem('ziwei.appExtra')).events.length === 1, 'App 獨有資料保存在本機');
  check(store.hint.textContent.startsWith('還原完成'), '還原完成提示');

  // 再匯出：App 資料帶回、App 的 id 保留
  const out2 = await exportNow();
  check(out2.data.events.length === 1 && out2.data.places.length === 1 && out2.data.settings.ttsRate === 1.25, '再匯出時 App 獨有資料帶回');
  check(out2.data.records.find((r) => r.id === 'rec-app-1').flow.day === 5, '再匯出時運限選擇不遺失');

  // 壞檔、舊版單張命盤
  importNow('{"format":"x"}');
  check(store.hint.textContent.includes('備份無法還原') && store.hint.textContent.includes('無法辨認'), '壞檔應提示且不改資料');
  importNow(JSON.stringify({ app: 'ziwei', version: 1, input: { date: '1985-03-05', time: '15:20', gender: '女', year: '2026' } }));
  check(store.date.value === '1985-03-05' && store.gender.value === '女', '舊版單張命盤 JSON 應直接排盤');

  // 收尾：恢復預設設定與命盤，免得影響後面的測試
  localStorage.setItem('ziwei.prefs', '{}');
  localStorage.setItem('ziwei.lateZi', '隔日');
  localStorage.setItem('ziwei.labelLayers', '1');
  store.date.value = '1990-07-12';
  store.gender.value = '男';
  await wait(1);

  // ---------------------------------------------------------- 轉宮查詢測試
  store.turnBtn.onclick();
  check(store.sheetContent.innerHTML.includes('轉宮查詢') &&
        store.sheetContent.innerHTML.includes('基準：父母') &&
        store.sheetContent.innerHTML.includes('相對：疾厄'), '轉宮查詢面板應正確展開');
  const relMarkBtn = document.getElementById('relMarkBtn');
  if (relMarkBtn && relMarkBtn.onclick) relMarkBtn.onclick();
  check(store.grid.children.some((c) => c.classList && c.classList.contains('hl-rel')), '轉宮應在盤面上高亮');

  // ---------------------------------------------------------- 分享圖片彈窗測試
  store.share.onclick();
  check(store.sheetContent.innerHTML.includes('分享命盤圖片') &&
        store.sheetContent.innerHTML.includes('經典全盤') &&
        (store.sheetContent.innerHTML.includes('現代高雅') || store.sheetContent.innerHTML.includes('社群卡片')) &&
        store.sheetContent.innerHTML.includes('四宮長圖') &&
        store.sheetContent.innerHTML.includes('古典水墨') &&
        store.sheetContent.innerHTML.includes('隱私遮罩'), '分享彈窗應支援專屬海報版型與隱私遮罩');

  // ---------------------------------------------------------- 進階定盤助手測試
  store.rectifyBtn.onclick();
  const recGoEvents = document.getElementById('recGoEvents');
  if (recGoEvents && recGoEvents.onclick) recGoEvents.onclick();
  check(store.sheetContent.innerHTML.includes('進階定盤助手：人生事件反推') &&
        store.sheetContent.innerHTML.includes('候選時辰吻合度排行') &&
        store.sheetContent.innerHTML.includes('推薦'), '進階定盤應列出事件反推與時辰推薦');

  // ---------------------------------------------------------- 多頁完整排盤報告匯出測試
  store.reportExportBtn.onclick();
  check(store.sheetContent.innerHTML.includes('多頁完整排盤報告匯出') &&
        store.sheetContent.innerHTML.includes('紫微斗數・完整排盤與命格論斷詳批報告') &&
        store.sheetContent.innerHTML.includes('複製純文字') &&
        store.sheetContent.innerHTML.includes('下載 TXT 檔') &&
        store.sheetContent.innerHTML.includes('列印／存 PDF'), '完整排盤報告彈窗應提供預覽與三種匯出途徑');

  // ---------------------------------------------------------- 盤面精簡度、配色、縮放
  {
    store.schoolBtn.onclick();
    check(store.sheetContent.innerHTML.includes('盤面精簡度') && store.sheetContent.innerHTML.includes('精簡：只留主星'), '門派與盤面設定應有精簡度選單');
    const gridHtml = () => store.grid.children.map((c) => c.innerHTML || '').join('');
    check(gridHtml().includes('紅鸞'), '標準盤應列紅鸞');
    document.getElementById('schDensity').value = 'compact';
    document.getElementById('schDensity').handlers.change();
    check(!gridHtml().includes('紅鸞') && gridHtml().includes('擎羊') && gridHtml().includes('文昌'), '精簡盤只留六吉六煞與祿存天馬');
    check(JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).boardDensity === 'compact' && globalThis.localStorage.getItem('ziwei.showShensha') === 'false', '精簡度存進顯示設定並關掉神煞');
    document.getElementById('schDensity').value = 'full';
    document.getElementById('schDensity').handlers.change();
    check(gridHtml().includes('紅鸞') && globalThis.localStorage.getItem('ziwei.showGods') === 'true' && globalThis.localStorage.getItem('ziwei.labelLayers') === '2', '完整盤顯示十二神與兩層宮名');
    // 每宮歲數與外圍方位：完整盤開啟、其他關閉，也可個別切換
    const ageSpans = () => (gridHtml().match(/class="ages"/g) || []).length;
    const dirSpans = () => (gridHtml().match(/class="dir dir-/g) || []).length;
    check(ageSpans() === 12 && dirSpans() === 12 && gridHtml().includes('正南方') && gridHtml().includes('dir-left">東偏北'), '完整盤每宮列歲數並標方位');
    // 每格歲數：流年虛歲 a 的宮支＝生年支＋(a−1)，所以 (宮支−a+1) 在十二格都相同；1–72 歲各出現一次
    const cells = store.grid.children.filter((c) => c.className === 'cell');
    const yzs = new Set(), seen = [];
    cells.forEach((c) => {
      const zhi = Z.ZHI.indexOf(c.innerHTML.match(/class="gz">.(.)/)[1]);
      const ages = c.innerHTML.match(/流年 ([0-9,]+)/)[1].split(',').map(Number);
      ages.forEach((a) => { yzs.add(((zhi - a + 1) % 12 + 12) % 12); seen.push(a); });
    });
    check(cells.length === 12 && yzs.size === 1 && seen.sort((x, y) => x - y).join() === Array.from({ length: 72 }, (_, k) => k + 1).join(), '每宮流年歲數與宮支一致');
    const c58 = Z.chartFromSolar({ y: 1958, m: 3, d: 12, h: 8, mi: 20 }, '男'), c85 = Z.chartFromSolar({ y: 1985, m: 11, d: 3, h: 22, mi: 10 }, '女');
    check(Z.annualAgesByPalace(c58)[5].join() === '8,20,32,44,56,68' && Z.xiaoxianAgesByPalace(c58)[5].join() === '2,14,26,38,50,62' &&
          Z.xiaoxianAgesByPalace(c85)[7].join() === '1,13,25,37,49,61' && Z.xiaoxianAgesByPalace(c85)[6].join() === '2,14,26,38,50,62', '歲數與 App 測試同值（男順女逆）');
    document.getElementById('schDensity').value = 'standard';
    document.getElementById('schDensity').handlers.change();
    check(ageSpans() === 0 && dirSpans() === 0, '標準盤預設不列歲數與方位');
    store.schoolBtn.onclick();
    document.getElementById('schPalaceAges').checked = true;
    document.getElementById('schPalaceAges').handlers.change();
    check(ageSpans() === 12 && dirSpans() === 0, '可只開每宮歲數');
    document.getElementById('schPalaceAges').checked = false;
    document.getElementById('schPalaceAges').handlers.change();
    check(store.zoomBar.innerHTML.includes('data-z="full"'), '縮放列應有全螢幕鈕');
    store.zoomBar.onclick({ target: { closest: () => ({ dataset: { z: 'full' } }) } });
    check(store.boardFullExit.style.display === '', '全螢幕時顯示離開鈕');
    store.boardFullExit.onclick();
    check(store.boardFullExit.style.display === 'none', '離開全螢幕');

    // 階段二：盤面字級分項、雜曜分組、顯示設定分頁
    const PRm = window.ZiweiPrefs;
    check(JSON.stringify(PRm.boardFontOf({ boardFont: { main: 1.3, aux: 2, gods: 'x' } })) === JSON.stringify({ main: 1.3, aux: 1, name: 1, period: 1, gods: 1 }), '盤面字級：不認得的倍率退回標準');
    const hid = PRm.hiddenStarGroupsOf({ hiddenStarGroups: ['jiangqian', 'misc', 'bogus'] });
    check(hid.size === 2 && PRm.starHidden('咸池', hid, true) && PRm.starHidden('紅鸞', hid, true) && !PRm.starHidden('紅鸞', hid, false) &&
          !PRm.starHidden('文昌', hid, true) && !PRm.starHidden('天德', hid), '雜曜分組：名稱組各處隱藏、其他乙級雜曜只管宮格輔星');
    const actD = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: 'displayBtn' } } : null) } });
    actD({ act: 'dsTab', v: 'font' });
    check(store.sheetContent.innerHTML.includes('data-act="bfSet" data-k="main"'), '盤面字級分頁');
    actD({ act: 'bfSet', k: 'main', v: '1.3' });
    check(document.documentElement.style.props['--bf-main'] === '1.3' && document.documentElement.style.props['--bf-aux'] === '1', '主星字級套到 CSS 變數');
    actD({ act: 'bfReset' });
    actD({ act: 'dsTab', v: 'items' });
    check(gridHtml().includes('紅鸞'), '預設列出其他乙級雜曜');
    actD({ act: 'sgToggle', k: 'misc' });
    check(!gridHtml().includes('紅鸞') && JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).hiddenStarGroups.join() === 'misc', '可隱藏其他乙級雜曜');
    actD({ act: 'sgToggle', k: 'misc' });
    actD({ act: 'dsFlag', k: 'showPalaceAges' });
    check(ageSpans() === 12, '顯示項目分頁可開每宮歲數');
    actD({ act: 'dsFlag', k: 'showPalaceAges' });
    actD({ act: 'dsTab', v: 'text' });

    // 階段三：盤面模式一鍵切換、自化箭頭
    check(['三合', '自化', '教學'].every((m) => store.modeBar.innerHTML.includes('>' + m + '<')), '盤旁有三種模式');
    const shL = () => store.grid.children.find((c) => c.id === 'shLayer') || { innerHTML: '' };
    const pickMode = (m) => store.modeBar.onclick({ target: { closest: () => ({ dataset: { mode: m } }) } });
    pickMode('zihua');
    const pz = JSON.parse(globalThis.localStorage.getItem('ziwei.prefs'));
    check(pz.boardMode === 'zihua' && pz.selfHuaDisplay === 'arrow' && globalThis.localStorage.getItem('ziwei.showGods') === 'false', '自化模式：箭頭、淡化十二神');
    check(shL().innerHTML.startsWith('<svg') && shL().innerHTML.includes('<line') && store.center.innerHTML.includes('shlegend') &&
          !gridHtml().includes('class="selfhua"'), '自化模式畫邊緣箭頭與圖例');
    check(store.modeBar.innerHTML.includes('class="pchip on" data-mode="zihua"'), '目前模式高亮');
    // 四化篩選（祿權科忌）與向心長線
    {
      const pickBar = (attr, ds) => store.modeBar.onclick({ target: { closest: (sel) => (sel === '[' + attr + ']' ? { dataset: ds } : null) } });
      const pv = () => JSON.parse(globalThis.localStorage.getItem('ziwei.prefs'));
      check(['祿', '權', '科', '忌'].every((h) => store.modeBar.innerHTML.includes('data-hua="' + h + '"')) && store.modeBar.innerHTML.includes('data-shlong="1"'), '盤旁有祿權科忌篩選與向心長線');
      const longOf = () => (shL().innerHTML.match(/class="sh-long"/g) || []).length;
      const shortCp = (shL().innerHTML.match(/向心自化/g) || []).length;
      pickBar('data-shlong', { shlong: '1' });
      check(shortCp > 0 && pv().selfHuaLong === true && store.center.innerHTML.includes('向心由對宮穿過中宮') && longOf() === shortCp, '向心長線：寫入設定、圖例改字、向心箭頭全改長線（' + shortCp + ' 支）');
      const jiMarks = () => (gridHtml().match(/>忌</g) || []).length;
      const ji0 = jiMarks();
      pickBar('data-hua', { hua: '忌' });
      pickBar('data-hua', { hua: '權' });
      check(JSON.stringify(pv().hiddenHua) === '["權","忌"]' && !shL().innerHTML.includes('自化忌') && !shL().innerHTML.includes('自化權') &&
        (ji0 === 0 || jiMarks() < ji0) && store.modeBar.innerHTML.includes('class="pchip" data-hua="忌"'), '隱藏化忌、化權：盤面與自化箭頭不畫，篩選鈕不高亮');
      pickBar('data-hua', { hua: '忌' }); pickBar('data-hua', { hua: '權' }); pickBar('data-shlong', { shlong: '1' });
      check(pv().hiddenHua.length === 0 && pv().selfHuaLong === false && longOf() === 0, '四化篩選與向心長線還原');
    }
    // 聚焦遮罩（同 App feature_ui_test「聚焦遮罩」）：點宮位時只留本宮、三方四正、夾宮、暗合
    {
      const pickLayer = (k) => store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-layer]' ? { dataset: { layer: k } } : null) } });
      const cellsNow = () => store.grid.children.filter((c) => c.className === 'cell');
      const dimmed = () => cellsNow().filter((c) => c._class.has('focus-dim')).map((c) => cellsNow().indexOf(c));
      store.flyBar.onclick({ target: { closest: () => ({ dataset: { fly: 'clear' } }) } });
      check(store.modeBar.innerHTML.includes('data-layer="focus"'), '盤旁圖層有「聚焦」');
      cellsNow()[2].onclick({ target: null });
      check(cellsNow()[2]._class.has('hl-self') && dimmed().length === 0, '單擊宮位即標本宮；聚焦遮罩預設關閉');
      pickLayer('focus');
      check(JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).focusMask === true &&
        dimmed().sort((x, y) => x - y).join() === '0,4,5,7,9', '開聚焦：點寅宮，子辰巳未酉五宮調暗（' + dimmed().join() + '）');
      check(window.ZiweiBackup.PREF_KEYS.includes('focusMask'), '聚焦遮罩隨備份與 App 互通');
      pickLayer('focus');
      check(dimmed().length === 0 && JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).focusMask === false, '關聚焦：全部恢復');
      store.flyBar.onclick({ target: { closest: () => ({ dataset: { fly: 'clear' } }) } });
      check(!cellsNow()[2]._class.has('hl-self'), '清除飛星時一併取消選宮標示');
    }
    pickMode('teach');
    check(document.documentElement.style.props['--bf-main'] === '1.3' && shL().innerHTML === '' && !gridHtml().includes('紅鸞'), '教學模式：主星放大、不列雜曜');
    pickMode('sanhe');
    check(ageSpans() === 12 && dirSpans() === 12 && globalThis.localStorage.getItem('ziwei.showGods') === 'true', '三合模式＝完整盤');

    // 傳統直書版型切換與還原
    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-layout]' ? { dataset: { layout: 'traditional' } } : null) } });
    check(JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).boardLayout === 'traditional', '傳統直書版型寫入設定');
    check(store.grid._class.has('layout-traditional') && gridHtml().includes('class="t-stars"') && gridHtml().includes('class="t-mid"') &&
      gridHtml().includes('class="t-foot"') && store.center.innerHTML.includes('class="t-cleg"') && store.center.innerHTML.includes('class="cbazi"'),
      '傳統直書盤：直排星曜、居中歲數、底邊欄與中宮四柱圖例');
    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-layout]' ? { dataset: { layout: 'classic' } } : null) } });
    check(!store.grid._class.has('layout-traditional') && JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).boardLayout === 'classic', '切回現代卡片版型');

    // 圖層開關（生年／自化／神煞／左右／昌曲）與命盤選單
    const pickLayer = (k) => store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-layer]' ? { dataset: { layer: k } } : null) } });
    check(['生年', '自化', '神煞', '左右', '昌曲'].every((m) => store.modeBar.innerHTML.includes('>' + m + '<')), '盤旁有五個圖層開關');
    const hasStar = (n) => gridHtml().includes('>' + n + '<') || gridHtml().includes('>' + n);
    check(hasStar('左輔') || hasStar('右弼'), '預設顯示左輔右弼');
    pickLayer('zuoyou'); pickLayer('changqu');
    const hg = JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).hiddenStarGroups;
    check(hg.includes('zuoyou') && hg.includes('changqu') && !hasStar('左輔') && !hasStar('右弼') && !hasStar('文昌') && !hasStar('文曲'), '圖層：隱藏左右、昌曲');
    check(store.modeBar.innerHTML.includes('class="pchip" data-layer="zuoyou"'), '關閉的圖層不高亮');
    const birthBadges = () => (gridHtml().match(/class="hua n"/g) || []).length;
    const nb = birthBadges();
    pickLayer('birthHua');
    check(nb > 0 && birthBadges() === 0, '圖層：關閉生年四化標記');
    pickLayer('birthHua'); pickLayer('zuoyou'); pickLayer('changqu');
    check(birthBadges() === nb && hasStar('文昌') && JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).hiddenStarGroups.length === 0, '圖層全部還原');
    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
    const cm = store.sheetContent.innerHTML;
    const cmMissing = ['天盤', '地盤', '人盤', '雙胞胎次胎', '命盤截圖', '複製命盤問 AI', '另存為新命例', '編輯生辰', '本命格局', '匿名顯示', '本月', '此時'].filter((t) => !cm.includes(t));
    check(cmMissing.length === 0 && /<small>\d+ 格<\/small>/.test(cm), '命盤選單列出盤式、命例、格局數、匿名與快速定位' + (cmMissing.length ? '（缺 ' + cmMissing.join('、') + '）' : ''));
    actD({ act: 'cmMode', v: '地盤' });
    check(gridHtml().includes('命宮(地)') || gridHtml().includes('(地)'), '命盤選單切換地盤');
    actD({ act: 'cmMode', v: '天盤' });
    actD({ act: 'cmPrivacy' });
    check(store.summary.innerHTML.includes('****-**-**'), '匿名顯示遮蔽摘要列生日');
    actD({ act: 'cmPrivacy' });
    check(!store.summary.innerHTML.includes('****-**-**'), '關閉匿名顯示');
    // 投影上課模式（同 App feature_ui_test「投影上課模式」）
    {
      const bf = () => document.documentElement.style.props['--bf-main'];
      const bf0 = bf();
      check(store.sheetContent.innerHTML.includes('投影上課模式'), '命盤選單有投影上課模式');
      actD({ act: 'cmProjector' });
      const proj = (k) => store.projBar.onclick({ target: { closest: (sel) => (sel === '[data-proj]' ? { dataset: { proj: k } } : null) } });
      check(store.projBar.innerHTML.includes('投影上課') && store.projBar.innerHTML.includes('只顯示歲數') && store.projBar.style.display === '',
        '投影：出現頂列（只顯示歲數、聚焦、離開）');
      check(store.center.innerHTML.includes('****-**-**') && !store.center.innerHTML.includes(store.date.value), '投影：中宮自動遮生日');
      check(Math.abs(Number(bf()) - Number(bf0) * 1.2) < 1e-9, '投影：主星字級放大 1.2 倍（' + bf0 + ' → ' + bf() + '）');
      proj('age');
      check(JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).projectorAgeOnly === true && store.center.innerHTML.includes('年齡') &&
        !store.center.innerHTML.includes('****-**-**'), '投影：只顯示歲數，中宮改列虛歲');
      check(window.ZiweiBackup.PREF_KEYS.includes('projectorAgeOnly'), '只顯示歲數隨備份與 App 互通');
      proj('age');
      proj('exit');
      check(bf() === bf0 && store.projBar.style.display === 'none' && store.center.innerHTML.includes(store.date.value),
        '離開投影：字級、中宮生日與頂列都恢復');
    }
    // 逐步揭露盤面（同 App feature_ui_test「逐步揭露盤面」）
    {
      const cellsHtml = () => store.grid.children.filter((c) => c.className === 'cell').map((c) => c.innerHTML).join('');
      const rv = (k) => store.revealBar.onclick({ target: { closest: (sel) => (sel === '[data-rv]' ? { dataset: { rv: k }, disabled: false } : null) } });
      store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
      check(store.sheetContent.innerHTML.includes('逐步揭露盤面'), '命盤選單有逐步揭露盤面');
      actD({ act: 'cmReveal' });
      check(store.revealBar.innerHTML.includes('逐步揭露 1/5・宮名'), '揭露第一步：只有宮名');
      check(cellsHtml().includes('命宮') && !cellsHtml().includes('紫微') && !cellsHtml().includes('空宮') && !cellsHtml().includes('祿存') && !cellsHtml().includes('class="hua'),
        '第一步：宮名在，主星、空宮、輔星、四化都不顯示');
      rv('next');
      check(cellsHtml().includes('紫微') && !cellsHtml().includes('class="hua'), '第二步：出現主星、仍無四化');
      rv('next');
      check(store.revealBar.innerHTML.includes('3/5・四化') && cellsHtml().includes('class="hua') && !cellsHtml().includes('祿存'), '第三步：出現四化、仍無輔星');
      rv('next');
      check(cellsHtml().includes('祿存'), '第四步：出現輔星煞星');
      rv('prev');
      check(!cellsHtml().includes('祿存'), '上一步：輔星再隱藏');
      rv('all');
      check(store.revealBar.innerHTML.includes('5/5・運限') && store.revealBar.innerHTML.includes('已全部打開') && cellsHtml().includes('祿存'), '全部打開');
      rv('end');
      check(store.revealBar.innerHTML === '' && cellsHtml().includes('紫微'), '結束逐步揭露：控制列消失、盤面完整');
    }

    // 撥盤：換年干、命宮、生月即時重排；找同盤型可載入；還原回原盤
    const date0 = store.date.value, time0 = store.time.value;
    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-dial]' ? { dataset: { dial: '1' } } : null) } });
    const dp = () => store.dialPanel.innerHTML;
    const dial = (k, v) => store.dialPanel.onclick({ target: { closest: (sel) => (sel === '[data-dk]' ? { dataset: { dk: k, dv: String(v) }, disabled: false } : null) } });
    check(dp().includes('撥盤') && dp().includes('data-dk="gan"') && dp().includes('data-grid="ziwei"') && dp().includes('找同盤型'), '撥盤面板：年干、紫微方盤與找同盤型');
    const CTm = globalThis.ZiweiChartType;
    dial('gan', 7);
    check(store.date.value !== date0 && dp().includes('辛'), '撥盤換年干即時重排（' + store.date.value + '）');
    dial('zhi', 5); dial('month', 5); dial('ming', 10);
    const tNow = () => CTm.of(Z.chartFromSolar((() => { const [y, m, d] = store.date.value.split('-').map(Number); const [h, mi] = store.time.value.split(':').map(Number); return { y, m, d, h, mi }; })(), store.gender.value, {}));
    const td = tNow();
    check(td.yearGan === 7 && td.yearZhi === 5 && td.month === 5 && CTm.mingOf(td) === 10 && td.hourZhi === 8, '撥盤：辛巳年五月命宮戌 → 申時');
    check(dp().includes(CTm.label(td)), '撥盤面板顯示目前盤型');
    dial('same');
    const sm = store.sheetContent.innerHTML;
    check(sm.includes('找同盤型') && /共 [1-9]\d* 筆/.test(sm) && sm.includes('（目前的盤）'), '找同盤型列出含目前的盤');
    actD({ act: 'sameLoad', i: '1' });
    check(CTm.keyOf(tNow()) === CTm.keyOf(td), '載入同盤型的另一筆，盤型不變');
    dial('restore');
    check(store.date.value === date0 && store.time.value === time0 && dp() === '', '還原原盤並收起撥盤');

    // 共盤：命盤庫裡兩筆同盤型的命盤，命盤選單、撥盤面板、命盤紀錄與找同盤型都標出來
    {
      const histBak = globalThis.localStorage.getItem('ziwei.history');
      // 紀錄帶著存檔當時的門派（同 currentInput）；1990-07-12 是閏五月生，閏月規則會影響排盤月
      const sch = {};
      ['yearSwitch', 'lateZi', 'leap'].forEach((k) => { const v = globalThis.localStorage.getItem('ziwei.' + k); if (v) sch[k] = v; });
      const t0 = CTm.of(Z.chartFromSolar((() => { const [y, m, d] = store.date.value.split('-').map(Number); const [h, mi] = store.time.value.split(':').map(Number); return { y, m, d, h, mi }; })(), store.gender.value, sch));
      const pad2 = (v) => String(v).padStart(2, '0');
      const others = CTm.findSameType(t0, { fromYear: 1900, toYear: 2100, school: sch }).filter((h) => h.dateText !== store.date.value).slice(0, 2);
      const recs = others.map((h, k) => ({ id: 'shared' + k, date: h.dateText, time: pad2(h.hour) + ':' + pad2(h.minute), gender: t0.gender, place: '', ...sch, saved: true, name: k ? '共盤乙' : '共盤甲', category: '', tags: [] }));
      globalThis.localStorage.setItem('ziwei.history', JSON.stringify([...recs, { date: '1970-01-01', time: '12:00', gender: '男', place: '', saved: true, name: '不同盤', tags: [] }]));
      store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
      check(others.length === 2 && store.sheetContent.innerHTML.includes('命盤庫共盤') && store.sheetContent.innerHTML.includes('<small>2 人</small>'), '命盤選單：命盤庫共盤 2 人');
      actD({ act: 'cmShared' });
      const sh = store.sheetContent.innerHTML;
      check(sh.includes('共盤甲') && sh.includes('共盤乙') && !sh.includes('不同盤') && /三台八座恩光天貴(也相同|不同)/.test(sh), '共盤名單列出同盤型兩人並比對三台八座');
      actD({ act: 'sharedFind' });
      check(store.sheetContent.innerHTML.includes('★ 共盤甲') && store.sheetContent.innerHTML.includes('★ 共盤乙'), '找同盤型標出命盤庫已有的人');
      store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-dial]' ? { dataset: { dial: '1' } } : null) } });
      check(dp().includes('命盤庫共盤 2 人'), '撥盤面板顯示命盤庫共盤人數');
      dial('close');
      store.histBtn.onclick();
      const hh = () => store.sheetContent.innerHTML;
      check(hh().includes('只看共盤（1 組）') && (hh().match(/class="shared-tag"/g) || []).length === 2 && hh().includes('>共盤 2</span>'), '命盤紀錄：同盤型兩筆標「共盤 2」');
      actD({ act: 'hshared' });
      check((hh().match(/data-h="/g) || []).length === 2 && !hh().includes('不同盤'), '只看共盤：只列同盤型兩筆');
      actD({ act: 'hshared' });
      actD({ act: 'htype', v: CTm.keyOf(t0) });
      check(hh().includes('盤型：' + CTm.label(t0)) && (hh().match(/data-h="/g) || []).length === 2, '點「共盤 2」只看這個盤型');
      actD({ act: 'htypeClear' });
      check(!hh().includes('盤型：'), '清除盤型篩選');
      globalThis.localStorage.setItem('ziwei.history', histBak == null ? '[]' : histBak);
    }

    // 階段四：八字整合（中宮起運、日主；大限分頁的八字大運；命盤資料；中宮八字表）
    check(/<b>起運<\/b>\d+年\d+月\d+天起運・虛歲\d+・[順逆]行/.test(store.center.innerHTML) && store.center.innerHTML.includes('<b>日主</b>'), '中宮預設顯示起運與日主強弱');
    store.periodBar.onclick({ target: { closest: () => ({ dataset: { pt: '大限' } }) } });
    const bzRow = store.pbazi.innerHTML;
    check(bzRow.includes('八字大運') && (bzRow.match(/data-k="d"/g) || []).length === 10, '大限分頁列出十步八字大運');
    store.periodBar.onclick({ target: { closest: () => ({ dataset: { pt: '流年' } }) } });
    check(store.pbazi.innerHTML === '', '流年分頁不列八字大運');
    store.center.onclick();
    const ci = store.sheetContent.innerHTML;
    check(['<b>十神</b>', '<b>藏干</b>', '<b>起運</b>', '<b>大運</b>', '<b>日主</b>', '計分：', '標準計分'].every((k) => ci.includes(k)), '命盤資料列出十神、藏干、起運、大運、日主計分');
    const lay = window.ZiweiPrefs.centerLayoutOf(JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).centerLayout);
    const k = lay.findIndex((e) => e.id === 'baziTable');
    check(k >= 0 && !lay[k].on, '中宮八字表預設不顯示');
    lay[k] = { id: 'baziTable', on: true };
    const prefsNow2 = JSON.parse(globalThis.localStorage.getItem('ziwei.prefs'));
    globalThis.localStorage.setItem('ziwei.prefs', JSON.stringify({ ...prefsNow2, centerLayout: lay }));
    pickMode('sanhe');
    check(store.center.innerHTML.includes('class="cbazi"') && (store.center.innerHTML.match(/class="bzcol"/g) || []).length === 4 &&
          store.center.innerHTML.includes('class="wx-'), '開啟後中宮畫出八字表（四柱、五行上色）');
    globalThis.localStorage.setItem('ziwei.prefs', JSON.stringify({ ...prefsNow2, centerLayout: null }));

    // 階段五：雙人看盤（開啟、從命盤庫選人、流運同步、各自換年、對調、八字、點宮位、關閉）
    // 合盤與關係擴充：宮位飛入（正查、換宮與層、反查、對象存檔）與人物入盤（落宮小牌、細節、我在他們盤上、存檔）
    {
      const REL = global.ZiweiRelation;
      const relTool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
      const hist = JSON.parse(globalThis.localStorage.getItem('ziwei.history') || '[]');
      const ex0 = JSON.parse(globalThis.localStorage.getItem('ziwei.appExtra') || '{}');
      const keys = hist.map((r) => REL.memberKey(r));
      globalThis.localStorage.setItem('ziwei.appExtra', JSON.stringify({ ...ex0, settings: { ...(ex0.settings || {}), relationCrossTargets: [...keys.slice(0, 2), 'gone'] } }));
      relTool('crossFlyBtn');
      const sh = () => store.sheetContent.innerHTML;
      const curKey = REL.memberKey(hist.find((r) => r.date === store.date.value && r.time === store.time.value && r.gender === store.gender.value) || { date: store.date.value, time: store.time.value, gender: store.gender.value });
      const shownTargets = keys.slice(0, 2).filter((k) => k !== curKey);
      check(sh().includes('<h2>宮位飛入</h2>') && (sh().match(/data-cf-row=/g) || []).length === shownTargets.length && shownTargets.length > 0, '宮位飛入：帶入記住的對象（不含目前命盤、已刪紀錄）');
      check(sh().includes('地支落對方') && sh().includes('化祿(') && sh().includes(REL_PREMISE_TEXT), '正查列出落點、四化與合盤前提');
      store.cfPalace.value = '生年';
      store.cfPalace.onchange();
      check(sh().includes('selected>生年（太歲入卦）') && !sh().includes('id="cfLayer"'), '換成生年：沒有層的選項');
      store.cfPalace.value = '夫妻';
      store.cfPalace.onchange();
      store.cfLayer.value = '流年';
      store.cfLayer.onchange();
      check(sh().includes('id="cfYear"') && (sh().includes('流年四化：') || sh().includes('不在')), '流年層：有年份與流年四化');
      store.cfTabB.onclick();
      check(sh().includes('id="cfTarget"') && sh().includes('反查：誰飛入') && (sh().includes('data-cf-back=') || sh().includes('沒有人的化星')), '反查頁');
      store.cfTabF.onclick();
      const ex1 = JSON.parse(globalThis.localStorage.getItem('ziwei.appExtra'));
      check(Array.isArray(ex1.settings.relationCrossTargets), '對象清單存在 appExtra.settings');

      globalThis.localStorage.setItem('ziwei.appExtra', JSON.stringify({ ...ex1, settings: { ...ex1.settings, relationPeople: { [curKey]: keys.filter((k) => k !== curKey).slice(0, 3), other: ['x'] } } }));
      relTool('peopleBtn');
      const ppl = keys.filter((k) => k !== curKey).slice(0, 3);
      check(sh().includes('<h2>人物入盤</h2>') && (sh().match(/data-people="cell"/g) || []).length === 12 && (sh().match(/class="mini pb-pick"/g) || []).length === ppl.length, '人物入盤：中心盤與記住的人');
      check(sh().includes('class="mk-person">'), '盤上有人物小牌');
      store.pbRev.onclick();
      check((sh().match(/data-pb-rev=/g) || []).length === ppl.length && sh().includes('→ '), '我在他們盤上');
      closeSheetIfOpen();
    }
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: 'dualBtn' } } : null) } });
    const dv = () => store.dualView.innerHTML;
    const dclick = (d) => store.dualView.onclick({ target: { closest: () => ({ dataset: d }) } });
    check(dv().includes('雙人看盤') && (dv().match(/class="dside"/g) || []).length === 2 && (dv().match(/class="dgrid"/g) || []).length === 1, '開啟雙人看盤：左邊目前命盤，右邊待選');
    const histN = JSON.parse(globalThis.localStorage.getItem('ziwei.history') || '[]');
    check(histN.length > 0 && (dv().match(/data-dual="pick"/g) || []).length === 2, '兩邊都能從命盤庫換人');
    store.dualView.onchange({ target: { dataset: { dual: 'pick', side: '1' }, value: '0' } });
    check((dv().match(/class="dgrid"/g) || []).length === 2 && (dv().match(/data-dual="cell"/g) || []).length === 24, '右邊選人後兩張完整命盤');
    const yrs = () => [...dv().matchAll(/<b>流年<\/b>(\d+) /g)].map((m) => +m[1]);
    const y0 = yrs()[0];
    check(yrs().length === 2 && yrs()[1] === y0, '同步時兩盤同一年');
    dclick({ dual: 'next', side: '0' });
    check(yrs().join() === [y0 + 1, y0 + 1].join(), '同步換年兩邊一起動');
    dclick({ dual: 'sync' });
    check(!dv().includes('class="pchip on" data-dual="sync"') && (dv().match(/data-dual="prev"/g) || []).length === 2, '關閉同步後各自有流年鈕');
    dclick({ dual: 'prev', side: '1' });
    check(yrs().join() === [y0 + 1, y0].join(), '不同步只改一邊');
    const nameL = () => [...dv().matchAll(/<span class="dab">[AB]<\/span><b>([^<]*)<\/b>/g)].map((m) => m[1]);
    const before = nameL();
    dclick({ dual: 'swap' });
    check(nameL().join() === before.reverse().join() && yrs().join() === [y0, y0 + 1].join(), '左右對調（人與流年一起換）');
    dclick({ dual: 'bazi', side: '0' });
    check(dv().includes('class="dbazi"') && dv().includes('大運：'), '八字資訊');
    dclick({ dual: 'cell', side: '0', i: '5' });
    check(dv().includes('dcell hl-self'), '點宮位高亮三方四正');
    // 合盤與關係擴充：飛入對方（A 選取的宮位飛入 B，B 盤標出落點、四化、忌沖）
    check(!dv().includes('data-dual="taisui"') && !dv().includes('data-dual-summary'), '飛入對方預設關閉');
    dclick({ dual: 'fly' });
    check(dv().includes('class="pchip on" data-dual="fly"') && (dv().match(/data-dual="taisui"/g) || []).length === 2, '開啟飛入對方：兩邊各有生年鈕');
    check(dv().includes('data-dual-summary') && dv().includes('A 本命') && dv().includes('→ B：地支落B'), 'A 選取的宮位飛入 B 的摘要');
    check(/class="dcell[^"]*landed[^"]*" data-dual="cell" data-side="1"/.test(dv()) && dv().includes('class="mk-land">A落</i>') && dv().includes('class="mk-hua lu">A祿</i>'), 'B 盤標出地支落點與四化');
    check(!/class="dcell[^"]*landed[^"]*" data-dual="cell" data-side="0"/.test(dv()), '來源盤不畫落點');
    dclick({ dual: 'taisui', side: '1' });
    check(dv().includes('B 生年（') && /class="dcell[^"]*landed[^"]*" data-dual="cell" data-side="0"/.test(dv()) && dv().includes('class="mk-land">B落</i>'), '生年鈕：B 的太歲入卦標在 A 盤');
    dclick({ dual: 'swap' });
    check(dv().includes('A 生年（'), '對調後來源跟著換邊');
    dclick({ dual: 'fly' });
    check(!dv().includes('data-dual-summary') && !dv().includes('mk-land'), '關閉飛入對方清除標記');
    // 關係判讀（0.58.0）
    check(dv().includes('data-dual="report"') && !dv().includes('class="dreport"'), '雙人看盤有關係判讀鈕，預設關閉');
    dclick({ dual: 'report' });
    check(dv().includes('class="dreport"') && store.drBox.innerHTML.includes('<h3>關係判讀</h3>') && store.drBox.innerHTML.includes('id="drrType"'), '開啟後在兩張盤下方顯示判讀');
    store.drrType.value = 'colleague';
    store.drrType.onchange();
    check(store.drBox.innerHTML.includes('人緣溫度') && store.drBox.innerHTML.includes('小人（你的交友、官祿、遷移）'), '切換成同事：人緣溫度與小人');
    dclick({ dual: 'report' });
    check(!dv().includes('class="dreport"'), '再按一次關閉判讀');
    dclick({ dual: 'close' });
    check(dv() === '' && store.dualView.style.display === 'none', '關閉雙人看盤');

    // 0.59.0 多人關係圖（祿忌流向圖＋團隊組成）與雙人時間軸
    {
      const toolOpen = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
      const sh = () => store.sheetContent.innerHTML;
      toolOpen('groupSynBtn');
      check(sh().includes('<h2>🕸 多人關係圖</h2>') && sh().includes('id="grpTabNetwork"'), '多人關係圖：評分矩陣與祿忌流向圖分頁');
      store.grpTabNetwork.onclick();
      check(sh().includes('<svg viewBox="0 0 300 300"') && sh().includes('個人祿忌收支統計') && sh().includes('團隊組成（星系格分布）'), '多人祿忌流向圖：SVG 與統計／團隊組成');
      store.grpNetPalace.value = '命宮';
      store.grpNetPalace.onchange();
      check(sh().includes('id="grpNetLayer"') && sh().includes('祿忌流向圖'), '切換宮位來源後顯示層選擇');
      closeSheetIfOpen();

      toolOpen('pairTimelineBtn');
      check(sh().includes('<h2>📈 雙人時間軸</h2>') && sh().includes('id="ptSelected"') && sh().includes('id="ptOpenDual"'), '雙人時間軸：走勢圖與選中年分卡片');
      store.ptNext10.onclick();
      check(sh().includes('id="ptSelected"'), '雙人時間軸：移動 10 年區間');
      store.ptOpenDual.onclick();
      check(dv().includes('雙人看盤') && (dv().match(/class="dgrid"/g) || []).length === 2, '從雙人時間軸點進雙人看盤');
      dclick({ dual: 'close' });
    }

    // 階段六：畫筆標註（畫線、存盤後帶入、方框、復原重做、橡皮擦、隱藏、雙人看盤顯示）
    const zb = (z) => store.zoomBar.onclick({ target: { closest: () => ({ dataset: { z } }) } });
    const draw = (d) => store.drawBar.onclick({ target: { closest: () => ({ dataset: d }) } });
    const annoL = () => store.grid.children.find((c) => c.id === 'annoLayer');
    const drag = (x0, y0, x1, y1) => {
      const L = annoL();
      L.onpointerdown({ clientX: x0, clientY: y0, preventDefault() {} });
      L.onpointermove({ clientX: (x0 + x1) / 2, clientY: (y0 + y1) / 2 });
      L.onpointermove({ clientX: x1, clientY: y1 });
      L.onpointerup({ clientX: x1, clientY: y1 });
    };
    const histAnno = () => (JSON.parse(globalThis.localStorage.getItem('ziwei.history')).find((r) => r.name === '畫筆測試') || {}).annotations;
    zb('draw');
    check(store.drawBar.innerHTML.includes('data-draw="tool" data-v="pen"') && store.drawBar.innerHTML.includes('data-draw="done"'), '畫筆工具列');
    drag(100, 50, 160, 70);
    check(annoL().innerHTML.includes('<polyline'), '畫出一筆');
    store.saveBtn.onclick();
    document.getElementById('svName').value = '畫筆測試';
    act({ act: 'svSave' });
    check(histAnno() && histAnno().strokes.length === 1 && histAnno().strokes[0].k === 'pen', '存盤後帶入先畫的筆跡：' + JSON.stringify(histAnno()));
    if (!store.drawBar.innerHTML.includes('data-draw')) zb('draw');
    draw({ draw: 'tool', v: 'rect' });
    drag(40, 40, 120, 120);
    check(histAnno().strokes.map((s) => s.k).join() === 'pen,rect' && annoL().innerHTML.includes('<rect'), '方框並自動存檔');
    draw({ draw: 'undo' });
    check(histAnno().strokes.length === 1, '復原');
    draw({ draw: 'redo' });
    check(histAnno().strokes.length === 2, '重做');
    draw({ draw: 'tool', v: 'erase' });
    drag(40, 40, 41, 41);
    check(histAnno().strokes.map((s) => s.k).join() === 'pen', '橡皮擦擦掉方框');
    // 文字工具：自訂輸入面板（不再用瀏覽器 prompt）
    {
      const prevPrompt = globalThis.prompt;
      globalThis.prompt = () => { throw new Error('不應呼叫 window.prompt'); };
      draw({ draw: 'tool', v: 'text' });
      drag(200, 200, 200, 200);
      check(store.sheetContent.innerHTML.includes('<h2>加入文字</h2>') && store.sheetContent.innerHTML.includes('id="annoTextIn"') &&
        store.sheetContent.innerHTML.includes('maxlength="200"'), '文字工具應開自訂輸入面板');
      document.getElementById('annoTextIn').value = '  ';
      act({ act: 'atOk' });
      check(histAnno().strokes.map((s) => s.k).join() === 'pen', '空白文字不加入');
      drag(200, 200, 200, 200);
      document.getElementById('annoTextIn').value = ' 這一年換工作 ';
      act({ act: 'atOk' });
      const last = histAnno().strokes[histAnno().strokes.length - 1];
      check(last.k === 'text' && last.t === '這一年換工作', '輸入面板加入文字並存檔：' + JSON.stringify(last));
      drag(200, 200, 200, 200);
      act({ act: 'atCancel' });
      check(histAnno().strokes.length === 2, '取消不加入');
      draw({ draw: 'undo' });
      check(histAnno().strokes.map((s) => s.k).join() === 'pen', '復原文字');
      globalThis.prompt = prevPrompt;
    }
    // 0.71.0：飛化箭頭、印章、文字字級與底色、雷射筆、選取移動改色、圖層、只用觸控筆
    {
      // 假 DOM 的盤面 320×200：宮格（欄 c、列 r）中心
      const at = (c, r) => [(c + 0.5) * 80, (r + 0.5) * 50];
      const strokesNow = () => histAnno().strokes;
      const last = () => strokesNow()[strokesNow().length - 1];
      draw({ draw: 'tool', v: 'fly' });
      check(store.drawBar.innerHTML.includes('data-draw="hua" data-v="忌"'), '飛化工具顯示祿權科忌');
      draw({ draw: 'hua', v: '忌' });
      drag(...at(0, 0), ...at(3, 3));
      check(last().k === 'fly' && last().t === '忌' && last().c === '#d83b01' && JSON.stringify(last().p) === '[[0.125,0.125],[0.875,0.875]]',
        '飛化箭頭吸附兩宮中心：' + JSON.stringify(last()));
      check(annoL().innerHTML.includes('>忌</text>'), '飛化箭頭畫出四化標籤');
      const n0 = strokesNow().length;
      drag(...at(1.2, 1.2), ...at(3, 1));
      check(strokesNow().length === n0, '從中宮開始拉不成立');

      draw({ draw: 'tool', v: 'stamp' });
      drag(...at(1, 0), ...at(1, 0));
      drag(...at(2, 0), ...at(2, 0));
      check(strokesNow().filter((s) => s.k === 'stamp').map((s) => s.t).join() === '1,2', '序號印章自動遞增');
      draw({ draw: 'stamp', v: '科' });
      drag(...at(3, 0), ...at(3, 0));
      check(last().t === '科' && last().c === '#0078d4', '四化印章用四化顏色');

      draw({ draw: 'tool', v: 'text' });
      draw({ draw: 'size', v: '0.07' });
      drag(...at(0, 1), ...at(0, 1));
      document.getElementById('annoTextIn').value = '重點';
      act({ act: 'atOk' });
      check(last().t === '重點' && last().f === 0.07 && last().b === true, '文字字級與底色：' + JSON.stringify(last()));
      check(annoL().innerHTML.includes('fill-opacity="0.82"'), '文字底色畫出');

      const nL = strokesNow().length;
      draw({ draw: 'tool', v: 'laser' });
      check(store.drawBar.innerHTML.includes('不會存檔'), '雷射筆說明');
      drag(...at(0, 2), ...at(1, 2));
      check(strokesNow().length === nL && annoL().innerHTML.includes('stroke-opacity="0.28"'), '雷射筆畫出但不存檔');

      draw({ draw: 'tool', v: 'select' });
      const iStamp = strokesNow().findIndex((s) => s.t === '1');
      const y0 = strokesNow()[iStamp].p[0][1];
      drag(...at(1, 0), at(1, 0)[0], at(1, 0)[1] + 20);
      check(strokesNow()[iStamp].p[0][1] > y0, '選取後拖曳移動');
      check(store.drawBar.innerHTML.includes('data-draw="selDel"') && annoL().innerHTML.includes('stroke-dasharray'), '選取框與刪除鍵');
      draw({ draw: 'color', v: '#1565c0' });
      check(strokesNow()[iStamp].c === '#1565c0', '選取後改顏色');
      draw({ draw: 'selDel' });
      check(!strokesNow().some((s) => s.t === '1'), '刪除選取的筆');

      draw({ draw: 'layerAdd' });
      check(store.sheetContent.innerHTML.includes('id="annoLayerIn"') && store.sheetContent.innerHTML.includes('value="本命"'), '新增圖層建議名稱');
      document.getElementById('annoLayerIn').value = '流年';
      act({ act: 'alOk' });
      check(JSON.stringify(histAnno().layers) === '[{"n":"圖層 1"},{"n":"流年"}]', '新增圖層並存檔：' + JSON.stringify(histAnno().layers));
      draw({ draw: 'tool', v: 'rect' });
      drag(...at(3, 1), at(3, 1)[0] + 20, at(3, 1)[1] + 20);
      check(last().k === 'rect' && last().l === 1, '新筆畫在目前圖層');
      check(annoL().innerHTML.includes('fill="none" stroke-linejoin'), '方框畫出');
      draw({ draw: 'eye', v: '1' });
      check(histAnno().layers[1].h === true && !annoL().innerHTML.includes('fill="none" stroke-linejoin'), '隱藏圖層不畫');
      draw({ draw: 'layerDel' });
      check(!histAnno().layers && !strokesNow().some((s) => (s.l || 0) === 1), '刪除圖層連同筆跡：' + JSON.stringify(histAnno().layers));

      const prefsNow = () => JSON.parse(globalThis.localStorage.getItem('ziwei.prefs') || '{}');
      draw({ draw: 'stylus' });
      check(prefsNow().annoStylusOnly === true && store.drawBar.innerHTML.includes('手指一指捲動'), '只用觸控筆設定');
      draw({ draw: 'tool', v: 'pen' });
      const nP = strokesNow().length;
      const L = annoL();
      const ptr = (type, id) => [
        { clientX: 50, clientY: 300, pointerType: type, pointerId: id, preventDefault() {} },
        { clientX: 80, clientY: 280, pointerType: type, pointerId: id },
      ];
      { const [d0, d1] = ptr('touch', 7); L.onpointerdown(d0); L.onpointermove(d1); L.onpointerup(d1); }
      check(strokesNow().length === nP, '只用觸控筆時手指不畫');
      { const [d0, d1] = ptr('pen', 8); L.onpointerdown(d0); L.onpointermove(d1); L.onpointerup(d1); }
      check(strokesNow().length === nP + 1, '觸控筆照常畫');
      check(!window.ZiweiBackup.PREF_KEYS.includes('annoStylusOnly'), '只用觸控筆不進備份');
      draw({ draw: 'stylus' });
      check(prefsNow().annoStylusOnly === false, '關閉只用觸控筆');
      draw({ draw: 'undo' });
      draw({ draw: 'tool', v: 'pen' });
    }
    draw({ draw: 'done' });
    check(store.drawBar.innerHTML === '' && store.zoomBar.innerHTML.includes('data-z="annoVis"'), '完成後可隱藏筆跡');
    zb('annoVis');
    check(annoL().innerHTML === '' && store.zoomBar.innerHTML.includes('顯示筆跡'), '隱藏筆跡');
    zb('annoVis');
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: 'dualBtn' } } : null) } });
    check(dv().includes('class="flylayer dannolayer" data-side="0"'), '雙人看盤顯示已存筆跡');
    dclick({ dual: 'close' });
    // 經典全盤分享彈窗可選附上畫筆標註
    store.share.onclick();
    check(!!document.getElementById('shareAnnoCheck') && document.getElementById('shareAnnoCheck').checked === true, '分享視窗應有附上畫筆標註開關');
    check(!store.sheetContent.innerHTML.includes('shareAnnoPrivacyHint'), '沒開隱私遮罩不提示筆跡');
    document.getElementById('sharePrivacyCheck').checked = true;
    document.getElementById('sharePrivacyCheck').onchange();
    check(store.sheetContent.innerHTML.includes('id="shareAnnoPrivacyHint"') && store.sheetContent.innerHTML.includes('隱私遮罩不會遮住手寫筆跡'),
      '隱私遮罩＋附上筆跡應提示手寫內容不會遮住');
    document.getElementById('shareAnnoCheck').checked = false;
    document.getElementById('shareAnnoCheck').onchange();
    check(document.getElementById('shareAnnoCheck').checked === false, '分享視窗可取消附上畫筆標註');
    check(!store.sheetContent.innerHTML.includes('shareAnnoPrivacyHint'), '不附筆跡就不提示');
    // 高解析長圖：浮水印開關（隱私遮罩時停用）、也可附筆跡
    document.getElementById('tplHires').onclick();
    {
      const h = store.sheetContent.innerHTML;
      check(h.includes('id="tplHires"') && h.includes('class="cand cur" id="tplHires"') && h.includes('id="shareMarkCheck"') && h.includes(' disabled>') &&
        h.includes('id="shareAnnoCheck"'), '高解析長圖應有浮水印與筆跡開關，隱私遮罩時浮水印停用');
    }
    document.getElementById('sharePrivacyCheck').checked = false;
    document.getElementById('sharePrivacyCheck').onchange();
    check(!/id="shareMarkCheck"[^>]*disabled/.test(store.sheetContent.innerHTML), '關掉隱私遮罩後可加浮水印');
    document.getElementById('shareMarkCheck').checked = true;
    document.getElementById('shareMarkCheck').onchange();
    check(/id="shareMarkCheck" checked/.test(store.sheetContent.innerHTML), '浮水印開關記住勾選');
    document.getElementById('shareDismissBtn').onclick();
    // 未存檔畫筆切到不同已存命盤時，不可外洩到別人的紀錄
    const origDate = store.date.value, origTime = store.time.value, origGender = store.gender.value;
    const savedHist = JSON.parse(globalThis.localStorage.getItem('ziwei.history') || '[]');
    savedHist.push({ date: '1988-08-08', time: '08:00', gender: '女', place: '', year: '2026', saved: true, name: '無筆跡盤', tags: [] });
    globalThis.localStorage.setItem('ziwei.history', JSON.stringify(savedHist));
    store.date.value = '2005-05-05';
    store.form.handlers.submit({ preventDefault() {} });
    zb('draw');
    drag(60, 60, 120, 120);
    check(annoL().innerHTML.includes('<polyline'), '未存檔盤可暫時畫出筆跡');
    store.date.value = '1988-08-08'; store.time.value = '08:00'; store.gender.value = '女';
    store.form.handlers.submit({ preventDefault() {} });
    const cleanRec = JSON.parse(globalThis.localStorage.getItem('ziwei.history') || '[]').find((r) => r.name === '無筆跡盤');
    check(!cleanRec.annotations && annoL().innerHTML === '', '未存檔筆跡不可外洩到其他已存命盤');
    globalThis.localStorage.setItem('ziwei.history', JSON.stringify(JSON.parse(globalThis.localStorage.getItem('ziwei.history') || '[]').filter((r) => r.name !== '無筆跡盤')));
    store.date.value = origDate; store.time.value = origTime; store.gender.value = origGender;
    store.form.handlers.submit({ preventDefault() {} });
    document.getElementById('schDensity').value = 'standard';
    document.getElementById('schDensity').handlers.change();
    document.getElementById('schTheme').value = 'paper';
    document.getElementById('schTheme').handlers.change();
    const BTT = global.ZiweiBoardThemes.THEME_COLORS;
    check(document.documentElement.style.props['--b-tile'] === BTT.paper.light.tile, '紙色配色應套到盤面變數');
    document.getElementById('schTheme').value = 'default';
    document.getElementById('schTheme').handlers.change();
    check(document.documentElement.style.props['--b-tile'] === BTT.default.light.tile, '恢復預設配色');
    const zoom = (z) => store.zoomBar.onclick({ target: { closest: () => ({ dataset: { z } }) } });
    zoom('+');
    check(store.grid.style.transform === 'scale(1.25)' && store.zoomBar.innerHTML.includes('125%'), '放大鈕應把盤面放大 1.25 倍');
    zoom('0');
    check(store.grid.style.transform === '', '還原大小');
  }

  // ---------------------------------------------------------- 宮位筆記
  {
    const cur = { date: store.date.value, time: store.time.value, gender: store.gender.value, place: store.place.value || '' };
    const hk = (i) => [i.date, i.time, i.gender, i.place || ''].join('|');
    const list = JSON.parse(globalThis.localStorage.getItem('ziwei.history') || '[]').filter((i) => hk(i) !== hk(cur));
    globalThis.localStorage.setItem('ziwei.history', JSON.stringify([{ ...cur, year: store.year.value, saved: true, name: '筆記測試', tags: [] }, ...list]));
    const mingCell2 = store.grid.children.find((c) => (c.className === 'cell' || c._class.has('cell')) && c.innerHTML.includes('class="name">命宮<'));
    mingCell2.oncontextmenu({ preventDefault() {} });
    check(store.sheetContent.innerHTML.includes('我的筆記（點右邊新增）'), '已存命盤的宮位詳情應有筆記區');
    document.getElementById('pnEdit').onclick();
    document.getElementById('pnText').value = '命宮筆記：個性急';
    document.getElementById('pnSave').onclick();
    const savedRec = JSON.parse(globalThis.localStorage.getItem('ziwei.history')).find((i) => hk(i) === hk(cur));
    check(savedRec.palaceNotes && savedRec.palaceNotes['命宮'] === '命宮筆記：個性急', '筆記應存進命盤紀錄 palaceNotes');
    check(store.grid.children.some((c) => (c.innerHTML || '').includes('pnmark')), '有筆記的宮格應標 ✎');
    store.reportExportBtn.onclick();
    check(store.sheetContent.innerHTML.includes('我的宮位筆記') && store.sheetContent.innerHTML.includes('個性急'), '完整報告應附上宮位筆記');
    const ops = require('./share.js').buildOps(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男'), null, 600, Z.ZHI, { template: 'four', notes: { '命宮': '命宮筆記：個性急' } }).ops;
    check(ops.some((o) => o.t === 'text' && String(o.text).includes('我的筆記：命宮筆記')), '四宮長圖應附上宮位筆記');
    const mops = require('./share.js').buildOps(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男'), null, 600, Z.ZHI, { template: 'modern', notes: { '命宮': '命宮筆記：個性急' } }).ops;
    check(mops.some((o) => o.t === 'text' && String(o.text).includes('我的命宮筆記')), '現代卡片應放命宮筆記');
  }

  // ---------------------------------------------------------- 講解步驟（同 App feature_ui_test「講解步驟」）
  {
    const cur = { date: store.date.value, time: store.time.value, gender: store.gender.value, place: store.place.value || '' };
    const hk = (i) => [i.date, i.time, i.gender, i.place || ''].join('|');
    const rec = () => JSON.parse(globalThis.localStorage.getItem('ziwei.history')).find((i) => hk(i) === hk(cur));
    const actL = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
    const cellsNow = () => store.grid.children.filter((c) => c.className === 'cell');
    const ls = (k) => store.revealBar.onclick({ target: { closest: (sel) => (sel === '[data-ls]' ? { dataset: { ls: k }, disabled: false } : null) } });
    store.flyBar.onclick({ target: { closest: () => ({ dataset: { fly: 'clear' } }) } });
    cellsNow()[2].onclick({ target: null });
    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
    check(store.sheetContent.innerHTML.includes('講解步驟') && store.sheetContent.innerHTML.includes('0 步'), '命盤選單有講解步驟（0 步）');
    actL({ act: 'cmLesson' });
    check(store.sheetContent.innerHTML.includes('還沒有步驟') && store.sheetContent.innerHTML.includes('記下目前畫面'), '講解步驟面板');
    document.getElementById('lsNote').value = '先看寅宮';
    actL({ act: 'lsAdd' });
    const s0 = (rec().lessonSteps || [])[0] || {};
    check(rec().lessonSteps.length === 1 && s0.note === '先看寅宮' && s0.palace === 2 && Number.isInteger(s0.year), '記下目前畫面：講稿、選宮、流年存進命盤紀錄（' + JSON.stringify(s0) + '）');
    // 第二步直接寫入（只看主星、2025 流年、選午宮）
    const list = JSON.parse(globalThis.localStorage.getItem('ziwei.history'));
    list.find((i) => hk(i) === hk(cur)).lessonSteps.push({ note: '只看主星', palace: 6, year: 2025, reveal: 1 });
    globalThis.localStorage.setItem('ziwei.history', JSON.stringify(list));
    actL({ act: 'lsPlay', v: '0' });
    check(store.revealBar.innerHTML.includes('講解 1/2') && store.revealBar.innerHTML.includes('先看寅宮') && cellsNow()[2]._class.has('hl-self'), '開始講解：第 1 步標出寅宮');
    ls('next');
    const gh = () => cellsNow().map((c) => c.innerHTML).join('');
    check(store.revealBar.innerHTML.includes('講解 2/2') && store.year.value === '2025' && cellsNow()[6]._class.has('hl-self') &&
      gh().includes('紫微') && !gh().includes('祿存'), '下一步：切到 2025、選午宮、揭露到主星');
    ls('prev');
    check(store.revealBar.innerHTML.includes('講解 1/2') && gh().includes('祿存'), '上一步：回到完整盤');
    ls('end');
    check(store.revealBar.innerHTML === '' && gh().includes('祿存'), '結束講解');
    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
    check(store.sheetContent.innerHTML.includes('2 步'), '命盤選單顯示 2 步');
    actL({ act: 'cmLesson' });
    actL({ act: 'lsCopy' });
    check(store.hint.textContent === '已複製講稿（2 步）', '複製講稿');
    actL({ act: 'lsDel', v: '1' });
    check(rec().lessonSteps.length === 1, '刪除一步');
    check(window.ZiweiBackup.toAppRecord(rec(), {}).lessonSteps.length === 1, '講解步驟隨備份轉成 App 命盤');
  }

  // ---------------------------------------------------------- 離線城市表
  {
    const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
    store.placeQ.value = 'los angeles, us';
    store.placeQ.handlers.input();
    check(store.place.innerHTML.includes('全球城市（離線）') && store.place.innerHTML.includes('洛杉磯'), '出生地搜尋應列出離線城市');
    check(String(store.place.value).startsWith('city:Los Angeles,US'), '只有一個符合時直接選它：' + store.place.value);
    check(store.hint.textContent.includes('洛杉磯') && store.hint.textContent.includes('UTC−7'), '真太陽時應依洛杉磯夏令時間 UTC−7：' + store.hint.textContent);
    const cityKey = store.place.value;
    // 從 App 來的命盤連結（自訂地點＝洛杉磯）會對到同一個城市
    const lk = window.ZiweiLink.link({ date: '1972-11-03', time: '13:10', gender: '男', customPlace: { name: '洛杉磯（美國）', longitude: -118.24, zone: 'America/Los_Angeles' } }, 'https://x/');
    store.placeQ.value = '';
    store.placeQ.handlers.input();
    document.getElementById('lnkPaste').value = lk;
    tool('linkBtn');
    document.getElementById('lnkPaste').value = lk;
    document.getElementById('lnkOpen').onclick();
    check(!store.sheetContent.innerHTML.includes('改為不校正'), '連結裡的城市在網頁版可辨識');
    document.getElementById('lnkGo').onclick();
    check(store.place.value === cityKey && store.hint.textContent.includes('UTC−8'), '1972-11-03 洛杉磯冬令 UTC−8：' + store.hint.textContent);
    store.place.value = '';
    store.place.handlers.change();
  }

  // ---------------------------------------------------------- 本命主題、首頁按鈕自選
  {
    const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
    const act = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
    tool('natalBtn');
    const nh = store.sheetContent.innerHTML;
    check(nh.includes('本命主題') && nh.includes('個性與天賦') && nh.includes('婚姻型態') && nh.includes('財富格局') && nh.includes('健康體質') && nh.includes('六親緣分') && nh.includes('工作方向'), '本命主題清單應有六個');
    act({ act: 'natal', v: 'personality' });
    check(store.sheetContent.innerHTML.includes('核心個性') && store.sheetContent.innerHTML.includes('後半生的重心') && store.sheetContent.innerHTML.includes('大耕・'), '個性與天賦應列出三段教材');
    store.schoolBtn.onclick();
    check(store.sheetContent.innerHTML.includes('首頁按鈕 4') && store.sheetContent.innerHTML.includes('今年出外'), '門派與盤面設定應可自選首頁按鈕');
    ['y:travel', 'n:marriage', 'n:career', 'today'].forEach((v, i) => { document.getElementById('schQ' + i).value = v; });
    document.getElementById('schQ0').handlers.change();
    check(JSON.stringify(JSON.parse(globalThis.localStorage.getItem('ziwei.prefs')).quickButtons) === JSON.stringify(['y:travel', 'n:marriage', 'n:career', 'today']), '自選按鈕存進顯示設定');
    check(store.quick.innerHTML.includes('今年出外') && store.quick.innerHTML.includes('婚姻型態'), '首頁按鈕換成自選的');
    store.quick.onclick({ target: { closest: () => ({ dataset: { q: 'n:marriage' } }) } });
    check(store.sheetContent.innerHTML.includes('對象與相處'), '點本命主題按鈕開出婚姻型態');
    const prefsNow = JSON.parse(globalThis.localStorage.getItem('ziwei.prefs'));
    delete prefsNow.quickButtons;
    globalThis.localStorage.setItem('ziwei.prefs', JSON.stringify(prefsNow));
    store.form.handlers.submit({ preventDefault() {} });
  }

  // ---------------------------------------------------------- 主題報告時間層：流年／大限／流月
  {
    const scopeClick = (v) => store.topicScope.onclick({ target: { closest: () => ({ dataset: { ts: v } }) } });
    store.quick.onclick({ target: { closest: () => ({ dataset: { q: 'y:wealth' } }) } });
    check(store.sheetContent.innerHTML.includes('data-ts="大限"') && store.sheetContent.innerHTML.includes('今年財運如何'), '主題報告應有時間層切換，預設流年');
    // 0.52.0 主題宮的宮位四面（三方四正・夾宮・暗合）與時間疊盤摘要
    const th = store.sheetContent.innerHTML;
    check(th.includes('id="topicExtras"') && th.includes('流年財帛的宮位四面與時間疊盤') && th.includes('三方四正・夾宮・暗合') &&
      th.includes('時間疊盤（流年 尺度') && th.includes('id="topicTsBtn"'), '主題報告附主題宮的宮位四面與時間疊盤');
    document.getElementById('topicTsBtn').onclick();
    check(store.sheetContent.innerHTML.includes('<h2>時間疊盤解析</h2>') && store.sheetContent.innerHTML.includes('流年財帛（'), '從主題報告開完整時間疊盤（主題宮）');
    store.quick.onclick({ target: { closest: () => ({ dataset: { q: 'y:wealth' } }) } });
    scopeClick('大限');
    const dh = store.sheetContent.innerHTML;
    check(dh.includes('大限 ') && dh.includes('這十年財運如何') && dh.includes('兩代論') && !dh.includes('三代論'), '大限版：兩代論、這十年');
    scopeClick('流月');
    const mh = store.sheetContent.innerHTML;
    check(mh.includes('這個月財運如何') && mh.includes('流月四化引動') && mh.includes('id="topicMonth"'), '流月版：流月四化引動、可選月份');
    document.getElementById('topicMonth').value = '3';
    document.getElementById('topicMonth').onchange();
    check(store.sheetContent.innerHTML.includes('農曆 3月'), '換到 3 月');
    scopeClick('流年');
  }

  // ---------------------------------------------------------- 問題導向首頁
  {
    const q = (k) => store.quick.onclick({ target: { closest: () => ({ dataset: { q: k } }) } });
    check(store.quick.innerHTML.includes('今年感情') && store.quick.innerHTML.includes('適合什麼工作') && store.quick.innerHTML.includes('今天宜忌'), '首頁應有四個問題按鈕');
    q('love');
    check(store.sheetContent.innerHTML.includes('感情'), '今年感情應開感情主題報告');
    q('career');
    const ch = store.sheetContent.innerHTML;
    check(ch.includes('適合什麼工作') && ch.includes('工作舞台') && ch.includes('做事風格') && ch.includes('大耕・'), '適合什麼工作應列出三段教材說法');
    q('today');
    check(store.sheetContent.innerHTML.includes('今天宜忌') && store.sheetContent.innerHTML.includes('四化：') && store.sheetContent.innerHTML.includes('農民曆：') && store.sheetContent.innerHTML.includes('看今天的流日盤'), '今天宜忌應列出流日四化、農民曆與宜忌');
    q('hide');
    check(store.quick.innerHTML === '', '收起後首頁不顯示四個問題');
    store.schoolBtn.onclick();
    document.getElementById('schQuick').value = 'on';
    document.getElementById('schQuick').handlers.change();
    check(store.quick.innerHTML.includes('今年財運'), '門派與盤面設定可重新打開');
  }

  // ---------------------------------------------------------- 命盤庫閏月規則
  {
    const before = globalThis.localStorage.getItem('ziwei.history');
    const curLeap = globalThis.localStorage.getItem('ziwei.leap');
    globalThis.localStorage.setItem('ziwei.leap', '月中');
    globalThis.localStorage.setItem('ziwei.history', JSON.stringify([
      { date: '1990-07-12', time: '04:56', gender: '男', place: '', leap: '本月', saved: true, name: '閏月生', tags: [] },
      { date: '1985-02-20', time: '23:30', gender: '女', place: '', leap: '本月', saved: true, name: '一般盤', tags: [] },
      { date: '1990-07-12', time: '04:56', gender: '女', place: '', leap: '月中', saved: true, name: '已是月中', tags: [] },
    ]));
    const act = (d) => state_act(d);
    function state_act(d) { store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } }); }
    store.histBtn.onclick();
    const hh = store.sheetContent.innerHTML;
    check(hh.includes('閏月生・閏月規則 本月（改用目前設定命盤會不同）') && hh.includes('閏月規則 月中'), '命盤紀錄應標出每筆的閏月規則');
    check(hh.includes('2 筆不同，1 筆閏月生命盤會變'), '應有閏月規則統一按鈕與筆數');
    act({ act: 'leapAsk' });
    check(store.sheetContent.innerHTML.includes('改了之後命宮、身宮或五行局會變：閏月生'), '統一前先列出命盤會變的紀錄');
    act({ act: 'leapDo' });
    const after = JSON.parse(globalThis.localStorage.getItem('ziwei.history'));
    check(after.every((i) => i.leap === '月中'), '統一後每筆都是月中');
    check(!store.sheetContent.innerHTML.includes('data-act="leapAsk"'), '統一後不再顯示按鈕');
    globalThis.localStorage.setItem('ziwei.history', before || '[]');
    globalThis.localStorage.setItem('ziwei.leap', curLeap || '本月');
  }

  // ---------------------------------------------------------- 每日運勢提醒、命盤連結
  {
    const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
    tool('dailyBtn');
    check(store.sheetContent.innerHTML.includes('每日運勢提醒') && store.sheetContent.innerHTML.includes('尚未選擇'), '每日提醒面板應提示尚未選擇對象');
    document.getElementById('dlyUse').onclick();
    check(store.sheetContent.innerHTML.includes('未來 7 天') && store.sheetContent.innerHTML.includes('流日命宮疊'), '選好對象後應列出未來 7 天');
    check(store.today.innerHTML.includes('todaycard') && store.today.innerHTML.includes('四化：'), '首頁應出現今日卡片');
    let icsBlob = null;
    const realCreate = globalThis.URL.createObjectURL;
    globalThis.URL.createObjectURL = (b) => { icsBlob = b; return 'blob:test'; };
    document.getElementById('dlyIcs').onclick();
    globalThis.URL.createObjectURL = realCreate;
    check(icsBlob && icsBlob.type === 'text/calendar', '應匯出 .ics 行事曆');
    document.getElementById('dlyBanner').checked = false;
    document.getElementById('dlyBanner').onchange();
    check(store.today.innerHTML === '', '關閉今日卡片後首頁不顯示');

    tool('linkBtn');
    const lh = store.sheetContent.innerHTML;
    check(lh.includes('命盤連結') && lh.includes('<svg') && lh.includes('chart='), '命盤連結面板應有 QR code 與連結');
    const code = /chart=([A-Za-z0-9_-]+)/.exec(lh)[1];
    const parsed = window.ZiweiLink.parse(code);
    check(parsed.date === store.date.value && parsed.time === store.time.value, '連結內容應是目前這張盤');
    // 開啟別人的連結：1985-02-20 23:30 女、台北、晚子時當日
    const other = window.ZiweiLink.link({ date: '1985-02-20', time: '23:30', gender: '女', place: '台北', school: { lateZi: '當日' }, name: '測試者', year: 2026 }, 'https://x/index.html');
    document.getElementById('lnkPaste').value = other;
    document.getElementById('lnkOpen').onclick();
    check(store.sheetContent.innerHTML.includes('收到命盤連結') && store.sheetContent.innerHTML.includes('測試者') && store.sheetContent.innerHTML.includes('當日'), '貼上連結應先顯示內容確認');
    document.getElementById('lnkGo').onclick();
    check(store.date.value === '1985-02-20' && store.time.value === '23:30' && store.gender.value === '女' && store.place.value === '台北', '確認後應換成連結裡的命盤');
    check(globalThis.localStorage.getItem('ziwei.lateZi') === '當日', '連結裡的門派設定應套用');
    globalThis.localStorage.setItem('ziwei.lateZi', '隔日');
  }
}

// 時辰不詳：固定部分、生年四化落宮與各宮主星分布，可轉去定盤
{
  const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
  tool('unknownHourBtn');
  const h = store.sheetContent.innerHTML;
  check(h.includes('一、不論哪個時辰都一樣') && h.includes('祿存') && h.includes('三、各宮主星的可能'), '時辰不詳應列出固定部分與各宮分布');
  document.getElementById('uhRectify').onclick();
  check(store.sheetContent.innerHTML.includes('定盤助手'), '時辰不詳應能轉去定盤');

  // 時辰不詳問 AI：只附 12 時辰比較、不附單一時辰命盤；預設不附教材，且不改動一般 AI 的教材設定
  {
    const actAi = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
    // 先讓一般 AI 助教處於「附上教材」勾選狀態（前面的測試把它關掉了）
    const okFetch = async () => ({ status: 200, text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text: '回答' }] } }] }) });
    tool('aiBtn');
    actAi({ act: 'aiTab', v: 'gemini' });
    document.getElementById('aiKey').value = 'K';
    document.getElementById('aiRefs').checked = true;
    globalThis.fetch = okFetch;
    actAi({ act: 'aiQuick', v: '0' });
    await new Promise((r) => setTimeout(r, 10));
    tool('aiBtn');
    actAi({ act: 'aiTab', v: 'gemini' });
    const refsBefore = store.sheetContent.innerHTML.includes('id="aiRefs" checked');
    check(refsBefore, '一般 AI 助教應已勾選「附上教材」');
    tool('unknownHourBtn');
    document.getElementById('uhAskAi').onclick();
    const h = store.sheetContent.innerHTML;
    check(h.includes('AI 時辰不詳問答') && h.includes('只附 12 時辰比較') && h.includes('id="aiRefs">'), '時辰不詳 AI：標題、說明與預設不勾教材');
    document.getElementById('aiKey').value = 'K';
    document.getElementById('aiRefs').checked = false;
    let sentText = '';
    globalThis.fetch = async (url, init) => {
      sentText = JSON.parse(init.body).contents.at(-1).parts[0].text;
      return { status: 200, text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text: '回答' }] } }] }) };
    };
    actAi({ act: 'aiQuick', v: '0' });
    await new Promise((r) => setTimeout(r, 10));
    check(sentText.includes('【紫微斗數命盤：出生時辰不詳】') && sentText.includes('【各宮主星的可能】') &&
      !sentText.includes('【十二宮】') && !sentText.includes('【相關教材條目】') && !sentText.includes('【來因宮與飛星結構】'),
      '時辰不詳 AI 提問只附 12 時辰比較，不附單一時辰命盤、教材與進階分析');
    delete globalThis.fetch;
    tool('aiBtn');
    actAi({ act: 'aiTab', v: 'gemini' });
    check(store.sheetContent.innerHTML.includes('id="aiRefs" checked') === refsBefore, '時辰不詳 AI 不應改動一般 AI 助教的「附上教材」設定');
  }

  // 命盤庫標記「時辰不詳」：儲存時勾選 → 紀錄帶旗標、摘要列與紀錄清單顯示時辰不詳；取消勾選就拿掉
  const act = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
  const cur = () => JSON.parse(localStorage.getItem('ziwei.history')).find((i) => i.date === document.getElementById('date').value &&
    i.time === document.getElementById('time').value && i.saved);
  store.saveBtn.onclick();
  check(store.sheetContent.innerHTML.includes('id="svHourUnknown"'), '儲存面板應有「時辰不詳」勾選');
  document.getElementById('svHourUnknown').checked = true;
  act({ act: 'svSave' });
  check(cur() && cur().hourUnknown === true, '勾選後紀錄應帶 hourUnknown');
  check(store.summary.innerHTML.includes('時辰不詳（暫排 ' + document.getElementById('time').value + '）'), '摘要列應顯示時辰不詳與暫排時間');
  store.histBtn.onclick();
  check(store.sheetContent.innerHTML.includes(document.getElementById('date').value + ' 時辰不詳 '), '紀錄清單應顯示時辰不詳');
  store.form.handlers.submit({ preventDefault() {} });
  check(cur().hourUnknown === true, '重新排盤後旗標應保留');
  store.saveBtn.onclick();
  check(store.sheetContent.innerHTML.includes('id="svHourUnknown" checked'), '再次開儲存面板應維持勾選');
  document.getElementById('svHourUnknown').checked = false;
  act({ act: 'svSave' });
  check(!('hourUnknown' in cur()) && !store.summary.innerHTML.includes('時辰不詳'), '取消勾選後應拿掉旗標');
}

// 複製命盤給 AI：整張盤與目前運限的文字放進剪貼簿
{
  const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });
  let copiedText = null;
  navigator.clipboard.writeText = (t) => { copiedText = t; return Promise.resolve(); };
  tool('copyChartTextBtn');
  await new Promise((r) => setTimeout(r, 0));
  check(copiedText && copiedText.startsWith('【紫微斗數命盤】') && copiedText.split(/\n/).filter((l) => l.includes('｜主星：')).length === 12, '複製命盤給 AI 應複製十二宮文字');
  check(store.hint.textContent.includes('已複製命盤文字'), '複製命盤給 AI 應提示已複製');
  navigator.clipboard.writeText = () => {};
}

// 四項擴充實際 UI 路徑：設定要真的寫入，古例不能因預設「今年」而開不了盤。
{
  store.date.value = '1600-01-01'; store.time.value = '12:00'; store.gender.value = '男'; store.place.value = ''; store.year.value = '2026';
  store.form.handlers.submit({ preventDefault() {} });
  check(!store.hint.textContent.includes('排盤失敗') && store.year.value === '1599', '古例應切回出生農曆年並完成排盤');
  check(store.hint.textContent.includes('歷代官曆'), '古例應提示現代農曆回推限制');
  store.schoolBtn.onclick();
  store.schTwin.value = '3'; store.schChildhood.value = '小限'; store.schMultiPalace.value = '夫妻';
  store.schTwin.handlers.change();
  store.form.handlers.submit({ preventDefault() {} });
  const siblings = JSON.parse(localStorage.getItem('ziwei.history')).filter((r) => r.date === '1600-01-01');
  check(siblings.some((r) => r.twin === 1) && siblings.some((r) => r.twin === 3), '同時辰不同胎次不可覆蓋同一張盤');
  check(localStorage.getItem('ziwei.childhood') === '小限' && localStorage.getItem('ziwei.multipleBirthPalace') === '夫妻', '童限與多胞胎立極須寫入本機設定');
  check(store.center.innerHTML.includes('第 3 胎') && store.center.innerHTML.includes('起運前小限'), '盤心應標示第三胎與起運前小限');
  const L = require('./link.js'), B = require('./backup.js');
  const school = {childhood:'小限', multipleBirthPalace:'夫妻'};
  const rec = {date:'1600-01-01', time:'12:00', gender:'男', year:1599, twinOrder:3, school};
  const parsed = L.parse(L.link({...rec, school:L.schoolDiff(school)}));
  check(parsed.twinOrder === 3 && parsed.school.multipleBirthPalace === '夫妻' && parsed.year === 1599, '古例／第三胎／童限連結往返應完整');
  const pwa = B.toPwaRecord(rec), app = B.toAppRecord(pwa, {});
  check(app.twinOrder === 3 && app.school.childhood === '小限' && app.school.multipleBirthPalace === '夫妻', '第三胎與新門派設定備份往返應完整');
  check(B.checkRecord(app).date === '1600-01-01', '1600 年初的農曆流年 1599 應能儲存');
}

// ---------------------------------------------------------- 高 CP 值打通測試：多輪 AI、進階分析注入、合盤 AI、事件日誌 ↔ 定盤＋特徵＋解除時辰不詳
{
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const act = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
  const tool = (id) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-tool]' ? { dataset: { tool: id } } : null) } });

  store.date.value = '1990-07-12';
  store.time.value = '04:56';
  store.gender.value = '男';
  store.year.value = '2026';
  store.place.value = '';
  store.form.handlers.submit({ preventDefault() {} });

  // 1) 儲存一筆「時辰不詳」命盤 + 新增事件
  store.saveBtn.onclick();
  document.getElementById('svName').value = '定盤測試命主';
  document.getElementById('svHourUnknown').checked = true;
  act({ act: 'svSave' });

  tool('eventLogBtn');
  document.getElementById('evTitle').value = '專案簽約順利';
  document.getElementById('evYear').value = '2025';
  document.getElementById('evPal').value = '官祿';
  document.getElementById('evDir').value = '吉';
  document.getElementById('evAddGo').onclick();
  check(store.sheetContent.innerHTML.includes('專案簽約順利') && document.getElementById('evToRectifyBtn'), '事件日誌應顯示新增事件與定盤入口');
  document.getElementById('evTabRules').onclick();
  check(store.sheetContent.innerHTML.includes('依老師（1 筆事件）') && store.sheetContent.innerHTML.includes('大耕・三代論') &&
    store.sheetContent.innerHTML.includes('至少 5 筆才列比例'), '規則命中率分頁：一筆事件只列筆數、列出大耕三代論規則');

  // 2) 多輪 AI + 進階洞察 + 事件筆記注入
  tool('aiBtn');
  act({ act: 'aiTab', v: 'gemini' });
  document.getElementById('aiKey').value = 'KEY_MULTI';
  document.getElementById('aiRefs').checked = true;
  document.getElementById('aiInsights').checked = true;
  act({ act: 'aiNewChat' });
  const reqs = [];
  globalThis.fetch = async (_url, init) => {
    reqs.push(JSON.parse(init.body));
    return { status: 200, text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text: `第${reqs.length}輪解答 [T1]` }] } }] }) };
  };
  document.getElementById('aiQ').value = '今年事業發展如何？';
  act({ act: 'aiAsk' });
  await wait(15);
  check(reqs.length === 1 && reqs[0].contents.length === 1, '首輪提問應送出 1 段 contents');
  check(reqs[0].contents[0].parts[0].text.includes('【來因宮與飛星結構】') && reqs[0].contents[0].parts[0].text.includes('專案簽約順利'),
    '首輪開啟進階分析應附上來因飛星與個人事件紀錄');
  document.getElementById('aiQ').value = '那明年有什麼需要注意？';
  act({ act: 'aiAsk' });
  await wait(15);
  check(reqs.length === 2 && reqs[1].contents.length === 3 &&
        reqs[1].contents[0].role === 'user' && reqs[1].contents[1].role === 'model' &&
        reqs[1].contents[2].parts[0].text.includes('【使用者追問】'),
    '多輪追問應保留前文並送出 3 段對話');
  document.getElementById('aiInsights').checked = false;
  document.getElementById('aiInsights').onchange();
  document.getElementById('aiQ').value = '開新話題問健康';
  act({ act: 'aiPreview' });
  await wait(15);
  check(reqs.length === 2 && el('aiPreviewOut').innerHTML.includes('開新話題問健康') &&
        !el('aiPreviewOut').innerHTML.includes('專案簽約順利') && el('aiOut').innerHTML.includes('第2輪解答'),
    '預覽不送出請求，切換後移除舊事件並保留畫面上的前一輪');
  act({ act: 'aiAsk' });
  await wait(15);
  check(reqs.length === 3 && reqs[2].contents.length === 1 && !reqs[2].contents[0].parts[0].text.includes('【來因宮與飛星結構】'),
    '關掉進階分析後，舊對話與已附的事件不得重送');

  // 3) 合盤 -> 問 AI 合盤
  store.synBtn.onclick();
  document.getElementById('synDate').value = '1992-03-18';
  document.getElementById('synTime').value = '14:20';
  document.getElementById('synGender').value = '女';
  document.getElementById('synPlace').value = '';
  document.getElementById('synYear').value = '2026';
  document.getElementById('synGo').onclick();
  check(store.synOut.innerHTML.includes('id="synAskAi"'), '合盤結果應出現問 AI 合盤按鈕');
  document.getElementById('syrType').value = 'business';
  document.getElementById('syrType').onchange();
  document.getElementById('synAskAi').onclick();
  check(store.sheetContent.innerHTML.includes('合盤 AI 深度問答'), '點問 AI 合盤應進入專屬 AI 視窗');
  document.getElementById('aiKey').value = 'KEY_SYN';
  document.getElementById('aiQ').value = '我們合作適合嗎？';
  act({ act: 'aiAsk' });
  await wait(15);
  check(reqs.length === 4 && reqs[3].contents[0].parts[0].text.includes('【雙人合盤核心分析】') &&
        reqs[3].contents[0].parts[0].text.includes('大限同步對照') &&
        reqs[3].contents[0].parts[0].text.includes('【紫微斗數命盤】'),
    '合盤 AI 應自動帶入雙方命盤、大限同步與交叉飛星');
  check(reqs[3].contents[0].parts[0].text.includes('【關係判讀（對方是你的合夥／金錢往來）】') &&
        reqs[3].contents[0].parts[0].text.includes('五條線（你的財務體質）'), '合盤 AI 附上目前選的關係類型判讀');
  delete globalThis.fetch;

  // 4) 事件日誌跳轉定盤 + 前後時辰篩選 + 更新已存命盤解除時辰不詳
  tool('eventLogBtn');
  document.getElementById('evToRectifyBtn').onclick();
  check(store.sheetContent.innerHTML.includes('專案簽約順利') && store.sheetContent.innerHTML.includes('外貌與氣質'),
    '從事件日誌進入定盤應自動帶入本盤事件並列出十二項結構化特徵');
  const fullCandCount = (store.sheetContent.innerHTML.match(/rec-apply-save-btn/g) || []).length;
  check(fullCandCount === 13, `未篩選前應顯示 13 個候選＋更新按鈕，實得 ${fullCandCount}`);
  document.getElementById('recNearbyOnly').checked = true;
  document.getElementById('recNearbyOnly').onchange();
  const nearCandCount = (store.sheetContent.innerHTML.match(/rec-apply-save-btn/g) || []).length;
  check(nearCandCount >= 3 && nearCandCount <= 4, `開啟前後時辰篩選應只剩 3~4 個相鄰候選，實得 ${nearCandCount}`);
}

// 五項新功能的操作整合，使用記憶體資料與假 AI。
{
  const tool = id => store.sheet.handlers.click({ target: { id: '', closest: sel => sel === '[data-tool]' ? { dataset: { tool: id } } : null } });
  tool('backupStatusBtn');
  check(store.sheetContent.innerHTML.includes('尚有') && store.sheetContent.innerHTML.includes('上次匯出'), '備份狀態入口應可操作');
  const oldUrl = URL.createObjectURL;
  let exported;
  URL.createObjectURL = blob => { exported = blob; return 'blob:test'; };
  act({ act: 'backupNow' });
  check(JSON.parse(localStorage.getItem('ziwei.backupState')).exported, '完整匯出成功後才寫入時間');
  const before = JSON.parse(localStorage.getItem('ziwei.history'));
  const chosen = before.find(r => r.saved);
  const P = require('./personal_data.js');
  tool('batchLibraryBtn'); act({ act: 'batchPick', v: P.identity(chosen) });
  el('batchCategory').value = '批次驗證'; el('batchAdd').value = '研究,新增'; el('batchRemove').value = '';
  act({ act: 'batchApply' });
  const updated = JSON.parse(localStorage.getItem('ziwei.history'));
  check(updated.find(r => P.identity(r) === P.identity(chosen)).category === '批次驗證', '批次分類應寫入勾選命盤');
  check(updated.filter(r => P.identity(r) !== P.identity(chosen)).every(r => JSON.stringify(r) === JSON.stringify(before.find(x => P.identity(x) === P.identity(r)))), '批次更新不影響未勾選命盤');
  const backupAt = JSON.parse(localStorage.getItem('ziwei.backupState')).exported;
  act({ act: 'batchExport' }); el('subsetNotes').checked = false; act({ act: 'subsetConfirm' });
  const subset = JSON.parse(await exported.text());
  check(subset.data.records.length === 1 && subset.data.records[0].notes == null, '指定命盤匯出應只含勾選資料並可排除筆記');
  check(JSON.parse(localStorage.getItem('ziwei.backupState')).exported === backupAt, '子集匯出不可重設完整備份狀態');
  URL.createObjectURL = oldUrl;
  tool('boundaryBtn');
  check(store.sheetContent.innerHTML.includes('前一時辰') && store.sheetContent.innerHTML.includes('後一時辰') && store.sheetContent.innerHTML.includes('原盤'), '時辰交界比較應列相鄰候選及宮星差異');
  const oldSchool = localStorage.getItem('ziwei.geng');
  tool('schoolCompareBtn');
  check(localStorage.getItem('ziwei.geng') === oldSchool && store.sheetContent.innerHTML.includes('宮干飛化'), '門派比較在套用前不改設定，並顯示飛化差異');
  el('schoolPresetName').value = '比較方案'; act({ act: 'schoolPresetSave' });
  check(JSON.parse(localStorage.getItem('ziwei.appExtra')).settings.schoolPresets[0].name === '比較方案', '門派比較方案應可保存');
  tool('aiBtn'); act({ act: 'aiTab', v: 'gemini' }); act({ act: 'aiNewChat' });
  el('aiKey').value = 'not-persisted'; el('aiRefs').checked = false; el('aiInsights').checked = false;
  globalThis.fetch = async () => ({ status: 200, text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text: '保留原始回答' }] } }] }) });
  el('aiQ').value = '快照測試'; act({ act: 'aiAsk' }); await new Promise(r => setTimeout(r, 20));
  act({ act: 'aiSaveSnapshot', v: '1' }); act({ act: 'aiSaveSnapshot', v: '1' });
  let extra = JSON.parse(localStorage.getItem('ziwei.appExtra'));
  check(extra.snapshots.length === 1 && !JSON.stringify(extra.snapshots).includes('not-persisted'), '快照不重複保存，也不包含 API Key');
  const saved = extra.snapshots[0];
  extra.events = [...(extra.events || []), { id: 'snapshot-event', profile: saved.profile, year: 2026, title: '實際工作事件', palace: '官祿', direction: '吉' }];
  localStorage.setItem('ziwei.appExtra', JSON.stringify(extra));
  tool('snapshotsBtn'); act({ act: 'snapOpen', v: '0' });
  el('snapshotOutcome').value = '應驗'; el('snapshotNote').value = '已回驗';
  const aliases = new Set([saved.profile, saved.input.id, [saved.input.date, saved.input.time, saved.input.gender].join('|'), [saved.input.date, saved.input.gender, saved.input.place || ''].join('|')]);
  const eligible = extra.events.filter(e => aliases.has(e.profile));
  eligible.forEach((e, i) => { el('snapshotEvent' + i).checked = e.id === 'snapshot-event'; });
  act({ act: 'snapSaveReview' });
  extra = JSON.parse(localStorage.getItem('ziwei.appExtra'));
  check(extra.snapshots[0].answer === '保留原始回答' && extra.snapshots[0].review.status === '應驗' && extra.snapshots[0].review.eventIds.includes('snapshot-event'), '回驗保留原回答，並保存狀態與事件連結');
  store.time.value = '08:00'; store.form.handlers.submit({ preventDefault() {} });
  tool('snapshotsBtn'); act({ act: 'snapOpen', v: '0' }); act({ act: 'snapEvents' });
  check(store.time.value === '08:00' && store.sheetContent.innerHTML.includes('快照當時命盤') && store.sheetContent.innerHTML.includes('實際工作事件'), '快照事件日誌應沿用保存命盤，不改動目前生辰輸入');
  delete globalThis.fetch;
}

// 三項整理功能的實際入口與儲存交易。
{
  const tool = id => store.sheet.handlers.click({target:{id:'',closest:sel=>sel==='[data-tool]'?{dataset:{tool:id}}:null}});
  const O = require('./organizer.js');
  store.saveBtn.onclick();el('svName').value='回收測試';act({act:'svSave'});
  store.saveBtn.onclick();act({act:'svDelete'});act({act:'svDelete'});
  let extra=JSON.parse(localStorage.getItem('ziwei.appExtra'));
  const removed=(extra.recovery || []).find(r=>r.type==='delete' && r.section==='records' && r.state==='deleted');
  check(!!removed,'刪除已存命盤應建立回收項目');
  tool('recoveryBtn');
  let entries=extra.recovery.filter(r=>['deleted','active'].includes(r.state)).sort((a,b)=>b.at.localeCompare(a.at));
  const restoreIndex=String(entries.findIndex(r=>r.id===removed.id));
  const priorWrite=localStorage.setItem;localStorage.setItem=()=>{throw new Error('QuotaExceededError');};
  act({act:'orgRestore',v:restoreIndex});
  check(el('organizerError').textContent.includes('未完成'),'復原寫入失敗應保留回收項目並顯示可重試錯誤');
  localStorage.setItem=priorWrite;
  act({act:'orgRestore',v:restoreIndex});
  check(JSON.parse(localStorage.getItem('ziwei.history')).some(r=>r.id===removed.key),'回收桶應復原指定命盤');
  tool('unifiedSearchBtn');await new Promise(r=>setTimeout(r,0));
  el('orgQuery').value='大耕';el('orgKind').value='教材';el('orgPerson').value='';act({act:'orgSearch'});
  act({act:'orgPage',v:'2'});
  check(store.sheetContent.innerHTML.includes('第 3／') && store.sheetContent.innerHTML.includes('orgHit'),'跨資料搜尋可看第 100 筆之後的教材');
  const course = window.LECTURES.episodes[0];
  el('orgQuery').value=`第 ${course.lesson} 節 ${course.title}`;el('orgKind').value='教材';act({act:'orgSearch'});
  act({act:'orgHit',v:'0'});
  check(store.sheetContent.innerHTML.includes('orgOpenCourse'),'教材搜尋結果應提供原課程入口');
  act({act:'orgOpenCourse'});
  check(store.sheetContent.innerHTML.includes('課程'),'搜尋結果應能開啟課程');
  tool('unifiedSearchBtn');await new Promise(r=>setTimeout(r,0));
  el('orgQuery').value='保留原始回答';el('orgKind').value='AI 快照';el('orgPerson').value='';act({act:'orgSearch'});
  check(store.sheetContent.innerHTML.includes('orgHit'),'跨資料搜尋應找出 AI 回答');
  act({act:'orgHit',v:'0'});act({act:'snapSchedule'});
  el('orgDue').value='2026-02-30';el('orgTaskState').value='open';act({act:'orgScheduleSave'});
  check(el('organizerError').textContent.includes('有效日期'),'回驗日期應驗證真實日期');
  el('orgDue').value=O.today();el('orgTaskNote').value='DOM 回驗';
  localStorage.setItem=()=>{throw new Error('QuotaExceededError');};act({act:'orgScheduleSave'});
  check(el('orgTaskNote').value==='DOM 回驗' && el('organizerError').textContent.includes('未完成'),'待辦保存失敗應保留輸入');
  localStorage.setItem=priorWrite;act({act:'orgScheduleSave'});
  extra=JSON.parse(localStorage.getItem('ziwei.appExtra'));
  check(extra.followups.some(f=>f.note==='DOM 回驗' && f.state==='open'),'回驗日期與筆記應可保存');
  check(store.reviewHint.innerHTML.includes('到期回驗'),'到期後應顯示畫面提醒');
  act({act:'orgTaskDone',v:'0'});
  extra=JSON.parse(localStorage.getItem('ziwei.appExtra'));
  check(extra.followups.some(f=>f.note==='DOM 回驗' && f.state==='done'),'完成待辦應保存狀態');
  check(extra.snapshots[0].answer==='保留原始回答','完成待辦不得修改原始 AI 回答');
}

  // 寫入失敗不可關閉表單或顯示成功；可在原表單重試。
  {
    const before = localStorage.getItem('ziwei.history');
    const write = localStorage.setItem;
    store.saveBtn.onclick();
    el('svName').value = 'storage-failure-check';
    localStorage.setItem = () => { throw new Error('QuotaExceededError'); };
    let failed = false;
    try { act({ act: 'svSave' }); } catch (e) { failed = e.name === 'ZiweiStorageError'; }
    check(failed && store.hint.textContent.includes('未儲存'), '寫入失敗應清楚報錯');
    check(localStorage.getItem('ziwei.history') === before && el('svName').value === 'storage-failure-check', '失敗應保留原資料與表單輸入');
    localStorage.setItem = write;
    act({ act: 'svSave' });
    check(localStorage.getItem('ziwei.history').includes('storage-failure-check'), '解除儲存限制後可直接重試');
  }

  // 密碼加密備份：匯出、錯密碼重試、正確解密還原
  {
    let encBlob = null;
    globalThis.URL.createObjectURL = (b) => { encBlob = b; return 'blob:enc'; };
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => sel === '[data-tool]' ? { dataset: { tool: 'exportEncryptedBtn' } } : null } });
    check(store.sheetContent.innerHTML.includes('密碼加密備份'), '開啟密碼加密備份介面');
    el('encPass').value = '1234567'; el('encPass2').value = '1234567';
    act({ act: 'encExportGo' });
    check(el('encErr').textContent.includes('至少 8 個字元'), '短密碼應被擋下');
    el('encPass').value = 'MyVault#2026'; el('encPass2').value = 'OtherPass';
    act({ act: 'encExportGo' });
    check(el('encErr').textContent.includes('不一致'), '密碼不一致應提示');
    el('encPass2').value = 'MyVault#2026';
    act({ act: 'encExportGo' });
    await new Promise((r) => setTimeout(r, 80));
    const encText = await encBlob.text();
    check(global.ZiweiBackupCrypto.isEncrypted(encText), '應產出加密備份封裝');
    check(!encText.includes('storage-failure-check'), '加密後不應包含明文姓名');
    // 匯入加密備份：先試錯密碼再試正確密碼
    store.importFile.handlers.change({ target: { files: [{ text: encText }], value: 'x' } });
    check(store.sheetContent.innerHTML.includes('輸入加密備份密碼'), '匯入加密檔應提示輸入密碼');
    el('decPass').value = 'WrongPass';
    act({ act: 'decImportGo' });
    await new Promise((r) => setTimeout(r, 80));
    check(el('decErr').textContent.includes('密碼不正確'), '錯密碼應在畫面提示重試');
    el('decPass').value = 'MyVault#2026';
    act({ act: 'decImportGo' });
    await new Promise((r) => setTimeout(r, 80));
    check(store.sheetContent.innerHTML.includes('還原預覽'), '正確密碼應解密進入還原預覽');
  }

  // 精確節氣交界前後比較（以 2024 立春前 7 分鐘測試）
  {
    store.date.value = '2024-02-04'; store.time.value = '16:20'; store.gender.value = '男';
    store.form.handlers.submit({ preventDefault() {} });
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => sel === '[data-tool]' ? { dataset: { tool: 'boundaryBtn' } } : null } });
    check(store.sheetContent.innerHTML.includes('精確節氣交界（立春）'), '交界比較應顯示精確節氣分頁');
    act({ act: 'boundaryMode', v: 'term' });
    check(store.sheetContent.innerHTML.includes('最近交節：立春') && store.sheetContent.innerHTML.includes('年柱、月柱'), '節氣模式應顯示立春交節時刻與八字變動柱');
    act({ act: 'termLichun' });
    act({ act: 'termPick', v: '2' });
    check(store.sheetContent.innerHTML.includes('生年干支') || store.sheetContent.innerHTML.includes('差異'), '開啟立春換年預覽應列出受影響盤面差異');
  }

  // 萬年曆節氣風景橫幅與三候時間軸
  {
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => sel === '[data-tool]' ? { dataset: { tool: 'perpetualCalBtn' } } : null } });
    check(store.sheetContent.innerHTML.includes('id="pcalSolarHero"') && store.sheetContent.innerHTML.includes('id="pcalHouTl"'), '萬年曆應顯示節氣風景橫幅與三候進度時間軸');
    check(store.sheetContent.innerHTML.includes('./solar_terms/'), '預設應顯示節氣風景圖路徑');
    el('pcalBannerMode').value = 'minimal';
    el('pcalBannerMode').handlers.change ? el('pcalBannerMode').handlers.change() : el('pcalBannerMode').onchange();
    check(store.sheetContent.innerHTML.includes('pcal-hero minimal') && !store.sheetContent.innerHTML.includes('pcal-hero-bg'), '切換僅時間軸後不載入背景圖');
    el('pcalBannerMode').value = 'off';
    el('pcalBannerMode').onchange();
    check(!store.sheetContent.innerHTML.includes('id="pcalSolarHero"'), '關閉橫幅後應隱藏節氣橫幅');
    el('pcalBannerMode').value = 'full';
    el('pcalBannerMode').onchange();
    check(JSON.parse(localStorage.getItem('ziwei.prefs')).calendarSolarBanner === 'full', '背景偏好應寫入 ziwei.prefs');
    closeSheetIfOpen();
  }

  // 紫微百科與驗證（114 格資料、四張格表、古籍原典與〈定雜局〉）
  {
    check(global.CLASSICAL_ENCYCLOPEDIA && global.CLASSICAL_ENCYCLOPEDIA.patterns.length === 114, '114 古書格局應已載入');
    check(global.CLASSICAL_TEXTS && global.CLASSICAL_TEXTS.books.length === 3, '古籍原文庫應載入 3 部古籍');
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => sel === '[data-tool]' ? { dataset: { tool: 'encyclopediaBtn' } } : null } });
    await new Promise((r) => setTimeout(r, 40));
    check(
      store.sheetContent.innerHTML.includes('紫微斗數—古書格局') &&
      store.sheetContent.innerHTML.includes('古籍原典閱讀') &&
      store.sheetContent.innerHTML.includes('定雜局') &&
      store.sheetContent.innerHTML.includes('學理驗證'),
      '紫微百科入口應顯示古書格局、古籍原典閱讀、定雜局與驗證分頁'
    );
    // 統計與學理驗證：改用講義範例盤（取目前命盤門派）、驗證分頁讀命盤庫事件；過去引用未定義的 currentSchool／readAllEvents 會拋錯
    el('encyTab1').onclick();
    el('encySrcEx').onclick();
    check(store.sheetContent.innerHTML.includes('講義 60 範例盤（60）') && /class="chip on" id="encySrcEx"/.test(store.sheetContent.innerHTML), '百科統計應能切到講義 60 範例盤');
    el('encyTab2').onclick();
    check(/命中 \d+／60/.test(store.sheetContent.innerHTML) && store.sheetContent.innerHTML.includes('實證結論'), '百科學理驗證應以 60 範例盤算出命中數');
    closeSheetIfOpen();
  }

  // 星系彈窗「在盤面選取此宮位」：關窗並在盤面標出該宮（過去呼叫未定義的 select 會拋錯）
  {
    store.sheet.handlers.click({ target: { id: '', closest: (sel) => sel === '[data-tool]' ? { dataset: { tool: 'starSystemBtn' } } : null } });
    check(el('modalBody').innerHTML.includes('在盤面選取此宮位'), '星系彈窗應開啟（引擎匯出名為 ZiweiStarSystem）');
    const btn = el('starSysSelectPalaceBtn');
    check(typeof btn.onclick === 'function', '星系彈窗應有「在盤面選取此宮位」按鈕');
    store.hint.textContent = '';
    btn.onclick();
    check(store.hint.textContent.startsWith('已在盤面標出'), '在盤面選取此宮位後應標出宮位：' + store.hint.textContent);
    closeSheetIfOpen();
  }

  // 講解步驟匯出 PDF／長圖講義 ＋ 講解錄音與同步回放 DOM 流程
  {
    const cur = { date: store.date.value, time: store.time.value, gender: store.gender.value, place: store.place.value || '' };
    const hk = (i) => [i.date, i.time, i.gender, i.place || ''].join('|');
    const actL = (d) => store.sheet.handlers.click({ target: { id: '', closest: (sel) => (sel === '[data-act]' ? { dataset: d } : null) } });
    const recAct = (k) => store.revealBar.onclick({ target: { closest: (sel) => (sel === '[data-rec]' ? { dataset: { rec: k } } : null) } });
    const cellsNow = () => store.grid.children.filter((c) => c.className === 'cell');

    // 先補齊 10 個講解步驟
    store.saveBtn.onclick();
    el('svName').value = '講義測試';
    actL({ act: 'svSave' });
    const list = JSON.parse(globalThis.localStorage.getItem('ziwei.history') || '[]');
    const target = list.find((i) => hk(i) === hk(cur));
    target.lessonSteps = Array.from({ length: 10 }, (_, idx) => ({ note: '第 ' + (idx + 1) + ' 步重點', palace: idx % 12, year: 2026 }));
    globalThis.localStorage.setItem('ziwei.history', JSON.stringify(list));

    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
    actL({ act: 'cmLesson' });
    check(store.sheetContent.innerHTML.includes('lsExport') && store.sheetContent.innerHTML.includes('lsRecStart'), '講解步驟面板應有匯出講義與錄製講解按鈕');

    // 匯出多頁 PDF 列印檔
    let exportedBlob = null;
    const prevCreateUrl = globalThis.URL.createObjectURL;
    globalThis.URL.createObjectURL = (b) => { exportedBlob = b; return 'blob:lesson-export'; };
    actL({ act: 'lsExport' });
    check(store.sheetContent.innerHTML.includes('匯出講解講義'), '應開啟匯出講義設定表單');
    actL({ act: 'leFmt', v: 'png' });
    check(store.sheetContent.innerHTML.includes('長圖模式單次最多 8 步'), '超過 8 步切換長圖時應自動提示並夾限');
    actL({ act: 'leFmt', v: 'pdf' });
    el('leEnd').value = '9';
    el('leEnd').onchange();
    actL({ act: 'leGo' });
    check(store.hint.textContent.includes('講義列印檔') || store.hint.textContent.includes('列印視窗'), 'PDF 匯出應完成：' + store.hint.textContent);
    if (exportedBlob && exportedBlob.text) {
      const htmlText = await exportedBlob.text();
      check((htmlText.match(/class="step-page"/g) || []).length === 10, 'PDF HTML 應含全部 10 頁');
    }
    globalThis.URL.createObjectURL = prevCreateUrl;

    // 模擬 MediaRecorder 與麥克風串流驗證講解錄音 → 儲存 → 列出 → 同步播放 → 關閉
    globalThis.navigator.mediaDevices = {
      getUserMedia: async () => ({ getTracks: () => [{ stop() {} }] }),
    };
    globalThis.MediaRecorder = class {
      constructor() { this.state = 'inactive'; this.mimeType = 'audio/webm'; }
      static isTypeSupported() { return true; }
      start() { this.state = 'recording'; }
      stop() {
        this.state = 'inactive';
        if (this.ondataavailable) this.ondataavailable({ data: new Blob(['aud'], { type: 'audio/webm' }) });
        if (this.onstop) this.onstop();
      }
    };

    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
    actL({ act: 'cmLesson' });
    actL({ act: 'lsRecStart' });
    await new Promise((r) => setTimeout(r, 20));
    check(store.revealBar.innerHTML.includes('id="recBar"') && store.revealBar.innerHTML.includes('錄音中'), '開始錄音後應顯示錄音控制列');

    cellsNow()[4].onclick({ target: null });
    recAct('stopSave');
    await new Promise((r) => setTimeout(r, 30));
    check(store.hint.textContent.includes('已儲存講解錄音') && !store.revealBar.innerHTML.includes('id="recBar"'), '停止錄音應儲存並關閉錄音列：' + store.hint.textContent);

    store.modeBar.onclick({ target: { closest: (sel) => (sel === '[data-cmenu]' ? { dataset: { cmenu: '1' } } : null) } });
    actL({ act: 'cmLesson' });
    await new Promise((r) => setTimeout(r, 30));
    check(store.sheetContent.innerHTML.includes('已錄製講解（1 段）') && store.sheetContent.innerHTML.includes('lsRecPlay'), '講解面板應列出已儲存錄音與播放按鈕');

    actL({ act: 'lsRecPlay', v: '0' });
    await new Promise((r) => setTimeout(r, 30));
    check(store.revealBar.innerHTML.includes('id="recPlayBar"') && store.revealBar.innerHTML.includes('id="recPlaySlider"'), '同步播放應顯示播放進度控制列');
    recAct('playClose');
    check(store.revealBar.innerHTML === '', '結束播放應還原並清除控制列');
  }

console.log(`${fails.length === 0 ? 'PASS' : 'FAIL'}  ${fails.length} problems / ` +
            `${KB.entries.length} KB entries`);
fails.forEach((f) => console.log(' -', f));
process.exit(fails.length ? 1 : 0);
