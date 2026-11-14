/* AI 助教的教材上下文：與 Flutter 版 lib/ai_context.dart 逐條對應（app/fixtures/ai_context.json 對跑）。 */
(function (root) {
  'use strict';
  const P = () => globalThis.ZiweiPrefs;
  const pn = (n) => (P() ? P().pn(n) : n);
  const palaceText = (s) => (P() ? P().palaceText(s) : s);
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;

  const FOCUS_RULES = [
    [['感情', '婚', '戀', '桃花', '另一半', '對象', '老公', '老婆', '先生', '太太', '伴侶', '告白', '分手', '夫妻'], ['夫妻']],
    [['工作', '事業', '職', '創業', '升遷', '老闆', '上班', '轉職', '官祿', '面試', '考試', '學業', '讀書'], ['官祿']],
    [['錢', '財', '投資', '收入', '賺', '存款', '理財', '股票', '負債', '買房'], ['財帛', '田宅']],
    [['健康', '病', '身體', '手術', '疾厄', '失眠', '開刀'], ['疾厄']],
    [['父母', '爸', '媽', '長輩', '上司'], ['父母']],
    [['小孩', '子女', '兒子', '女兒', '懷孕', '生育', '學生'], ['子女']],
    [['兄弟', '姊妹', '姐妹', '手足', '合夥'], ['兄弟']],
    [['朋友', '同事', '人際', '貴人', '小人', '部屬', '客戶'], ['交友']],
    [['搬家', '房子', '家裡', '家庭', '田宅', '住'], ['田宅']],
    [['出國', '外地', '旅行', '遷移', '移民', '出外'], ['遷移']],
    [['心情', '情緒', '壓力', '快樂', '精神', '福德', '興趣'], ['福德']],
  ];

  function focusPalaces(question) {
    const out = ['命宮'];
    const add = (p) => { if (!out.includes(p) && out.length < 4) out.push(p); };
    Z.PALACE_NAMES.forEach((name) => { if (name !== '命宮' && (question.includes(name) || question.includes(pn(name)))) add(name); });
    FOCUS_RULES.forEach(([words, palaces]) => { if (words.some((w) => question.includes(w))) palaces.forEach(add); });
    return out;
  }

  const cut = (s, n) => { const a = Array.from(String(s)); return a.length <= n ? String(s) : a.slice(0, n).join('') + '…'; };
  const full = (p) => (p.endsWith('宮') ? p : p + '宮');

  function sourceText(raw) {
    const s = raw.source && typeof raw.source === 'object' ? raw.source : raw;
    if (s.book != null) {
      const page = s.page != null ? s.page : (Array.isArray(s.pages) ? s.pages.join('、') : '');
      return ((s.teacher || raw.teacher || '') + ' ' + s.book + ' p' + page).trim();
    }
    return ((s.teacher || raw.teacher || '') + (s.video == null ? '' : ' 影片 ' + s.video + ' ' + (s.time || ''))).trim();
  }

  function refLine(r) {
    const src = sourceText({ source: r.source, teacher: r.teacher });
    return '[' + r.id + '] ' + r.teacher + '・' + r.title + '：' + r.text + (src ? '（' + src + '）' : '');
  }

  function blockOf(ctx) {
    const lines = ['【相關教材條目】（回答時請在依據的句子後標註編號，例如 [T1]；教材沒有提到、屬於你自己推論的部分請標註「（推論）」）']
      .concat(ctx.refs.map(refLine));
    if (ctx.patterns.length) lines.push('', '【本盤命中的格局】', ...ctx.patterns.map((p) => '- ' + p));
    return lines.join('\n');
  }

  /** kb：{ id → entry }；teachers：條目陣列；patterns：格局定義（PATTERNS） */
  function build(chart, question, kb, teachers, patterns) {
    const MAIN = new Set(Z.MAIN_STARS);
    const palaces = focusPalaces(question);
    const raw = [];
    const text = (e) => e.text.join('；');
    const src = (e) => (e.source && typeof e.source === 'object' ? e.source : {});
    const sameStars = (e, stars) => (e.stars || [e.star || '']).slice().sort().join('+') === stars.slice().sort().join('+');
    palaces.forEach((name) => {
      const i = chart.palaces.findIndex((p) => p.name === name);
      const p = chart.palaces[i];
      let mains = p.stars.filter((s) => MAIN.has(s));
      let borrowed = '';
      if (!mains.length) {
        mains = chart.palaces[(i + 6) % 12].stars.filter((s) => MAIN.has(s));
        borrowed = '（空宮借對宮）';
      }
      const where = full(pn(name));
      mains.forEach((s) => {
        const e = kb['star.' + s + '.' + (name === '交友' ? '僕役宮' : full(name))];
        if (e) raw.push(['大耕', s + '在' + where + borrowed, String(e.summary), src(e)]);
        teachers.forEach((t) => {
          if (t.type === 'star_palace' && t.palace === name && sameStars(t, [s])) raw.push([String(t.teacher), s + '在' + where + borrowed, text(t), src(t)]);
        });
      });
      if (mains.length === 2) {
        teachers.forEach((t) => {
          if (t.type === 'star_palace' && t.palace === name && sameStars(t, mains)) raw.push([String(t.teacher), mains.join('') + '在' + where + borrowed, text(t), src(t)]);
        });
      }
      Object.keys(p.sihua).forEach((star) => {
        const mk = p.sihua[star];
        teachers.forEach((t) => {
          if (t.type === 'sihua_palace' && t.palace === name && sameStars(t, ['化' + mk])) raw.push([String(t.teacher), '生年' + star + '化' + mk + '在' + where, text(t), src(t)]);
        });
      });
      let rules = 0;
      for (const t of teachers) {
        if (rules >= 2) break;
        if (t.type === 'palace_rule' && t.palace === name) { raw.push([String(t.teacher), where + '規則：' + t.title, text(t), src(t)]); rules++; }
      }
    });
    const refs = [];
    const seen = new Set();
    for (const r of raw) {
      if (refs.length >= 24) break;
      const key = r[0] + '|' + r[2];
      if (seen.has(key)) continue;
      seen.add(key);
      refs.push({ id: 'T' + (refs.length + 1), teacher: r[0], title: r[1], text: cut(r[2], 120), source: r[3] });
    }
    const hits = patterns ? Z.findPatterns(chart, patterns) : [];
    const pats = hits.slice(0, 8).map((h) => h.name + '（' + h.kind + '，在' + full(pn(h.palace)) + '）：' + cut(palaceText(h.reading), 60));
    const ctx = { palaces, refs, patterns: pats };
    ctx.block = blockOf(ctx);
    return ctx;
  }

  /** 回答裡引用到的條目 */
  function cited(ctx, answer) {
    const ids = new Set();
    const re = /(?<![A-Za-z])T(\d{1,2})(?!\d)/g;
    let m;
    while ((m = re.exec(String(answer)))) ids.add('T' + m[1]);
    return ctx.refs.filter((r) => ids.has(r.id));
  }

  const api = { FOCUS_RULES, focusPalaces, build, cited, refLine };
  if (isNode) module.exports = api;
  else root.ZiweiAiContext = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
