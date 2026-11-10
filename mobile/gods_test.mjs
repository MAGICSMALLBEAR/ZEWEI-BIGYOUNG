// 命主、身主、十二神：與 Flutter 版（app/fixtures/gods.json）及 iztro（iztro_gods.json）對跑
// 用法：node gods_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const S = require('./shensha.js');
const T = require('./tools.js');
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/gods.json', import.meta.url), 'utf8'));
const IZ = JSON.parse(readFileSync(new URL('../app/fixtures/iztro_gods.json', import.meta.url), 'utf8'));

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const chartOf = (b, leap) => Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5], { leap });

check(eq(S.TWELVE_GOD_GROUPS.map((g) => ({ key: g.key, label: g.label, rule: g.rule, names: g.names, meanings: g.meanings })), DATA.groups), '十二神名稱、說明與 Flutter 版不一致');
check(eq(T.LAIYIN_MEANING, DATA.laiyinMeaning), '來因宮白話不一致');
check(eq(S.MING_ZHU, DATA.mingZhu) && eq(S.SHEN_ZHU, DATA.shenZhu), '命主／身主表不一致');
for (let z = 0; z < 12; z++) {
  check(eq(S.suiqianOf(z), DATA.flow[z].suiqian) && eq(S.jiangqianOf(z), DATA.flow[z].jiangqian), '流年歲前／將前 ' + Z.ZHI[z] + ' 不符');
}
for (const e of DATA.charts) {
  const c = chartOf(e.in, e.leap);
  const tag = e.in.join(' ') + ' ' + e.leap;
  check(S.mingZhu(c) === e.ming && S.shenZhu(c) === e.shen, tag + ' 命主身主 ' + S.mingZhu(c) + S.shenZhu(c) + ' ≠ ' + e.ming + e.shen);
  check(eq(S.twelveGodsOf(c), e.gods), tag + ' 十二神不符');
  check(T.laiyinIndex(c) === e.laiyin, tag + ' 來因宮 ' + T.laiyinIndex(c) + ' ≠ ' + e.laiyin);
  for (const [geng, exp] of Object.entries(e.selfHua)) {
    const cg = Z.chartFromSolar({ y: e.in[0], m: e.in[1], d: e.in[2], h: e.in[3], mi: e.in[4] }, e.in[5], { leap: e.leap, geng });
    check(eq(T.selfHuaOf(cg).map((h) => [h.palace, h.hua, h.star, h.centripetal]), exp), tag + ' ' + geng + ' 向心／離心自化不符');
  }
}
for (const e of IZ.charts) {
  const c = chartOf(e.in, '月中'); // iztro 閏月採「月中」
  const tag = 'iztro ' + e.in.join(' ');
  check(S.mingZhu(c) === e.ming && S.shenZhu(c) === e.shen, tag + ' 命主身主不符');
  check(eq(S.twelveGodsOf(c), e.gods), tag + ' 十二神不符');
}
if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 命主身主／十二神／來因宮／向心離心自化 ' + n + ' 項與 Flutter 版、iztro 一致');
