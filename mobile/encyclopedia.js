// mobile/encyclopedia.js - 紫微百科與驗證核心邏輯（與 flutter_app/lib/encyclopedia.dart 同規則）
(function (root) {
  'use strict';

  const CLASSIC_BOOK_ID = 'classic-patterns';
  const THEORY_NOTE_PREFIX = 'theory-note:';
  const THEORY_VERDICTS = ['待驗證', '高度應驗', '部分應驗', '多有例外'];

  const INTRO_SECTIONS = [
    {
      id: 'palaces12',
      title: '十二宮',
      subtitle: '從命宮起逆時針排，順序固定；地支的位置不動。',
      coreFormula: '命宮 → 兄弟 → 夫妻 → 子女 → 財帛 → 疾厄 → 遷移 → 交友 → 官祿 → 田宅 → 福德 → 父母',
      previewNote: '第二階段將補齊可點選換宮的互動十二宮盤面。',
    },
    {
      id: 'ming_shen',
      title: '命宮身宮',
      subtitle: '寅宮起正月順數到生月；從那一宮起子時，逆數到生時是命宮，順數到生時是身宮。',
      coreFormula: '命宮主先天格局與性格；身宮為後天重心（恆居命、福、官、遷、財、夫六宮之一）。',
      previewNote: '第二階段將提供生月 × 生時 12×12 互動對照表。',
    },
    {
      id: 'palace_gans',
      title: '宮干',
      subtitle: '依生年天干透過「五虎遁」定寅宮天干，再順排十二宮天干。',
      coreFormula: '甲己之年丙作首，乙庚之歲戊為頭，丙辛必定尋庚起，丁壬壬位順行流，戊癸之年甲寅求。',
      previewNote: '宮干即為飛星四化與自化的發射來源。',
    },
    {
      id: 'wuxing_ju',
      title: '五行局',
      subtitle: '依命宮干支納音定水二、木三、金四、土五、火六局。',
      coreFormula: '五行局決定大限起運歲數（2～6 歲）與紫微星落點計算分母。',
      previewNote: '第二階段將補齊納音反查互動卡片。',
    },
    {
      id: 'ziwei_star',
      title: '紫微星',
      subtitle: '依農曆生辰日數除以五行局數，商餘定出紫微星地支。',
      coreFormula: '商微進退定紫微，紫微確定後逆排紫微星系、斜對推出天府星系。',
      previewNote: '第二階段將提供安紫微算式步進示範。',
    },
    {
      id: 'main14',
      title: '十四主星',
      subtitle: '北斗紫微星系（6 顆）與南斗天府星系（8 顆）各司其職。',
      coreFormula: '紫微系：紫微、天機、太陽、武曲、天同、廉貞｜天府系：天府、太陰、貪狼、巨門、天相、天梁、七殺、破軍。',
      previewNote: '第二階段將提供主星雙盤對照互動檢視。',
    },
    {
      id: 'sihua',
      title: '四化',
      subtitle: '祿、權、科、忌由十天干引發四顆星曜的氣機流轉。',
      coreFormula: '生年四化看先天資源與執念；宮干飛化看人事因果；運限四化看時間引動。',
      previewNote: '可搭配本 App「四化追蹤」與「宮位飛入」功能實作。',
    },
    {
      id: 'shensha12',
      title: '十二神',
      subtitle: '長生十二神、太歲十二神與將前十二神。',
      coreFormula: '從長生到養十二階段補充能量消長，歲建與將前輔助流年細節象義。',
      previewNote: '可在盤面「雜曜」設定開啟顯示於各宮下方。',
    },
  ];

  const SOUTH_NORTH_SYSTEM_TABLE = [
    { aspect: '論斷核心', south: '三方四正｜星曜組合與格局', north: '祿權科忌｜生年四化、自化、飛宮' },
    { aspect: '用星', south: '百餘顆（十四主星、六吉六煞、祿存、天馬，另加雜曜神煞）', north: '約 18 顆（十四主星加左輔、右弼、文昌、文曲；也有僅用 15 顆）' },
    { aspect: '亮度與雜曜', south: '重視廟旺利陷與雜曜細微意象', north: '不著重亮度與多數雜曜' },
  ];

  const SOUTH_NORTH_DETAIL_COMPARE = [
    ['論斷方式', '南派以單一宮位及其三方四正為範圍，從星曜組合與亮度判讀宮位的狀態；北派著重宮位之間的四化往來，藉以追溯事件的前因後果。'],
    ['四化的運用', '南派以生年四化為主，觀察化在哪一顆星、落在哪一宮；北派除生年四化外，另看各宮宮干所飛出的四化落入何宮，以及化回本宮的自化。'],
    ['身宮與來因宮', '南派重視身宮所落的宮位（後天重心）；北派重視來因宮所落的宮位（人生緣起）。'],
    ['格局與星情', '南派重視格局（殺破狼、紫府朝垣、機月同梁格等）與星曜特性；北派以四化為優先，重視離心與向心自化，並以星性作輔助。'],
    ['常用術語', '南派：三方四正、會照、夾宮、廟旺利陷、身宮。\n北派：宮干飛化、自化、離心、向心、來因宮。'],
  ];

  const SOUTH_NORTH_SCHOOL_MAP = [
    { group: '南派', name: '三合古派（全書傳統）', focus: '星情廟旺・三方四正・九十七格', notes: '依《太微賦》《骨髓賦》定性與看吉凶成破。' },
    { group: '南派', name: '中州派（王亭之等）', focus: '六十星系・借星安宮・雙星結構', notes: '深究正曜互動與星系性質轉化。' },
    { group: '北派', name: '飛星紫微', focus: '宮干飛化・祿忌追蹤・三代疊盤', notes: '重事件因果鏈與時間應期推演。' },
    { group: '北派', name: '欽天四化', focus: '來因宮・自化平衡・男女星陰陽', notes: '重向心離心與法象生年對應。' },
    { group: '綜合', name: '現代合參派', focus: '南派定性・北派定象定應期', notes: '以格局看體質強弱，以飛化看流年觸發點。' },
  ];

  const COMMON_CLASSIC_BOOKS = [
    { chapterId: 'taiwei', title: '全書卷一〈太微賦〉', era: '明・羅洪先輯／陳希夷系統', summary: '總論星曜吉凶與夾破要訣（11 格）' },
    { chapterId: 'zhuxing_wenda', title: '全書卷一〈諸星問答論〉', era: '明《紫微斗數全書》', summary: '星曜性情問答與祿馬印星要旨（2 格）' },
    { chapterId: 'gusui', title: '全書卷二〈骨髓賦〉', era: '明《紫微斗數全書》', summary: '古書格局最大宗精華總匯（37 格）' },
    { chapterId: 'ding_gui', title: '全書卷二〈定富局／定貴局／定貧賤局〉', era: '明《紫微斗數全書》', summary: '依富貴貧賤分等舉例（20 格）' },
    { chapterId: 'quanshu_5', title: '全書卷五', era: '明《紫微斗數全書》', summary: '夾宮與廟旺細則補遺（22 格）' },
    { chapterId: 'quanji', title: '《紫微斗數全集》古歌', era: '清《紫微斗數全集》', summary: '文星拱命傳世歌訣（1 格）' },
  ];

  function patternFullText(cp) {
    return '【古書原文】' + (cp.original || '') + '\n\n【白話翻譯】' + (cp.plain || '') +
      '\n\n【成格條件】' + (cp.condition || '') + '\n\n【名家怎麼看】' + (cp.mastersView || '');
  }

  function searchPatterns(raw, query) {
    const pats = (raw && raw.patterns) || [];
    const tokens = String(query || '').trim().toLowerCase().split(/\s+/).filter(Boolean);
    if (!tokens.length) return pats;
    const chMap = new Map(((raw && raw.chapters) || []).map((c) => [c.id, c]));
    return pats.filter((p) => {
      const ch = chMap.get(p.chapter);
      const hay = [
        p.name, p.kind, ch ? ch.title : '', ch ? ch.short : '',
        ...(p.stars || []), p.original, p.plain, p.condition, p.mastersView,
      ].join(' ').toLowerCase();
      return tokens.every((t) => hay.includes(t));
    });
  }

  function groupByChapter(raw, query) {
    const items = searchPatterns(raw, query);
    const out = [];
    for (const ch of (raw && raw.chapters) || []) {
      const list = items.filter((p) => p.chapter === ch.id);
      if (list.length) out.push({ key: ch.id, label: ch.title, shortLabel: ch.short, patterns: list });
    }
    return out;
  }

  function groupByStar(raw, query, Z) {
    const zw = Z || root.Ziwei;
    const mains = (zw && zw.MAIN_STARS) || [
      '紫微', '天機', '太陽', '武曲', '天同', '廉貞',
      '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍',
    ];
    const items = searchPatterns(raw, query);
    const out = [];
    for (const s of mains) {
      const list = items.filter((p) => (p.stars || []).includes(s));
      if (list.length) out.push({ key: s, label: s, shortLabel: s, patterns: list });
    }
    const mainSet = new Set(mains);
    const other = items.filter((p) => !(p.stars || []).some((s) => mainSet.has(s)));
    if (other.length) out.push({ key: '輔煞與四化', label: '輔煞與四化', shortLabel: '輔煞/四化', patterns: other });
    return out;
  }

  const CLASSIC_TABLE_NAMES = ['定富局', '定貴局', '定貧賤局', '定雜局'];

  function groupByClassicTable(raw, query) {
    const items = searchPatterns(raw, query).filter((p) => !!p.classicTable);
    const out = [];
    for (const tbl of CLASSIC_TABLE_NAMES) {
      const list = items.filter((p) => p.classicTable && p.classicTable.table === tbl);
      if (!list.length) continue;
      list.sort((a, b) => ((a.classicTable.no || 0) - (b.classicTable.no || 0)));
      out.push({
        key: 'tbl_' + tbl,
        label: '卷一〈' + tbl + '〉（' + list.length + ' 格）',
        shortLabel: tbl,
        patterns: list,
      });
    }
    return out;
  }

  function buildClassicalRuleDataset(raw, basePatterns) {
    const baseMap = new Map(((basePatterns && basePatterns.patterns) || []).map((p) => [p.id, p]));
    const synth = [];
    for (const cp of (raw && raw.patterns) || []) {
      if (cp.classicTable && cp.classicTable.unit === '運限') continue;
      let r = null;
      if (cp.patternId && baseMap.has(cp.patternId)) {
        r = Object.assign({}, baseMap.get(cp.patternId), {
          id: cp.id, name: cp.name, kind: cp.kind, reading: cp.plain,
        });
      } else if (cp.rule) {
        r = Object.assign({}, cp.rule, {
          id: cp.id, name: cp.name, kind: cp.kind, reading: cp.plain, source: { teacher: '古書格局' },
        });
      }
      if (r) synth.push(r);
    }
    return {
      groups: (basePatterns && basePatterns.groups) || {},
      patterns: synth,
    };
  }

  function matchClassicalPatterns(Z, chart, raw, basePatterns, opts) {
    const zw = Z || root.Ziwei;
    if (!zw || !chart || !raw) return [];
    const compiled = (opts && opts.compiledRules) || buildClassicalRuleDataset(raw, basePatterns);
    const byId = new Map((raw.patterns || []).map((p) => [p.id, p]));
    const hits = zw.findPatterns(chart, compiled, null, !!(opts && opts.includeBorrowed));
    return hits
      .filter((h) => byId.has(h.id))
      .map((h) => ({
        pattern: byId.get(h.id),
        palaceIndex: h.index,
        palaceName: h.palace,
        borrowed: !!h.borrowed,
      }));
  }

  function chartsFromExamples(Z, examples, school) {
    const zw = Z || root.Ziwei;
    const p2 = (n) => String(n).padStart(2, '0');
    const out = [];
    for (const ex of examples || []) {
      const dt = ex.dt;
      const gender = ex.gender || '男';
      if (!Array.isArray(dt) || dt.length < 5) continue;
      try {
        const chart = zw.chartFromSolar({ y: dt[0], m: dt[1], d: dt[2], h: dt[3], mi: dt[4] }, gender, school || {});
        out.push({
          id: String(ex.id || ''),
          title: String(ex.title || '範例盤'),
          subtitle: dt[0] + '-' + p2(dt[1]) + '-' + p2(dt[2]) + ' ' + p2(dt[3]) + ':' + p2(dt[4]) + ' ' + gender + (ex.chapter ? ' · ' + ex.chapter : ''),
          chart,
        });
      } catch (_) {}
    }
    return out;
  }

  function patternFrequencyStats(Z, samples, raw, basePatterns) {
    const compiled = buildClassicalRuleDataset(raw, basePatterns);
    const counts = new Map(((raw && raw.patterns) || []).map((p) => [p.id, 0]));
    for (const s of samples || []) {
      const seen = new Set();
      for (const h of matchClassicalPatterns(Z, s.chart, raw, basePatterns, { compiledRules: compiled, includeBorrowed: true })) {
        if (!seen.has(h.pattern.id)) {
          seen.add(h.pattern.id);
          counts.set(h.pattern.id, (counts.get(h.pattern.id) || 0) + 1);
        }
      }
    }
    const rows = ((raw && raw.patterns) || []).map((cp) => {
      const count = counts.get(cp.id) || 0;
      const total = (samples || []).length;
      return { pattern: cp, count, total, ratio: total ? count / total : 0 };
    });
    rows.sort((a, b) => (b.count !== a.count ? b.count - a.count : a.pattern.index - b.pattern.index));
    return rows;
  }

  function verifyClassicalPattern(Z, pattern, samples, raw, basePatterns, allEvents) {
    const zw = Z || root.Ziwei;
    const pn = (zw && zw.pn) || ((s) => s);
    const compiled = buildClassicalRuleDataset(raw, basePatterns);
    const matches = [];
    for (const s of samples || []) {
      const palaces = [];
      for (const h of matchClassicalPatterns(zw, s.chart, raw, basePatterns, { compiledRules: compiled, includeBorrowed: true })) {
        if (h.pattern.id === pattern.id) {
          const pName = pn(h.palaceName);
          if (!palaces.includes(pName)) palaces.push(pName);
        }
      }
      if (!palaces.length) continue;
      const evs = [];
      if (s.record && Array.isArray(allEvents)) {
        const key1 = s.record.id;
        const key2 = s.record.date + '|' + s.record.time + '|' + s.record.gender;
        for (const e of allEvents) {
          if (e && (e.profile === key1 || e.profile === key2)) evs.push(e);
        }
      }
      matches.push({ sample: s, palaces, events: evs });
    }
    const totalSamples = (samples || []).length;
    return {
      pattern,
      matchedCount: matches.length,
      totalSamples,
      rate: totalSamples ? matches.length / totalSamples : 0,
      matches,
    };
  }

  function marksForClassicalPattern(SM, learning, cp) {
    return SM ? SM.marksOf(learning, CLASSIC_BOOK_ID, cp.index) : [];
  }

  function allClassicMarks(SM, learning, raw) {
    if (!SM) return [];
    const byIdx = new Map(((raw && raw.patterns) || []).map((p) => [p.index, p]));
    return SM.allMarks(learning)
      .filter(([, v]) => v.book === CLASSIC_BOOK_ID)
      .map((entry) => ({ entry, pattern: byIdx.get(+entry[1].page) || null }));
  }

  function linkTeacherEntries(cp, teachAll, limit) {
    if (!Array.isArray(teachAll) || !teachAll.length) return [];
    const zw = root.Ziwei;
    const mainSet = new Set((zw && zw.MAIN_STARS) || []);
    const pStars = cp.stars || [];
    const mains = pStars.filter((s) => mainSet.has(s));
    const starSet = new Set(mains.length ? mains : pStars);
    const scored = [];
    for (const e of teachAll) {
      const title = String(e.title || '');
      const star = String(e.star || '');
      const stars = Array.isArray(e.stars) ? e.stars.map(String) : [];
      const text = Array.isArray(e.text) ? e.text.join(' ') : String(e.text || '');
      let score = 0;
      if (title.includes(cp.name) || text.includes(cp.name)) score += 10;
      if (star && starSet.has(star)) score += 4;
      if (stars.some((s) => starSet.has(s))) score += 3;
      if (score >= 4) scored.push([score, e]);
    }
    scored.sort((a, b) => b[0] - a[0]);
    return scored.slice(0, limit || 8).map(([, e]) => ({
      teacher: String(e.teacher || '老師教材'),
      title: String(e.title || ''),
      summary: (Array.isArray(e.text) ? e.text.slice(0, 3).join('；') : String(e.text || '')),
      book: String((e.source && e.source.book) || ''),
      pages: (e.source && Array.isArray(e.source.pages) ? e.source.pages : []),
    }));
  }

  const theoryNoteKey = (pid) => THEORY_NOTE_PREFIX + pid;

  function readTheoryNote(learning, pid) {
    const raw = learning && learning[theoryNoteKey(pid)];
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
    if (typeof raw.note !== 'string' || typeof raw.verdict !== 'string') return null;
    return Object.assign({}, raw);
  }

  function buildTheoryNoteValue(pid, verdict, note, now) {
    return {
      patternId: pid,
      verdict: THEORY_VERDICTS.includes(verdict) ? verdict : THEORY_VERDICTS[0],
      note: String(note || '').trim(),
      updatedAt: (now || new Date()).toISOString(),
    };
  }

  function analyzeSouthNorth(Z, T, chart, raw, basePatterns) {
    const zw = Z || root.Ziwei;
    const tools = T || root.ZiweiTools;
    const pn = zw.pn || ((s) => s);
    const mainSet = new Set(zw.MAIN_STARS || []);
    const auxSet = new Set(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫']);
    const ming = chart.palaces.find((p) => p.name === '命宮') || chart.palaces[chart.mingIndex];
    const shen = chart.palaces[chart.shenIndex] || ming;

    const starDesc = (p) => {
      const m = (p.stars || []).filter((s) => mainSet.has(s));
      if (!m.length) return '空宮（借對宮主星）';
      return m.map((s) => {
        const b = (p.brightness && p.brightness[s]) || '';
        return b ? s + '(' + b + ')' : s;
      }).join('、');
    };

    const szzStars = {};
    for (const idx of zw.sanfangSizheng(ming.index)) {
      const p = chart.palaces[idx];
      szzStars[pn(p.name) + '(' + p.zhi + ')'] = (p.stars || []).filter((s) => mainSet.has(s) || auxSet.has(s));
    }
    const matchedClassics = matchClassicalPatterns(zw, chart, raw, basePatterns, { includeBorrowed: true });

    const ly = tools.laiyinDetail(chart);
    const natalHuaRows = ly.birthStars.map((b) => '生年化' + b.hua + ' → ' + b.star + '（' + b.yinYang + '）');
    const allSelf = tools.selfHuaOf(chart);
    const selfHuaCentrifugal = allSelf.filter((sh) => !sh.centripetal).map((sh) => pn(chart.palaces[sh.palace].name) + ' ' + sh.star + '離心自化' + sh.hua);
    const selfHuaCentripetal = allSelf.filter((sh) => sh.centripetal).map((sh) => pn(chart.palaces[sh.palace].name) + ' ' + sh.star + '向心自化' + sh.hua);

    const hitNames = Array.from(new Set(matchedClassics.map((h) => h.pattern.name)));
    const p2 = (n) => String(n).padStart(2, '0');
    const bs = chart.birthSolar || { y: chart.birthY, m: chart.birthM, d: chart.birthD };
    return {
      chartSummary: bs.y + '-' + p2(bs.m) + '-' + p2(bs.d) + ' ' + chart.gender + '｜' + chart.bureau + '｜命主' + (chart.mingzhu || '') + '・身主' + (chart.shenzhu || ''),
      mingBrightnessSummary: ming.gan + ming.zhi + '宮 ' + starDesc(ming),
      shenInfo: pn(shen.name) + '（' + shen.gan + shen.zhi + '）',
      szzStars,
      matchedClassics,
      laiyinPalace: pn(ly.palaceName) + '（' + chart.palaces[ly.palace].gan + chart.palaces[ly.palace].zhi + '）',
      laiyinMeaning: ly.meaning,
      natalHuaRows,
      selfHuaCentrifugal,
      selfHuaCentripetal,
      synthesisComment: '南派看「' + starDesc(ming) + '」與身宮【' + pn(shen.name) + '】之格局體質' +
        (hitNames.length ? '（命中 ' + hitNames.slice(0, 3).join('、') + '）' : '') +
        '；北派從來因宮【' + pn(ly.palaceName) + '】觀察生年四化與' + allSelf.length + '組自化流向，以體質定厚薄、以四化定引動時間。',
    };
  }

  /**
   * 判一張命盤的《紫微斗數全書》卷一〈定雜局〉8 條運限格；不混入本命格列表。
   */
  function detectDingZa(Z, chart, opts) {
    const zw = Z || root.Ziwei;
    if (!zw || !chart) return [];
    const ss = (opts && opts.shensha) || root.Shensha || (typeof require === 'function' ? require('./shensha.js') : null);
    const shaStars = new Set(['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫']);
    const jiStars = new Set(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬']);
    const muZhi = new Set([1, 4, 7, 10]); // 丑辰未戌
    const mainSet = new Set(zw.MAIN_STARS || []);
    const ageFilter = opts && opts.age != null ? opts.age : null;
    const pn = (zw && zw.pn) || ((s) => s);

    const kongSet = new Set();
    if (ss && typeof ss.shenshaByPalace === 'function') {
      const byPal = ss.shenshaByPalace(chart, true);
      const kongNames = ['旬空', '副旬空', '截空', '副截空'];
      for (let b = 0; b < 12; b++) {
        const list = byPal[b] || [];
        if (kongNames.some((k) => list.includes(k))) kongSet.add(b);
      }
    }
    for (const p of chart.palaces) {
      if ((p.stars || []).includes('地空') || (p.stars || []).includes('地劫')) kongSet.add(p.index);
    }

    const isWeakPalace = (b) => {
      const p = chart.palaces[b];
      const mains = (p.stars || []).filter((s) => mainSet.has(s));
      if (!mains.length) return true;
      return mains.every((s) => (p.brightness && p.brightness[s]) === '陷');
    };
    const isStrongPalace = (b) => {
      const p = chart.palaces[b];
      return (p.stars || []).filter((s) => mainSet.has(s))
        .some((s) => { const br = p.brightness && p.brightness[s]; return br === '廟' || br === '旺'; });
    };
    const jiCountIn = (bs) => {
      let n = 0;
      for (const b of bs) {
        const p = chart.palaces[b];
        for (const s of (p.stars || [])) {
          if (jiStars.has(s)) n++;
          const mk = p.sihua && p.sihua[s];
          if (mainSet.has(s) && mk && mk !== '忌') n++;
        }
      }
      return n;
    };
    const shaCountIn = (bs) => {
      let n = 0;
      for (const b of bs) {
        for (const s of (chart.palaces[b].stars || [])) {
          if (shaStars.has(s)) n++;
        }
      }
      return n;
    };
    const isXianHao = (b) => {
      const szz = zw.sanfangSizheng(b);
      return isStrongPalace(b) && jiCountIn(szz) >= 2 && shaCountIn(szz) <= 1;
    };
    const hasLu = (b) => {
      const p = chart.palaces[b];
      return (p.stars || []).includes('祿存') || Object.values(p.sihua || {}).includes('祿');
    };

    const dxs = chart.palaces
      .filter((p) => Array.isArray(p.decade))
      .map((p) => ({ start: p.decade[0], end: p.decade[1], idx: p.index }))
      .sort((a, b) => a.start - b.start);

    const out = [];
    const addHit = (no, name, note, status, unit, start, end, b, detail) => {
      if (ageFilter !== null) {
        const hit = unit === '大限' ? (ageFilter >= start && ageFilter <= end) : (ageFilter === start || ageFilter === end);
        if (!hit) return;
      }
      const p = chart.palaces[b];
      out.push({
        no,
        name,
        note,
        status,
        unit,
        startAge: start,
        endAge: end,
        palaceIndex: b,
        palaceName: pn(p.name) + '(' + p.zhi + ')',
        detail: detail || '',
      });
    };

    const mingWeak = isWeakPalace(chart.mingIndex);
    const shenWeak = isWeakPalace(chart.shenIndex);
    const mingHasMain = (chart.palaces[chart.mingIndex].stars || []).some((s) => mainSet.has(s));
    const mingHasSha = (chart.palaces[chart.mingIndex].stars || []).some((s) => shaStars.has(s));

    // 1. 風雲際會
    if (mingWeak && shenWeak) {
      for (const dx of dxs) {
        const szz = zw.sanfangSizheng(dx.idx);
        if (szz.some(hasLu) && szz.some((b) => (chart.palaces[b].stars || []).includes('天馬'))) {
          addHit(1, '風雲際會', '身命雖弱，二限逢祿馬是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
        }
      }
    }
    // 2. 錦上添花
    if (mingHasSha) {
      for (const dx of dxs) {
        if (isXianHao(dx.idx)) {
          addHit(2, '錦上添花', '謂限破惡星而行吉地是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
        }
      }
    }
    // 3. 祿衰馬困
    for (const dx of dxs) {
      if ((chart.palaces[dx.idx].stars || []).includes('七殺')) {
        const szz = zw.sanfangSizheng(dx.idx);
        const luEmpty = szz.some((b) => hasLu(b) && kongSet.has(b));
        const maEmpty = szz.some((b) => (chart.palaces[b].stars || []).includes('天馬') && kongSet.has(b));
        if (luEmpty || maEmpty) {
          addHit(3, '祿衰馬困', '限逢七殺，祿馬空亡是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
        }
      }
    }
    // 4. 衣錦還鄉
    const earlyList = dxs.filter((d) => d.end < 40);
    const earlyWeak = earlyList.length > 0 && earlyList.every((d) => !isXianHao(d.idx));
    if (earlyWeak) {
      for (const dx of dxs) {
        if (dx.start >= 40 && muZhi.has(dx.idx) && isStrongPalace(dx.idx)) {
          addHit(4, '衣錦還鄉', '少年不遂，四十後行墓運是也', 'disputed', '大限', dx.start, dx.end, dx.idx);
        }
      }
    }
    // 5. 步數無依
    for (let i = 0; i + 1 < dxs.length; i++) {
      const a = dxs[i], b = dxs[i + 1];
      if (!isXianHao(a.idx) && !isStrongPalace(a.idx) && !isXianHao(b.idx) && !isStrongPalace(b.idx)) {
        addHit(5, '步數無依', '前限接後限，連綿不分是也', 'disputed', '大限', a.start, b.end, b.idx,
          '第 ' + a.start + '–' + a.end + ' 歲與第 ' + b.start + '–' + b.end + ' 歲連續兩大限均偏弱');
      }
    }
    // 6. 水上駕星
    const annualGrade = (vAge) => {
      const b = (((chart.lunar.year + vAge - 1) - 4) % 12 + 12) % 12;
      const p = chart.palaces[b];
      const selfSha = (p.stars || []).filter((s) => shaStars.has(s)).length;
      const selfJi = Object.values(p.sihua || {}).includes('忌');
      if (selfJi || selfSha >= 2) return 'xiong';
      const szz = zw.sanfangSizheng(b);
      if (szz.some(hasLu) || jiCountIn(szz) >= 2) return 'ji';
      return 'ping';
    };
    const maxAge = dxs.length ? dxs[dxs.length - 1].end : 90;
    for (let a = 1; a < maxAge; a++) {
      const g1 = annualGrade(a), g2 = annualGrade(a + 1);
      if ((g1 === 'ji' && g2 === 'xiong') || (g1 === 'xiong' && g2 === 'ji')) {
        const b2 = (((chart.lunar.year + a) - 4) % 12 + 12) % 12;
        addHit(6, '水上駕星', '一年好，一年不好是也', 'disputed', '流年', a, a + 1, b2,
          '虛歲 ' + a + '–' + (a + 1) + ' 歲吉凶交替');
      }
    }
    // 7. 吉凶相伴
    if (mingHasMain) {
      for (const dx of dxs) {
        if (isXianHao(dx.idx)) {
          addHit(7, '吉凶相伴', '命有主星，限前則發，限衰不發是也', 'disputed', '大限', dx.start, dx.end, dx.idx);
        }
      }
    }
    // 8. 枯木逢春
    if (mingWeak) {
      for (const dx of dxs) {
        if (isXianHao(dx.idx)) {
          addHit(8, '枯木逢春', '謂命衰限好是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
        }
      }
    }
    out.sort((a, b) => (a.no !== b.no ? a.no - b.no : (a.startAge || 0) - (b.startAge || 0)));
    return out;
  }

  function findClassicalParagraph(lib, paragraphId) {
    if (!lib || !Array.isArray(lib.books) || !paragraphId) return null;
    for (const b of lib.books) {
      for (const c of (b.chapters || [])) {
        for (const p of (c.paragraphs || [])) {
          if (p.id === paragraphId) return { book: b, chapter: c, paragraph: p };
        }
      }
    }
    return null;
  }

  function searchClassicalTexts(lib, query) {
    if (!lib || !Array.isArray(lib.books)) return [];
    const tokens = String(query || '').trim().toLowerCase().split(/\s+/).filter(Boolean);
    if (!tokens.length) return [];
    const out = [];
    for (const b of lib.books) {
      for (const c of (b.chapters || [])) {
        for (const p of (c.paragraphs || [])) {
          const hay = [b.title, c.title, p.title, p.text, p.plain, (p.patternIds || []).join(' ')].join(' ').toLowerCase();
          if (tokens.every((t) => hay.includes(t))) {
            out.push({ book: b, chapter: c, paragraph: p });
          }
        }
      }
    }
    return out;
  }

  const api = {
    CLASSIC_BOOK_ID,
    CLASSIC_TABLE_NAMES,
    THEORY_NOTE_PREFIX,
    THEORY_VERDICTS,
    INTRO_SECTIONS,
    SOUTH_NORTH_SYSTEM_TABLE,
    SOUTH_NORTH_DETAIL_COMPARE,
    SOUTH_NORTH_SCHOOL_MAP,
    COMMON_CLASSIC_BOOKS,
    patternFullText,
    searchPatterns,
    groupByChapter,
    groupByStar,
    groupByClassicTable,
    buildClassicalRuleDataset,
    matchClassicalPatterns,
    detectDingZa,
    findClassicalParagraph,
    searchClassicalTexts,
    chartsFromExamples,
    patternFrequencyStats,
    verifyClassicalPattern,
    marksForClassicalPattern,
    allClassicMarks,
    linkTeacherEntries,
    theoryNoteKey,
    readTheoryNote,
    buildTheoryNoteValue,
    analyzeSouthNorth,
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.ZiweiEncyclopedia = api;
})(typeof window !== 'undefined' ? window : globalThis);
