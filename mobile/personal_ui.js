(function (root) {
  'use strict';
  function create(d) {
    const { $, Z, B, P, C, escHtml: esc, showSheet, closeSheet, store, history, saveBlob, snapshot, readAppExtra, writeAppExtra, currentInput, chartOfInput, birthTime, applyInput, readSchoolStore, writeSchoolStore, submit } = d;
    const action = fn => { d.state().sheetAct = fn; };
    const appData = () => B.toBackup(snapshot()).data;
    const option = (v, label, selected) => '<option value="' + esc(v) + '"' + (selected ? ' selected' : '') + '>' + esc(label) + '</option>';
    const json = key => { try { return JSON.parse(store(key) || '{}'); } catch (_) { return {}; } };
    const download = (data, name) => saveBlob(new Blob([JSON.stringify({ format: B.FORMAT, schema: B.SCHEMA, createdAt: new Date().toISOString(), data }, null, 1)], { type: 'application/json' }), name);
    const AB = () => root.ZiweiAutoBackup || (typeof require === 'function' ? require('./auto_backup.js') : null);
    function backup(storageNote = '', autoNote = '') {
      const s = P.status(appData(), json('ziwei.backupState'));
      const time = v => v ? new Date(v).toLocaleString() : '尚無紀錄';
      const st = d.storageInfo ? d.storageInfo() : null;
      const fmtBytes = (b) => b >= 1024 * 1024 ? (b / (1024 * 1024)).toFixed(2) + ' MB' : Math.max(1, Math.round(b / 1024)) + ' KB';
      const engineLabel = !st ? ''
        : st.engine === 'idb-only' ? 'IndexedDB 純大容量模式（不受 localStorage 5 MB 限制）'
        : st.engine === 'hybrid' ? 'IndexedDB 自動同步鏡像 ＋ localStorage（超量自動溢出至 IndexedDB）'
        : 'localStorage（目前環境未啟用 IndexedDB）';
      const ab = AB();
      const abState = ab ? ab.readState(store) : { enabled: false };
      const abList = ab ? ab.listSnapshots(store) : [];
      const autoHtml = ab
        ? '<div class="tch"><b>本機自動還原點（最近 ' + ab.MAX_KEEP + ' 份）</b>' +
          '<p class="meta">僅存於本瀏覽器（IndexedDB 鏡像）防誤刪；瀏覽器不保存密碼，換機或長期保存請按上方「密碼加密備份」下載檔案。</p>' +
          '<button type="button" data-act="autoSnapToggle">每週自動還原點：' + (abState.enabled ? '開啟' : '關閉') + '</button>' +
          '<button type="button" data-act="autoSnapNow">立即建立還原點</button>' +
          (autoNote ? '<p class="meta">' + esc(autoNote) + '</p>' : '') +
          (abState.lastAt ? '<p class="meta">上次建立：' + esc(time(abState.lastAt)) + '</p>' : '') +
          (abList.length
            ? abList.map((item) => '<div class="crow"><span>' + esc(time(item.createdAt) + '・' + item.records + ' 盤（' + fmtBytes(item.bytes || 0) + '）') + '</span>' +
                '<button type="button" class="mini" data-act="autoSnapRestore" data-v="' + esc(item.id) + '">還原</button>' +
                '<button type="button" class="mini" data-act="autoSnapDel" data-v="' + esc(item.id) + '">刪除</button></div>').join('')
            : '<p class="meta">尚無本機還原點</p>') +
          '</div>'
        : '';
      const storageHtml = st
        ? '<div class="tch"><b>本機儲存引擎</b><p>' + esc(engineLabel) +
          '<br>目前資料量約 ' + esc(fmtBytes(st.bytes || 0)) +
          (st.idbReady ? '・IndexedDB 鍵數 ' + st.keys + (st.spilled ? '（溢出 ' + st.spilled + ' 項）' : '') : '') +
          '</p>' +
          (storageNote ? '<p class="meta">' + esc(storageNote) + '</p>' : '') +
          (st.idbReady && st.engine !== 'idb-only' ? '<button type="button" data-act="storageIdbOnly">切換純 IndexedDB 大容量模式</button>' : '') +
          (st.idbReady ? '<button type="button" data-act="storageSync">同步寫入 IndexedDB</button>' : '') + '</div>'
        : '';
      showSheet('<h2>備份狀態</h2><p>尚有 <b>' + s.changed + '</b> 項變更未備份</p><p>上次匯出：' + esc(time(s.exported)) + '<br>上次雲端上傳：' + esc(time(s.uploaded)) + '</p>' +
        (s.enabled && s.overdue ? '<p class="warn">有未備份的資料，建議匯出完整備份。</p>' : '') +
        '<p>匯出紀錄表示瀏覽器已建立下載，請另行確認檔案已保存。部分命盤匯出不會重設完整備份狀態。</p>' +
        '<button type="button" data-act="backupToggle">備份提醒：' + (s.enabled ? '開啟' : '關閉') + '</button><button type="button" data-act="backupNow" class="go">匯出完整備份</button><button type="button" data-act="backupEncrypted">密碼加密備份</button>' +
        autoHtml + storageHtml);
      action(async a => {
        if (a.act === 'backupToggle') { store('ziwei.backupState', JSON.stringify({ ...json('ziwei.backupState'), enabled: !s.enabled })); backup(); reminder(); }
        else if (a.act === 'backupNow') { d.exportBackup(); backup(); }
        else if (a.act === 'backupEncrypted' && d.openEncryptedBackup) { d.openEncryptedBackup(); }
        else if (a.act === 'autoSnapToggle' && ab) { ab.setEnabled(store, !abState.enabled); backup(); }
        else if (a.act === 'autoSnapNow' && ab) { ab.createSnapshot(store, B.toBackup(snapshot())); backup('', '已建立本機還原點'); }
        else if (a.act === 'autoSnapDel' && ab) { ab.deleteSnapshot(store, a.v); backup(); }
        else if (a.act === 'autoSnapRestore' && ab && d.restoreBackupObject) {
          const hit = abList.find((x) => x.id === a.v);
          if (hit) d.restoreBackupObject(hit.backup);
        }
        else if (a.act === 'storageIdbOnly' && d.enableIdbOnly) {
          try { await d.enableIdbOnly(); backup('已驗證並切換至純 IndexedDB 大容量模式，已釋放 localStorage 空間。'); }
          catch (e) { backup('切換失敗，原資料保留：' + (e && e.message ? e.message : e)); }
        } else if (a.act === 'storageSync' && d.syncStorage) {
          try { await d.syncStorage(); backup('已完成 IndexedDB 鏡像同步。'); }
          catch (e) { backup('同步失敗：' + (e && e.message ? e.message : e)); }
        }
      });
    }
    function reminder() {
      d.organizerReminder?.();
      const box = $('backupHint'); if (!box) return;
      const data = appData(), s = P.status(data, json('ziwei.backupState'));
      box.innerHTML = s.enabled && s.overdue && (data.records.length || (data.snapshots || []).length || data.events.length)
        ? '<button type="button">尚有 ' + s.changed + ' 項變更未備份，查看備份狀態</button>' : '';
      box.onclick = backup;
    }
    const batchState = { ids: new Set(), query: '', category: '' };
    function batch() {
      const s = batchState, all = history().filter(r => r.saved);
      const valid = new Set(all.map(P.identity)); s.ids.forEach(id => { if (!valid.has(id)) s.ids.delete(id); });
      const rows = all.filter(r => (!s.category || (r.category || '未分類') === s.category) && [r.name, r.date, r.category, r.notes, ...(r.tags || [])].join(' ').toLowerCase().includes(s.query.toLowerCase()));
      showSheet('<h2>命盤庫批次管理</h2><div class="synform"><input id="batchQuery" placeholder="姓名、生日、標籤或備註"><select id="batchFilterCategory">' + option('', '全部分類', !s.category) + [...new Set(all.map(r => r.category || '未分類'))].map(c => option(c, c, c === s.category)).join('') + '</select><button data-act="batchFilter">篩選</button></div>' +
        '<p>符合 ' + rows.length + ' 筆；已選 ' + s.ids.size + ' 筆（保留跨篩選勾選）</p><button data-act="batchAll">全選目前結果</button><button data-act="batchNone">清除勾選</button>' +
        '<div class="synform"><input id="batchCategory" placeholder="新分類（留空不變）"><input id="batchAdd" placeholder="新增標籤，逗號分隔"><input id="batchRemove" placeholder="移除標籤，逗號分隔"></div>' +
        '<button data-act="batchApply">套用分類／標籤至勾選命盤</button><button data-act="batchExport">匯出勾選命盤</button>' +
        rows.map(r => '<button class="cand" data-act="batchPick" data-v="' + esc(P.identity(r)) + '">' + (s.ids.has(P.identity(r)) ? '☑ ' : '☐ ') + esc((r.name || r.date) + '・' + (r.category || '未分類') + '・' + (r.tags || []).join('、')) + '</button>').join(''));
      $('batchQuery').value = s.query; $('batchFilterCategory').value = s.category;
      action(a => {
        if (a.act === 'batchPick') { if (s.ids.has(a.v)) s.ids.delete(a.v); else s.ids.add(a.v); batch(); }
        if (a.act === 'batchAll') { rows.forEach(r => s.ids.add(P.identity(r))); batch(); }
        if (a.act === 'batchNone') { s.ids.clear(); batch(); }
        if (a.act === 'batchFilter') { s.query = $('batchQuery').value; s.category = $('batchFilterCategory').value; batch(); }
        if (a.act === 'batchApply' && s.ids.size) {
          const split = id => [...new Set(String($(id).value || '').split(/[,，、\s]+/).filter(Boolean))];
          const next = P.batch(history(), s.ids, $('batchCategory').value || null, split('batchAdd'), split('batchRemove'));
          next.filter(r => r.saved).forEach(r => B.checkRecord(B.toAppRecord(r, readSchoolStore())));
          store('ziwei.history', JSON.stringify(next)); batch(); reminder();
        }
        if (a.act === 'batchExport' && s.ids.size) exportSelected();
      });
    }
    function exportSelected() {
      const data = appData(), ids = new Set(batchState.ids), rows = data.records.filter(r => ids.has(P.identity(r)));
      showSheet('<h2>匯出 ' + rows.length + ' 張指定命盤</h2><p>' + esc(rows.map(r => r.name || r.date).join('、')) + '</p><label><input type="checkbox" id="subsetNotes" checked> 包含命盤備註與宮位筆記</label><br><label><input type="checkbox" id="subsetEvents" checked> 包含這些命盤的事件與定盤紀錄</label><p>只含勾選命盤及必要出生地資料，可在 App 或 PWA 還原。</p><button data-act="subsetConfirm">確認匯出</button>');
      $('subsetNotes').checked = true; $('subsetEvents').checked = true;
      action(a => { if (a.act !== 'subsetConfirm') return; download(P.subset(data, ids, { notes: $('subsetNotes').checked, events: $('subsetEvents').checked }), 'ziwei-selected-' + Date.now() + '.json'); $('hint').textContent = '已匯出 ' + rows.length + ' 張指定命盤'; });
    }
    function saveSnapshot(row) {
      const extra = readAppExtra();
      const snapshots = extra.snapshots || [];
      if (snapshots.some(s => s.id === row.id)) return;
      P.validateSnapshots([row]); B.checkRecord(row.input);
      writeAppExtra({ ...extra, snapshots: [P.copy(row), ...snapshots] });
      reminder();
    }
    function snapshots() {
      const rows = readAppExtra().snapshots || [];
      showSheet('<h2>AI 解讀快照</h2>' + (rows.length ? rows.map((s, i) => '<button class="cand" data-act="snapOpen" data-v="' + i + '"><b>' + esc(s.question) + '</b><br>' + esc(s.createdAt + '・' + (s.review?.status || '待驗證')) + '</button>').join('') : '<p>尚無快照，可在 AI 回答下方保存。</p>'));
      action(a => { if (a.act === 'snapOpen') snapshotDetail(rows[+a.v]); });
    }
    function snapshotDetail(s) {
      const extra = readAppExtra(), aliases = new Set([s.profile, s.input.id, [s.input.date, s.input.time, s.input.gender].join('|'), [s.input.date, s.input.gender, s.input.place || ''].join('|')]);
      const events = (extra.events || []).filter(e => aliases.has(e.profile));
      const review = s.review || {}, ids = new Set(review.eventIds || []);
      showSheet('<h2>AI 解讀快照與回驗</h2><p>' + esc(s.createdAt + '・' + s.model + '・' + s.mode) + '</p><h3>' + esc(s.question) + '</h3><p style="white-space:pre-wrap">' + esc(s.answer) + '</p>' +
        '<details><summary>當時設定與引用</summary><p>' + Object.entries(s.school).map(([k, v]) => esc((C.options(Z)[k]?.[0] || k) + '：' + v)).join('<br>') + '<br>運限：' + esc(s.overlayYear || '本命') + '</p><p style="white-space:pre-wrap">' + esc(s.chartDoc || '') + '</p>' + s.refs.map(r => '<p>[' + esc(r.id) + '] ' + esc(r.teacher + '・' + r.title + '\n' + r.text + '\n' + root.ZiweiLearn.sourceText({ source: r.source })) + '</p>').join('') + '</details>' +
        '<details><summary>歷次回驗紀錄</summary>' + (s.reviewHistory || []).map(r => '<p>' + esc(r.at + '・' + r.status + '・' + r.note) + '</p>').join('') + '</details>' +
        '<select id="snapshotOutcome">' + ['待驗證', '應驗', '部分應驗', '未應驗'].map(o => option(o, o, o === (review.status || '待驗證'))).join('') + '</select><textarea id="snapshotNote" maxlength="2000" placeholder="人工回驗筆記（原始回答保留）"></textarea>' +
        events.map((e, i) => '<label><input type="checkbox" id="snapshotEvent' + i + '"' + (ids.has(e.id) ? ' checked' : '') + '> ' + esc(e.year + '・' + e.title) + '</label><br>').join('') +
        '<button data-act="snapSchedule">安排回驗</button><button data-act="snapEvents">開啟此命盤事件日誌</button><button data-act="snapSaveReview">保存回驗</button><button data-act="snapBack">回快照清單</button>');
      $('snapshotOutcome').value = review.status || '待驗證'; $('snapshotNote').value = review.note || '';
      events.forEach((e, i) => { $('snapshotEvent' + i).checked = ids.has(e.id); });
      action(a => {
        if (a.act === 'snapBack') snapshots();
        if (a.act === 'snapSchedule') d.schedule('snapshots',s.id);
        if (a.act === 'snapEvents') { closeSheet(); d.openEvents(s); }
        if (a.act === 'snapSaveReview') {
          events.forEach((e, i) => { if ($('snapshotEvent' + i).checked) ids.add(e.id); else ids.delete(e.id); });
          const nextReview = { status: $('snapshotOutcome').value, note: $('snapshotNote').value, eventIds: [...ids], at: new Date().toISOString() };
          const latest = readAppExtra();
          writeAppExtra({ ...latest, snapshots: (latest.snapshots || []).map(x => x.id === s.id ? { ...x, review: nextReview, reviewHistory: [...(x.reviewHistory || []), nextReview] } : x) });
          snapshots(); reminder();
        }
      });
    }
    const differences = (left, right) => {
      const changes = C.compare(Z, root.Shensha, C.view(Z, left, { year: +$('year').value || null, ...(d.state().flow || {}) }), C.view(Z, right, { year: +$('year').value || null, ...(d.state().flow || {}) }));
      return '<p>差異 ' + changes.length + ' 項；影響 ' + new Set(changes.filter(c => c.index != null).map(c => c.index)).size + ' 宮</p>' + (changes.length ? changes.map(c => '<div class="tch"><b>' + esc(c.palace + '・' + c.field) + '</b><p>原盤：' + esc(c.before) + '<br>比較盤：' + esc(c.after) + '</p></div>').join('') : '<p>目前比較的宮星與運限結果相同；其他生辰或運限可能才會產生影響。</p>');
    };
    function boundary() {
      const input = { ...currentInput() }, [y, m, day] = input.date.split('-').map(Number), [h, mi] = input.time.split(':').map(Number);
      const clock = new Date(Date.UTC(y, m - 1, day, h, mi));
      const bt = birthTime({ y, m, d: day, h, mi }, input.place).birth;
      const effective = new Date(Date.UTC(bt.y, bt.m - 1, bt.d, bt.h, bt.mi));
      const base = chartOfInput(input);
      const candidates = C.boundaryClocks(clock, effective).map((c, i) => ({ label: ['前一時辰', '目前輸入', '後一時辰'][i], clock: c,
        input: { ...input, date: c.toISOString().slice(0, 10), time: c.toISOString().slice(11, 16) } })).filter(c => +c.input.date.slice(0, 4) >= 1600 && +c.input.date.slice(0, 4) <= 2600)
        .filter(c => { try { chartOfInput(c.input); return true; } catch (_) { return false; } });
      const Bazi = root.Bazi || (typeof require === 'function' ? require('./bazi.js')(Z) : null);
      let solarBundle = null;
      if (Bazi && Bazi.nearestJie && C.solarTermBoundaryClocks) {
        try {
          const nj = Bazi.nearestJie(+effective);
          const tLabels = [nj.term.name + '前（−5分）', '目前輸入', nj.term.name + '後（+5分）'];
          const tCands = C.solarTermBoundaryClocks(clock, effective, nj.term.at).map((c, i) => ({
            label: tLabels[i], clock: c,
            input: { ...input, date: c.toISOString().slice(0, 10), time: c.toISOString().slice(11, 16) },
          })).filter(c => +c.input.date.slice(0, 4) >= 1600 && +c.input.date.slice(0, 4) <= 2600)
            .filter(c => { try { chartOfInput(c.input); return true; } catch (_) { return false; } });
          if (tCands.length >= 2) solarBundle = { ...nj, candidates: tCands, precisionNote: Bazi.precisionNote(bt.y) };
        } catch (_) {}
      }
      if (!candidates.length) { showSheet('<h2>沒有可比較的候選</h2><p>請核對生辰與 1600–2600 年範圍。</p>'); return; }
      let mode = 'shichen', shichenIdx = 0, termIdx = 0, previewLichun = false;
      const fmtClock = (c) => c.toISOString().slice(0, 16).replace('T', ' ');
      const render = () => {
        const modeBar = solarBundle
          ? '<div class="dsrow"><button type="button" class="pchip' + (mode === 'shichen' ? ' on' : '') + '" data-act="boundaryMode" data-v="shichen">相鄰時辰交界</button>' +
            '<button type="button" class="pchip' + (mode === 'term' ? ' on' : '') + '" data-act="boundaryMode" data-v="term">精確節氣交界（' + esc(solarBundle.term.name) + '）</button></div>'
          : '';
        if (mode === 'term' && solarBundle) {
          const list = solarBundle.candidates, c = list[termIdx], cc = c.input;
          const [cy, cm, cd] = cc.date.split('-').map(Number), [ch, cmi] = cc.time.split(':').map(Number);
          const corrected = birthTime({ y: cy, m: cm, d: cd, h: ch, mi: cmi }, cc.place).birth;
          const schoolNow = readSchoolStore();
          const useLichun = solarBundle.isLichun && schoolNow.yearSwitch !== '立春' && previewLichun;
          const leftChart = useLichun ? chartOfInput({ ...input, yearSwitch: '立春' }) : base;
          const rightChart = chartOfInput(useLichun ? { ...cc, yearSwitch: '立春' } : cc);
          const baseBazi = Bazi.baziPillars(base), candBazi = Bazi.baziPillars(rightChart);
          const chg = Bazi.changedPillarLabels(baseBazi, candBazi);
          const preBazi = Bazi.baziPillars(chartOfInput(list[0].input)), postBazi = Bazi.baziPillars(chartOfInput(list[list.length - 1].input));
          const cross = Bazi.changedPillarLabels(preBazi, postBazi);
          const lichunBox = (solarBundle.isLichun && schoolNow.yearSwitch !== '立春')
            ? '<p class="meta">目前換年分界為「正月初一」，立春交界只改變八字年／月柱，紫微命盤不動。</p>' +
              '<button type="button" class="pchip' + (previewLichun ? ' on' : '') + '" data-act="termLichun">' + (previewLichun ? '☑ ' : '☐ ') + '以「立春換年」預覽紫微宮位差異</button>'
            : '';
          showSheet('<h2>出生時間與節氣交界比較</h2>' + modeBar +
            '<div class="tch"><b>最近交節：' + esc(solarBundle.term.name) + '（' + esc(Bazi.iso(solarBundle.term.at).replace('T', ' ')) + ' UTC+8）</b>' +
            '<p>' + esc(Bazi.formatTermOffset(solarBundle.term.name, solarBundle.signedMinutes)) + '<br>' + esc(solarBundle.precisionNote) +
            '<br>交節前後八字變動：' + esc(cross.length ? cross.join('、') : '無') + '（' + esc(Bazi.pillarsText(preBazi) + ' → ' + Bazi.pillarsText(postBazi)) + '）</p>' + lichunBox + '</div>' +
            list.map((v, i) => '<button type="button" class="pchip' + (i === termIdx ? ' on' : '') + '" data-act="termPick" data-v="' + i + '">' + esc(v.label) + '</button>').join('') +
            '<p>鐘錶時間：' + esc(fmtClock(c.clock)) + '<br>排盤時間：' + esc(corrected.y + '-' + String(corrected.m).padStart(2, '0') + '-' + String(corrected.d).padStart(2, '0') + ' ' + String(corrected.h).padStart(2, '0') + ':' + String(corrected.mi).padStart(2, '0')) +
            '<br>八字四柱：' + esc(Bazi.pillarsText(candBazi) + (chg.length ? '（變動：' + chg.join('、') + '）' : '（與目前輸入相同）')) +
            '<br>紫微四柱：' + esc(Bazi.pillarsText(Bazi.ziweiPillars(rightChart))) + '</p>' +
            differences(leftChart, rightChart) + '<button type="button" class="go" data-act="termApply">套用此鐘錶時間</button>');
          action(a => {
            if (a.act === 'boundaryMode') { mode = a.v; render(); }
            if (a.act === 'termPick') { termIdx = +a.v; render(); }
            if (a.act === 'termLichun') { previewLichun = !previewLichun; render(); }
            if (a.act === 'termApply') { closeSheet(); applyInput(cc); }
          });
          return;
        }
        const c = candidates[shichenIdx], cc = c.input, [cy, cm, cd] = cc.date.split('-').map(Number), [ch, cmi] = cc.time.split(':').map(Number);
        const corrected = birthTime({ y: cy, m: cm, d: cd, h: ch, mi: cmi }, cc.place).birth;
        showSheet('<h2>出生時間交界比較</h2>' + modeBar + '<p>依目前出生地與校正方式試排；比較差異不代表時辰已確認。</p>' + candidates.map((v, i) => '<button data-act="boundaryPick" data-v="' + i + '">' + esc(v.label) + '</button>').join('') +
          '<p>鐘錶時間：' + esc(cc.date + ' ' + cc.time) + '<br>排盤時間：' + esc(corrected.y + '-' + corrected.m + '-' + corrected.d + ' ' + corrected.h + ':' + String(corrected.mi).padStart(2, '0')) + '</p>' + differences(base, chartOfInput(cc)) + '<button data-act="boundaryApply">套用此鐘錶時間</button>');
        action(a => {
          if (a.act === 'boundaryMode') { mode = a.v; render(); }
          if (a.act === 'boundaryPick') { shichenIdx = +a.v; render(); }
          if (a.act === 'boundaryApply') { closeSheet(); applyInput(cc); }
        });
      };
      render();
    }
    function school() {
      const input = { ...currentInput() }, original = readSchoolStore(), options = C.options(Z);
      let field = 'geng', candidate = { ...original, geng: options.geng[1].find(v => v !== original.geng) };
      const render = () => {
        const presets = readAppExtra().settings?.schoolPresets || [];
        showSheet('<h2>門派差異比較</h2><p>固定同一生辰、出生地及運限，先比較再套用。</p><select id="compareField">' + Object.entries(options).map(([k, [label]]) => option(k, label, k === field)).join('') + '</select><select id="compareValue">' + options[field][1].map(v => option(v, v, v === candidate[field])).join('') + '</select><p>原設定：' + esc(original[field]) + '</p>' +
          differences(chartOfInput(input), chartOfInput({ ...input, ...candidate })) + '<button data-act="schoolApply">套用比較方案</button><input id="schoolPresetName" maxlength="40" placeholder="方案名稱"><button data-act="schoolPresetSave">另存比較方案</button>' + presets.map((p, i) => '<button class="cand" data-act="schoolPresetLoad" data-v="' + i + '">' + esc(p.name) + '</button>').join(''));
        $('compareField').value = field; $('compareValue').value = candidate[field];
        $('compareField').onchange = () => { field = $('compareField').value; candidate = { ...original, [field]: options[field][1].find(v => v !== original[field]) }; render(); };
        $('compareValue').onchange = () => { candidate[field] = $('compareValue').value; render(); };
        action(a => {
          if (a.act === 'schoolApply') { writeSchoolStore(candidate); $('geng').value = candidate.geng; closeSheet(); submit(); }
          if (a.act === 'schoolPresetLoad') { candidate = { ...presets[+a.v].school }; render(); }
          if (a.act === 'schoolPresetSave') {
            const name = $('schoolPresetName').value.trim(); if (!name) return;
            const extra = readAppExtra();
            writeAppExtra({ ...extra, settings: { ...(extra.settings || {}), schoolPresets: [{ name, school: { ...candidate } }, ...presets.filter(p => p.name !== name)].slice(0, 40) } }); render(); reminder();
          }
        });
      }; render();
    }
    return { backup, reminder, batch, snapshots, openSnapshot: snapshotDetail, saveSnapshot, boundary, school };
  }
  const api = { create };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiPersonalUi = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
