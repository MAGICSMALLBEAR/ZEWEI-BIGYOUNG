// 講解步驟匯出（PDF 列印 HTML／長圖 PNG）：單元與邊界測試
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
globalThis.Ziwei = require('./ziwei.js');
globalThis.ZiweiTools = require('./tools.js');
globalThis.ZiweiAnnotate = require('./annotate.js');
globalThis.ZiweiFlying = require('./flying.js');
const L = require('./lesson.js');
const S = require('./share.js');

// 1. 範圍夾限：PDF 最多 60 步、長圖最多 8 步、反序交換
assert.deepEqual(L.clampExportRange(20, 12, 3, true), { start: 12, end: 12 });
assert.deepEqual(L.clampExportRange(20, 2, 15, false), { start: 2, end: 9 });
assert.deepEqual(L.clampExportRange(20, 15, 2, false), { start: 15, end: 15 });
assert.deepEqual(L.clampExportRange(70, 0, 69, true), { start: 0, end: 59 });
assert.deepEqual(L.clampExportRange(0, 0, 0, true), { start: 0, end: -1 });

// 2. 隱私遮罩標題
const pub = L.exportHeaderTitle('王小明', '1990-07-12 04:56 男', '閏月本月', false);
assert.equal(pub.title, '王小明・紫微斗數講解講義');
assert.ok(pub.subtitle.includes('1990-07-12'));

const priv = L.exportHeaderTitle('王小明', '1990-07-12 04:56 男', '閏月本月', true);
assert.ok(!priv.title.includes('王小明'));
assert.ok(!priv.subtitle.includes('1990-07-12'));
assert.equal(priv.title, '某君・紫微斗數講解講義');

// 3. buildLessonLongOps 上限 8 步與總高度不超過 12000px
const chart = globalThis.Ziwei.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
const items = Array.from({ length: 10 }, (_, i) => ({
  stepIndex: i,
  summary: `第 ${i + 1} 步宮位說明`,
  note: '長文字測試\n'.repeat(12),
  chart,
  ov: null,
  annotations: [],
}));
const longBuilt = S.buildLessonLongOps(items, {
  width: 1080,
  headerTitle: priv.title,
  headerSubtitle: priv.subtitle,
  privacy: true,
});
assert.ok(longBuilt.ops.length > 0);
assert.ok(longBuilt.size.height <= L.MAX_LONG_HEIGHT, `height=${longBuilt.size.height}`);
const stepHeadingCount = longBuilt.ops.filter((o) => o.t === 'text' && /^第 \d+ 步$/.test(o.text)).length;
assert.equal(stepHeadingCount, L.MAX_LONG_STEPS);

// 4. buildLessonPrintHtml HTML 跳脫與分頁結構
const html = S.buildLessonPrintHtml([
  { stepIndex: 0, totalSteps: 2, summary: '命宮', note: '<script>alert(1)</script>', imageDataUrl: 'data:image/png;base64,AA==' },
  { stepIndex: 1, totalSteps: 2, summary: '財帛', note: '', imageDataUrl: 'data:image/png;base64,BB==' },
], { headerTitle: '講義<>&"', headerSubtitle: '副標' });
assert.ok(html.includes('&lt;script&gt;alert(1)&lt;/script&gt;'));
assert.ok(!html.includes('<script>alert(1)</script>'));
assert.equal((html.match(/class="step-page"/g) || []).length, 2);
assert.ok(html.includes('（此步驟無文字講稿）'));

console.log('PASS lesson_export_test 4 組檢查全過');
