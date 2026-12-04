/**
 * 講解步驟（像簡報逐頁播放）：每一步記下選哪一宮、看哪一年的流年／流月、逐步揭露到哪一層、
 * 哪些筆跡圖層隱藏，以及一段講稿。存在命盤紀錄的 lessonSteps，隨完整備份與 App 互通。
 * 同 flutter_app/lib/lesson.dart（app/fixtures/lesson.json 對跑，lesson_test.mjs）。
 * 瀏覽器：window.ZiweiLesson；node：module.exports。
 */
(function (root) {
  'use strict';
  const MAX_STEPS = 60;
  const MAX_NOTE = 2000;
  const MAX_LONG_STEPS = 8;
  const MAX_LONG_HEIGHT = 12000;
  const REVEAL_NAMES = ['宮名', '主星', '四化', '輔煞', '運限'];
  const range = (v, lo, hi) => (Number.isInteger(v) && v >= lo && v <= hi ? v : null);

  /** 裁切 0-based 起訖步驟範圍；長圖模式最多 MAX_LONG_STEPS 步、整體上限 MAX_STEPS 步 */
  function clampExportRange(total, start, end, isPdf) {
    const cap = Math.min(Number(total) || 0, MAX_STEPS);
    if (cap <= 0) return { start: 0, end: -1 };
    const s = Math.max(0, Math.min(cap - 1, Number(start) || 0));
    let e = Math.max(s, Math.min(cap - 1, end == null ? cap - 1 : Number(end)));
    if (!isPdf && (e - s + 1) > MAX_LONG_STEPS) e = s + MAX_LONG_STEPS - 1;
    return { start: s, end: e };
  }

  function exportHeaderTitle(name, birthSummary, schoolSummary, privacy) {
    const clean = String(name || '').trim();
    const title = privacy ? '某君・紫微斗數講解講義' : ((clean || '命盤') + '・紫微斗數講解講義');
    const parts = [];
    if (!privacy && birthSummary && String(birthSummary).trim()) parts.push(String(birthSummary).trim());
    if (schoolSummary && String(schoolSummary).trim()) parts.push(String(schoolSummary).trim());
    return { title, subtitle: parts.join('｜') };
  }

  /** 讀一步；格式不對的欄位當作沒填，整步不是物件時回傳 null（同 LessonStep.fromJson） */
  function stepOf(raw) {
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
    const note0 = typeof raw.note === 'string' ? raw.note.trim() : '';
    const month = range(raw.month, 1, 12);
    const hidden = Array.isArray(raw.hidden)
      ? [...new Set(raw.hidden.filter((v) => Number.isInteger(v) && v >= 0 && v < 6))].sort((a, b) => a - b) : [];
    return {
      note: note0.length > MAX_NOTE ? note0.slice(0, MAX_NOTE) : note0,
      palace: range(raw.palace, 0, 11),
      year: range(raw.year, 1600, 2600),
      month,
      monthLeap: month != null && raw.monthLeap === true,
      reveal: range(raw.reveal, 0, REVEAL_NAMES.length - 1),
      hidden,
    };
  }

  /** 存檔用的 JSON（同 LessonStep.toJson：沒填的欄位不寫） */
  function stepJson(s) {
    const o = { note: s.note };
    if (s.palace != null) o.palace = s.palace;
    if (s.year != null) o.year = s.year;
    if (s.month != null) o.month = s.month;
    if (s.month != null && s.monthLeap) o.monthLeap = true;
    if (s.reveal != null) o.reveal = s.reveal;
    if (s.hidden && s.hidden.length) o.hidden = s.hidden;
    return o;
  }

  /** 命盤紀錄的 lessonSteps → 步驟清單（略過壞資料、最多 60 步） */
  function stepsOf(raw) {
    return Array.isArray(raw) ? raw.slice(0, MAX_STEPS).map(stepOf).filter(Boolean) : [];
  }

  /** 一行摘要：宮位・流年・流月・揭露・隱藏圖層 */
  function summary(s, palaceLabel) {
    return [
      s.palace == null ? '不選宮' : palaceLabel(s.palace),
      s.year == null ? '本命' : s.year + ' 流年',
      ...(s.month != null ? [(s.monthLeap ? '閏' : '') + s.month + ' 月'] : []),
      ...(s.reveal != null ? ['揭露至' + REVEAL_NAMES[s.reveal]] : []),
      ...(s.hidden.length ? ['隱藏圖層 ' + s.hidden.map((i) => i + 1).join('、')] : []),
    ].join('・');
  }

  /** 匯出講稿（純文字） */
  function script(title, steps, palaceLabel) {
    const lines = [title + '・講解步驟（共 ' + steps.length + ' 步）'];
    steps.forEach((s, i) => {
      lines.push('', '第 ' + (i + 1) + ' 步：' + summary(s, palaceLabel));
      if (s.note) lines.push(s.note);
    });
    return lines.join('\n');
  }

  const api = { MAX_STEPS, MAX_NOTE, MAX_LONG_STEPS, MAX_LONG_HEIGHT, stepOf, stepJson, stepsOf, summary, script, clampExportRange, exportHeaderTitle };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiLesson = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
