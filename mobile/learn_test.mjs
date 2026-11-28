// 學習功能：AI 本地論斷與提問、Gemini 回應解析、教材全文搜尋，與 Flutter 版對跑
// （app/fixtures/learn.json 由 flutter_app/tool/export_learn.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
global.window = globalThis;
const Z = require('./ziwei.js');
require('./kb.js');
require('./teachers.js');
require('./patterns.js');
require('./lectures.js');
const P = require('./prefs.js');
const L = require('./learn.js');
const ai = L.make({ Z, pn: P.pn, palaceText: P.palaceText });
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/learn.json', import.meta.url), 'utf8'));

const fails = [];
let n = 0;
const eq = (got, want, tag) => { n++; if (JSON.stringify(got) !== JSON.stringify(want)) fails.push(tag + '：' + JSON.stringify(got).slice(0, 300) + ' ≠ ' + JSON.stringify(want).slice(0, 300)); };

for (const c of DATA.ai) {
  P.applyNaming(c.naming);
  const [y, m, d, h, mi, g] = c.input;
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g);
  const tag = c.input.join(' ') + ' ' + c.naming.palaceCareer;
  eq(ai.localReadings(chart), c.readings, '本地論斷 ' + tag);
  eq(ai.buildPrompt(chart, '我適合創業嗎？官祿宮怎麼看'), c.prompt, '提問 ' + tag);
}
P.applyNaming({});
DATA.responses.forEach((r, i) => eq(L.responseText(r.json), r.text, '回應解析 ' + i));
Object.entries(DATA.models).forEach(([k, v]) => eq(L.normalizeModel(k === 'null' ? null : k), v, '模型 ' + k));
Object.entries(DATA.errors).forEach(([k, v]) => eq(L.extractApiError(k), v, '錯誤 ' + k));

const index = L.searchIndexFrom(window.KB, window.TEACHERS, window.PATTERNS, window.LECTURES);
const kinds = {};
index.forEach((e) => e.kinds.forEach((k) => { kinds[k] = (kinds[k] || 0) + 1; }));
eq({ total: index.length, kinds }, DATA.index, '索引筆數（PWA 教材與 App 相同）');
for (const s of DATA.search) {
  const hits = index.filter((e) => L.matches(e, s.query));
  eq(hits.length, s.count, '搜尋 ' + s.query + ' 筆數');
  const byKind = {};
  ['課程', '星曜', '格局', '逐字稿'].forEach((k) => { byKind[k] = hits.filter((e) => e.kinds.includes(k)).length; });
  eq(byKind, s.byKind, '搜尋 ' + s.query + ' 分類');
  eq(hits.slice(0, 15).map((e) => [e.title, e.source, [...e.kinds].sort(), e.video == null ? null : e.video, e.time == null ? null : e.time]), s.first, '搜尋 ' + s.query + ' 前 15 筆');
}

// askGemini：用假的 fetch 檢查網址、header、錯誤處理
{
  const chart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
  let seen;
  const ok = await ai.askGemini({ chart, prompt: '問', apiKey: 'K', model: ' models/gemini-2.5-flash ',
    fetch: async (url, init) => { seen = [url, init.headers['x-goog-api-key'], JSON.parse(init.body).generationConfig.maxOutputTokens];
      return { status: 200, text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text: '好' }] } }] }) }; } });
  eq([ok, seen], ['好', ['https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent', 'K', 8192]], 'askGemini 成功');
  const bad = await ai.askGemini({ chart, prompt: '問', apiKey: 'K', model: '', fetch: async () => ({ status: 404, text: async () => '{"error":{"message":"gone"}}' }) });
  eq(bad.startsWith('API 呼叫失敗（狀態碼 404，Google Gemini／gemini-flash-latest）：gone') && bad.includes('不存在或已退役'), true, 'askGemini 404');
  const boom = await ai.askGemini({ chart, prompt: '問', apiKey: 'K', fetch: async () => { throw new Error('offline'); } });
  eq(boom, '請求發生例外：offline', 'askGemini 例外');

  // extraDoc 與多輪 history（含使用者追問與前文脈絡）
  const pExtra = ai.buildPrompt(chart, '重點問題', null, undefined, '【來因宮與飛星結構】測試筆記');
  eq(pExtra.includes('【來因宮與飛星結構】測試筆記') && pExtra.includes('【紫微斗數命盤】'), true, 'buildPrompt 應納入 extraDoc');
  const fPrompt = ai.buildFollowUpPrompt('那明年呢？', null);
  eq(fPrompt.includes('【使用者追問】') && !fPrompt.includes('【紫微斗數命盤】'), true, 'buildFollowUpPrompt 只帶追問與上下文');
  let multiBody;
  const followAns = await ai.askGemini({
    chart,
    prompt: '那明年呢？',
    apiKey: 'K',
    history: [
      { role: 'user', text: pExtra },
      { role: 'model', text: '第一輪回覆' },
    ],
    fetch: async (_url, init) => {
      multiBody = JSON.parse(init.body);
      return { status: 200, text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text: '第二輪延續回覆' }] } }] }) };
    },
  });
  eq([followAns, multiBody.contents.length, multiBody.contents[0].role, multiBody.contents[1].role, multiBody.contents[2].parts[0].text.includes('【使用者追問】')],
    ['第二輪延續回覆', 3, 'user', 'model', true], 'askGemini 多輪 history 應送出 3 段對話');
}

if (fails.length) {
  console.log('FAIL 學習功能 ' + fails.length + ' 項不一致');
  fails.slice(0, 10).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS AI 助教／全文搜尋 ' + n + ' 項與 Flutter 版一致（索引 ' + index.length + ' 筆）');
