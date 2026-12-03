import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const VB = require('./voice_birth.js');
const CL = require('./chart_list.js');

// 1. 無效國曆日期與越界時辰攔截
const badDates = [
  [2000, 2, 30], [2023, 2, 29], [1900, 2, 29], [2100, 2, 29],
  [2024, 4, 31], [2024, 0, 10], [2024, 13, 1], [2024, 1, 0],
  [1599, 12, 31], [2601, 1, 1],
];
for (const [y, m, d] of badDates) {
  assert.equal(Z.isValidSolarDate(y, m, d), false, `${y}-${m}-${d} 應為無效`);
  assert.throws(() => Z.chartFromSolar({ y, m, d, h: 12, mi: 0 }, '男'));
}
assert.throws(() => Z.toLunar({ y: 2000, m: 2, d: 30 }));
assert.throws(() => Z.toLunar({ y: 2023, m: 2, d: 29 }));
assert.throws(() => Z.hourZhi(-1));
assert.throws(() => Z.hourZhi(24));

// 2. 合法閏年與上下界
for (const y of [1600, 2000, 2024, 2400]) {
  assert.equal(Z.isValidSolarDate(y, 2, 29), true);
  assert.equal(Z.chartFromSolar({ y, m: 2, d: 29, h: 23, mi: 30 }, '男').palaces.length, 12);
}
assert.equal(Z.chartFromSolar({ y: 1600, m: 1, d: 1, h: 0, mi: 0 }, '女').palaces.length, 12);
assert.equal(Z.chartFromSolar({ y: 2600, m: 12, d: 31, h: 23, mi: 59 }, '女').palaces.length, 12);

// 3. 語音與命例清單解析器拒絕無效國曆日期
const v1 = VB.parse('2000年2月30日 下午3點 男');
assert.equal(v1.isValid, false);
assert.equal(v1.dateString, null);
const v2 = VB.parse('2023年2月29日 早上8點 女');
assert.equal(v2.isValid, false);
assert.equal(CL.parseYmd('2000-02-30'), null);
assert.equal(CL.parseYmd('1599-12-31'), null);
assert.deepEqual(CL.parseYmd('2024-02-29'), { y: 2024, m: 2, d: 29 });

// 4. 早子 (00:00) vs 晚子 (23:59) 跨日／跨年／除夕矩陣
const c0 = Z.chartFromSolar({ y: 2024, m: 2, d: 29, h: 0, mi: 0 }, '男', { lateZi: '隔日' });
const cNext = Z.chartFromSolar({ y: 2024, m: 2, d: 28, h: 23, mi: 59 }, '男', { lateZi: '隔日' });
const cSame = Z.chartFromSolar({ y: 2024, m: 2, d: 28, h: 23, mi: 59 }, '男', { lateZi: '當日' });
assert.deepEqual(cNext.lunar, c0.lunar);
assert.notEqual(cSame.lunar.day, c0.lunar.day);

const f28 = Z.chartFromSolar({ y: 2023, m: 2, d: 28, h: 23, mi: 30 }, '女', { lateZi: '隔日' });
const m01 = Z.chartFromSolar({ y: 2023, m: 3, d: 1, h: 0, mi: 30 }, '女', { lateZi: '隔日' });
assert.deepEqual(f28.lunar, m01.lunar);

const eveNext = Z.chartFromSolar({ y: 2024, m: 2, d: 9, h: 23, mi: 30 }, '男', { lateZi: '隔日' });
const eveSame = Z.chartFromSolar({ y: 2024, m: 2, d: 9, h: 23, mi: 30 }, '男', { lateZi: '當日' });
assert.equal(eveNext.lunar.year, 2024);
assert.equal(eveNext.lunar.month, 1);
assert.equal(eveNext.lunar.day, 1);
assert.equal(eveSame.lunar.year, 2023);
assert.equal(eveSame.lunar.month, 12);

console.log('calendar_bounds_test.mjs: ALL PASS');
