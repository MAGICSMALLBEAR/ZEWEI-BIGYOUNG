// 宮干飛出連線版面：每條飛出都有線與箭頭、樣式生效、標籤不出界不重疊、SVG 完整
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const T = require('./tools.js');
const P = require('./prefs.js');
const F = require('./flying.js');

const GRID = { 5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0], 4: [0, 1], 9: [3, 1], 3: [0, 2], 10: [3, 2], 2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3] };
const W = 100, H = 125;
const rects = {};
Object.keys(GRID).forEach((i) => { const [c, r] = GRID[i]; rects[i] = { x: c * W, y: r * H, w: W, h: H }; });
const size = { w: 4 * W, h: 4 * H };

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const overlap = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;

const styles = [P.arrowStyleOf(null), P.withPreset(P.arrowStyleOf(null), '簡約'), P.withPreset(P.arrowStyleOf(null), '醒目'),
  { ...P.arrowStyleOf(null), head: 'dot' }];
let charts = 0;
for (let y = 1950; y <= 2030; y += 7) {
  for (const g of ['男', '女']) {
    const chart = Z.chartFromSolar({ y, m: (y % 12) + 1, d: (y % 27) + 1, h: y % 24, mi: 0 }, g);
    charts++;
    for (let source = 0; source < 12; source++) {
      const marks = T.flyingFrom(chart, source);
      const out = marks.filter((m) => !m.self).length;
      const selfTargets = new Set(marks.filter((m) => m.self).map((m) => m.target)).size;
      styles.forEach((st, si) => {
        const colorOf = (hua) => P.cssColor(st.colors[hua]);
        const shapes = F.layout({ chart, source, rects, gridPos: GRID, size, style: st, colorOf, flyingFrom: T.flyingFrom });
        const tag = y + g + ' 宮' + source + ' 樣式' + si;
        const lines = shapes.filter((s) => s.t === 'path' && s.opacity === 1);
        const halos = shapes.filter((s) => s.t === 'path' && s.opacity < 1);
        const heads = shapes.filter((s) => ['fill', 'stroke', 'circle'].includes(s.t));
        check(lines.length === out && heads.length === out, tag + ' 線與箭頭數 ' + lines.length + '/' + heads.length + '，應 ' + out);
        check(halos.length === (st.halo ? out : 0), tag + ' 光暈');
        check(lines.every((l) => (st.curved ? l.d.includes(' Q') : l.d.includes(' L')) && l.width === st.width), tag + ' 弧線／直線與線寬');
        const want = { swallow: 'fill', triangle: 'fill', open: 'stroke', dot: 'circle' }[st.head];
        check(heads.every((h) => h.t === want), tag + ' 箭頭形狀');
        check(shapes.filter((s) => s.t === 'frame').length === 1 + selfTargets, tag + ' 來源框與自化框');
        const labels = shapes.filter((s) => s.t === 'labels');
        check(labels.every((l) => l.x >= 0 && l.y >= 0 && l.x + l.w <= size.w && l.y + l.h <= size.h), tag + ' 標籤出界');
        for (let a = 0; a < labels.length; a++) for (let b = a + 1; b < labels.length; b++) {
          check(!overlap(labels[a], labels[b]), tag + ' 標籤重疊');
        }
        const svg = F.toSvg(shapes, size);
        check(svg.startsWith('<svg') && svg.endsWith('</svg>') && (svg.match(/<text /g) || []).length === marks.length, tag + ' SVG 文字數');
      });
    }
  }
}
// 標籤避開宮名（opts.avoid）：一般版型宮名在宮格上緣靠右、傳統版型在下緣靠左（同 App palaceNameZones）
const nameZones = (traditional) => Object.keys(GRID).map((i) => {
  const [c, r] = GRID[i], h = 10 * 1.35 + 2, w = traditional ? W - 8 : Math.min(W - 8, 10 * 4.5 + 6);
  return traditional ? { x: c * W + 4, y: (r + 1) * H - 4 - h, w, h } : { x: (c + 1) * W - 4 - w, y: r * H + 4, w, h };
});
let before = 0, after = 0, labelsSeen = 0;
for (const traditional of [false, true]) {
  const zones = nameZones(traditional);
  for (let y = 1950; y <= 2030; y += 7) {
    for (const g of ['男', '女']) {
      const chart = Z.chartFromSolar({ y, m: (y % 12) + 1, d: (y % 27) + 1, h: y % 24, mi: 0 }, g);
      for (let source = 0; source < 12; source++) {
        const st = styles[0], colorOf = (hua) => P.cssColor(st.colors[hua]);
        const base = { chart, source, rects, gridPos: GRID, size, style: st, colorOf, flyingFrom: T.flyingFrom };
        const hits = (shapes) => shapes.filter((s) => s.t === 'labels').filter((l) => zones.some((z) => overlap(l, z))).length;
        before += hits(F.layout(base));
        const placed = F.layout({ ...base, avoid: zones });
        const labels = placed.filter((s) => s.t === 'labels');
        labelsSeen += labels.length;
        after += hits(placed);
        for (let a = 0; a < labels.length; a++) for (let b = a + 1; b < labels.length; b++) check(!overlap(labels[a], labels[b]), '避開宮名後標籤重疊');
        check(labels.every((l) => l.x >= 0 && l.y >= 0 && l.x + l.w <= size.w && l.y + l.h <= size.h), '避開宮名後標籤出界');
      }
    }
  }
}
check(before > 0, '對照組：不避開時應有標籤蓋到宮名（' + before + '）');
check(after === 0, '避開宮名後仍有 ' + after + ' 個標籤蓋到宮名');

// 預覽
for (const st of styles) {
  const svg = F.previewSvg(st, (h) => P.cssColor(st.colors[h]));
  check(svg.includes('化祿') && svg.includes('化忌') && (svg.match(/<path /g) || []).length >= 8, '預覽 SVG');
}
if (fails.length) {
  console.log('FAIL 飛星連線 ' + fails.length + ' 項');
  fails.slice(0, 12).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 飛星連線版面 ' + n + ' 項（' + charts + ' 張盤 × 12 宮 × ' + styles.length + ' 種樣式；宮名避讓：' + labelsSeen + ' 個標籤，原本 ' + before + ' 個蓋到宮名、現在 ' + after + '）');
