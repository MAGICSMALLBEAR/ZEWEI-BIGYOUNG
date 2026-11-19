import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const R = require('./research.js'), I = require('./chart_import.js'), O = require('./organizer.js');
const B = require('./backup.js');
const fixture = JSON.parse(readFileSync(new URL('../app/fixtures/research_features.json', import.meta.url), 'utf8'));
const { csv, ...data } = fixture;
const entries = I.preview('\uFEFF' + csv, [], p => p === '台北' ? {id:p,name:p} : null);
assert.deepEqual(entries.map(r => r.line), [2,4,5,6,7]);
assert.equal(entries[0].record.name, '甲,乙');
assert.equal(entries[0].record.time, '07:05');
assert.equal(entries[0].record.notes, '兩行\n引號"測試"');
assert.equal(entries[1].record.hourUnknown, true);
assert.equal(entries[1].record.time, '12:00');
assert.deepEqual(entries[1].place, {id:'csv-place:330:77200000',name:'自訂時區',longitude:77.2,offsetMinutes:330});
assert.deepEqual(entries.slice(2).map(e => !!e.error), [true,true,true]);
assert.throws(() => I.preview('姓名,姓名,生日,性別\n甲,甲,1990-01-01,女', [], () => null), /欄名重複/);
assert.throws(() => I.preview('姓名,生日,性別\n"甲', [], () => null), /引號未結束/);
const imported = I.apply(data, entries, {});
assert.equal(imported.records.length, 5);
assert.throws(() => I.apply(imported, entries, {}), /重新預覽/);

const scanned = I.duplicates(data.records);
assert.deepEqual(scanned[0].map(r => r.id), ['retain','duplicate']);
const merged = I.mergeDuplicate(data, ...scanned[0]);
assert.equal(merged.records.length, 2);
assert.equal(merged.records[0].time, '04:56');
assert.equal(merged.records[0].notes, '主檔筆記\n\n來源筆記');
assert.equal(merged.records[0].palaceNotes.命宮, '主宮位筆記\n\n來源宮位筆記');
assert.equal(merged.events.find(e => e.id === 'e1').profile,'retain');
assert.equal(merged.events.find(e => e.id === 'unresolved').profile,'1990-07-12|男|');
assert.equal(merged.snapshots[0].profile,'retain');
assert.equal(merged.snapshots[0].input.time,'05:05');
assert.deepEqual(merged.followups, data.followups);
const oldRows = O.normalize({ ...merged, events:data.events });
assert.equal(oldRows.events[0].profile,'retain');
assert.equal(O.recover(merged,'records/duplicate').records.length,3);
assert.throws(() => I.mergeDuplicate(data, {...data.records[0],notes:'變更'}, data.records[1]), /重新比較/);
const timeline = R.timeline(merged, merged.records[0], '官祿');
assert.deepEqual(timeline.map(r => r.title), ['後續核對','工作發展','入職']);
assert.equal(timeline[2].dateLabel,'2022 年農曆 5 月');
assert.deepEqual(R.reviewCounts(merged.snapshots,'模型').get('test-model'), {'待驗證':0,'應驗':0,'部分應驗':1,'未應驗':0});
assert.equal(R.report(merged.records[0],2026,['摘要'],true).includes('主檔筆記'),false);
assert.equal(R.report(merged.records[0],2026,['摘要'],true).includes('1990-07-12'),false);

const card = data.learning['study-card:c1'];
const wrong = R.reviewed(card,false,new Date(2026,10,18,12));
assert.deepEqual([wrong.due,wrong.mistakes,wrong.lastResult],['2026-11-19',1,'wrong']);
const good = R.reviewed(R.reviewed(wrong,true,new Date(2026,10,19,12)),true,new Date(2026,10,20,12));
assert.deepEqual([good.due,good.attempts,good.streak],['2026-11-23',3,2]);
const shared = {...merged, learning:{'study-card:c1':good}};
const backup = B.parseBackup(JSON.stringify({format:B.FORMAT,schema:1,data:shared}));
const roundtrip = B.merge({ history:[], learning:data.learning, extra:{}, school:{} },backup,{restoreSettings:false});
assert.equal(roundtrip.learning['study-card:c1'].due,'2026-11-23');
assert.equal(roundtrip.extra.events[0].profile,'retain');
assert.equal(roundtrip.extra.recovery.find(r => r.key === 'duplicate').mergedInto,'retain');

// 報告章節範本與複習卡編輯／封存／自訂間隔
const tpls = R.upsertReportTemplate({}, { name: '年度檢視', mask: true, summary: true, sources: true, notes: false, topics: ['wealth', 'career'] });
assert.equal(tpls.length, 1);
assert.deepEqual(tpls[0].topics, ['career', 'wealth']);
const tplBackup = B.parseBackup(JSON.stringify({ format: B.FORMAT, schema: 1, data: { ...shared, settings: { reportTemplates: tpls } } }));
assert.equal(tplBackup.settings.reportTemplates[0].name, '年度檢視');
assert.equal(R.deleteReportTemplate({ reportTemplates: tpls }, '年度檢視').length, 0);

const editedCard = R.updateCard(good, { question: '化忌的化解原則？', due: '2026-12-01', customIntervals: [2, 5, 12], archived: true }, new Date(2026, 10, 21, 12));
assert.equal(editedCard.archived, true);
assert.deepEqual(editedCard.customIntervals, [2, 5, 12]);
const unarchived = R.updateCard(editedCard, { archived: false }, new Date(2026, 10, 22, 12));
assert.equal(unarchived.archived, undefined);
const nextReview = R.reviewed(unarchived, true, new Date(2026, 10, 22, 12));
// streak 2 -> 3 => customIntervals[2] = 12 days => 2026-11-22 + 12 = 2026-12-04
assert.equal(nextReview.due, '2026-12-04');
assert.throws(() => R.parseIntervals('0,5'), /1–365/);
console.log('PASS research CSV preview, merge redirection, timeline, report templates and study card management');
