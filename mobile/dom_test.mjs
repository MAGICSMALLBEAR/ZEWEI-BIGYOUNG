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
             'place', 'rectifyBtn', 'synBtn', 'histBtn', 'lecBtn', 'schoolBtn',
             'fortuneBtn', 'divineBtn', 'shenshaBtn'];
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
};
Object.defineProperty(globalThis, 'navigator', {
  value: { clipboard: { writeText: () => {} } }, configurable: true,
});

const Z = require('./ziwei.js');
global.Ziwei = Z;
require('./kb.js');
require('./patterns.js');
require('./topics.js');
require('./teachers.js');
require('./lectures.js');
require('./share.js');
global.Shensha = require('./shensha.js');
global.Zeri = require('./zeri.js');
global.FortuneCurve = require('./fortune_curve.js');
global.Divination = require('./divination.js');
global.ZiweiExtra = require('./extra.js')(Z);
global.ZiweiTools = require('./tools.js');
const KB = window.KB;

const fails = [];
const check = (cond, msg) => { if (!cond) fails.push(msg); };

store.date.value = '1990-07-12';
store.time.value = '04:56';
store.gender.value = '男';
store.year.value = '2026';

require('./app.js');

const grid = store.grid;
check(grid.children.length === 13, `應有 12 宮 + 中央，實得 ${grid.children.length}`);
const cells = grid.children.filter((c) => c.className === 'cell' || c._class.has('cell'));
check(cells.length === 12, `宮格數 ${cells.length}`);
const all = cells.map((c) => c.innerHTML).join('');
check(all.includes('命宮') && all.includes('七殺'), '宮格內容缺命宮或七殺');
check(all.includes('流年') && all.includes('大限'), '未顯示流年／大限層');
check(store.center.innerHTML.includes('金四局'), '中央資訊缺五行局');
check(store.center.innerHTML.includes('虛歲 37'), '中央資訊缺虛歲');

// 點命宮（地支辰 = index 4）
const mingCell = cells.find((c) => c.innerHTML.includes('命宮'));
mingCell.onclick();
const sheet = store.sheetContent.innerHTML;
check(sheet.includes('七殺'), '解讀面板缺七殺');
check(sheet.includes('獨坐對宮廉貞天府'), `解讀面板缺組合條目：${sheet.slice(0, 80)}`);
check(sheet.includes('補充'), '組合的補充段落未收錄');
check(sheet.includes('簡少年・七殺在命宮'), `命宮應並列簡少年的七殺在命宮：${sheet.slice(0, 60)}`);
check(sheet.includes('星性（'), '應有星性展開區塊');
check(sheet.includes('吳明光・七殺在命宮') && sheet.includes('第 6 集') && sheet.includes('<summary>逐字稿</summary>'),
  '命宮應並列吳明光的七殺在命宮（集數、逐字稿）');
check(store.sheet._class.has('open'), '面板未開啟');

// 格局：逐宮打開，面板中的格局應與引擎結果一致（有流年 2026 時用三層疊盤，含流年才出現的格局）
const ch0 = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
const want = Z.findPatterns(ch0, window.PATTERNS, Z.boardTokens(Z.layerItems(Z.overlay(ch0, 2026))));
let shown = 0, flowShown = 0, ydShown = 0;
cells.forEach((c) => {
  c.onclick();
  const h = store.sheetContent.innerHTML;
  shown += (h.match(/class="pat /g) || []).length;
  flowShown += (h.match(/流年格局 /g) || []).length;
  ydShown += (h.match(/判斷式 \d\/4/g) || []).length;
});
check(want.length > 0 && shown === want.length, `面板格局數 ${shown}，引擎 ${want.length}`);
check(flowShown > 0, '有流年時應顯示流年格局');
check(ydShown === 24, `每宮應有吉凶兩組三代判斷式，共 24，實得 ${ydShown}`);
cells.forEach((c) => c.onclick());

// 切女命 + 關閉流年
store.gender.value = '女';
store.year.value = '';
store.form.handlers.submit({ preventDefault() {} });
check(store.grid.children.length === 13, '第二次排盤宮格數異常');

// 主題報告：沒有流年時不顯示按鈕；設回男命 2026 後應有 7 個主題按鈕；點「財運」開出報告
check(store.topics.children.filter((c) => c.tagName === 'button').length === 0, '無流年時不應有主題按鈕');
store.gender.value = '男';
store.year.value = '2026';
store.form.handlers.submit({ preventDefault() {} });
const tbtns = store.topics.children.filter((c) => c.tagName === 'button' && c.textContent !== '流月流日');
check(tbtns.length === 7, `主題按鈕應 7 個，實得 ${tbtns.length}`);
check(store.topics.children.some((c) => c.textContent === '流月流日'), '有流年時應有「流月流日」按鈕');
const wealth = tbtns.find((b) => b.textContent === '財運');
wealth.onclick();
const rep = store.sheetContent.innerHTML;
const wantRep = Z.topicReport(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男'), 2026, 'wealth',
  window.TOPICS, window.PATTERNS);
check(rep.includes(wantRep.verdict), '財運報告缺結論');
check(rep.includes('流年財帛') && rep.includes('大限財帛') && rep.includes('本命財帛'), '財運報告缺三步驟');
check(rep.includes('田宅'), '財運報告缺庫運（田宅）');
check(rep.includes('財星'), '財運報告缺財星要素');
check(rep.includes('建議（'), '財運報告缺化忌建議');
check(rep.includes('武曲：'), '財運報告缺主星講義解讀');
check(rep.includes('吳明光延伸觀看') && rep.includes('第 24 節'), '財運報告應附吳明光第 24 節延伸觀看');

// 盤面：三層四化標籤、空宮借星、點宮位高亮
const cells2 = store.grid.children.filter((c) => c._class.has('cell') || c.className === 'cell');
const gridHtml = cells2.map((c) => c.innerHTML).join('');
const ov26 = Z.overlay(Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男'), 2026);
check((gridHtml.match(/class="hua n"/g) || []).length === 4, '本命四化標籤應 4 個');
check((gridHtml.match(/class="hua d"/g) || []).length === 4, '大限四化標籤應 4 個');
check((gridHtml.match(/class="hua a"/g) || []).length === 4, '流年四化標籤應 4 個');
check(ov26.natal.palaces.some((p) => !p.stars.some((s) => Z.MAIN_STARS.includes(s))) ? gridHtml.includes('空宮（借 ') : true,
  '空宮應顯示借對宮星曜');
check(store.center.innerHTML.includes('class="legend"'), '中央應有四化顏色圖例');
const ming = cells2.find((c) => c.innerHTML.includes('>命宮<'));
ming.onclick();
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
check(store.place.innerHTML.includes('<option>高雄</option>'), '出生地選單應列出城市');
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
globalThis.localStorage = { _d: {}, getItem(k) { return this._d[k] ?? null; }, setItem(k, v) { this._d[k] = String(v); } };
localStorage.setItem('ziwei.partner', JSON.stringify({ date: '1992-03-01', time: '10:00', gender: '女', place: '' }));
store.synBtn.onclick();
const syn = store.synOut.innerHTML;
check(syn.includes('對方年柱 壬申') && syn.includes('落在你的'), `合盤結果：${syn.slice(0, 80)}`);
check(syn.includes('壬干化祿：天梁') && syn.includes('壬干化忌：武曲'), '合盤應列對方天干四化');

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
store.topics.children.find((c) => c.textContent === '流月流日').onclick();
const flowChart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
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
store.schLeap.value = '本月'; store.schTwin.value = '1';
store.schTwin.handlers.change();
check(!store.center.innerHTML.includes('<b>門派</b>'), '回到預設門派後不顯示門派列');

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
check(store.sheetContent.innerHTML.includes('簡少年紫微占卜'), '占卜面板標題缺');
check(store.sheetContent.innerHTML.includes('誠心起卦'), '占卜面板缺起卦按鈕');

// 神煞速查測試
store.date.value = '1990-07-12'; store.time.value = '04:56'; store.gender.value = '男'; store.place.value = '';
store.form.handlers.submit({ preventDefault() {} });
store.shenshaBtn.onclick();
check(store.sheetContent.innerHTML.includes('神煞雜曜與十二神速查'), '神煞速查面板標題缺');
{
  // 命主身主、十二神
  const S = global.Shensha;
  const gc = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { geng: store.geng.value });
  const g = S.twelveGodsOf(gc);
  const gridHtml = () => store.grid.children.map((c) => c.innerHTML).join('');
  check(store.sheetContent.innerHTML.includes('十二神：' + S.TWELVE_GOD_GROUPS.map((x) => g[x.key][0]).join('、')), '速查面板缺子宮十二神');
  check(store.center.innerHTML.includes('<b>命主</b>' + S.mingZhu(gc) + '　<b>身主</b>' + S.shenZhu(gc)), '盤心缺命主身主');
  check(!gridHtml().includes('class="gods"'), '十二神預設不應顯示在宮格');
  store.toggleGodsCb.checked = true; store.toggleGodsCb.onchange();
  check(gridHtml().includes('<span class="gods">' + S.TWELVE_GOD_GROUPS.map((x) => g[x.key][gc.mingIndex]).join(' ')), '開啟後宮格應顯示十二神');
  store.toggleGodsCb.checked = false; store.toggleGodsCb.onchange();
  const T = global.ZiweiTools;
  const lp = gc.palaces[T.laiyinIndex(gc)];
  check(store.center.innerHTML.includes('<b>來因</b>' + lp.name + '（' + lp.gan + lp.zhi + '）'), '盤心缺來因宮');
  check(gridHtml().includes('<i class="laiyin">因</i>'), '宮格缺來因標記');
  const sh = T.selfHuaOf(gc);
  check(!gridHtml().includes('class="selfhua"'), '自化標記預設不顯示');
  store.toggleSelfHuaCb.checked = true; store.toggleSelfHuaCb.onchange();
  check(sh.length > 0 && sh.every((h) => gridHtml().includes(h.star + (h.centripetal ? '向' : '↻') + h.hua)), '開啟後宮格應標示全部自化');
  store.toggleSelfHuaCb.checked = false; store.toggleSelfHuaCb.onchange();
  check(store.sheetContent.innerHTML.includes('在命盤各宮顯示神煞雜曜'), '神煞速查缺顯示開關');
  // 擇日：面板結果與引擎一致，點選切到該日流日盤
  const R = global.Zeri;
  store.zeriBtn.onclick();
  const now = new Date();
  const zd = R.range(gc, 'contract', now.getFullYear(), now.getMonth() + 1, now.getDate(), 30);
  const zb = R.best(zd, 10);
  check(store.sheetContent.innerHTML.includes('📅 擇日') && store.sheetContent.innerHTML.includes('<b>' + zb[0].dateText + '</b>'), '擇日面板應列出最佳日');
  store.zeriEvent.value = 'move'; store.zeriEvent.handlers.change();
  const zm = R.best(R.range(gc, 'move', now.getFullYear(), now.getMonth() + 1, now.getDate(), 30), 10);
  check(store.sheetContent.innerHTML.includes('田宅、命宮、疾厄') && store.sheetContent.innerHTML.includes('<b>' + zm[0].dateText + '</b>'), '換事項應重算');
  store.zeriGo0.onclick();
  check(store.sheetContent.innerHTML.includes('流月／流日／流時') && store.sheetContent.innerHTML.includes(zm[0].dateText), '點擇日結果應開該日流日盤');
}

// 0.21.0：四化追蹤鏈
const T = window.ZiweiTools;
const el = (id) => document.getElementById(id);
store.date.value = '1990-07-12'; store.time.value = '04:56'; store.gender.value = '男'; store.place.value = '';
store.form.handlers.submit({ preventDefault() {} });
const trChart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { geng: store.geng.value });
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
  Z.chartFromSolar({ y: wantHits[0].y, m: wantHits[0].m, d: wantHits[0].d, h: wantHits[0].hour, mi: 30 }, '男').mingIndex]), '點反查結果應排出該盤');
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

console.log(`${fails.length === 0 ? 'PASS' : 'FAIL'}  ${fails.length} problems / ` +
            `${KB.entries.length} KB entries`);
fails.forEach((f) => console.log(' -', f));
process.exit(fails.length ? 1 : 0);
