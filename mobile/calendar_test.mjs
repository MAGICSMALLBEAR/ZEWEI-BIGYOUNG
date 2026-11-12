/**
 * 紫微流日運勢日曆單元測試
 * 用法: node calendar_test.mjs
 */
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const Cal = require('./calendar.js');

const fails = [];
const check = (cond, msg) => { if (!cond) fails.push(msg); };

// 測試範例盤 1990-07-12 04:56 男命，檢視 2026 年 11 月
const chart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男', { leap: '本月' });
const days = Cal.buildMonthDays(chart, 2026, 11);

// 2026-11-01 是週日 (getDay = 0)，所以前面有 0 個 null，該月有 30 天
const validDays = days.filter((d) => d != null);
check(validDays.length === 30, `2026 年 11 月應有 30 天，實得 ${validDays.length}`);

// 檢查第 15 天 (2026-11-15)
const d15 = validDays.find((d) => d.solarDay === 15);
check(d15 != null, '應有 11 月 15 日');
check(d15.solarYear === 2026 && d15.solarMonth === 11 && d15.solarDay === 15, '日期對應錯誤');
check(d15.dayPeriod != null, '流日運限物件缺失');
check(d15.luStar && d15.quanStar && d15.keStar && d15.jiStar, '今日流日四化未全部得出');
check(d15.displayPalaceName, '疊宮名稱缺失');
check(d15.hours.length === 12, `十二時辰走勢應 12 個，實得 ${d15.hours.length}`);
check(d15.hours[0].zhiChar === '子' && d15.hours[11].zhiChar === '亥', '時辰地支順序錯誤');
check(d15.advice.includes('流日命宮疊'), '今日宜忌指引缺失');

if (fails.length) {
  console.error(`FAIL: ${fails.length} 項失敗：\n${fails.join('\n')}`);
  process.exit(1);
} else {
  console.log('PASS 紫微流日運勢日曆測試全數通過');
}
