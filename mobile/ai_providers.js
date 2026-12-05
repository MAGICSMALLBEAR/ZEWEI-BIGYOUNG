/* 多家 AI 服務（PWA & Node）：與 flutter_app/lib/ai_providers.dart 同邏輯。
   熱門服務只有三種串接格式（Gemini、OpenAI 相容、Anthropic Claude）：組請求與解析回應為純函式，
   送出共用 send()（逾時、取消、回應大小上限）。各家 API 都允許瀏覽器直接呼叫（CORS），金鑰不經第三方。
   瀏覽器：window.ZiweiAiProviders；node：module.exports。 */
(function (root) {
  'use strict';

  const PROVIDERS = [
    { id: 'gemini', label: 'Google Gemini', shortLabel: 'Gemini', format: 'gemini',
      baseUrl: 'https://generativelanguage.googleapis.com/v1beta', defaultModel: 'gemini-flash-latest',
      modelHint: '例如 gemini-flash-latest、gemini-pro-latest',
      keyHint: 'Google AI Studio（aistudio.google.com）→ Get API key，有免費額度',
      consoleUrl: 'https://aistudio.google.com/apikey', quickChip: true },
    { id: 'openai', label: 'OpenAI（ChatGPT）', shortLabel: 'OpenAI', format: 'openai',
      baseUrl: 'https://api.openai.com/v1',
      modelHint: '例如 gpt-5、gpt-5-mini、gpt-4.1，或按「載入模型清單」挑選',
      keyHint: 'OpenAI 平台（platform.openai.com）→ API keys',
      consoleUrl: 'https://platform.openai.com/api-keys', quickChip: true },
    { id: 'anthropic', label: 'Anthropic Claude', shortLabel: 'Claude', format: 'anthropic',
      baseUrl: 'https://api.anthropic.com/v1', defaultModel: 'claude-opus-5-5',
      modelHint: '例如 claude-opus-5-5、claude-sonnet-5-5、claude-haiku-5-5',
      keyHint: 'Claude 開發者平台（platform.claude.com）→ API Keys',
      consoleUrl: 'https://platform.claude.com/settings/keys', quickChip: true },
    { id: 'openrouter', label: 'OpenRouter（一把 Key 用多家模型）', shortLabel: 'OpenRouter', format: 'openai',
      baseUrl: 'https://openrouter.ai/api/v1', defaultModel: 'openrouter/auto',
      modelHint: 'openrouter/auto 自動挑選；也可填 anthropic/…、openai/…、google/… 等',
      keyHint: 'openrouter.ai → Keys；一把 Key 可切換 GPT、Claude、Gemini 等上百種模型',
      consoleUrl: 'https://openrouter.ai/keys', quickChip: true },
    { id: 'xai', label: 'xAI Grok', shortLabel: 'Grok', format: 'openai',
      baseUrl: 'https://api.x.ai/v1',
      modelHint: '例如 grok-4、grok-3-mini，或按「載入模型清單」挑選',
      keyHint: 'xAI 主控台（console.x.ai）→ API Keys',
      consoleUrl: 'https://console.x.ai/', quickChip: true },
    { id: 'deepseek', label: 'DeepSeek', shortLabel: 'DeepSeek', format: 'openai',
      baseUrl: 'https://api.deepseek.com', defaultModel: 'deepseek-chat',
      modelHint: '例如 deepseek-chat、deepseek-reasoner',
      keyHint: 'DeepSeek 開放平台（platform.deepseek.com）→ API keys',
      consoleUrl: 'https://platform.deepseek.com/api_keys', supportsVision: false, quickChip: true,
      note: 'DeepSeek 的 API 目前不收圖片，只能用在文字問答' },
    { id: 'perplexity', label: 'Perplexity（Sonar 聯網搜尋）', shortLabel: 'Perplexity', format: 'openai',
      baseUrl: 'https://api.perplexity.ai', defaultModel: 'sonar',
      modelHint: '例如 sonar、sonar-pro、sonar-reasoning-pro',
      keyHint: 'Perplexity 設定（perplexity.ai/settings/api）→ API Keys',
      consoleUrl: 'https://www.perplexity.ai/settings/api', quickChip: true,
      note: 'Perplexity 不提供模型清單 API，請直接填 sonar、sonar-pro 或 sonar-reasoning-pro' },
    { id: 'mistral', label: 'Mistral', shortLabel: 'Mistral', format: 'openai',
      baseUrl: 'https://api.mistral.ai/v1', defaultModel: 'mistral-large-latest',
      modelHint: '例如 mistral-large-latest、mistral-medium-latest',
      keyHint: 'Mistral 主控台（console.mistral.ai）→ API Keys',
      consoleUrl: 'https://console.mistral.ai/api-keys' },
    { id: 'groq', label: 'Groq（高速推論）', shortLabel: 'Groq', format: 'openai',
      baseUrl: 'https://api.groq.com/openai/v1',
      modelHint: '例如 llama-3.3-70b-versatile，或按「載入模型清單」挑選',
      keyHint: 'Groq 主控台（console.groq.com）→ API Keys',
      consoleUrl: 'https://console.groq.com/keys', quickChip: true },
    { id: 'together', label: 'Together AI', shortLabel: 'Together', format: 'openai',
      baseUrl: 'https://api.together.xyz/v1',
      modelHint: '按「載入模型清單」挑選，或填入 Together 模型名稱',
      keyHint: 'Together 平台（api.together.ai）→ API Keys',
      consoleUrl: 'https://api.together.ai/settings/api-keys' },
    { id: 'fireworks', label: 'Fireworks AI', shortLabel: 'Fireworks', format: 'openai',
      baseUrl: 'https://api.fireworks.ai/inference/v1',
      modelHint: '按「載入模型清單」挑選，或填入 accounts/fireworks/models/…',
      keyHint: 'Fireworks 主控台（fireworks.ai/account/api-keys）→ Create API Key',
      consoleUrl: 'https://fireworks.ai/account/api-keys' },
    { id: 'cerebras', label: 'Cerebras（超高速推論）', shortLabel: 'Cerebras', format: 'openai',
      baseUrl: 'https://api.cerebras.ai/v1',
      modelHint: '例如 llama-3.3-70b、qwen-3-32b，或按「載入模型清單」挑選',
      keyHint: 'Cerebras Cloud（cloud.cerebras.ai）→ API Keys',
      consoleUrl: 'https://cloud.cerebras.ai/', supportsVision: false,
      note: 'Cerebras 主打超高速文字推論，不收圖片' },
    { id: 'cohere', label: 'Cohere', shortLabel: 'Cohere', format: 'openai',
      baseUrl: 'https://api.cohere.ai/compatibility/v1', defaultModel: 'command-a-03-2025',
      modelHint: '例如 command-a-03-2025、command-r-plus',
      keyHint: 'Cohere Dashboard（dashboard.cohere.com）→ API Keys',
      consoleUrl: 'https://dashboard.cohere.com/api-keys' },
    { id: 'qwen', label: '阿里雲 通義千問 Qwen（國際版）', shortLabel: 'Qwen', format: 'openai',
      baseUrl: 'https://dashscope-intl.aliyuncs.com/compatible-mode/v1', defaultModel: 'qwen-plus',
      modelHint: '例如 qwen-plus、qwen-max、qwen-turbo',
      keyHint: '阿里雲百煉 Model Studio（modelstudio.console.alibabacloud.com）→ API-KEY',
      consoleUrl: 'https://modelstudio.console.alibabacloud.com/', quickChip: true,
      note: '中國大陸帳號請改選「自訂」並填 https://dashscope.aliyuncs.com/compatible-mode/v1' },
    { id: 'moonshot', label: 'Moonshot Kimi', shortLabel: 'Kimi', format: 'openai',
      baseUrl: 'https://api.moonshot.ai/v1',
      modelHint: '例如 kimi-k2-0905-preview、moonshot-v1-auto，或按「載入模型清單」挑選',
      keyHint: 'Moonshot 開放平台（platform.moonshot.ai）→ API Key 管理',
      consoleUrl: 'https://platform.moonshot.ai/console/api-keys', quickChip: true,
      note: '中國大陸帳號請改選「自訂」並填 https://api.moonshot.cn/v1' },
    { id: 'zhipu', label: '智譜 AI（GLM）', shortLabel: 'GLM', format: 'openai',
      baseUrl: 'https://open.bigmodel.cn/api/paas/v4', defaultModel: 'glm-4-plus',
      modelHint: '例如 glm-4-plus、glm-4.5、glm-4-flash',
      keyHint: '智譜開放平台（open.bigmodel.cn）→ API Keys',
      consoleUrl: 'https://open.bigmodel.cn/usercenter/apikeys', quickChip: true,
      note: '海外 Z.AI 帳號請改選「自訂」並填 https://api.z.ai/api/paas/v4' },
    { id: 'siliconflow', label: 'SiliconFlow（矽基流動）', shortLabel: 'SiliconFlow', format: 'openai',
      baseUrl: 'https://api.siliconflow.cn/v1',
      modelHint: '按「載入模型清單」挑選，例如 deepseek-ai/DeepSeek-V3、Qwen/Qwen2.5-72B-Instruct',
      keyHint: 'SiliconFlow（cloud.siliconflow.cn）→ API 金鑰',
      consoleUrl: 'https://cloud.siliconflow.cn/account/ak' },
    { id: 'ollama', label: 'Ollama（本機免費離線）', shortLabel: 'Ollama', format: 'openai',
      baseUrl: 'http://localhost:11434/v1',
      modelHint: '填入本機已下載模型（如 qwen2.5、llama3.2），或按「載入模型清單」',
      keyHint: '本機 Ollama 不需要金鑰，可留空',
      consoleUrl: 'https://ollama.com/', keyOptional: true, quickChip: true,
      note: '免金鑰、資料完全不離開電腦；網頁版須設 OLLAMA_ORIGINS=* 允許瀏覽器連線，遠端主機請改選「自訂」' },
    { id: 'lmstudio', label: 'LM Studio（本機免費離線）', shortLabel: 'LM Studio', format: 'openai',
      baseUrl: 'http://localhost:1234/v1',
      modelHint: '先在 LM Studio 啟動 Local Server，再按「載入模型清單」挑選',
      keyHint: '本機 LM Studio 不需要金鑰，可留空',
      consoleUrl: 'https://lmstudio.ai/', keyOptional: true,
      note: '免金鑰、資料完全不離開電腦；網頁版請於 LM Studio 開啟 CORS，遠端主機請改選「自訂」' },
    { id: 'custom', label: '自訂（任何 OpenAI 相容 API）', shortLabel: '自訂', format: 'openai',
      baseUrl: '',
      modelHint: '填入該服務的模型名稱，或按「載入模型清單」挑選',
      keyHint: '若為本機服務或免驗證端點，API Key 可留空',
      keyOptional: true, quickChip: true,
      note: '服務網址填到 /v1 為止，例如 http://localhost:11434/v1（Ollama）、https://dashscope.aliyuncs.com/compatible-mode/v1（通義大陸版）；本機服務須允許瀏覽器跨來源連線' },
  ].map((p) => Object.freeze({ shortLabel: '', defaultModel: '', modelHint: '', keyHint: '', consoleUrl: '', note: '', keyOptional: false, supportsVision: true, quickChip: false, ...p }));

  const ANTHROPIC_VERSION = '2026-10-21';
  /** 支援伺服器端備援的 Claude 模型：安全分類器拒答時改由 Anthropic 建議的模型回答（Haiku 不支援） */
  const ANTHROPIC_FALLBACK = new Set(['claude-fable-5-2', 'claude-fable-5-1', 'claude-opus-5-5', 'claude-opus-5', 'claude-sonnet-5-5']);

  const byId = (id) => PROVIDERS.find((p) => p.id === id) || PROVIDERS[0];

  /** 使用者設定 → { provider, apiKey, model, baseUrl }，並補上解析後的模型與網址 */
  function settings(s) {
    const provider = typeof s.provider === 'string' ? byId(s.provider) : (s.provider || PROVIDERS[0]);
    const out = { provider, apiKey: String(s.apiKey || ''), model: String(s.model || ''), baseUrl: String(s.baseUrl || '') };
    let m = out.model.trim();
    if (provider.format === 'gemini' && m.startsWith('models/')) m = m.slice('models/'.length);
    out.resolvedModel = m || provider.defaultModel;
    const u = (provider.baseUrl || out.baseUrl).trim();
    out.resolvedBaseUrl = u.endsWith('/') ? u.slice(0, -1) : u;
    return out;
  }

  /** 送出前檢查；回傳 null＝可以送 */
  function problem(raw) {
    const s = settings(raw);
    if (!s.apiKey.trim() && !s.provider.keyOptional) return '請先填寫 ' + s.provider.label + ' 的 API Key';
    if (!s.resolvedBaseUrl) return '請先填寫服務網址（例如 http://localhost:11434/v1）';
    if (!/^https?:\/\//.test(s.resolvedBaseUrl)) return '服務網址須以 http:// 或 https:// 開頭';
    if (!s.resolvedModel) return '請先填寫模型名稱，或按「載入模型清單」挑選';
    return null;
  }

  /**
   * PWA 的連線白名單（index.html CSP connect-src，csp_test.mjs 逐字核對）：內建服務網址＋說明裡建議改填的區域網址。
   * App 版不受此限；PWA 的「自訂」網址若不在名單內，瀏覽器會直接擋下連線。
   */
  const CONNECT_HOSTS = Object.freeze([
    ...new Set([
      ...PROVIDERS.map((p) => p.baseUrl).filter((u) => /^https:\/\//.test(u)).map((u) => new URL(u).origin),
      'https://dashscope.aliyuncs.com', 'https://api.moonshot.cn', 'https://api.z.ai',
    ]),
  ]);
  const LOCAL_ORIGIN = /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/;

  /** 這個網址 PWA 能不能連（本機 localhost／127.0.0.1 任何連接埠都可以） */
  function connectAllowed(url) {
    let origin;
    try { origin = new URL(String(url || '')).origin; } catch (_) { return false; }
    return LOCAL_ORIGIN.test(origin) || CONNECT_HOSTS.includes(origin);
  }

  /** PWA 送出前檢查：problem() 再加上連線白名單 */
  function browserProblem(raw) {
    const base = problem(raw);
    if (base) return base;
    const u = settings(raw).resolvedBaseUrl;
    if (connectAllowed(u)) return null;
    return '網頁版基於安全設定只允許連到內建的 AI 服務與本機（localhost）；' + new URL(u).host +
      ' 不在名單內，瀏覽器會擋下。請改用 App 版，或把這個網域加進 mobile/index.html 的 connect-src 與 ai_providers.js 的 CONNECT_HOSTS';
  }

  /**
   * 組出對話請求。messages：[{ role: 'user'|'model', text, images: [{ mimeType, data(base64) }] }]
   * opts：{ temperature, maxTokens, json（只輸出 JSON）, browser（預設 true：PWA 從瀏覽器直連需要的標頭） }
   */
  function chatRequest(raw, messages, opts) {
    const o = Object.assign({ temperature: 0.7, maxTokens: 8192, json: false, browser: true }, opts || {});
    const s = settings(raw), base = s.resolvedBaseUrl, model = s.resolvedModel, key = s.apiKey.trim();
    const imgs = (m) => (Array.isArray(m.images) ? m.images : []);
    if (s.provider.format === 'gemini') {
      const contents = messages.map((m) => ({
        // 只有一則時沿用舊版請求格式（不帶 role）
        ...(messages.length > 1 ? { role: m.role === 'model' ? 'model' : 'user' } : {}),
        parts: [...imgs(m).map((i) => ({ inline_data: { mime_type: i.mimeType, data: i.data } })), { text: String(m.text || '') }],
      }));
      const generationConfig = { temperature: o.temperature, maxOutputTokens: o.maxTokens };
      if (o.json) generationConfig.responseMimeType = 'application/json';
      return { method: 'POST', url: base + '/models/' + encodeURIComponent(model) + ':generateContent',
        headers: { 'Content-Type': 'application/json; charset=utf-8', 'x-goog-api-key': key },
        body: JSON.stringify({ contents, generationConfig }) };
    }
    if (s.provider.format === 'anthropic') {
      // 新版 API 不收 temperature；思考由模型自行調整（adaptive，不另設定）
      const fallback = ANTHROPIC_FALLBACK.has(model);
      const headers = { 'Content-Type': 'application/json; charset=utf-8', 'x-api-key': key, 'anthropic-version': ANTHROPIC_VERSION };
      if (fallback) headers['anthropic-beta'] = 'server-side-fallback-2026-07-01';
      if (o.browser) headers['anthropic-dangerous-direct-browser-access'] = 'true';
      const body = { model, max_tokens: Math.max(16000, o.maxTokens) };
      if (fallback) body.fallbacks = 'default';
      body.messages = messages.map((m) => ({
        role: m.role === 'model' ? 'assistant' : 'user',
        content: [...imgs(m).map((i) => ({ type: 'image', source: { type: 'base64', media_type: i.mimeType, data: i.data } })),
          { type: 'text', text: String(m.text || '') }],
      }));
      return { method: 'POST', url: base + '/messages', headers, body: JSON.stringify(body) };
    }
    // OpenAI 相容：不送 temperature／max_tokens（部分推理模型只接受預設值，交給各家預設最穩）
    const headers = { 'Content-Type': 'application/json; charset=utf-8' };
    if (key) headers.Authorization = 'Bearer ' + key;
    const body = {
      model,
      messages: messages.map((m) => ({
        role: m.role === 'model' ? 'assistant' : 'user',
        content: imgs(m).length
          ? [...imgs(m).map((i) => ({ type: 'image_url', image_url: { url: 'data:' + i.mimeType + ';base64,' + i.data } })),
            { type: 'text', text: String(m.text || '') }]
          : String(m.text || ''),
      })),
    };
    if (o.json) body.response_format = { type: 'json_object' };
    return { method: 'POST', url: base + '/chat/completions', headers, body: JSON.stringify(body) };
  }

  /** API 錯誤回應取出 error.message（三種格式都是這個位置），取不到回原文 */
  function extractApiError(body) {
    try {
      const j = JSON.parse(body);
      if (j && typeof j === 'object' && j.error && typeof j.error === 'object' && typeof j.error.message === 'string') return j.error.message;
      if (j && typeof j.error === 'string') return j.error;
    } catch (e) { /* 非 JSON */ }
    const b = String(body);
    return b.length > 500 ? b.slice(0, 500) + '…' : b;
  }

  /** Gemini 回應：合併非思考段落；截斷、無回答、被安全過濾時給說明 */
  function geminiText(json) {
    const cands = json && json.candidates;
    if (Array.isArray(cands) && cands.length) {
      const cand = cands[0] || {};
      const parts = (cand.content && cand.content.parts) || [];
      const text = parts.filter((p) => p && typeof p.text === 'string' && p.thought !== true).map((p) => p.text).join('');
      if (text) return cand.finishReason === 'MAX_TOKENS' ? text + '\n\n（回答過長，已被截斷）' : text;
      if (cand.finishReason != null) return '未能取得有效回答（結束原因：' + cand.finishReason + '），請換個問法再試。';
    }
    const block = json && json.promptFeedback && json.promptFeedback.blockReason;
    if (block != null) return '提問被 Gemini 安全過濾擋下（' + block + '），請換個問法再試。';
    return '未能取得有效回答，請稍後重試。';
  }

  /** 解析對話回應 → { text, error } */
  function parseChat(raw, status, body) {
    const s = settings(raw), model = s.resolvedModel, label = s.provider.label;
    if (status !== 200) {
      const hint = status === 404
        ? '\n\n模型「' + model + '」不存在或已退役，請改填其他模型名稱' + (s.provider.defaultModel ? '（留空則用預設 ' + s.provider.defaultModel + '）' : '') + '，或按「載入模型清單」挑選。'
        : status === 401 || status === 403 ? '\n\n金鑰無效或沒有權限，請確認填的是 ' + label + ' 的 API Key。'
          : status === 429 ? '\n\n超過使用額度或請求太頻繁，請稍後再試或到 ' + label + ' 檢查額度。' : '';
      return { text: 'API 呼叫失敗（狀態碼 ' + status + '，' + label + '／' + model + '）：' + extractApiError(body) + hint, error: true };
    }
    let j;
    try { j = JSON.parse(body); } catch (e) { return { text: 'API 回應不是有效的 JSON（' + label + '）', error: true }; }
    if (!j || typeof j !== 'object') return { text: 'API 回應不是有效的 JSON（' + label + '）', error: true };
    if (s.provider.format === 'gemini') return { text: geminiText(j), error: false };
    if (s.provider.format === 'anthropic') {
      // 先看 stop_reason：拒答時 content 可能是空的
      const stop = j.stop_reason;
      const text = (Array.isArray(j.content) ? j.content : []).filter((b) => b && b.type === 'text' && typeof b.text === 'string').map((b) => b.text).join('');
      if (stop === 'refusal') {
        const cat = j.stop_details && j.stop_details.category;
        return { text: 'Claude 拒絕回答這個問題' + (cat == null ? '' : '（類別：' + cat + '）') + '，請換個問法再試。', error: false };
      }
      if (!text) return { text: '未能取得有效回答（結束原因：' + (stop || '未知') + '），請換個問法再試。', error: false };
      return { text: stop === 'max_tokens' ? text + '\n\n（回答過長，已被截斷）' : text, error: false };
    }
    const c = Array.isArray(j.choices) && j.choices[0];
    if (!c) return { text: '未能取得有效回答，請稍後重試。', error: false };
    const msg = c.message || {};
    const text = typeof msg.content === 'string' ? msg.content
      : Array.isArray(msg.content) ? msg.content.filter((p) => p && typeof p.text === 'string').map((p) => p.text).join('') : '';
    if (!text) {
      if (typeof msg.refusal === 'string' && msg.refusal) return { text: '模型拒絕回答：' + msg.refusal, error: false };
      return { text: '未能取得有效回答（結束原因：' + (c.finish_reason || '未知') + '），請換個問法再試。', error: false };
    }
    return { text: c.finish_reason === 'length' ? text + '\n\n（回答過長，已被截斷）' : text, error: false };
  }

  /** 「載入模型清單」的請求 */
  function modelsRequest(raw, opts) {
    const browser = !opts || opts.browser !== false;
    const s = settings(raw), base = s.resolvedBaseUrl, key = s.apiKey.trim();
    if (s.provider.format === 'gemini') return { method: 'GET', url: base + '/models?pageSize=1000', headers: { 'x-goog-api-key': key } };
    if (s.provider.format === 'anthropic') {
      const headers = { 'x-api-key': key, 'anthropic-version': ANTHROPIC_VERSION };
      if (browser) headers['anthropic-dangerous-direct-browser-access'] = 'true';
      return { method: 'GET', url: base + '/models?limit=1000', headers };
    }
    return { method: 'GET', url: base + '/models', headers: key ? { Authorization: 'Bearer ' + key } : {} };
  }

  /** 模型清單（依名稱排序）；Gemini 只列能對話的模型 */
  function parseModels(raw, body) {
    const s = settings(raw);
    const j = JSON.parse(body);
    if (!j || typeof j !== 'object') return [];
    const out = [];
    if (s.provider.format === 'gemini') {
      (Array.isArray(j.models) ? j.models : []).forEach((m) => {
        if (!m || typeof m.name !== 'string') return;
        if (Array.isArray(m.supportedGenerationMethods) && !m.supportedGenerationMethods.includes('generateContent')) return;
        out.push(m.name.replace(/^models\//, ''));
      });
    } else {
      (Array.isArray(j.data) ? j.data : []).forEach((m) => { if (m && typeof m.id === 'string') out.push(m.id); });
    }
    return out.sort();
  }

  /** 送出請求 → { status, body }；opts：{ fetch, signal, timeoutMs, maxBytes }。逾時、取消、超過大小時丟出錯誤 */
  async function send(req, opts) {
    const o = opts || {};
    const controller = new AbortController();
    let rejectAbort;
    const aborted = new Promise((_, reject) => { rejectAbort = reject; });
    aborted.catch(() => {});
    const cancel = () => { controller.abort(); rejectAbort(new Error('已取消連線')); };
    const timer = setTimeout(() => { controller.abort(); rejectAbort(new Error('連線逾時，請稍後重試')); }, o.timeoutMs || 90000);
    if (o.signal) { if (o.signal.aborted) cancel(); else o.signal.addEventListener('abort', cancel, { once: true }); }
    const fetchFn = o.fetch || root.fetch;
    try {
      const init = { method: req.method, signal: controller.signal, headers: req.headers };
      if (req.body != null) init.body = req.body;
      const resp = await Promise.race([aborted, fetchFn(req.url, init)]);
      const body = await Promise.race([aborted, (async () => {
        const max = o.maxBytes || 4 * 1024 * 1024;
        if (resp.headers && Number(resp.headers.get('Content-Length')) > max) throw new Error('回應超過允許大小');
        if (!resp.body || !resp.body.getReader) {
          const text = await resp.text();
          if (new TextEncoder().encode(text).length > max) throw new Error('回應超過允許大小');
          return text;
        }
        const reader = resp.body.getReader(), decoder = new TextDecoder();
        let size = 0, text = '';
        try {
          while (true) {
            const chunk = await reader.read();
            if (chunk.done) break;
            size += chunk.value.byteLength;
            if (size > max) throw new Error('回應超過允許大小');
            text += decoder.decode(chunk.value, { stream: true });
          }
          return text + decoder.decode();
        } finally { reader.cancel().catch(() => {}); }
      })()]);
      return { status: resp.status, body };
    } finally {
      clearTimeout(timer);
      if (o.signal) o.signal.removeEventListener('abort', cancel);
      controller.abort();
    }
  }

  /** 送出對話 → { text, error }；連線例外也轉成錯誤回覆，畫面不必另外接例外 */
  async function chat(raw, messages, opts) {
    const o = opts || {};
    const p = problem(raw);
    if (p) return { text: p, error: true };
    try {
      const r = await send(chatRequest(raw, messages, o), o);
      return parseChat(raw, r.status, r.body);
    } catch (e) {
      return { text: '請求發生例外：' + (e && e.message ? e.message : e), error: true };
    }
  }

  async function listModels(raw, opts) {
    const s = settings(raw);
    if (!s.apiKey.trim() && !s.provider.keyOptional) throw new Error('請先填寫 ' + s.provider.label + ' 的 API Key');
    if (!s.resolvedBaseUrl) throw new Error('請先填寫服務網址');
    const r = await send(modelsRequest(raw), Object.assign({ timeoutMs: 30000 }, opts || {}));
    if (r.status !== 200) throw new Error('無法取得模型清單（狀態碼 ' + r.status + '）：' + extractApiError(r.body));
    return parseModels(raw, r.body);
  }

  const api = { PROVIDERS, ANTHROPIC_VERSION, CONNECT_HOSTS, byId, settings, problem, browserProblem, connectAllowed, chatRequest, extractApiError, geminiText, parseChat,
    modelsRequest, parseModels, send, chat, listModels };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiAiProviders = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
