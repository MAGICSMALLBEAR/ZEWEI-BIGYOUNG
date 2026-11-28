// mobile/chart_ocr_test.mjs - 他家命盤文字解析單元測試（與 flutter_app/test/chart_ocr_parser_test.dart 對應）
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const SS = require('./shensha.js');
const C = require('./chart_ocr.js');

let fails = 0;
function assert(cond, msg) {
  if (!cond) { console.error('FAIL:', msg); fails++; }
}
const msgs = (res) => res.checks.map((c) => c.message).join('\n');
const pad = (n) => String(n).padStart(2, '0');

/** 用本 App 排盤後，仿他家軟體中宮的寫法產生文字 */
function centerText(y, m, d, h, mi, g, lunarGzOnly) {
  const c = Z.chartFromSolar({ y, m, d, h, mi }, g);
  const l = c.lunar, gz = Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi];
  const ming = c.palaces[c.mingIndex];
  return '姓名：測試\n' +
    '陽曆：' + y + '年' + m + '月' + d + '日 ' + pad(h) + ':' + pad(mi) + '\n' +
    '農曆：' + (lunarGzOnly ? gz : l.year) + '年' + (l.isLeap ? '閏' : '') + C.lunarMonthName(l.month) + C.lunarDayName(l.day) + ' ' + Z.ZHI[c.hourZhi] + '時\n' +
    (c.yearGan % 2 === 0 ? '陽' : '陰') + g + '　' + c.bureau + '\n' +
    '命主：' + SS.mingZhu(c) + '　身主：' + SS.shenZhu(c) + '\n' +
    '命宮：' + ming.gan + ming.zhi;
}
const parseRes = (text, opts) => C.resolve(C.parse(text), opts);

console.log('--- 測試他家命盤文字解析 (ChartOcr) ---');

// ── 欄位讀取
{
  const r = C.parse(centerText(1990, 7, 12, 4, 56, '男'));
  assert(JSON.stringify(r.solar.value) === JSON.stringify({ y: 1990, m: 7, d: 12 }), '國曆應為 1990-07-12');
  assert(r.clock.value[0] === 4 && r.clock.value[1] === 56, '時間應為 04:56');
  assert(r.hourZhi.value === 2, '時辰應為寅');
  assert(r.gender.value === '男' && !r.gender.inferred, '性別應明確讀到男');
  assert(r.yinYang === '陽', '應讀到陽男');
  assert(r.lunar.value.year === 1990, '農曆年應為 1990');
  assert(r.bureau && r.mingZhu && r.shenZhu && r.mingZhi != null, '應讀到五行局、命主身主、命宮');
  assert(r.name === '測試', '應讀到姓名');
}
{
  const r = C.parse('国历：民国７９年７月１２日　０４：５６　坤造');
  assert(r.solar.value.y === 1990 && r.solar.value.d === 12, '全形數字、簡體字、民國年');
  assert(r.clock.value[0] === 4 && r.clock.value[1] === 56, '全形冒號時間');
  assert(r.gender.value === '女', '坤造應為女');
}
assert(C.parse('國曆 1990/7/12 04:56 乾造\n子女宮 天機 太陰\n夫妻宮').gender.value === '男', '子女宮不應讓性別被判成女');
assert(C.parse('國曆 1990/7/12 04:56\n子女宮 天機').gender === null, '只有宮名裡的女字不能推測性別');
{
  const r = C.parse('國曆 1990/7/12 乾造 女命');
  assert(r.gender === null && r.notes.join('').includes('矛盾'), '性別矛盾時不猜');
}
assert(C.parse('國曆 1990/7/12 太陰女').yinYang === null, '太陰女不算陰女');
assert(C.parse('農曆 1990年五月二十日 已時').hourZhi.value === 5, '已時應修正為巳時');
assert(C.parse('農曆 1990年五月二十日 戍時').hourZhi.value === 10, '戍時應修正為戌時');
{
  const r = C.parse('農曆 1990年五月二十日 晚子時');
  assert(r.hourZhi.value === 0 && r.lateZi, '晚子時');
}
{
  const l = (s) => C.parse(s).lunar.value;
  assert(l('農曆 1990年正月初十').month === 1 && l('農曆 1990年正月初十').day === 10, '正月初十');
  assert(l('農曆 1990年冬月廿三').month === 11 && l('農曆 1990年冬月廿三').day === 23, '冬月廿三');
  assert(l('農曆 1990年臘月三十').day === 30, '臘月三十');
  const leap = l('農曆 庚午年閏五月十五日');
  assert(leap.leap && leap.year === null && leap.yearGz === '庚午', '閏月與干支年');
  assert(l('農曆：79年5月20日').year === 1990, '民國年農曆');
}
assert(C.parse('國曆 1990/7/12 水2局').bureau === '水二局', '五行局數字寫法');
{
  const bad = C.parse('國曆 1990/7/12 水三局');
  assert(bad.bureau === null && bad.notes.join('').includes('不是有效的五行局'), '無效五行局');
}

// ── 換算與驗證
{
  const res = parseRes(centerText(1990, 7, 12, 4, 56, '男'));
  assert(res.ready && !res.hasErrors && res.verified, '完整中宮文字應驗證通過\n' + msgs(res));
  assert(res.date.y === 1990 && res.date.m === 7 && res.date.d === 12 && res.hour === 4 && res.minute === 56, '完整中宮文字的日期時間');
}
for (const [y, m, d, h, g] of [[1985, 10, 28, 15, '女'], [2001, 2, 3, 9, '男'], [1977, 12, 31, 0, '女'], [1966, 4, 18, 21, '男']]) {
  const res = parseRes(centerText(y, m, d, h, 30, g));
  assert(res.verified && !res.hasErrors, `${y}-${m}-${d} ${h}:30 ${g} 來回驗證\n` + msgs(res));
}
{
  const res = parseRes(centerText(1990, 7, 12, 4, 56, '男').replace('1990年7月12日', '1990年7月13日'));
  assert(res.checks.some((c) => c.title === '國農曆驗算' && c.level === 'error'), '國曆看錯應報錯');
}
{
  const res = parseRes(centerText(1990, 7, 12, 4, 56, '男', true));
  assert(!res.hasErrors && res.checks.some((c) => c.message.includes('推定為 1990 年')), '干支年依國曆定年\n' + msgs(res));
}
{
  const res = parseRes('農曆 庚午年五月二十日 寅時 乾造');
  assert(res.date === null && res.hasErrors, '只有干支年沒有國曆要報錯');
}
{
  const res = parseRes('農曆 1990年五月二十日 寅時 乾造');
  const l = Z.toLunar(res.date);
  assert(l.year === 1990 && l.month === 5 && l.day === 20 && !l.isLeap && res.hour === 4, '只有農曆換算國曆');
  assert(res.checks.some((c) => c.message.includes('只辨識到寅時')), '只有時辰時提示');
}
{
  const ok = parseRes('國曆 1990/7/12 15:42 申時 女命');
  assert(ok.hour === 15 && ok.minute === 42, '時間與時辰一致時保留原時間');
  const res = parseRes('國曆 1990/7/12 15:42 (酉時) 女命');
  assert(res.hour === 18 && res.checks.some((c) => c.level === 'warn' && c.message.includes('真太陽時')), '時間與時辰不一致時採用時辰');
}
assert(parseRes('國曆 1990/7/12 子時 男命').hour === 0, '單寫子時排 0 點');
assert(parseRes('國曆 1990/7/12 晚子時 男命').hour === 23, '晚子時排 23 點');
{
  let noLeap = 1;
  while (Z.leapMonthOf(1990) === noLeap) noLeap++;
  const res = parseRes('農曆 1990年閏' + noLeap + '月初一 寅時 男命');
  assert(res.checks.some((c) => c.title === '閏月' && c.level === 'error'), '不存在的閏月要報錯');
}
{
  const res = parseRes('國曆 1990/7/12');
  assert(res.gender === null && res.hour === null && !res.ready, '沒有性別時辰不填預設值');
  const picked = parseRes('國曆 1990/7/12', { gender: '女', hourZhi: 3 });
  assert(picked.ready && picked.hour === 6, '手動選性別與時辰後可套用');
}
{
  const noHour = centerText(1990, 7, 12, 4, 56, '男').replace(/ \d\d:\d\d/, '').replace(/ .時/, '');
  const r = C.parse(noHour);
  assert(r.clock === null && r.hourZhi === null, '去掉時間後應讀不到時辰');
  assert(C.resolve(r).candidateZhi.includes(2), '沒寫時辰時依盤面反推出寅時');
}
{
  const res = parseRes(centerText(1990, 7, 12, 4, 56, '男').replace('04:56', '08:56').replace('寅時', '辰時'));
  assert(!res.verified && res.candidateZhi.includes(2) && res.checks.some((c) => c.title === '時辰反推'), '時辰看錯時列出相符時辰');
}
{
  // 2023 年正月初一（1/22）在立春（2/4）之前：1/30 出生兩種換年規則的年干支不同
  const school = Z.schoolFrom({ yearSwitch: '立春' });
  const c = Z.chartFromSolar({ y: 2023, m: 1, d: 30, h: 10, mi: 0 }, '男', school);
  const def = Z.chartFromSolar({ y: 2023, m: 1, d: 30, h: 10, mi: 0 }, '男');
  assert(def.yearGan !== c.yearGan, '測試日期的兩種換年規則應不同');
  const text = '國曆 2023/1/30 10:00 男命 ' + Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi] + '年 ' + c.bureau + ' 命主：' + SS.mingZhu(c) + ' 身主：' + SS.shenZhu(c);
  const res = parseRes(text);
  assert(!res.verified && res.checks.some((x) => x.title === '門派差異' && x.message.includes('立春')), '應辨識出他家用立春換年\n' + msgs(res));
  assert(parseRes(text, { school: { yearSwitch: '立春' } }).verified, '改用立春設定後應驗證通過');
}
{
  const res = parseRes('陽曆 1990/7/12 04:56 農曆 庚午年五月二十日 寅時 乾造');
  const c = res.checks.find((x) => x.title === '國農曆驗算');
  assert(c && c.level === 'warn' && c.message.includes('少了「閏」字'), '漏了閏字應警告而非報錯');
  assert(res.date.y === 1990 && res.date.m === 7 && res.date.d === 12, '漏閏字時以國曆為準');
}
{
  const res = parseRes(C.SAMPLE);
  assert(res.verified && !res.hasErrors, '範例文字應與本 App 排盤一致\n' + msgs(res));
}

// ── Dart 與 PWA 範例一致
{
  const fs = require('node:fs');
  const dart = fs.readFileSync(new URL('../flutter_app/lib/chart_ocr_ui.dart', import.meta.url), 'utf8');
  const m = /static const sample = ([\s\S]*?);\n/.exec(dart);
  const dartSample = m ? [...m[1].matchAll(/'([^']*)'/g)].map((x) => x[1]).join('').replace(/\\n/g, '\n') : '';
  assert(dartSample === C.SAMPLE, 'App 與 PWA 的範例文字應相同');
}

// ── AI 看圖辨識（與 Dart「AI 看圖辨識」測試對應）
{
  const aiJson = (c, center, override) => JSON.stringify({
    center: center || '',
    palaces: c.palaces.map((p) => ({
      branch: p.zhi,
      name: p.index === c.mingIndex ? '命宮' : (p.index === c.shenIndex ? p.name + '・身' : p.name + '宮'),
      stars: (override && override[p.index]) || p.stars.filter((s) => Z.MAIN_STARS.includes(s)),
    })),
    unreadable: '',
  });
  const c = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
  const ai = C.parseAiJson('以下是結果：\n```json\n' + aiJson(c, '阳历：1990年7月12日 04:56') + '\n```');
  assert(ai.center === '阳历：1990年7月12日 04:56', 'AI 照抄的文字原樣保留');
  assert(JSON.stringify(C.parse(ai.center).solar.value) === JSON.stringify({ y: 1990, m: 7, d: 12 }), 'AI 照抄的文字可解析');
  assert(Object.keys(ai.palaceMainStars).length === 12 && Object.values(ai.palaceMainStars).reduce((n, l) => n + l.length, 0) === 14, '十二宮十四主星');
  assert(ai.mingZhi === c.mingIndex && ai.shenZhi === c.shenIndex && ai.notes.length === 0, '命宮、身宮位置');
  const extra = C.parseAiJson(JSON.stringify({ center: '', palaces: [
    { branch: '庚辰', name: '兄弟', stars: ['七殺', '火星', '紫微'] }, { branch: '辰', name: '重複', stars: ['天機'] },
    { branch: '？', name: '看不出', stars: ['天同'] }], unreadable: '右下角模糊' }));
  assert(Object.keys(extra.palaceMainStars).length === 0 && extra.notes.join('').includes('同一個地支') && extra.notes.join('').includes('右下角模糊'),
    '同一地支兩格不比對、看不出地支不列、看不清楚的提示');
  let threw = false;
  try { C.parseAiJson('抱歉，我看不懂'); } catch (e) { threw = true; }
  assert(threw, '不是 JSON 要丟出錯誤');

  const text = '國曆 1990/7/12 04:56 乾造';
  const ok = C.resolve(C.withAi(C.parse(text), C.parseAiJson(aiJson(c))));
  assert(ok.verified && ok.checks.find((x) => x.title === '盤面驗證').message.includes('各宮主星'), '各宮主星一致時驗證通過\n' + msgs(ok));
  const wrongIdx = c.palaces.find((p) => p.stars.some((s) => Z.MAIN_STARS.includes(s))).index;
  const bad = C.resolve(C.withAi(C.parse(text), C.parseAiJson(aiJson(c, '', { [wrongIdx]: ['天梁', '天機'] }))));
  assert(!bad.verified && bad.checks.some((x) => x.message.includes(Z.ZHI[wrongIdx] + '宮主星')), '看錯一宮要報出哪一宮');
  const noHour = C.resolve(C.withAi(C.parse('國曆 1990/7/12 乾造'), C.parseAiJson(aiJson(c))));
  assert(noHour.candidateZhi.includes(2), '沒寫時辰時靠十二宮主星反推\n' + msgs(noHour));

  // App 與 PWA 的看圖指示逐字相同
  const dart = require('node:fs').readFileSync(new URL('../flutter_app/lib/chart_ocr_parser.dart', import.meta.url), 'utf8');
  const m = /const chartAiPrompt = '''([\s\S]*?)''';/.exec(dart);
  assert(m && m[1] === C.AI_PROMPT, 'App 與 PWA 的 AI 看圖指示應逐字相同');
}

if (fails) {
  console.error(`\n${fails} 項失敗`);
  process.exit(1);
}
console.log('PASS: 所有 ChartOcr 他家命盤解析測試全部通過！');
