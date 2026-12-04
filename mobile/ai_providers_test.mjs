// mobile/ai_providers_test.mjs - 多家 AI 服務（與 flutter_app/test/ai_providers_test.dart 對應）
import { createRequire } from 'node:module';
import fs from 'node:fs';
const require = createRequire(import.meta.url);
const AP = require('./ai_providers.js');

let fails = 0;
function assert(cond, msg) { if (!cond) { console.error('FAIL:', msg); fails++; } }
const eq = (a, b, msg) => assert(JSON.stringify(a) === JSON.stringify(b), msg + '：' + JSON.stringify(a) + ' ≠ ' + JSON.stringify(b));
const s = (provider, o) => ({ provider, apiKey: 'KEY', model: '', baseUrl: '', ...(o || {}) });
const img = { mimeType: 'image/png', data: 'iVBORw0KGgo=' };

console.log('--- 測試多家 AI 服務 (ZiweiAiProviders) ---');

// 服務清單與 Dart 版逐項一致（id、名稱、簡稱、格式、網址、預設模型、控制台網址、可免金鑰、看圖、快捷晶片）
{
  eq(AP.PROVIDERS.map((p) => p.id), [
    'gemini', 'openai', 'anthropic', 'openrouter', 'xai', 'deepseek', 'perplexity', 'mistral', 'groq',
    'together', 'fireworks', 'cerebras', 'cohere', 'qwen', 'moonshot', 'zhipu', 'siliconflow',
    'ollama', 'lmstudio', 'custom',
  ], '服務清單（20 家）');
  eq(AP.byId('不存在').id, 'gemini', '未知服務回 Gemini');
  const dart = fs.readFileSync(new URL('../flutter_app/lib/ai_providers.dart', import.meta.url), 'utf8');
  const block = dart.slice(dart.indexOf('const aiProviders'), dart.indexOf('];', dart.indexOf('const aiProviders')));
  const entries = block.split('AiProvider(').slice(1).map((e) => {
    const f = (name) => { const m = new RegExp(name + ":\\s*'([^']*)'").exec(e); return m ? m[1] : ''; };
    return { id: f('id'), label: f('label'), shortLabel: f('shortLabel'), format: /format:\s*AiFormat\.(\w+)/.exec(e)[1],
      baseUrl: f('baseUrl'), defaultModel: f('defaultModel'), consoleUrl: f('consoleUrl'),
      keyOptional: /keyOptional:\s*true/.test(e), supportsVision: !/supportsVision:\s*false/.test(e),
      quickChip: /quickChip:\s*true/.test(e) };
  });
  eq(AP.PROVIDERS.map((p) => ({
    id: p.id, label: p.label, shortLabel: p.shortLabel, format: p.format, baseUrl: p.baseUrl,
    defaultModel: p.defaultModel, consoleUrl: p.consoleUrl, keyOptional: p.keyOptional,
    supportsVision: p.supportsVision, quickChip: p.quickChip,
  })), entries, 'App 與 PWA 的服務清單應相同');
  eq(AP.ANTHROPIC_VERSION, /anthropicVersion = '([^']+)'/.exec(dart)[1], 'App 與 PWA 的 anthropic-version 應相同');
}

// Gemini：請求格式與舊版相同（單則不帶 role），圖片 inline_data、JSON 模式
{
  const r = AP.chatRequest(s('gemini', { model: 'models/gemini-x' }), [{ role: 'user', text: '問題' }]);
  eq(r.url, 'https://generativelanguage.googleapis.com/v1beta/models/gemini-x:generateContent', 'Gemini 網址');
  eq(r.headers['x-goog-api-key'], 'KEY', 'Gemini 金鑰標頭');
  eq(JSON.parse(r.body), { contents: [{ parts: [{ text: '問題' }] }], generationConfig: { temperature: 0.7, maxOutputTokens: 8192 } }, 'Gemini 單則請求');
  const multi = JSON.parse(AP.chatRequest(s('gemini'), [{ role: 'user', text: '一' }, { role: 'model', text: '二' }, { role: 'user', text: '看圖', images: [img] }], { json: true }).body);
  eq(multi.contents.map((c) => c.role), ['user', 'model', 'user'], 'Gemini 多輪角色');
  eq(multi.contents[2].parts[0], { inline_data: { mime_type: 'image/png', data: 'iVBORw0KGgo=' } }, 'Gemini 圖片');
  eq(multi.generationConfig.responseMimeType, 'application/json', 'Gemini JSON 模式');
}

// Claude：原生 Messages API、瀏覽器直連標頭、伺服器端備援、不送 temperature
{
  const r = AP.chatRequest(s('anthropic'), [{ role: 'user', text: '一' }, { role: 'model', text: '二' }, { role: 'user', text: '看圖', images: [img] }]);
  eq(r.url, 'https://api.anthropic.com/v1/messages', 'Claude 網址');
  eq([r.headers['x-api-key'], r.headers['anthropic-version'], r.headers['anthropic-beta'], r.headers['anthropic-dangerous-direct-browser-access']],
    ['KEY', AP.ANTHROPIC_VERSION, 'server-side-fallback-2026-07-01', 'true'], 'Claude 標頭');
  const body = JSON.parse(r.body);
  eq([body.model, body.fallbacks, 'temperature' in body, body.max_tokens >= 16000], ['claude-opus-5-5', 'default', false, true], 'Claude 本文');
  eq(body.messages.map((m) => m.role), ['user', 'assistant', 'user'], 'Claude 角色');
  eq(body.messages[2].content[0], { type: 'image', source: { type: 'base64', media_type: 'image/png', data: 'iVBORw0KGgo=' } }, 'Claude 圖片');
  const haiku = AP.chatRequest(s('anthropic', { model: 'claude-haiku-5-5' }), [{ role: 'user', text: 'x' }]);
  eq(['anthropic-beta' in haiku.headers, 'fallbacks' in JSON.parse(haiku.body)], [false, false], 'Haiku 沒有伺服器端備援');
  eq('anthropic-dangerous-direct-browser-access' in AP.chatRequest(s('anthropic'), [], { browser: false }).headers, false, 'browser:false 不帶瀏覽器標頭');
}

// OpenAI 相容：Bearer、assistant、data URL 圖片、不送 temperature／max_tokens
{
  const r = AP.chatRequest(s('openai', { model: 'gpt-x' }), [{ role: 'user', text: '一' }, { role: 'model', text: '二' }, { role: 'user', text: '看圖', images: [img] }], { json: true });
  eq(r.url, 'https://api.openai.com/v1/chat/completions', 'OpenAI 網址');
  eq(r.headers.Authorization, 'Bearer KEY', 'OpenAI 認證');
  const body = JSON.parse(r.body);
  eq(Object.keys(body).sort(), ['messages', 'model', 'response_format'], 'OpenAI 只送必要欄位');
  eq(body.messages[0], { role: 'user', content: '一' }, 'OpenAI 純文字訊息');
  eq(body.messages[1].role, 'assistant', 'OpenAI 角色');
  eq(body.messages[2].content[0], { type: 'image_url', image_url: { url: 'data:image/png;base64,iVBORw0KGgo=' } }, 'OpenAI 圖片');
  eq(AP.chatRequest(s('groq', { model: 'm' }), []).url, 'https://api.groq.com/openai/v1/chat/completions', 'Groq 網址');
  eq(AP.chatRequest(s('deepseek'), []).url, 'https://api.deepseek.com/chat/completions', 'DeepSeek 網址');
  eq(AP.chatRequest(s('perplexity'), []).url, 'https://api.perplexity.ai/chat/completions', 'Perplexity 網址');
  eq(AP.chatRequest(s('qwen'), []).url, 'https://dashscope-intl.aliyuncs.com/compatible-mode/v1/chat/completions', 'Qwen 網址');
  eq(AP.chatRequest(s('moonshot', { model: 'm' }), []).url, 'https://api.moonshot.ai/v1/chat/completions', 'Moonshot 網址');
  eq(AP.chatRequest(s('zhipu'), []).url, 'https://open.bigmodel.cn/api/paas/v4/chat/completions', '智譜 網址');
  const ollama = AP.chatRequest(s('ollama', { apiKey: '', model: 'qwen2.5' }), []);
  eq([ollama.url, 'Authorization' in ollama.headers], ['http://localhost:11434/v1/chat/completions', false], 'Ollama 免金鑰');
  const lms = AP.chatRequest(s('lmstudio', { apiKey: '', model: 'm' }), []);
  eq([lms.url, 'Authorization' in lms.headers], ['http://localhost:1234/v1/chat/completions', false], 'LM Studio 免金鑰');
  const local = AP.chatRequest(s('custom', { apiKey: '', model: 'llama3', baseUrl: 'http://localhost:11434/v1/' }), []);
  eq([local.url, 'Authorization' in local.headers], ['http://localhost:11434/v1/chat/completions', false], '自訂本機服務');
}

// 送出前檢查
assert(AP.problem(s('anthropic', { apiKey: '' })).includes('API Key'), '缺金鑰');
assert(AP.problem(s('openai')).includes('模型'), 'OpenAI 沒有預設模型');
eq(AP.problem(s('openai', { model: 'gpt-x' })), null, 'OpenAI 填了模型可送');
assert(AP.problem(s('custom', { apiKey: '', model: 'm' })).includes('服務網址'), '自訂缺網址');
assert(AP.problem(s('custom', { apiKey: '', model: 'm', baseUrl: 'localhost:11434' })).includes('http'), '自訂網址格式');
eq(AP.settings(s('openrouter')).resolvedModel, 'openrouter/auto', 'OpenRouter 預設');

// 解析回應
eq(AP.parseChat(s('gemini'), 200, JSON.stringify({ candidates: [{ content: { parts: [{ text: '想', thought: true }, { text: '答' }] }, finishReason: 'MAX_TOKENS' }] })).text,
  '答\n\n（回答過長，已被截斷）', 'Gemini 截斷');
eq(AP.parseChat(s('anthropic'), 200, JSON.stringify({ content: [{ type: 'thinking', thinking: '' }, { type: 'text', text: '甲' }, { type: 'text', text: '乙' }], stop_reason: 'end_turn' })).text,
  '甲乙', 'Claude 合併文字');
{
  const refused = AP.parseChat(s('anthropic'), 200, JSON.stringify({ content: [], stop_reason: 'refusal', stop_details: { type: 'refusal', category: 'cyber' } }));
  assert(refused.text.includes('拒絕') && refused.text.includes('cyber'), 'Claude 拒答');
}
eq(AP.parseChat(s('openai', { model: 'm' }), 200, JSON.stringify({ choices: [{ message: { content: '好' }, finish_reason: 'length' }] })).text,
  '好\n\n（回答過長，已被截斷）', 'OpenAI 截斷');
{
  const err = AP.parseChat(s('anthropic'), 401, JSON.stringify({ type: 'error', error: { type: 'authentication_error', message: 'invalid x-api-key' } }));
  assert(err.error && err.text.startsWith('API 呼叫失敗（狀態碼 401，Anthropic Claude／claude-opus-5-5）：invalid x-api-key') && err.text.includes('金鑰無效'), 'Claude 401：' + err.text);
}
assert(AP.parseChat(s('openai', { model: 'gone' }), 404, '{"error":{"message":"no model"}}').text.includes('載入模型清單'), '404 提示');
assert(AP.parseChat(s('gemini'), 200, '<html>').error, '非 JSON 回應');

// 模型清單
eq(AP.parseModels(s('gemini'), JSON.stringify({ models: [
  { name: 'models/gemini-b', supportedGenerationMethods: ['generateContent'] },
  { name: 'models/embed', supportedGenerationMethods: ['embedContent'] },
  { name: 'models/gemini-a', supportedGenerationMethods: ['generateContent', 'countTokens'] }] })), ['gemini-a', 'gemini-b'], 'Gemini 模型清單');
eq(AP.parseModels(s('openai'), '{"data":[{"id":"z"},{"id":"a"}]}'), ['a', 'z'], 'OpenAI 模型清單');
{
  const req = AP.modelsRequest(s('anthropic'));
  eq([req.method, req.url, req.headers['anthropic-dangerous-direct-browser-access']], ['GET', 'https://api.anthropic.com/v1/models?limit=1000', 'true'], 'Claude 模型清單請求');
}

// 整條流程：chat() 送到正確網址；連線例外轉成錯誤回覆
{
  let seen;
  const fetch = async (url, init) => { seen = [url, init.method, init.headers['x-api-key']]; return { status: 200, text: async () => JSON.stringify({ content: [{ type: 'text', text: 'ok' }], stop_reason: 'end_turn' }) }; };
  const r = await AP.chat(s('anthropic'), [{ role: 'user', text: 'q' }], { fetch });
  eq([r, seen], [{ text: 'ok', error: false }, ['https://api.anthropic.com/v1/messages', 'POST', 'KEY']], 'chat 成功');
  const boom = await AP.chat(s('openai', { model: 'm' }), [{ role: 'user', text: 'q' }], { fetch: async () => { throw new Error('offline'); } });
  eq(boom, { text: '請求發生例外：offline', error: true }, 'chat 例外');
  const noKey = await AP.chat(s('anthropic', { apiKey: '' }), [{ role: 'user', text: 'q' }], { fetch });
  assert(noKey.error && noKey.text.includes('API Key'), 'chat 缺金鑰不送出');
  const models = await AP.listModels(s('openai'), { fetch: async (url, init) => { seen = [url, init.method, 'body' in init]; return { status: 200, text: async () => '{"data":[{"id":"b"},{"id":"a"}]}' }; } });
  eq([models, seen], [['a', 'b'], ['https://api.openai.com/v1/models', 'GET', false]], 'listModels（GET 不帶 body）');
}

// learn.js：askAi 走目前服務；askGemini 仍可用
{
  const Z = require('./ziwei.js');
  const L = require('./learn.js');
  const P = require('./prefs.js');
  const ai = L.make({ Z, pn: P.pn, palaceText: P.palaceText });
  const chart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
  let body;
  const r = await ai.askAi({ settings: s('openai', { model: 'gpt-x' }), chart, prompt: '我適合創業嗎？',
    history: [{ role: 'user', text: '前問' }, { role: 'model', text: '前答' }],
    fetch: async (url, init) => { body = JSON.parse(init.body); return { status: 200, text: async () => JSON.stringify({ choices: [{ message: { content: '回答' } }] }) }; } });
  eq(r, { text: '回答', error: false }, 'askAi 回覆');
  eq(body.messages.map((m) => m.role), ['user', 'assistant', 'user'], 'askAi 多輪角色');
  assert(body.messages[2].content.includes('【使用者追問】'), 'askAi 追問用追問提示');
}

if (fails) { console.error(`\n${fails} 項失敗`); process.exit(1); }
console.log('PASS: 所有多家 AI 服務測試全部通過（與 App 服務清單一致）');
