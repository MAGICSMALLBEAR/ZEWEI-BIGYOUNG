(function (root) {
  'use strict';
  const O = root.ZiweiOrganizer || require('./organizer.js');
  const P = root.ZiweiPersonal || require('./personal_data.js');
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

  function validCard(card) {
    return card && typeof card === 'object' && !Array.isArray(card) &&
      [['question',300], ['answer',3000], ['source',400]].every(([k,max]) =>
        typeof card[k] === 'string' && card[k].trim() && card[k].length <= max) &&
      O.dateOK(card.due) && ['streak','mistakes','attempts'].every(k => Number.isSafeInteger(card[k]) && card[k] >= 0) &&
      ['new','correct','wrong'].includes(card.lastResult) &&
      typeof card.updatedAt === 'string' && Number.isFinite(Date.parse(card.updatedAt));
  }
  const cards = learning => Object.entries(learning).filter(([id,c]) => id.startsWith(cardPrefix) && validCard(c));
  function reviewed(card, correct, now = new Date()) {
    const streak = correct ? card.streak + 1 : 0;
    const days = correct ? [1,3,7,14,30][Math.min(streak - 1, 4)] : 1;
    const due = new Date(now.getFullYear(), now.getMonth(), now.getDate() + days);
    return { ...card, streak, due: O.today(due), attempts: card.attempts + 1, mistakes: card.mistakes + (correct ? 0 : 1),
      lastResult: correct ? 'correct' : 'wrong', updatedAt: now.toISOString() };
  }
  function mergeLearning(local, incoming, overwrite) {
    const merged = overwrite ? { ...local, ...incoming } : { ...incoming, ...local };
    for (const [id, card] of cards(incoming)) {
      if (!validCard(local[id])) continue;
      const order = Date.parse(card.updatedAt) - Date.parse(local[id].updatedAt);
      merged[id] = order > 0 || (order === 0 && P.canonical(card) > P.canonical(local[id])) ? card : local[id];
    }
    return merged;
  }

  const api = { owners, eventDateLabel, snapshotDate, timeline, reviewCounts, report, cardPrefix, outcomes, validCard, cards, reviewed, mergeLearning };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiResearch = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
