/**
 * 大量資料回歸（PWA 端，產生並核對 app/fixtures/bulk_regression.json；Dart 端 flutter_app/test/bulk_regression_test.dart 讀同一份）：
 * - CSV 兩批：第一批剛好 1,000 列（單次上限，1,001 列要擋下），第二批 400 列對照已匯入的命盤庫；
 *   含引號、換行、不同日期寫法、不存在的日期、性別錯、同一列重複、同名同生日不同時間、同生辰不同名。
 * - 匯入後的重複群組。
 * - 1,000 張複習卡的進度衝突（較新者勝、同一時間比 canonical、壞卡略過、雙方各缺一部分），保留本機／以匯入為主兩種。
 * - 長整合報告（60 章、十幾萬字）兩端逐字相同（以校驗碼比對）。
 * - PWA 大量命盤備份往返與合併（只在 PWA 端，含筆跡）。
 * 複習卡與報告章節由固定公式產生，Dart 端以同一公式重建，基準檔只存結果。
 * 用法：node bulk_regression_test.mjs [--write]
 */
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const I = require('./chart_import.js'), R = require('./research.js'), B = require('./backup.js'), P = require('./personal_data.js');
const FIX = new URL('../app/fixtures/bulk_regression.json', import.meta.url);
const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const ms = (t0) => Number(process.hrtime.bigint() - t0) / 1e6;

// mulberry32：全程 32 位元整數運算（大數相乘會超出浮點精度而讓亂數退化）
let seed = 20261126;
const rnd = () => {
  seed = (seed + 0x6D2B79F5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const pick = (a) => a[Math.floor(rnd() * a.length)];
const int = (lo, hi) => lo + Math.floor(rnd() * (hi - lo + 1));
const p2 = (v) => String(v).padStart(2, '0');
/** 兩端相同的字串校驗碼（UTF-16 碼元） */
const checksum = (s) => { let h = 0; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 2147483647; return h; };

// ---------------------------------------------------------- 1. CSV
const SURNAMES = ['陳', '林', '黃', '張', '李', '王', '吳', '劉', '蔡', '楊', '歐陽', '司馬'];
const GIVEN = ['怡君', '志明', '雅婷', '冠宇', '淑芬', '建宏', '詩涵', '家豪', '小美', '大同'];
const q = (s) => (/[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s);
const anyTime = () => pick([`${p2(int(0, 23))}:${p2(int(0, 59))}`, `${int(0, 23)}:${p2(int(0, 59))}`]);
function person(i) {
  const kind = rnd();
  const y = int(1930, 2025), m = int(1, 12), d = int(1, 28);
  let date = rnd() < 0.03 ? `${y}.${p2(m)}.${p2(d)}` : pick([`${y}-${p2(m)}-${p2(d)}`, `${y}/${m}/${d}`]);   // 點分隔不支援
  let time = rnd() < 0.3 ? '' : anyTime();
  let gender = pick(['男', '女', 'M', 'F', '男', '女']);
  const name = pick(SURNAMES) + pick(GIVEN) + (rnd() < 0.1 ? ',' + pick(GIVEN) : '');
  if (kind < 0.03) date = `${y}-02-30`;                 // 不存在的日期
  else if (kind < 0.05) gender = '?';                    // 性別錯
  else if (kind < 0.06) date = '';                       // 缺日期
  else if (kind < 0.07) time = '25:61';                  // 時間錯
  const place = rnd() < 0.2 ? '台北' : (rnd() < 0.1 ? '自訂' : '');
  const offset = place === '自訂' ? pick(['UTC+08:00', '+05:30', 'UTC-03:00', '+14:00']) : '';
  const lon = place === '自訂' ? String(int(-1800, 1800) / 10) : '';
  const unknown = time === '' ? '是' : (rnd() < 0.05 ? '是' : '');
  const tags = rnd() < 0.3 ? [pick(['家人', '朋友', '客戶', '名人']), pick(['A', 'B'])].join('|') : '';
  const notes = rnd() < 0.15 ? `第 ${i} 筆\n引號"測試"，逗號` : '';
  return [name, date, time, gender, place, offset, lon, unknown, pick(['', '工作', '親友']), tags, notes];
}
const people = [];
for (let i = 0; i < 1400; i++) {
  const r = rnd();
  if (i > 20 && r < 0.03) people.push(people[int(0, i - 1)]);                       // 同一列再出現
  else if (i > 20 && r < 0.05) {                                                      // 同名同生日、時間不同
    const v = [...people[int(0, i - 1)]]; v[2] = anyTime(); v[7] = ''; people.push(v);
  } else if (i > 20 && r < 0.07) {                                                    // 同生辰、不同名
    const v = [...people[int(0, i - 1)]]; v[0] = pick(SURNAMES) + '另' + pick(GIVEN); people.push(v);
  } else people.push(person(i));
}
const rows = people.map((p) => p.map(q).join(','));
const HEAD = '姓名,出生日期,出生時間,性別,出生地,UTC時差,經度,時辰不詳,分類,標籤,備註';
const BOM = String.fromCharCode(0xFEFF);
const csvOf = (rs) => BOM + [HEAD, ...rs].join('\r\n');
const csv = csvOf(rows.slice(0, 1000)), csv2 = csvOf(rows.slice(1000));
const resolvePlace = (p) => (p === '台北' ? { id: p, name: p } : null);

let overLimit = false;
try { I.preview(csvOf(rows.slice(0, 1001)), [], resolvePlace); } catch (e) { overLimit = /1000/.test(e.message); }
check(overLimit, '單次超過 1,000 列應擋下');

let t0 = process.hrtime.bigint();
const entries = I.preview(csv, [], resolvePlace);
const previewMs = ms(t0);
const valid = entries.filter((e) => e.record).map((e) => [e.line, P.canonical(e.record), e.place ? e.place.id : null]);
const errors = entries.filter((e) => !e.record).map((e) => e.line);
check(entries.length === 1000 && valid.length > 800 && errors.length > 60, `預覽應大多可匯入、也有錯誤列：${valid.length}／${errors.length}`);
check(previewMs < 3000, `1,000 列預覽太慢：${previewMs.toFixed(0)} ms`);

// 預覽已擋下同批重複，通過的列可以直接套用
t0 = process.hrtime.bigint();
const lib = I.apply({ records: [], places: [] }, entries, {});
const applyMs = ms(t0);
check(lib.records.length === valid.length && applyMs < 3000, `套用 ${lib.records.length} 筆：${applyMs.toFixed(0)} ms`);
let again = false;
try { I.apply(lib, entries, {}); } catch (e) { again = true; }
check(again, '同一批再套用一次要擋下');
t0 = process.hrtime.bigint();
const dup = I.duplicates(lib.records);
const dupMs = ms(t0);
check(dupMs < 3000, `重複掃描太慢：${dupMs.toFixed(0)} ms`);
// 群組以成員的（姓名、日期、時間、性別）排序後表示（id 是亂數，不比）
const sig = (r) => [r.name, r.date, r.hourUnknown ? '' : r.time, r.gender].join('|');
const dupGroups = dup.map((g) => g.map(sig).sort().join(' / ')).sort();
check(dupGroups.length >= 10, '應找到重複群組：' + dupGroups.length);

// 第二批對照已匯入的命盤庫：與庫內相同的人標為錯誤，其他可匯入
const entries2 = I.preview(csv2, lib.records, resolvePlace);
const second = entries2.map((e) => [e.line, e.record ? P.canonical(e.record) : null]);
check(entries2.filter((e) => e.error && e.error.startsWith('相同')).length > 0 && entries2.filter((e) => e.record).length > 300,
  '第二批應有可匯入與命盤庫已有的列');

// ---------------------------------------------------------- 2. 複習卡進度衝突（Dart 以同一公式重建）
const card = (k, side) => {
  const tie = k % 7 === 0;                               // 同一時間平手：比 canonical
  const later = side === 'I' ? k % 3 === 0 : k % 3 !== 0;
  const at = new Date(Date.UTC(2026, 0, 1) + k * 3600000 + (tie || !later ? 0 : 60000)).toISOString();
  const c = {
    question: `第 ${k} 題：${side === 'L' ? '本機' : '匯入'}的問題`,
    answer: '答案'.repeat(1 + (k % 5)) + (side === 'I' && k % 11 === 0 ? '（修正）' : ''),
    source: '大耕初階班 p' + (k % 120),
    due: `2026-${p2(1 + (k % 12))}-${p2(1 + (k % 28))}`,
    streak: (k * (side === 'L' ? 3 : 5)) % 6, mistakes: k % 4, attempts: 4 + (k % 9),
    lastResult: ['new', 'correct', 'wrong'][k % 3],
    updatedAt: at,
  };
  if (k % 13 === 0) c.archived = true;
  if (k % 17 === 0) c.customIntervals = [1, 2, 5, 10];
  if (side === 'I' && k % 97 === 0) c.streak = -1;      // 壞卡
  return c;
};
const local = {}, incoming = {};
for (let k = 0; k < 1000; k++) {
  if (k % 10 !== 9) local[R.cardPrefix + 'c' + k] = card(k, 'L');       // 本機缺 1/10
  if (k % 10 !== 8) incoming[R.cardPrefix + 'c' + k] = card(k, 'I');    // 匯入缺 1/10
}
local['other-setting'] = 'L'; incoming['other-setting'] = 'I';
const sideOf = (merged) => Object.fromEntries(Object.keys({ ...local, ...incoming }).sort().map((id) => {
  const v = merged[id];
  return [id, v === undefined ? '-' : P.canonical(v) === P.canonical(local[id]) ? 'L' : P.canonical(v) === P.canonical(incoming[id]) ? 'I' : '?'];
}));
t0 = process.hrtime.bigint();
const keep = sideOf(R.mergeLearning(local, incoming, false));
const over = sideOf(R.mergeLearning(local, incoming, true));
check(ms(t0) < 2000, '複習卡合併太慢');
const cnt = (o, v) => Object.values(o).filter((x) => x === v).length;
check(cnt(keep, '?') === 0 && cnt(keep, 'I') > 200 && cnt(keep, 'L') > 200, `保留本機：L ${cnt(keep, 'L')} I ${cnt(keep, 'I')}`);
check(keep['other-setting'] === 'L' && over['other-setting'] === 'I', '非卡片的設定依合併方式');

// ---------------------------------------------------------- 3. 長整合報告（Dart 以同一公式重建）
const reportRecord = { name: '長報告測試', date: '1990-07-12', time: '04:56', gender: '男', place: '台北', hourUnknown: false };
const chapters = Array.from({ length: 60 }, (_, k) => `【第 ${k + 1} 章】\n` + ('宮位、星曜與四化的整理內容。'.repeat(40 + (k % 20)) + '\n').repeat(3)).concat(['  ', '']);
const reportText = R.report(reportRecord, 2026, chapters, false);
const reportMasked = R.report({ ...reportRecord, hourUnknown: true }, 2026, chapters, true);
check(reportText.length > 100000 && !reportMasked.includes('1990-07-12'), '報告長度與遮蔽：' + reportText.length);

// ---------------------------------------------------------- 4. PWA 大量命盤備份往返與合併（只在 PWA 端）
const pwaRecords = lib.records.map((r, k) => ({
  date: r.date, time: r.time, gender: r.gender, place: '', year: '2026', saved: true, name: r.name, tags: r.tags || [],
  ...(k % 50 === 0 ? { annotations: { v: 1, strokes: [{ k: 'pen', c: '#d32f2f', w: 0.007, p: Array.from({ length: 300 }, (_, j) => [j / 300, 0.5]) }] } } : {}),
}));
const snap = { history: pwaRecords, school: {}, extra: {} };
t0 = process.hrtime.bigint();
const text = JSON.stringify(B.toBackup(snap, new Date('2026-11-26T00:00:00Z')));
const back = B.parseBackup(text);
const backupMs = ms(t0);
check(backupMs < 5000, `備份往返太慢：${backupMs.toFixed(0)} ms`);
check(back.kind === 'full' && back.records.length === pwaRecords.length, `完整備份筆數：${back.records && back.records.length}／${pwaRecords.length}`);
check(back.records.filter((r) => r.annotations).length === pwaRecords.filter((r) => r.annotations).length, '備份保留筆跡');
t0 = process.hrtime.bigint();
const m1 = B.merge(snap, back, {});
const m2 = B.merge({ ...snap, history: pwaRecords.slice(0, 100) }, back, { overwrite: true });
const m3 = B.merge(m1, back, {});
const mergeMs = ms(t0);
check(mergeMs < 5000, `合併太慢：${mergeMs.toFixed(0)} ms`);
// PWA 一組生辰只存一筆：同生辰不同名的會併成一筆
const births = new Set(pwaRecords.map((r) => [r.date, r.time, r.gender, r.place].join('|'))).size;
check(m1.history.length === births, `合併後筆數＝不重複生辰：${m1.history.length}／${births}`);
check(m2.history.length === m1.history.length && m3.history.length === m1.history.length, `部分本機合併、重複合併筆數一致：${m2.history.length}／${m3.history.length}`);
check(m1.history.filter((r) => r.annotations).length >= pwaRecords.filter((r) => r.annotations).length - 1, '合併保留筆跡');

// ---------------------------------------------------------- 基準檔（Dart 端對照）
const got = {
  csv, csv2,
  preview: { valid, errors },
  second,
  dupGroups,
  learning: { keep, over },
  report: { length: reportText.length, checksum: checksum(reportText), maskedLength: reportMasked.length, maskedChecksum: checksum(reportMasked),
    head: reportText.slice(0, 120) },
};
if (process.argv.includes('--write')) writeFileSync(FIX, JSON.stringify(got) + '\n');
const want = JSON.parse(readFileSync(FIX, 'utf8'));
check(JSON.stringify(got) === JSON.stringify(want), '大量資料結果與基準檔不同（改了請 --write 並確認）');

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log(`PASS 大量資料回歸 ${n} 項（CSV ${entries.length}＋${entries2.length} 列：可匯入 ${valid.length}、錯誤 ${errors.length}、重複群組 ${dupGroups.length}；` +
  `複習卡 ${Object.keys(keep).length}；報告 ${reportText.length} 字；備份 ${pwaRecords.length} 筆 ${(text.length / 1024).toFixed(0)} KB）` +
  ` 預覽 ${previewMs.toFixed(0)}ms 套用 ${applyMs.toFixed(0)}ms 重複 ${dupMs.toFixed(0)}ms 備份 ${backupMs.toFixed(0)}ms 合併 ${mergeMs.toFixed(0)}ms`);
