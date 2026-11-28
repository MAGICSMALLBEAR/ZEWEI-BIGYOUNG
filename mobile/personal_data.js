(function (root) {
  'use strict';
  const canonical = (v) => Array.isArray(v) ? '[' + v.map(canonical).join(',') + ']' : v && typeof v === 'object'
    ? '{' + Object.keys(v).sort().map(k => JSON.stringify(k) + ':' + canonical(v[k])).join(',') + '}' : JSON.stringify(v);
  const copy = (v) => JSON.parse(JSON.stringify(v));
  const identity = (r) => r.id || 'legacy:' + [r.date, r.time, r.gender, r.place || ''].join('|') + ((r.twinOrder || r.twin || 1) > 1 ? '|birth:' + (r.twinOrder || r.twin) : '');
  function settings(raw) {
    const s = { ...(raw || {}) };
    ['gemini_api_key', 'gemini', 'ai', 'ai_api_keys', 'backupState', 'syncBaselines'].forEach(k => delete s[k]);
    if (s.webdav) { s.webdav = { ...s.webdav }; delete s.webdav.pass; }
    return s;
  }
  function manifest(data) {
    const result = {};
    for (const section of ['records', 'events', 'partners', 'places', 'assessments', 'divinations', 'snapshots', 'recovery', 'followups']) {
      for (const row of data[section] || []) {
        const key = ['records', 'partners'].includes(section) ? identity(row) : row.id || canonical(row);
        const value = { ...row }; delete value.savedAt;
        result[section + '/' + key] = canonical(value);
      }
    }
    for (const [k, v] of Object.entries(settings(data.settings))) result['settings/' + k] = canonical(v);
    for (const [k, v] of Object.entries(data.learning || {})) result['learning/' + k] = canonical(v);
    return result;
  }
  function status(data, meta = {}, now = new Date()) {
    const cur = manifest(data), before = meta.manifest || {};
    const changed = [...new Set([...Object.keys(cur), ...Object.keys(before)])].filter(k => cur[k] !== before[k]).length;
    return { changed, exported: meta.exported, uploaded: meta.uploaded, enabled: meta.enabled !== false,
      overdue: changed > 0 && (!meta.lastAt || +now - +new Date(meta.lastAt) >= 7 * 86400000) };
  }
  const mark = (data, meta, channel, now = new Date()) => ({ ...meta, [channel]: now.toISOString(), lastAt: now.toISOString(), manifest: manifest(data) });
  function batch(records, ids, category, addTags = [], removeTags = []) {
    return records.map(r => !ids.has(identity(r)) ? r : { ...r,
      ...(category == null ? {} : { category: category.trim() || '未分類' }),
      tags: [...new Set([...(r.tags || []), ...addTags])].filter(t => !removeTags.includes(t)) });
  }
  function subset(data, ids, { notes = true, events = true } = {}) {
    const records = copy((data.records || []).filter(r => ids.has(identity(r))));
    const owners = new Set(records.map(identity));
    if (!notes) records.forEach(r => ['notes', 'centerNote', 'palaceNotes'].forEach(k => delete r[k]));
    return { records, settings: {}, learning: {}, partners: [], places: (data.places || []).filter(p => records.some(r => r.place === p.id)),
      events: events ? (data.events || []).filter(e => owners.has(e.profile)) : [],
      assessments: events ? (data.assessments || []).filter(e => owners.has(e.profile)) : [], divinations: [] };
  }
  function validateSnapshots(rows) {
    if (rows == null) return [];
    if (!Array.isArray(rows) || rows.length > 10000) throw new Error('AI 解讀快照格式不正確');
    for (const s of rows) {
      if (s?.effectiveBirth != null && (typeof s.effectiveBirth !== 'string' || !Number.isFinite(+new Date(s.effectiveBirth)) || new Date(s.effectiveBirth).getUTCFullYear() < 1600 || new Date(s.effectiveBirth).getUTCFullYear() > 2600)) throw new Error('快照排盤時間格式不正確');
      if (!s || typeof s.id !== 'string' || typeof s.profile !== 'string' || typeof s.question !== 'string' || typeof s.answer !== 'string' ||
          s.answer.length > 200000 || typeof s.createdAt !== 'string' || !Number.isFinite(+new Date(s.createdAt)) || !s.input || typeof s.input !== 'object' ||
          !s.school || typeof s.school !== 'object' || typeof s.model !== 'string' ||
          !Array.isArray(s.refs) || s.refs.some(r => !r || typeof r !== 'object' || ['id', 'teacher', 'title', 'text'].some(k => typeof r[k] !== 'string') || !r.source || typeof r.source !== 'object') ||
          (s.review != null && (typeof s.review !== 'object' || !['待驗證', '應驗', '部分應驗', '未應驗'].includes(s.review.status) || typeof s.review.note !== 'string' || s.review.note.length > 2000 || !Array.isArray(s.review.eventIds) || s.review.eventIds.some(id => typeof id !== 'string')))) throw new Error('AI 解讀快照格式不正確');
      if (s.reviewHistory != null && (!Array.isArray(s.reviewHistory) || s.reviewHistory.length > 10000 || s.reviewHistory.some(r => !r || typeof r !== 'object' || typeof r.status !== 'string' || typeof r.note !== 'string' || typeof r.at !== 'string'))) throw new Error('快照歷次回驗格式不正確');
    }
    return rows;
  }
  const api = { canonical, copy, identity, settings, manifest, status, mark, batch, subset, validateSnapshots };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiPersonal = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
