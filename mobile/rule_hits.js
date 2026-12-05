// mobile/rule_hits.js - 事件回驗閉環（F7），與 flutter_app/lib/rule_hits.dart 逐條對應
// 拿事件日誌裡真實發生過的事，反查事件那一年各條規則有沒有在事件宮位成立，算出每條規則、每位老師的命中率，
// 並和同一宮位前後 10 年的成立比例（基準率）比較。對跑：app/fixtures/rule_hits.json（tool/export_rule_hits.dart）。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory(require('./ziwei.js'));
  else root.ZiweiRuleHits = factory(root.Ziwei);
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';

  const WINDOW = 10;
  const MIN_SAMPLE = 5;
  const TEACHER_ORDER = ['大耕', '簡少年', '吳明光', '傳統古籍', '本專案'];
  const TOPIC_RULE_IDS = ['sandai', 'ming_step', 'annual_hua', 'zai'];
  const LABELS = {
    sandai: '三代論：本命、大限、流年的事件宮都見跡象',
    ming_step: '流年命宮踩到大限的事件宮',
    annual_hua: '流年四化引動事件宮線',
    zai: '引動災宮（凶）／祿宮（吉）',
    topic2: '判斷式四項中至少兩項成立',
    month: '流月祿忌或流月命宮引動事件宮（有填月份的事件）',
  };
  const GROUP_ORDER = ['三代論', '流月', '格局'];

  const r4 = (x) => Math.round(x * 10000) / 10000;
  const isInt = (v) => typeof v === 'number' && Number.isInteger(v);
  const cmp = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

  function eventsOf(raw) {
    const out = [], skipped = [];
    for (const e of raw || []) {
      const id = String(e.id == null ? '' : e.id);
      let palace = '';
      try { palace = Z.palaceName(String(e.palace == null ? '' : e.palace)); } catch (_) { palace = ''; }
      const dir = String(e.direction == null ? '吉' : e.direction);
      const m = e.month;
      if (!isInt(e.year)) skipped.push({ id, reason: '沒有年份' });
      else if (!Z.PALACE_NAMES.includes(palace)) skipped.push({ id, reason: '沒有事件宮' });
      else if (dir !== '吉' && dir !== '凶') skipped.push({ id, reason: '吉凶未標' });
      else out.push({ id, profile: String(e.profile == null ? '' : e.profile), year: e.year,
        month: isInt(m) && m >= 1 && m <= 12 ? m : null, palace, direction: dir, title: String(e.title == null ? '' : e.title) });
    }
    return { events: out, skipped };
  }

  function chartRules(chart, patData) {
    const birthY = (chart.birthSolar && chart.birthSolar.y) || chart.lunar.year;
    const topicC = new Map(), patC = new Map(), monthC = new Map();
    const yearOk = (y) => y >= birthY && y >= 1600 && y <= 2600;
    const indexOf = (palace) => chart.palaces.find((p) => p.name === palace).index;
    const topic = (year, palace, dir) => {
      const k = year + '|' + palace + '|' + dir;
      if (!topicC.has(k)) topicC.set(k, Z.topicCheck(chart, year, palace, dir));
      return topicC.get(k);
    };
    const patterns = (year) => {
      if (!patC.has(year)) patC.set(year, patData ? Z.yearOverview(chart, year, patData).newPatterns : []);
      return patC.get(year);
    };
    const months = (year) => {
      if (!monthC.has(year)) monthC.set(year, Z.annualReview(chart, year, []).months);
      return monthC.get(year);
    };
    const szz = (i) => new Set([i, Z.opposite(i), ...Z.sanhe(i)]);
    function fired(year, month, palace, dir) {
      const out = new Set();
      const tc = topic(year, palace, dir);
      for (let k = 0; k < tc.rules.length && k < 4; k++) if (tc.rules[k].ok) out.add(TOPIC_RULE_IDS[k]);
      if (tc.score >= 2) out.add('topic2');
      if (month != null) {
        const mt = months(year)[month - 1];
        if ((dir === '吉' && mt.luTriggered.includes(palace)) || (dir === '凶' && mt.jiTriggered.includes(palace)) ||
            mt.mingPalace === palace) out.add('month');
      }
      const around = szz(indexOf(palace));
      for (const h of patterns(year)) if (h.kind === dir && around.has(h.index)) out.add('pattern:' + h.id);
      return out;
    }
    return { yearOk, fired };
  }

  const patternTeacher = (src) => {
    const t = String((src && src.teacher) || '');
    return TEACHER_ORDER.includes(t) ? t : '傳統古籍';
  };

  /** 規則命中率報告。chartOf(profile) → 命盤或 null；patData：patterns.json（window.PATTERNS） */
  function report(rawEvents, chartOf, opts) {
    const o = Object.assign({ patData: null, window: WINDOW }, opts || {});
    const { events, skipped } = eventsOf(rawEvents);
    const engines = new Map();
    const defs = new Map();
    for (const id of ['sandai', 'ming_step', 'annual_hua', 'zai', 'topic2']) defs.set(id, { id, label: LABELS[id], teacher: '大耕', group: '三代論', kind: null });
    defs.set('month', { id: 'month', label: LABELS.month, teacher: '本專案', group: '流月', kind: null });
    const patternById = new Map(((o.patData && o.patData.patterns) || []).map((p) => [p.id, p]));

    const rows = [], perEvent = [];
    for (const ev of events) {
      if (!engines.has(ev.profile)) {
        const c = chartOf(ev.profile);
        engines.set(ev.profile, c ? chartRules(c, o.patData) : null);
      }
      const eng = engines.get(ev.profile);
      if (!eng) { skipped.push({ id: ev.id, reason: '找不到命盤' }); continue; }
      if (!eng.yearOk(ev.year)) { skipped.push({ id: ev.id, reason: '年份早於出生或超出 1600–2600' }); continue; }
      const hit = eng.fired(ev.year, ev.month, ev.palace, ev.direction);
      const base = [];
      if (ev.month != null) {
        for (let m = 1; m <= 12; m++) {
          if (m !== ev.month) base.push(eng.fired(ev.year, m, ev.palace, ev.direction).has('month') ? new Set(['month']) : new Set());
        }
      }
      const yearBase = [];
      for (let y = ev.year - o.window; y <= ev.year + o.window; y++) {
        if (y !== ev.year && eng.yearOk(y)) yearBase.push(eng.fired(y, null, ev.palace, ev.direction));
      }
      for (const id of [...hit, ...yearBase.flatMap((s) => [...s])]) {
        if (id.startsWith('pattern:') && !defs.has(id)) {
          const p = patternById.get(id.slice(8));
          defs.set(id, { id, label: '流年新成立「' + ((p && p.name) || id.slice(8)) + '」（落在事件宮三方四正）',
            teacher: patternTeacher(p && p.source), group: '格局', kind: (p && p.kind) || null });
        }
      }
      perEvent.push([ev, hit, [...yearBase, ...base]]);
      rows.push({ id: ev.id, profile: ev.profile, title: ev.title, year: ev.year, month: ev.month,
        palace: ev.palace, direction: ev.direction, fired: [...hit].sort(cmp) });
    }

    const applies = (d, ev) => (d.id !== 'month' || ev.month != null) && (d.kind == null || d.kind === ev.direction);
    const split = (ev, all) => all.length - (ev.month != null ? 11 : 0);
    function baseOf(d, [ev, , all]) {
      const n = split(ev, all);
      const pool = d.id === 'month' ? all.slice(n) : all.slice(0, n);
      if (!pool.length) return null;
      return pool.filter((s) => s.has(d.id)).length / pool.length;
    }
    function stat(applicable, fired, baseSum, baseN) {
      const rate = applicable === 0 ? null : fired / applicable;
      const base = baseN === 0 ? null : baseSum / baseN;
      return { applicable, fired, hitRate: rate == null ? null : r4(rate), baseRate: base == null ? null : r4(base),
        lift: rate == null || base == null || base === 0 ? null : r4(rate / base), enough: applicable >= MIN_SAMPLE };
    }

    const ordered = [...defs.values()].sort((a, b) =>
      (TEACHER_ORDER.indexOf(a.teacher) - TEACHER_ORDER.indexOf(b.teacher)) ||
      (GROUP_ORDER.indexOf(a.group) - GROUP_ORDER.indexOf(b.group)) || cmp(a.id, b.id));

    const rules = ordered.map((d) => {
      let applicable = 0, fired = 0, baseN = 0, baseSum = 0;
      const ids = [];
      for (const pe of perEvent) {
        if (!applies(d, pe[0])) continue;
        applicable++;
        if (pe[1].has(d.id)) { fired++; ids.push(pe[0].id); }
        const b = baseOf(d, pe);
        if (b != null) { baseSum += b; baseN++; }
      }
      return { id: d.id, label: d.label, teacher: d.teacher, group: d.group, ...(d.kind != null ? { kind: d.kind } : {}),
        ...stat(applicable, fired, baseSum, baseN), eventIds: ids };
    });

    const teachers = [];
    for (const t of TEACHER_ORDER) {
      const mine = ordered.filter((d) => d.teacher === t);
      if (!mine.length) continue;
      let applicable = 0, fired = 0, baseN = 0, baseSum = 0;
      for (const [ev, hit, all] of perEvent) {
        const ok = mine.filter((d) => applies(d, ev));
        if (!ok.length) continue;
        applicable++;
        if (ok.some((d) => hit.has(d.id))) fired++;
        const n = split(ev, all);
        const yearOnly = ok.filter((d) => d.id !== 'month');
        const pool = yearOnly.length ? all.slice(0, n) : all.slice(n);
        const use = yearOnly.length ? yearOnly : ok;
        if (pool.length) { baseSum += pool.filter((s) => use.some((d) => s.has(d.id))).length / pool.length; baseN++; }
      }
      teachers.push({ teacher: t, rules: mine.length, ...stat(applicable, fired, baseSum, baseN) });
    }

    return { window: o.window, minSample: MIN_SAMPLE, events: rows, rules, teachers, skipped };
  }

  return { WINDOW, MIN_SAMPLE, TEACHER_ORDER, LABELS, eventsOf, report };
});
