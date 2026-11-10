// mobile/v020_features_test.mjs
import assert from 'node:assert';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const Shensha = require('./shensha.js');
const FortuneCurve = require('./fortune_curve.js');
const Divination = require('./divination.js');

console.log('Testing Shensha (神煞雜曜)...');
// 測試範例盤：簡少年範例盤 1976 丙辰 7 15 午時
// 公曆 1976/8/10 12:00
const c1 = Z.chartFromSolar({ y: 1976, m: 8, d: 10, h: 12, mi: 0 }, '男');
const sp1 = Shensha.shenshaByPalace(c1);
assert.strictEqual(sp1.length, 12);
// 檢查辰宮 (index 4) 是否有華蓋
assert.ok(sp1[4].includes('華蓋'), '辰宮應有華蓋');
// 檢查 33 顆雜曜全部安放
const totalStars = sp1.reduce((acc, cur) => acc + cur.length, 0);
assert.strictEqual(totalStars, 33, '總共應有 33 顆神煞雜曜');
console.log('PASS Shensha 33 顆神煞雜曜測試通過');

console.log('Testing FortuneCurve (一生大運走勢)...');
const fc = FortuneCurve.evaluate(c1);
assert.ok(fc.decadePoints.length >= 8, '應有至少 8 個大限');
assert.ok(fc.annualPoints.length >= 8, '應有流年微觀走勢點');
assert.ok(fc.bestDecade, '應標記最高峰大限');
assert.ok(fc.challengingDecade, '應標記防守低谷大限');
assert.ok(fc.lifeStrategySummary.includes('大盤'), '應包含一生戰略總結');
console.log('PASS FortuneCurve 一生大運走勢測試通過');

console.log('Testing Divination (紫微占卜)...');
const div = Divination.cast('career', '求職順利嗎？', 5, new Date(2026, 10, 10, 12, 0));
assert.strictEqual(div.topic.id, 'career');
assert.strictEqual(div.numberChosen, 5);
assert.ok(div.verdict.label, '應有吉凶評級');
assert.ok(div.explanation.includes('簡少年斷曰'), '應包含簡少年白話斷語');
assert.ok(div.actionAdvice.length > 0, '應包含行動錦囊');
console.log('PASS Divination 紫微占卜測試通過');

console.log('ALL v020 mobile features tests passed successfully!');
