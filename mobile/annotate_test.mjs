// 畫筆標註資料格式、橡皮擦判定與繪圖指令＋產生兩端共用基準檔 app/fixtures/annotate.json
// （node annotate_test.mjs --write 重寫；flutter_app/test/annotation_test.dart 讀同一份）
import { createRequire } from 'node:module';
import fs from 'node:fs';

const require = createRequire(import.meta.url);
const A = require('./annotate.js');
const FX = new URL('../app/fixtures/annotate.json', import.meta.url);
const fails = [];
const check = (ok, msg) => { if (!ok) fails.push(msg); };
const round = (v) => (typeof v === 'number' ? Math.round(v * 100) / 100 : Array.isArray(v) ? v.map(round)
  : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, round(x)])) : v);

// 共用案例（Dart 端 annotation_test.dart 同值）
const strokes = [
  { k: 'pen', c: '#d32f2f', w: 0.007, p: [[0.1, 0.1], [0.2, 0.1], [0.3, 0.12]] },
  { k: 'rect', c: '#1565c0', w: 0.004, p: [[0.5, 0.5], [0.7, 0.6]] },
  { k: 'oval', c: '#2e7d32', w: 0.004, p: [[0.1, 0.6], [0.3, 0.8]] },
  { k: 'text', c: '#212121', w: 0.007, p: [[0.6, 0.2]], t: '換工作' },
  { k: 'arrow', c: '#ef6c00', w: 0.012, p: [[0.8, 0.8], [0.95, 0.95]] },
];
const cases = [
  [[0.2, 0.105], 0], [[0.6, 0.5], 1], [[0.5, 0.55], 1], [[0.6, 0.55], null], [[0.2, 0.6], 2], [[0.2, 0.7], null],
  [[0.62, 0.21], 3], [[0.9, 0.9], 4], [[0.05, 0.95], null],
];
cases.forEach(([p, want]) => {
  const got = A.hitStroke(strokes, p, 1.25);
  check(got === want, 'hit ' + JSON.stringify(p) + ' → ' + got + ' ≠ ' + want);
});

// 存讀往返、四捨五入到 4 位、壞筆略過
const rec = { annotations: A.toJson([{ k: 'pen', c: '#D32F2F', w: 0.0071234, p: [[0.123456, 0.5], [0.2, 0.25]] }]) };
check(JSON.stringify(rec.annotations) === JSON.stringify({ v: 1, strokes: [{ k: 'pen', c: '#D32F2F', w: 0.0071, p: [[0.1235, 0.5], [0.2, 0.25]] }] }), '存檔格式 ' + JSON.stringify(rec.annotations));
check(A.strokesOf(rec)[0].c === '#d32f2f', '讀回顏色統一小寫');
const bad = { annotations: { v: 1, strokes: [{ k: 'erase', c: '#000000', w: 0.004, p: [[0, 0]] }, { k: 'pen', c: 'red', w: 0.004, p: [[0, 0]] },
  { k: 'text', c: '#000000', w: 0.004, p: [[0, 0]], t: '  ' }, { k: 'line', c: '#000000', w: 0.5, p: [[0, 0], [1, 1]] },
  { k: 'line', c: '#000000', w: 0.004, p: [[0, 0], [1, 'x']] }, { k: 'line', c: '#000000', w: 0.004, p: [[0, 0], [9, 1]] }] } };
const ok = A.strokesOf(bad);
check(ok.length === 1 && ok[0].p[1][0] === 1.2, '壞筆略過、座標夾在 -0.2–1.2：' + JSON.stringify(ok));
check(A.strokesOf(null).length === 0 && A.strokesOf({ annotations: { strokes: 'x' } }).length === 0, '沒有筆跡');

// 抽稀與總點數上限（Dart 端 annotation_test.dart 同值）
{
  const pts = [];
  for (let i = 0; i < 40; i++) pts.push([0.1 + i * 0.01, 0.5 + ((i * i * 7) % 13 - 6) * 0.0003 + (i >= 20 ? (i - 20) * 0.004 : 0)]);
  const kept = A.simplify(pts).map((q) => pts.indexOf(q));
  check(JSON.stringify(kept) === '[0,1,2,3,6,10,11,12,13,14,15,16,20,23,24,25,26,27,28,29,32,36,37,38,39]', '抽稀保留點 ' + JSON.stringify(kept));
  check(A.simplify([[0, 0], [0.5, 0.0005], [1, 0]]).length === 2 && A.simplify([[0, 0], [0.5, 0.01], [1, 0]]).length === 3, '抽稀門檻');
  const line = { k: 'pen', c: '#d32f2f', w: 0.007, p: [...Array(100).keys()].map((i) => [i / 100, 0.3]) };
  check(A.finish(line).p.length === 2 && A.finish({ ...line, k: 'line' }).p.length === 100, '收筆只抽稀筆與螢光筆');
  const big = [...Array(10)].map(() => ({ k: 'pen', c: '#d32f2f', w: 0.007, p: [...Array(2000)].map(() => [0.5, 0.5]) }));
  check(A.totalPoints(big) === 20000 && !A.canAdd(big, { k: 'text', c: '#000000', w: 0.007, p: [[0, 0]], t: 'x' }), '總點數到上限不能再加');
  check(A.canAdd(big.slice(0, 9), line) && !A.canAdd([...Array(400)].map(() => line), line), '筆數上限 400');
}

// ---------------------------------------------------------------- 0.71.0：飛化箭頭、印章、文字字級與底色、圖層、雷射筆、選取
const rich = [
  ...strokes,
  { k: 'fly', c: '#107c41', w: 0.007, p: [[0.125, 0.125], [0.875, 0.625]], t: '祿' },
  { k: 'fly', c: '#d83b01', w: 0.007, p: [[0.875, 0.625], [0.125, 0.125]], t: '忌', l: 1 },
  { k: 'fly', c: '#7a209e', w: 0.007, p: [[0.375, 0.875], [0.375, 0.875]], t: '權' },
  { k: 'stamp', c: '#d32f2f', w: 0.007, p: [[0.45, 0.3]], t: '1' },
  { k: 'stamp', c: '#1565c0', w: 0.007, p: [[0.55, 0.42]], t: '？', f: 0.05, l: 1 },
  { k: 'stamp', c: '#0078d4', w: 0.007, p: [[0.3, 0.45]], t: '12', l: 2 },
  { k: 'text', c: '#6a1b9a', w: 0.004, p: [[0.05, 0.4]], t: 'Ab化忌', f: 0.05, b: true, l: 2 },
  { k: 'hl', c: '#ef6c00', w: 0.007, p: [[0.4, 0.9]] },
  { k: 'line', c: '#212121', w: 0.004, p: [[0.6, 0.95], [0.9, 0.7]] },
];
const layers3 = [{ n: '本命', h: false }, { n: '大限', h: true }, { n: '流年', h: false }];

// 讀檔正規化：新欄位與不合格的新種類
const strokeOfCases = [
  ...rich,
  { k: 'fly', c: '#107c41', w: 0.007, p: [[0.1, 0.1]], t: '祿' },
  { k: 'fly', c: '#107c41', w: 0.007, p: [[0.1, 0.1], [0.2, 0.2]], t: '化祿' },
  { k: 'stamp', c: '#000000', w: 0.007, p: [[0.1, 0.1]], t: '12345' },
  { k: 'stamp', c: '#000000', w: 0.007, p: [[0.1, 0.1]], t: ' ' },
  { k: 'laser', c: '#000000', w: 0.007, p: [[0.1, 0.1], [0.2, 0.2]] },
  { k: 'select', c: '#000000', w: 0.007, p: [[0.1, 0.1]] },
  { k: 'text', c: '#000000', w: 0.007, p: [[0.1, 0.1]], t: 'x', l: 6, f: 0.5, b: 1 },
  { k: 'text', c: '#000000', w: 0.007, p: [[0.1, 0.1]], t: 'x', l: 1.5, f: 0.005 },
  { k: 'pen', c: '#ABCDEF', w: 0.007, p: [[0.1, 0.1]], l: 5, f: 0.02, b: true },
];

const docCases = [
  null,
  { annotations: { v: 1, strokes: rich } },
  { annotations: { v: 1, strokes: rich, layers: layers3 } },
  { annotations: { v: 1, strokes: rich, layers: [{ n: '  很長很長很長很長很長的名字  ' }, { n: '' }, { h: true }, 'x', { n: 7 }, { n: 'a' }, { n: 'b' }] } },
];

const doc0 = A.docOf({ annotations: { v: 1, strokes: rich, layers: layers3 } });
const layerSteps = [];
{
  let d = { strokes: rich.map(A.strokeOf), layers: [{ n: A.DEFAULT_LAYER, h: false }] };
  const step = (name, f) => { d = f(d); layerSteps.push({ step: name, json: A.toJson(d.strokes, d.layers), suggest: A.suggestLayerName(d.layers) }); };
  step('起始', (x) => x);
  step('加大限', (x) => A.addLayer(x, '大限'));
  step('加空白名稱', (x) => A.addLayer(x, '   '));
  step('改名', (x) => A.renameLayer(x, 2, '流年流年流年流年流年流年'));
  step('隱藏第二層', (x) => A.setLayerHidden(x, 1, true));
  step('刪第二層', (x) => A.deleteLayer(x, 1));
  step('刪超出', (x) => A.deleteLayer(x, 5));
  step('刪第一層', (x) => A.deleteLayer(x, 0));
  step('只剩一層不刪', (x) => A.deleteLayer(x, 0));
  step('加滿', (x) => [1, 2, 3, 4, 5, 6, 7].reduce((y) => A.addLayer(y, A.suggestLayerName(y.layers)), x));
}

const cellCases = [[0.01, 0.01], [0.3, 0.1], [0.5, 0.5], [0.26, 0.26], [0.99, 0.74], [0.24, 0.76], [1.0, 0.5], [-0.01, 0.2], [0.6, 0.99]];
const snapCases = [[[0.1, 0.1], [0.9, 0.6]], [[0.1, 0.1], [0.12, 0.2]], [[0.5, 0.5], [0.9, 0.9]], [[0.1, 0.1], [0.5, 0.5]], [[0.8, 0.3], [0.1, 0.9]]];
const flyCases = rich.filter((s) => s.k === 'fly').map((s) => A.flyGeom(s, 400, 500))
  .concat([A.flyGeom({ p: [[0.875, 0.125], [0.875, 0.125]] }, 360, 360), A.flyGeom({ p: [[0.125, 0.375], [0.875, 0.375]] }, 800, 600)]);
const laserCases = [0, 600, 1200, 1350, 1500, 1799, 1800, 5000].map((ms) => [ms, A.laserAlpha(ms)]);
const stampNumCases = [[[], 0], [rich, 0], [rich, 1], [rich, 2], [[{ k: 'stamp', t: '99', l: 0 }, { k: 'stamp', t: '7', l: 0 }], 0]].map(([ss, l]) => A.nextStampNumber(ss, l));
const richN = rich.map(A.strokeOf);
const translateCases = [A.translate(richN[0], 0.1, -0.05), A.translate(richN[3], 1, 1), A.translate(richN[5], 0.2, 0.2), A.translate(richN[8], -0.5, 0)];
const emCases = ['換工作', 'Ab化忌', '✓', '', '１２３', 'abc 中'].map((t) => [t, A.textEm(t)]);

const richHits = [
  [0.5, 0.375], [0.5, 0.4], [0.375, 0.9], [0.375, 0.98], [0.45, 0.3], [0.55, 0.42], [0.3, 0.45], [0.1, 0.43], [0.4, 0.9],
  [0.75, 0.825], [0.62, 0.21], [0.2, 0.105], [0.33, 0.6], [0.02, 0.02],
];
const hitCases = richHits.map((p) => ({ p, all: A.hitStroke(rich, p, 1.25), layered: A.hitStroke(rich, p, 1.25, null, layers3) }));

const opsCases = [
  { name: '全部', ops: A.renderOps(rich, 400, 500) },
  { name: '隱藏大限、選取第 6 筆', ops: A.renderOps(rich, 400, 500, { layers: layers3, selected: 6 }) },
  { name: '選取隱藏中的筆不畫框', ops: A.renderOps(rich, 400, 500, { layers: layers3, selected: 9 }) },
  { name: '畫到一半＋雷射筆淡出', ops: A.renderOps(strokes.slice(0, 1), 300, 360, {
    preview: { k: 'arrow', c: '#000000', w: 0.007, p: [[0.1, 0.1], [0.4, 0.3]], t: '', l: 0 },
    laser: [{ k: 'laser', c: '#d32f2f', w: 0.007, p: [[0.2, 0.2], [0.3, 0.25], [0.4, 0.2]] }, { k: 'laser', c: '#d32f2f', w: 0.007, p: [[0.6, 0.6]] }],
    laserAlpha: 0.5 }) },
  { name: '雷射筆畫到一半', ops: A.renderOps([], 300, 360, { preview: { k: 'laser', c: '#1565c0', w: 0.004, p: [[0.1, 0.1], [0.2, 0.2]] } }) },
  { name: '雷射筆已淡完', ops: A.renderOps([], 300, 360, { laser: [{ k: 'laser', c: '#1565c0', w: 0.004, p: [[0.1, 0.1], [0.2, 0.2]] }], laserAlpha: 0 }) },
];

// 規則檢查
check(A.strokeOf({ k: 'laser', c: '#000000', w: 0.007, p: [[0, 0]] }) === null, '雷射筆不存檔');
check(doc0.layers.length === 3 && doc0.strokes.filter((s) => s.l === 1).length === 2, '圖層讀回');
check(A.visibleStrokes(doc0.strokes, doc0.layers).length === rich.length - 2, '隱藏圖層不畫、不進分享圖');
check(!('layers' in A.toJson(rich.map(A.strokeOf), [{ n: A.DEFAULT_LAYER, h: false }])), '預設圖層不存 layers');
check(A.isEmptyDoc([], A.layersOf(null)) && !A.isEmptyDoc([], layers3), '只有圖層設定也要存');
check(A.hitStroke(rich, [0.5, 0.4], 1.25, null, layers3) !== 6, '隱藏圖層點不到');
check(A.snapFly([0.1, 0.1], [0.5, 0.5]) === null, '飛化終點在中宮不成立');
check(laserCases.find(([ms]) => ms === 1500)[1] === 0.5, '雷射筆 1.5 秒時半透明');

// SVG：各工具都畫得出來，文字有跳脫
const svg = A.toSvg(rich.concat([{ k: 'hl', c: '#6a1b9a', w: 0.007, p: [[0, 0], [1, 1]] }, { k: 'text', c: '#000000', w: 0.007, p: [[0, 0]], t: '<b>&' }]), 400, 500, null, { selected: 5 });
['<polyline', '<rect', '<ellipse', '<text', '<path', '<circle', 'stroke-opacity="0.35"', '&lt;b&gt;&amp;', 'stroke-dasharray', 'text-anchor="middle"', 'fill-opacity="0.82"'].forEach((k) => check(svg.includes(k), 'SVG 缺 ' + k));

// ---------------------------------------------------------------- 0.75.0：筆跡回放（N10 第一步）
const replayStrokes = [
  { k: 'pen', c: '#d32f2f', w: 0.007, p: [[0.1, 0.1], [0.3, 0.1], [0.3, 0.3]], at: 0, du: 400 },
  { k: 'hl', c: '#ef6c00', w: 0.007, p: [[0.4, 0.4]], l: 1, at: 600, du: 200 },
  { k: 'arrow', c: '#1565c0', w: 0.007, p: [[0.2, 0.6], [0.8, 0.6]], at: 50000, du: 500 },
  { k: 'fly', c: '#107c41', w: 0.007, p: [[0.125, 0.125], [0.875, 0.625]], t: '祿', l: 2 },
  { k: 'rect', c: '#2e7d32', w: 0.004, p: [[0.5, 0.5], [0.7, 0.7]] },
  { k: 'oval', c: '#6a1b9a', w: 0.004, p: [[0.1, 0.7], [0.3, 0.9]] },
  { k: 'text', c: '#212121', w: 0.007, p: [[0.5, 0.2]], t: '重點', at: 51000, du: 0 },
  { k: 'stamp', c: '#d32f2f', w: 0.007, p: [[0.7, 0.2]], t: '1', l: 1 },
];
const replayLayers = [{ n: '本命', h: false }, { n: '大限', h: true }, { n: '流年', h: false }];
const tlAll = A.buildReplayTimeline(replayStrokes, { layers: replayLayers });
const tlOnly = A.buildReplayTimeline(replayStrokes, { layers: replayLayers, onlyLayers: [2] });
const timingCases = [
  A.nextStrokeTiming([], 'pen', 1000, 1450, null),
  A.nextStrokeTiming([{ k: 'pen', at: 0, du: 450 }], 'line', 2000, 2320, 1450),
  A.nextStrokeTiming([{ k: 'pen', at: 0, du: 450 }], 'text', 99000, 99000, 1450),
  A.nextStrokeTiming([{ k: 'pen', at: 200, du: 300 }], 'stamp', 5000, 5050, null),
];
const replayFrameTimes = [0, 200, 400, 2350, 2915, 3325, 3875, 4360, tlAll.totalMs];
const replayFrames = replayFrameTimes.map((ms) => ({ ms, ops: A.replayOps(replayStrokes, 400, 500, ms, { layers: replayLayers }) }));
const replayOnlyFrames = [0, 175, tlOnly.totalMs].map((ms) => ({ ms, ops: A.replayOps(replayStrokes, 400, 500, ms, { layers: replayLayers, onlyLayers: [2] }) }));
check(tlAll.items.length === 6 && tlAll.items[1].startMs === 1900, '長停頓應壓縮至 1500ms：' + JSON.stringify(tlAll.items.map((x) => [x.startMs, x.endMs])));
check(tlOnly.items.length === 1 && tlOnly.staticStrokes.length === 5, 'onlyLayers 應保留其餘可見圖層為靜態底圖');
check(A.opsToSvg(replayFrames[7].ops, 400, 500).includes('fill-opacity='), '文字／印章漸顯 SVG 應包含 fill-opacity');

const fixture = ({
  note: '畫筆標註兩端對跑（node mobile/annotate_test.mjs --write 重寫）；像素位置四捨五入到小數 2 位',
  rich, layers3,
  strokeOf: strokeOfCases.map((j) => ({ in: j, out: A.strokeOf(j) })),
  docOf: docCases.map((r) => ({ in: r, out: A.docOf(r), json: (() => { const d = A.docOf(r); return A.toJson(d.strokes, d.layers); })() })),
  layerSteps,
  palaceCell: cellCases.map((p) => ({ p, out: A.palaceCell(p) })),
  snapFly: snapCases.map(([a, b]) => ({ a, b, out: A.snapFly(a, b) })),
  flyGeom: round(flyCases),
  laserAlpha: round(laserCases),
  nextStampNumber: stampNumCases,
  translate: translateCases,
  textEm: round(emCases),
  hit: hitCases,
  ops: round(opsCases),
  replay: {
    strokes: replayStrokes,
    layers: replayLayers,
    timingCases,
    tlAll: { totalMs: tlAll.totalMs, spans: tlAll.items.map((x) => [x.startMs, x.endMs]), staticCount: tlAll.staticStrokes.length },
    tlOnly: { totalMs: tlOnly.totalMs, spans: tlOnly.items.map((x) => [x.startMs, x.endMs]), staticCount: tlOnly.staticStrokes.length },
    frames: round(replayFrames),
    onlyFrames: round(replayOnlyFrames),
  },
});
const text = JSON.stringify(fixture, null, 1) + '\n';
if (process.argv.includes('--write')) {
  fs.writeFileSync(FX, text);
  console.log('已寫入 app/fixtures/annotate.json');
} else {
  const old = fs.existsSync(FX) ? fs.readFileSync(FX, 'utf8').replace(/\r\n/g, '\n') : '';
  check(old === text, 'annotate.json 與目前輸出不同；確認後用 --write 重寫');
}

if (fails.length) { console.log('FAIL 畫筆標註 ' + fails.length + ' 項'); fails.forEach((f) => console.log('  ', f)); process.exit(1); }
console.log('PASS 畫筆標註（存讀、壞筆、橡皮擦判定、SVG、飛化 ' + flyCases.length + '、點選 ' + hitCases.length + '、繪圖指令 ' + opsCases.length + ' 組）');
