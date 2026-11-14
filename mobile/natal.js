/* 本命版主題：與 Flutter 版 lib/natal_topics.dart 逐條對應（app/fixtures/natal_topics.json 對跑）。
 * 設定是 natal_topics.js 的 window.NATAL_TOPICS（knowledge/natal_topics.json，tools/build_patterns.py 產生）。 */
(function (root) {
  'use strict';
  const P = () => globalThis.ZiweiPrefs;
  const pn = (n) => (P() ? P().pn(n) : n);
  const palaceText = (s) => (P() ? P().palaceText(s) : s);
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;

  const AUX = new Set(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '祿存']);
  const full = (p) => (p.endsWith('宮') ? p : p + '宮');
  const kbPalace = (name) => (name === '交友' ? '僕役宮' : full(name));

  function natalTopic(chart, id, config, kb, teachers, patterns) {
    const MAIN = new Set(Z.MAIN_STARS);
    const ZHI = Z.ZHI;
    const t = config.topics.find((x) => x.id === id);
    const text = (e) => e.text.join('；');
    const src = (e) => (e.source && typeof e.source === 'object' ? e.source : {});
    const sameStars = (e, stars) => (e.stars || [e.star || '']).slice().sort().join('+') === stars.slice().sort().join('+');
    const mainsAt = (i) => chart.palaces[i].stars.filter((s) => MAIN.has(s));
    const markAt = (mark) => { const p = chart.palaces.find((q) => Object.values(q.sihua).includes(mark)); return p ? p.index : null; };
    const item = (teacher, title, tx, source) => ({ teacher, title, text: tx, source });
    const hits = patterns ? Z.findPatterns(chart, patterns) : [];

    const sections = t.sections.map((s) => {
      const key = s.palace;
      const idx = key === '身宮' ? chart.shenIndex : key === '生年忌' ? markAt('忌') : key === '生年祿' ? markAt('祿')
        : chart.palaces.findIndex((p) => p.name === key);
      if (idx == null || idx < 0) return { title: s.title, lead: '本盤沒有可看的宮位。', items: [] };
      const p = chart.palaces[idx];
      const name = p.name;
      const where = full(pn(name));
      let stars = mainsAt(idx);
      const borrowed = !stars.length;
      if (borrowed) stars = mainsAt((idx + 6) % 12);
      const starText = borrowed ? '為空宮，借對宮（' + full(pn(chart.palaces[(idx + 6) % 12].name)) + '）' + stars.join('、') + '來看'
        : '，主星 ' + stars.join('、');
      let lead;
      if (key === '身宮') lead = '身宮在' + where + '（' + ZHI[idx] + '）' + starText;
      else if (key === '生年忌' || key === '生年祿') {
        const mark = key === '生年忌' ? '忌' : '祿';
        const star = Object.keys(p.sihua).find((st) => p.sihua[st] === mark);
        lead = '生年' + star + '化' + mark + '在' + where + '（' + ZHI[idx] + '）';
      } else lead = where + '在' + ZHI[idx] + starText;
      const limit = s.limit || 3;
      const raw = [];
      s.sources.forEach((source) => {
        if (source === 'kb_star_palace') {
          stars.forEach((st) => { const e = kb['star.' + st + '.' + kbPalace(name)]; if (e) raw.push(item('大耕', st + '在' + where, String(e.summary), src(e))); });
        } else if (source === 'kb_nature') {
          stars.forEach((st) => { const e = kb['nature.' + st]; if (e) raw.push(item('大耕', st + ' 星性', String(e.summary), src(e))); });
        } else if (source.startsWith('teach_nature:')) {
          let field = source.slice('teach_nature:'.length);
          if (field === '命別') field = chart.gender + '命';
          stars.forEach((st) => teachers.forEach((e) => {
            if (e.type === 'star_nature' && e.field === field && sameStars(e, [st])) raw.push(item(String(e.teacher), st + ' ' + field, text(e), src(e)));
          }));
        } else if (source === 'teach_star_palace') {
          stars.forEach((st) => teachers.forEach((e) => {
            if (e.type === 'star_palace' && e.palace === name && sameStars(e, [st])) raw.push(item(String(e.teacher), st + '在' + where, text(e), src(e)));
          }));
          if (stars.length === 2) {
            teachers.forEach((e) => {
              if (e.type === 'star_palace' && e.palace === name && sameStars(e, stars)) raw.push(item(String(e.teacher), stars.join('') + '在' + where, text(e), src(e)));
            });
          }
        } else if (source === 'aux') {
          p.stars.filter((st) => AUX.has(st)).forEach((st) => teachers.forEach((e) => {
            if (e.type === 'star_palace' && e.palace === name && sameStars(e, [st])) raw.push(item(String(e.teacher), st + '在' + where, text(e), src(e)));
          }));
        } else if (source === 'teach_sihua') {
          Object.keys(p.sihua).forEach((st) => {
            const mk = p.sihua[st];
            teachers.forEach((e) => {
              if (e.type === 'sihua_palace' && e.palace === name && sameStars(e, ['化' + mk])) raw.push(item(String(e.teacher), '化' + mk + '在' + where + '（' + st + '）', text(e), src(e)));
            });
          });
        } else if (source === 'teach_rules') {
          let n = 0;
          for (const e of teachers) {
            if (n >= limit) break;
            if (e.type === 'palace_rule' && e.palace === name) { raw.push(item(String(e.teacher), String(e.title), text(e), src(e))); n++; }
          }
        } else if (source === 'patterns') {
          hits.filter((h) => h.index === idx).forEach((h) => raw.push(item('格局', h.name + '（' + h.kind + '）', palaceText(h.reading), h.source)));
        }
      });
      const seen = new Set();
      const items = raw.filter((it) => { const k = it.teacher + '|' + it.text; if (seen.has(k)) return false; seen.add(k); return true; }).slice(0, 14);
      return { title: s.title, lead, items };
    });

    const keywords = [];
    if (t.keywords) {
      const i = chart.palaces.findIndex((p) => p.name === t.keywords);
      let stars = mainsAt(i);
      if (!stars.length) stars = mainsAt((i + 6) % 12);
      stars.forEach((st) => ((kb['star.' + st + '.' + kbPalace(t.keywords)] || {}).tags || []).forEach((tag) => { if (!keywords.includes(tag)) keywords.push(tag); }));
    }
    return { id: t.id, title: t.title, question: t.question, intro: t.intro, sections, keywords: keywords.slice(0, 8) };
  }

  const api = { natalTopic };
  if (isNode) module.exports = api;
  else root.ZiweiNatal = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
