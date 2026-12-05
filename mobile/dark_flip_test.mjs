// mobile/dark_flip_test.mjs - 深色換色：與 App dark_adapt.dart dkFlip 對跑（app/fixtures/dark_flip.json），以及 CSS 顏色字串改寫
import { createRequire } from 'node:module';
import fs from 'node:fs';
const require = createRequire(import.meta.url);
const D = require('./dark_flip.js');

let fails = 0;
const eq = (a, b, m) => { if (JSON.stringify(a) !== JSON.stringify(b)) { console.error('FAIL:', m, JSON.stringify(a), '≠', JSON.stringify(b)); fails++; } };
const { samples } = JSON.parse(fs.readFileSync(new URL('../app/fixtures/dark_flip.json', import.meta.url), 'utf8'));
for (const [rgb, want] of samples) {
  const got = D.flipRgb((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255);
  // Dart 以 0–1 浮點運算後取整，容許 ±1
  if (got.some((v, i) => Math.abs(v - want[i]) > 1)) eq(got, want, '#' + rgb.toString(16).padStart(6, '0'));
}
const [w] = samples;
eq(D.flipCss('#fff'), 'rgb(' + w[1].join(',') + ')', '三碼 hex');
eq(D.flipCss('rgba(255,255,255,0.5)'), 'rgba(' + w[1].join(',') + ',0.5)', 'rgba 保留透明度');
eq(D.flipCss('rgba(0,0,0,0)'), 'rgba(0,0,0,0)', '全透明不動');
eq(D.flipCss('1px solid var(--line)'), '1px solid var(--line)', '沒有顏色的值不動');
eq(D.flipCss('#ffffff00'), '#ffffff00', '8 碼全透明不動');
if (fails) { console.error(fails + ' 項失敗'); process.exit(1); }
console.log('PASS 深色換色 ' + samples.length + ' 色與 App 一致');
