import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
global.window = globalThis;
const Z = require('./ziwei.js');
global.Ziwei = Z;
require('./patterns.js');
global.Shensha = require('./shensha.js');
require('./classical_encyclopedia.js');
require('./classical_texts.js');
const E = require('./encyclopedia.js');

function starPalace(ch, star) {
  for (const p of ch.palaces) {
    if ((p.stars || []).includes(star)) return p.index;
  }
  throw new Error('找不到星曜：' + star);
}

function overlayBoard(ch, extraStems) {
  const board = Z.boardOf(ch, true).map((col) => col.slice());
  const marks = ['祿', '權', '科', '忌'];
  const pos = new Map();
  for (const p of ch.palaces) {
    for (const s of (p.stars || [])) pos.set(s, p.index);
  }
  for (const st of extraStems) {
    const q = Z.sihuaQuad(st, ch.school);
    for (let i = 0; i < 4; i++) {
      const idx = pos.get(q[i]);
      if (idx !== undefined) {
        board[idx].push('化' + marks[i], q[i] + '化' + marks[i]);
      }
    }
  }
  return board;
}

const enc = globalThis.CLASSICAL_ENCYCLOPEDIA;
const texts = globalThis.CLASSICAL_TEXTS;
const basePat = globalThis.PATTERNS;

// 1. 四張格表 49 條編號完整性＋6 條幾何無解無死規則
const expectedTables = {
  '定富局': [1, 2, 3, 4, 5, 6],
  '定貴局': Array.from({ length: 27 }, (_, i) => i + 1),
  '定貧賤局': [1, 2, 3, 4, 5, 6, 7, 8],
  '定雜局': [1, 2, 3, 4, 5, 6, 7, 8],
};
const gotTables = { '定富局': [], '定貴局': [], '定貧賤局': [], '定雜局': [] };
const unreachable = [];
for (const p of enc.patterns) {
  const ct = p.classicTable;
  if (!ct) continue;
  gotTables[ct.table].push(ct.no);
  if (ct.strictStatus === 'unreachable') {
    unreachable.push(p.id);
    assert.ok(ct.geometryWhy && ct.geometryWhy.length > 0, `${p.id} missing geometryWhy`);
    if (p.id !== 'cai_yin_jia_yin') {
      assert.ok(!p.rule && !p.patternId, `${p.id} unreachable should not carry dead rule`);
    }
  }
}
for (const [tbl, exp] of Object.entries(expectedTables)) {
  assert.deepEqual(gotTables[tbl].slice().sort((a, b) => a - b), exp, `${tbl} numbers mismatch`);
}
assert.equal(unreachable.length, 6);

// 2. 古籍原文庫 3 書 39 段＋100% 雙向溯源
assert.equal(texts.books.length, 3);
const totalParas = texts.books.reduce((s, b) => s + b.chapters.reduce((cs, c) => cs + c.paragraphs.length, 0), 0);
assert.equal(totalParas, 39);
const patIds = new Set(enc.patterns.map((p) => p.id));
assert.equal(patIds.size, 114);
for (const p of enc.patterns) {
  assert.ok(p.sourceRef, `${p.id} missing sourceRef`);
  const found = E.findClassicalParagraph(texts, p.sourceRef);
  assert.ok(found, `${p.id} invalid sourceRef ${p.sourceRef}`);
  assert.ok((found.paragraph.patternIds || []).includes(p.id), `${p.sourceRef} patternIds missing ${p.id}`);
}
for (const b of texts.books) {
  for (const c of b.chapters) {
    for (const para of c.paragraphs) {
      for (const pid of (para.patternIds || [])) {
        assert.ok(patIds.has(pid), `${para.id} references unknown pattern ${pid}`);
      }
    }
  }
}

// 3. 天文幾何不變量＋全規則可達性
const baseHits = new Map(basePat.patterns.map((p) => [p.id, 0]));
const synth = E.buildClassicalRuleDataset(enc, basePat);
const classicalHits = new Map(synth.patterns.map((p) => [p.id, 0]));

const ZI = 0, CHOU = 1, YIN = 2, CHEN = 4, WU = 6, WEI = 7, SHEN = 8, XU = 10;
const MU_KU = new Set([CHOU, CHEN, WEI, XU]);
let chartCount = 0;

for (let y = 1984; y < 1996; y++) {
  for (let m = 1; m <= 12; m++) {
    for (let hz = 0; hz < 12; hz++) {
      const h = (hz * 2) % 24;
      const gender = (y + m + hz) % 2 === 0 ? '男' : '女';
      const ch = Z.chartFromSolar({ y, m, d: 15, h, mi: 30 }, gender);
      chartCount++;

      const ziweiI = ch.ziweiIndex;
      const tianfuI = starPalace(ch, '天府');
      const qishaI = starPalace(ch, '七殺');
      const wuquI = starPalace(ch, '武曲');
      const taiyangI = starPalace(ch, '太陽');
      const taiyinI = starPalace(ch, '太陰');
      const zuofuI = starPalace(ch, '左輔');
      const youbiI = starPalace(ch, '右弼');
      const wcI = starPalace(ch, '文昌');
      const wqI = starPalace(ch, '文曲');
      const lcI = starPalace(ch, '祿存');
      const qyI = starPalace(ch, '擎羊');
      const tlI = starPalace(ch, '陀羅');

      assert.equal((ziweiI + tianfuI) % 12, 4);
      if (ziweiI === WU) {
        assert.deepEqual([tianfuI, qishaI, wuquI], [XU, CHEN, YIN]);
      }
      assert.equal((taiyangI + taiyinI) % 12, 2);
      assert.equal(taiyangI === taiyinI, taiyangI === CHOU || taiyangI === WEI);
      if (taiyangI === WU) assert.equal(taiyinI, SHEN);
      assert.equal((zuofuI + youbiI) % 12, 2);
      assert.equal((wcI + wqI) % 12, 2);
      assert.ok(!MU_KU.has(lcI));
      assert.equal(qyI, (lcI + 1) % 12);
      assert.equal(tlI, (lcI + 11) % 12);
      assert.equal(ch.mingIndex === ch.shenIndex, ch.hourZhi === ZI || ch.hourZhi === WU);

      const marks = ch.palaces.flatMap((p) => Object.values(p.sihua || {}));
      assert.equal(marks.length, 4);
      assert.deepEqual(new Set(marks), new Set(['祿', '權', '科', '忌']));

      for (const hit of Z.findPatterns(ch, basePat, null, true)) {
        baseHits.set(hit.id, (baseHits.get(hit.id) || 0) + 1);
      }
      for (const hit of Z.findPatterns(ch, synth, null, true)) {
        classicalHits.set(hit.id, (classicalHits.get(hit.id) || 0) + 1);
      }
    }
  }
}

// 補測疊加運限化忌（大限＋流年兩層，供「雙忌夾」「雙忌夾忌」驗證無死規則）
for (const [y, m, d, h, mi, g] of [
  [1990, 7, 12, 4, 56, '男'],
  [1985, 2, 19, 23, 15, '女'],
  [1978, 11, 8, 14, 10, '男'],
]) {
  const sample = Z.chartFromSolar({ y, m, d, h, mi }, g);
  for (let s1 = 0; s1 < 10; s1++) {
    for (let s2 = s1; s2 < 10; s2++) {
      const ov = overlayBoard(sample, [s1, s2]);
      for (const hit of Z.findPatterns(sample, basePat, ov, true)) {
        baseHits.set(hit.id, (baseHits.get(hit.id) || 0) + 1);
      }
      for (const hit of Z.findPatterns(sample, synth, ov, true)) {
        classicalHits.set(hit.id, (classicalHits.get(hit.id) || 0) + 1);
      }
    }
  }
}

const deadBase = [...baseHits.entries()].filter(([, c]) => c === 0).map(([k]) => k);
const deadClassical = [...classicalHits.entries()].filter(([, c]) => c === 0).map(([k]) => k);
assert.deepEqual(deadBase, [], 'Unreachable base rules: ' + deadBase.join(','));
assert.deepEqual(deadClassical, [], 'Unreachable classical rules: ' + deadClassical.join(','));

// 4. 〈定雜局〉運限引擎觸發＋age 篩選
let dzHitsTotal = 0;
for (const [y, m, d, h, mi, g] of [
  [1990, 7, 12, 4, 56, '男'],
  [1985, 2, 19, 23, 15, '女'],
  [1978, 11, 8, 14, 10, '男'],
  [1995, 8, 22, 6, 30, '女'],
]) {
  const c = Z.chartFromSolar({ y, m, d, h, mi }, g);
  const hits = E.detectDingZa(Z, c, { shensha: global.Shensha });
  dzHitsTotal += hits.length;
  const filtered = E.detectDingZa(Z, c, { shensha: global.Shensha, age: 25 });
  for (const ah of filtered) {
    if (ah.unit === '大限') assert.ok(25 >= ah.startAge && 25 <= ah.endAge);
    else assert.ok(25 === ah.startAge || 25 === ah.endAge);
  }
}
assert.ok(dzHitsTotal > 0);

console.log(`PASS pattern_reachability_test.mjs: ${chartCount} charts, ${baseHits.size} base rules, ${classicalHits.size} classical rules, 49 classicTable & 39 paragraphs OK`);
