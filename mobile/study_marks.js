// mobile/study_marks.js - 講義書籤與劃線、影片時間筆記（與 flutter_app/lib/study_marks.dart 同規則，app/fixtures/study_marks.json 對跑）
// 存在學習資料（ziwei.learning）：
//   lecture-mark:<冊>:<頁>:<編號>  { kind:'bookmark'|'highlight', book, page, note?, quote?, start?, color?, updatedAt, deleted? }
//   video-note:<集>:<編號>          { episode, seconds, note, updatedAt, deleted? }
// 刪除留下 deleted:true（較新者勝的合併才不會把刪掉的又帶回來）。
(function (root) {
  'use strict';
  const markPrefix = 'lecture-mark:';
  const videoNotePrefix = 'video-note:';
  const colors = ['yellow', 'green', 'pink'];
  const colorNames = { yellow: '黃', green: '綠', pink: '粉' };
  const MAX_NOTE = 1000, MAX_QUOTE = 300, MAX_SECONDS = 36000;

  const isObj = v => v && typeof v === 'object' && !Array.isArray(v);
  const okTime = v => typeof v === 'string' && Number.isFinite(Date.parse(v));
  const okInt = (v, lo, hi) => Number.isSafeInteger(v) && v >= lo && v <= hi;
  const okNote = (v, required) => v === undefined ? !required : typeof v === 'string' && v.length <= MAX_NOTE && (!required || v.trim() !== '');

  function validMark(v) {
    if (!isObj(v) || !okTime(v.updatedAt) || typeof v.book !== 'string' || !v.book || v.book.length > 40 || !okInt(v.page, 0, 100000)) return false;
    if (v.deleted !== undefined && v.deleted !== true) return false;
    if (v.kind === 'bookmark') return okNote(v.note, false);
    if (v.kind !== 'highlight') return false;
    return typeof v.quote === 'string' && v.quote.length >= 1 && v.quote.length <= MAX_QUOTE && okInt(v.start, 0, 10000000) &&
      colors.includes(v.color) && okNote(v.note, false);
  }
  function validVideoNote(v) {
    if (!isObj(v) || !okTime(v.updatedAt) || !okInt(v.episode, 1, 999) || !okInt(v.seconds, 0, MAX_SECONDS)) return false;
    if (v.deleted !== undefined && v.deleted !== true) return false;
    return okNote(v.note, v.deleted !== true);
  }
  /** 這個鍵是否需要檢查格式；回傳 null 表示不是書籤／影片筆記 */
  function validEntry(key, v) {
    if (key.startsWith(markPrefix)) return validMark(v);
    if (key.startsWith(videoNotePrefix)) return validVideoNote(v);
    return null;
  }

  /** 從 hint 附近找 quote：位置吻合 ok、找到別處 moved（取最近的）、找不到 changed */
  function locate(text, quote, hint) {
    if (typeof text !== 'string' || !quote) return { status: 'changed' };
    if (hint >= 0 && hint + quote.length <= text.length && text.slice(hint, hint + quote.length) === quote) return { status: 'ok', start: hint, end: hint + quote.length };
    let best = -1;
    for (let i = text.indexOf(quote); i >= 0; i = text.indexOf(quote, i + 1)) {
      if (best < 0 || Math.abs(i - hint) < Math.abs(best - hint)) best = i;
    }
    return best < 0 ? { status: 'changed' } : { status: 'moved', start: best, end: best + quote.length };
  }

  /** 畫出劃線用的分段：[{text, color}]；color 為 null 是沒劃線。重疊時先開始的優先，後面的從前一段結尾接著畫 */
  function segments(text, marks) {
    const spans = [];
    for (const m of marks || []) {
      if (m.kind !== 'highlight' || m.deleted) continue;
      const at = locate(text, m.quote, m.start);
      if (at.status !== 'changed') spans.push({ start: at.start, end: at.end, color: m.color });
    }
    spans.sort((a, b) => a.start - b.start || b.end - a.end);
    const out = [];
    let pos = 0;
    for (const s of spans) {
      const start = Math.max(s.start, pos);
      if (start >= s.end) continue;
      if (start > pos) out.push({ text: text.slice(pos, start), color: null });
      out.push({ text: text.slice(start, s.end), color: s.color });
      pos = s.end;
    }
    if (pos < text.length || !out.length) out.push({ text: text.slice(pos), color: null });
    return out;
  }

  /** 'm:ss'、'mm:ss'、'h:mm:ss' → 秒；格式不對回傳 null */
  function parseTime(s) {
    const m = /^\s*(?:(\d{1,2}):)?(\d{1,3}):(\d{2})\s*$/.exec(String(s == null ? '' : s));
    if (!m) return null;
    const h = m[1] == null ? 0 : +m[1], mm = +m[2], ss = +m[3];
    if (ss > 59 || (m[1] != null && mm > 59)) return null;
    const total = h * 3600 + mm * 60 + ss;
    return total <= MAX_SECONDS ? total : null;
  }
  const p2 = n => String(n).padStart(2, '0');
  function formatTime(sec) {
    const h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60), s = sec % 60;
    return h ? h + ':' + p2(m) + ':' + p2(s) : p2(m) + ':' + p2(s);
  }

  const live = (learning, prefix, valid) => Object.entries(learning || {})
    .filter(([k, v]) => k.startsWith(prefix) && valid(v) && !v.deleted);
  /** 某一頁的書籤與劃線（劃線依位置排序） */
  function marksOf(learning, book, page) {
    return live(learning, markPrefix, validMark).filter(([, v]) => v.book === book && v.page === +page)
      .sort(([ka, a], [kb, b]) => (a.kind === b.kind ? 0 : a.kind === 'bookmark' ? -1 : 1) || (a.start || 0) - (b.start || 0) || (ka < kb ? -1 : ka > kb ? 1 : 0));
  }
  function allMarks(learning) {
    return live(learning, markPrefix, validMark).sort(([ka, a], [kb, b]) =>
      (a.book < b.book ? -1 : a.book > b.book ? 1 : 0) || a.page - b.page ||
      (a.kind === b.kind ? 0 : a.kind === 'bookmark' ? -1 : 1) || (a.start || 0) - (b.start || 0) || (ka < kb ? -1 : ka > kb ? 1 : 0));
  }
  function videoNotes(learning, episode) {
    return live(learning, videoNotePrefix, validVideoNote).filter(([, v]) => episode == null || v.episode === +episode)
      .sort(([ka, a], [kb, b]) => a.episode - b.episode || a.seconds - b.seconds || (ka < kb ? -1 : ka > kb ? 1 : 0));
  }

  const nowIso = now => (now || new Date()).toISOString();
  const newId = now => (now || new Date()).getTime().toString(36) + Math.random().toString(36).slice(2, 6);
  const bookmarkKey = (book, page) => markPrefix + book + ':' + page + ':bm';
  function bookmark(book, page, note, now) {
    const v = { kind: 'bookmark', book, page: +page, updatedAt: nowIso(now) };
    if (note && String(note).trim()) v.note = String(note).trim();
    return [bookmarkKey(book, page), v];
  }
  /** 新劃線：quote 必須在這一頁的文字裡（取最接近 hint 的位置） */
  function highlight(text, book, page, quote, hint, color, note, now, id) {
    quote = String(quote || '').trim();
    if (!quote) throw new Error('請選取或輸入要劃線的文字');
    if (quote.length > MAX_QUOTE) throw new Error('劃線文字最多 ' + MAX_QUOTE + ' 字');
    const at = locate(text, quote, hint || 0);
    if (at.status === 'changed') throw new Error('這一頁找不到這段文字');
    const v = { kind: 'highlight', book, page: +page, quote, start: at.start, color: colors.includes(color) ? color : 'yellow', updatedAt: nowIso(now) };
    if (note && String(note).trim()) v.note = String(note).trim().slice(0, MAX_NOTE);
    return [markPrefix + book + ':' + page + ':' + (id || newId(now)), v];
  }
  function videoNote(episode, seconds, note, now, id) {
    note = String(note || '').trim();
    if (!note) throw new Error('請輸入筆記');
    if (!okInt(seconds, 0, MAX_SECONDS)) throw new Error('時間格式不正確');
    return [videoNotePrefix + episode + ':' + (id || newId(now)), { episode: +episode, seconds, note: note.slice(0, MAX_NOTE), updatedAt: nowIso(now) }];
  }
  /** 刪除：留下墓碑（只保留定位欄位） */
  function removed(v, now) {
    const keep = v.kind ? { kind: v.kind, book: v.book, page: v.page } : { episode: v.episode, seconds: v.seconds };
    if (v.kind === 'highlight') Object.assign(keep, { quote: v.quote, start: v.start, color: v.color });
    return { ...keep, deleted: true, updatedAt: nowIso(now) };
  }

  /** 跨資料搜尋用的標題與內文；墓碑或其他鍵回傳 null */
  function searchEntry(key, v) {
    const ok = validEntry(key, v);
    if (!ok || v.deleted) return null;
    if (key.startsWith(videoNotePrefix)) {
      return { title: '影片 第 ' + v.episode + ' 集 ' + formatTime(v.seconds), text: v.note, source: { video: v.episode, time: formatTime(v.seconds) } };
    }
    const where = '講義 ' + v.book + ' p' + v.page;
    if (v.kind === 'bookmark') return { title: where + '　書籤', text: v.note || where, source: { book: v.book, page: v.page } };
    return { title: where + '　劃線', text: v.quote + (v.note ? '\n' + v.note : ''), source: { book: v.book, page: v.page } };
  }

  /** 整理頁「複製成文字」：只有自己的筆記與劃到的短句 */
  function asText(learning) {
    const line = ([k, v]) => { const s = searchEntry(k, v); return '・' + s.title + '：' + s.text.replace(/\n/g, '　'); };
    return ['我的書籤與筆記', ...allMarks(learning).map(line), ...videoNotes(learning).map(line)].join('\n');
  }

  const api = {
    markPrefix, videoNotePrefix, colors, colorNames, MAX_NOTE, MAX_QUOTE,
    validMark, validVideoNote, validEntry, locate, segments, parseTime, formatTime,
    marksOf, allMarks, videoNotes, bookmarkKey, bookmark, highlight, videoNote, removed, searchEntry, asText,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiStudyMarks = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
