/**
 * 階段 8 對跑：JS（extra.js）vs Python（app/test_stage8.py 產出的 fixtures/stage8.json）
 * 用法: node extra_test.mjs
 */
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const X = require('./extra.js')(Z);
const F = JSON.parse(readFileSync(new URL('../app/fixtures/stage8.json', import.meta.url), 'utf8'));
const problems = [];
const parse = (s) => { const [d, t] = s.split('T'); const [y, m, dd] = d.split('-').map(Number); const [h, mi] = t.split(':').map(Number); return { y, m, d: dd, h, mi }; };
const fmt = (c) => `${c.y}-${String(c.m).padStart(2, '0')}-${String(c.d).padStart(2, '0')}T${String(c.h).padStart(2, '0')}:${String(c.mi).padStart(2, '0')}`;

for (const s of F.solar) {
  const [lon, region] = X.PLACES[s.place];
  const r = X.trueSolar(parse(s.clock), lon, region);
  if (fmt(r.true) !== s.true) problems.push(`solar ${s.clock} ${s.place}: ${fmt(r.true)} != ${s.true}`);
  if (Math.abs(r.eotMin - s.eot) > 1e-3) problems.push(`eot ${s.clock}: ${r.eotMin} != ${s.eot}`);
}
const chartOf = (dt, g) => Z.chartFromSolar(parse(dt), g);
for (const p of F.pillars) {
  const got = X.pillars(chartOf(p.dt, p.gender), parse(p.dt)).map(([a, b]) => Z.GAN[a] + Z.ZHI[b]).join('');
  if (got !== p.pillars) problems.push(`pillars ${p.dt}: ${got} != ${p.pillars}`);
}
for (const s of F.synastry) {
  const got = X.synastry(chartOf(...s.me), parse(s.me[0]), chartOf(...s.other), parse(s.other[0]));
  if (JSON.stringify(got) !== JSON.stringify(s.result)) problems.push(`synastry ${s.me} x ${s.other}: ${JSON.stringify(got)}`);
}
const [y, m, d] = F.rectify.date.split('-').map(Number);
const rc = X.rectify(y, m, d, F.rectify.gender);
if (JSON.stringify(rc) !== JSON.stringify(F.rectify.result)) problems.push('rectify 不一致');
if (!X.nearHourBoundary(20, 55) || X.nearHourBoundary(20, 0)) problems.push('時辰邊界');

console.log((problems.length ? 'FAIL' : 'PASS') + `  ${problems.length} problems / ${F.solar.length} solar / ${F.synastry.length} synastry`);
problems.forEach((p) => console.log(' -', p));
process.exit(problems.length ? 1 : 0);
