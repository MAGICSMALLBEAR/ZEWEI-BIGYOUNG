(function (root) {
  'use strict';
  const O = root.ZiweiOrganizer || require('./organizer.js');
  const P = root.ZiweiPersonal || require('./personal_data.js');
  const SM = root.ZiweiStudyMarks || require('./study_marks.js');
  const cardPrefix = 'study-card:';
  const outcomes = ['待驗證', '應驗', '部分應驗', '未應驗'];
  const legacyOwners = r => [[r.date, r.time, r.gender].join('|'), [r.date, r.gender, r.place || ''].join('|')];
  function owners(record, records) {
    const id = P.identity(record);
    return new Set([id, ...legacyOwners(record).filter(key =>
      !records.some(r => P.identity(r) !== id && (P.identity(r) === key || legacyOwners(r).includes(key))))]);
  }

  const eventDate = e => Number.isInteger(e.month) && e.month >= 1 && e.month <= 12
    ? e.year + '-' + String(e.month).padStart(2, '0') : String(e.year);
  const eventDateLabel = e => e.year + ' 年' +
    (Number.isInteger(e.month) && e.month >= 1 && e.month <= 12 ? '農曆 ' + e.month + ' 月' : '');
  const snapshotDate = s => Number.isFinite(Date.parse(s.createdAt)) ? O.today(new Date(s.createdAt)) : null;

  function timeline(data, record, palace = '') {
    const ownerKeys = owners(record, data.records || []);
    const events = (data.events || []).filter(e => ownerKeys.has(e.profile) && (!palace || e.palace === palace));
    const eventIds = new Set(events.map(e => e.id));
    const snapshots = (data.snapshots || []).filter(s => ownerKeys.has(s.profile) &&
      (!palace || (s.review?.eventIds || []).some(id => eventIds.has(id))));
    const snapshotIds = new Set(snapshots.map(s => s.id));
    const rows = [
      ...events.map(e => ({ section: 'events', id: e.id, date: eventDate(e), dateLabel: eventDateLabel(e), title: e.title,
        label: '事件・' + e.palace + '・' + (e.outcome || '待驗證'), row: e })),
      ...snapshots.filter(s => snapshotDate(s)).map(s => ({ section: 'snapshots', id: s.id, date: snapshotDate(s), title: s.question,
        label: 'AI 快照・' + (s.review?.status || '待驗證') + (s.overlayYear == null ? '' : '・分析 ' + s.overlayYear + ' 流年'), row: s })),
      ...(data.followups || []).filter(f => (f.section === 'events' ? eventIds : snapshotIds).has(f.target))
        .map(f => ({ section: f.section, id: f.target, date: f.due, title: f.title,
          label: '回驗待辦・' + ({ open: '待回驗', done: '已完成', dismissed: '已取消' })[f.state], row: f })),
    ];
    const compare = (a, b) => a === b ? 0 : a < b ? -1 : 1;
    return rows.sort((a, b) => compare(b.date, a.date) || compare(a.label + a.id, b.label + b.id));
  }

  function reviewCounts(snapshots, group) {
    const groups = new Map();
    for (const s of snapshots) {
      const key = group === '門派設定' ? (s.school && Object.keys(s.school).length ? P.canonical(s.school) : '未記錄門派')
        : group === '問答類型' ? s.mode ?? '未記錄類型' : s.model ?? '未記錄模型';
      const count = groups.get(key) || Object.fromEntries(outcomes.map(status => [status, 0]));
      count[outcomes.includes(s.review?.status) ? s.review.status : outcomes[0]]++;
      groups.set(key, count);
    }
    return groups;
  }

  function report(record, year, chapters, maskIdentity) {
    const place = record.placeName ?? record.place;
    return ['紫微斗數整合報告',
      maskIdentity ? '命盤：某君' : '命盤：' + (record.name ?? '未命名') + '\n出生：' + record.date + ' ' +
        (record.hourUnknown ? '時辰不詳' : record.time) + (place ? '・' + place : ''),
      '分析年度：' + year, ...(record.hourUnknown ? ['時辰尚待確認。'] : []),
      ...chapters.filter(c => c.trim())].join('\n\n');
  }

  const defaultIntervals = [1, 3, 7, 14, 30];

  function validReportTemplate(t) {
    return !!t && typeof t === 'object' && !Array.isArray(t) &&
      typeof t.name === 'string' && t.name.trim().length > 0 && t.name.trim().length <= 40 &&
      ['mask', 'summary', 'sources', 'notes'].every(k => typeof t[k] === 'boolean') &&
      Array.isArray(t.topics) && t.topics.length <= 40 &&
      t.topics.every(id => typeof id === 'string' && id.length > 0 && id.length <= 40);
  }
  const reportTemplates = settings => Array.isArray(settings?.reportTemplates)
    ? settings.reportTemplates.filter(validReportTemplate) : [];
  function upsertReportTemplate(settings, tpl) {
    if (!validReportTemplate(tpl)) throw new Error('報告章節範本格式不正確（名稱須為 1–40 字）');
    const cleanName = tpl.name.trim();
    const normalized = {
      name: cleanName, mask: !!tpl.mask, summary: !!tpl.summary, sources: !!tpl.sources, notes: !!tpl.notes,
      topics: [...new Set(tpl.topics)].sort(),
    };
    return [normalized, ...reportTemplates(settings).filter(t => t.name.trim() !== cleanName)].slice(0, 30);
  }
  const deleteReportTemplate = (settings, name) =>
    reportTemplates(settings).filter(t => t.name.trim() !== String(name ?? '').trim());

  function parseIntervals(raw) {
    const s = String(raw ?? '').trim();
    if (!s) return null;
    const parts = s.split(/[,，、\s]+/).filter(Boolean);
    if (!parts.length || parts.length > 10) throw new Error('自訂複習間隔請填 1–10 個天數（例如 1,3,7,14,30）');
    return parts.map(p => {
      if (!/^\d+$/.test(p)) throw new Error('複習間隔天數須為 1–365 的整數');
      const n = Number(p);
      if (n < 1 || n > 365) throw new Error('複習間隔天數須為 1–365 的整數');
      return n;
    });
  }

  function validCard(card) {
    if (!card || typeof card !== 'object' || Array.isArray(card)) return false;
    if (card.archived !== undefined && typeof card.archived !== 'boolean') return false;
    if (card.customIntervals !== undefined &&
        (!Array.isArray(card.customIntervals) || !card.customIntervals.length || card.customIntervals.length > 10 ||
          card.customIntervals.some(d => !Number.isSafeInteger(d) || d < 1 || d > 365))) return false;
    return [['question',300], ['answer',3000], ['source',400]].every(([k,max]) =>
        typeof card[k] === 'string' && card[k].trim() && card[k].length <= max) &&
      O.dateOK(card.due) && ['streak','mistakes','attempts'].every(k => Number.isSafeInteger(card[k]) && card[k] >= 0) &&
      ['new','correct','wrong'].includes(card.lastResult) &&
      typeof card.updatedAt === 'string' && Number.isFinite(Date.parse(card.updatedAt));
  }
  const cards = learning => Object.entries(learning).filter(([id,c]) => id.startsWith(cardPrefix) && validCard(c));
  function reviewed(card, correct, now = new Date()) {
    const streak = correct ? card.streak + 1 : 0;
    const intervals = Array.isArray(card.customIntervals) && card.customIntervals.length ? card.customIntervals : defaultIntervals;
    const days = correct ? intervals[Math.min(streak - 1, intervals.length - 1)] : 1;
    const due = new Date(now.getFullYear(), now.getMonth(), now.getDate() + days);
    return { ...card, streak, due: O.today(due), attempts: card.attempts + 1, mistakes: card.mistakes + (correct ? 0 : 1),
      lastResult: correct ? 'correct' : 'wrong', updatedAt: now.toISOString() };
  }
  function updateCard(card, patch, now = new Date()) {
    const next = { ...card };
    if (patch.question !== undefined) next.question = String(patch.question).trim();
    if (patch.answer !== undefined) next.answer = String(patch.answer).trim();
    if (patch.due !== undefined) next.due = String(patch.due).trim();
    if (patch.archived !== undefined) {
      if (patch.archived) next.archived = true;
      else delete next.archived;
    }
    if (patch.clearCustomIntervals) delete next.customIntervals;
    else if (patch.customIntervals !== undefined) next.customIntervals = [...patch.customIntervals];
    next.updatedAt = now.toISOString();
    if (!validCard(next)) throw new Error('複習卡內容、日期或自訂間隔格式不正確');
    return next;
  }
  /** 學習資料的單筆格式：複習卡、講義書籤劃線、影片筆記、題庫統計要檢查；其他鍵（課程已讀、收藏、分節筆記）回傳 null */
  function validLearningEntry(key, value) {
    if (key.startsWith(cardPrefix)) return validCard(value);
    if (key.startsWith('quiz-stat:')) return (root.ZiweiQuiz || require('./quiz.js')).validStat(value);
    if (key.startsWith('practice:')) return (root.ZiweiPractice || require('./practice.js')).validRecord(value);
    return SM.validEntry(key, value);
  }
  /** 複習卡、書籤劃線、影片筆記兩邊都有時較新者勝（同時間比 canonical）；其他鍵依 overwrite 決定哪邊優先 */
  function mergeLearning(local, incoming, overwrite) {
    const merged = overwrite ? { ...local, ...incoming } : { ...incoming, ...local };
    for (const [id, row] of Object.entries(incoming)) {
      if (validLearningEntry(id, row) !== true || validLearningEntry(id, local[id]) !== true) continue;
      const order = Date.parse(row.updatedAt) - Date.parse(local[id].updatedAt);
      merged[id] = order > 0 || (order === 0 && P.canonical(row) > P.canonical(local[id])) ? row : local[id];
    }
    return merged;
  }

  const api = {
    owners, eventDateLabel, snapshotDate, timeline, reviewCounts, report, cardPrefix, outcomes, defaultIntervals,
    validReportTemplate, reportTemplates, upsertReportTemplate, deleteReportTemplate, parseIntervals,
    validCard, cards, reviewed, updateCard, mergeLearning, validLearningEntry,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiResearch = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
