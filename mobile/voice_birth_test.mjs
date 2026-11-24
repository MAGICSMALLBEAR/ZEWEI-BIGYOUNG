// mobile/voice_birth_test.mjs - 語音與自然語言生辰解析器單元測試
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);

const VoiceBirth = require('./voice_birth.js');

let fails = 0;
function assert(cond, msg) {
  if (!cond) {
    console.error('FAIL:', msg);
    fails++;
  }
}

console.log('--- 測試自然語言生辰解析器 (VoiceBirth) ---');

// 1. 標準國語西元測試
const r1 = VoiceBirth.parse('1990年7月12日清晨4點56分男');
assert(r1.isValid, 'r1 應為合法');
assert(r1.year === 1990, 'r1 出生年應為 1990');
assert(r1.month === 7, 'r1 出生月應為 7');
assert(r1.day === 12, 'r1 出生日應為 12');
assert(r1.hour === 4, 'r1 出生時應為 4');
assert(r1.minute === 56, 'r1 出生分應為 56');
assert(r1.gender === '男', 'r1 性別應為男');
console.log('✓ 標準國語西元測試通過');

// 2. 民國年與地支時辰測試
const r2 = VoiceBirth.parse('民國80年5月20日辰時女');
assert(r2.isValid, 'r2 應為合法');
assert(r2.year === 1991, 'r2 出生年應為 1991 (民國80)');
assert(r2.month === 5, 'r2 出生月應為 5');
assert(r2.day === 20, 'r2 出生日應為 20');
assert(r2.hour === 8, 'r2 辰時應對應 8 點');
assert(r2.gender === '女', 'r2 性別應為女');
console.log('✓ 民國年與地支時辰測試通過');

// 3. 農曆轉公曆換算測試
// 農曆 1985 年八月十五
const r3 = VoiceBirth.parse('農曆1985年八月十五午時男');
assert(r3.isValid, 'r3 應為合法');
assert(r3.isLunar === true, 'r3 應為農曆換算');
assert(r3.year === 1985, 'r3 公曆換算年應為 1985');
assert(r3.month === 9 && r3.day === 29, 'r3 農曆八月十五對應公曆 9月29日');
assert(r3.hour === 12, 'r3 午時對應 12 點');
console.log('✓ 農曆公曆換算測試通過');

// 4. 台語特徵字與時辰測試
const r4 = VoiceBirth.parse('千九百九十年七月十二下晡四點半查某');
assert(r4.isValid, 'r4 應為合法');
assert(r4.year === 1990, 'r4 出生年應為 1990 (千九百九十)');
assert(r4.month === 7, 'r4 出生月應為 7');
assert(r4.day === 12, 'r4 出生日應為 12');
assert(r4.hour === 16, 'r4 下晡四點應為 16 點');
assert(r4.minute === 30, 'r4 半應為 30 分');
assert(r4.gender === '女', 'r4 查某應為女');
console.log('✓ 台語特徵字與時間測試通過');

// 5. 英文格式測試
const r5 = VoiceBirth.parse('July 12 1990 4:56 am female');
assert(r5.isValid, 'r5 應為合法');
assert(r5.year === 1990, 'r5 出生年應為 1990');
assert(r5.month === 7, 'r5 出生月應為 7');
assert(r5.day === 12, 'r5 出生日應為 12');
assert(r5.hour === 4 && r5.minute === 56, 'r5 時間應為 04:56');
assert(r5.gender === '女', 'r5 性別應為女');
console.log('✓ 英文格式測試通過');

// 6. 不完整生辰與缺失欄位診斷測試
const r6 = VoiceBirth.parse('1990年7月 男');
assert(!r6.isValid, 'r6 缺少日，不應為合法');
assert(r6.missingFields.includes('出生日'), 'r6 缺失欄位應包含出生日');
assert(r6.diagnosticMessage.includes('出生日'), 'r6 診斷訊息應指出缺少出生日');
console.log('✓ 缺失欄位診斷測試通過');

if (fails === 0) {
  console.log('\nPASS: 所有 VoiceBirth 自然語言解析測試全部通過！');
} else {
  console.error(`\nFAIL: 共有 ${fails} 個測試失敗！`);
  process.exit(1);
}
