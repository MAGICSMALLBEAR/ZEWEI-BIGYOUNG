(function(root) {
  'use strict';
  function create(d) {
    const { $, O, B, escHtml: esc, showSheet, snapshot, commit, openTarget } = d;
    const data = () => B.toBackup(snapshot()).data;
    const option = (v,t,selected) => '<option value="' + esc(v) + '"' + (selected ? ' selected' : '') + '>' + esc(t) + '</option>';
    const error = e => { const el = $('organizerError'); if (el) el.textContent = '未完成：' + e.message; };
    const action = fn => { d.state().sheetAct = a => { try { const result = fn(a); if (result?.catch) result.catch(error); } catch(e) { error(e); } }; };
    const sheet = html => showSheet(html + '<p id="organizerError" role="alert"></p>');
    const save = next => { commit(next); reminder(); d.backupReminder(); };
    function reminder() {
      const el = $('reviewHint'); if (!el) return;
      const value = data(), count = O.pending(value).length;
      el.innerHTML = value.settings?.reviewReminderEnabled !== false && count ? '<button type="button">有 ' + count + ' 項到期回驗待辦，查看清單</button>' : '';
      el.onclick = () => followups();
    }
    function recovery() {
      const entries = (data().recovery || []).filter(r => ['deleted','active'].includes(r.state)).sort((a,b) => b.at.localeCompare(a.at));
      sheet('<h2>回收桶與操作復原</h2><p>刪除的命盤、事件、占卦可復原。分類／標籤若已再次修改，復原會停止。沒有自動到期清除。</p>' + (entries.length ? entries.map((r,i) => '<div class="item"><b>' + esc(r.type === 'batch' ? '分類／標籤修改（' + r.changes.length + ' 筆）' : ({records:'命盤',events:'事件',divinations:'占卦'}[r.section] + '：' + (r.before.name || r.before.title || r.before.question || r.before.date || r.key))) + '</b><p>' + esc(r.at) + '</p><button data-act="orgRestore" data-v="' + i + '">' + (r.type === 'batch' ? '復原分類／標籤' : '復原') + '</button>' + (r.type === 'delete' ? '<button data-act="orgPurge" data-v="' + i + '">永久清除</button>' : '') + '</div>').join('') : '<p>目前沒有可復原項目。</p>'));
      action(a => {
        if (a.act === 'orgRestore') { save(O.recover(data(), entries[+a.v].id)); recovery(); }
        if (a.act === 'orgPurge') {
          const id = entries[+a.v].id;
          sheet('<h2>永久清除此回收項目？</h2><p>清除後無法從回收桶復原。只清除此項目的內容；關聯事件與 AI 快照仍保留。刪除標記保留，避免舊備份將它復活。</p><button data-act="orgPurgeConfirm">確認永久清除</button><button data-act="orgCancel">取消</button>');
          action(b => { if (b.act === 'orgCancel') recovery(); if (b.act === 'orgPurgeConfirm') { save(O.recover(data(),id,true)); recovery(); } });
        }
      });
    }
    const ss = { query:'', kind:'全部', profile:'', page:0 };
    const pageSize = 50;
    function pager(total, page) {
      if (total <= pageSize) return '';
      const pages = Math.ceil(total / pageSize);
      return '<div class="dsrow"><button data-act="orgPage" data-v="' + (page - 1) + '"' + (page === 0 ? ' disabled' : '') + '>上一頁</button><span>第 ' + (page + 1) + '／' + pages + ' 頁</span><button data-act="orgPage" data-v="' + (page + 1) + '"' + (page + 1 === pages ? ' disabled' : '') + '>下一頁</button></div>';
    }
    let materials = [], labels = {};
    async function search() {
      try { const loaded = await d.materials(); materials = loaded.items; labels = loaded.labels; renderSearch(); } catch(e) { sheet('<h2>搜尋暫不可用</h2><p>' + esc(e.message) + '</p>'); }
    }
    function renderSearch() {
      const value = data(), found = O.search(O.index(value,materials,labels),ss.query,ss.kind,ss.profile);
      ss.page = Math.max(0, Math.min(ss.page, Math.ceil(found.length / pageSize) - 1));
      const visible = found.slice(ss.page * pageSize, (ss.page + 1) * pageSize);
      sheet('<h2>跨資料搜尋</h2><p>命盤、宮位筆記、事件、學習筆記、教材與 AI 回答，只在本機搜尋。</p><div class="synform"><input id="orgQuery" placeholder="輸入多個關鍵詞"><select id="orgKind">' + ['全部','命盤','宮位筆記','事件','AI 快照','學習筆記','教材'].map(k => option(k,k,k===ss.kind)).join('') + '</select><select id="orgPerson">' + option('','全部人物與教材',!ss.profile) + (value.records || []).map(r => option(B.identity(r),r.name || r.date,B.identity(r) === ss.profile)).join('') + '</select><button data-act="orgSearch">搜尋</button></div><p>找到 ' + found.length + ' 筆</p>' + pager(found.length, ss.page) + visible.map((r,i) => '<button class="cand" data-act="orgHit" data-v="' + i + '"><b>' + esc(r.title) + '</b><br>' + esc(r.kind + '・' + r.person + '\n' + d.snippet(r, ss.query)) + '</button>').join(''));
      $('orgQuery').value = ss.query;
      $('orgQuery').onkeydown = e => { if (e.key === 'Enter') runSearch(); };
      function runSearch() { ss.query=$('orgQuery').value; ss.kind=$('orgKind').value; ss.profile=$('orgPerson').value; ss.page=0; renderSearch(); }
      action(a => {
        if (a.act === 'orgSearch') runSearch();
        if (a.act === 'orgPage') { ss.page = +a.v; renderSearch(); }
        if (a.act === 'orgHit') detail(visible[+a.v]);
      });
    }
    function detail(hit) {
      if (hit.kind === 'AI 快照' || hit.kind === '事件') { openTarget(hit.kind === '事件' ? 'events':'snapshots',hit.id); return; }
      const note = hit.kind === '學習筆記' ? /^(?:section|course):(\d+)(?::(.*))?$/.exec(hit.id) : null;
      const source = hit.kind === '教材' ? hit.row.raw?.source || hit.row.raw : hit.kind === '學習筆記' && hit.row.source ? hit.row.source : null;
      const video = note ? +note[1] : hit.kind === '教材' ? hit.row.video ?? source?.video : null;
      const time = note?.[2] ?? hit.row.time ?? source?.time;
      const hasCourse = video != null && labels['course:' + video];
      sheet('<h2>' + esc(hit.title) + '</h2><p>' + esc(hit.kind + '・' + hit.person) + '</p>' + d.sourceHtml(source) + '<p style="white-space:pre-wrap">' + esc(hit.text) + '</p>' + (['命盤','宮位筆記'].includes(hit.kind) ? '<button data-act="orgLoadChart">載入此命盤</button>' : '') + (hasCourse ? '<button data-act="orgOpenCourse">開啟原課程</button>' : '') + '<button data-act="orgSearchBack">回搜尋結果</button>');
      action(a => {
        if (a.act === 'orgSearchBack') renderSearch();
        if (a.act === 'orgOpenCourse' && hasCourse) d.openCourse(video, time);
        if (a.act === 'orgLoadChart') { const r = (data().records || []).find(r => B.identity(r) === hit.profile); if(!r) throw new Error('此命盤已不存在，請重新搜尋'); d.applyInput(B.toPwaRecord(r)); d.closeSheet(); }
      });
    }
    let filter='待辦', fq='';
    function followups() {
      const value=data(), today=O.today();
      const calendarTasks=O.calendarTasks(value);
      const entries=(value.followups || []).filter(f => (filter==='全部' || (filter==='到期' ? f.state==='open' && f.due<=today : filter==='待辦' ? f.state==='open' : f.state==='done')) && (f.title+' '+f.note).toLowerCase().includes(fq.toLowerCase())).sort((a,b)=>a.due.localeCompare(b.due));
      sheet('<h2>待回驗清單與提醒</h2><p>開啟程式時顯示到期提醒。匯出所有可回驗待辦至行事曆可設定當天 09:00 提醒，檔案只含日期與通用標題。</p><button data-act="orgReminderToggle">到期提醒：' + (value.settings?.reviewReminderEnabled !== false ? '開啟':'關閉') + '</button><button data-act="orgNewTask">新增回驗待辦</button><button data-act="orgCalendar"' + (calendarTasks.length ? '' : ' disabled') + '>匯出回驗行事曆（.ics）</button><div class="synform"><input id="orgTaskQuery" placeholder="搜尋待辦標題與筆記"><select id="orgTaskFilter">' + ['待辦','到期','已完成','全部'].map(f=>option(f,f,f===filter)).join('') + '</select><button data-act="orgTaskFilter">篩選</button></div>' + (entries.length ? entries.map((f,i)=>{
        const exists=(value[f.section] || []).some(r=>r.id===f.target);
        return '<div class="item"><b>' + esc(f.title) + '</b><p>' + esc(f.due+'・'+({open:'待回驗',done:'已完成待辦',dismissed:'已取消'}[f.state])) + '</p><p>' + esc(f.note) + '</p>' + (exists ? '<button data-act="orgTaskOpen" data-v="'+i+'">開啟原始紀錄</button><button data-act="orgTaskEdit" data-v="'+i+'">編輯日期／筆記</button><button data-act="orgTaskDone" data-v="'+i+'">'+(f.state==='done'?'重新開啟待辦':'完成待辦')+'</button>' : '<p>原始資料已刪除；復原後可再查看。</p>') + '</div>';
      }).join('') : '<p>目前沒有符合的回驗待辦。</p>'));
      $('orgTaskQuery').value=fq;
      action(a=>{
        if(a.act==='orgReminderToggle') { save({...value,settings:{...value.settings,reviewReminderEnabled:value.settings?.reviewReminderEnabled===false}}); followups(); }
        if(a.act==='orgTaskFilter') { fq=$('orgTaskQuery').value;filter=$('orgTaskFilter').value;followups(); }
        if(a.act==='orgNewTask') pick();
        if(a.act==='orgCalendar' && calendarTasks.length) d.saveCalendar(O.followupIcs(calendarTasks));
        if(['orgTaskOpen','orgTaskEdit','orgTaskDone'].includes(a.act)) {
          const f=entries[+a.v];
          if(a.act==='orgTaskOpen') openTarget(f.section,f.target);
          if(a.act==='orgTaskEdit') schedule(f.section,f.target);
          if(a.act==='orgTaskDone') { save(O.followup(data(),f.section,f.target,{state:f.state==='done'?'open':'done'}));followups(); }
        }
      });
    }
    function pick(query='', page=0) {
      const items=O.index(data()).filter(r=>['事件','AI 快照'].includes(r.kind)), found=query.trim()?O.search(items,query):items;
      page = Math.max(0, Math.min(page, Math.ceil(found.length / pageSize) - 1));
      const visible = found.slice(page * pageSize, (page + 1) * pageSize);
      sheet('<h2>選擇事件或 AI 快照</h2><input id="orgPickQuery" placeholder="搜尋事件或問題"><button data-act="orgPickSearch">搜尋</button><p>找到 '+found.length+' 筆</p>' + pager(found.length, page) + visible.map((r,i)=>'<button class="cand" data-act="orgPick" data-v="'+i+'">'+esc(r.kind+'・'+r.person+'・'+r.title)+'</button>').join('') + '<button data-act="orgTaskBack">回待辦清單</button>');
      $('orgPickQuery').value=query;
      action(a=>{ if(a.act==='orgPickSearch') pick($('orgPickQuery').value); if(a.act==='orgPage') pick(query, +a.v); if(a.act==='orgTaskBack') followups(); if(a.act==='orgPick') { const r=visible[+a.v];schedule(r.kind==='事件'?'events':'snapshots',r.id); } });
    }
    function schedule(section,target) {
      const value=data(), row=(value[section] || []).find(r=>r.id===target); if(!row) throw new Error('原始資料已不存在');
      const prior=(value.followups || []).find(f=>f.section===section && f.target===target) || {due:O.today(new Date(Date.now()+7*86400000)),note:'',state:'open'};
      sheet('<h2>安排回驗</h2><p>'+esc(row.question || row.title)+'</p><label>回驗日期<input id="orgDue" type="date"></label><textarea id="orgTaskNote" maxlength="2000" placeholder="回驗提醒筆記"></textarea><select id="orgTaskState">'+[['open','待回驗'],['done','已完成待辦'],['dismissed','取消待辦']].map(([v,t])=>option(v,t,v===prior.state)).join('')+'</select><button data-act="orgScheduleSave">保存待辦</button><button data-act="orgTaskBack">回待辦清單</button>');
      $('orgDue').value=prior.due;$('orgTaskNote').value=prior.note;
      action(a=>{if(a.act==='orgTaskBack') followups(); if(a.act==='orgScheduleSave') {const due=$('orgDue').value;if(!O.dateOK(due)) throw new Error('請輸入有效日期'); save(O.followup(data(),section,target,{due,note:$('orgTaskNote').value.trim(),state:$('orgTaskState').value}));followups();}});
    }
    return { recovery, search, followups, schedule, reminder };
  }
  const api={create}; if(typeof module!=='undefined' && module.exports) module.exports=api; else root.ZiweiOrganizerUi=api;
}(typeof globalThis!=='undefined'?globalThis:this));
