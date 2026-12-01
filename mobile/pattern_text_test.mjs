// 格局成立條件文字：與 Flutter 版對跑（app/fixtures/pattern_text.json 由 flutter_app/tool/export_pattern_text.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/pattern_text.json', import.meta.url), 'utf8'));
const fails = [];
for (const c of DATA.cases) {
  const got = Z.patternConditionLines(c.pattern, DATA.groups);
  if (JSON.stringify(got) !== JSON.stringify(c.lines)) fails.push((c.pattern.name || c.pattern.anchor) + '：' + JSON.stringify(got) + ' ≠ ' + JSON.stringify(c.lines));
}
if (fails.length) { console.log('FAIL ' + fails.length + '/' + DATA.cases.length); fails.slice(0, 8).forEach((f) => console.log(' - ' + f)); process.exit(1); }
console.log('PASS 格局成立條件文字 ' + DATA.cases.length + ' 條與 App 一致');
