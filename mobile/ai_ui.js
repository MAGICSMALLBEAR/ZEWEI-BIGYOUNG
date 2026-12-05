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
    let aiRequest = null, geminiSessionKey = null, loadingTimer = null;
    /** 其他服務本次使用的金鑰（未勾選記住時只存在記憶體） */
    const sessionKeys = {};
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

  const AP = () => window.ZiweiAiProviders;

  /** 其他 AI 服務的設定（ziwei.ai）：目前服務、各家模型、自訂網址、記住的金鑰；Gemini 沿用 ziwei.gemini */
  function aiStore() {
    try {
      const v = JSON.parse(store('ziwei.ai') || '{}');
      return v && typeof v === 'object' && !Array.isArray(v) ? v : {};
    } catch (e) { return {}; }
  }

  /** 某家服務已存的設定 → { provider, apiKey, model, baseUrl, rememberKey } */
  function savedAiSettings(id) {
    if (id === 'gemini') {
      const g = gemini();
      return { provider: 'gemini', apiKey: g.key || '', model: g.model || '', baseUrl: '', rememberKey: !!g.rememberKey };
    }
    const v = aiStore();
    const keys = v.keys && typeof v.keys === 'object' ? v.keys : {};
    const models = v.models && typeof v.models === 'object' ? v.models : {};
    return { provider: id, apiKey: sessionKeys[id] != null ? sessionKeys[id] : (keys[id] || ''), model: models[id] || '',
      baseUrl: v.baseUrl || '', rememberKey: v.rememberKey === true };
  }

  /** 畫面上目前填的設定 */
  function formAiSettings() {
    return { provider: $('aiProvider') ? $('aiProvider').value : 'gemini', apiKey: String($('aiKey').value || '').trim(),
      model: String($('aiModel').value || '').trim(), baseUrl: $('aiBaseUrl') ? String($('aiBaseUrl').value || '').trim() : '' };
  }

  function hasSavedKey(p) {
    return !!savedAiSettings(p.id).apiKey.trim();
  }

  function formatLabel(fmt) {
    return fmt === 'gemini' ? 'Gemini 原生' : fmt === 'anthropic' ? 'Anthropic 原生' : 'OpenAI 相容';
  }

  function renderProviderChips(activeId) {
    const box = $('aiProviderChips');
    if (!box) return;
    box.innerHTML = AP().PROVIDERS.filter((p) => p.quickChip).map((p) => {
      const lbl = p.shortLabel || p.label;
      const saved = hasSavedKey(p) ? ' ✓' : '';
      return '<button type="button" class="pchip' + (p.id === activeId ? ' on' : '') + '" data-act="aiPickProvider" data-v="' + p.id + '">' +
        escHtml(lbl + saved) + '</button>';
    }).join('');
  }

  /** 換服務時把該家已存的值帶進欄位，並更新提示 */
  function fillAiProvider(id) {
    const p = AP().byId(id), v = savedAiSettings(p.id);
    $('aiKey').value = v.apiKey;
    $('aiKey').placeholder = p.keyOptional ? 'API Key（可留空）' : '填入 ' + p.label + ' 的 API Key';
    $('aiModel').value = v.model;
    $('aiModel').placeholder = p.defaultModel ? '模型（留空用預設 ' + p.defaultModel + '）' : '模型（' + p.modelHint + '）';
    if ($('aiBaseUrl')) $('aiBaseUrl').value = v.baseUrl;
    if ($('aiBaseUrlRow')) $('aiBaseUrlRow').style.display = p.baseUrl ? 'none' : '';
    $('aiRememberKey').checked = !!v.rememberKey;
    if ($('aiKeyHelpBtn')) {
      $('aiKeyHelpBtn').style.display = '';
      $('aiKeyHelpBtn').textContent = p.keyOptional ? '設定說明' : '取得金鑰教學';
    }
    renderProviderChips(p.id);
    if ($('aiProviderCaps')) {
      $('aiProviderCaps').textContent = [
        formatLabel(p.format),
        p.supportsVision ? '支援看圖辨識' : '僅文字問答',
        p.keyOptional ? '免金鑰（本機／自訂）' : '需 API Key',
      ].join(' · ');
    }
    if ($('aiProviderNote')) $('aiProviderNote').textContent = [p.keyHint, p.note].filter(Boolean).join('　');
    if ($('aiKeyNotice')) $('aiKeyNotice').textContent = '記住金鑰會存入此瀏覽器，不會匯出到備份；發問時直接連到 ' + p.label + '，不經第三方中轉。';
  }

  function showApiKeyTutorial() {
    const curId = $('aiProvider') ? $('aiProvider').value : (aiStore().provider || 'gemini');
    const p = AP().byId(curId);
    const intro = p.id === 'gemini'
      ? 'Google 提供個人學習者與開發者免費的 Gemini API 額度，算盤學習可零成本入門。'
      : p.id === 'openrouter'
        ? 'OpenRouter 只需一把金鑰即可統一呼叫 GPT、Claude、Gemini、DeepSeek 等上百種模型。'
        : (p.id === 'ollama' || p.id === 'lmstudio')
          ? p.label + ' 在您自己的電腦離線運算，不需申請金鑰，命盤資料完全不離開本機。'
          : p.id === 'custom'
            ? '可自由串接企業內網代理、地區專用端點（如通義大陸版／Kimi 大陸版）或任何相容服務。'
            : p.label + ' 使用官方直連端點（' + formatLabel(p.format) + '），填入金鑰即可在智能助教與看圖辨識中使用。';
    const steps = p.id === 'ollama' ? [
      '前往官網下載並安裝 Ollama（支援 Windows／macOS／Linux）。',
      '於終端機執行 ollama pull qwen2.5（或 llama3.2），並設定環境變數 OLLAMA_ORIGINS=* 以允許瀏覽器跨來源連線。',
      '確認 Ollama 服務已啟動（預設網址 ' + p.baseUrl + '），API Key 可留空。',
      '回到本頁填入模型名稱或按「載入模型清單」挑選，點擊「保存」即可離線使用！',
    ] : p.id === 'lmstudio' ? [
      '前往官網下載並安裝 LM Studio，於軟體內下載任一 GGUF 模型。',
      '切到「Developer / Local Server」分頁，載入模型、開啟 CORS 選項並啟動伺服器（預設埠號 1234）。',
      '確認伺服器位址為 ' + p.baseUrl + '，API Key 可留空。',
      '回到本頁按「載入模型清單」挑選已載入模型並點擊「保存」即可使用！',
    ] : p.id === 'custom' ? [
      '準備任何支援 OpenAI /chat/completions 格式的端點（如自架 vLLM、LiteLLM 或大陸區端點）。',
      '在「服務網址」填入完整基底位址（通常結尾為 /v1 或 /paas/v4）。',
      '若該端點需要驗證請填入 API Key；本機或免驗證端點可留空。',
      '填入模型名稱或按「載入模型清單」挑選後點擊「保存」即可使用！',
    ] : [
      '前往 ' + p.label + ' 官方控制台（' + p.keyHint + '）。',
      '登入帳號並建立一組新的 API Key，將完整金鑰字串複製下來。',
      '回到本頁貼進「API Key」欄位；模型欄' + (p.defaultModel ? '可留空用預設 ' + p.defaultModel : '請按右側「載入模型清單」挑選或自行輸入') + '。',
      '點擊「保存」後即可在上方晶片或選單隨時切換各家 AI 服務！',
    ];
    const securityNote = p.keyOptional && p.baseUrl.startsWith('http://localhost')
      ? '本機隱私保證：對話與命盤資料直接送往本機 ' + p.label + '，不會傳送到任何外部伺服器。'
      : p.keyOptional
        ? '安全保證：若有填寫金鑰僅保存在此瀏覽器，直連您設定的端點，不經任何第三方中轉。'
        : '安全保證：金鑰僅保存在本機瀏覽器，直連 ' + p.label + ' 伺服器，不經任何第三方中轉；各家金鑰可分開保存、隨時切換。';

    let modal = document.getElementById('aiTutorialModal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'aiTutorialModal';
      modal.className = 'companion-modal';
      document.body.appendChild(modal);
    }
    modal.innerHTML = `
      <div class="modal-backdrop"></div>
      <div class="modal-content" style="max-width:440px;padding:16px;">
        <div class="modal-head" style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">
          <h3 style="margin:0;font-size:16px;color:#673ab7;display:flex;align-items:center;gap:6px;">
            <span>🔑</span><span>${escHtml((p.keyOptional ? '如何設定 ' : '如何取得 ') + p.label + (p.keyOptional ? '' : ' 金鑰'))}</span>
          </h3>
          <button type="button" class="modal-close" data-act="close" style="border:0;background:none;font-size:16px;cursor:pointer;">✕</button>
        </div>
        <div style="font-size:13px;line-height:1.4;margin-bottom:10px;">${escHtml(intro)}</div>
        ${p.consoleUrl ? `<div style="margin-bottom:12px;"><button type="button" id="copyAiConsoleUrl" class="mini" style="font-size:11px;cursor:pointer;padding:3px 8px;">📋 複製網址 ${escHtml(p.consoleUrl)}</button></div>` : ''}
        <div style="display:flex;flex-direction:column;gap:10px;font-size:12.5px;line-height:1.4;margin-bottom:14px;">
          ${steps.map((s, i) => `
          <div style="display:flex;gap:8px;align-items:flex-start;">
            <span style="background:#673ab7;color:#fff;border-radius:50%;width:20px;height:20px;display:inline-flex;align-items:center;justify-content:center;font-size:11px;font-weight:bold;flex:0 0 auto;">${i + 1}</span>
            <div>${escHtml(s)}</div>
          </div>`).join('')}
        </div>
        <div style="background:#fff8e1;border:1px solid #ffe082;border-radius:6px;padding:8px 10px;font-size:11.5px;color:#f57f17;margin-bottom:12px;line-height:1.35;">
          🔒 ${escHtml(securityNote)}
        </div>
        <div style="text-align:right;">
          <button type="button" data-act="close" class="go" style="padding:6px 16px;cursor:pointer;">我知道了</button>
        </div>
      </div>
    `;
    modal.style.display = 'flex';
    modal.querySelectorAll('[data-act="close"]').forEach(b => b.onclick = () => modal.style.display = 'none');
    const backdrop = modal.querySelector('.modal-backdrop');
    if (backdrop) backdrop.onclick = () => modal.style.display = 'none';
    const copyBtn = modal.querySelector('#copyAiConsoleUrl');
    if (copyBtn && p.consoleUrl) {
      copyBtn.onclick = () => {
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(p.consoleUrl).then(() => {
            copyBtn.textContent = '✓ 已複製網址！';
            setTimeout(() => { copyBtn.textContent = '📋 複製網址 ' + p.consoleUrl; }, 2000);
          });
        }
      };
    }
  }

  /** AI 回答：提到的宮名（命宮、大限夫妻宮…）可點，點了回盤面標出那一宮（同 App ai_assistant_ui.dart _answerText）。
   *  合盤、占卦、時辰不詳的問答講的不是目前本命盤，不做連結 */
  function answerHtml(text) {
    const CT = window.ZiweiChartText;
    const ms = (!state.aiCustom && deps.showPalace && CT && CT.palaceMentions && state.chart) ? CT.palaceMentions(text, state.chart, state.ov) : [];
    if (!ms.length) return escHtml(text);
    let h = '', pos = 0;
    ms.forEach(([a, b, i]) => {
      h += escHtml(text.slice(pos, a)) + '<b class="pal-link" role="button" tabindex="0" data-act="aiPal" data-v="' + i + '" title="回盤面標出這一宮">' + escHtml(text.slice(a, b)) + '</b>';
      pos = b;
    });
    return h + escHtml(text.slice(pos));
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
      const body = answerHtml(t.display);
      let h = '<div class="tch"><span class="k" style="display:flex;align-items:center;gap:6px;">' + miniAvatar + '<span>' + escHtml(compName) + '（AI 智能助教解惑）</span></span><span class="v" style="white-space:pre-wrap">' + body + '</span></div>' +
        (body.includes('class="pal-link"') ? '<p class="meta">點畫底線的宮名，回盤面標出那一宮</p>' : '');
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
      '<div class="dsrow">' + [['local', '三師本地智慧'], ['gemini', 'AI 智能問答']]
      .map(([v, l]) => '<button type="button" class="pchip' + (v === tab ? ' on' : '') + '" data-act="aiTab" data-v="' + v + '">' + l + '</button>').join('') + '</div>';
    if (tab === 'local') {
      const r = window.ZiweiLearn.ai.localReadings(chart);
      html += '<p class="meta">本地免聯網推論：結合大耕老師格局架構、簡少年行動指引與吳明光三方四正判斷式。</p>' +
        Object.keys(r).map((k) => '<div class="tch"><span class="k">' + k + '</span><span class="v" style="white-space:pre-wrap">' + escHtml(r[k]) + '</span></div>').join('');
    } else {
      const curId = AP().byId(aiStore().provider).id;
      html += '<div style="display:flex;align-items:center;justify-content:space-between;margin-top:10px;">' +
        '<h3 style="margin:0;">AI 服務設定（支援多模型自備金鑰 BYOK）</h3>' +
        '<button type="button" class="mini" id="aiKeyHelpBtn" data-act="aiKeyHelp" style="font-size:11px;color:#673ab7;cursor:pointer;">取得金鑰教學</button>' +
        '</div>' +
        '<div class="dsrow" id="aiProviderChips"></div>' +
        '<div class="synform"><select id="aiProvider" aria-label="AI 服務（共 ' + AP().PROVIDERS.length + ' 家）">' +
        AP().PROVIDERS.map((p) => '<option value="' + p.id + '"' + (p.id === curId ? ' selected' : '') + '>' + escHtml(p.label + (hasSavedKey(p) ? ' ✓ 已填金鑰' : '')) + '</option>').join('') +
        '</select></div>' +
        '<p class="meta" id="aiProviderCaps"></p>' +
        '<div class="synform"><input id="aiKey" type="password" autocomplete="off"></div>' +
        '<div class="synform" id="aiBaseUrlRow"><input id="aiBaseUrl" placeholder="服務網址，例如 http://localhost:11434/v1"></div>' +
        '<div class="synform"><input id="aiModel"><button type="button" class="mini" data-act="aiLoadModels" id="aiLoadModels">載入模型清單</button></div>' +
        '<div id="aiModelList"></div>' +
        '<label class="row"><input type="checkbox" id="aiRememberKey"> 在這台瀏覽器記住金鑰（預設不記，關閉頁面後清除）</label>' +
        '<p class="meta" id="aiRememberRisk" style="color:#b3261e;">風險：記住後金鑰以未加密方式存在瀏覽器儲存區，同一台電腦的其他使用者、瀏覽器擴充功能或惡意程式都可能讀到；共用或公用電腦請勿勾選，並在服務商後台設定用量上限。App 版改存系統金鑰庫。</p>' +
        '<button type="button" class="mini" data-act="aiSaveKey">保存</button>' +
        '<p class="meta" id="aiProviderNote"></p><p class="meta" id="aiKeyNotice"></p>' +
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
      const curProvider = AP().byId(aiStore().provider).id;
      $('aiProvider').value = curProvider;
      fillAiProvider(curProvider);
      $('aiProvider').onchange = () => { $('aiModelList').innerHTML = ''; fillAiProvider($('aiProvider').value); };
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
      if (curCustom && curCustom.initialPrompt && $('aiQ') && !$('aiQ').value) {
        $('aiQ').value = curCustom.initialPrompt;
      }
      $('aiQ').oninput = () => { $('aiPreviewOut').innerHTML = ''; };
      contextNotice();
    }
    state.sheetAct = (d) => {
      if (d.act === 'aiTab') openAi(d.v, state.aiCustom);
      else if (d.act === 'aiPickProvider') {
        const pid = AP().byId(d.v).id;
        if ($('aiProvider')) $('aiProvider').value = pid;
        if ($('aiModelList')) $('aiModelList').innerHTML = '';
        fillAiProvider(pid);
      } else if (d.act === 'aiSaveKey') {
        const f = formAiSettings(), p = AP().byId(f.provider);
        const rememberKey = $('aiRememberKey').checked === true;
        const v = aiStore();
        v.provider = p.id;
        if (p.id === 'gemini') {
          store('ziwei.gemini', JSON.stringify({ ...(rememberKey ? { key: f.apiKey } : {}), rememberKey, model: f.model }));
          geminiSessionKey = f.apiKey;
        } else {
          const keys = { ...(v.keys || {}) }, models = { ...(v.models || {}) };
          if (rememberKey && f.apiKey) keys[p.id] = f.apiKey; else delete keys[p.id];
          if (f.model) models[p.id] = f.model; else delete models[p.id];
          v.keys = keys; v.models = models; v.rememberKey = rememberKey;
          if (!p.baseUrl) { if (f.baseUrl) v.baseUrl = f.baseUrl; else delete v.baseUrl; }
          sessionKeys[p.id] = f.apiKey;
        }
        store('ziwei.ai', JSON.stringify(v));
        fillAiProvider(p.id);
        const selOpt = $('aiProvider') && $('aiProvider').querySelector('option[value="' + p.id + '"]');
        if (selOpt) selOpt.textContent = p.label + (hasSavedKey(p) ? ' ✓ 已填金鑰' : '');
        const model = AP().settings(f).resolvedModel;
        $('aiOut').innerHTML = '<p class="meta">已保存 ' + escHtml(p.label) + ' 設定（模型：' + escHtml(model || '尚未填寫') + '）</p>';
      } else if (d.act === 'aiLoadModels') {
        const f = formAiSettings(), btn = $('aiLoadModels');
        btn.disabled = true; btn.textContent = '載入中…';
        AP().listModels(f).then((list) => {
          $('aiModelList').innerHTML = list.length
            ? '<details open><summary>' + escHtml(AP().byId(f.provider).label) + ' 可用模型（' + list.length + '）</summary><div class="dsrow">' +
              list.map((m) => '<button type="button" class="pchip" data-act="aiPickModel" data-v="' + escHtml(m) + '">' + escHtml(m) + '</button>').join('') + '</div></details>'
            : '<p class="meta">這家服務沒有回傳可用的模型</p>';
        }).catch((e) => {
          $('aiModelList').innerHTML = '<p class="meta" style="color:var(--accent)">' + escHtml(e && e.message ? e.message : e) + '</p>';
        }).finally(() => { btn.disabled = false; btn.textContent = '載入模型清單'; });
      } else if (d.act === 'aiPickModel') {
        $('aiModel').value = d.v;
        $('aiModelList').innerHTML = '';
      } else if (d.act === 'aiPal') {
        deps.showPalace(+d.v);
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
      } else if (d.act === 'aiKeyHelp') {
        showApiKeyTutorial();
      } else if (d.act === 'aiCancel') {
        if (loadingTimer) { clearInterval(loadingTimer); loadingTimer = null; }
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
    const aiSettings = formAiSettings();
    const aiProblem = AP().browserProblem(aiSettings), aiLabel = AP().byId(aiSettings.provider).label;
    if (!preview && aiProblem) { $('aiOut').innerHTML = '<p class="meta" style="color:var(--accent)">' + escHtml(aiProblem) + '</p>'; return; }
    // 未按「保存」也用本次填的金鑰（只存在記憶體）
    if (aiSettings.provider === 'gemini') geminiSessionKey = aiSettings.apiKey; else sessionKeys[aiSettings.provider] = aiSettings.apiKey;
    if (aiRequest) aiRequest.abort();
    const request = new AbortController();
    aiRequest = request;
    const chat = Array.isArray(state.aiChat) ? state.aiChat : [];
    const prevHtml = renderAiChatHtml();
    $('aiPreviewOut').innerHTML = '';
    const comp = window.ZiweiCompanion ? window.ZiweiCompanion.active : null;
    const compId = comp ? comp.id : 'master_gengyun';
    const compName = comp ? comp.name : '耕雲先生';
    const loadingPhrases = [
      '正在翻閱紫微斗數三師講義與星曜因果鏈...',
      '正在排盤校驗三方四正與生年四化...',
      '正在比對來因宮與自化轉折...',
      '正在融合星曜特質組織白話解答...'
    ];
    let loadingPhase = 0;
    if (loadingTimer) { clearInterval(loadingTimer); loadingTimer = null; }

    if (!preview) {
      const renderLoadingBox = (phrase) =>
        '<div class="ai-loading-box" style="padding:12px;border:1px solid rgba(103,58,183,0.3);border-radius:10px;background:var(--card-bg,#f9f7fb);margin-bottom:10px;">' +
          '<div style="display:flex;align-items:center;gap:10px;">' +
            '<div style="flex:0 0 32px;">' + (window.ZiweiCompanion ? window.ZiweiCompanion.renderAvatarHtml(compId, 'thinking', 32) : '') + '</div>' +
            '<div style="flex:1;">' +
              '<div style="font-weight:bold;font-size:13px;color:#673ab7;">' + escHtml(compName) + ' · 推演中...</div>' +
              '<div id="aiLoadingPhrase" style="font-size:11.5px;color:var(--muted);margin-top:2px;">' + escHtml(phrase) + '</div>' +
            '</div>' +
          '</div>' +
          '<div style="margin-top:8px;height:4px;border-radius:2px;background:rgba(103,58,183,0.15);overflow:hidden;position:relative;">' +
            '<div style="height:100%;width:60%;background:#673ab7;border-radius:2px;animation:aiProgressPulse 1.8s infinite ease-in-out;"></div>' +
          '</div>' +
        '</div>';

      $('aiOut').innerHTML = ptext(prevHtml + renderLoadingBox(loadingPhrases[0]));

      const mentorStatus = $('aiMentorStatus');
      if (mentorStatus) mentorStatus.textContent = loadingPhrases[0];
      const mentorAvatar = $('aiMentorAvatar');
      if (mentorAvatar && window.ZiweiCompanion) mentorAvatar.innerHTML = window.ZiweiCompanion.renderAvatarHtml(compId, 'thinking', 46);

      loadingTimer = setInterval(() => {
        loadingPhase++;
        const p = loadingPhrases[loadingPhase % loadingPhrases.length];
        const phraseEl = $('aiLoadingPhrase');
        if (phraseEl) phraseEl.textContent = p;
        if (mentorStatus) mentorStatus.textContent = p;
      }, 3500);
    } else {
      $('aiOut').innerHTML = ptext(prevHtml);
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
      $('aiPreviewOut').innerHTML = '<details open><summary>預覽送往 ' + escHtml(aiLabel) + ' 的內容</summary><div style="white-space:pre-wrap">' +
        escHtml([...histPayload.map(h => (h.role === 'user' ? '先前提問' : '先前回答') + '\n' + h.text), '本次提問\n' + sentText].join('\n\n')) + '</div></details>';
      return;
    }
    const capturedInput = deps.snapshotInput();
    const savedContext = { id: 'ai-' + Date.now() + '-' + Math.random().toString(36).slice(2), profile: capturedInput.id,
      input: capturedInput, question: prompt, provider: aiSettings.provider, model: AP().settings(aiSettings).resolvedModel,
      school: { ...capturedInput.school }, mode: custom?.title || '本命問答', chartDoc: chartDoc || '',
      effectiveBirth: new Date(Date.UTC(state.chart.birthSolar.y, state.chart.birthSolar.m - 1, state.chart.birthSolar.d, state.chart.birthSolar.h, state.chart.birthSolar.mi)).toISOString(),
      overlayYear: state.ov?.year || null, withRefs, withInsights, requestPrompt: sentText, history: histPayload, refs: ctx?.refs || [] };
    const reply = await window.ZiweiLearn.ai.askAi({
      settings: aiSettings,
      chart: state.chart,
      prompt,
      context: ctx,
      chartDoc,
      extraDoc,
      history: histPayload,
      signal: request.signal,
    });
    if (loadingTimer) { clearInterval(loadingTimer); loadingTimer = null; }
    if (aiRequest !== request) return;
    aiRequest = null;
    const res = reply.text;
    if (reply.error) {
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

    return { open: openAi, cancel() { if (aiRequest) aiRequest.abort(); aiRequest = null; },
      /** 目前選定的 AI 服務設定（含本次未記住的金鑰）：給他家命盤匯入看圖用 */
      currentSettings() { return savedAiSettings(AP().byId(aiStore().provider).id); } };
  }
  const api = { create };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiAiUi = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
