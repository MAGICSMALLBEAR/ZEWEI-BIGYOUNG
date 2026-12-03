// mobile/voice_birth.js - 紫微斗數語音與口語自然語言生辰解析器 (Web PWA & Node)
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    const Z = require('./ziwei.js');
    module.exports = factory(Z);
  } else {
    root.VoiceBirth = factory(root.Ziwei);
  }
})(typeof self !== 'undefined' ? self : this, function (Ziwei) {
  'use strict';

  const CN_DIGITS = {
    '零': 0, '〇': 0, 'O': 0, 'o': 0, '0': 0,
    '一': 1, '壹': 1, '1': 1,
    '二': 2, '貳': 2, '兩': 2, '2': 2,
    '三': 3, '參': 3, '3': 3,
    '四': 4, '肆': 4, '4': 4,
    '五': 5, '伍': 5, '5': 5,
    '六': 6, '陸': 6, '6': 6,
    '七': 7, '柒': 7, '7': 7,
    '八': 8, '捌': 8, '8': 8,
    '九': 9, '玖': 9, '9': 9
  };

  // 依序比對：較長的「早子／夜子／晚子」須排在「子」前面。
  // 單說「子時」排當天 0 點：若排 23 點，門派設「晚子時隔日」時日期會多跳一天。
  const ZHI_HOURS = {
    '早子': 0, '夜子': 23, '晚子': 23, '子': 0, '丑': 2, '寅': 4, '卯': 6, '辰': 8,
    '巳': 10, '午': 12, '未': 14, '申': 16, '酉': 18, '戌': 20,
    '亥': 22
  };

  const EN_MONTHS = {
    'january': 1, 'jan': 1, 'february': 2, 'feb': 2, 'march': 3, 'mar': 3,
    'april': 4, 'apr': 4, 'may': 5, 'june': 6, 'jun': 6, 'july': 7, 'jul': 7,
    'august': 8, 'aug': 8, 'september': 9, 'sep': 9, 'sept': 9,
    'october': 10, 'oct': 10, 'november': 11, 'nov': 11, 'december': 12, 'dec': 12
  };

  function parseChineseNumber(s) {
    if (!s) return null;
    const str = String(s).trim();
    if (!isNaN(str) && /^\d+$/.test(str)) {
      return parseInt(str, 10);
    }
    if (str.startsWith('廿') || str.startsWith('念')) {
      const sub = str.slice(1);
      return 20 + (sub ? (CN_DIGITS[sub] || 0) : 0);
    }
    if (str.startsWith('卅')) {
      const sub = str.slice(1);
      return 30 + (sub ? (CN_DIGITS[sub] || 0) : 0);
    }
    if (str === '十') return 10;
    if (str.startsWith('十')) {
      const sub = str.slice(1);
      return 10 + (CN_DIGITS[sub] || 0);
    }
    if (str.includes('十')) {
      const parts = str.split('十');
      const ten = CN_DIGITS[parts[0]] || 1;
      const one = parts[1] ? (CN_DIGITS[parts[1]] || 0) : 0;
      return ten * 10 + one;
    }
    if (str.includes('百')) {
      const parts = str.split('百');
      const b = CN_DIGITS[parts[0]] || 1;
      const rest = parts[1] ? parseChineseNumber(parts[1]) : 0;
      return b * 100 + (rest || 0);
    }
    let val = 0;
    for (let i = 0; i < str.length; i++) {
      const d = CN_DIGITS[str[i]];
      if (d !== undefined) val = val * 10 + d;
    }
    return val || null;
  }

  function parseChineseYearDigits(s) {
    let y = 0;
    for (let i = 0; i < s.length; i++) {
      const d = CN_DIGITS[s[i]];
      if (d !== undefined) y = y * 10 + d;
      else return null;
    }
    return y >= 1600 && y <= 2600 ? y : null;
  }

  function detectEnglish(s) {
    const lower = s.toLowerCase();
    for (const m of Object.keys(EN_MONTHS)) {
      if (new RegExp('\\b' + m + '\\b').test(lower)) return true;
    }
    if (/\b(am|pm|a\.m\.|p\.m\.|male|female|born|o'clock|boy|girl|man|woman|hour|year)\b/.test(lower)) {
      return true;
    }
    return /[a-zA-Z]{3,}/.test(s);
  }

  function detectTaiwanese(s) {
    const twWords = [
      '千九百', '頂晡', '下晡', '頂晝', '下晝', '中晝', '日晝', '暗暝', '暗時', '半暝',
      '透早', '早起', '查埔', '查某', '查甫', '查母', '查富', '柴埔', '後生', '細妹', '點鐘'
    ];
    return twWords.some((w) => s.includes(w));
  }

  // 提取年
  function extractYear(raw) {
    const isoMatch = raw.match(/\b(19\d{2}|20\d{2})[-/.]\d{1,2}[-/.]\d{1,2}\b/);
    if (isoMatch) return parseInt(isoMatch[1], 10);

    const rocMatch = raw.match(/民國\s*([0-9零一二三四五六七八九十兩百]+)\s*年?/);
    if (rocMatch) {
      const rocY = parseChineseNumber(rocMatch[1]);
      if (rocY != null) return 1911 + rocY;
    }

    if (raw.includes('千九百')) {
      const after = raw.slice(raw.indexOf('千九百') + 3);
      const mYear = after.match(/^([零一二三四五六七八九十兩0-9]{1,4})\s*年/);
      if (mYear) {
        const subY = parseChineseNumber(mYear[1]);
        if (subY != null) return 1900 + (subY >= 1900 ? subY - 1900 : subY);
      }
      const mNoYear = after.match(/^([零一二三四五六七八九十兩0-9]{1,4})(?=\s*[月號日上下透暗半中早點分男女查]|$)/);
      if (mNoYear) {
        const subY = parseChineseNumber(mNoYear[1]);
        if (subY != null) return 1900 + (subY >= 1900 ? subY - 1900 : subY);
      }
    }

    const twoKMatch = raw.match(/[兩二]千\s*([零〇0-9一二三四五六七八九十兩]*)\s*年?/);
    if (twoKMatch) {
      const sub = twoKMatch[1];
      if (!sub) return 2000;
      const subY = parseChineseNumber(sub);
      return subY != null ? 2000 + subY : 2000;
    }

    const xyMatch = raw.match(/西元\s*([12][0-9]{3})\s*年?/);
    if (xyMatch) return parseInt(xyMatch[1], 10);

    const y4Match = raw.match(/([12][0-9]{3})\s*年?/);
    if (y4Match) return parseInt(y4Match[1], 10);

    const cn4Match = raw.match(/([一二12][零〇O0一二三四五六七八九]{3})\s*年?/);
    if (cn4Match) {
      const parsed = parseChineseYearDigits(cn4Match[1]);
      if (parsed) return parsed;
    }

    const y2Match = raw.match(/(?:^|[^\d])([4-9][0-9]|10[0-9])\s*年/);
    if (y2Match) {
      const rocY = parseInt(y2Match[1], 10);
      if (!isNaN(rocY)) return 1911 + rocY;
    }

    return null;
  }

  // 提取月
  function extractMonth(raw) {
    const isoMatch = raw.match(/\b[12][0-9]{3}[-/.](\d{1,2})[-/.]\d{1,2}\b/);
    if (isoMatch) return parseInt(isoMatch[1], 10);

    const mMatch = raw.match(/([0-9零一二三四五六七八九十兩]+)\s*月/);
    if (mMatch) return parseChineseNumber(mMatch[1]);
    if (raw.includes('正月')) return 1;
    if (raw.includes('臘月')) return 12;
    if (raw.includes('冬月')) return 11;
    return null;
  }

  // 提取日
  function extractDay(raw) {
    const isoMatch = raw.match(/\b[12][0-9]{3}[-/.]\d{1,2}[-/.](\d{1,2})\b/);
    if (isoMatch) return parseInt(isoMatch[1], 10);

    const dMatch = raw.match(/([0-9零一二三四五六七八九十廿念卅兩]+)\s*[日號号]/);
    if (dMatch) return parseChineseNumber(dMatch[1]);

    const chuMatch = raw.match(/初\s*([一二三四五六七八九十1-9])/);
    if (chuMatch) return parseChineseNumber(chuMatch[1]);

    const afterMonthMatch = raw.match(/月\s*([0-9零一二三四五六七八九十廿念卅兩]{1,3})(?=\s*[$^\s上下透暗半中早點分男女查子丑寅卯辰巳午未申酉戌亥時]|$) /);
    if (afterMonthMatch) {
      const val = parseChineseNumber(afterMonthMatch[1]);
      if (val != null && val >= 1 && val <= 31) return val;
    }
    // 也能匹配無空格的時辰，例如「八月十五午時」
    const afterMonthMatchDirect = raw.match(/月\s*([0-9零一二三四五六七八九十廿念卅兩]{1,3})(?=[上下透暗半中早點分男女查子丑寅卯辰巳午未申酉戌亥時]|$)/);
    if (afterMonthMatchDirect) {
      const val = parseChineseNumber(afterMonthMatchDirect[1]);
      if (val != null && val >= 1 && val <= 31) return val;
    }
    return null;
  }

  // 提取性別
  function extractGender(s) {
    const lower = s.toLowerCase();
    if (s.includes('女') || s.includes('陰女') || s.includes('坤造') || s.includes('小姐') ||
        s.includes('妹') || s.includes('姐') || s.includes('查某') || s.includes('查母') ||
        lower.includes('female') || lower.includes('girl') || lower.includes('woman')) {
      return '女';
    }
    return '男';
  }

  // 提取時辰 (國語/台語)
  function extractTime(s) {
    for (const [zhi, hr] of Object.entries(ZHI_HOURS)) {
      if (s.includes(zhi + '時')) return [hr, 0];
    }
    const isPM = s.includes('下午') || s.includes('晚上') || s.includes('傍晚') ||
                 s.includes('下晡') || s.includes('暗時') || s.includes('下晝') || s.includes('暗暝');
    const isEarly = s.includes('凌晨') || s.includes('清晨') || s.includes('早上') ||
                    s.includes('上午') || s.includes('透早') || s.includes('頂晡') || s.includes('頂晝');

    const colonMatch = s.match(/\b([01]?\d|2[0-3])[:.]([0-5]\d)\s*(am|pm|a\.m\.|p\.m\.)?\b/i);
    if (colonMatch) {
      let h = parseInt(colonMatch[1], 10);
      let m = parseInt(colonMatch[2], 10);
      const ampm = colonMatch[3] ? colonMatch[3].toLowerCase().replace(/\./g, '') : null;
      if (ampm === 'pm' && h < 12) h += 12;
      if (ampm === 'am' && h === 12) h = 0;
      if (isPM && h < 12) h += 12;
      if (isEarly && h === 12) h = 0;
      return [Math.max(0, Math.min(23, h)), Math.max(0, Math.min(59, m))];
    }

    const timeMatch = s.match(/([0-9零一二三四五六七八九十兩]+)\s*[點点時:]\s*([0-9零一二三四五六七八九十兩半]+)?\s*分?/);
    if (timeMatch) {
      let h = parseChineseNumber(timeMatch[1]) || 12;
      let m = 0;
      if (timeMatch[2]) {
        if (timeMatch[2].includes('半')) m = 30;
        else m = parseChineseNumber(timeMatch[2]) || 0;
      }
      if (isPM && h < 12) h += 12;
      if (isEarly && h === 12) h = 0;
      return [Math.max(0, Math.min(23, h)), Math.max(0, Math.min(59, m))];
    }

    return [12, 0];
  }

  // 英文解析
  function parseEnglish(s) {
    const lower = s.trim().toLowerCase();
    const gender = /\b(female|woman|girl|lady|f)\b/.test(lower) ? '女' : '男';

    let year = null, month = null, day = null;
    const isoMatch = lower.match(/\b(19\d{2}|20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b/);
    if (isoMatch) {
      year = parseInt(isoMatch[1], 10);
      month = parseInt(isoMatch[2], 10);
      day = parseInt(isoMatch[3], 10);
    } else {
      const slashMatch = lower.match(/\b(\d{1,2})[-/.](\d{1,2})[-/.](19\d{2}|20\d{2})\b/);
      if (slashMatch) {
        const p1 = parseInt(slashMatch[1], 10);
        const p2 = parseInt(slashMatch[2], 10);
        year = parseInt(slashMatch[3], 10);
        if (p1 > 12 && p2 <= 12) { day = p1; month = p2; }
        else { month = p1; day = p2; }
      }
    }

    if (!month) {
      for (const [k, v] of Object.entries(EN_MONTHS)) {
        if (new RegExp('\\b' + k + '\\b').test(lower)) {
          month = v;
          const afterM = lower.slice(lower.indexOf(k) + k.length).match(/^\s*[-.,]?\s*(\d{1,2})(?:st|nd|rd|th)?\b/);
          if (afterM) day = parseInt(afterM[1], 10);
          break;
        }
      }
    }

    if (!year) {
      const yMatch = lower.match(/\b(19\d{2}|20\d{2})\b/);
      if (yMatch) year = parseInt(yMatch[1], 10);
    }

    let hour = 12, minute = 0;
    const isPM = /\b(pm|p\.m\.|afternoon|evening|night)\b/.test(lower);
    const isAM = /\b(am|a\.m\.|morning)\b/.test(lower);

    const tColon = lower.match(/\b(\d{1,2})[:.](\d{2})(?::\d{2})?\s*(am|pm|a\.m\.|p\.m\.)?\b/);
    if (tColon) {
      hour = parseInt(tColon[1], 10);
      minute = parseInt(tColon[2], 10);
      const ampm = tColon[3] ? tColon[3].replace(/\./g, '') : null;
      if (ampm === 'pm' || isPM) { if (hour < 12) hour += 12; }
      if (ampm === 'am' || isAM) { if (hour === 12) hour = 0; }
    } else {
      const tSimple = lower.match(/\b(\d{1,2})\s*(?:o'clock)?\s*(am|pm|a\.m\.|p\.m\.)\b/);
      if (tSimple) {
        hour = parseInt(tSimple[1], 10);
        const ampm = tSimple[2].replace(/\./g, '');
        if (ampm === 'pm' && hour < 12) hour += 12;
        if (ampm === 'am' && hour === 12) hour = 0;
      }
    }

    return buildResult({
      year, month, day, hour, minute, gender, isLunar: false,
      languageDetected: '英文 (English)', rawText: s
    });
  }

  function buildResult(data) {
    const hasDate = data.year != null && data.month != null && data.day != null;
    const dateOk = hasDate && (!Ziwei || !Ziwei.isValidSolarDate || Ziwei.isValidSolarDate(data.year, data.month, data.day));
    const isValid = dateOk && !data.error;
    const missing = [];
    if (data.year == null) missing.push('出生年');
    if (data.month == null) missing.push('出生月');
    if (data.day == null) missing.push('出生日');

    const mStr = String(data.month || 1).padStart(2, '0');
    const dStr = String(data.day || 1).padStart(2, '0');
    const hStr = String(data.hour ?? 12).padStart(2, '0');
    const minStr = String(data.minute ?? 0).padStart(2, '0');
    const dateStr = `${data.year || '----'}-${mStr}-${dStr}`;
    const timeStr = `${hStr}:${minStr}`;

    let diagnosticMessage = '';
    if (isValid) {
      const typeStr = data.isLunar ? '農曆換算公曆' : '西曆公曆';
      diagnosticMessage = `✓ ${typeStr}：${dateStr}  ${timeStr}  ${data.gender}命`;
    } else if (data.error) {
      diagnosticMessage = data.error;
    } else if (hasDate && !dateOk) {
      diagnosticMessage = `日期不存在或超出 1600–2600 年（${data.year}年${data.month}月${data.day}日），請確認後重試。`;
    } else {
      const captured = [];
      if (data.year != null) captured.push(`${data.year}年`);
      if (data.month != null) captured.push(`${data.month}月`);
      if (data.day != null) captured.push(`${data.day}日`);
      if (data.hour != null) captured.push(timeStr);
      if (data.gender) captured.push(`${data.gender}命`);
      const capStr = captured.length ? `已辨識到：${captured.join('、')}，但` : '';
      diagnosticMessage = `${capStr}缺少【${missing.join('、')}】，請在語句中補齊（例如「1990年7月12日 下午3點 男」）。`;
    }

    return {
      isValid,
      year: data.year,
      month: data.month,
      day: data.day,
      hour: data.hour ?? 12,
      minute: data.minute ?? 0,
      gender: data.gender || '男',
      isLunar: !!data.isLunar,
      languageDetected: data.languageDetected,
      rawText: data.rawText,
      missingFields: missing,
      dateString: isValid ? dateStr : null,
      timeString: timeStr,
      diagnosticMessage,
      summary: diagnosticMessage
    };
  }

  // 主解析函數
  function parse(text, preferredLang = 'auto') {
    const clean = String(text || '').trim();
    if (!clean) {
      return buildResult({ languageDetected: '未知', rawText: text });
    }

    if (preferredLang === 'en' || (preferredLang === 'auto' && detectEnglish(clean))) {
      return parseEnglish(clean);
    }

    const isTw = preferredLang === 'tw' || (preferredLang === 'auto' && detectTaiwanese(clean));
    const isLunar = clean.includes('農曆') || clean.includes('陰曆') || clean.includes('舊曆');
    // 宮名「子女」等詞含「女」但不是性別，判斷前先拿掉
    const gender = extractGender(clean.replace(/子女|男女/g, ''));
    let year = extractYear(clean);
    let month = extractMonth(clean);
    let day = extractDay(clean);
    const [hour, minute] = extractTime(clean);

    // 農曆轉公曆換算
    if (isLunar && year && month && day && Ziwei && Ziwei.solarFromLunar) {
      try {
        const leap = clean.includes('閏') && !!Ziwei.leapMonthOf && Ziwei.leapMonthOf(year) === month;
        const sol = Ziwei.solarFromLunar(year, month, day, leap);
        if (sol && sol.y && sol.m && sol.d) {
          return buildResult({
            year: sol.y, month: sol.m, day: sol.d,
            hour, minute, gender, isLunar: true,
            languageDetected: isTw ? '台語（農曆換算）' : '國語（農曆換算）',
            rawText: clean
          });
        }
      } catch (_) {
        return buildResult({
          year, month, day, hour, minute, gender, isLunar: true,
          error: '農曆日期無效或該年無此閏月，請確認後重試。',
          languageDetected: isTw ? '台語（農曆換算）' : '國語（農曆換算）',
          rawText: clean
        });
      }
    }

    return buildResult({
      year, month, day, hour, minute, gender, isLunar,
      languageDetected: isTw ? '台語（閩南語）' : '國語',
      rawText: clean
    });
  }

  // ---------------------------------------------------------------- UI 互動模組
  function openVoiceBirthModal(onApply) {
    if (typeof document === 'undefined') return;
    let modal = document.getElementById('voiceBirthModal');
    if (!modal) {
      modal = document.createElement('div');
      modal.id = 'voiceBirthModal';
      modal.className = 'companion-modal';
      document.body.appendChild(modal);
    }

    let recognition = null;
    let isListening = false;
    const SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
    const onWindows = /Windows/i.test((typeof navigator !== 'undefined' && navigator.userAgent) || '');
    const winHint = '在 Windows 上也可以點下方文字框後按 <b>Win＋H</b>，用 Windows 內建的語音輸入說出生辰（輸入法要切到中文；台語不支援）。';

    modal.innerHTML = `
      <div class="modal-backdrop"></div>
      <div class="modal-content" style="max-width:440px;padding:16px;">
        <div class="modal-head" style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">
          <h3 style="margin:0;font-size:16px;color:#673ab7;display:flex;align-items:center;gap:6px;">
            <span>🎙️</span><span>語音與口語生辰輸入</span>
          </h3>
          <button type="button" class="modal-close" data-act="close" style="border:0;background:none;font-size:16px;cursor:pointer;">✕</button>
        </div>

        <div style="font-size:12px;color:var(--muted);margin-bottom:10px;line-height:1.4;">
          點擊麥克風說話，或直接貼上口語字句（支援國語、台語、西元/民國、農曆及英文）。
        </div>

        ${SpeechRecognition ? `
          <div style="text-align:center;margin-bottom:12px;">
            <button type="button" id="vbMicBtn" style="padding:10px 18px;border-radius:24px;border:1px solid #673ab7;background:#f3e5f5;color:#4a148c;font-weight:700;font-size:13px;cursor:pointer;display:inline-flex;align-items:center;gap:6px;">
              <span id="vbMicIcon">🎤</span><span id="vbMicText">開始語音說話</span>
            </button>
          </div>
        ` : `
          <div style="font-size:11px;color:var(--muted);padding:4px 8px;background:var(--card-bg,#fff);border:1px solid var(--line);border-radius:6px;margin-bottom:10px;">
            提示：本瀏覽器未支援 Web Speech 語音麥克風，請直接在下方輸入或貼上文字。${onWindows ? '<br>' + winHint : ''}
          </div>
        `}
        ${SpeechRecognition && onWindows ? `<div data-vb="win-hint" style="font-size:11px;color:var(--muted);margin:-4px 0 10px;text-align:center;">${winHint}</div>` : ''}

        <div style="margin-bottom:10px;">
          <textarea id="vbText" rows="3" placeholder="例如：1990年7月12日清晨4點56分男、民國80年五月初五午時女、July 12 1990 4:56 am male" style="width:100%;box-sizing:border-box;padding:8px;border:1px solid var(--line);border-radius:8px;font-size:13px;line-height:1.4;background:var(--card-bg,#fff);color:var(--ink);"></textarea>
        </div>

        <div style="font-size:11px;color:var(--muted);margin-bottom:6px;">快捷範例（點擊測試）：</div>
        <div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:12px;">
          <button type="button" class="vb-example pchip" data-ex="1990年7月12日清晨4點56分男" style="font-size:11px;padding:3px 7px;">1990年7月12日4:56男</button>
          <button type="button" class="vb-example pchip" data-ex="民國80年五月初五午時女" style="font-size:11px;padding:3px 7px;">民國80年五月初五午時女</button>
          <button type="button" class="vb-example pchip" data-ex="農曆1985年八月十五午時男" style="font-size:11px;padding:3px 7px;">農曆1985年八月十五午時男</button>
          <button type="button" class="vb-example pchip" data-ex="July 12 1990 4:56 am male" style="font-size:11px;padding:3px 7px;">July 12 1990 4:56 am male</button>
        </div>

        <!-- 實時狀態 Chips -->
        <div id="vbChips" style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:10px;"></div>

        <!-- 診斷提示與排盤按鈕 -->
        <div id="vbNotice" style="font-size:12px;padding:8px 10px;border-radius:8px;margin-bottom:12px;line-height:1.4;background:#f5f5f5;color:#616161;">
          請在上方說話或輸入生辰資訊...
        </div>

        <div style="display:flex;gap:8px;justify-content:flex-end;">
          <button type="button" data-act="close" style="padding:8px 14px;border:1px solid var(--line);border-radius:8px;background:none;color:var(--ink);cursor:pointer;">取消</button>
          <button type="button" id="vbApplyBtn" disabled style="padding:8px 16px;border-radius:8px;border:0;background:#ccc;color:#fff;font-weight:700;cursor:not-allowed;">請先補齊生辰</button>
        </div>
      </div>
    `;

    modal.style.display = 'flex';

    const ta = modal.querySelector('#vbText');
    const chipsDiv = modal.querySelector('#vbChips');
    const noticeDiv = modal.querySelector('#vbNotice');
    const applyBtn = modal.querySelector('#vbApplyBtn');
    let lastResult = null;

    function updateLive() {
      const q = ta.value;
      const res = parse(q);
      lastResult = res;

      let chipsHtml = '';
      function chip(label, ok) {
        const bg = ok ? '#e8f5e9' : '#ffebee';
        const fg = ok ? '#2e7d32' : '#c62828';
        return `<span style="font-size:11px;padding:2px 8px;border-radius:12px;background:${bg};color:${fg};font-weight:600;">${label}</span>`;
      }

      if (res.year != null) chipsHtml += chip(`${res.year}年 ✓`, true);
      else chipsHtml += chip(`年 ✗`, false);

      if (res.month != null) chipsHtml += chip(`${res.month}月 ✓`, true);
      else chipsHtml += chip(`月 ✗`, false);

      if (res.day != null) chipsHtml += chip(`${res.day}日 ✓`, true);
      else chipsHtml += chip(`日 ✗`, false);

      chipsHtml += chip(`${res.timeString} ✓`, true);
      chipsHtml += chip(`${res.gender}命 ✓`, true);
      if (res.isLunar) chipsHtml += chip(`農曆換算公曆`, true);

      chipsDiv.innerHTML = chipsHtml;
      noticeDiv.textContent = res.diagnosticMessage;

      if (res.isValid) {
        noticeDiv.style.background = '#e8f5e9';
        noticeDiv.style.color = '#1b5e20';
        applyBtn.disabled = false;
        applyBtn.style.background = '#2e7d32';
        applyBtn.style.cursor = 'pointer';
        applyBtn.textContent = '✓ 套用至命盤並排盤';
      } else {
        noticeDiv.style.background = '#fff8e1';
        noticeDiv.style.color = '#e65100';
        applyBtn.disabled = true;
        applyBtn.style.background = '#ccc';
        applyBtn.style.cursor = 'not-allowed';
        applyBtn.textContent = '請先補齊生辰';
      }
    }

    ta.oninput = updateLive;

    modal.querySelectorAll('.vb-example').forEach((btn) => {
      btn.onclick = () => {
        ta.value = btn.getAttribute('data-ex');
        updateLive();
      };
    });

    const micBtn = modal.querySelector('#vbMicBtn');
    if (micBtn && SpeechRecognition) {
      micBtn.onclick = () => {
        if (isListening && recognition) {
          recognition.stop();
          return;
        }
        try {
          recognition = new SpeechRecognition();
          recognition.lang = 'zh-TW';
          recognition.interimResults = true;
          recognition.continuous = false;

          recognition.onstart = () => {
            isListening = true;
            micBtn.style.background = '#ffebee';
            micBtn.style.borderColor = '#c62828';
            micBtn.querySelector('#vbMicIcon').textContent = '🔴';
            micBtn.querySelector('#vbMicText').textContent = '聆聽中...請說出您的生辰';
          };

          recognition.onresult = (e) => {
            let finalTranscript = '';
            for (let i = e.resultIndex; i < e.results.length; ++i) {
              finalTranscript += e.results[i][0].transcript;
            }
            if (finalTranscript) {
              ta.value = finalTranscript;
              updateLive();
            }
          };

          recognition.onerror = () => {
            isListening = false;
            micBtn.style.background = '#f3e5f5';
            micBtn.style.borderColor = '#673ab7';
            micBtn.querySelector('#vbMicIcon').textContent = '🎤';
            micBtn.querySelector('#vbMicText').textContent = '點擊重新錄音';
          };

          recognition.onend = () => {
            isListening = false;
            micBtn.style.background = '#f3e5f5';
            micBtn.style.borderColor = '#673ab7';
            micBtn.querySelector('#vbMicIcon').textContent = '🎤';
            micBtn.querySelector('#vbMicText').textContent = '開始語音說話';
          };

          recognition.start();
        } catch (err) {
          isListening = false;
        }
      };
    }

    applyBtn.onclick = () => {
      if (!lastResult || !lastResult.isValid) return;
      if (typeof onApply === 'function') {
        onApply(lastResult);
      } else {
        const dateInput = document.getElementById('date');
        const timeInput = document.getElementById('time');
        const genderSelect = document.getElementById('gender');
        if (dateInput) dateInput.value = lastResult.dateString;
        if (timeInput) timeInput.value = lastResult.timeString;
        if (genderSelect) genderSelect.value = lastResult.gender;

        const form = document.getElementById('form');
        if (form) {
          if (typeof form.requestSubmit === 'function') form.requestSubmit();
          else form.dispatchEvent(new Event('submit'));
        }
      }
      modal.style.display = 'none';
      if (recognition && isListening) recognition.stop();
    };

    const closeMod = () => {
      modal.style.display = 'none';
      if (recognition && isListening) recognition.stop();
    };
    modal.querySelectorAll('[data-act="close"]').forEach(b => b.onclick = closeMod);
    modal.querySelector('.modal-backdrop').onclick = closeMod;

    // 初次觸發如果輸入框有字
    updateLive();
  }

  return {
    parse,
    parseChineseNumber,
    openVoiceBirthModal
  };
});
