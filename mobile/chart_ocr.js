// mobile/chart_ocr.js - 他家命盤文字解析（PWA & Node），與 flutter_app/lib/chart_ocr_parser.dart 同邏輯
// 兩層分工：
//  parse()   只負責「讀」：每個欄位不是讀到就是沒有，不填預設值；推測來的標 inferred。
//  resolve() 負責「算與驗」：干支年定年、農曆換國曆、國農曆交叉驗算、時間與時辰比對，
//            以及用排出來的盤比對截圖上的五行局、命主身主、命宮干支。
// 注意：不用正規表示式 lookbehind（iOS 16.4 以前的 Safari 不支援，整支腳本會載入失敗）。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'), require('./shensha.js'));
  } else {
    root.ChartOcr = factory(root.Ziwei, root.Shensha);
  }
})(typeof self !== 'undefined' ? self : this, function (Z, SS) {
  'use strict';

  const GAN = '甲乙丙丁戊己庚辛壬癸';
  const ZHI = '子丑寅卯辰巳午未申酉戌亥';
  const SOLAR_LABELS = ['國曆', '陽曆', '公曆', '西曆', '新曆'];
  const LUNAR_LABELS = ['農曆', '陰曆', '舊曆', '夏曆'];
  const STOP_LABELS = SOLAR_LABELS.concat(LUNAR_LABELS,
    ['性別', '命主', '身主', '五行局', '命宮', '身宮', '出生地', '姓名', '八字', '四柱', '真太陽時', '虛歲', '年齡']);

  // 簡體與異體字（OCR 常見）對應繁體；「戍」不會出現在命盤上，幾乎都是「戌」看錯
  const FOLD = {
    '农': '農', '历': '曆', '歷': '曆', '阳': '陽', '阴': '陰', '闰': '閏', '时': '時', '国': '國',
    '宫': '宮', '贞': '貞', '机': '機', '贪': '貪', '门': '門', '杀': '殺', '军': '軍', '禄': '祿',
    '铃': '鈴', '腊': '臘', '别': '別', '号': '號', '点': '點', '两': '兩', '岁': '歲', '戍': '戌',
  };

  const SAMPLE = '姓名：範例\n陽曆：1990年7月12日 04:56\n農曆：庚午年閏五月二十日 寅時\n陽男　金四局　命宮：辛巳\n命主：武曲　身主：火星';

  /** 給 AI 的看圖指示：只照抄、不推算；換算與驗證交給 parse() 與 resolve()。與 Dart chartAiPrompt 逐字相同（測試比對） */
  const AI_PROMPT = [
    "你是紫微斗數命盤截圖的抄寫員。請只照抄圖片上看得到的文字，不要推算、不要換算、不要補上圖上沒有的內容。",
    "只輸出一個 JSON 物件，不要其他文字，格式如下：",
    "{\"center\": \"生辰資料逐行照抄\", \"palaces\": [{\"branch\": \"子\", \"name\": \"命宮\", \"stars\": [\"紫微\"]}], \"unreadable\": \"\"}",
    "規則：",
    "1. center：生辰資料區（通常在中宮或側欄）逐行照抄，每項一行並保留原本的標籤，例如姓名、性別或陰陽男女、國曆／陽曆、農曆、時辰或時間、五行局、命主、身主、命宮干支。",
    "2. palaces：十二宮每格一項。branch 填該格的地支（子丑寅卯辰巳午未申酉戌亥），通常印在格子角落的干支裡；看不出地支的格子不要列。name 填格子上的宮名，身宮所在的格子在宮名後加「・身」。",
    "3. stars 只列十四主星：紫微、天機、太陽、武曲、天同、廉貞、天府、太陰、貪狼、巨門、天相、天梁、七殺、破軍。空宮給空陣列；括號或「借」字標示的借星不要列。",
    "4. 看不清楚或不確定的字寫進 unreadable，不要猜；都看得清楚就給空字串。",
    "5. 圖片如果不是紫微斗數命盤，center 給空字串，unreadable 說明原因。",
  ].join('\n');

  /** 多家 AI 服務層：瀏覽器用 window.ZiweiAiProviders，node 用 require */
  const providers = () => (typeof self !== 'undefined' && self.ZiweiAiProviders) || require('./ai_providers.js');

  /** 全形轉半形、簡轉繁、常見錯字修正 */
  function normalize(input) {
    let out = '';
    for (const ch of String(input || '')) {
      const r = ch.codePointAt(0);
      if (r === 0x3000) out += ' ';
      else if (r >= 0xFF01 && r <= 0xFF5E) out += String.fromCharCode(r - 0xFEE0);
      else out += FOLD[ch] || ch;
    }
    // 「巳」常被看成「已／己」；時辰位置不會出現這兩字
    return out.replace(/已時/g, '巳時').replace(/己時/g, '巳時');
  }

  const field = (value, source, inferred) => ({ value, source, inferred: !!inferred });
  const pad = (n) => String(n).padStart(2, '0');
  const ymd = (d) => d.y + '-' + pad(d.m) + '-' + pad(d.d);
  const hm = (h, m) => pad(h) + ':' + pad(m);
  const zhiName = (z) => ZHI[z] + '時';
  const sameDay = (a, b) => a.y === b.y && a.m === b.m && a.d === b.d;
  function addDays(d, n) {
    const t = new Date(Date.UTC(d.y, d.m - 1, d.d + n));
    return { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1, d: t.getUTCDate() };
  }

  const cnSmall = (n) => (n === 10 ? '十' : '一二三四五六七八九'[n - 1]);
  const lunarMonthName = (m) => (m === 1 ? '正月' : m === 11 ? '冬月' : m === 12 ? '臘月' : cnSmall(m) + '月');
  function lunarDayName(d) {
    if (d <= 10) return '初' + cnSmall(d);
    if (d === 20) return '二十';
    if (d === 30) return '三十';
    if (d < 20) return '十' + cnSmall(d - 10);
    return '廿' + cnSmall(d - 20);
  }
  function lunarLabel(l) {
    const y = l.year != null ? l.year + (l.yearGz ? '（' + l.yearGz + '）' : '') : (l.yearGz || '？');
    return y + '年' + (l.leap ? '閏' : '') + lunarMonthName(l.month) + lunarDayName(l.day);
  }

  /** 標籤後面到下一個標籤（最多 60 字）的片段 */
  function segment(t, labels) {
    let best = -1, len = 0;
    labels.forEach((l) => {
      const i = t.indexOf(l);
      if (i >= 0 && (best < 0 || i < best)) { best = i; len = l.length; }
    });
    if (best < 0) return null;
    const start = best + len;
    let end = Math.min(start + 60, t.length);
    STOP_LABELS.forEach((l) => {
      const i = t.indexOf(l, start);
      if (i >= 0 && i < end) end = i;
    });
    return t.slice(start, end).replace(/^[\s:：]+/, '');
  }

  function validDate(y, m, d) {
    if (y < 1600 || y > 2600 || m < 1 || m > 12 || d < 1) return null;
    const t = new Date(Date.UTC(y, m - 1, d));
    return t.getUTCMonth() === m - 1 && t.getUTCDate() === d ? { y, m, d } : null;
  }

  /** 數字日期：{ date, source, end, guessed } */
  function solarDate(s) {
    const re = /(西元|民國)?\s*(\d{1,4})\s*(?:年|\/|-|\.)\s*(\d{1,2})\s*(?:月|\/|-|\.)\s*(\d{1,2})\s*(?:日|號)?/g;
    let m;
    while ((m = re.exec(s))) {
      const prefix = m[1], ys = m[2];
      if (!prefix && ys.length === 1) continue;
      let y = +ys, guessed = false;
      if (prefix === '民國' || ys.length <= 3) { guessed = !prefix; y += 1911; }
      const date = validDate(y, +m[3], +m[4]);
      if (date) return { date, source: m[0].trim(), end: m.index + m[0].length, guessed };
    }
    return null;
  }

  function clock(s, colonOnly) {
    const sep = colonOnly ? ':' : '(?::|時|點)';
    const re = new RegExp('(上午|下午|早上|晚上|凌晨|中午|AM|PM|am|pm)?\\s*(\\d{1,2})\\s*' + sep + '\\s*([0-5]?\\d)?\\s*(?:分)?\\s*(AM|PM|am|pm)?', 'g');
    let m;
    while ((m = re.exec(s))) {
      const hs = m[2], hStart = m.index + m[0].indexOf(hs, m[1] ? m[1].length : 0);
      if (hStart > 0 && /\d/.test(s[hStart - 1])) continue; // 不從長數字中間切
      let h = +hs;
      if (h > 23) continue;
      if (m[3] == null && colonOnly) continue;
      const min = m[3] != null ? +m[3] : 0;
      const ap = (m[1] || m[4] || '').toUpperCase();
      if ((ap === 'PM' || ap === '下午' || ap === '晚上') && h < 12) h += 12;
      if ((ap === 'AM' || ap === '凌晨' || ap === '早上' || ap === '上午') && h === 12) h = 0;
      return field([h, min], m[0].trim());
    }
    return null;
  }

  /** 時辰地支；同時回傳是否寫明「晚子／夜子」 */
  function hourZhiOf(t, lunarSeg) {
    const labeled = new RegExp('(?:時辰|生時)\\s*:?\\s*(早子|晚子|夜子|[' + ZHI + '])').exec(t);
    const plain = new RegExp('(早子|晚子|夜子|[' + ZHI + '])時');
    const m = labeled || (lunarSeg != null ? plain.exec(lunarSeg) : null) || plain.exec(t);
    if (!m) return { zhi: null, late: false };
    const z = m[1];
    return { zhi: field(ZHI.indexOf(z.slice(-1)), m[0]), late: z === '晚子' || z === '夜子' };
  }

  /** 性別：先看明確寫法（陽男、乾造、性別：女、女命），都沒有才看孤立的男／女字 */
  function genderOf(t) {
    const hits = {}; // 性別 → 原文
    let yinYang = null, m;
    const put = (g, src) => { if (!(g in hits)) hits[g] = src; };
    const yy = /([陰陽])\s*([男女])/g;
    while ((m = yy.exec(t))) {
      if (m.index > 0 && t[m.index - 1] === '太') continue; // 太陽、太陰是星名
      if (yinYang == null) yinYang = m[1];
      put(m[2], m[0]);
    }
    const qk = /(乾造|乾命|坤造|坤命)/g;
    while ((m = qk.exec(t))) put(m[1][0] === '乾' ? '男' : '女', m[0]);
    const lab = /性別\s*:?\s*([男女])/g;
    while ((m = lab.exec(t))) put(m[1], m[0]);
    const ming = /([男女])命/g;
    while ((m = ming.exec(t))) put(m[1], m[0]);
    const lower = t.toLowerCase();
    if (/\bfemale\b/.test(lower)) put('女', 'female');
    if (/\bmale\b/.test(lower)) put('男', 'male');
    const keys = Object.keys(hits);
    if (keys.length === 1) return { gender: field(keys[0], hits[keys[0]]), yinYang, note: null };
    if (keys.length > 1) {
      return { gender: null, yinYang, note: '性別寫法互相矛盾（' + keys.map((k) => hits[k]).join('、') + '），請手動選擇' };
    }
    const loose = t.replace(/子女|男女|兒女|女兒|婦女/g, '');
    const hasM = loose.includes('男'), hasF = loose.includes('女');
    if (hasM !== hasF) return { gender: field(hasM ? '男' : '女', hasM ? '男' : '女', true), yinYang, note: null };
    return { gender: null, yinYang, note: null };
  }

  const CN_DIGIT = { '一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9 };
  function cnNumber(s) {
    if (/^\d+$/.test(s)) return +s;
    const fixed = { '正': 1, '冬': 11, '臘': 12, '十': 10, '廿': 20, '卅': 30 };
    if (s in fixed) return fixed[s];
    let v = s.startsWith('初') ? s.slice(1) : s, base = 0;
    for (const [p, b] of [['三十', 30], ['二十', 20], ['廿', 20], ['卅', 30], ['十', 10]]) {
      if (v.startsWith(p)) { base = b; v = v.slice(p.length); break; }
    }
    if (!v) return base === 0 ? null : base;
    const d = CN_DIGIT[v];
    return d == null ? null : base + d;
  }

  function firstNotAfterDigit(re, s) {
    const g = new RegExp(re.source, 'g');
    let m;
    while ((m = g.exec(s))) if (m.index === 0 || !/\d/.test(s[m.index - 1])) return m;
    return null;
  }

  function lunarDate(s) {
    let year = null, gz = null, pos = 0;
    const y4 = /(\d{4})\s*年/.exec(s);
    const roc = /民國\s*(\d{1,3})\s*年/.exec(s);
    const y3 = firstNotAfterDigit(/(\d{2,3})\s*年/, s);
    const gzm = new RegExp('([' + GAN + '][' + ZHI + '])\\s*年').exec(s);
    const endOf = (m) => m.index + m[0].length;
    if (y4) { year = +y4[1]; pos = endOf(y4); }
    else if (roc) { year = +roc[1] + 1911; pos = endOf(roc); }
    else if (y3) { year = +y3[1] + 1911; pos = endOf(y3); }
    if (gzm) { gz = gzm[1]; if (endOf(gzm) > pos) pos = endOf(gzm); }
    // 數字寫法：1990/5/20、79-5-20
    const numeric = /(\d{1,4})\s*[/\-.]\s*(閏)?\s*(\d{1,2})\s*[/\-.]\s*(\d{1,2})/.exec(s);
    if (numeric && year == null) {
      const ys = numeric[1];
      const ny = +ys + (ys.length <= 3 ? 1911 : 0), mo = +numeric[3], d = +numeric[4];
      if (mo >= 1 && mo <= 12 && d >= 1 && d <= 30) {
        return field({ year: ny, yearGz: gz, month: mo, day: d, leap: !!numeric[2] }, numeric[0]);
      }
    }
    const mre = /(閏)?\s*(十一|十二|正|冬|臘|十|[一二三四五六七八九]|\d{1,2})\s*月/g;
    mre.lastIndex = pos;
    const mm = mre.exec(s);
    if (!mm) return null;
    const month = cnNumber(mm[2]);
    if (month == null || month < 1 || month > 12) return null;
    const mEnd = mm.index + mm[0].length;
    const dm = /^\s*(初十|初[一二三四五六七八九]|三十|卅|二十[一二三四五六七八九]?|廿[一二三四五六七八九]?|十[一二三四五六七八九]?|[一二三四五六七八九]|\d{1,2})\s*(?:日|號)?/.exec(s.slice(mEnd));
    if (!dm) return null;
    const day = cnNumber(dm[1]);
    if (day == null || day < 1 || day > 30) return null;
    const start = Math.min(mm.index, ...[y4, roc, y3, gzm].filter(Boolean).map((x) => x.index));
    return field({ year, yearGz: gz, month, day, leap: !!mm[1] }, s.slice(start, mEnd + dm[0].length).trim());
  }

  function starAfter(t, label, allowed) {
    const m = new RegExp(label + '星?\\s*:?\\s*([\\u4e00-\\u9fff]{2})').exec(t);
    return m && allowed.includes(m[1]) ? m[1] : null;
  }

  /** 「命宮：庚辰」「命宮在辰」「命宮 庚辰」；沒有分隔字時須有天干，避免把「命宮 子女宮」的子當地支 */
  function palaceZhi(t, label) {
    const m = new RegExp(label + '\\s*(?:[:在]\\s*([' + GAN + '])?([' + ZHI + '])|([' + GAN + '])([' + ZHI + ']))').exec(t);
    return m ? ZHI.indexOf(m[2] || m[4]) : null;
  }

  function parse(input) {
    const t = normalize(input);
    const notes = [];
    const solarSeg = segment(t, SOLAR_LABELS);
    const lunarSeg = segment(t, LUNAR_LABELS);

    // 國曆：有標籤就只看標籤後面；沒有任何曆別標籤時，才拿全文找數字日期（標為推測）
    let solar = null, solarEnd = 0;
    if (solarSeg != null) {
      const m = solarDate(solarSeg);
      if (m) { solar = field(m.date, m.source, m.guessed); solarEnd = m.end; }
    } else if (lunarSeg == null) {
      const m = solarDate(t);
      if (m) {
        solar = field(m.date, m.source, true);
        notes.push('文字沒有寫「國曆／陽曆」，暫把「' + m.source + '」當國曆');
      }
    }

    let lunar = null;
    if (lunarSeg != null) lunar = lunarDate(lunarSeg);
    else if (solarSeg == null) {
      const l = lunarDate(t);
      if (l && (/[正冬臘初廿卅閏]/.test(l.source) || l.value.yearGz)) lunar = field(l.value, l.source, true);
    }

    // 時間：先找國曆日期後面，再找農曆段，最後全文只認「時:分」
    const ck = clock(solarSeg != null ? solarSeg.slice(solarEnd) : '') ||
      (lunarSeg != null ? clock(lunarSeg) : null) || clock(t, true);

    const hz = hourZhiOf(t, lunarSeg);
    const g = genderOf(t);
    if (g.note) notes.push(g.note);

    let yearGz = lunar ? lunar.value.yearGz : null;
    if (!yearGz) {
      const m = new RegExp('([' + GAN + '][' + ZHI + '])\\s*年').exec(t);
      yearGz = m ? m[1] : null;
    }

    let bureau = null;
    const bm = /([水木金土火])\s*([二三四五六23456])\s*局/.exec(t);
    if (bm) {
      const n = '二三四五六'.includes(bm[2]) ? bm[2] : '二三四五六'[+bm[2] - 2];
      const b = bm[1] + n + '局';
      if (b in Z.BUREAU) bureau = b;
      else notes.push('「' + bm[0] + '」不是有效的五行局（應為水二、木三、金四、土五、火六），可能有字看錯，略過不比對');
    }

    const nm = /姓名\s*:?\s*([^\s:,，;；()]{1,8})/.exec(t);
    const pl = /出生地點?\s*:?\s*([^\s:,，;；()]{1,16})/.exec(t);
    return {
      text: t, solar, clock: ck, hourZhi: hz.zhi, lateZi: hz.late, lunar,
      gender: g.gender, yinYang: g.yinYang, yearGz, bureau,
      mingZhu: starAfter(t, '命主', SS.MING_ZHU), shenZhu: starAfter(t, '身主', SS.SHEN_ZHU),
      mingZhi: palaceZhi(t, '命宮'), shenZhi: palaceZhi(t, '身宮'),
      name: nm ? nm[1] : null, place: pl ? pl[1] : null,
      palaceMainStars: {}, // 地支索引 → 主星；純文字無法可靠分宮，由 AI 視覺辨識等外部來源填入
      notes,
    };
  }

  /**
   * 解析 AI 看圖回傳的 JSON（容許包在 ```json 區塊或前後有說明文字）→ { center, palaceMainStars, mingZhi, shenZhi, unreadable, notes }
   * 格式不對時丟出錯誤
   */
  function parseAiJson(raw) {
    const text = String(raw || '');
    const start = text.indexOf('{'), end = text.lastIndexOf('}');
    if (start < 0 || end <= start) throw new Error('AI 沒有回傳 JSON');
    let j;
    try { j = JSON.parse(text.slice(start, end + 1)); } catch (e) { throw new Error('AI 回傳的 JSON 格式不正確'); }
    if (!j || typeof j !== 'object' || Array.isArray(j)) throw new Error('AI 回傳的不是 JSON 物件');
    const notes = [];
    // 照抄的文字原樣給使用者看（解析時再正規化）
    const center = typeof j.center === 'string' ? j.center.trim() : '';
    const stars = {}, dup = new Set();
    let ming = null, shen = null;
    (Array.isArray(j.palaces) ? j.palaces : []).forEach((p) => {
      if (!p || typeof p !== 'object') return;
      const b = normalize(p.branch == null ? '' : String(p.branch)).trim();
      const z = b ? ZHI.indexOf(b.slice(-1)) : -1;
      if (z < 0) return;
      const list = [...new Set((Array.isArray(p.stars) ? p.stars : []).map((x) => normalize(String(x)).trim()).filter((x) => Z.MAIN_STARS.includes(x)))];
      if (z in stars) dup.add(z); else stars[z] = list;
      const name = normalize(p.name == null ? '' : String(p.name));
      if (/^命宮?(?!主)/.test(name) && ming == null) ming = z;
      if (name.includes('身') && shen == null) shen = z;
    });
    dup.forEach((z) => { delete stars[z]; });
    if (dup.size) notes.push('AI 把同一個地支讀成兩格（' + [...dup].map((z) => ZHI[z]).join('、') + '），這幾格的主星不拿來比對');
    const total = Object.values(stars).reduce((n, l) => n + l.length, 0);
    if (Object.keys(stars).length && total !== 14) notes.push('AI 讀到的主星共 ' + total + ' 顆（應為 14 顆），可能有格子看錯或漏讀，主星比對僅供參考');
    const unreadable = typeof j.unreadable === 'string' ? j.unreadable.trim() : '';
    if (unreadable) notes.push('AI 標示看不清楚：' + unreadable);
    return { center, palaceMainStars: stars, mingZhi: ming, shenZhi: shen, unreadable, notes };
  }

  /** 併入 AI 看圖讀到的各宮主星與命宮／身宮位置（文字裡已有命宮、身宮時以文字為準） */
  function withAi(r, ai) {
    return { ...r,
      mingZhi: r.mingZhi != null ? r.mingZhi : ai.mingZhi,
      shenZhi: r.shenZhi != null ? r.shenZhi : ai.shenZhi,
      palaceMainStars: ai.palaceMainStars || {},
      notes: [...r.notes, ...(ai.notes || [])] };
  }

  /** 截圖縮到長邊 maxEdge 並重新編碼成 JPEG（去除拍攝位置等中繼資料）→ { mimeType, data(base64), width, height, url } */
  async function prepareImage(file, maxEdge) {
    const edge = maxEdge || 1600;
    const src = URL.createObjectURL(file);
    try {
      const img = await new Promise((resolve, reject) => {
        const i = new Image();
        i.onload = () => resolve(i);
        i.onerror = () => reject(new Error('無法讀取這張圖片（請用 PNG 或 JPEG 截圖）'));
        i.src = src;
      });
      const scale = Math.min(1, edge / Math.max(img.naturalWidth, img.naturalHeight));
      const w = Math.max(1, Math.round(img.naturalWidth * scale)), h = Math.max(1, Math.round(img.naturalHeight * scale));
      const canvas = document.createElement('canvas');
      canvas.width = w; canvas.height = h;
      const ctx = canvas.getContext('2d');
      ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, w, h);
      ctx.drawImage(img, 0, 0, w, h);
      const url = canvas.toDataURL('image/jpeg', 0.9);
      return { mimeType: 'image/jpeg', data: url.slice(url.indexOf(',') + 1), width: w, height: h, url };
    } finally { URL.revokeObjectURL(src); }
  }

  /** 截圖上可拿來反向驗證盤面的欄位數 */
  function observedCount(r) {
    return [r.yearGz || (r.lunar && r.lunar.value.yearGz), r.yinYang, r.bureau, r.mingZhu, r.shenZhu, r.mingZhi, r.shenZhi]
      .filter((v) => v != null).length + Object.keys(r.palaceMainStars || {}).length;
  }

  const gzOfYear = (y) => GAN[((y - 4) % 10 + 10) % 10] + ZHI[((y - 4) % 12 + 12) % 12];
  /** 時辰的代表時間：子時取當天 0 點（晚子取 23 點），其餘取時辰正中的整點 */
  const representativeHour = (zhi, lateZi) => (zhi === 0 ? (lateZi ? 23 : 0) : zhi * 2);

  function observedNames(r) {
    return [
      (r.yearGz || (r.lunar && r.lunar.value.yearGz)) && '年干支', r.yinYang && '陰陽', r.bureau && '五行局',
      r.mingZhu && '命主', r.shenZhu && '身主', r.mingZhi != null && '命宮', r.shenZhi != null && '身宮',
      Object.keys(r.palaceMainStars || {}).length && '各宮主星',
    ].filter(Boolean).join('、');
  }

  /** 截圖上的盤面欄位與本 App 排盤不一致之處 */
  function compare(c, r, withGender) {
    const out = [];
    const cgz = Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi];
    const gz = r.yearGz || (r.lunar && r.lunar.value.yearGz);
    if (gz && gz !== cgz) out.push('年干支：本 App 為' + cgz + '，截圖為' + gz);
    if (withGender && r.yinYang) {
      const yy = c.yearGan % 2 === 0 ? '陽' : '陰';
      if (yy !== r.yinYang) out.push('陰陽：本 App 為' + yy + c.gender + '，截圖為' + r.yinYang + (r.gender ? r.gender.value : c.gender));
    }
    if (r.bureau && r.bureau !== c.bureau) out.push('五行局：本 App 為' + c.bureau + '，截圖為' + r.bureau);
    const mz = SS.mingZhu(c), sz = SS.shenZhu(c);
    if (r.mingZhu && r.mingZhu !== mz) out.push('命主：本 App 為' + mz + '，截圖為' + r.mingZhu);
    if (r.shenZhu && r.shenZhu !== sz) out.push('身主：本 App 為' + sz + '，截圖為' + r.shenZhu);
    if (r.mingZhi != null && r.mingZhi !== c.mingIndex) out.push('命宮：本 App 在' + ZHI[c.mingIndex] + '，截圖在' + ZHI[r.mingZhi]);
    if (r.shenZhi != null && r.shenZhi !== c.shenIndex) out.push('身宮：本 App 在' + ZHI[c.shenIndex] + '，截圖在' + ZHI[r.shenZhi]);
    Object.keys(r.palaceMainStars || {}).forEach((k) => {
      const ours = c.palaces[+k].stars.filter((s) => Z.MAIN_STARS.includes(s));
      const theirs = [...new Set(r.palaceMainStars[k].filter((s) => Z.MAIN_STARS.includes(s)))];
      if (ours.length !== theirs.length || !theirs.every((s) => ours.includes(s))) {
        out.push(ZHI[+k] + '宮主星：本 App 為' + (ours.length ? ours.join('、') : '空宮') + '，截圖為' + (theirs.length ? theirs.join('、') : '空宮'));
      }
    });
    return out;
  }

  /** 換一條門派規則就與截圖一致時，回傳說明 */
  function schoolVariant(s, hour, matches, d) {
    const tries = [];
    if (hour === 23) Object.keys(Z.LATE_ZI_OPTIONS).forEach((v) => { if (v !== s.lateZi) tries.push([Object.assign({}, s, { lateZi: v }), '晚子時：' + v]); });
    if ([d, addDays(d, 1)].some((x) => Z.toLunar(x).isLeap)) {
      Object.keys(Z.LEAP_OPTIONS).forEach((v) => { if (v !== s.leap) tries.push([Object.assign({}, s, { leap: v }), '閏月：' + v]); });
    }
    Object.keys(Z.YEAR_SWITCH_OPTIONS).forEach((v) => { if (v !== s.yearSwitch) tries.push([Object.assign({}, s, { yearSwitch: v }), '換年：' + v]); });
    for (const [variant, label] of tries) {
      if (matches(variant)) {
        return '改用「' + label + '」規則就與截圖完全一致：他家應是採用這條規則，本 App 目前設定不同。可到「門派設定」調整，或維持本 App 設定';
      }
    }
    return null;
  }

  /**
   * opts：{ school, gender（手動選的性別）, hourZhi（手動選的時辰）, lateZi }
   * 回傳 { date:{y,m,d}, hour, minute, gender, checks:[{level,title,message}], candidateZhi, verified, ready, hasErrors }
   */
  function resolve(r, opts) {
    opts = opts || {};
    const checks = [];
    const add = (level, title, message) => checks.push({ level, title, message });
    // 他家軟體一律是天盤；地盤／人盤立極不同，比對時固定用天盤
    const sch = Object.assign({}, Z.schoolFrom(opts.school || {}), { chartMode: '天盤' });
    r.notes.forEach((n) => add('info', '辨識提示', n));

    // ── 農曆：干支定年、閏月與日數檢查、換算國曆
    const lunar = r.lunar ? r.lunar.value : null;
    const solar = r.solar ? r.solar.value : null;
    let lunarSolar = null, lunarYear = null;
    if (lunar) {
      lunarYear = lunar.year;
      if (lunarYear == null && lunar.yearGz) {
        if (solar) [solar.y, solar.y - 1].forEach((y) => { if (gzOfYear(y) === lunar.yearGz) lunarYear = y; });
        if (lunarYear == null) add('error', '農曆年份', '只辨識到干支年「' + lunar.yearGz + '」，每 60 年重複一次，無法確定是哪一年；請在文字補上西元或民國年');
        else add('info', '農曆年份', '干支年「' + lunar.yearGz + '」依國曆推定為 ' + lunarYear + ' 年');
      }
      if (lunarYear != null) {
        if (lunar.yearGz && gzOfYear(lunarYear) !== lunar.yearGz) {
          add('warn', '農曆年份', '農曆 ' + lunarYear + ' 年是' + gzOfYear(lunarYear) + '年，但截圖寫「' + lunar.yearGz + '」：年份或干支可能看錯');
        }
        const leapM = Z.leapMonthOf(lunarYear);
        const days = Z.daysInLunarMonth(lunarYear, lunar.month, lunar.leap);
        if (lunar.leap && leapM !== lunar.month) {
          add('error', '閏月', '農曆 ' + lunarYear + ' 年沒有閏' + lunar.month + '月（' + (leapM == null ? '該年無閏月' : '該年閏' + leapM + '月') + '），請核對原圖');
        } else if (lunar.day > days) {
          add('error', '農曆日期', '農曆 ' + lunarYear + ' 年' + (lunar.leap ? '閏' : '') + lunar.month + '月只有 ' + days + ' 天，沒有 ' + lunar.day + ' 日');
        } else {
          lunarSolar = Z.solarFromLunar(lunarYear, lunar.month, lunar.day, lunar.leap);
          if (lunar.leap) add('info', '閏月', '辨識到閏' + lunar.month + '月，已依閏月換算');
        }
      }
    }

    // ── 時間與時辰
    const ck = r.clock ? r.clock.value : null;
    const late = opts.lateZi != null ? !!opts.lateZi : r.lateZi;
    let hour = null, minute = null;
    if (opts.hourZhi != null) {
      if (ck && Z.hourZhi(ck[0]) === opts.hourZhi) [hour, minute] = ck;
      else { hour = representativeHour(opts.hourZhi, late); minute = 0; }
    } else {
      const zhi = r.hourZhi ? r.hourZhi.value : null;
      if (ck && zhi != null) {
        if (Z.hourZhi(ck[0]) === zhi) {
          [hour, minute] = ck;
          add('ok', '出生時間', hm(ck[0], ck[1]) + ' 與' + zhiName(zhi) + '一致');
        } else {
          hour = representativeHour(zhi, late); minute = 0;
          add('warn', '出生時間', '時間 ' + hm(ck[0], ck[1]) + ' 屬' + zhiName(Z.hourZhi(ck[0])) + '，但截圖寫' + zhiName(zhi) +
            '：他家可能已校正真太陽時或夏令時。預設採用截圖的' + zhiName(zhi) + '（' + hm(hour, 0) + '）');
        }
      } else if (ck) {
        [hour, minute] = ck;
      } else if (zhi != null) {
        hour = representativeHour(zhi, late); minute = 0;
        add('info', '出生時間', zhi === 0 && !late
          ? '只辨識到子時，以當天 00:00 排盤；若是晚子時（23:00 後）請改選「晚子時」'
          : '只辨識到' + (late ? '晚子' : ZHI[zhi]) + '時，以 ' + hm(hour, 0) + ' 排盤；若有精確分鐘或要算真太陽時請自行調整');
      }
    }
    if (hour === 23 && lunar) {
      add('info', '晚子時', '晚子時（23:00 後）各家換日規則不同：本 App 依「門派設定」的晚子時規則處理，截圖的農曆日期可能已算到隔天');
    }

    // ── 國農曆交叉驗算
    const date = solar || lunarSolar;
    if (solar && lunarSolar) {
      const diff = Math.round((Date.UTC(lunarSolar.y, lunarSolar.m - 1, lunarSolar.d) - Date.UTC(solar.y, solar.m - 1, solar.d)) / 86400000);
      if (diff === 0) add('ok', '國農曆驗算', '國曆 ' + ymd(solar) + ' 與農曆 ' + lunarLabel(lunar) + ' 相符');
      else if (diff === 1 && (hour === 23 || late)) add('info', '國農曆驗算', '截圖把晚子時算到隔天的農曆日期，屬門派規則差異，不是看錯');
      else {
        const l = Z.toLunar(solar);
        const expected = lunarLabel({ year: l.year, month: l.month, day: l.day, leap: l.isLeap });
        if (l.year === lunarYear && l.month === lunar.month && l.day === lunar.day && l.isLeap !== lunar.leap) {
          add('warn', '國農曆驗算', '國曆 ' + ymd(solar) + ' 換算是農曆 ' + expected + '，截圖' + (l.isLeap ? '少了' : '多了') + '「閏」字：多半是漏看或軟體沒印出，以國曆為準');
        } else {
          add('error', '國農曆驗算', '國曆 ' + ymd(solar) + ' 換算是農曆 ' + expected + '，但截圖寫農曆 ' + lunarLabel(lunar) +
            '（換算國曆為 ' + ymd(lunarSolar) + '）：有數字看錯，請對照原圖修正文字');
        }
      }
    } else if (!solar && lunarSolar) {
      add('info', '日期', '由農曆 ' + lunarLabel(lunar) + ' 換算國曆 ' + ymd(lunarSolar));
    }
    if (!date && !lunar) add('error', '日期', '沒有辨識到出生日期');

    // ── 性別
    const gender = opts.gender || (r.gender ? r.gender.value : null);
    if (!gender) add('error', '性別', '沒有辨識到性別，請選擇');
    else if (!opts.gender && r.gender.inferred) add('warn', '性別', '只從文中孤立的「' + gender + '」字推測為' + gender + '命，請確認');

    // ── 盤面反向驗證
    let candidates = [], verified = false;
    if (date && observedCount(r) === 0) {
      add('info', '盤面驗證', '文字中沒有五行局、命主身主或命宮干支，無法用盤面反向驗證；建議連同中宮一起辨識');
    } else if (date) {
      const mismatches = (s, h, mi) => compare(Z.chartFromSolar({ y: date.y, m: date.m, d: date.d, h, mi }, gender || '男', s), r, !!gender);
      const scan = () => { const out = []; for (let z = 0; z < 12; z++) if (!mismatches(sch, representativeHour(z), 0).length) out.push(z); return out; };
      if (hour != null) {
        const miss = mismatches(sch, hour, minute);
        if (!miss.length) {
          verified = true;
          add('ok', '盤面驗證', '本 App 排出的盤與截圖的' + observedNames(r) + '一致');
        } else {
          miss.forEach((m) => add('error', '盤面驗證', m));
          const hint = schoolVariant(sch, hour, (s) => !mismatches(s, hour, minute).length, date);
          if (hint) add('warn', '門派差異', hint);
          else {
            candidates = scan();
            const cur = Z.hourZhi(hour);
            if (candidates.length && !candidates.includes(cur)) {
              add('warn', '時辰反推', '與截圖盤面相符的是' + candidates.map(zhiName).join('、') + '：可能時辰看錯，或他家已校正真太陽時');
            } else if (!candidates.length) {
              add('warn', '時辰反推', '這一天沒有任何時辰排得出與截圖相同的盤：日期可能看錯');
            }
          }
        }
      } else {
        candidates = scan();
        if (candidates.length === 1) {
          hour = representativeHour(candidates[0]); minute = 0; verified = true;
          add('warn', '時辰反推', '沒有辨識到時辰；依截圖盤面只有' + zhiName(candidates[0]) + '相符，暫以 ' + hm(hour, 0) + ' 排盤，請確認');
        } else {
          add(candidates.length ? 'info' : 'warn', '時辰反推', candidates.length
            ? '沒有辨識到時辰；依截圖盤面反推可能的時辰：' + candidates.map(zhiName).join('、')
            : '沒有辨識到時辰，且這一天沒有任何時辰排得出與截圖相同的盤');
        }
      }
    }
    if (hour == null) add('error', '出生時間', '沒有辨識到出生時間或時辰，請選擇時辰');

    const ready = !!(date && hour != null && gender);
    return { date, hour, minute, gender, checks, candidateZhi: candidates, verified, ready, hasErrors: checks.some((c) => c.level === 'error') };
  }

  // ------------------------------------------------------------ 畫面
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const LEVEL_STYLE = { ok: ['✔', '#2e7d32'], info: ['ℹ', '#1565c0'], warn: ['⚠', '#e65100'], error: ['✖', '#c62828'] };

  /**
   * 開啟匯入視窗。opts：{ school, onApply({date:'YYYY-MM-DD', time:'HH:MM', gender, name, verified}) }
   * 沒給 onApply 時直接填入表單（#date／#time／#gender），出生地改為不校正，並送出排盤。
   */
  function openModal(opts) {
    opts = opts || {};
    if (typeof document === 'undefined') return null;
    let modal = document.getElementById('chartOcrModal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'chartOcrModal';
      modal.className = 'companion-modal';
      document.body.appendChild(modal);
    }
    const st = { gender: null, zhi: null, lateZi: false, reading: null, res: null, image: null, ai: null, aiBusy: false, aiMessage: null, aiAbort: null };
    modal.innerHTML = `
      <div class="modal-backdrop"></div>
      <div class="modal-content" style="max-width:560px;padding:16px;max-height:90vh;overflow:auto;">
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
          <h3 style="margin:0;font-size:16px;">🧾 他家命盤匯入</h3>
          <button type="button" data-act="close" style="border:0;background:none;font-size:16px;cursor:pointer;color:var(--ink);">✕</button>
        </div>
        <div style="font-size:12px;color:var(--muted);margin-bottom:8px;line-height:1.5;">
          貼上其他排盤軟體的生辰文字（例如中宮資料），或選一張截圖交給 AI 照抄（也可以直接貼上或拖進截圖）。連同五行局、命主身主、命宮干支一起辨識，可以用本 App 排出的盤反過來驗證有沒有看錯。
        </div>
        <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:6px;">
          <label class="pchip" style="cursor:pointer;">🖼️ 選擇截圖<input type="file" id="coFile" accept="image/*" style="display:none"></label>
          <label class="pchip" style="cursor:pointer;">📷 拍照<input type="file" id="coCamera" accept="image/*" capture="environment" style="display:none"></label>
        </div>
        <div id="coImg"></div>
        <textarea id="coText" rows="5" placeholder="陽曆：1990年7月12日 04:56&#10;農曆：庚午年閏五月二十日 寅時&#10;陽男　金四局　命主：武曲　身主：火星"
          style="width:100%;box-sizing:border-box;padding:8px;border:1px solid var(--line);border-radius:8px;font-size:13px;line-height:1.5;background:var(--card-bg,#fff);color:var(--ink);"></textarea>
        <div style="display:flex;gap:6px;margin:6px 0 10px;">
          <button type="button" id="coPaste" class="pchip">📋 貼上剪貼簿</button>
          <button type="button" id="coSample" class="pchip">範例</button>
          <button type="button" id="coClear" class="pchip" style="margin-left:auto;">清除</button>
        </div>
        <div id="coOut" style="font-size:13px;line-height:1.55;"><div style="text-align:center;color:var(--muted);padding:12px;">貼上文字後會即時顯示辨識結果與驗證</div></div>
        <div style="display:flex;gap:8px;justify-content:flex-end;margin-top:12px;">
          <button type="button" data-act="close" style="padding:8px 14px;border:1px solid var(--line);border-radius:8px;background:none;color:var(--ink);cursor:pointer;">取消</button>
          <button type="button" id="coApply" disabled style="padding:8px 16px;border-radius:8px;border:0;background:#ccc;color:#fff;font-weight:700;">套用排盤</button>
        </div>
      </div>`;
    modal.style.display = 'flex';
    const $ = (sel) => modal.querySelector(sel);
    const ta = $('#coText'), out = $('#coOut'), apply = $('#coApply');

    function row(label, value, inferred) {
      const [tag, color] = value == null ? ['缺少', '#757575'] : inferred ? ['推測', '#e65100'] : ['讀到', '#2e7d32'];
      return '<div style="display:flex;gap:8px;align-items:center;padding:1px 0;"><span style="width:56px;color:var(--muted);font-size:12px;">' + label +
        '</span><b style="flex:1;">' + esc(value == null ? '—' : value) + '</b><span style="font-size:11px;padding:0 6px;border:1px solid ' + color +
        ';color:' + color + ';border-radius:4px;">' + tag + '</span></div>';
    }

    function render() {
      const r = st.reading, res = st.res;
      if (!r) {
        out.innerHTML = '<div style="text-align:center;color:var(--muted);padding:12px;">貼上文字後會即時顯示辨識結果與驗證</div>';
      } else {
        const observed = [r.yearGz && '年 ' + r.yearGz, r.bureau, r.mingZhu && '命主 ' + r.mingZhu, r.shenZhu && '身主 ' + r.shenZhu,
          r.mingZhi != null && '命宮在' + ZHI[r.mingZhi], r.shenZhi != null && '身宮在' + ZHI[r.shenZhi]].filter(Boolean);
        const other = [r.name && '姓名 ' + r.name, r.place && '出生地 ' + r.place].filter(Boolean);
        let h = '<div style="font-weight:700;margin-bottom:2px;">辨識結果</div>' +
          row('國曆', r.solar ? ymd(r.solar.value) : null, r.solar && r.solar.inferred) +
          row('農曆', r.lunar ? lunarLabel(r.lunar.value) : null, r.lunar && r.lunar.inferred) +
          row('時間', r.clock ? hm(r.clock.value[0], r.clock.value[1]) : null) +
          row('時辰', r.hourZhi ? (r.lateZi ? '晚子' : ZHI[r.hourZhi.value]) + '時' : null) +
          row('性別', r.gender ? (r.yinYang || '') + r.gender.value : null, r.gender && r.gender.inferred) +
          row('盤面', observed.length ? observed.join('、') : null) +
          (Object.keys(r.palaceMainStars || {}).length ? row('各宮主星', 'AI 讀到 ' + Object.keys(r.palaceMainStars).length + ' 宮、' +
            Object.values(r.palaceMainStars).reduce((n, l) => n + l.length, 0) + ' 顆主星（用來比對整張盤）') : '') +
          (other.length ? row('其他', other.join('、')) : '');
        h += '<div style="display:flex;flex-wrap:wrap;gap:6px;align-items:center;margin:10px 0 4px;padding-top:8px;border-top:1px solid var(--line);">性別 ' +
          ['男', '女'].map((g) => '<button type="button" class="pchip' + (res.gender === g ? ' on' : '') + '" data-gender="' + g + '"' +
            (res.gender === g ? ' style="background:#673ab7;color:#fff;"' : '') + '>' + g + '</button>').join('') +
          '<span style="margin-left:10px;">時辰</span> <select id="coHour"><option value="">依文字</option>' +
          ZHI.split('').map((z, i) => '<option value="' + i + '"' + (st.zhi === i ? ' selected' : '') + '>' + z + '時</option>').join('') + '</select>' +
          (st.zhi === 0 ? ' <label style="font-size:12px;"><input type="checkbox" id="coLate"' + (st.lateZi ? ' checked' : '') + '> 晚子時（23:00 後）</label>' : '') +
          '</div>';
        if (res.candidateZhi.length) {
          h += '<div style="font-size:12px;margin-bottom:4px;">盤面反推相符：' + res.candidateZhi.map((z) =>
            '<button type="button" class="pchip" data-cand="' + z + '">' + ZHI[z] + '時</button>').join(' ') + '</div>';
        }
        h += res.checks.map((c) => {
          const [icon, color] = LEVEL_STYLE[c.level];
          return '<div style="display:flex;gap:6px;padding:2px 0;"><span style="color:' + color + ';">' + icon + '</span><span><b style="color:' + color + ';">' +
            esc(c.title) + '：</b>' + esc(c.message) + '</span></div>';
        }).join('');
        if (res.ready) {
          h += '<div style="font-weight:700;margin-top:8px;">將以國曆 ' + ymd(res.date) + ' ' + hm(res.hour, res.minute) + ' ' + res.gender +
            '命排盤（不校正真太陽時，與他家盤時辰一致）</div>';
        }
        out.innerHTML = h;
        out.querySelectorAll('[data-gender]').forEach((b) => { b.onclick = () => { st.gender = b.getAttribute('data-gender'); update(); }; });
        out.querySelectorAll('[data-cand]').forEach((b) => { b.onclick = () => { st.zhi = +b.getAttribute('data-cand'); update(); }; });
        const sel = out.querySelector('#coHour');
        if (sel) sel.onchange = () => { st.zhi = sel.value === '' ? null : +sel.value; update(); };
        const lateBox = out.querySelector('#coLate');
        if (lateBox) lateBox.onchange = () => { st.lateZi = lateBox.checked; update(); };
      }
      const res2 = st.res;
      const ok = !!(res2 && res2.ready);
      apply.disabled = !ok;
      apply.style.background = !ok ? '#ccc' : res2.hasErrors ? '#e65100' : '#2e7d32';
      apply.style.cursor = ok ? 'pointer' : 'not-allowed';
      apply.textContent = res2 && res2.hasErrors ? '仍要套用' : '套用排盤';
    }

    function update() {
      const text = ta.value;
      if (!text.trim() && !st.ai) { st.reading = st.res = null; render(); return; }
      st.reading = parse(text);
      if (st.ai) st.reading = withAi(st.reading, st.ai);
      st.res = resolve(st.reading, { school: opts.school, gender: st.gender, hourZhi: st.zhi, lateZi: st.zhi === 0 ? st.lateZi : null });
      render();
    }

    // ── 截圖：縮圖、送去哪家 AI、用 AI 辨識
    const imgBox = $('#coImg');
    function renderImage() {
      if (!st.image) { imgBox.innerHTML = ''; return; }
      const ai = opts.ai, P = providers();
      const problem = !ai ? '還沒設定 AI 服務' : P.problem(ai);
      const prov = ai ? P.byId(ai.provider) : null;
      const noVision = prov && !prov.supportsVision;
      const info = problem
        ? '還沒設定 AI 服務：請先到「AI 助教 → AI 智能問答」填好金鑰，或改用貼上文字。'
        : noVision ? '目前選的 ' + prov.label + ' 不收圖片，請到 AI 助教改選支援看圖的服務（如 OpenAI、Claude、Gemini、OpenRouter 等）。'
          : '按下後圖片會送到 ' + prov.label + '（' + P.settings(ai).resolvedModel + '）照抄文字；送出前已縮小並去除拍攝位置等中繼資料。';
      imgBox.innerHTML = '<div style="display:flex;gap:10px;border:1px solid var(--line);border-radius:8px;padding:8px;margin-bottom:8px;">' +
        '<img id="coThumb" src="' + st.image.url + '" alt="截圖" style="max-height:120px;max-width:40%;object-fit:contain;border-radius:4px;">' +
        '<div style="flex:1;font-size:12px;line-height:1.5;"><div style="color:var(--muted);">截圖 ' + st.image.width + '×' + st.image.height + '</div>' +
        '<div>' + esc(info) + '</div><div style="margin-top:6px;display:flex;gap:6px;flex-wrap:wrap;">' +
        '<button type="button" class="pchip" id="coAi"' + (st.aiBusy || noVision ? ' disabled' : '') + '>' + (st.aiBusy ? '辨識中…' : st.ai ? '✨ 重新辨識' : '✨ 用 AI 辨識') + '</button>' +
        '<button type="button" class="pchip" id="coImgClear">移除截圖</button></div>' +
        (st.aiMessage ? '<div id="coAiMsg" style="color:#c62828;margin-top:4px;">' + esc(st.aiMessage) + '</div>'
          : st.ai ? '<div style="color:#2e7d32;margin-top:4px;">已把 AI 照抄的生辰文字填入上方，可直接修改；各宮主星會用來比對整張盤。</div>' : '') +
        '</div></div>';
      imgBox.querySelector('#coAi').onclick = recognize;
      imgBox.querySelector('#coImgClear').onclick = clearImage;
    }
    async function loadImage(file) {
      if (!file || !/^image\//.test(file.type || 'image/')) return false;
      try {
        st.image = await prepareImage(file);
        st.ai = null; st.aiMessage = null;
      } catch (e) {
        st.image = null; st.aiMessage = null;
        imgBox.innerHTML = '<p class="meta" style="color:#c62828">' + esc(e && e.message ? e.message : e) + '</p>';
        return false;
      }
      renderImage(); update();
      return true;
    }
    function clearImage() {
      if (st.aiAbort) st.aiAbort.abort();
      Object.assign(st, { image: null, ai: null, aiBusy: false, aiMessage: null, aiAbort: null });
      renderImage(); update();
    }
    async function recognize() {
      if (!st.image || st.aiBusy) return;
      const ai = opts.ai, P = providers();
      const problem = !ai ? '請先到「AI 助教 → AI 智能問答」設定 AI 服務與金鑰' : P.problem(ai);
      if (problem) { st.aiMessage = problem; renderImage(); return; }
      const abort = new AbortController();
      Object.assign(st, { aiBusy: true, aiMessage: null, aiAbort: abort });
      renderImage();
      const reply = await P.chat(ai, [{ role: 'user', text: AI_PROMPT, images: [{ mimeType: st.image.mimeType, data: st.image.data }] }],
        { json: true, temperature: 0, maxTokens: 4096, timeoutMs: 120000, signal: abort.signal, fetch: opts.fetch });
      if (st.aiAbort !== abort) return;
      let parsed = null, message = null;
      if (reply.error) message = reply.text;
      else {
        try {
          parsed = parseAiJson(reply.text);
          if (!parsed.center && !Object.keys(parsed.palaceMainStars).length) {
            message = parsed.unreadable ? 'AI 沒有讀到命盤：' + parsed.unreadable : 'AI 沒有讀到命盤資料，請換一張較清楚的截圖';
            parsed = null;
          }
        } catch (e) {
          message = e.message + '；AI 回覆：' + (reply.text.length > 200 ? reply.text.slice(0, 200) + '…' : reply.text);
        }
      }
      Object.assign(st, { aiBusy: false, aiAbort: null, aiMessage: message });
      if (parsed) { st.ai = parsed; if (parsed.center) ta.value = parsed.center; }
      renderImage(); update();
    }
    for (const id of ['#coFile', '#coCamera']) {
      const input = $(id);
      input.onchange = async () => { const f = input.files && input.files[0]; input.value = ''; if (f) await loadImage(f); };
    }
    // 貼上：剪貼簿只有圖片（沒有文字）時當作截圖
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
    content.addEventListener('drop', (e) => {
      const f = e.dataTransfer && [...(e.dataTransfer.files || [])].find((x) => /^image\//.test(x.type));
      if (!f) return;
      e.preventDefault();
      loadImage(f);
    });

    let timer = null;
    ta.oninput = () => { clearTimeout(timer); timer = setTimeout(update, 250); };
    $('#coSample').onclick = () => { ta.value = SAMPLE; update(); };
    $('#coClear').onclick = () => { ta.value = ''; st.gender = null; st.zhi = null; st.lateZi = false; clearImage(); };
    $('#coPaste').onclick = async () => {
      try {
        const t = navigator.clipboard && navigator.clipboard.readText ? await navigator.clipboard.readText() : '';
        if (t && t.trim()) { ta.value = t; update(); } else ta.focus();
      } catch (_) { ta.focus(); } // 瀏覽器不允許讀剪貼簿時，讓使用者直接長按貼上
    };
    const close = () => { clearTimeout(timer); if (st.aiAbort) st.aiAbort.abort(); modal.style.display = 'none'; };
    modal.querySelectorAll('[data-act="close"]').forEach((b) => { b.onclick = close; });
    $('.modal-backdrop').onclick = close;
    apply.onclick = () => {
      const res = st.res;
      if (!res || !res.ready) return;
      const result = { date: ymd(res.date), time: hm(res.hour, res.minute), gender: res.gender, name: st.reading.name, verified: res.verified };
      close();
      if (typeof opts.onApply === 'function') { opts.onApply(result); return; }
      const set = (id, v) => { const el = document.getElementById(id); if (el) el.value = v; };
      set('date', result.date); set('time', result.time); set('gender', result.gender); set('place', '');
      const form = document.getElementById('form');
      if (form) {
        if (typeof form.requestSubmit === 'function') form.requestSubmit();
        else form.dispatchEvent(new Event('submit'));
      }
    };
    if (opts.initialText) { ta.value = opts.initialText; update(); }
    return { modal, update, state: st, loadImage, recognize };
  }

  return { normalize, parse, resolve, observedCount, gzOfYear, representativeHour, lunarMonthName, lunarDayName, lunarLabel, SAMPLE,
    AI_PROMPT, parseAiJson, withAi, prepareImage, openModal };
});
