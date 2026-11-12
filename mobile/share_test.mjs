/**
 * 分享圖測試：不開 canvas，只驗證版面運算（ops）。
 * 用法: node share_test.mjs
 */
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
global.window = globalThis;
const Z = require('./ziwei.js');
global.Ziwei = Z;
require('./kb.js');
const Share = require('./share.js');

const fails = [];
const check = (c, m) => { if (!c) fails.push(m); };

const chart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
const withOverlay = Share.buildOps(chart, Z.overlay(chart, 2026), 1080, Z.ZHI);
const plain = Share.buildOps(chart, null, 1080, Z.ZHI);

check(withOverlay.size.width === 1080 && withOverlay.size.height === 1080, '畫布尺寸');
const ops = withOverlay.ops;
const texts = ops.filter((o) => o.t === 'text').map((o) => o.text);
const lines = ops.filter((o) => o.t === 'line');
check(lines.length >= 12, `格線數過少：${lines.length}`);
check(ops[0].t === 'fill', '第一道指令應為填白');

Z.PALACE_NAMES.forEach((n) => {
  check(texts.some((t) => t === n || t.startsWith(n)), `缺宮位標題：${n}`);
});
check(texts.includes('紫微斗數命盤'), '缺標題');
check(texts.some((t) => t.includes('金四局')), '缺五行局');
check(texts.some((t) => t.startsWith('流年 ')), '未畫流年層');
check(texts.some((t) => t.startsWith('大限 ')), '未畫大限層');
// 四化標籤：依層上色的矩形，本命／大限／流年各 4 個＋圖例各 1 個
const rects = ops.filter((o) => o.t === 'rect');
const byColor = (c) => rects.filter((o) => o.color === c).length;
check(byColor('#c0392b') === 5, `本命四化標籤（含圖例）應 5 個，實得 ${byColor('#c0392b')}`);
check(byColor('#1e8449') === 5, `大限四化標籤（含圖例）應 5 個，實得 ${byColor('#1e8449')}`);
check(byColor('#1f5fa8') === 5, `流年四化標籤（含圖例）應 5 個，實得 ${byColor('#1f5fa8')}`);
rects.forEach((o) => {
  check(o.x >= 0 && o.x + o.w <= 1080 && o.y >= 0 && o.y + o.h <= 1080, `標籤超出畫布 ${JSON.stringify(o)}`);
});

// 所有座標都要落在畫布內
ops.filter((o) => o.t === 'text').forEach((o) => {
  check(o.x >= 0 && o.x <= 1080 && o.y >= 0 && o.y <= 1080,
    `文字超出畫布：${o.text} @ ${Math.round(o.x)},${Math.round(o.y)}`);
});
ops.filter((o) => o.t === 'line').forEach((o) => {
  check([o.x1, o.x2, o.y1, o.y2].every((v) => v >= 0 && v <= 1080), '格線超出畫布');
});

check(plain.ops.filter((o) => o.t === 'text').every((o) => !o.text.startsWith('流年 ')),
  '無流年時不該出現流年標記');

// 隱私模式測試
const priv = Share.buildOps(chart, null, 1080, Z.ZHI, { privacy: true });
const privTexts = priv.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(privTexts.some((t) => t.includes('某君（隱私模式）')), '隱私模式應遮蔽性別與姓名');
check(privTexts.some((t) => t.includes('****-**-**')), '隱私模式應遮蔽西曆生辰');

// 社群卡片版型 (modern)
const modern = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'modern', privacy: true });
check(modern.size.width === 600 && modern.size.height === 750, '現代卡片尺寸應為 600x750 (4:5)');
const mTexts = modern.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(mTexts.includes('紫微斗數・命格詳批'), '社群卡片缺標題');
check(mTexts.includes('【 命宮主星格局 】'), '社群卡片缺主星格局');

// 四宮長圖版型 (four)
const four = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'four' });
check(four.size.width === 600 && four.size.height === 930, '四宮長圖尺寸');
const fTexts = four.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(fTexts.includes('紫微斗數・四大核心宮位詳解'), '四宮長圖缺標題');
check(fTexts.some((t) => t.includes('【 命宮 】')), '四宮長圖缺命宮');
check(fTexts.some((t) => t.includes('【 官祿宮 】')), '四宮長圖缺官祿宮');

console.log(`${fails.length === 0 ? 'PASS' : 'FAIL'}  ${fails.length} problems / ` +
            `${texts.length} text ops`);
fails.slice(0, 10).forEach((f) => console.log(' -', f));
process.exit(fails.length ? 1 : 0);
