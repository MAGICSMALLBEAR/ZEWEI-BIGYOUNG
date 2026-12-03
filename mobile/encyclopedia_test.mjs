import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
global.window = globalThis;
const Z = require('./ziwei.js');
global.Ziwei = Z;
require('./patterns.js');
global.Shensha = require('./shensha.js');
const T = require('./tools.js');
global.ZiweiTools = T;
const SM = require('./study_marks.js');
global.ZiweiStudyMarks = SM;
require('./classical_encyclopedia.js');
require('./classical_texts.js');
const E = require('./encyclopedia.js');

const raw = globalThis.CLASSICAL_ENCYCLOPEDIA;
const textsLib = globalThis.CLASSICAL_TEXTS;
const basePatterns = globalThis.PATTERNS;
const jian = JSON.parse(fs.readFileSync(new URL('./jian_examples.json', import.meta.url), 'utf8')).examples;

assert.equal(raw.patterns.length, 114, '114 classical patterns');
assert.deepEqual(
  raw.chapters.map((c) => raw.patterns.filter((p) => p.chapter === c.id).length),
  [11, 2, 37, 2, 2, 5, 17, 7, 8, 22, 1],
  'Exact chapter counts [11, 2, 37, 2, 2, 5, 17, 7, 8, 22, 1]'
);

const tblGroups = E.groupByClassicTable(raw);
assert.deepEqual(tblGroups.map((g) => g.patterns.length), [6, 27, 8, 8], 'Four classic tables sum to 49');

const samples = E.chartsFromExamples(Z, jian, Z.School ? Z.School.standard : undefined);
assert.equal(samples.length, 60, '60 jian sample charts');

for (const s of samples) {
  const hits = E.matchClassicalPatterns(Z, s.chart, raw, basePatterns, { includeBorrowed: true });
  assert.ok(Array.isArray(hits));
  assert.ok(!hits.some((h) => h.pattern.classicTable && h.pattern.classicTable.unit === '運限'));
}

const stats = E.patternFrequencyStats(Z, samples, raw, basePatterns);
assert.equal(stats.length, 114);
assert.ok(stats[0].count >= stats[113].count);

const target = raw.patterns.find((p) => p.id === 'shi_zhong_yin_yu');
assert.ok(target);
assert.equal(E.searchPatterns(raw, '石中隱玉')[0].id, 'shi_zhong_yin_yu');
assert.equal(E.groupByChapter(raw).length, 11);
assert.ok(E.groupByStar(raw).reduce((sum, g) => sum + g.patterns.length, 0) >= 114);

assert.equal(textsLib.books.length, 3);
assert.equal(E.findClassicalParagraph(textsLib, 'qs-tw-1').book.slug, 'quanshu');
assert.ok(E.searchClassicalTexts(textsLib, '石中隱玉').length > 0);
assert.ok(Array.isArray(E.detectDingZa(Z, samples[0].chart, { shensha: global.Shensha })));

const vr = E.verifyClassicalPattern(Z, target, samples, raw, basePatterns, []);
assert.equal(vr.totalSamples, 60);

const learning = {};
const [hk, hv] = SM.highlight(E.patternFullText(target), E.CLASSIC_BOOK_ID, target.index, target.original, 0, 'yellow', 'JS劃線測試');
learning[hk] = hv;
assert.equal(E.allClassicMarks(SM, learning, raw).length, 1);

learning[E.theoryNoteKey(target.id)] = E.buildTheoryNoteValue(target.id, '高度應驗', '筆記');
assert.equal(E.readTheoryNote(learning, target.id).verdict, '高度應驗');

const sn = E.analyzeSouthNorth(Z, T, samples[0].chart, raw, basePatterns);
assert.ok(sn.laiyinPalace.length > 0 && sn.natalHuaRows.length === 4);

console.log('PASS encyclopedia_test.mjs: 114 patterns, 49 classicTable, 3 books, 60 examples, StudyMarks & South/North OK');
