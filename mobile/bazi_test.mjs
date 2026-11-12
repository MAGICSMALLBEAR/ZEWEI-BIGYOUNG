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
console.log('PASS 四柱與節氣 ' + n + ' 項與 Flutter 版一致（' + DATA.cases.length + ' 組）');
