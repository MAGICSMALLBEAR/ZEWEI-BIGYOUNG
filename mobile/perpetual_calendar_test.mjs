import { existsSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const A = require('./almanac.js');
A.load(JSON.parse(readFileSync(new URL('./almanac.json', import.meta.url), 'utf8')));
const PC = require('./perpetual_calendar.js');

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };

// 2024-01-01 基準日（農曆癸卯年十一月二十、甲子日、天赦日、畢月烏、建日、沖馬煞南）
const d2024 = PC.dayInfo(2024, 1, 1);
check(d2024.lunar.year === 2023 && d2024.lunar.month === 11 && d2024.lunar.day === 20, '2024-01-01 農曆應為 2023-11-20');
check(d2024.dayGz === '甲子', '2024-01-01 應為甲子日');
check(d2024.isTianShe, '2024-01-01 冬甲子應為天赦日');
check(d2024.mansionName === '畢月烏', '2024-01-01 二十八宿應為畢月烏');
check(d2024.almanac && d2024.almanac.zhiXing === '建' && d2024.almanac.chong === '沖馬', '2024-01-01 黃曆應為建日沖馬');
check(d2024.hours.length === 12 && d2024.hours[0].ganZhi === '甲子', '甲子日五鼠遁子時應為甲子');

// 2026 年 24 節氣
const terms2026 = PC.yearSolarTerms(2026);
check(terms2026.length === 24, '2026 年應有 24 個節氣');
check(terms2026.filter((t) => t.isJie).length === 12, '2026 年應有 12 個換月節');

// 立春前後雙軌干支差異（2026-02-03 乙丑日 vs 立春 2026-02-04 丙寅日，皆在春節 2026-02-17 前）
const feb3 = PC.dayInfo(2026, 2, 3);
const feb4 = PC.dayInfo(2026, 2, 4);
check(feb3.baziYearGz === '乙巳' && feb3.lunarYearGz === '乙巳', '立春前兩軌皆乙巳');
check(feb4.baziYearGz === '丙午' && feb4.lunarYearGz === '乙巳', '立春當天八字軌換丙午、農曆軌仍乙巳');
check(feb4.termToday && feb4.termToday.name === '立春', '2026-02-04 應標記立春');

// 國農曆雙向換算（含閏月）
const sLeap = Z.solarFromLunar(2023, 2, 15, true);
const backLeap = Z.toLunar(sLeap);
check(backLeap.year === 2023 && backLeap.month === 2 && backLeap.day === 15 && backLeap.isLeap, '2023 閏二月十五往返換算');

// 月曆格、生肖年齡表、天數計算、黃曆找吉日、干支反查、ICS
const grid = PC.monthGrid(2026, 11);
check(grid.filter(Boolean).length === 30, '2026-11 應有 30 天');
check(PC.zodiacAgeTable(2026, 10)[0].xuAge === 1 && PC.zodiacAgeTable(2026, 10)[0].year === 2026, '生肖年齡表第 1 筆為虛歲 1 歲');
check(PC.daysBetween(2026, 1, 1, 2026, 1, 11) === 10, 'daysBetween 應為 10');
const hits = PC.searchAuspiciousDays({ startY: 2026, startM: 1, startD: 1, spanDays: 60, almanac: A, huangDaoOnly: true });
check(hits.length > 0 && hits.every((h) => h.isHuangDao), '黃曆找吉日應僅回傳黃道日');
const gzHits = PC.searchByGanzhi({ startYear: 2024, endYear: 2024, dayGz: '甲子' });
check(gzHits.some((h) => h.dateText === '2024-01-01'), '干支反查應能找到 2024-01-01 甲子日');
const ics = PC.buildTermsIcs(2026);
check(ics.includes('BEGIN:VCALENDAR') && ics.includes('立春') && ics.includes('天赦日'), '.ics 應包含節氣與天赦日');

// 24 節氣風景與三候中繼資料
check(PC.SOLAR_TERM_META.length === 24, '應有 24 個節氣風景中繼資料');
for (let i = 0; i < 24; i++) {
  const meta = PC.solarTermMeta(i);
  check(meta.hous.length === 3 && meta.houIcons.length === 3, '節氣三候與圖示應為 3 項：' + meta.name);
  check(existsSync(new URL('./solar_terms/' + meta.file, import.meta.url)), '缺少節氣風景圖：' + meta.file);
}
check(PC.solarTermMeta(21).file === '01_lichun.webp', '立春對應 01_lichun.webp');
check(PC.solarTermMeta(0).file === '04_chunfen.webp', '春分對應 04_chunfen.webp');
check(PC.solarTermMeta(18).file === '22_dongzhi.webp', '冬至對應 22_dongzhi.webp');
check(PC.houIndexOf(0) === 0 && PC.houIndexOf(5) === 1 && PC.houIndexOf(10) === 2, '三候分段應為 0/5/10 天');
check(PC.termProgressRatio(0, 15) === 0 && Math.abs(PC.termProgressRatio(5, 10) - 1 / 3) < 1e-6, '節氣進度比計算正確');
check(PC.normalizeSolarBannerMode('minimal') === 'minimal' && PC.normalizeSolarBannerMode('off') === 'off' && PC.normalizeSolarBannerMode('bad') === 'full', '背景顯示模式正規化正確');

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 萬年曆 ' + n + ' 項');
