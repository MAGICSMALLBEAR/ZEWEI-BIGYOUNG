(function (root) {
  'use strict';
  function create(d) {
    const { $, R, I, B, data, esc, showSheet, save, setAction, openTarget } = d;
    const opt = (v, label, selected) => '<option value="' + esc(v) + '"' + (selected ? ' selected' : '') + '>' + esc(label) + '</option>';
    const btn = (act, label, value = '') => '<button type="button" data-act="' + act + '" data-v="' + esc(value) + '">' + esc(label) + '</button>';
    const error = e => { $('researchError').textContent = e.message; };
    function sheet(html, handler) {
      showSheet(html + '<p id="researchError" role="alert"></p>');
      setAction(a => {
        try {
          const result = handler(a);
          if (result?.catch) result.catch(error);
        } catch (e) { error(e); }
      });
    }
    const label = r => (r.name || '未命名') + '・' + r.date;
    const profile = (records, id) => records.find(r => B.identity(r) === id) || records[0];
    const profiles = (records, id) => '<label>選擇命盤 <select id="researchProfile">' +
      records.map(r => opt(B.identity(r), label(r), B.identity(r) === id)).join('') + '</select></label>';

    const timelineState = { profile: '', palace: '', group: '模型', stats: false, page: 0 };
    function timeline() {
      const value = data(), state = timelineState, record = profile(value.records, state.profile);
      if (!record) { sheet('<h2>跨年度回驗時間軸</h2><p>先儲存一張命盤。</p>', () => {}); return; }
      let chart;
      try { if (!record.hourUnknown) chart = d.chart(record); } catch (_) {}
      const rows = R.timeline(value, record, state.palace);
      const counts = R.reviewCounts(rows.filter(r => r.label.startsWith('AI 快照')).map(r => r.row), state.group);
      const pages = Math.ceil(rows.length / 50);
      state.page = Math.min(state.page, Math.max(0, pages - 1));
      const visible = rows.slice(state.page * 50, (state.page + 1) * 50);
      const statHtml = '<label>分組 <select id="researchGroup">' + ['模型','門派設定','問答類型']
        .map(g => opt(g, g, g === state.group)).join('') + '</select></label><p>依使用者標記計數，包含待驗證樣本。</p>' +
        ([...counts].map(([key,count]) => '<div class="item"><b>' + esc(key) + '</b><p>樣本 ' +
          Object.values(count).reduce((a,b) => a+b, 0) + ' 筆・' + Object.entries(count).map(([k,n]) => esc(k + ' ' + n)).join('・') + '</p></div>').join('')
          || '<p>目前沒有符合條件的 AI 快照。</p>');
      const timelineHtml = (pages > 1 ? '<div class="dsrow">' +
        (state.page > 0 ? btn('timelinePage', '上一頁', state.page - 1) : '') +
        '<span>第 ' + (state.page + 1) + '／' + pages + ' 頁</span>' +
        (state.page + 1 < pages ? btn('timelinePage', '下一頁', state.page + 1) : '') + '</div>' : '') +
        (visible.map((row,i) => {
          const y = row.date.slice(0,4);
          const heading = i === 0 || !visible[i-1].date.startsWith(y);
          return (heading ? '<h3>' + esc(chart ? d.period(chart, +y) : y + ' 流年・大限待確認') + '</h3>' : '') +
            '<div class="item"><b>' + esc(row.title) + '</b><p>' + esc((row.dateLabel || row.date) + '・' + row.label) + '</p>' + btn('timelineOpen', '開啟原紀錄', i) + '</div>';
        }).join('') || '<p>目前沒有符合條件的事件、快照或待辦。</p>');
      sheet('<h2>跨年度回驗時間軸</h2>' + profiles(value.records, B.identity(record)) +
        '<label>主題 <select id="researchPalace">' + opt('', '全部主題', !state.palace) +
        d.palaces.map(p => opt(p, p, p === state.palace)).join('') + '</select></label>' +
        btn('timelineStats', state.stats ? '查看時間軸' : '人工回驗統計') +
        '<p>事件月份為農曆。AI 快照依保存日期，待辦依到期日排列。</p>' + (state.stats ? statHtml : timelineHtml), a => {
        if (a.act === 'timelineOpen') return openTarget(visible[+a.v].section, visible[+a.v].id);
        if (a.act === 'timelineStats') { state.stats = !state.stats; timeline(); }
        if (a.act === 'timelinePage') { state.page = +a.v; timeline(); }
      });
      $('researchProfile').onchange = () => { state.profile = $('researchProfile').value; state.page = 0; timeline(); };
      $('researchPalace').onchange = () => { state.palace = $('researchPalace').value; state.page = 0; timeline(); };
      if (state.stats) $('researchGroup').onchange = () => { state.group = $('researchGroup').value; timeline(); };
    }

    const reportState = { profile: '', year: '', mask: true, summary: true, notes: false, sources: true, topics: [], events: [], snapshots: [] };
    const check = (key, value, label, checked) => '<label class="row"><input type="checkbox" data-report="' + key +
      '" value="' + esc(value) + '"' + (checked ? ' checked' : '') + '> ' + esc(label) + '</label>';
    function report() {
      const value = data(), state = reportState, record = profile(value.records, state.profile);
      if (!record) { sheet('<h2>自選章節整合報告</h2><p>先儲存一張命盤。</p>', () => {}); return; }
      if (!state.year) state.year = String(d.year());
      const y = Number(state.year), known = !record.hourUnknown;
      const ownerKeys = R.owners(record, value.records);
      const events = (value.events || []).filter(e => ownerKeys.has(e.profile) && e.year === y);
      const snapshots = (value.snapshots || []).filter(s => ownerKeys.has(s.profile) && String(s.overlayYear ?? R.snapshotDate(s)?.slice(0,4)) === state.year);
      const toggles = [
        ['mask', '遮蔽抬頭的姓名與生辰'],
        ...(known ? [['summary','命盤摘要及流年大限']] : []),
        ['sources','附主題與快照的教材出處'], ['notes','納入個人筆記'],
      ];
      const topics = d.topics();
      const savedTemplates = R.reportTemplates(value.settings || {});
      const groups = [
        ...(known ? [['topics','流年主題',topics.map(t => [t.id,t.title])]] : []),
        ['events','人生事件',events.map(e => [e.id,R.eventDateLabel(e) + '・' + e.title])],
        ['snapshots','AI 快照',snapshots.map(s => [s.id,s.question])],
      ];
      const tplHtml = '<div class="tch"><b>常用章節範本</b>' +
        (savedTemplates.length
          ? '<div class="dsrow">' + savedTemplates.map((t, i) =>
              btn('reportTplLoad', t.name + '（' + t.topics.length + '主題）', i) +
              btn('reportTplDel', '×', t.name)).join('') + '</div>'
          : '<p class="meta">可將目前勾選的主題與項目存成範本，之後一鍵套用。</p>') +
        '<div class="synform"><input id="reportTplName" maxlength="40" placeholder="範本名稱（例如：年度感情財運）">' +
        btn('reportTplSave', '存為範本') + '</div></div>';
      sheet('<h2>自選章節整合報告</h2>' + tplHtml + profiles(value.records, B.identity(record)) +
        '<label>分析年度 <input id="reportYear" type="number" min="1600" max="2600" value="' + esc(state.year) + '"></label>' +
        (!known ? '<p>這張命盤的時辰尚待確認，可匯出已選事件與快照。</p>' : '') +
        toggles.map(([key,title]) => '<label class="row"><input type="checkbox" id="researchReport_' + key + '"' + (state[key] ? ' checked' : '') + '> ' + title + '</label>').join('') +
        groups.map(([key,title,items]) => '<details><summary>' + title + '（' + items.length + '）</summary>' +
          items.map(([id,name]) => check(key,id,name,state[key].includes(id))).join('') + '</details>').join('') +
        '<p>選用的筆記、事件與 AI 回答會保留原文，分享前可在預覽核對。</p>' + btn('reportPreview','生成預覽'), a => {
        if (a.act === 'reportTplLoad') {
          const tpl = savedTemplates[+a.v];
          if (!tpl) return;
          state.mask = !!tpl.mask; state.summary = !!tpl.summary; state.sources = !!tpl.sources; state.notes = !!tpl.notes;
          const validIds = new Set(topics.map(t => t.id));
          state.topics = tpl.topics.filter(id => validIds.has(id));
          report(); return;
        }
        if (a.act === 'reportTplDel') {
          const cur = data();
          const next = R.deleteReportTemplate(cur.settings || {}, a.v);
          save({ ...cur, settings: { ...(cur.settings || {}), reportTemplates: next } });
          report(); return;
        }
        if (a.act === 'reportTplSave') {
          syncDraft();
          const name = ($('reportTplName')?.value || '').trim();
          if (!name) throw new Error('請先輸入範本名稱');
          const cur = data();
          const next = R.upsertReportTemplate(cur.settings || {}, {
            name, mask: state.mask, summary: state.summary, sources: state.sources, notes: state.notes, topics: state.topics,
          });
          save({ ...cur, settings: { ...(cur.settings || {}), reportTemplates: next } });
          report(); return;
        }
        if (a.act !== 'reportPreview') return;
        syncDraft();
        if (!/^\d{4}$/.test(state.year) || +state.year < 1600 || +state.year > 2600) throw new Error('請輸入 1600–2600 的分析年度');
        if (+state.year !== y) { state.events = []; state.snapshots = []; report(); return; }
        const chapters = known && (state.summary || state.topics.length) ? d.chartChapters(record, y, state) : [];
        if (state.notes) chapters.push(['【個人筆記】', record.notes, record.centerNote,
          ...Object.entries(record.palaceNotes || {}).map(([k,v]) => k + '：' + v)].filter(Boolean).join('\n'));
        const picked = events.filter(e => state.events.includes(e.id));
        if (picked.length) chapters.push(['【人生事件】', ...picked.map(e => R.eventDateLabel(e) + '・' + e.title + '\n' + (e.notes || ''))].join('\n\n'));
        for (const s of snapshots.filter(s => state.snapshots.includes(s.id))) {
          const cited = new Set(s.cited || []);
          chapters.push(['【AI 解讀快照】' + s.question, '模型 ' + s.model + '・' + R.snapshotDate(s), s.answer,
            ...(state.sources ? (s.refs || []).filter(r => cited.has(r.id)).map(r =>
              '〔' + r.id + '〕' + r.teacher + '・' + r.title + ' ' + d.sourceText(r.source)) : [])].join('\n'));
        }
        const text = R.report(record,y,chapters,state.mask);
        sheet('<h2>整合報告預覽</h2><pre style="white-space:pre-wrap"><!--raw-->' + esc(text) + '<!--/raw--></pre>' +
          btn('reportEdit','返回編輯') + btn('reportTxt','匯出 TXT') + btn('reportPrint','列印／另存 PDF'), b => {
          if (b.act === 'reportEdit') report();
          if (b.act === 'reportTxt') d.download('ziwei-integrated-report.txt',text,'text/plain');
          if (b.act === 'reportPrint') d.print(text);
        });
      });
      function syncDraft() {
        for (const [key] of toggles) state[key] = $('researchReport_' + key).checked;
        for (const [key] of groups) state[key] = [...document.querySelectorAll('input[data-report="' + key + '"]:checked')].map(el => el.value);
        state.year = $('reportYear').value.trim();
      }
      $('researchProfile').onchange = () => {
        syncDraft(); state.profile = $('researchProfile').value;
        state.notes = false; state.events = []; state.snapshots = []; report();
      };
      $('reportYear').onchange = () => { syncDraft(); state.events = []; state.snapshots = []; report(); };
    }

    let cardFilter = '到期', revealed = '', studyItems = [];
    function study() {
      const today = d.today(), cards = R.cards(data().learning || {}).filter(([,c]) => {
        const archived = !!c.archived;
        if (cardFilter === '已封存') return archived;
        if (archived) return false;
        return cardFilter === '全部' || (cardFilter === '錯題本' ? c.lastResult === 'wrong' : c.due <= today);
      }).sort((a,b) => a[1].due.localeCompare(b[1].due));
      sheet('<h2>教材複習卡與錯題本</h2>' + btn('studyChoose','從教材建立複習卡') +
        '<label>篩選 <select id="studyFilter">' + ['到期','錯題本','全部','已封存'].map(f => opt(f,f,f === cardFilter)).join('') + '</select></label>' +
        (cards.map(([id,c]) => '<div class="item"><b>' + esc(c.question) + '</b><p>' +
          esc('出處 ' + c.source + '・下次 ' + c.due + '・已答 ' + c.attempts + ' 次・錯 ' + c.mistakes + ' 次' +
            (Array.isArray(c.customIntervals) ? '・間隔 ' + c.customIntervals.join('/') + '天' : '')) + '</p>' +
          (revealed === id ? '<p style="white-space:pre-wrap">' + esc(c.answer) + '</p>' +
            (c.archived ? '' : btn('studyWrong','答錯',id) + btn('studyCorrect','答對',id)) : btn('studyReveal','看答案',id)) +
          btn('studyEdit', '編輯／排程', id) +
          btn('studyArchive', c.archived ? '解除封存' : '封存', id) +
          ((c.book && c.page != null) || c.video != null ? btn('studySource','開啟原教材',id) : '') + '</div>').join('') ||
          '<p>這個篩選下沒有複習卡。</p>'), async a => {
        if (a.act === 'studyChoose') {
          const filter = $('studyFilter');
          studyItems = (await d.materials()).filter(m => m.source?.trim());
          if ($('studyFilter') !== filter) return;
          studyPicker();
        }
        if (a.act === 'studyReveal') { revealed = a.v; study(); }
        if (a.act === 'studyEdit') {
          const cur = data().learning?.[a.v];
          if (!R.validCard(cur)) throw new Error('這張複習卡已不存在');
          studyEditExisting(a.v, cur);
        }
        if (a.act === 'studyArchive') {
          const value = data(), cur = value.learning?.[a.v];
          if (!R.validCard(cur)) throw new Error('這張複習卡已不存在');
          save({ ...value, learning: { ...value.learning, [a.v]: R.updateCard(cur, { archived: !cur.archived }) } });
          revealed = ''; study();
        }
        if (a.act === 'studySource') d.openSource(data().learning[a.v]);
        if (a.act === 'studyCorrect' || a.act === 'studyWrong') {
          const value = data(), card = value.learning[a.v];
          if (!R.validCard(card)) throw new Error('這張複習卡已不存在');
          save({ ...value, learning: { ...value.learning, [a.v]: R.reviewed(card,a.act === 'studyCorrect') } });
          revealed = ''; study();
        }
      });
      $('studyFilter').onchange = () => { cardFilter = $('studyFilter').value; revealed = ''; study(); };
    }

    function studyEditExisting(id, card) {
      const ivText = Array.isArray(card.customIntervals) ? card.customIntervals.join(',') : '';
      sheet('<h2>編輯複習卡與排程</h2><p>' + esc(card.source) + '</p>' +
        '<label>問題 <textarea id="studyQuestion" maxlength="300">' + esc(card.question) + '</textarea></label>' +
        '<label>答案 <textarea id="studyAnswer" maxlength="3000" rows="6">' + esc(card.answer) + '</textarea></label>' +
        '<label>下次複習日期（YYYY-MM-DD） <input id="studyDue" value="' + esc(card.due) + '"></label>' +
        '<div class="dsrow">' + btn('studyShift','今天','0') + btn('studyShift','+3 天','3') + btn('studyShift','+7 天','7') + btn('studyShift','+30 天','30') + '</div>' +
        '<label>自訂複習間隔天數（選填，預設 1,3,7,14,30） <input id="studyIntervals" placeholder="例如 1,2,5,10,21" value="' + esc(ivText) + '"></label>' +
        btn('studyUpdate','更新複習卡') + btn('studyCancel','返回'), a => {
        if (a.act === 'studyCancel') { study(); return; }
        if (a.act === 'studyShift') {
          const n = new Date();
          $('studyDue').value = d.today(new Date(n.getFullYear(), n.getMonth(), n.getDate() + Number(a.v)));
          return;
        }
        if (a.act !== 'studyUpdate') return;
        const value = data(), cur = value.learning?.[id];
        if (!R.validCard(cur)) throw new Error('這張複習卡已不存在');
        const custom = R.parseIntervals($('studyIntervals').value);
        const updated = R.updateCard(cur, {
          question: $('studyQuestion').value,
          answer: $('studyAnswer').value,
          due: $('studyDue').value,
          ...(custom ? { customIntervals: custom } : { clearCustomIntervals: true }),
        });
        save({ ...value, learning: { ...value.learning, [id]: updated } });
        study();
      });
    }

    function studyPicker(query = '', page = 0) {
      const found = studyItems.filter(m => d.matches(m, query));
      const visible = found.slice(page * 50, (page+1)*50);
      sheet('<h2>選擇教材出處</h2><input id="studyQuery" placeholder="搜尋教材" value="' + esc(query) + '">' +
        btn('studyFind','搜尋') + (page ? btn('studyPage','上一頁',page - 1) : '') +
        ((page+1)*50 < found.length ? btn('studyPage','下一頁',page + 1) : '') +
        visible.map((m,i) => '<p>' + btn('studyPick',m.title,i) + ' ' + esc(m.source) + '</p>').join('') + btn('studyBack','回複習卡'), a => {
        if (a.act === 'studyFind') studyPicker($('studyQuery').value.trim());
        if (a.act === 'studyPage') studyPicker(query,+a.v);
        if (a.act === 'studyPick') studyEditor(visible[+a.v]);
        if (a.act === 'studyBack') study();
      });
    }

    function studyEditor(material) {
      const source = material.raw?.source || material.raw || {};
      const card = { source: material.source, book: source.book, page: source.page ?? source.pages?.[0],
        video: material.video ?? source.video, time: material.time ?? source.time,
        streak: 0, attempts: 0, mistakes: 0, lastResult: 'new', due: d.today(), updatedAt: new Date().toISOString() };
      sheet('<h2>確認問答卡</h2><p>' + esc(card.source) + '</p><label>問題 <textarea id="studyQuestion" maxlength="300">' +
        esc(material.title.trim() + '的重點是什麼？') + '</textarea></label><label>答案 <textarea id="studyAnswer" maxlength="3000" rows="6">' +
        esc([...material.text].slice(0,1200).join('')) + '</textarea></label>' + btn('studySave','儲存複習卡') + btn('studyCancel','取消'), a => {
        if (a.act === 'studyCancel') studyPicker();
        if (a.act !== 'studySave') return;
        const value = data();
        const row = { ...card, question: $('studyQuestion').value.trim(), answer: $('studyAnswer').value.trim() };
        if (!R.validCard(row)) throw new Error('問題或答案格式不正確');
        const id = R.cardPrefix + (root.crypto?.randomUUID?.() || Date.now() + '-' + Math.random().toString(36).slice(2));
        save({ ...value, learning: { ...value.learning, [id]: row } });
        cardFilter = '到期'; study();
      });
    }

    let csv = '', entries = null, dataMessage = '', xlsxWb = null, xlsxSheet = 0, xlsxColMap = {};
    function previewXlsxSheet(wb, idx) {
      xlsxSheet = idx;
      const sh = wb.sheets[idx];
      xlsxColMap = sh && sh.rows.length ? I.autoMapColumns(sh.rows[0].cells, false) : {};
      try {
        entries = I.previewRows(sh.rows, data().records, d.resolvePlace, { columnMap: xlsxColMap, date1904: wb.date1904 });
        dataMessage = '';
      } catch (e) {
        entries = null;
        dataMessage = '無法預覽工作表「' + sh.name + '」：' + (e && e.message ? e.message : e);
      }
    }
    function dataTools() {
      const groups = I.duplicates(data().records);
      const valid = (entries || []).filter(e => e.record).length;
      const X = root.ZiweiXlsx || (typeof require === 'function' ? require('./xlsx_reader.js') : null);
      let xlsxHtml = '';
      if (xlsxWb) {
        const sh = xlsxWb.sheets[xlsxSheet];
        const header = (sh && sh.rows[0] && sh.rows[0].cells) || [];
        xlsxHtml = '<div class="tch"><b>已載入 Excel 工作簿（' + xlsxWb.sheets.length + ' 個工作表' + (xlsxWb.date1904 ? '・1904 日期制' : '') + '）</b> ' +
          btn('xlsxClear', '改回 CSV') +
          '<div><label>選擇工作表 <select id="xlsxSheetSel">' +
          xlsxWb.sheets.map((s, i) => opt(i, s.name + '（' + s.rows.length + ' 列）', i === xlsxSheet)).join('') +
          '</select></label></div>' +
          (header.length ? '<p class="meta">欄位對應（已自動依標題列配對，可手動調整）</p><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:6px">' +
            Object.entries(I.fieldLabels || {}).map(([k, lbl]) => '<label>' + esc(lbl) + ' <select class="xlsxMapSel" data-field="' + esc(k) + '">' +
              opt('', '（未對應）', xlsxColMap[k] == null) +
              header.map((h, ci) => opt(ci, '欄' + (ci + 1) + '：' + h, xlsxColMap[k] === ci)).join('') +
              '</select></label>').join('') + '</div>' : '') + '</div>';
      }
      sheet('<h2>命盤資料管理</h2><h3>CSV／Excel（.xlsx）批次匯入</h3><p>支援 UTF-8 CSV 與標準 .xlsx（可選工作表、自動換算 Excel 日期序號與調整欄位對應）。未填出生時間的列會標記時辰不詳。</p>' +
        btn('csvTemplate','匯出 CSV 範本') + btn('listOcr','從截圖／文字辨識') + '<input id="csvFile" type="file" accept=".csv,.xlsx,text/csv,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet">' +
        (xlsxWb ? xlsxHtml : '<div><textarea id="csvInput" rows="6" placeholder="貼上 CSV（含欄名）" style="width:100%">' + esc(csv) + '</textarea></div>' + btn('csvPreview','逐列預覽')) +
        (entries ? '<p>可匯入 ' + valid + ' 筆，略過 ' + (entries.length - valid) + ' 筆。</p>' +
          entries.map(e => '<p>' + esc('第 ' + e.line + ' 行・' + (e.error ||
            [label(e.record),e.record.hourUnknown ? '時辰不詳' : e.record.time,e.record.gender,e.record.placeName || '未校正'].join('・'))) + '</p>').join('') +
          (valid ? btn('csvCommit','確認匯入 ' + valid + ' 筆') : '') : '') +
        '<h3>疑似重複命盤</h3><p>同名同生日或出生資料相同會列為候選。確認是同一人後再合併。</p>' +
        (dataMessage ? '<p role="status">' + esc(dataMessage) + '</p>' : '') +
        (groups.map((g,i) => '<p>' + btn('compareGroup',label(g[0]) + '（' + g.length + ' 筆）',i) + '</p>').join('') || '<p>目前沒有疑似重複資料。</p>'), async a => {
        if (a.act === 'csvTemplate') d.download('ziwei-import-template.csv','\uFEFF' + I.template,'text/csv');
        if (a.act === 'xlsxClear') { xlsxWb = null; entries = null; dataMessage = ''; dataTools(); }
        if (a.act === 'listOcr') {
          // 命例清單截圖整批辨識：逐筆確認後帶回 CSV，交給下方預覽
          const L = root.ChartListImport || (typeof require === 'function' ? require('./chart_list.js') : null);
          if (!L) throw new Error('整批辨識模組沒有載入');
          L.openModal({
            ai: d.ai ? d.ai() : null,
            categories: d.categories ? d.categories() : [],
            onApply: async text => {
              await d.placesReady();
              csv = text; xlsxWb = null;
              entries = I.preview(csv, data().records, d.resolvePlace);
              dataMessage = '已帶入辨識結果，請檢查下方預覽後按「確認匯入」。';
              dataTools();
            },
          });
        }
        if (a.act === 'csvPreview') {
          const input = $('csvInput'), nextCsv = input.value;
          entries = null;
          await d.placesReady();
          if ($('csvInput') !== input || input.value !== nextCsv) return;
          csv = nextCsv;
          entries = I.preview(csv,data().records,d.resolvePlace);
          dataMessage = ''; dataTools();
        }
        if (a.act === 'csvCommit') {
          if (!entries || (!xlsxWb && csv !== $('csvInput').value)) throw new Error('資料已更改，請重新預覽');
          save(I.apply(data(),entries,d.school()));
          entries = null; xlsxWb = null; dataMessage = '已匯入 ' + valid + ' 筆命盤。'; dataTools();
        }
        if (a.act === 'compareGroup') compare(groups[+a.v]);
      });
      if ($('xlsxSheetSel')) {
        $('xlsxSheetSel').onchange = () => { previewXlsxSheet(xlsxWb, +$('xlsxSheetSel').value); dataTools(); };
      }
      document.querySelectorAll('.xlsxMapSel').forEach(sel => {
        sel.onchange = () => {
          const k = sel.dataset.field;
          if (sel.value === '') delete xlsxColMap[k];
          else xlsxColMap[k] = +sel.value;
          try {
            entries = I.previewRows(xlsxWb.sheets[xlsxSheet].rows, data().records, d.resolvePlace, { columnMap: xlsxColMap, date1904: xlsxWb.date1904 });
            dataMessage = '';
          } catch (e) {
            entries = null;
            dataMessage = '無法預覽：' + (e && e.message ? e.message : e);
          }
          dataTools();
        };
      });
      $('csvFile').onchange = async e => {
        try {
          const file = e.target.files?.[0];
          if (!file) return;
          const isXlsx = /\.xlsx$/i.test(file.name || '') || file.type === 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
          if (file.size > (isXlsx ? 10000000 : 4000000)) throw new Error(isXlsx ? '.xlsx 檔案超過 10 MB' : 'CSV 檔案過大');
          entries = null;
          await d.placesReady();
          if (isXlsx && X) {
            const buf = await file.arrayBuffer();
            if ($('csvFile') !== e.target || e.target.files?.[0] !== file) return;
            const wb = await X.parse(new Uint8Array(buf));
            xlsxWb = wb;
            const firstIdx = wb.sheets.findIndex(s => s.rows.length >= 2);
            previewXlsxSheet(wb, firstIdx >= 0 ? firstIdx : 0);
            dataTools();
            return;
          }
          const text = await file.text();
          if ($('csvFile') !== e.target || e.target.files?.[0] !== file) return;
          xlsxWb = null;
          csv = text;
          entries = I.preview(csv,data().records,d.resolvePlace);
          dataMessage = ''; dataTools();
        } catch (e) { error(e); }
      };
    }

    function compare(group, keep = 0, other = 1) {
      const select = (id, n) => '<select id="' + id + '">' + group.map((r,i) => opt(i,(i+1) + '・' + label(r),i === n)).join('') + '</select>';
      const detail = r => [label(r), r.hourUnknown ? '時辰不詳' : r.time, r.gender, r.placeName || r.place || '未校正',
        '分類 ' + (r.category || '未分類'), '關係 ' + (r.relationship || ''), '標籤 ' + (r.tags || []).join('、'),
        '備註 ' + (r.notes || ''), '宮位筆記 ' + Object.keys(r.palaceNotes || {}).length + ' 則'].join('\n');
      sheet('<h2>比較並合併命盤</h2><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px">' +
        '<section><label>主檔 ' + select('mergeKeep',keep) + '</label><pre style="white-space:pre-wrap">' + esc(detail(group[keep])) + '</pre></section>' +
        '<section><label>併入來源 ' + select('mergeOther',other) + '</label><pre style="white-space:pre-wrap">' + esc(detail(group[other])) + '</pre></section></div>' +
        '<p>採用主檔生辰，合併兩筆的標籤和筆記，並把可確認歸屬的事件與快照移到主檔。次要命盤進回收桶，可單獨復原。</p>' +
        '<label class="row"><input id="mergeConfirmed" type="checkbox"> 確認這兩筆是同一人</label>' + btn('mergeConfirm','確認合併') + btn('mergeBack','返回'), a => {
        if (a.act === 'mergeBack') dataTools();
        if (a.act !== 'mergeConfirm') return;
        if (keep === other || !$('mergeConfirmed').checked) throw new Error('請選不同命盤並確認是同一人');
        save(I.mergeDuplicate(data(),group[keep],group[other]));
        dataMessage = '已合併，次要命盤已移至回收桶。'; dataTools();
      });
      function change() { compare(group,+$('mergeKeep').value,+$('mergeOther').value); }
      $('mergeKeep').onchange = change; $('mergeOther').onchange = change;
    }

    return { timeline, report, study, dataTools };
  }
  const api = { create };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiResearchUi = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
