/* AI feature UI owns its conversation, credentials-in-memory and active request. */
(function (root) {
  'use strict';
  function create(deps) {
    const { $, store, escHtml, ptext, pn, srcHtml, showSheet, loadTeachers,
      byId, teachEntries, effectivePatterns, currentChartText, readAppExtra,
      currentEventOwner, palaceNotes } = deps;
    const state = {
      get chart() { return deps.view().chart; },
      get ov() { return deps.view().ov; },
      set sheetAct(fn) { deps.setAction(fn); },
    };
    let aiRequest = null, geminiSessionKey = null;
    let contextStart = 0, contextPolicy = null;
  const AI_QUICK = ['請綜合三位老師的角度，分析我適合創業還是當上班族？', '我的正緣何時會出現？另一半大概是什麼樣的性格？',
    '我命盤中的化忌在哪裡？該如何轉化為成功的動力？', '今年運勢中，我最需要防範的三個盲點是什麼？'];
  function gemini() {
    try {
      const v = JSON.parse(store('ziwei.gemini') || '{}');
      if (!v || typeof v !== 'object' || Array.isArray(v)) return {};
      return { ...v, key: geminiSessionKey === null ? v.key : geminiSessionKey, rememberKey: v.rememberKey === true || (v.rememberKey == null && !!v.key) };
    } catch (e) { return { key: geminiSessionKey || '' }; }
  }

  function renderAiChatHtml() {
    const A = window.ZiweiAiContext;
    const list = Array.isArray(state.aiChat) ? state.aiChat : [];
    if (!list.length) return '';
    const comp = window.ZiweiCompanion ? window.ZiweiCompanion.active : null;
    const compName = comp ? comp.name : '耕雲先生';
    const compId = comp ? comp.id : 'master_gengyun';
    const miniAvatar = window.ZiweiCompanion ? window.ZiweiCompanion.renderAvatarHtml(compId, 'speaking', 22) : '';

    return list.map((t, i) => {
      if (t.role === 'user') {
        return '<div class="tch"><span class="k">我（提問）</span><span class="v" style="white-space:pre-wrap">' + escHtml(t.display) + '</span></div>';
      }
      let h = '<div class="tch"><span class="k" style="display:flex;align-items:center;gap:6px;">' + miniAvatar + '<span>' + escHtml(compName) + '（AI 智能助教解惑）</span></span><span class="v" style="white-space:pre-wrap">' + escHtml(t.display) + '</span></div>';
      if (t.ctx && A && i === list.length - 1) {
        const refHtml = (r) => '<div class="tch"><span class="k">[' + r.id + '] ' + escHtml(r.teacher + '・' + r.title) + '</span><span class="v">' +
          escHtml(r.text) + '</span>' + srcHtml(r.source, r.teacher) + '</div>';
        const cited = A.cited(t.ctx, t.display);
        h += '<h3 id="aiCited">' + (cited.length ? '引用的教材（' + cited.length + ' 條）' : '這次回答沒有標註教材編號') + '</h3>' +
          cited.map(refHtml).join('') +
          '<details class="notes"><summary>這次附上的全部教材（' + t.ctx.refs.length + ' 條，宮位：' + t.ctx.palaces.map(pn).join('、') + '）</summary>' +
          t.ctx.refs.map(refHtml).join('') + '</details>';
      }
      h += '<button type="button" data-act="aiSaveSnapshot" data-v="' + i + '"' + (t.saved ? ' disabled' : '') + '>' + (t.saved ? '已保存解讀快照' : '保存解讀快照') + '</button>';
      return h;
    }).join('');
  }

  function openAi(tab, custom) {
    const { chart } = state;
    if (!chart || !window.ZiweiLearn) return;
    if (custom !== undefined) state.aiCustom = custom || null;
    else if (tab === undefined) state.aiCustom = null;
    const curCustom = state.aiCustom || null;
    const chatKey = JSON.stringify([curCustom?.title, curCustom?.chartDoc ?? currentChartText(false), deps.snapshotInput().id]);
    if (state.aiChatKey !== chatKey) {
      state.aiChatKey = chatKey;
      resetChat();
    }
    tab = tab === 'gemini' || tab === 'local' ? tab : (state.aiTab || 'local');
    state.aiTab = tab;
    const g = gemini();
    const quickList = (curCustom && Array.isArray(curCustom.quickPrompts) && curCustom.quickPrompts.length) ? curCustom.quickPrompts : AI_QUICK;

    const comp = window.ZiweiCompanion ? window.ZiweiCompanion.active : null;
    const compName = comp ? comp.name : '耕雲先生';
    const compTitle = comp ? comp.title : 'AI 智能導師';
    const compId = comp ? comp.id : 'master_gengyun';
    const compTheme = comp ? comp.themeColor : '#212121';
    const compBadgeBg = comp ? comp.badgeBg : '#f5f5f5';

    const mentorCard = window.ZiweiCompanion ? `
      <div class="ai-mentor-card" style="display:flex;align-items:center;gap:12px;background:var(--card-bg,#fff);border:1px solid var(--line);border-radius:12px;padding:10px 12px;margin:8px 0 12px;box-shadow:0 2px 8px rgba(0,0,0,0.04);">
        <div id="aiMentorAvatar" style="flex:0 0 46px;">${window.ZiweiCompanion.renderAvatarHtml(compId, 'speaking', 46)}</div>
        <div style="flex:1;min-width:0;">
          <div style="font-weight:700;font-size:calc(13.5px * var(--fs, 1));color:${compTheme};display:flex;align-items:center;gap:6px;">
            <span>${compName}</span>
            <small style="font-weight:normal;opacity:0.85;font-size:11px;padding:1px 6px;border-radius:4px;background:${compBadgeBg};">${compTitle}</small>
          </div>
          <div id="aiMentorStatus" style="font-size:calc(12px * var(--fs, 1));color:var(--ink);margin-top:2px;line-height:1.4;">
            主人好！任何關於本盤主星、飛星或運限的疑惑，我結合三師教材為您拆解。
          </div>
        </div>
      </div>
    ` : '';

    let html = '<h2>' + escHtml((curCustom && curCustom.title) || 'AI 智能解讀助教') + '</h2>' +
      mentorCard +
      (curCustom && curCustom.note ? '<p class="meta">' + escHtml(curCustom.note) + '</p>' : '') +
      '<div class="dsrow">' + [['local', '三師本地智慧'], ['gemini', 'Gemini 智能問答']]
      .map(([v, l]) => '<button type="button" class="pchip' + (v === tab ? ' on' : '') + '" data-act="aiTab" data-v="' + v + '">' + l + '</button>').join('') + '</div>';
    if (tab === 'local') {
      const r = window.ZiweiLearn.ai.localReadings(chart);
      html += '<p class="meta">本地免聯網推論：結合大耕老師格局架構、簡少年行動指引與吳明光三方四正判斷式。</p>' +
        Object.keys(r).map((k) => '<div class="tch"><span class="k">' + k + '</span><span class="v" style="white-space:pre-wrap">' + escHtml(r[k]) + '</span></div>').join('');
    } else {
      html += '<h3>Gemini API Key（自備金鑰）</h3><div class="synform"><input id="aiKey" type="password" autocomplete="off" placeholder="填入 Google AI Studio API Key" value="' + escHtml(g.key || '') + '"></div>' +
        '<div class="synform"><input id="aiModel" placeholder="模型（留空用預設 ' + window.ZiweiLearn.DEFAULT_MODEL + '）" value="' + escHtml(g.model || '') + '"></div>' +
        '<label class="row"><input type="checkbox" id="aiRememberKey"' + (g.rememberKey ? ' checked' : '') + '> 在這台瀏覽器記住金鑰（未勾選則關閉頁面後清除）</label>' +
        '<button type="button" class="mini" data-act="aiSaveKey">保存</button>' +
        '<p class="meta">記住金鑰會存入此瀏覽器，不會匯出到備份；發問時直接連到 Google。</p>' +
        '<h3>快捷提問</h3><div class="dsrow">' + quickList.map((q, i) => '<button type="button" class="pchip" data-act="aiQuick" data-v="' + i + '">' + escHtml(q) + '</button>').join('') + '</div>' +
        '<div class="synform"><textarea id="aiQ" rows="3" placeholder="請教 AI 助教關於本盤之任何問題（送出後可繼續追問）..." style="flex:1;padding:6px;"></textarea></div>' +
        '<label class="row"><input type="checkbox" id="aiRefs"' + ((curCustom && curCustom.noRefs) || state.aiNoRefs ? '' : ' checked') + '> 附上三師教材與本盤格局（回答會標註引用了哪條教材）</label>' +
        (!curCustom ? '<label class="row"><input type="checkbox" id="aiInsights"' + (state.aiNoInsights ? '' : ' checked') + '> 附上進階分析與筆記／事件（來因體用、自化交感、飛化忌沖、疊宮引動與個人紀錄）</label>' : '') +
        '<p class="meta" id="aiChartNote">' + (curCustom
          ? (curCustom.chartNote || '本次提問已附上合盤雙方完整命盤、太歲入卦、主星五行與交叉飛星（支援多輪追問）。')
          : (state.ov ? '提問會附上整張命盤與 ' + state.ov.year + ' 年運限（十二宮星曜、亮度、四化、自化；支援多輪追問）'
            : '提問會附上整張命盤（十二宮星曜、亮度、四化、自化；目前沒有疊運限；支援多輪追問）')) + '</p>' +
        '<div class="row" style="gap:8px;align-items:center">' +
        '<button type="button" class="go" data-act="aiAsk">送出</button>' +
        '<button type="button" class="mini" data-act="aiPreview">預覽送出內容</button>' +
        '<button type="button" class="mini" data-act="aiCancel">取消連線</button>' +
        '<button type="button" class="mini" id="aiNewChat" data-act="aiNewChat">新對話</button></div>' +
        '<p class="meta" id="aiContextNotice"></p><div id="aiPreviewOut"></div>' +
        '<div id="aiOut">' + ptext(renderAiChatHtml()) + '</div>';
    }
    showSheet(html);
    if (tab === 'gemini') {
      for (const id of ['aiRefs', 'aiInsights']) {
        if ($(id)) $(id).onchange = () => {
          if (aiRequest) aiRequest.abort();
          aiRequest = null;
          contextStart = state.aiChat.length;
          contextPolicy = null;
          $('aiPreviewOut').innerHTML = '';
          $('aiOut').innerHTML = ptext(renderAiChatHtml());
          if (id === 'aiRefs') state.aiNoRefs = !$('aiRefs').checked;
          if (id === 'aiInsights') state.aiNoInsights = !$('aiInsights').checked;
          contextNotice();
        };
      }
      $('aiQ').oninput = () => { $('aiPreviewOut').innerHTML = ''; };
      contextNotice();
    }
    state.sheetAct = (d) => {
      if (d.act === 'aiTab') openAi(d.v, state.aiCustom);
      else if (d.act === 'aiSaveKey') {
        const key = String($('aiKey').value || '').trim();
        const rememberKey = $('aiRememberKey').checked === true;
        store('ziwei.gemini', JSON.stringify({ ...(rememberKey ? { key } : {}), rememberKey, model: String($('aiModel').value || '').trim() }));
        geminiSessionKey = key;
        $('aiOut').innerHTML = '<p class="meta">已保存 Gemini 設定（模型：' + escHtml(window.ZiweiLearn.normalizeModel($('aiModel').value)) + '）</p>';
      } else if (d.act === 'aiSaveSnapshot') {
        const turn = state.aiChat[+d.v];
        if (!turn || turn.role !== 'model' || !turn.snapshot) return;
        deps.saveSnapshot(turn.snapshot); turn.saved = true;
        $('aiOut').innerHTML = ptext(renderAiChatHtml());
      } else if (d.act === 'aiNewChat') {
        if (aiRequest) aiRequest.abort(); aiRequest = null;
        resetChat();
        $('aiPreviewOut').innerHTML = '';
        contextNotice();
        if ($('aiQ')) $('aiQ').value = '';
        if ($('aiOut')) $('aiOut').innerHTML = '<p class="meta">已開啟新對話，可重新提問。</p>';
      } else if (d.act === 'aiQuick') {
        const q = quickList[+d.v];
        $('aiQ').value = q;
        contextStart = state.aiChat.length;
        aiAsk(q);
      } else if (d.act === 'aiCancel') {
        if (aiRequest) aiRequest.abort();
      } else if (d.act === 'aiAsk' || d.act === 'aiPreview') {
        const q = String($('aiQ').value || '').trim();
        if (q) aiAsk(q, d.act === 'aiPreview');
        else if (d.act === 'aiPreview') $('aiPreviewOut').textContent = '請先輸入要預覽的問題';
      }
    };
  }

  function resetChat() {
    state.aiChat = [];
    contextStart = 0;
    contextPolicy = null;
  }

  function contextNotice() {
    $('aiContextNotice').textContent = state.aiChat.length && state.aiChat.length === contextStart
      ? '下一次提問從新脈絡開始，先前對話仍可在下方查看。'
      : '追問會附上本段對話。更改附帶資料選項會開啟新的脈絡。';
  }

  async function aiAsk(prompt, preview = false) {
    const key = String($('aiKey').value || '').trim();
    if (!preview && !key) { $('aiOut').innerHTML = '<p class="meta" style="color:var(--accent)">請先在上方填寫 Gemini API Key</p>'; return; }
    if (aiRequest) aiRequest.abort();
    const request = new AbortController();
    aiRequest = request;
    const chat = Array.isArray(state.aiChat) ? state.aiChat : [];
    const prevHtml = renderAiChatHtml();
    $('aiPreviewOut').innerHTML = '';
    $('aiOut').innerHTML = ptext(prevHtml + (preview ? '' : '<p class="meta">AI 思考中…</p>'));
    const comp = window.ZiweiCompanion ? window.ZiweiCompanion.active : null;
    const compId = comp ? comp.id : 'master_gengyun';
    if (!preview) {
      const mentorStatus = $('aiMentorStatus');
      if (mentorStatus) mentorStatus.textContent = '正在翻閱三師講義與星曜因果鏈，為您深入推演中...';
      const mentorAvatar = $('aiMentorAvatar');
      if (mentorAvatar && window.ZiweiCompanion) mentorAvatar.innerHTML = window.ZiweiCompanion.renderAvatarHtml(compId, 'thinking', 46);
    }
    const withRefs = !$('aiRefs') || $('aiRefs').checked !== false;
    if (!(state.aiCustom && state.aiCustom.noRefs)) state.aiNoRefs = !withRefs;
    const withInsights = !state.aiCustom && $('aiInsights')?.checked === true;
    if ($('aiInsights')) state.aiNoInsights = !withInsights;
    const policy = `${withRefs}/${withInsights}`;
    if (contextPolicy !== null && contextPolicy !== policy) contextStart = chat.length;
    contextPolicy = policy;
    const activeChat = chat.slice(contextStart);
    const A = window.ZiweiAiContext;
    if (withRefs) await Promise.race([loadTeachers(), new Promise((resolve) => request.signal.addEventListener('abort', resolve, { once: true }))]);
    if (request.signal.aborted || aiRequest !== request) return;
    const ctx = withRefs && A ? A.build(state.chart, prompt, byId, teachEntries(), effectivePatterns()) : null;
    const isFirst = activeChat.length === 0;
    const custom = state.aiCustom || null;
    const chartDoc = custom && custom.chartDoc != null
      ? custom.chartDoc
      : (window.ZiweiChartText ? currentChartText(false) : undefined);
    let extraDoc = '';
    if (isFirst && withInsights && !custom && A && A.buildInsights) {
      const ex = readAppExtra();
      const ownerInfo = currentEventOwner();
      const ev = Array.isArray(ex.events) ? ex.events.filter((e) => ownerInfo.matches(e)) : [];
      extraDoc = A.buildInsights(state.chart, {
        overlay: state.ov,
        overlayRules: window.OVERLAY_RULES,
        palaceNotes: palaceNotes(),
        events: ev,
        question: prompt,
      });
    }
    const histPayload = activeChat.map((h) => ({ role: h.role, text: h.sentText }));
    const sentText = histPayload.length
      ? window.ZiweiLearn.ai.buildFollowUpPrompt(prompt, ctx)
      : window.ZiweiLearn.ai.buildPrompt(state.chart, prompt, ctx, chartDoc, extraDoc);
    if (preview) {
      aiRequest = null;
      if (String($('aiQ').value || '').trim() !== prompt) return;
      $('aiPreviewOut').innerHTML = '<details open><summary>預覽送往 Gemini 的內容</summary><div style="white-space:pre-wrap">' +
        escHtml([...histPayload.map(h => (h.role === 'user' ? '先前提問' : '先前回答') + '\n' + h.text), '本次提問\n' + sentText].join('\n\n')) + '</div></details>';
      return;
    }
    const capturedInput = deps.snapshotInput();
    const savedContext = { id: 'ai-' + Date.now() + '-' + Math.random().toString(36).slice(2), profile: capturedInput.id,
      input: capturedInput, question: prompt, model: window.ZiweiLearn.normalizeModel($('aiModel').value),
      school: { ...capturedInput.school }, mode: custom?.title || '本命問答', chartDoc: chartDoc || '',
      effectiveBirth: new Date(Date.UTC(state.chart.birthSolar.y, state.chart.birthSolar.m - 1, state.chart.birthSolar.d, state.chart.birthSolar.h, state.chart.birthSolar.mi)).toISOString(),
      overlayYear: state.ov?.year || null, withRefs, withInsights, requestPrompt: sentText, history: histPayload, refs: ctx?.refs || [] };
    const res = await window.ZiweiLearn.ai.askGemini({
      chart: state.chart,
      prompt,
      apiKey: key,
      model: $('aiModel').value,
      context: ctx,
      chartDoc,
      extraDoc,
      history: histPayload,
      signal: request.signal,
    });
    if (aiRequest !== request) return;
    aiRequest = null;
    if (/^(API 呼叫失敗|請求發生例外)/.test(String(res))) {
      $('aiOut').innerHTML = ptext(prevHtml + '<div class="tch"><span class="k">連線提示</span><span class="v" style="white-space:pre-wrap">' + escHtml(res) + '</span></div>');
      const mentorStatus = $('aiMentorStatus');
      if (mentorStatus) mentorStatus.textContent = '連線遭遇狀況，請檢查金鑰或網路連線。';
      const mentorAvatar = $('aiMentorAvatar');
      if (mentorAvatar && window.ZiweiCompanion) mentorAvatar.innerHTML = window.ZiweiCompanion.renderAvatarHtml(compId, 'alert', 46);
      return;
    }
    const mentorStatus = $('aiMentorStatus');
    if (mentorStatus) mentorStatus.textContent = '推演完成！以下結合命盤格局與三師教材為您解析：';
    const mentorAvatar = $('aiMentorAvatar');
    if (mentorAvatar && window.ZiweiCompanion) mentorAvatar.innerHTML = window.ZiweiCompanion.renderAvatarHtml(compId, 'happy', 46);
    chat.push({ role: 'user', display: prompt, sentText });
    chat.push({ role: 'model', display: res, sentText: res, ctx, snapshot: { ...savedContext, answer: res, createdAt: new Date().toISOString(), cited: ctx ? window.ZiweiAiContext.cited(ctx, res).map(r => r.id) : [], review: { status: '待驗證', note: '', eventIds: [] } } });
    state.aiChat = chat;
    contextNotice();
    if (String($('aiQ').value || '').trim() === prompt) $('aiQ').value = '';
    $('aiOut').innerHTML = ptext(renderAiChatHtml());
  }

    return { open: openAi, cancel() { if (aiRequest) aiRequest.abort(); aiRequest = null; } };
  }
  const api = { create };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiAiUi = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
