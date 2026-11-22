// mobile/star_system_test.mjs - 中州派星系架構深化測試（與 Flutter 對跑）
import fs from 'node:fs';
import Z from './ziwei.js';
import SS from './star_system.js';

const DATA = JSON.parse(fs.readFileSync(new URL('../app/fixtures/star_system.json', import.meta.url), 'utf8'));
const fails = [];

function eq(got, want, label) {
  const g = JSON.stringify(got);
  const w = JSON.stringify(want);
  if (g !== w) {
    fails.push(label + '：\n  got  ' + g + '\n  want ' + w);
  }
}

for (let caseIdx = 0; caseIdx < DATA.cases.length; caseIdx++) {
  const cData = DATA.cases[caseIdx];
  const b = cData.birth;
  const chart = Z.chartFromSolar({ y: b[0], m: b[1], d: b[2], h: b[3], mi: b[4] }, b[5]);
  const tag = '[' + caseIdx + '] ' + b[0] + '-' + b[1] + '-' + b[2] + ' ' + b[3] + ':' + b[4] + ' ' + b[5];

  // 1. 12 宮星系原型檢驗
  const gotSystems = [];
  for (let i = 0; i < 12; i++) {
    const s = SS.identifyStarSystem(chart, i);
    gotSystems.push({
      palace: i,
      systemName: s.systemName,
      archetype: s.archetype,
      mainStars: s.mainStars,
      isBorrowed: s.isBorrowed,
    });
  }
  eq(gotSystems, cData.systems, tag + ' systems');

  // 2. 三方四正星情量化檢驗
  const sanfangPalaces = [
    chart.mingIndex,
    (chart.mingIndex - 4 + 12) % 12,
    (chart.mingIndex - 8 + 12) % 12,
    (chart.mingIndex + 6) % 12,
  ];
  const gotSanfang = sanfangPalaces.map((p) => {
    const ev = SS.evaluateSanfangWeights(chart, p);
    return {
      palace: p,
      baiguanScore: ev.baiguanScore,
      shajiScore: ev.shajiScore,
      netScore: ev.netScore,
      baiguanTier: ev.baiguanTier,
      structureGrade: ev.structureGrade,
    };
  });
  eq(gotSanfang, cData.sanfang, tag + ' sanfang');

  // 3. 中州派特殊格局檢驗
  const gotPatterns = SS.scanZhongzhouPatterns(chart).map((pt) => ({
    name: pt.name,
    auspicious: pt.isAuspicious,
    palaces: pt.palaces,
    stars: pt.stars,
  }));
  eq(gotPatterns, cData.patterns, tag + ' patterns');
}

if (fails.length) {
  console.log('FAIL 中州派星系架構深化 ' + fails.length + ' 項不一致');
  fails.slice(0, 10).forEach((f) => console.log(' ', f));
  process.exit(1);
}
console.log('PASS 中州派星系架構深化 6 盤全項與 Flutter 版一致');
