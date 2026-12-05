// mobile/csp_test.mjs - index.html 安全政策（CSP）檢查：只允許本站腳本、AI 白名單與 ai_providers.js 一致、
// 頁面與程式碼不再用內嵌 <script> 或 on* 事件屬性（CSP 會擋下）。
import { createRequire } from 'node:module';
import { readFileSync, readdirSync } from 'node:fs';
const require = createRequire(import.meta.url);
const AP = require('./ai_providers.js');
const E = require('./escape.js');

let fails = 0;
const assert = (c, m) => { if (!c) { console.error('FAIL:', m); fails++; } };

const html = readFileSync(new URL('./index.html', import.meta.url), 'utf8');
const m = html.match(/<meta http-equiv="Content-Security-Policy" content="([^"]+)">/);
assert(m, 'index.html 要有 CSP meta');
const dir = {};
for (const part of (m ? m[1] : '').split(';')) {
  const [k, ...v] = part.trim().split(/\s+/);
  if (k) dir[k] = v;
}
assert(JSON.stringify(dir['script-src']) === JSON.stringify(["'self'"]), "script-src 只能是 'self'：" + dir['script-src']);
assert(JSON.stringify(dir['object-src']) === JSON.stringify(["'none'"]), "object-src 'none'");
const want = ["'self'", ...AP.CONNECT_HOSTS, 'http://localhost:*', 'http://127.0.0.1:*'];
assert(JSON.stringify(dir['connect-src']) === JSON.stringify(want), 'connect-src 要和 CONNECT_HOSTS 一致，請重產：' + (dir['connect-src'] || []).join(' '));
for (const p of AP.PROVIDERS) {
  if (p.baseUrl) assert(AP.connectAllowed(p.baseUrl), p.id + ' 內建網址要在白名單');
}
assert(!AP.connectAllowed('https://evil.example/v1'), '白名單以外的網址要擋');
assert(AP.connectAllowed('http://127.0.0.1:8080/v1'), '本機任意埠可連');
assert(!AP.connectAllowed('http://localhost.evil.example/v1'), 'localhost 前綴網域不能混過');
const custom = { provider: 'custom', apiKey: '', model: 'm', baseUrl: 'https://my-llm.example.com/v1' };
assert(AP.problem(custom) === null && /不在名單/.test(AP.browserProblem(custom) || ''), '自訂網址不在白名單時 PWA 要先說明');
assert(AP.browserProblem({ provider: 'custom', apiKey: '', model: 'm', baseUrl: 'https://api.z.ai/api/paas/v4' }) === null, '說明裡建議的區域網址可連');

// 內嵌 script 與 on* 屬性（含 JS 字串組出的 HTML）
assert(!/<script(?![^>]*\bsrc=)[^>]*>/i.test(html), 'index.html 不能有內嵌 <script>');
const files = readdirSync(new URL('.', import.meta.url)).filter((f) => f.endsWith('.js') && f !== 'qrcode.js');
for (const f of files) {
  const src = readFileSync(new URL('./' + f, import.meta.url), 'utf8');
  assert(!/<script>/.test(src), f + ' 不能寫出內嵌 <script>（列印視窗改用 printWhenReady）');
  assert(!/<[a-z][^<>]*\son(click|load|error|change|input|submit)=/i.test(src), f + ' 不能用 on* 事件屬性');
}

// 統一跳脫
assert(E.html(`<a href="x" title='y'>&</a>`) === '&lt;a href=&quot;x&quot; title=&#39;y&#39;&gt;&amp;&lt;/a&gt;', 'html() 跳脫五個字元');
assert(E.html(null) === '' && E.html(undefined) === '' && E.html(0) === '0', 'null／undefined 視為空字串、0 照印');

if (fails) { console.error(fails + ' 項失敗'); process.exit(1); }
console.log('csp ok');
