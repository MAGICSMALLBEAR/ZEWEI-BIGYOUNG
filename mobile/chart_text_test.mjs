// 結構化命盤文字：與 Flutter 版對跑
// 對照資料 app/fixtures/chart_text.json 由 flutter_app/tool/export_chart_text.dart 產生。
// 用法：node chart_text_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const P = require('./prefs.js');
globalThis.ZiweiPrefs = P;
const CT = require('./chart_text.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/chart_text.json', import.meta.url), 'utf8'));

const fails = [];
for (const c of DATA.cases) {
  const [y, m, d, h, mi, g, school, twinOrder, year, fm, fd, fh] = c.input;
  P.applyNaming(c.naming);
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g, { ...school, twinOrder });
  const periods = [];
  let age = null;
  let ov = null;
  if (year != null) {
    ov = Z.overlay(chart, year);
    age = ov.age;
    periods.push(ov.decade, ov.annual, ov.small);
    if (fm != null) {
      periods.push(Z.monthPeriod(chart, year, fm, false));
      if (fd != null) {
        const dp = Z.dayPeriod(chart, year, fm, fd, false).period;
        periods.push(dp);
        if (fh != null) periods.push(Z.hourPeriod(chart, dp, fh));
      }
    }
  }
  const mentions = CT.palaceMentions(DATA.mentionSample, chart, ov);
  if (JSON.stringify(mentions) !== JSON.stringify(c.mentions)) fails.push(c.input.join(' ') + ' 宮名連結：' + JSON.stringify(mentions) + ' ≠ ' + JSON.stringify(c.mentions));
  const got = CT.chartText(chart, { periods, year, age });
  if (got !== c.text) {
    const a = got.split('\n'), b = c.text.split('\n');
    const i = a.findIndex((l, k) => l !== b[k]);
    fails.push(c.input.join(' ') + ' 第 ' + (i + 1) + ' 行：\n  JS  ' + a[i] + '\n  App ' + b[i]);
  }
}
P.applyNaming({});
if (fails.length) {
  console.log(fails.slice(0, 5).join('\n'));
  console.log('chart_text：' + fails.length + ' / ' + DATA.cases.length + ' 不一致');
  process.exit(1);
}
console.log('chart_text：' + DATA.cases.length + ' 盤命盤文字與 App 一致');
