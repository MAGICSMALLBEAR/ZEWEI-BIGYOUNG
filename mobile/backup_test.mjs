// 完整備份：與 App 互通
//   還原 App 備份（app/fixtures/app_backup.json，由 flutter_app/tool/export_backup.dart 產生）→ 合併 → 再匯出，
//   App 獨有資料與每張盤的門派、運限選擇都不能遺失；金鑰不能出現在備份。
//   PWA 匯出的樣本寫在 app/fixtures/pwa_backup.json，由 Flutter 的 backup_interop_test 檢查 App 能還原：
//   node backup_test.mjs --write   重產樣本
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const B = require('./backup.js');
const APP = readFileSync(new URL('../app/fixtures/app_backup.json', import.meta.url), 'utf8');
const PWA_FIXTURE = new URL('../app/fixtures/pwa_backup.json', import.meta.url);

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };

// PWA 本機：一筆已存（與 App 的 rec-app-3 同生辰、沒有 id）、一筆最近排盤（未存）
const local = {
  history: [
    { date: '2001-06-01', time: '09:10', gender: '女', year: '2026', geng: '陽武同相', place: '', lateZi: '隔日', leap: '月中', twin: 1,
      name: 'PWA 名字', category: '家人', tags: ['本機'], notes: '', saved: true, savedAt: '2026-11-01T00:00:00Z', centerNote: '本機中宮', palaceNotes: { '夫妻': 'PWA 寫的夫妻宮筆記' } },
    { date: '1999-01-01', time: '12:00', gender: '男', year: '2026', geng: '陽武同相', place: '', lateZi: '隔日', leap: '月中', twin: 1, tags: [] },
  ],
  categories: ['家人'],
  divinations: [{ id: 'div-pwa-1', time: '2026-11-05T09:00:00.000Z', topic: '感情', question: '他會回來嗎', category: '感情', group: '', tags: [], outcome: '未回饋' }],
  divCats: ['自建占卦分類'],
  divGroups: [],
  learning: { 'section:13:02:00': { read: true } },
  prefs: { theme: 'dark', textScale: 1.3 },
  school: { geng: '陽武同相', lateZi: '隔日', leap: '月中' },
  labelLayers: 1, showShensha: true, showGods: false,
};

// 1) 解析 App 備份
const inc = B.parseBackup(APP);
check(inc.kind === 'full' && inc.records.length === 3 && inc.divinations.length === 1, 'App 備份應解析出 3 筆命盤、1 筆占卦');
check(!JSON.stringify(inc).includes('SHOULD-NOT-LEAK'), 'App 備份本來就不含金鑰');
const sum = B.summary(local, inc);
check(sum.records === 3 && sum.duplicates === 1 && sum.appOnly === 4, '還原預覽筆數 ' + JSON.stringify(sum));

// 2) 合併（預設：同生辰保留本機、還原設定）
const merged = B.merge(local, inc, {});
const saved = merged.history.filter((i) => i.saved);
check(saved.length === 3 && merged.history.length === 4, '合併後 3 筆已存＋1 筆最近排盤，實得 ' + saved.length + '／' + merged.history.length);
const r1 = saved.find((i) => i.id === 'rec-app-1');
check(r1 && r1.geng === '陽武陰同' && r1.lateZi === '當日' && r1.leap === '本月' && r1.twin === 2 && r1.year === '2026', 'App 命盤的門派、雙胞胎、流年應轉成 PWA 欄位');
check(r1 && r1.centerNote === '{姓名} 問：換工作' && r1.flow && r1.flow.day === 5 && r1.relationship === '朋友', 'App 命盤的中宮文字、運限選擇、關係應保留');
check(r1 && r1.palaceNotes && r1.palaceNotes['官祿'] === '2024 換工作應驗', 'App 命盤的宮位筆記應保留');
const r2 = saved.find((i) => i.id === 'rec-app-2');
check(r2 && r2.year === '' && r2.category === '教材範例', '沒有流年的 App 命盤');
const r3 = saved.find((i) => i.date === '2001-06-01');
check(r3 && r3.name === 'PWA 名字' && r3.id === 'rec-app-3' && r3.centerNote === '本機中宮', '同生辰保留本機資料、接收 App 的 id');
check(r3 && r3.palaceNotes && r3.palaceNotes['夫妻'] === 'PWA 寫的夫妻宮筆記', 'PWA 的宮位筆記應保留');
check(merged.divinations.length === 2 && merged.learning['section:12:01:48'].note === '筆記' && merged.learning['section:13:02:00'].read, '占卦與學習紀錄合併');
check(merged.prefs.theme === 'dark' && merged.prefs.textScale === 1.15 && merged.prefs.palaceCareer === '事業' && merged.prefs.arrowStyle.head === 'triangle',
  '顯示設定以備份為主，PWA 獨有的深色設定保留');
check(merged.school.geng === '陽武陰同' && merged.labelLayers === 2 && merged.showShensha === false && merged.showGods === true, '門派與盤面設定');
check(merged.categories.includes('讀書會') && merged.categories.includes('家人') && merged.divCats.includes('自建占卦分類'), '自建分類合併');
check(merged.extra.events.length === 1 && merged.extra.places.length === 1 && merged.extra.partners.length === 1 && merged.extra.assessments.length === 1, 'App 獨有資料保留');

// 3) 以備份覆蓋同編號
const over = B.merge(local, inc, { overwrite: true });
check(over.history.find((i) => i.date === '2001-06-01').name === 'App 端名字', 'overwrite 時同生辰以備份為主');
const keep = B.merge(local, inc, { restoreSettings: false });
check(keep.prefs.textScale === 1.3 && keep.school.geng === '陽武同相', '不還原設定時保留本機設定');

// 4) 再匯出回 App 格式：App 資料不遺失、金鑰不外洩
merged.extra.settings.gemini_api_key = 'AIza-SHOULD-NOT-LEAK';
const back = B.toBackup(merged, new Date('2026-11-12T00:00:00Z'));
const text = JSON.stringify(back);
check(back.format === 'tw.dageng.ziwei.backup' && back.schema === 1, '匯出格式與 App 相同');
check(back.data.records.length === 3 && !back.data.records.some((r) => r.date === '1999-01-01'), '只匯出已儲存的命盤');
const b1 = back.data.records.find((r) => r.id === 'rec-app-1');
check(b1 && b1.school.geng === '陽武陰同' && b1.twinOrder === 2 && b1.year === 2026 && b1.flow.day === 5 && !('twin' in b1) && !('saved' in b1), '命盤轉回 App 欄位');
check(back.data.records.find((r) => r.date === '2001-06-01').id === 'rec-app-3', '同一張盤匯回 App 時用 App 的 id');
check(back.data.settings.ttsRate === 1.25 && back.data.settings.customCategories.includes('讀書會'), 'App 獨有設定（朗讀語速）保留');
check(back.data.events.length === 1 && back.data.partners.length === 1 && back.data.places.length === 1 && back.data.assessments.length === 1, 'App 獨有資料匯回');
check(!text.includes('SHOULD-NOT-LEAK') && !('gemini_api_key' in back.data.settings), '金鑰不入備份');
back.data.records.forEach((r) => { try { B.checkRecord(r); check(true, ''); } catch (e) { check(false, '匯出的命盤不合格：' + e.message); } });

// 5) 錯誤與舊格式
const bad = (t, msg) => { try { B.parseBackup(t); check(false, '應拒絕：' + msg); } catch (e) { check(e.message.includes(msg), '錯誤訊息「' + e.message + '」應含「' + msg + '」'); } };
bad('{', '不是有效的 JSON');
bad('{"format":"x","schema":1,"data":{}}', '無法辨認');
bad(JSON.stringify({ format: B.FORMAT, schema: 1, data: { records: [{ date: '1990-02-30', time: '04:56', gender: '男' }] } }), '不存在');
bad(JSON.stringify({ format: B.FORMAT, schema: 1, data: { records: [{ date: '1990-01-01', time: '4:56', gender: '男' }] } }), '時間格式');
check(B.parseBackup('{"app":"ziwei","version":1,"input":{"date":"1990-07-12"}}').kind === 'single', '舊版單張命盤 JSON 仍可匯入');

// 6) PWA 匯出樣本（給 Flutter 端檢查 App 能還原）
const sample = B.toBackup(B.merge(local, inc, {}), new Date('2026-11-12T00:00:00Z'));
const sampleText = JSON.stringify(sample, null, 1) + '\n';
if (process.argv.includes('--write')) writeFileSync(PWA_FIXTURE, sampleText);
let fixture = '';
try { fixture = readFileSync(PWA_FIXTURE, 'utf8'); } catch (e) { /* 尚未產生 */ }
check(fixture === sampleText, 'app/fixtures/pwa_backup.json 與目前匯出結果不同（備份規則改過就加 --write 重產）');

// 7) 畫筆標註備份往返與上限檢查（不更動既有 fixture 樣本）
const annoStrokes = [
  { k: 'pen', c: '#d32f2f', w: 0.007, p: [[0.1, 0.2], [0.3, 0.4]] },
  { k: 'text', c: '#212121', w: 0.007, p: [[0.5, 0.5]], t: '流年提醒' },
];
const annoSnap = {
  ...local,
  history: [{
    date: '1995-05-05', time: '08:00', gender: '男', year: '2026', geng: '陽武同相', place: '', lateZi: '隔日', leap: '月中', twin: 1,
    name: '畫筆備份', category: '朋友', tags: [], notes: '', saved: true, annotations: { v: 1, strokes: annoStrokes },
  }],
};
const annoBack = B.parseBackup(JSON.stringify(B.toBackup(annoSnap, new Date('2026-11-24T00:00:00Z'))));
const annoMerged = B.merge({ ...local, history: [] }, annoBack, {});
check(annoMerged.history[0].annotations && annoMerged.history[0].annotations.strokes.length === 2 &&
  annoMerged.history[0].annotations.strokes[1].t === '流年提醒', '畫筆標註隨完整備份無損往返');
const tooMany = Array.from({ length: 401 }, () => ({ k: 'pen', c: '#d32f2f', w: 0.007, p: [[0.1, 0.1]] }));
bad(JSON.stringify({ format: B.FORMAT, schema: 1, data: { records: [{ date: '1990-01-01', time: '04:56', gender: '男', annotations: { v: 1, strokes: tooMany } }] } }), '筆跡格式');
bad(JSON.stringify({ format: B.FORMAT, schema: 1, data: { records: [{ date: '1990-01-01', time: '04:56', gender: '男', annotations: { v: 1, strokes: 'x' } }] } }), '筆跡格式');

if (fails.length) {
  console.log('FAIL 完整備份 ' + fails.length + ' 項');
  fails.slice(0, 12).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 完整備份與 App 互通 ' + n + ' 項');
