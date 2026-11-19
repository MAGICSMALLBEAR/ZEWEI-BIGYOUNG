/* 學習功能：AI 助教（本地三師論斷、Gemini 提問與回應解析）、教材全文搜尋
   對應 flutter_app/lib/ai_assistant.dart、search_index.dart；與 app/fixtures/learn.json 對跑。
   瀏覽器：window.ZiweiLearn；node：module.exports（make 需傳入 { Z, pn, palaceText }）。 */
(function (root) {
  'use strict';

  const DEFAULT_MODEL = 'gemini-flash-latest';

  /** 模型名稱：空白回預設，容許貼上 "models/xxx" */
  function normalizeModel(raw) {
    let m = String(raw == null ? '' : raw).trim();
    if (m.startsWith('models/')) m = m.slice('models/'.length);
    return m || DEFAULT_MODEL;
  }

  /** API 錯誤回應取出 error.message，取不到回原文 */
  function extractApiError(body) {
    try {
      const j = JSON.parse(body);
      if (j && typeof j === 'object' && j.error && typeof j.error === 'object' && typeof j.error.message === 'string') return j.error.message;
    } catch (e) { /* 非 JSON */ }
    return body;
  }

  /** Gemini 回應：合併非思考段落；截斷、無回答、被安全過濾時給說明 */
  function responseText(json) {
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

  // ---------------------------------------------------------------- 教材全文搜尋（同 search_index.dart）
  function sourceText(raw) {
    const s = raw.source && typeof raw.source === 'object' ? raw.source : raw;
    if (s.book != null) {
      const page = s.page != null ? s.page : (Array.isArray(s.pages) ? s.pages.join('、') : '');
      return ((s.teacher || raw.teacher || '') + ' ' + s.book + ' p' + page).trim();
    }
    return ((s.teacher || raw.teacher || '') + (s.video == null ? '' : ' 影片 ' + s.video + ' ' + (s.time || ''))).trim();
  }

  function searchIndexFrom(kb, teachers, patterns, lectures) {
    const out = [];
    [kb, teachers].forEach((data) => (data.entries || []).forEach((e) => {
      const name = e.title != null ? e.title : (e.star != null ? e.star : (Array.isArray(e.stars) ? e.stars.join('') : e.id));
      const where = e.palace != null ? e.palace : (e.field != null ? e.field : '');
      const title = (e.teacher || '大耕') + '・' + name + ' ' + where;
      const body = [e.summary, ...(Array.isArray(e.text) ? e.text : []), ...(Array.isArray(e.notes) ? e.notes : []), e.detail]
        .filter((x) => typeof x === 'string' && x).join('\n');
      const citation = e.source && typeof e.source === 'object' ? e.source : e;
      const page = typeof citation.page === 'number' ? citation.page
        : (Array.isArray(citation.pages) ? citation.pages.find((p) => typeof p === 'number') : undefined);
      out.push({
        title, text: body, source: sourceText(e),
        kinds: ['星曜', ...(e.detail != null ? ['逐字稿'] : [])],
        video: citation.video != null ? citation.video : undefined,
        time: citation.time != null ? citation.time : undefined,
        book: citation.book != null ? citation.book : undefined,
        page, raw: e,
      });
    }));
    (patterns.patterns || []).forEach((e) => out.push({ title: String(e.name), text: e.reading + '\n類型：' + e.kind, source: sourceText(e), kinds: ['格局'], raw: e }));
    (lectures.episodes || []).forEach((e) => e.sections.forEach((s) => out.push({
      title: '第 ' + e.lesson + ' 節 ' + e.title + '・' + s.title,
      text: e.summary + '\n' + s.points.join('\n'),
      source: '吳明光 影片 ' + e.video + ' ' + s.time,
      kinds: ['課程'], video: e.video, time: s.time, raw: s,
    })));
    return out;
  }

  /** 所有詞都要出現（空白分隔，不分大小寫） */
  const matches = (item, query) => String(query).trim().toLowerCase().split(/\s+/)
    .every((w) => (item.title + ' ' + item.text + ' ' + item.source).toLowerCase().includes(w));

  /** 結果摘要：第一個詞前 40 字起取 160 字 */
  function snippet(item, query) {
    const text = item.text.toLowerCase();
    const at = String(query).trim().toLowerCase().split(/\s+/)
      .map(token => text.indexOf(token)).find(index => index >= 0) ?? 0;
    const start = at < 40 ? 0 : at - 40;
    const end = Math.min(start + 160, item.text.length);
    return (start ? '…' : '') + item.text.slice(start, end) + (end < item.text.length ? '…' : '');
  }

  function make(deps) {
    const { Z } = deps;
    const pn = deps.pn || ((n) => n);
    const palaceText = deps.palaceText || ((s) => s);
    const MAIN = new Set(Z.MAIN_STARS);
    const mainsOf = (p) => p.stars.filter((s) => MAIN.has(s));
    const byName = (c, n) => c.palaces.find((p) => p.name === n);
    const orBorrow = (s) => s || '借星曜';
    // 整盤文字：瀏覽器用 window.ZiweiChartText（index.html 先載 chart_text.js），node 用 require
    const chartTextOf = () => deps.chartText || root.ZiweiChartText || require('./chart_text.js');

    /** 本地三師論斷（同 AiAssistantEngine.generateLocalReadings） */
    function localReadings(c) {
      const ming = c.palaces[c.mingIndex], shen = c.palaces[c.shenIndex];
      const mains = mainsOf(ming), aux = ming.stars.filter((s) => !MAIN.has(s));
      const mainStr = mains.length ? mains.join('、') : '空宮（借對宮星曜）';
      const auxStr = aux.length ? aux.join('、') : '無煞吉獨守';
      const guanlu = byName(c, '官祿'), caibo = byName(c, '財帛'), fuqi = byName(c, '夫妻'), jie = byName(c, '疾厄');
      let ji = '無';
      for (const p of c.palaces) {
        const hit = Object.entries(p.sihua).find(([, m]) => m === '忌');
        if (hit) { ji = pn(p.name) + '（' + hit[0] + '化忌）'; break; }
      }
      const r = {
        '核心格局': '【命格總體特質】：命宮坐' + Z.ZHI[c.mingIndex] + '宮，主星為' + mainStr + '，輔曜有' + auxStr + '。\n' +
          '身宮在' + Z.ZHI[c.shenIndex] + '（' + pn(shen.name) + '），五行局為' + c.bureau + '。\n' +
          '・大耕老師心法：命宮為一生核心樞紐與價值觀取向，' + (mains.length ? mains[0] + '代表生來帶有的天賦與使命' : '空宮借對宮星曜，代表後天適應環境能力極強，借力使力') + '。\n' +
          '・簡少年觀點：身宮在' + pn(shen.name) + '，代表後半生乃至30歲後行事的落腳點與自我認同重心在於' + pn(shen.name) + '之事。',
        '事業職場': '【職場與事業開展】：官祿宮坐' + Z.ZHI[guanlu.index] + '，主星為' + orBorrow(mainsOf(guanlu).join('、')) + '。\n' +
          '・吳明光判斷式：事業方向看命宮與官祿宮連動，若' + pn('官祿') + '有祿權或吉星拱照，宜爭取核心掌權或開創舞台；若見煞忌，宜走專業技術或冷門門檻行業。\n' +
          '・行動指南：強化自身不可替代之專業技能，勿隨波逐流，凡事按部就班建立 SOP。',
        '感情桃花': '【感情與人際緣分】：夫妻宮坐' + Z.ZHI[fuqi.index] + '，主星為' + orBorrow(mainsOf(fuqi).join('、')) + '。\n' +
          '・簡少年要訣：感情看夫妻宮三方四正與引動。重視雙方精神契合度與日常溝通。\n' +
          '・大耕老師提醒：夫妻宮也是事業的隱藏對宮（' + pn('官祿') + '對照），感情與工作常相互牽動，心定則家和、家和則業興。',
        '財運理財': '【財帛與資產守成】：財帛宮坐' + Z.ZHI[caibo.index] + '，主星為' + orBorrow(mainsOf(caibo).join('、')) + '。\n' +
          '・財富心法：正財看財帛、庫運看田宅。見祿存化祿宜穩健滾雪球，見空劫羊陀宜設定停損機制，嚴防衝動投機。',
        '健康心性': '【健康與身心調養】：疾厄宮坐' + Z.ZHI[jie.index] + '。\n' +
          '・全息身心對照：關注本命與運限化忌牽動之宮位。平常宜養成規律運動習慣，多親近自然釋放壓力。',
        '化忌解厄': '【化忌轉化指南】：本命生年忌落在 ' + ji + '。\n' +
          '・簡少年十天干化忌解方：化忌是靈魂的渴望與空缺，越在乎之處越容易患得患失。只要「先看壞、認清現實盲點」，進而採取「具體行為調整」，化忌之處便能轉化為人生最強大的修煉成就！',
      };
      Object.keys(r).forEach((k) => { r[k] = palaceText(r[k]); });
      return r;
    }

    /** 送給 Gemini 的提問（同 AiAssistantEngine.buildPrompt） */
    function buildPrompt(c, userPrompt, ctx, chartDoc, extraDoc) {
      // ctx＝ai_context.js 的教材上下文；chartDoc＝chart_text.js 的整盤文字；extraDoc＝進階分析／筆記／事件
      const refBlock = ctx ? '\n' + ctx.block + '\n' : '';
      const citeRule = ctx ? '\n每個論點後面用 [T編號] 標註依據的教材條目；最後一行寫「引用：」列出用到的編號（例如「引用：T1、T3」）。' : '';
      const doc = chartDoc != null ? chartDoc : chartTextOf().chartText(c, { footer: false });
      const extra = extraDoc && String(extraDoc).trim() ? '\n' + extraDoc + '\n' : '';
      return palaceText('你是一位精通紫微斗數的資深命理助教，融合了大耕老師、簡少年、吳明光三位老師的推論體系：\n' +
        '1. 大耕老師：注重宮位互涉、格局邏輯、三層運限與易經因果變卦。\n' +
        '2. 簡少年：注重生活問題導向、三段論（定義時間 -> 先看壞再看好 -> 提出可落實的解方）。\n' +
        '3. 吳明光：注重三方四正、三代引動、化忌取象化解。\n\n' +
        doc + '\n' + extra + refBlock + '\n' +
        '【使用者提問】：\n' + userPrompt + '\n\n' +
        '請依上面的命盤回答，說明依據哪一宮、哪些星與四化；給出溫暖、具體、富有智慧且可落實的繁體中文解答。' + citeRule + '\n');
    }

    /** 多輪追問的提問文本 */
    function buildFollowUpPrompt(userPrompt, ctx) {
      const refBlock = ctx ? '\n' + ctx.block + '\n' : '';
      const citeRule = ctx ? '\n每個論點後面用 [T編號] 標註依據的教材條目；最後一行寫「引用：」列出用到的編號（例如「引用：T1、T3」）。' : '';
      return palaceText((refBlock ? refBlock.trimStart() : '') +
        '【使用者追問】：\n' + userPrompt + '\n\n' +
        '請延續上面的命盤與前文對話脈絡回答，說明依據哪一宮、哪些星與四化；給出溫暖、具體、富有智慧且可落實的繁體中文解答。' + citeRule + '\n');
    }

    /** 呼叫 Gemini（瀏覽器 fetch；金鑰放 header；支援多輪 history） */
    async function askGemini(opts) {
      const controller = new AbortController();
      let rejectAbort;
      const aborted = new Promise((_, reject) => { rejectAbort = reject; });
      const cancel = () => { controller.abort(); rejectAbort(new Error('已取消連線')); };
      const timer = setTimeout(() => { controller.abort(); rejectAbort(new Error('連線逾時，請稍後重試')); }, opts.timeoutMs || 90000);
      if (opts.signal) { if (opts.signal.aborted) cancel(); else opts.signal.addEventListener('abort', cancel, { once: true }); }
      const model = normalizeModel(opts.model);
      const fetchFn = opts.fetch || root.fetch;
      const history = Array.isArray(opts.history) ? opts.history : [];
      const text = history.length
        ? buildFollowUpPrompt(opts.prompt, opts.context)
        : buildPrompt(opts.chart, opts.prompt, opts.context, opts.chartDoc, opts.extraDoc);
      const contents = history.length
        ? [...history.map((h) => ({ role: h.role || 'user', parts: [{ text: String(h.text || '') }] })), { role: 'user', parts: [{ text }] }]
        : [{ parts: [{ text }] }];
      try {
        const resp = await Promise.race([aborted, fetchFn('https://generativelanguage.googleapis.com/v1beta/models/' + encodeURIComponent(model) + ':generateContent', {
          method: 'POST',
          signal: controller.signal,
          headers: { 'Content-Type': 'application/json; charset=utf-8', 'x-goog-api-key': opts.apiKey },
          body: JSON.stringify({ contents, generationConfig: { temperature: 0.7, maxOutputTokens: 8192 } }),
        })]);
        const body = await Promise.race([aborted, (async () => {
          const max = opts.maxBytes || 4 * 1024 * 1024;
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
        if (resp.status !== 200) {
          const hint = resp.status === 404 ? '\n\n模型「' + model + '」不存在或已退役，請改填其他模型名稱（留空則用預設 ' + DEFAULT_MODEL + '）。' : '';
          return 'API 呼叫失敗（狀態碼 ' + resp.status + '，模型 ' + model + '）：' + extractApiError(body) + hint;
        }
        return responseText(JSON.parse(body));
      } catch (e) {
        return '請求發生例外：' + (e && e.message ? e.message : e);
      } finally {
        clearTimeout(timer);
        if (opts.signal) opts.signal.removeEventListener('abort', cancel);
        controller.abort();
      }
    }

    return { localReadings, buildPrompt, buildFollowUpPrompt, askGemini };
  }

  const api = { DEFAULT_MODEL, normalizeModel, extractApiError, responseText, sourceText, searchIndexFrom, matches, snippet, make };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else {
    root.ZiweiLearn = api;
    const P = root.ZiweiPrefs;
    root.ZiweiLearn.ai = make({ Z: root.Ziwei, pn: P ? P.pn : null, palaceText: P ? P.palaceText : null });
  }
}(typeof globalThis !== 'undefined' ? globalThis : this));
