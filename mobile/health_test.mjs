/**
 * 簡少年全息身心健康對照單元測試
 * 用法: node health_test.mjs
 */
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const Health = require('./health.js');

const fails = [];
const check = (cond, msg) => { if (!cond) fails.push(msg); };

// 1. 12 地支全息部位定義完整性
check(Object.keys(Health.BODY_MAPPING).length === 12, '應有 12 地支部位定義');
for (let z = 0; z < 12; z++) {
  const m = Health.BODY_MAPPING[z];
  check(m && m.part && m.organs && m.element && m.advice, `地支 ${z} 部位定義缺漏`);
}

// 2. 測試範例盤 1990-07-12 04:56 男命
const chart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' });
const res = Health.analyzeHealth(chart);

check(res != null, '健康分析不應為空');
check(res.bodyList.length === 12, `全息部位應 12 宮，實得 ${res.bodyList.length}`);
check(res.healthPalaceIdx >= 0 && res.healthPalaceIdx < 12, '疾厄宮 index 異常');
check(res.healthPalace.name === '疾厄', '找到的疾厄宮名稱應為疾厄');

// 庚年：天同化忌或太陽化忌（視門派，1990 為庚午年，四化中必有忌）
check(res.jiPalaceIdx >= 0, '應能找出化忌所在宮位');
check(res.jiStar !== '', '化忌星曜不應為空');
const jiItem = res.bodyList.find((b) => b.isJi);
check(jiItem && jiItem.zhiIndex === res.jiPalaceIdx, '化忌標記應與 jiPalaceIdx 一致');

// 疾厄宮標記
const healthItem = res.bodyList.find((b) => b.isHealth);
check(healthItem && healthItem.zhiIndex === res.healthPalaceIdx, '疾厄宮標記應與 healthPalaceIdx 一致');

if (fails.length) {
  console.error(`FAIL: ${fails.length} 項失敗：\n${fails.join('\n')}`);
  process.exit(1);
} else {
  console.log('PASS 簡少年全息身心健康對照測試全數通過');
}
