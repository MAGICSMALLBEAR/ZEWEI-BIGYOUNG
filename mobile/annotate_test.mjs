// 畫筆標註資料格式與橡皮擦判定（與 flutter_app/test/annotation_test.dart 相同案例）
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const A = require('./annotate.js');
const fails = [];
const check = (ok, msg) => { if (!ok) fails.push(msg); };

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

// SVG：各工具都畫得出來，文字有跳脫
const svg = A.toSvg(strokes.concat([{ k: 'hl', c: '#6a1b9a', w: 0.007, p: [[0, 0], [1, 1]] }, { k: 'text', c: '#000000', w: 0.007, p: [[0, 0]], t: '<b>&' }]), 400, 500);
['<polyline', '<rect', '<ellipse', '<text', '<line', '<path', 'stroke-opacity="0.35"', '&lt;b&gt;&amp;'].forEach((k) => check(svg.includes(k), 'SVG 缺 ' + k));

if (fails.length) { console.log('FAIL 畫筆標註 ' + fails.length + ' 項'); fails.forEach((f) => console.log('  ', f)); process.exit(1); }
console.log('PASS 畫筆標註 ' + (cases.length + 8) + ' 項（存讀、壞筆、橡皮擦判定、SVG）');
