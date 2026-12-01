// 真太陽時校正步驟：與 Flutter 版對跑（app/fixtures/solar_steps.json 由 flutter_app/tool/export_solar_steps.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const X = require('./extra.js')(Z);
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/solar_steps.json', import.meta.url), 'utf8'));
const fails = [];
for (const c of DATA.cases) {
  const [y, m, d, h, mi, lon, region, off, place] = c.input;
  const clock = { y, m, d, h, mi };
  const r = X.trueSolar(clock, lon, region, null, off);
  const got = X.trueSolarSteps(clock, lon, r, place);
  if (JSON.stringify(got) !== JSON.stringify(c.steps)) fails.push(c.input.join(' ') + '\n  JS  ' + got.join('｜') + '\n  App ' + c.steps.join('｜'));
}
if (fails.length) { console.log('FAIL ' + fails.length + '/' + DATA.cases.length); fails.forEach((f) => console.log(' - ' + f)); process.exit(1); }
console.log('PASS 真太陽時校正步驟 ' + DATA.cases.length + ' 組與 App 一致');
