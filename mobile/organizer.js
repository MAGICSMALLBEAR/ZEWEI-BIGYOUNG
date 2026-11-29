(function (root) {
  'use strict';
  const P = root.ZiweiPersonal || (typeof require === 'function' ? require('./personal_data.js') : null);
  const copy = P.copy, same = (a, b) => P.canonical(a) === P.canonical(b);
  const sections = ['records', 'events', 'divinations'];
  /** 可安排回驗的資料：事件、AI 快照、占卦紀錄（0.66.0 起） */
  const FOLLOWUP_SECTIONS = ['events', 'snapshots', 'divinations'];
  const keyOf = (section, row) => section === 'records' ? P.identity(row) : String(row.id || P.canonical(row));
  const stamp = () => new Date().toISOString();
  const today = (d = new Date()) => [d.getFullYear(),String(d.getMonth()+1).padStart(2,'0'),String(d.getDate()).padStart(2,'0')].join('-');
  const fields = r => ({ category: r.category || '未分類', tags: r.tags || [] });
  const dateOK = s => typeof s === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(s) && Number.isFinite(+new Date(s + 'T00:00:00Z')) && +s.slice(0,4) >= 1600 && +s.slice(0,4) <= 2600 && new Date(s + 'T00:00:00Z').toISOString().slice(0, 10) === s;
  function validate(data) {
    for (const name of ['recovery', 'followups']) {
      const rows = data[name] || [];
      if (!Array.isArray(rows) || rows.length > 10000 || rows.some(r => !r || typeof r !== 'object' || typeof r.id !== 'string' || !r.id || typeof r.at !== 'string' || !Number.isFinite(+new Date(r.at)))) throw new Error('復原／回驗清單格式不正確');
      if (new Set(rows.map(r => r.id)).size !== rows.length) throw new Error('復原／回驗清單編號重複');
    }
    for (const r of data.recovery || []) {
      if (r.type === 'delete') {
        if (!sections.includes(r.section) || typeof r.key !== 'string' || r.id !== r.section + '/' + r.key || !['deleted', 'restored', 'purged'].includes(r.state) || (r.state === 'deleted' && (!r.before || typeof r.before !== 'object' || keyOf(r.section, r.before) !== r.key))) throw new Error('回收項目格式不正確');
        if (r.mergedInto != null && (r.section !== 'records' || typeof r.mergedInto !== 'string' || !r.mergedInto || r.mergedInto === r.key)) throw new Error('命盤合併標記格式不正確');
      } else if (r.type === 'batch') {
        if (!['active', 'undone'].includes(r.state) || !Array.isArray(r.changes) || r.changes.length > 10000 || r.changes.some(c => typeof c.key !== 'string' || !c.before || !c.after || typeof c.before.category !== 'string' || typeof c.after.category !== 'string' || !Array.isArray(c.before.tags) || !Array.isArray(c.after.tags) || [...c.before.tags, ...c.after.tags].some(t => typeof t !== 'string'))) throw new Error('操作復原格式不正確');
      } else throw new Error('無法辨識的復原項目');
    }
    for (const f of data.followups || []) {
      if (!FOLLOWUP_SECTIONS.includes(f.section) || typeof f.target !== 'string' || f.id !== f.section + '/' + f.target || !dateOK(f.due) || !['open', 'done', 'dismissed'].includes(f.state) || typeof f.title !== 'string' || f.title.length > 2000 || typeof f.note !== 'string' || f.note.length > 2000) throw new Error('回驗待辦格式不正確');
    }
    return data;
  }
  function normalize(input) {
    const d = copy(input); validate(d);
    for (const e of d.events || []) if (!e.id) e.id = keyOf('events',e);
    for (const r of d.recovery || []) if (r.type === 'delete' && r.state !== 'restored') d[r.section] = (d[r.section] || []).filter(row => keyOf(r.section, row) !== r.key);
    const redirects = new Map((d.recovery || []).filter(r => r.state !== 'restored' && r.mergedInto).map(r => [r.key, r.mergedInto]));
    if (redirects.size) for (const section of ['events','snapshots','assessments','divinations']) for (const row of d[section] || []) {
      let target = row.profile;
      const visited = new Set();
      while (redirects.has(target) && !visited.has(target)) {
        visited.add(target);
        target = redirects.get(target);
      }
      if (visited.size && !visited.has(target)) row.profile = target;
    }
    return d;
  }
  function capture(before, after, at = stamp()) {
    const d = copy(after), entries = new Map((d.recovery || []).map(r => [r.id, r]));
    for (const section of sections) {
      const alive = new Set((d[section] || []).map(r => keyOf(section, r)));
      for (const row of before[section] || []) {
        const key = keyOf(section, row), id = section + '/' + key;
        if (!alive.has(key) && (!entries.has(id) || entries.get(id).state === 'restored')) entries.set(id, { id, type: 'delete', section, key, before: copy(row), at, state: 'deleted' });
      }
    }
    const undoing = (d.recovery || []).some(r => r.type === 'batch' && r.state === 'undone' && (before.recovery || []).some(b => b.id === r.id && b.state === 'active'));
    if (!undoing) {
      const old = new Map((before.records || []).map(r => [P.identity(r), r]));
      const changes = (d.records || []).filter(r => old.has(P.identity(r)) && !same(fields(old.get(P.identity(r))), fields(r)))
        .map(r => ({ key: P.identity(r), before: copy(fields(old.get(P.identity(r)))), after: copy(fields(r)) }));
      if (changes.length) { const id = 'batch/' + at + '/' + Math.random().toString(36).slice(2); entries.set(id, { id, type: 'batch', at, state: 'active', changes }); }
    }
    if (entries.size) d.recovery = [...entries.values()];
    return normalize(d);
  }
  function recover(input, id, purge = false, at = stamp()) {
    const d = copy(input), r = (d.recovery || []).find(x => x.id === id);
    if (!r || !['deleted', 'active'].includes(r.state)) throw new Error('此項目已處理，請重新整理');
    if (r.type === 'delete') {
      if (purge) { delete r.before; r.state = 'purged'; }
      else {
        if ((d[r.section] || []).some(x => keyOf(r.section, x) === r.key)) throw new Error('已有相同編號，未覆蓋現有資料');
        d[r.section] = [...(d[r.section] || []), copy(r.before)]; r.state = 'restored'; delete r.before;
      }
    } else {
      if (purge) throw new Error('操作紀錄只能復原');
      const rows = r.changes.map(c => (d.records || []).find(row => P.identity(row) === c.key));
      if (rows.some((row, i) => !row || !same(fields(row), r.changes[i].after))) throw new Error('其中命盤已再次修改或刪除，未覆蓋較新的資料');
      rows.forEach((row, i) => Object.assign(row, copy(r.changes[i].before))); r.state = 'undone';
    }
    r.at = at; return normalize(d);
  }
  function mergeRows(a = [], b = []) {
    const rows = new Map(a.map(r => [r.id, r]));
    for (const r of b) {
      const old = rows.get(r.id);
      if (!old || +new Date(r.at) > +new Date(old.at) || (+new Date(r.at) === +new Date(old.at) && P.canonical(r) > P.canonical(old))) rows.set(r.id, r);
    }
    return [...rows.values()];
  }
  function followup(input, section, target, values, at = stamp()) {
    const d = copy(input), row = (d[section] || []).find(r => r.id === target);
    if (!row || !FOLLOWUP_SECTIONS.includes(section)) throw new Error('原始資料已不存在');
    const id = section + '/' + target, prior = (d.followups || []).find(f => f.id === id);
    const f = { id, section, target, title: row.question || row.title || '', note: '', state: 'open', due: '', ...prior, ...values, at };
    d.followups = [...(d.followups || []).filter(x => x.id !== id), f]; validate(d); return d;
  }
  function pending(data, day = today()) {
    return (data.followups || []).filter(f => f.state === 'open' && f.due <= day && (data[f.section] || []).some(r => r.id === f.target)).sort((a, b) => a.due.localeCompare(b.due));
  }
  function index(data, materials = [], labels = {}) {
    const d = normalize(data), out = [], people = new Map((d.records || []).map(r => [P.identity(r), r.name || r.date]));
    const hidden = new Set((d.recovery || []).filter(r => r.type === 'delete' && r.section === 'records' && r.state !== 'restored').map(r => r.key));
    const add = (kind, id, title, text, profile, row) => { if (!hidden.has(profile)) out.push({ kind, id, title: String(title || ''), text: String(text || ''), profile: profile || '', person: people.get(profile) || '', row }); };
    for (const r of d.records || []) {
      const id = P.identity(r);
      add('命盤', id, r.name || r.date, [r.date, r.time, r.relationship, r.category, ...(r.tags || []), r.notes, r.centerNote].filter(Boolean).join('\n'), id, r);
      for (const [palace, note] of Object.entries(r.palaceNotes || {})) if (note.trim()) add('宮位筆記', id + '/' + palace, (r.name || r.date) + '・' + palace, note, id, r);
    }
    for (const e of d.events || []) add('事件', e.id, e.title, [e.year, e.month, e.palace, e.notes, e.note, e.outcome].filter(Boolean).join('\n'), e.profile, e);
    for (const s of d.snapshots || []) add('AI 快照', s.id, s.question, s.answer + '\n' + (s.review?.note || ''), s.profile, s);
    const SM = root.ZiweiStudyMarks || (typeof require === 'function' ? require('./study_marks.js') : null);
    for (const [key, l] of Object.entries(d.learning || {})) {
      const mark = SM && SM.validEntry(key, l) != null ? SM.searchEntry(key, l) : undefined;
      if (mark !== undefined) { if (mark) add('學習筆記', key, mark.title, mark.text, '', { ...l, source: mark.source }); }
      else if (l.note?.trim()) add('學習筆記', key, labels[key] || key, l.note, '', l);
    }
    for (const [i, m] of materials.entries()) add('教材', 'material/' + i, m.title, m.text + '\n' + (m.source || ''), '', m);
    return out;
  }
  function search(items, query, kind = '全部', profile = '') {
    const words = query.trim().toLowerCase().split(/\s+/).filter(Boolean);
    if (!words.length) return [];
    return items.filter(r => (kind === '全部' || r.kind === kind) && (!profile || r.profile === profile) && words.every(w => (r.title + '\n' + r.text + '\n' + r.person).toLowerCase().includes(w)));
  }
  function calendarTasks(data) {
    return (data.followups || []).filter(task => task.state === 'open' && dateOK(task.due) &&
      (data[task.section] || []).some(record => record.id === task.target));
  }

  function followupIcs(tasks) {
    const daily = root.ZiweiDaily || require('./daily.js');
    const entries = tasks.map(task => {
      const [y, m, d] = task.due.split('-').map(Number);
      let hash = 0x811c9dc5;
      for (let i = 0; i < task.id.length; i++) hash = Math.imul(hash ^ task.id.charCodeAt(i), 0x01000193);
      return { y, m, d, uid: 'review-' + (hash >>> 0).toString(16), title: '紫微回驗待辦', body: '在紫微斗數的待回驗清單查看原始紀錄。' };
    });
    return daily.calendarIcs(entries, { kind: 'review', name: '紫微回驗待辦', hour: 9, minute: 0 });
  }

  const api = { validate, normalize, capture, recover, mergeRows, followup, pending, index, search, keyOf, dateOK, today, calendarTasks, followupIcs };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.ZiweiOrganizer = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
