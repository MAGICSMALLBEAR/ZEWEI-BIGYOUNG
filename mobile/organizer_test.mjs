import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const O = require('./organizer.js'), B = require('./backup.js'), P = require('./personal_data.js');
const fixture = JSON.parse(fs.readFileSync(new URL('../app/fixtures/personal_features.json',import.meta.url),'utf8'));
const original = P.copy(fixture.data);
const at = '2026-11-18T00:00:00.000Z', later = '2026-11-19T00:00:00.000Z';
const tests=[];
function test(name,fn) { fn();tests.push(name); }
const deleted = () => O.capture(original,{...P.copy(original),records:original.records.filter(r=>r.id!=='a')},at);
test('刪除命盤保留原始資料及關聯事件',()=>{
  const d=deleted();assert.equal(d.records.length,1);assert.equal(d.recovery[0].before.notes,original.records[0].notes);
  assert.deepEqual(d.events,original.events);assert.deepEqual(d.snapshots,original.snapshots);
  const r=O.recover(d,'records/a',false,later);assert.deepEqual(r.records.find(r=>r.id==='a'),original.records[0]);
  assert.equal(r.recovery[0].state,'restored');assert.ok(!('before' in r.recovery[0]));
});
test('舊備份不復活刪除，永久清除不保留內容',()=>{
  const d=deleted();assert.equal(O.normalize({...d,records:original.records}).records.length,1);
  const purged=O.recover(d,'records/a',true,later);assert.equal(purged.recovery[0].state,'purged');assert.ok(!purged.recovery[0].before);
  assert.throws(()=>O.recover(purged,'records/a'),/已處理/);
  assert.equal(O.mergeRows(d.recovery,purged.recovery)[0].state,'purged');
});
test('復原分類只回復該欄位，保留之後修改的姓名與筆記',()=>{
  const after=P.copy(original);after.records[0].category='研究';after.records[0].tags=['新標籤'];
  const captured=O.capture(original,after,at), entry=captured.recovery.find(r=>r.type==='batch');
  captured.records[0].notes='後來筆記';
  const restored=O.recover(captured,entry.id,false,later);
  assert.deepEqual(restored.records[0].tags,original.records[0].tags);assert.equal(restored.records[0].notes,'後來筆記');
  assert.equal(O.capture(captured,restored,later).recovery.filter(r=>r.type==='batch').length,1);
  captured.records[0].category='再次修改';assert.throws(()=>O.recover(captured,entry.id),/再次修改/);
});
test('事件與占卦可刪除復原，遺失編號的舊事件不會誤比對',()=>{
  const d=O.capture(original,{...P.copy(original),events:[],divinations:[]},at);
  for(const e of original.events) assert.ok(d.recovery.some(r=>r.section==='events' && r.key===e.id));
  let next=d;for(const r of d.recovery) next=O.recover(next,r.id,false,later);
  assert.deepEqual(next.events,original.events);assert.deepEqual(next.divinations,original.divinations);
});
test('統一搜尋按種類、人物、多詞搜尋且不索引憑證與回收內容',()=>{
  const d=P.copy(original);d.settings.gemini_api_key='never-index-key';d.learning.x={note:'測試學習記錄'};
  const index=O.index(d,[{title:'測試教材',text:'內容',source:'原文 p3'}]);
  assert.equal(O.search(index,'never-index-key').length,0);
  assert.equal(O.search(index,'測試 學習','學習筆記').length,1);
  assert.equal(O.search(index,'測試','全部','a').length,0);
  assert.ok(O.search(index,'原文','教材').length);
  assert.ok(!O.index(deleted()).some(r=>r.profile==='a'));
});
test('回驗日期與完成待辦獨立於人工應驗判斷',()=>{
  const s=original.snapshots[0], beforeAnswer=s.answer;
  let d=O.followup(original,'snapshots',s.id,{due:'2026-11-18',note:'回頭檢核'},at);
  assert.equal(O.pending(d,'2026-11-17').length,0);assert.equal(O.pending(d,'2026-11-18').length,1);
  const ics=O.followupIcs(O.calendarTasks(d));
  assert.match(ics,/DTSTART;VALUE=DATE:20261118/);
  assert.match(ics,/TRIGGER;RELATED=START:PT9H0M/);
  assert.ok(!ics.includes('回頭檢核'));
  const moved=O.followup(d,'snapshots',s.id,{due:'2026-12-31'},later);
  const movedIcs=O.followupIcs(O.calendarTasks(moved));
  assert.ok(movedIcs.includes(ics.match(/UID:review-\w+@ziwei/)[0]));
  assert.match(movedIcs,/DTEND;VALUE=DATE:20270101/);
  d=O.followup(d,'snapshots',s.id,{state:'done'},later);assert.equal(O.pending(d,'2026-11-20').length,0);
  assert.equal(O.calendarTasks(d).length,0);
  assert.equal(d.snapshots[0].answer,beforeAnswer);assert.deepEqual(d.snapshots[0].review,s.review);
  assert.throws(()=>O.followup(d,'snapshots',s.id,{due:'2026-02-30'}),/格式/);
  assert.throws(()=>O.followup(d,'events','missing',{due:'2026-11-18'}),/不存在/);
});
test('刪除的事件不再產生到期提醒，復原後恢復',()=>{
  const e=original.events[0];let d=O.followup(original,'events',e.id,{due:'2026-11-18'},at);
  const before=P.copy(d);d.events=d.events.filter(r=>r.id!==e.id);d=O.capture(before,d,at);
  assert.equal(O.pending(d,'2026-11-18').length,0);
  assert.equal(O.pending(O.recover(d,'events/'+e.id,false,later),'2026-11-18').length,1);
});
test('拒絕損壞復原資料與重複編號',()=>{
  const d=deleted();d.recovery[0].key='bad';assert.throws(()=>O.normalize(d),/格式/);
  const repeated=deleted();repeated.recovery.push(repeated.recovery[0]);assert.throws(()=>O.normalize(repeated),/重複/);
  assert.equal(O.dateOK('2026-02-29'),false);assert.equal(O.dateOK('2028-02-29'),true);
});
test('備份合併保留復原與待辦，回收標記不依賴還原設定',()=>{
  let d=O.followup(deleted(),'snapshots',original.snapshots[0].id,{due:'2026-11-18'},at);
  const parsed=B.parseBackup(JSON.stringify({format:B.FORMAT,schema:1,data:d}));
  const snap={history:original.records.map(B.toPwaRecord),school:B.toPwaRecord(original.records[0]),extra:{},learning:{}};
  const merged=B.merge(snap,parsed,{restoreSettings:false});
  assert.equal(merged.history.filter(r=>r.id==='a').length,0);assert.equal(merged.extra.followups.length,1);
  fs.writeFileSync(new URL('../app/fixtures/organizer_pwa_backup.json',import.meta.url),JSON.stringify({format:B.FORMAT,schema:1,data:d},null,2)+'\n');
});
console.log('PASS organizer '+tests.length+' cases: recovery, conflict-safe undo, search, followups, backup');
