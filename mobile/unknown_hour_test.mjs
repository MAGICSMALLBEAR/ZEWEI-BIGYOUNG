// 時辰不詳：與 Flutter 版對跑
// 對照資料 app/fixtures/unknown_hour.json 由 flutter_app/tool/export_unknown_hour.dart 產生。
// 用法：node unknown_hour_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const U = require('./unknown_hour.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/unknown_hour.json', import.meta.url), 'utf8'));

const fails = [];
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
for (const c of DATA.cases) {
  const [y, m, d, g, school, twinOrder] = c.input;
  const u = U.unknownHour(y, m, d, g, { ...school, twinOrder });
  const tag = c.input.slice(0, 4).join(' ');
  if (!same(u.charts.map((x) => x.mingIndex), c.ming)) fails.push(tag + ' 各時辰命宮不符');
  if (!same(u.fixedStars, c.fixed)) fails.push(tag + ' 固定星曜不符 ' + JSON.stringify(u.fixedStars));
  if (!same(u.sihua, c.sihua)) fails.push(tag + ' 生年四化落宮不符 ' + JSON.stringify(u.sihua));
  if (!same(u.palaces, c.palaces)) fails.push(tag + ' 十二宮主星統計不符');
  const text = U.unknownHourText(u, g);
  if (text !== c.text) fails.push(tag + ' 給 AI 的文字不符：\n' + text + '\n≠\n' + c.text);
}
if (fails.length) {
  console.log(fails.join('\n'));
  process.exit(1);
}
console.log('unknown_hour：' + DATA.cases.length + ' 個生日的時辰不詳整理與給 AI 的文字與 App 一致');
