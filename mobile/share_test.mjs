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

// 1. 古典水墨風海報 (ink)
const ink = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'ink', privacy: true });
check(ink.size.width === 600 && ink.size.height === 780, '水墨海報尺寸應為 600x780');
const inkTexts = ink.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(inkTexts.includes('紫微斗數・命格玄覽'), '水墨風缺主標題');
check(inkTexts.includes('大耕審定'), '水墨風缺印章');
check(ink.ops[0].color === '#f5f1e8', '水墨風背景應為溫潤宣紙色');

// 2. 現代高雅風海報 (elegance / modern)
const elegance = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'elegance' });
check(elegance.size.width === 600 && elegance.size.height === 750, '現代高雅風尺寸');
const elegTexts = elegance.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(elegTexts.includes('紫微斗數・命格詳批'), '高雅風缺標題');

// 3. 深色科技星空風海報 (starry)
const starry = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'starry', privacy: true });
check(starry.size.width === 600 && starry.size.height === 780, '科技星空海報尺寸');
const starryTexts = starry.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(starryTexts.includes('紫微星河・宇宙全息命圖'), '星空風缺主標題');
check(starryTexts.includes('COSMIC ZIWEI MATRIX SYSTEM'), '星空風缺副標題');
check(starry.ops[0].color === '#090d18', '星空風背景應為深空藍黑');

// 4. 紫微帝闕金版海報 (royal)
const royal = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'royal' });
check(royal.size.width === 600 && royal.size.height === 780, '紫微帝闕海報尺寸');
const royalTexts = royal.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(royalTexts.includes('紫微帝闕・至尊命圖'), '帝闕風缺主標題');
check(royalTexts.includes('IMPERIAL PALACE ZIWEI DOUSHU'), '帝闕風缺副標題');
check(royal.ops[0].color === '#180b26', '帝闕風背景應為皇家深紫');

// 5. 青竹幽蘭淡雅風海報 (bamboo)
const bamboo = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'bamboo', privacy: true });
check(bamboo.size.width === 600 && bamboo.size.height === 780, '青竹幽蘭海報尺寸');
const bambooTexts = bamboo.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(bambooTexts.includes('青竹幽蘭・身心安和圖'), '青竹幽蘭風缺主標題');
check(bamboo.ops[0].color === '#f1f6f2', '青竹幽蘭風背景應為淡雅竹青紙色');

// 6. 硃砂曜石暗黑風海報 (obsidian)
const obsidian = Share.buildOps(chart, null, 600, Z.ZHI, { template: 'obsidian' });
check(obsidian.size.width === 600 && obsidian.size.height === 780, '硃砂曜石海報尺寸');
const obsidianTexts = obsidian.ops.filter((o) => o.t === 'text').map((o) => o.text);
check(obsidianTexts.includes('曜石硃砂・破局轉運策'), '硃砂曜石風缺主標題');
check(obsidianTexts.includes('CINNABAR OBSIDIAN BREAKTHROUGH'), '硃砂曜石風缺副標題');
check(obsidian.ops[0].color === '#111113', '硃砂曜石風背景應為極致曜石黑');

// 7. 經典全盤附上畫筆標註
const annotated = Share.buildOps(chart, null, 1080, Z.ZHI, {
  annotations: [
    { k: 'pen', c: '#d32f2f', w: 0.007, p: [[0.1, 0.1], [0.2, 0.2]] },
    { k: 'hl', c: '#ef6c00', w: 0.007, p: [[0.3, 0.3], [0.4, 0.3]] },
    { k: 'arrow', c: '#1565c0', w: 0.007, p: [[0.5, 0.5], [0.7, 0.6]] },
    { k: 'rect', c: '#2e7d32', w: 0.004, p: [[0.1, 0.6], [0.25, 0.75]] },
    { k: 'oval', c: '#6a1b9a', w: 0.004, p: [[0.6, 0.1], [0.8, 0.25]] },
    { k: 'text', c: '#212121', w: 0.007, p: [[0.4, 0.8]], t: '標註重點' },
  ],
});
check(annotated.ops.some((o) => o.t === 'polyline' && o.alpha === 0.35), '螢光筆應產生半透明 polyline');
check(annotated.ops.some((o) => o.t === 'poly'), '箭頭應產生箭頭三角形 poly');
check(annotated.ops.some((o) => o.t === 'strokeRect'), '方框應產生 strokeRect');
check(annotated.ops.some((o) => o.t === 'strokeOval'), '圓圈應產生 strokeOval');
check(annotated.ops.some((o) => o.t === 'text' && o.text === '標註重點'), '文字標註應輸出到經典全盤');
annotated.ops.filter((o) => o.t === 'polyline' || o.t === 'poly').forEach((o) => {
  o.points.forEach(([x, y]) => check(x >= 0 && x <= 1080 && y >= 0 && y <= 1080, '筆跡點超出畫布'));
});
// 0.71.0：飛化箭頭、印章、文字底色也進分享圖（與盤面同一組繪圖指令）
{
  const rich = Share.buildOps(chart, null, 1080, Z.ZHI, {
    annotations: [
      { k: 'fly', c: '#d83b01', w: 0.007, p: [[0.125, 0.125], [0.875, 0.875]], t: '忌' },
      { k: 'stamp', c: '#d32f2f', w: 0.007, p: [[0.4, 0.3]], t: '1' },
      { k: 'stamp', c: '#1565c0', w: 0.007, p: [[0.6, 0.3]], t: '？' },
      { k: 'text', c: '#212121', w: 0.007, p: [[0.3, 0.6]], t: '底色字', f: 0.05, b: true },
    ],
  });
  check(rich.ops.some((o) => o.t === 'text' && o.text === '忌' && o.color === '#ffffff' && o.align === 'center'), '飛化箭頭的四化標籤');
  check(rich.ops.some((o) => o.t === 'poly' && o.color === '#d83b01'), '飛化箭頭頭');
  check(rich.ops.some((o) => o.t === 'circle' && o.color === '#d32f2f'), '序號印章實心圓');
  check(rich.ops.some((o) => o.t === 'strokeOval' && o.rx === o.ry && o.color === '#1565c0'), '符號印章外圈');
  check(rich.ops.some((o) => o.t === 'rect' && o.alpha === 0.82 && o.color === '#ffffff'), '文字底色');
  check(rich.ops.some((o) => o.t === 'text' && o.text === '底色字' && o.weight === 'bold'), '文字');
}

// 8. 經典全盤跟著顯示設定：每宮歲數、外圍方位、自化邊緣箭頭（同 App 擷取盤面）
{
  global.ZiweiFlying = require('./flying.js');
  const T = require('./tools.js');
  const DIRS = ['正北方', '北偏東', '東偏北', '正東方', '東偏南', '南偏東', '正南方', '南偏西', '西偏南', '正西方', '西偏北', '北偏西'];
  const sh = T.selfHuaOf(chart);
  const extra = Share.buildOps(chart, Z.overlay(chart, 2026), 1080, Z.ZHI, {
    ages: [Z.annualAgesByPalace(chart), Z.xiaoxianAgesByPalace(chart)],
    directions: DIRS,
    selfHua: sh,
    huaColors: { '祿': '#00aa00', '權': '#aa00aa', '科': '#0000aa', '忌': '#ff0000' },
  });
  const et = extra.ops.filter((o) => o.t === 'text');
  check(et.filter((o) => o.text.startsWith('流年 ') && /\d/.test(o.text)).length === 12, '每宮應有流年歲數');
  check(et.filter((o) => o.text.startsWith('小限 ') && /\d/.test(o.text)).length === 12, '每宮應有小限歲數');
  const y0 = Z.annualAgesByPalace(chart)[chart.yearZhi];
  check(et.some((o) => o.text === '流年 ' + y0.join(',')), '生年宮流年歲數應從 1 歲起');
  ['正南方', '正北方'].forEach((d) => check(et.some((o) => o.text === d), '上下應橫書方位：' + d));
  check(et.filter((o) => o.text === '東').length >= 1 && et.filter((o) => o.text === '西').length >= 1, '左右方位應直書');
  et.forEach((o) => check(o.x >= 0 && o.x <= 1080 && o.y >= 0 && o.y <= 1080, '文字超出畫布：' + o.text));
  const arrowLines = extra.ops.filter((o) => o.t === 'polyline' && Object.values({ a: '#00aa00', b: '#aa00aa', c: '#0000aa', d: '#ff0000' }).includes(o.color));
  check(sh.length > 0 && arrowLines.length === sh.length, `自化箭頭數應等於自化數：${arrowLines.length}/${sh.length}`);
  arrowLines.forEach((o) => o.points.forEach(([x, y]) => check(x >= 0 && x <= 1080 && y >= 0 && y <= 1080, '自化箭頭超出畫布')));
  const off = Share.buildOps(chart, null, 1080, Z.ZHI);
  check(!off.ops.some((o) => o.t === 'text' && (o.text === '正南方' || o.text.startsWith('小限 '))), '沒開設定時不畫歲數與方位');
}

// 9. 高解析長圖：上半全盤、下半整盤文字；浮水印只在非隱私時出現；隱私時去掉生辰三行
{
  global.ZiweiPrefs = require('./prefs.js');
  const CT = require('./chart_text.js');
  const ov = Z.overlay(chart, 2026);
  const text = CT.chartText(chart, { periods: [ov.decade, ov.annual, ov.small], year: 2026, age: ov.age, footer: false });
  const full = CT.longImageLines(text, false), priv = CT.longImageLines(text, true);
  check(full.some((l) => l.startsWith('公曆：')) && full.some((l) => l.startsWith('八字：')), '一般長圖文字含生辰');
  check(!priv.some((l) => /^(公曆|農曆|八字)：/.test(l)) && priv.length === full.length - 3, '隱私長圖文字去掉公曆、農曆、八字');
  const long = Share.buildOps(chart, ov, 1800, Z.ZHI, { template: 'hires', lines: full, watermark: '測試君　1990-07-12 04:56 男',
    annotations: [{ k: 'pen', c: '#d32f2f', w: 0.007, p: [[0.1, 0.1], [0.2, 0.2]] }] });
  check(long.size.width === 1800 && long.size.height > 1800 * 1.8, '長圖應比正方形高很多：' + long.size.height);
  const lt = long.ops.filter((o) => o.t === 'text');
  check(lt.some((o) => o.text === '【十二宮】（星曜後括號為亮度；化祿權科忌為生年四化）' && o.weight === 'bold' && o.y > 1800), '整盤文字畫在盤面下方');
  check(lt.filter((o) => o.text === '紫微斗數　排盤／解讀').length === 1 && lt.find((o) => o.text === '紫微斗數　排盤／解讀').y > 1800, '頁尾只在最下方一次');
  const marks = lt.filter((o) => o.text === '測試君　1990-07-12 04:56 男');
  check(marks.length >= 8 && marks.every((o) => o.alpha === 0.08 && o.rotate), '浮水印斜放淡字鋪滿：' + marks.length);
  check(marks.some((o) => o.y > long.size.height * 0.8), '浮水印鋪到圖下方');
  check(long.ops.some((o) => o.t === 'polyline' && o.color === '#d32f2f'), '長圖帶筆跡');
  lt.filter((o) => !o.rotate && o.y > 1800).forEach((o) => {
    const em = Array.from(o.text).reduce((n, ch) => n + (ch.codePointAt(0) >= 0x2E80 ? 1 : 0.56), 0);
    check(o.align === 'right' || o.x + em * o.size <= 1800 - 1800 * 0.045 + 1, '文字超出右邊界：' + o.text.slice(0, 20));
    check(o.y + o.size <= long.size.height, '文字超出下邊界');
  });
  const pv = Share.buildOps(chart, ov, 1800, Z.ZHI, { template: 'hires', lines: priv, watermark: 'X', privacy: true });
  check(!pv.ops.some((o) => o.text === 'X'), '隱私遮罩時不畫浮水印');
  const w = Share.wrapLine('　' + '甲'.repeat(30), 10);
  check(w.length === 4 && w.every((x) => Array.from(x).length <= 10) && w.slice(1).every((x) => x.startsWith('　　')), '折行保留縮排：' + JSON.stringify(w));
}

console.log(`${fails.length === 0 ? 'PASS' : 'FAIL'}  ${fails.length} problems / ` +
            `${texts.length} text ops`);
fails.slice(0, 10).forEach((f) => console.log(' -', f));
process.exit(fails.length ? 1 : 0);
