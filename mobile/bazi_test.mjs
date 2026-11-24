// 四柱與節氣：與 Flutter 版對跑（app/fixtures/bazi.json 由 flutter_app/tool/export_bazi.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const B = require('./bazi.js')(Z);
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/bazi.json', import.meta.url), 'utf8'));

const fails = [];
let n = 0;
for (const c of DATA.cases) {
  const [y, m, d, h, mi, g, lateZi] = c.input;
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g, { lateZi });
  const t = B.birthTerm(chart);
  const got = {
    ziwei: B.pillarsText(B.ziweiPillars(chart)),
    bazi: B.pillarsText(B.baziPillars(chart)),
    nayin: B.nayinText(B.ziweiPillars(chart)),
    previous: [t.previous.name, B.iso(t.previous.at)],
    next: [t.next.name, B.iso(t.next.at)],
    nearJie: t.nearJie,
    text: B.birthTermText(t),
    tenGods: B.stemTenGods(B.baziPillars(chart)).join(''),
    hidden: B.hiddenTenGods(B.baziPillars(chart)).map((e) => e.join('')).join(' '),
    luck: (() => { const l = B.baziLuck(chart); return [l.forward, l.term.name, l.minutes, l.years, l.months, l.days, l.startAge, B.pillarsText(l.pillars)]; })(),
    strength: (() => { const s = B.dayStrength(chart); return [s.score, s.label, s.deLing, s.parts.map((e) => e[3]).join(',')]; })(),
  };
  for (const k of Object.keys(got)) {
    n++;
    if (JSON.stringify(got[k]) !== JSON.stringify(c[k])) fails.push(c.input.join(' ') + ' ' + k + '：' + JSON.stringify(got[k]) + ' ≠ ' + JSON.stringify(c[k]));
  }
}
if (fails.length) {
  console.log('FAIL 四柱與節氣 ' + fails.length + ' 項不一致');
  fails.slice(0, 15).forEach((f) => console.log('  ', f));
  process.exit(1);
}
// 驗證 VSOP87D 官方交節時刻（±1 分鐘）與精確節氣交界比較輔助函式
const official = [
  [1990, '立春', '1990-02-04T10:14'],
  [2000, '立春', '2000-02-04T20:40'],
  [2024, '立春', '2024-02-04T16:27'],
  [2024, '春分', '2024-03-20T11:06'],
  [2024, '夏至', '2024-06-21T04:51'],
  [2024, '秋分', '2024-09-22T20:44'],
  [2024, '冬至', '2024-12-21T17:20'],
  [2025, '立春', '2025-02-03T22:10'],
  [2026, '立春', '2026-02-04T04:02'],
];
for (const [y, name, off] of official) {
  const t = B.solarTermsAround(y).find((x) => x.name === name && new Date(x.at).getUTCFullYear() === y);
  const diffMin = Math.abs(Math.round((t.at - Date.parse(off + ':00Z')) / 60000));
  if (diffMin > 1) {
    console.log('FAIL 精確節氣 ' + y + ' ' + name + ' 誤差 ' + diffMin + ' 分鐘');
    process.exit(1);
  }
}
const nj = B.nearestJie(Date.UTC(2024, 1, 4, 16, 20));
if (nj.term.name !== '立春' || !nj.isLichun || nj.signedMinutes >= 0) {
  console.log('FAIL nearestJie 判斷不符');
  process.exit(1);
}
const pre = Z.chartFromSolar({ y: 2024, m: 2, d: 4, h: 16, mi: 20 }, '男');
const post = Z.chartFromSolar({ y: 2024, m: 2, d: 4, h: 16, mi: 35 }, '男');
const chg = B.changedPillarLabels(B.baziPillars(pre), B.baziPillars(post));
if (JSON.stringify(chg) !== JSON.stringify(['年柱', '月柱'])) {
  console.log('FAIL changedPillarLabels 不符：' + JSON.stringify(chg));
  process.exit(1);
}
console.log('PASS 四柱與節氣 ' + n + ' 項與 Flutter 版一致（' + DATA.cases.length + ' 組，含官方交節 ±1 分鐘驗證）');
