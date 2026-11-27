/* AI 助教的教材上下文：與 Flutter 版 lib/ai_context.dart 逐條對應（app/fixtures/ai_context.json 對跑）。 */
(function (root) {
  'use strict';
  const P = () => globalThis.ZiweiPrefs;
  const pn = (n) => (P() ? P().pn(n) : n);
  const palaceText = (s) => (P() ? P().palaceText(s) : s);
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const T = () => (isNode ? require('./tools.js') : root.ZiweiTools);
  const CT = () => (isNode ? require('./chart_text.js') : root.ZiweiChartText);
  // 飛化總表（prefs.js 的 flyingTable）：瀏覽器用已載入的 ZiweiPrefs，node 測試直接載入
  const PR = () => P() || (isNode ? require('./prefs.js') : null);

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

  const RL = () => (isNode ? require('./relations.js') : root.ZiweiRelations);
  /** 合盤與關係擴充（relation.js；判讀摘要文字） */
  const RELN = () => (isNode ? require('./relation.js')(Z, require('./extra.js')(Z)) : root.ZiweiRelation);
  const TSK = () => (isNode ? require('./time_stack.js') : root.ZiweiTimeStack);
  /** 流年命宮與提問相關宮位（最多再 2 宮）的三方四正加權、夾宮、暗合與時間疊盤摘要（同 ai_context.dart relationStackLines） */
  function relationStackLines(chart, ov, question) {
    const rl = RL(), tsk = TSK();
    if (!rl || !tsk) return [];
    const want = ['命宮'].concat(question && String(question).trim() ? focusPalaces(String(question)).filter((p) => p !== '命宮').slice(0, 2) : []);
    const layers = rl.relationLayers(chart, ov);
    const ts = tsk.timeStack(chart, '流年', { '大限': ov.decade, '流年': ov.annual, '小限': ov.small });
    const out = [];
    want.forEach((name) => {
      const i = [...Array(12).keys()].findIndex((k) => ov.annual.names[k] === name);
      if (i < 0) return;
      const r = rl.palaceRelations(chart, i, layers);
      const c = ts.cells[i];
      const t = r.tally;
      out.push('- 流年' + pn(name) + '（' + Z.ZHI[i] + '宮，疊大限' + pn(ov.decade.names[i]) + '、本命' + pn(chart.palaces[i].name) + '）：' +
        '三方四正加權 祿' + t['祿'] + ' 權' + t['權'] + ' 科' + t['科'] + ' 忌' + t['忌'] + '｜吉星 ' + t['吉'] + '・煞星 ' + t['煞']);
      const fl = r.flank.pairs.map((f) => f[0] + (f[3] ? '' : '（不成立）')).join('、');
      out.push('  夾宮：' + (fl || '無成對相夾'));
      const an = r.anhe.hua.map((h) => h[0] + h[1] + (['祿存', '大祿', '年祿'].includes(h[1]) ? '' : '化' + h[2])).join('、');
      out.push('  暗合' + Z.ZHI[r.anhe.index] + '宮・本命' + pn(chart.palaces[r.anhe.index].name) + '：' + (an || '無四化或祿'));
      const tags = [].concat(c.reverse ? ['逆反'] : [], c.weak.length ? ['影響較小'] : [], c.stack.map(([k, ls]) => k + '（' + ls.join('、') + '）'));
      out.push('  時間疊盤：凶 ' + c.bad_layers + ' 層・吉 ' + c.good_layers + ' 層' + (tags.length ? '；' + tags.join('；') : ''));
    });
    return out;
  }

  const SS = () => (isNode ? require('./star_system.js') : root.ZiweiStarSystem);
  /** 命宮（身宮、流年命宮）的中州派 60 星系原型，與本命＋大限＋流年的立體碰撞警訊（同 ai_context.dart archetypeCollisionLines） */
  function archetypeCollisionLines(chart, ov) {
    const ss = SS(), tools = T();
    if (!ss || !tools || !tools.scanCollisionRadar) return [];
    const out = [];
    const sys = (i) => ss.identifyStarSystem(chart, i);
    const m = sys(chart.mingIndex);
    out.push('- 命宮星系：' + m.systemName + '（' + m.archetype + '）：' + m.essence);
    out.push('  吉化條件：' + m.auspiciousTraits);
    out.push('  忌煞風險：' + m.inauspiciousTraits);
    if (chart.shenIndex !== chart.mingIndex) {
      const s = sys(chart.shenIndex);
      out.push('- 身宮星系（' + full(pn(chart.palaces[chart.shenIndex].name)) + '）：' + s.systemName + '（' + s.archetype + '）');
    }
    if (ov) {
      const a = sys(ov.annual.mingIndex);
      out.push('- 流年命宮星系（本命' + full(pn(chart.palaces[ov.annual.mingIndex].name)) + '）：' + a.systemName + '（' + a.archetype + '）');
    }
    const r = tools.scanCollisionRadar(chart, ov ? ov.decade : null, ov ? ov.annual : null, null);
    const items = r.items.filter((x) => x.isDanger).concat(r.items.filter((x) => !x.isDanger));
    const scope = ov ? '本命＋大限＋流年' : '本命';
    if (!items.length) out.push('- 運限碰撞（' + scope + '）：無雙忌、疊祿、羊陀重逢等重疊碰撞');
    else {
      out.push('- 運限碰撞（' + scope + '，凶 ' + r.dangerCount + '・吉 ' + r.auspiciousCount + '）：');
      items.slice(0, 6).forEach((x) => out.push('  ' + (x.isDanger ? '⚠ ' : '✓ ') + x.summary));
    }
    return out;
  }

  /** 整理來因體用、自化交感、飛化忌沖、疊宮與個人筆記／事件（同 ai_context.dart 的 buildAiInsights） */
  function buildInsights(chart, opts) {
    opts = opts || {};
    const tools = T();
    const lines = [];
    if (tools && tools.laiyinDetail) {
      const ld = tools.laiyinDetail(chart);
      const reactions = tools.birthSelfReactions(chart);
      const chains = tools.selfHuaChains(chart);
      // 與 App 的 FlyingTable.mostHit／mostClashed 相同：並列時依命宮起算的宮位順序
      const table = PR().flyingTable(chart, tools.flyingFrom);
      const names = (idxs) => (idxs.length ? idxs.map((k) => pn(chart.palaces[k].name)).join('、') : '無');
      lines.push('【來因宮與飛星結構】');
      lines.push('- 來因宮：' + full(pn(ld.palaceName)) + '（' + chart.palaces[ld.palace].gan + chart.palaces[ld.palace].zhi + '）｜對宮用位：' +
        full(pn(chart.palaces[ld.oppositePalace].name)) + '｜氣數位：' + full(pn(chart.palaces[ld.qishuPalace].name)));
      lines.push('- 飛化焦點：飛忌最多「' + names(table.mostHit('忌')) + '」｜被忌沖最多「' + names(table.mostClashed()) + '」｜飛祿最多「' + names(table.mostHit('祿')) + '」');
      reactions.slice(0, 6).forEach((r) => lines.push('- 生年×自化交感（' + full(pn(chart.palaces[r.palace].name)) + '）：' + r.summary));
      chains.slice(0, 4).forEach((c) => lines.push('- ' + c.summary));
    }

    const ov = opts.overlay;
    if (ov) {
      const ovLines = [];
      if (opts.overlayRules && Z.overlayRuleHits) {
        Z.overlayRuleHits(chart, ov, opts.overlayRules).forEach((hit) => {
          const idx = hit.index;
          const pName = pn(chart.palaces[idx].name);
          const aName = pn(ov.annual.names[idx]);
          const dName = pn(ov.decade.names[idx]);
          ovLines.push('- ' + Z.ZHI[idx] + '宮（流年' + aName + '疊大限' + dName + '／本命' + pName + '）：' + hit.rule.reading);
        });
      }
      if (opts.question && String(opts.question).trim() && Z.topicCheck) {
        focusPalaces(String(opts.question)).filter((p) => p !== '命宮').slice(0, 2).forEach((tp) => {
          const g = Z.topicCheck(chart, ov.year, tp, '吉');
          const b = Z.topicCheck(chart, ov.year, tp, '凶');
          const okStr = (r) => r.rules.filter((x) => x.ok).map((x) => x.rule).join('、') || '無';
          ovLines.push('- ' + pn(tp) + '三代引動計分：吉 ' + g.score + '/4（' + okStr(g) + '）、凶 ' + b.score + '/4（' + okStr(b) + '）');
        });
      }
      if (ovLines.length) {
        lines.push('', '【' + ov.year + '年疊宮與引動重點】', ...ovLines);
      }
      const rel = relationStackLines(chart, ov, opts.question);
      if (rel.length) lines.push('', '【' + ov.year + '年宮位四面與時間疊盤】', ...rel);
    }
    const ac = archetypeCollisionLines(chart, ov);
    if (ac.length) lines.push('', '【命宮星系原型與' + (ov ? ov.year + '年' : '') + '運限碰撞】', ...ac);

    const userLines = [];
    const notes = opts.palaceNotes;
    if (notes && typeof notes === 'object') {
      Z.PALACE_NAMES.forEach((name) => {
        const raw = notes[name];
        if (typeof raw === 'string' && raw.trim()) userLines.push('- ' + full(pn(name)) + '筆記：' + cut(raw.trim(), 120));
      });
    }
    const events = Array.isArray(opts.events) ? opts.events : [];
    if (events.length) {
      events.slice().sort((a, b) => (b.year - a.year) || ((b.month || 0) - (a.month || 0))).slice(0, 8).forEach((e) => {
        const ym = e.month >= 1 && e.month <= 12 ? (e.year + '年農曆' + e.month + '月') : (e.year + '年');
        const note = String(e.notes || '').trim();
        userLines.push('- 事件 ' + ym + ' [' + (e.direction || '') + '·' + pn(e.palace || '') + '] ' + cut(e.title || '', 40) +
          '（' + (e.outcome || '待驗證') + '）' + (note ? '：' + cut(note, 60) : ''));
      });
    }
    if (userLines.length) lines.push('', '【命主個人筆記與事件紀錄】', ...userLines);
    return palaceText(lines.join('\n'));
  }

  /** 合盤雙盤＋太歲入卦與交叉飛星的 AI 提問文本 */
  function buildSynastryDoc(opts) {
    const { me, other, synastry, deep, meName = '我方', otherName = '對方', relation = null } = opts;
    const ct = CT();
    const sm = deep.starMatch, ds = deep.decadeSync;
    const lines = [
      '【雙人合盤核心分析】',
      '- 太歲入卦：對方' + synastry.level + '柱 ' + synastry.gan + synastry.zhi + ' 落我方「' + full(pn(synastry.palace)) + '」' +
        (synastry.palace_stars.length ? '（' + synastry.palace_stars.join('、') + '）' : ''),
      '- 對方入卦四化（' + synastry.gan + '干）：' +
        synastry.sihua.map(([h, s, p]) => s + '化' + h + '→我方' + (p ? full(pn(p)) : '（不在盤上）')).join('、'),
      '- 進階合盤綜合評分：' + deep.compositeScore + ' 分',
      '- 主星與五行配對：我方 ' + (sm.meStars.join('、') || '空宮') + (sm.meBorrowed ? '(借)' : '') + ' [' + sm.meGroup + '] ↔ 對方 ' +
        (sm.otherStars.join('、') || '空宮') + (sm.otherBorrowed ? '(借)' : '') + ' [' + sm.otherGroup + ']（' + sm.summary + '）',
      '- 大限同步對照（' + ds.year + ' 年）：' + ds.note,
      ...(ds.me.crossHits.length ? ['  ・我方大限（' + ds.me.decadeLabel + '）：' + ds.me.crossHits.join('、')] : []),
      ...(ds.other.crossHits.length ? ['  ・對方大限（' + ds.other.decadeLabel + '）：' + ds.other.crossHits.join('、')] : []),
    ];
    const cls = [...deep.aCrossHighlights.slice(0, 6), ...deep.bCrossHighlights.slice(0, 6)];
    if (cls.length) {
      lines.push('- 宮干交叉飛星重點（含忌沖）：');
      cls.forEach((h) => lines.push('  ・' + h));
    }
    const rel = relation ? RELN() : null;
    if (relation && rel) lines.push('', ...rel.reportLines(relation));
    lines.push('', '【' + meName + ' 命盤】', ct ? ct.chartText(me, { footer: false }) : '',
      '', '【' + otherName + ' 命盤】', ct ? ct.chartText(other, { footer: false }) : '');
    return palaceText(lines.join('\n'));
  }

  const api = { archetypeCollisionLines, FOCUS_RULES, focusPalaces, build, cited, refLine, buildInsights, buildSynastryDoc, relationStackLines };
  if (isNode) module.exports = api;
  else root.ZiweiAiContext = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
