// mobile/chart_list.js - 命例清單整批辨識（PWA & Node），與 flutter_app/lib/chart_list_parser.dart、chart_list_ui.dart 同邏輯
// 把其他排盤軟體「命例列表」的截圖（交給 AI 照抄）或文字逐列讀成姓名、性別、國曆生辰，
// 給使用者逐筆確認與分類後，轉成批次匯入的 CSV（寫入、防重複仍交給 chart_import.js）。
// - 生辰預設當國曆、鐘錶時間（不校正真太陽時）；只有明寫「農曆／陰曆」的列才換算。
// - 日期與時間字串沿用 chart_ocr.js 的 parse()。
// 注意：不用正規表示式 lookbehind（iOS 16.4 以前的 Safari 不支援）。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'), require('./chart_ocr.js'), require('./chart_import.js'));
  } else {
    root.ChartListImport = factory(root.Ziwei, root.ChartOcr, root.ZiweiChartImport);
  }
})(typeof self !== 'undefined' ? self : this, function (Z, C, I) {
  'use strict';

  /** 給 AI 的看圖指示：只照抄、不換算。與 Dart chartListAiPrompt 逐字相同（測試比對） */
  const LIST_AI_PROMPT = [
    '你是命例清單截圖的抄寫員。圖片是排盤軟體的命例列表，每一列是一個人。請只照抄圖片上看得到的文字，不要推算、不要換算、不要補上圖上沒有的內容。',
    '只輸出一個 JSON 物件，不要其他文字，格式如下：',
    '{"rows": [{"name": "王小明", "gender": "男", "birth": "1990年7月12日 8:30", "note": "", "unsure": []}], "unreadable": ""}',
    '規則：',
    '1. rows：由上到下每一列一項。表頭、空白列、按鈕與分組標籤不要列。',
    '2. name 照抄姓名；gender 照抄性別（男或女）；birth 照抄生辰欄整格，保留原本的寫法，例如「1933年7月10日 6:0」不要改成「06:00」；note 照抄備註，沒有就給空字串。',
    '3. 生辰欄如果寫了「農曆」「陰曆」「國曆」等字，連同這些字一起照抄。',
    '4. 某一列看不清楚的欄位，把欄位名稱（name、gender、birth）寫進該列的 unsure 陣列，不要猜。',
    '5. 圖片如果不是命例清單，rows 給空陣列，unreadable 說明原因；部分看不清楚也寫進 unreadable。',
  ].join('\n');

  const DEFAULT_CATEGORY = '其他';
  const CSV_TAG = '截圖匯入';
  const GENDERS = { 男: '男', 女: '女', 男性: '男', 女性: '女', 男命: '男', 女命: '女', 乾造: '男', 坤造: '女', 乾: '男', 坤: '女' };
  const EMPTY = new Set(['無', '无', '-', '—', '－', '/', '(無)', '（無）']);
  const LUNAR_LABELS = ['農曆', '陰曆', '舊曆', '夏曆'];
  const SOLAR_LABELS = ['國曆', '陽曆', '公曆', '西曆', '新曆'];
  /** 日期後面寫「不詳」之類：當時辰不詳，不放進備註 */
  const UNKNOWN_TIME = new Set(['時辰不詳', '時間不詳', '時辰未知', '時間未知', '不詳', '未知', '不知']);
  const SOLAR_TOKEN = /^(國曆|陽曆|公曆|西曆|新曆|西元|民國)?:?\d{1,4}[年/\-.]\d{1,2}[月/\-.]\d{1,2}[日號]?$/;
  const LUNAR_TOKEN = /^(農曆|陰曆|舊曆|夏曆)?:?(\d{2,4}|[甲乙丙丁戊己庚辛壬癸][子丑寅卯辰巳午未申酉戌亥])年閏?(正|十一|十二|冬|臘|十|[一二三四五六七八九]|\d{1,2})月/;
  const TIME_TOKEN = /^(上午|下午|早上|晚上|凌晨|中午)?(\d{1,2}[:：]\d{1,2}|\d{1,2}[時点點](\d{1,2}分?)?|(早子|晚子|夜子|[子丑寅卯辰巳午未申酉戌亥])時)$/;

  const pad = (n) => String(n).padStart(2, '0');
  const ymd = (d) => String(d.y).padStart(4, '0') + '-' + pad(d.m) + '-' + pad(d.d);
  const hm = (h, m) => pad(h) + ':' + pad(m);
  const esc = ((typeof self !== 'undefined' && self.ZiweiEscape) || require('./escape.js')).html;

  function newRow(source, fields) {
    return Object.assign({ source, name: '', gender: null, date: null, hour: null, minute: null, note: '', unsure: [], notes: [],
      category: DEFAULT_CATEGORY, selected: true, badDate: false, badTime: false }, fields || {});
  }

  function validYmd(y, m, d) {
    return Z.isValidSolarDate(y, m, d) ? { y, m, d } : null;
  }

  /** 不修正就不能帶入的問題 */
  function problems(r) {
    const out = [];
    if (!String(r.name || '').trim()) out.push('缺姓名');
    if (r.gender !== '男' && r.gender !== '女') out.push('缺性別');
    if (r.badDate) out.push('日期格式應為 YYYY-MM-DD');
    else if (!r.date) out.push('缺國曆日期');
    else if (r.date.y < 1600 || r.date.y > 2600) out.push('日期超出 1600–2600 年');
    if (r.badTime) out.push('時間格式應為 HH:MM（不知道可留空）');
    else if ((r.hour == null) !== (r.minute == null)) out.push('時間不完整');
    return out;
  }
  const ok = (r) => problems(r).length === 0;
  const timeText = (r) => (r.hour == null || r.minute == null ? '' : hm(r.hour, r.minute));
  /** 防重複鍵：同一人出現在兩張截圖的重疊處 */
  const rowKey = (r) => [String(r.name || '').trim(), r.gender || '', r.date ? ymd(r.date) : '', timeText(r)].join('|');

  function isDataLine(line) {
    const t = C.normalize(line).trim();
    return !!t && !/^姓名[\s,|]+性別/.test(t);
  }
  const tokens = (line) => line.split(/[\s,，|｜;；\t]+/).filter(Boolean);

  /** 截圖抄寫常見的黏字：「王小明(男)」、「12日8:30」 */
  const loosen = (t) => t
    .replace(/\(\s*(男性|女性|男命|女命|乾造|坤造|男|女)\s*\)/g, ' $1 ')
    .replace(/(\d[日號])(?=[^\s,，|｜;；])/g, '$1 ');

  /** 「19900712 0830」這種連寫數字 → 「1990-07-12 08:30」（日期要合法才換） */
  function expandCompact(tk) {
    const out = [];
    let afterDate = false;
    for (const x of tk) {
      const d = /^(\d{4})(\d{2})(\d{2})$/.exec(x);
      const t = /^([01]\d|2[0-3])([0-5]\d)$/.exec(x);
      if (d && Z.isValidSolarDate(+d[1], +d[2], +d[3]) && +d[1] >= 1600 && +d[1] <= 2600) {
        out.push(d[1] + '-' + d[2] + '-' + d[3]);
        afterDate = true;
        continue;
      }
      out.push(afterDate && t ? t[1] + ':' + t[2] : x);
      afterDate = false;
    }
    return out;
  }

  /** 生辰字串 → 國曆日期與鐘錶時間（寫進 row） */
  function applyBirth(row, birth) {
    const isLunar = LUNAR_LABELS.some((l) => birth.includes(l));
    // 清單預設國曆：沒寫曆別就補上「國曆」，「8時30分」「早上8點」這類時間才會跟著日期讀
    const r = C.parse(isLunar || SOLAR_LABELS.some((l) => birth.includes(l)) ? birth : '國曆 ' + birth);
    if (!isLunar && r.solar) {
      row.date = r.solar.value;
      if (r.solar.inferred && /^\D*\d{2,3}\D/.test(r.solar.source)) row.notes.push('「' + r.solar.source + '」當民國年');
    } else if (r.lunar) {
      const l = r.lunar.value;
      if (l.year == null) row.notes.push('農曆只有干支年「' + l.yearGz + '」，請填國曆日期');
      else {
        try {
          row.date = Z.solarFromLunar(l.year, l.month, l.day, l.leap);
          row.notes.push('農曆 ' + C.lunarLabel(l) + ' 已換算成國曆');
        } catch (_) {
          row.notes.push('農曆 ' + C.lunarLabel(l) + ' 不存在，請填國曆日期');
        }
      }
    } else {
      row.notes.push('讀不出日期「' + birth + '」');
    }
    if (r.clock) {
      row.hour = r.clock.value[0];
      row.minute = r.clock.value[1];
    } else if (r.hourZhi) {
      row.hour = C.representativeHour(r.hourZhi.value, r.lateZi);
      row.minute = 0;
      row.notes.push('只有時辰「' + Z.ZHI[r.hourZhi.value] + '時」，暫填代表時間 ' + hm(row.hour, 0) + '，請改成實際時間');
    }
  }

  /** 一行：姓名 性別 生辰 備註（順序可不同；姓名取日期與性別之前的字） */
  function parseLine(line) {
    const t = loosen(C.normalize(line)).trim();
    const tk = expandCompact(tokens(t));
    const isLabel = (x) => LUNAR_LABELS.includes(x) || SOLAR_LABELS.includes(x);
    let g = null, d = null;
    tk.forEach((x, i) => {
      if (g == null && GENDERS[x]) g = i;
      if (d == null && (SOLAR_TOKEN.test(x) || LUNAR_TOKEN.test(x) || isLabel(x))) d = i;
    });
    const first = Math.min(tk.length, g == null ? Infinity : g, d == null ? Infinity : d);
    // 姓名：日期與性別之前的字；最前面的列號（1、2.、3、）不算
    const nameTk = tk.slice(0, first);
    if (nameTk.length > 1 && /^\d{1,4}[.、)]?$/.test(nameTk[0])) nameTk.shift();
    const birth = [];
    let birthEnd = -1, timeUnknown = false;
    if (d != null) {
      let i = d;
      if (isLabel(tk[i]) && i + 1 < tk.length) birth.push(tk[i++]);
      birth.push(tk[i++]);
      if (i < tk.length && TIME_TOKEN.test(tk[i])) birth.push(tk[i++]);
      else if (i < tk.length && UNKNOWN_TIME.has(tk[i])) { timeUnknown = true; i++; }
      birthEnd = i;
    }
    const rest = [];
    for (let i = first; i < tk.length; i++) {
      if (i !== g && !(d != null && i >= d && i < birthEnd) && !EMPTY.has(tk[i])) rest.push(tk[i]);
    }
    const row = newRow(String(line).trim(), { name: nameTk.join(' '), gender: g == null ? null : GENDERS[tk[g]], note: rest.join(' ') });
    if (birth.length) applyBirth(row, birth.join(' '));
    if (timeUnknown && row.hour == null) row.notes.push('時辰不詳，匯入為時辰不詳');
    return row;
  }

  /** 貼上的文字：一行一人，欄位用空白、Tab、逗號、頓號或「｜」分隔 */
  const parseText = (input) => String(input || '').split(/\r?\n/).filter(isDataLine).map(parseLine);

  /** AI 照抄的 JSON → { rows, unreadable }；格式不對丟出錯誤 */
  function parseAiJson(raw) {
    const start = raw.indexOf('{'), end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) throw new Error('AI 沒有回傳 JSON');
    let j;
    try { j = JSON.parse(raw.slice(start, end + 1)); } catch (_) { throw new Error('AI 回傳的 JSON 格式不正確'); }
    if (!j || typeof j !== 'object' || Array.isArray(j)) throw new Error('AI 回傳的不是 JSON 物件');
    const rows = [];
    for (const item of Array.isArray(j.rows) ? j.rows : []) {
      if (!item || typeof item !== 'object') continue;
      const s = (k) => (item[k] == null ? '' : C.normalize(String(item[k])).trim());
      const name = s('name'), birth = s('birth'), note = s('note');
      if (!name && !birth) continue;
      const unsure = [...new Set((Array.isArray(item.unsure) ? item.unsure : []).map(String).filter((u) => ['name', 'gender', 'birth'].includes(u)))];
      const row = newRow([name, s('gender'), birth].concat(note ? [note] : []).join('　'),
        { name, gender: GENDERS[s('gender')] || null, note: EMPTY.has(note) ? '' : note, unsure });
      if (birth) applyBirth(row, birth); else row.notes.push('AI 沒有抄到生辰');
      rows.push(row);
    }
    return { rows, unreadable: typeof j.unreadable === 'string' ? j.unreadable.trim() : '' };
  }

  /** 合併多張截圖：同姓名、性別、生辰的列只留第一次出現的 → { rows, dropped } */
  function merge(existing, added) {
    const seen = new Set(existing.filter((r) => r.date).map(rowKey));
    const rows = existing.slice();
    let dropped = 0;
    for (const r of added) {
      if (r.date) {
        const k = rowKey(r);
        if (seen.has(k)) { dropped++; continue; }
        seen.add(k);
      }
      rows.push(r);
    }
    return { rows, dropped };
  }

  const csvCell = (s) => (/[",\r\n]/.test(s) || s !== s.trim() ? '"' + s.replace(/"/g, '""') + '"' : s);

  /** 勾選且沒有問題的列 → 批次匯入 CSV（欄位與 chart_import.js template 相同；出生地留空＝不校正真太陽時） */
  function toCsv(rows) {
    const lines = [I.template.split('\r\n')[0]];
    for (const r of rows) {
      if (!r.selected || !ok(r)) continue;
      lines.push([String(r.name).trim(), ymd(r.date), timeText(r), r.gender, '', '', '', '',
        String(r.category || '').trim() || DEFAULT_CATEGORY, CSV_TAG, String(r.note || '').trim()].map(csvCell).join(','));
    }
    return lines.join('\r\n') + '\r\n';
  }

  /** 確認表手動輸入：YYYY-MM-DD（也接受 / 或 .） */
  function parseYmd(s) {
    const m = /^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$/.exec(String(s).trim());
    return m ? validYmd(+m[1], +m[2], +m[3]) : null;
  }
  /** 確認表手動輸入：HH:MM（24 小時制） */
  function parseHm(s) {
    const m = /^([01]?\d|2[0-3])[:：]([0-5]?\d)$/.exec(String(s).trim());
    return m ? [+m[1], +m[2]] : null;
  }

  const UNSURE_LABEL = { name: '姓名', gender: '性別', birth: '生辰' };

  /**
   * 開啟整批辨識視窗。opts：{ ai, categories, onApply(csv), fetch }
   * 逐筆確認後按「帶入批次匯入」呼叫 onApply(csv)。
   */
  function openModal(opts) {
    opts = opts || {};
    if (typeof document === 'undefined') return null;
    let modal = document.getElementById('chartListModal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'chartListModal';
      modal.className = 'companion-modal';
      document.body.appendChild(modal);
    }
    const cats = [...new Set([DEFAULT_CATEGORY].concat(opts.categories || []))];
    const st = { images: [], rows: [], busy: false, abort: null, message: '', error: false, bulk: DEFAULT_CATEGORY };
    const P = () => (typeof self !== 'undefined' && self.ZiweiAiProviders) || require('./ai_providers.js');
    const btnStyle = 'padding:8px 14px;border:1px solid var(--line);border-radius:8px;background:none;color:var(--ink);cursor:pointer;';
    modal.innerHTML = `
      <div class="modal-backdrop"></div>
      <div class="modal-content" style="max-width:760px;width:96%;padding:16px;max-height:92vh;overflow:auto;">
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
          <h3 style="margin:0;font-size:16px;">🧾 從截圖整批辨識命例</h3>
          <button type="button" data-act="close" style="border:0;background:none;font-size:16px;cursor:pointer;color:var(--ink);">✕</button>
        </div>
        <div style="font-size:12px;color:var(--muted);margin-bottom:8px;line-height:1.5;">
          選擇其他排盤軟體「命例列表」的截圖（清單較長可截多張，重疊的列會自動略過；也可以直接貼上或拖進截圖），交給 AI 逐列照抄；也可以貼上文字。
          生辰當國曆、鐘錶時間，不校正真太陽時；明寫「農曆」的列會換算成國曆。逐筆核對、選好分類後帶入批次匯入，沒選的歸「其他」。
        </div>
        <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:6px;">
          <label class="pchip" style="cursor:pointer;">🖼️ 選擇截圖<input type="file" id="clFile" accept="image/*" multiple style="display:none"></label>
          <label class="pchip" style="cursor:pointer;">📷 拍照<input type="file" id="clCamera" accept="image/*" capture="environment" style="display:none"></label>
        </div>
        <div id="clImgs"></div>
        <details id="clTextBox" style="margin:6px 0;">
          <summary style="cursor:pointer;">或貼上文字（一行一人）<span style="font-size:12px;color:var(--muted);">：Windows 剪取工具「文字動作」、iPhone 原況文字等抄出來的字，不必送給 AI</span></summary>
          <textarea id="clText" rows="5" placeholder="王小明 男 1990年7月12日 8:30 無&#10;陳小華 女 1985/3/1 22:05"
            style="width:100%;box-sizing:border-box;padding:8px;margin-top:6px;border:1px solid var(--line);border-radius:8px;font-size:13px;line-height:1.5;background:var(--card-bg,#fff);color:var(--ink);"></textarea>
          <div style="display:flex;gap:6px;margin-top:4px;"><button type="button" class="pchip" id="clPaste">📋 貼上剪貼簿</button>
            <button type="button" class="pchip" id="clParse" style="margin-left:auto;">解析文字</button></div>
        </details>
        <div id="clMsg" role="status" style="font-size:13px;white-space:pre-line;margin:4px 0;"></div>
        <div id="clBulk"></div>
        <div id="clRows"></div>
        <div style="display:flex;gap:8px;align-items:center;justify-content:flex-end;margin-top:12px;flex-wrap:wrap;">
          <span id="clFoot" style="font-size:12px;flex:1;"></span>
          <button type="button" data-act="close" style="${btnStyle}">取消</button>
          <button type="button" id="clApply" disabled style="padding:8px 16px;border-radius:8px;border:0;background:#ccc;color:#fff;font-weight:700;">帶入批次匯入</button>
        </div>
      </div>`;
    modal.style.display = 'flex';
    const $ = (sel) => modal.querySelector(sel);

    function say(msg, error) { st.message = msg; st.error = !!error; renderMsg(); }
    function renderMsg() {
      const el = $('#clMsg');
      el.textContent = st.message;
      el.style.color = st.error ? '#c62828' : '#2e7d32';
    }

    function renderImages() {
      const box = $('#clImgs');
      if (!st.images.length) { box.innerHTML = ''; return; }
      const ai = opts.ai, p = P();
      const problem = !ai ? '還沒設定 AI 服務' : p.browserProblem(ai);
      const prov = ai ? p.byId(ai.provider) : null;
      const noVision = prov && !prov.supportsVision;
      const pending = st.images.filter((i) => !i.done).length;
      const info = problem
        ? '還沒設定 AI 服務：請先到「AI 助教 → AI 智能問答」填好金鑰，或改用下方貼上文字。'
        : noVision ? '目前選的 ' + prov.label + ' 不收圖片，請到 AI 助教改選支援看圖的服務（如 OpenAI、Claude、Gemini、OpenRouter 等）。'
          : '按下後截圖會送到 ' + prov.label + '（' + p.settings(ai).resolvedModel + '）照抄文字，清單上所有人的姓名與生辰都會送出；不想送出的列請先裁掉。送出前已縮小並去除拍攝位置等中繼資料。';
      box.innerHTML = '<div style="display:flex;gap:8px;overflow-x:auto;padding-bottom:4px;">' + st.images.map((img, i) =>
        '<div style="position:relative;flex:none;"><img src="' + img.image.url + '" alt="截圖 ' + (i + 1) + '" style="height:120px;border-radius:4px;">' +
        '<span style="position:absolute;left:2px;bottom:2px;font-size:11px;color:#fff;padding:0 4px;background:' + (img.done ? '#2e7d32' : 'rgba(0,0,0,.55)') + ';">第 ' + (i + 1) + ' 張' + (img.done ? '・已辨識' : '') + '</span>' +
        '<button type="button" data-rmimg="' + i + '" title="移除這張"' + (st.busy ? ' disabled' : '') + ' style="position:absolute;right:2px;top:2px;border:0;border-radius:50%;width:22px;height:22px;cursor:pointer;">✕</button></div>').join('') + '</div>' +
        '<div style="font-size:12px;line-height:1.5;margin:4px 0;">' + esc(info) + '</div>' +
        '<div style="display:flex;gap:6px;"><button type="button" class="pchip" id="clAi"' + (st.busy || noVision || !pending ? ' disabled' : '') + '>' +
        (st.busy ? '辨識中…' : pending ? '✨ 用 AI 辨識 ' + pending + ' 張' : '截圖都已辨識') + '</button>' +
        (st.busy ? '<button type="button" class="pchip" id="clStop">停止</button>' : '') + '</div>';
      box.querySelectorAll('[data-rmimg]').forEach((b) => { b.onclick = () => { st.images.splice(+b.getAttribute('data-rmimg'), 1); renderImages(); }; });
      const aiBtn = box.querySelector('#clAi');
      if (aiBtn) aiBtn.onclick = recognize;
      const stop = box.querySelector('#clStop');
      if (stop) stop.onclick = () => { if (st.abort) st.abort.abort(); st.abort = null; st.busy = false; renderImages(); };
    }

    async function loadImage(file) {
      if (!file || !/^image\//.test(file.type || 'image/')) return false;
      try {
        st.images.push({ image: await C.prepareImage(file), done: false });
      } catch (e) {
        say(e && e.message ? e.message : String(e), true);
        return false;
      }
      renderImages();
      return true;
    }

    function addRows(added, from, extra) {
      const m = merge(st.rows, added);
      const count = m.rows.length - st.rows.length;
      st.rows = m.rows;
      renderRows();
      return from + '讀到 ' + added.length + ' 筆，新增 ' + count + ' 筆' + (m.dropped ? '（' + m.dropped + ' 筆與前面重複，已略過）' : '') + '。請逐筆核對。' + (extra || '');
    }

    async function recognize() {
      const ai = opts.ai, p = P();
      const problem = !ai ? '請先到「AI 助教 → AI 智能問答」設定 AI 服務與金鑰' : p.browserProblem(ai);
      if (problem) { say(problem, true); return; }
      const pending = st.images.filter((i) => !i.done);
      if (!pending.length || st.busy) return;
      const abort = new AbortController();
      Object.assign(st, { busy: true, abort });
      say('');
      renderImages();
      const errors = [], unreadable = [];
      let read = 0, added = 0, dropped = 0;
      for (const img of pending) {
        const n = st.images.indexOf(img) + 1;
        const reply = await p.chat(ai, [{ role: 'user', text: LIST_AI_PROMPT, images: [{ mimeType: img.image.mimeType, data: img.image.data }] }],
          { json: true, temperature: 0, maxTokens: 8192, timeoutMs: 120000, signal: abort.signal, fetch: opts.fetch });
        if (st.abort !== abort) return;
        if (reply.error) { errors.push('第 ' + n + ' 張：' + reply.text); continue; }
        try {
          const a = parseAiJson(reply.text);
          if (a.unreadable) unreadable.push('第 ' + n + ' 張：' + a.unreadable);
          if (!a.rows.length && !a.unreadable) errors.push('第 ' + n + ' 張沒有讀到命例');
          const m = merge(st.rows, a.rows);
          read += a.rows.length; added += m.rows.length - st.rows.length; dropped += m.dropped;
          st.rows = m.rows;
          img.done = true;
          renderRows();
        } catch (e) {
          errors.push('第 ' + n + ' 張：' + e.message);
        }
      }
      Object.assign(st, { busy: false, abort: null });
      renderImages();
      say([read ? 'AI 讀到 ' + read + ' 筆，新增 ' + added + ' 筆' + (dropped ? '（' + dropped + ' 筆與前面重複，已略過）' : '') + '。請逐筆核對。' : '',
        unreadable.length ? 'AI 標示看不清楚：' + unreadable.join('；') : ''].concat(errors).filter(Boolean).join('\n'), errors.length > 0);
    }

    const opt = (v, label, sel) => '<option value="' + esc(v) + '"' + (sel ? ' selected' : '') + '>' + esc(label) + '</option>';
    const inputStyle = 'padding:4px 6px;border:1px solid var(--line);border-radius:6px;background:var(--card-bg,#fff);color:var(--ink);font-size:13px;';

    function statusHtml(r) {
      const p = problems(r);
      return (p.length ? '<div style="color:#c62828;">' + esc(p.join('、')) + '</div>' : '') +
        (r.unsure.length ? '<div style="color:#e65100;">AI 看不清楚：' + esc(r.unsure.map((u) => UNSURE_LABEL[u]).join('、')) + '，請對照截圖</div>' : '') +
        r.notes.map((n) => '<div style="color:#e65100;">' + esc(n) + '</div>').join('') +
        (!timeText(r) && !r.badTime ? '<div style="color:var(--muted);">沒有時間，會匯入為時辰不詳</div>' : '') +
        '<div style="color:var(--muted);">原文：' + esc(r.source) + (r.note ? '　備註：' + esc(r.note) : '') + '</div>';
    }

    function renderBulk() {
      const box = $('#clBulk');
      if (!st.rows.length) { box.innerHTML = ''; return; }
      const sel = st.rows.filter((r) => r.selected).length, bad = st.rows.filter((r) => r.selected && !ok(r)).length;
      const all = sel === st.rows.length;
      box.innerHTML = '<div style="display:flex;gap:8px;flex-wrap:wrap;align-items:center;border-top:1px solid var(--line);padding-top:8px;margin-top:4px;font-size:13px;">' +
        '<b style="color:' + (bad ? '#c62828' : 'inherit') + ';">共 ' + st.rows.length + ' 筆，勾選 ' + sel + ' 筆' + (bad ? '，其中 ' + bad + ' 筆需修正' : '') + '</b>' +
        '<button type="button" class="pchip" id="clAll">' + (all ? '全不選' : '全選') + '</button>' +
        '<span>勾選的設為</span><select id="clBulkCat" style="' + inputStyle + '">' + cats.map((c) => opt(c, c, c === st.bulk)).join('') + '</select>' +
        '<button type="button" class="pchip" id="clBulkApply"' + (sel ? '' : ' disabled') + '>套用分類</button></div>';
      box.querySelector('#clAll').onclick = () => { st.rows.forEach((r) => { r.selected = !all; }); renderRows(); };
      box.querySelector('#clBulkCat').onchange = (e) => { st.bulk = e.target.value; };
      box.querySelector('#clBulkApply').onclick = () => {
        const n = st.rows.filter((r) => r.selected).length;
        st.rows.forEach((r) => { if (r.selected) r.category = st.bulk; });
        renderRows();
        say('已把勾選的 ' + n + ' 筆設為「' + st.bulk + '」。');
      };
    }

    function renderFoot() {
      const ready = st.rows.filter((r) => r.selected && ok(r)).length, bad = st.rows.filter((r) => r.selected && !ok(r)).length;
      const foot = $('#clFoot'), apply = $('#clApply');
      foot.textContent = !st.rows.length ? '' : bad ? '勾選的列有 ' + bad + ' 筆需修正，或取消勾選後再帶入' : '帶入後會在批次匯入頁預覽，確認後才寫入命例庫';
      foot.style.color = bad ? '#c62828' : 'var(--muted)';
      const can = ready > 0 && !bad;
      apply.disabled = !can;
      apply.style.background = can ? '#2e7d32' : '#ccc';
      apply.style.cursor = can ? 'pointer' : 'not-allowed';
      apply.textContent = '帶入批次匯入（' + ready + ' 筆）';
    }

    /** 單列欄位修改後只更新該列狀態，不重畫整張表（保留輸入焦點） */
    function refreshRow(i) {
      const r = st.rows[i], card = modal.querySelector('[data-row="' + i + '"]');
      if (!card) return;
      card.querySelector('.cl-status').innerHTML = statusHtml(r);
      card.style.borderColor = r.selected && !ok(r) ? '#e57373' : 'var(--line)';
      renderBulk(); renderFoot();
    }

    function renderRows() {
      const box = $('#clRows');
      box.innerHTML = st.rows.map((r, i) => {
        const warn = (k) => (r.unsure.includes(k) ? 'border-color:#ef6c00;' : '');
        return '<div data-row="' + i + '" style="display:flex;gap:6px;align-items:flex-start;border:1px solid ' + (r.selected && !ok(r) ? '#e57373' : 'var(--line)') +
          ';border-radius:8px;padding:6px;margin:4px 0;font-size:12px;">' +
          '<input type="checkbox" data-f="selected"' + (r.selected ? ' checked' : '') + ' style="margin-top:6px;">' +
          '<div style="flex:1;min-width:0;"><div style="display:flex;gap:6px;flex-wrap:wrap;align-items:center;">' +
          '<input data-f="name" value="' + esc(r.name) + '" placeholder="姓名" aria-label="姓名" style="' + inputStyle + 'width:110px;' + warn('name') + '">' +
          '<select data-f="gender" aria-label="性別" style="' + inputStyle + warn('gender') + '">' + opt('', '性別', !r.gender) + opt('男', '男', r.gender === '男') + opt('女', '女', r.gender === '女') + '</select>' +
          '<input data-f="date" value="' + esc(r.date ? ymd(r.date) : '') + '" placeholder="YYYY-MM-DD" aria-label="國曆日期" style="' + inputStyle + 'width:104px;' + warn('birth') + '">' +
          '<input data-f="time" value="' + esc(timeText(r)) + '" placeholder="不詳留空" aria-label="時間" style="' + inputStyle + 'width:72px;' + warn('birth') + '">' +
          '<select data-f="category" aria-label="分類" style="' + inputStyle + '">' + cats.map((c) => opt(c, c, c === r.category)).join('') + '</select>' +
          '</div><div class="cl-status" style="margin-top:3px;line-height:1.45;">' + statusHtml(r) + '</div></div>' +
          '<button type="button" data-rm="' + i + '" title="刪除這筆" style="border:0;background:none;cursor:pointer;font-size:15px;color:var(--ink);">🗑</button></div>';
      }).join('');
      box.querySelectorAll('[data-row]').forEach((card) => {
        const i = +card.getAttribute('data-row'), r = st.rows[i];
        card.querySelectorAll('[data-f]').forEach((el) => {
          const f = el.getAttribute('data-f');
          const handler = () => {
            if (f === 'selected') r.selected = el.checked;
            else if (f === 'name') r.name = el.value.trim();
            else if (f === 'gender') r.gender = el.value || null;
            else if (f === 'category') r.category = el.value || DEFAULT_CATEGORY;
            else if (f === 'date') { r.date = parseYmd(el.value); r.badDate = !!el.value.trim() && !r.date; }
            else if (f === 'time') {
              const t = parseHm(el.value);
              r.hour = t ? t[0] : null; r.minute = t ? t[1] : null; r.badTime = !!el.value.trim() && !t;
            }
            refreshRow(i);
          };
          el.addEventListener(el.tagName === 'INPUT' && el.type !== 'checkbox' ? 'input' : 'change', handler);
        });
        card.querySelector('[data-rm]').onclick = () => { st.rows.splice(i, 1); renderRows(); };
      });
      renderBulk(); renderFoot();
    }

    for (const id of ['#clFile', '#clCamera']) {
      const input = $(id);
      input.onchange = async () => {
        const files = [...(input.files || [])];
        input.value = '';
        for (const f of files) await loadImage(f);
      };
    }
    modal.addEventListener('paste', (e) => {
      const dt = e.clipboardData;
      if (!dt || (dt.getData && dt.getData('text/plain'))) return;
      const item = [...(dt.items || [])].find((x) => x.kind === 'file' && /^image\//.test(x.type));
      if (!item) return;
      e.preventDefault();
      loadImage(item.getAsFile());
    });
    const content = $('.modal-content');
    content.addEventListener('dragover', (e) => { e.preventDefault(); });
    content.addEventListener('drop', async (e) => {
      const files = e.dataTransfer ? [...(e.dataTransfer.files || [])].filter((x) => /^image\//.test(x.type)) : [];
      if (!files.length) return;
      e.preventDefault();
      for (const f of files) await loadImage(f);
    });
    $('#clParse').onclick = () => {
      const rows = parseText($('#clText').value);
      if (!rows.length) { say('沒有讀到資料：請一行一人，例如「王小明 男 1990年7月12日 8:30」', true); return; }
      say(addRows(rows, '文字'));
    };
    $('#clPaste').onclick = async () => {
      const ta = $('#clText');
      try {
        const t = navigator.clipboard && navigator.clipboard.readText ? await navigator.clipboard.readText() : '';
        if (t && t.trim()) ta.value = t; else ta.focus();
      } catch (_) { ta.focus(); }
    };
    const close = () => { if (st.abort) st.abort.abort(); st.abort = null; modal.style.display = 'none'; };
    modal.querySelectorAll('[data-act="close"]').forEach((b) => { b.onclick = close; });
    $('.modal-backdrop').onclick = close;
    $('#clApply').onclick = () => {
      if (st.rows.some((r) => r.selected && !ok(r)) || !st.rows.some((r) => r.selected && ok(r))) return;
      const csv = toCsv(st.rows);
      close();
      if (typeof opts.onApply === 'function') opts.onApply(csv);
    };
    renderRows();
    return { modal, state: st, loadImage, recognize, renderRows };
  }

  return { LIST_AI_PROMPT, DEFAULT_CATEGORY, CSV_TAG, parseLine, parseText, parseAiJson, merge, toCsv, problems, ok, rowKey, timeText,
    parseYmd, parseHm, ymd, openModal };
});
