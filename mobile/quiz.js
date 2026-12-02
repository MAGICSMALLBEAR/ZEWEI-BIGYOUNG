// mobile/quiz.js - 看盤題庫：從命盤自動出選擇題、答案由排盤程式算出（與 flutter_app/lib/quiz.dart 同規則，app/fixtures/quiz_questions.json 對跑）
// 題目只用排盤結果，不用人工出題；同一個種子永遠出同一題。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(
      require('./ziwei.js'),
      require('./tools.js'),
      require('./relations.js'),
      require('./star_system.js'),
      require('./shensha.js'),
      require('./bazi.js')(require('./ziwei.js')),
      require('./cards.js'),
      root
    );
  } else {
    root.ZiweiQuiz = factory(
      root.Ziwei,
      root.ZiweiTools,
      root.ZiweiRelations,
      root.ZiweiStarSystem,
      root.Shensha,
      root.Bazi,
      root.ZiweiCards,
      root
    );
  }
})(typeof self !== 'undefined' ? self : this, function (Z, T, R, S, SH, BZ, CD, root) {
  'use strict';

  const TYPES = [
    { id: 'mingSystem', name: '命宮主星與星系', level: '初', category: '盤面基礎' },
    { id: 'birthHua', name: '生年四化落宮', level: '初', category: '四化飛星' },
    { id: 'flyJi', name: '宮干化忌沖哪宮', level: '中', category: '四化飛星' },
    { id: 'selfHua', name: '自化', level: '中', category: '四化飛星' },
    { id: 'sanfangSha', name: '三方四正的煞', level: '中', category: '宮位四面' },
    { id: 'flank', name: '夾宮', level: '中', category: '宮位四面' },
    { id: 'annualMing', name: '流年命宮', level: '初', category: '運限' },
    { id: 'decadeJi', name: '大限化忌', level: '中', category: '運限' },
    // 盤面基礎（10）
    { id: 'shenPalace', name: '身宮所在', level: '初', category: '盤面基礎' },
    { id: 'bureau', name: '五行局', level: '初', category: '盤面基礎' },
    { id: 'mingZhu', name: '命主星', level: '初', category: '盤面基礎' },
    { id: 'shenZhu', name: '身主星', level: '初', category: '盤面基礎' },
    { id: 'starBrightness', name: '星曜廟旺平陷', level: '中', category: '盤面基礎' },
    { id: 'starPalace', name: '某主星在何宮', level: '初', category: '盤面基礎' },
    { id: 'emptyBorrow', name: '空宮借對宮主星', level: '初', category: '盤面基礎' },
    { id: 'laiyinPalace', name: '來因宮', level: '中', category: '盤面基礎' },
    { id: 'twelveGods', name: '十二神煞位置', level: '中', category: '盤面基礎' },
    { id: 'kongWang', name: '旬空與截空', level: '進', category: '盤面基礎' },
    // 四化飛星（7）
    { id: 'flyLu', name: '某宮化祿飛入何宮', level: '中', category: '四化飛星' },
    { id: 'birthSelfReact', name: '生年與自化同宮互動', level: '進', category: '四化飛星' },
    { id: 'luJiSame', name: '雙象／祿忌同宮', level: '中', category: '四化飛星' },
    { id: 'traceStep', name: '忌轉忌／祿轉祿落點', level: '進', category: '四化飛星' },
    { id: 'faxiang', name: '自化歸生年法象', level: '進', category: '四化飛星' },
    { id: 'specialJi', name: '特殊忌格辨識', level: '進', category: '四化飛星' },
    { id: 'sixInOut', name: '六內六外判讀', level: '中', category: '四化飛星' },
    // 宮位四面（3）
    { id: 'sanheGong', name: '三方雙星拱', level: '中', category: '宮位四面' },
    { id: 'anhePalace', name: '暗合宮位置', level: '初', category: '宮位四面' },
    { id: 'anheHua', name: '暗祿／暗忌', level: '進', category: '宮位四面' },
    // 運限（7）
    { id: 'decadeAge', name: '幾歲進入哪個大限', level: '初', category: '運限' },
    { id: 'xiaoxianPalace', name: '今年小限在哪一宮', level: '中', category: '運限' },
    { id: 'tongxianPalace', name: '童限在哪一宮', level: '進', category: '運限' },
    { id: 'annualHua', name: '今年流年四化在何星', level: '中', category: '運限' },
    { id: 'annualOverlay', name: '流年某宮疊本命何宮', level: '中', category: '運限' },
    { id: 'lunarMonthMing', name: '農曆流月命宮', level: '中', category: '運限' },
    { id: 'timeStackLayer', name: '三層疊宮落點判斷', level: '進', category: '運限' },
    // 格局（2）
    { id: 'patternMatch', name: '命盤成格判斷', level: '中', category: '格局' },
    { id: 'zhongzhouPattern', name: '中州派格局掃描', level: '進', category: '格局' },
    // 教材內容（3）
    { id: 'starInPalaceKb', name: '星曜落宮講義重點', level: '中', category: '教材內容' },
    { id: 'sihuaCardMeaning', name: '四化牌卡象義', level: '初', category: '教材內容' },
    { id: 'overlayRuleText', name: '進階疊宮規則對應', level: '進', category: '教材內容' },
    // 八字輔助（4）
    { id: 'baziDayMaster', name: '日主五行與強弱', level: '中', category: '八字輔助' },
    { id: 'baziTenGod', name: '八字天干十神', level: '中', category: '八字輔助' },
    { id: 'baziNayin', name: '年柱六十甲子納音', level: '進', category: '八字輔助' },
    { id: 'baziLuckAge', name: '八字起運歲數與順逆', level: '中', category: '八字輔助' },
  ];
  /** 題庫小盤只列答題用得到的星：14 主星、六吉、祿存天馬、六煞（同 App Quiz.boardStars） */
  const BOARD_STARS = [...Z.MAIN_STARS, '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬',
    '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
  /** 小盤宮位位置：地支 → [列, 欄]（巳午未申在上、寅丑子亥在下） */
  const CELL = { 5: [0, 0], 6: [0, 1], 7: [0, 2], 8: [0, 3], 4: [1, 0], 9: [1, 3], 3: [2, 0], 10: [2, 3], 2: [3, 0], 1: [3, 1], 0: [3, 2], 11: [3, 3] };
  const HUA = ['祿', '權', '科', '忌'];
  const SHA = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
  const FLANK_NAMES = ['紫府夾', '日月夾', '昌曲夾', '左右夾', '魁鉞夾', '火鈴夾', '空劫夾', '羊陀夾'];
  const NO_FLANK = '沒有成對相夾';
  const SRC_REL = '簡少年 ch11-1 宮位四面（三方四正、夾宮）';

  /** mulberry32：兩端同一串亂數 */
  function rng(seed) {
    let a = seed >>> 0;
    return function () {
      a = (a + 0x6D2B79F5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  const pick = (r, n) => Math.floor(r() * n);
  function shuffle(r, arr) {
    const a = arr.slice();
    for (let i = a.length - 1; i > 0; i--) {
      const j = pick(r, i + 1);
      const t = a[i]; a[i] = a[j]; a[j] = t;
    }
    return a;
  }
  /** 正解＋從 pool 挑 3 個不同的錯誤選項，再打亂；回傳 [options, answer] */
  function options(r, answer, pool) {
    const wrong = shuffle(r, pool.filter((x, i) => x !== answer && pool.indexOf(x) === i)).slice(0, 3);
    const opts = shuffle(r, [answer, ...wrong]);
    return [opts, opts.indexOf(answer)];
  }

  /** 隨機生辰（1940–2009 年，日期 1–28 日），同一個種子同一個人 */
  function randomBirth(seed) {
    const r = rng(seed);
    return { y: 1940 + pick(r, 70), m: 1 + pick(r, 12), d: 1 + pick(r, 28), h: pick(r, 24), mi: pick(r, 60), gender: r() < 0.5 ? '男' : '女' };
  }

  const nameOf = (chart, i) => chart.palaces[i].name;
  /** 宮名加「宮」：命宮不重複（命宮、夫妻宮） */
  const pn = (chart, i) => { const n = chart.palaces[i].name; return n === '命宮' ? n : n + '宮'; };
  const focusOf = (opts) => (opts && opts.focus != null ? opts.focus : null);
  const palaceNames = (chart) => chart.palaces.map((p) => p.name);
  const mainsOf = (chart, i) => chart.palaces[i].stars.filter((s) => Z.MAIN_STARS.includes(s));
  function systemLabel(chart, i) {
    const p = S.identifyStarSystem(chart, i);
    if (!p.mainStars.length) return '空宮無正曜';
    return p.mainStars.join('') + (p.mainStars.length === 1 ? '獨坐' : '') + (p.isBorrowed ? '（借對宮）' : '');
  }
  function starPalace(chart, star) {
    const p = chart.palaces.find((x) => x.stars.includes(star));
    return p ? p.index : -1;
  }

  function flankQuestion(chart, r, i, rel, pairs) {
    const base = pairs.map((p) => FLANK_NAMES.find((f) => p[0].startsWith(f)));
    const answer = base.join('、');
    const [opts, ans] = options(r, answer, [...FLANK_NAMES.filter((f) => !base.includes(f)), NO_FLANK]);
    const [left, right] = rel.flank.index;
    return {
      prompt: pn(chart, i) + '被哪些星成對相夾？', options: opts, answer: ans,
      basis: '左右鄰宮是' + nameOf(chart, left) + '、' + nameOf(chart, right) + '：' + pairs.map((p) => p[2].join('與') + '成' + p[0] +
        (p[3] ? '' : '（本宮沒有煞忌，羊陀夾不成立）')).join('；') + '。',
      source: SRC_REL,
    };
  }

  const fullPalace = (n) => (n === '交友' ? '僕役宮' : (n.endsWith('宮') ? n : n + '宮'));
  const kbMapCache = new WeakMap();
  const kbById = (kb, id) => {
    if (!kb || !Array.isArray(kb.entries)) return null;
    let m = kbMapCache.get(kb);
    if (!m) {
      m = new Map();
      kb.entries.forEach((e) => m.set(e.id, e));
      kbMapCache.set(kb, m);
    }
    return m.get(id) || null;
  };
  const shOf = () => SH || (typeof Shensha !== 'undefined' ? Shensha : null);
  const bzOf = (opts) => (opts && opts.bazi) || BZ || root.Bazi || null;
  const cdOf = (opts) => (opts && opts.cards) || CD || root.ZiweiCards || null;

  const makers = {
    mingSystem(chart, r, cfg) {
      const f = focusOf(cfg), i = f != null ? f : chart.mingIndex;
      const answer = systemLabel(chart, i);
      const pool = [];
      for (let j = 0; j < 12; j++) if (j !== i) pool.push(systemLabel(chart, j));
      const prof = S.identifyStarSystem(chart, i);
      const [o, ans] = options(r, answer, pool);
      const own = mainsOf(chart, i);
      return {
        prompt: pn(chart, i) + '是哪一個星系？（' + (i === chart.mingIndex ? '命宮' : '本宮') + '沒有主星時借對宮）', options: o, answer: ans,
        basis: pn(chart, i) + '在' + chart.palaces[i].zhi + '，' + (own.length ? '主星' + own.join('、') : '本宮沒有主星，借對宮' + nameOf(chart, Z.opposite(i)) + '的' + (prof.mainStars.join('、') || '（對宮也沒有主星）')) +
          '，是「' + answer + '」，中州派原型「' + prof.archetype + '」。',
        source: '中州派 60 星系',
      };
    },
    birthHua(chart, r) {
      const hua = HUA[pick(r, 4)];
      let star = null, at = -1;
      for (const p of chart.palaces) {
        for (const s of Object.keys(p.sihua)) if (at < 0 && p.sihua[s] === hua) { star = s; at = p.index; }
      }
      if (at < 0) return null;
      const [opts, ans] = options(r, nameOf(chart, at), palaceNames(chart));
      return {
        prompt: '生年化' + hua + '在哪一宮？', options: opts, answer: ans,
        basis: Z.GAN[chart.yearGan] + '年生，生年化' + hua + '是' + star + '，' + star + '坐' + pn(chart, at) + '（' + chart.palaces[at].zhi + '）。',
        source: '生年四化',
      };
    },
    flyJi(chart, r, cfg) {
      const f = focusOf(cfg), s = f != null ? f : pick(r, 12);
      const ji = T.flyingFrom(chart, s).find((m) => m.hua === '忌');
      if (!ji) return null;
      const chong = Z.opposite(ji.target);
      const [opts, ans] = options(r, nameOf(chart, chong), palaceNames(chart));
      return {
        prompt: pn(chart, s) + '宮干' + chart.palaces[s].gan + '化忌，沖哪一宮？', options: opts, answer: ans,
        basis: chart.palaces[s].gan + '干化忌是' + ji.star + '，' + ji.star + '在' + pn(chart, ji.target) + '，忌入' + nameOf(chart, ji.target) +
          '、沖對宮' + nameOf(chart, chong) + '。' + (ji.target === s ? '（忌星就在本宮，是自化忌）' : ''),
        source: '宮干飛化（忌沖對宮）',
      };
    },
    selfHua(chart, r) {
      const own = T.selfHuaOf(chart).filter((x) => x.kind === '離心');
      if (!own.length) return null;
      const hit = own[pick(r, own.length)];
      const has = new Set(own.filter((x) => x.hua === hit.hua).map((x) => x.palace));
      const pool = palaceNames(chart).filter((n, j) => !has.has(j));
      if (pool.length < 3) return null;
      const [opts, ans] = options(r, nameOf(chart, hit.palace), pool);
      return {
        prompt: '下列哪一宮有自化' + hit.hua + '（本宮宮干化出本宮的星，離心自化）？', options: opts, answer: ans,
        basis: pn(chart, hit.palace) + '宮干' + chart.palaces[hit.palace].gan + '，化' + hit.hua + '是' + hit.star + '，' + hit.star + '就在本宮，所以是自化' + hit.hua + '。',
        source: '自化（離心）',
      };
    },
    sanfangSha(chart, r, cfg) {
      const f = focusOf(cfg), i = f != null ? f : pick(r, 12);
      const rel = R.palaceRelations(chart, i);
      const parts = rel.szz.map((x) => x.role + nameOf(chart, x.index) + '：' + (x.bad.length ? x.bad.join('、') : '無'));
      const n = rel.szz.reduce((a, x) => a + x.bad.length, 0);
      const [opts, ans] = options(r, String(n), ['0', '1', '2', '3', '4', '5', '6']);
      return {
        prompt: pn(chart, i) + '的三方四正（本宮、對宮、兩個三合宮）共有幾顆六煞（擎羊、陀羅、火星、鈴星、地空、地劫）？', options: opts, answer: ans,
        basis: parts.join('；') + '，共 ' + n + ' 顆。', source: SRC_REL,
      };
    },
    flank(chart, r, cfg) {
      const f = focusOf(cfg);
      if (f != null) {
        // 指定宮位（範例盤練習）：沒有成對相夾時正解就是「沒有成對相夾」
        const rel = R.palaceRelations(chart, f);
        const pairs = rel.flank.pairs.filter((p) => FLANK_NAMES.some((x) => p[0].startsWith(x)));
        if (!pairs.length) {
          const [o, ans] = options(r, NO_FLANK, FLANK_NAMES);
          return {
            prompt: pn(chart, f) + '被哪些星成對相夾？', options: o, answer: ans,
            basis: '左右鄰宮是' + nameOf(chart, rel.flank.index[0]) + '、' + nameOf(chart, rel.flank.index[1]) + '，沒有成對相夾的星。', source: SRC_REL,
          };
        }
        return flankQuestion(chart, r, f, rel, pairs);
      }
      const cand = [];
      for (let j = 0; j < 12; j++) {
        const rel = R.palaceRelations(chart, j);
        const pairs = rel.flank.pairs.filter((p) => FLANK_NAMES.some((f) => p[0].startsWith(f)));
        if (pairs.length) cand.push([j, rel, pairs]);
      }
      if (!cand.length) return null;
      const [i, rel, pairs] = cand[pick(r, cand.length)];
      return flankQuestion(chart, r, i, rel, pairs);
    },
    annualMing(chart, r, opts) {
      const year = (opts && opts.year ? opts.year : 2026) - 5 + pick(r, 11);
      const per = Z.yearPeriod(chart, year);
      const at = per.mingIndex;
      const [o, ans] = options(r, nameOf(chart, at), palaceNames(chart));
      return {
        prompt: year + ' 年（' + per.gz + '年）流年命宮在本命哪一宮？', options: o, answer: ans,
        basis: per.gz + '年地支' + Z.ZHI[per.zhi] + '，流年命宮在' + Z.ZHI[per.zhi] + '宮，本命這一格是' + nameOf(chart, at) + '。',
        source: '流年命宮（以流年地支起）',
      };
    },
    decadeJi(chart, r) {
      const ps = chart.palaces.filter((p) => p.decade && p.decade[0] <= 80);
      if (!ps.length) return null;
      const p = ps[pick(r, ps.length)];
      const per = Z.decadeOf(chart, p.decade[0]);
      const star = per.sihua['忌'];
      const at = starPalace(chart, star);
      if (at < 0) return null;
      const [opts, ans] = options(r, nameOf(chart, at), palaceNames(chart));
      return {
        prompt: per.label + '大限（大限命宮在本命' + p.name + '，宮干' + p.gan + '）的大限化忌入本命哪一宮？', options: opts, answer: ans,
        basis: p.gan + '干化忌是' + star + '，' + star + '在本命' + pn(chart, at) + '。',
        source: '大限四化',
      };
    },
    shenPalace(c, r) {
      const ans = nameOf(c, c.shenIndex);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: '這張命盤的「身宮」落在哪一個宮位？',
        options: choices, answer,
        basis: '身宮與' + ans + '同宮（' + c.palaces[c.shenIndex].zhi + '宮）。',
        source: '簡少年 ch9-10 p10–14（身宮依出生時辰定）',
      };
    },
    bureau(c, r) {
      const mp = c.palaces[c.mingIndex];
      const pool = ['水二局', '木三局', '金四局', '土五局', '火六局'];
      const [choices, answer] = options(r, c.bureau, pool);
      return {
        prompt: '這張命盤的「五行局」是哪一局？',
        options: choices, answer,
        basis: '命宮干支為' + mp.gan + mp.zhi + '，納音定局為「' + c.bureau + '」。',
        source: '安星法（命宮干支納音定五行局）',
      };
    },
    mingZhu(c, r) {
      const sh = shOf();
      if (!sh) return null;
      const ans = sh.mingZhu(c);
      const pool = ['貪狼', '巨門', '祿存', '文曲', '廉貞', '武曲', '破軍'];
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: '這張命盤的「命主」是哪一顆星？',
        options: choices, answer,
        basis: '命宮地支為「' + c.palaces[c.mingIndex].zhi + '」，依全書安星表對應命主為「' + ans + '」。',
        source: '紫微斗數全書（命主以命宮地支起）',
      };
    },
    shenZhu(c, r) {
      const sh = shOf();
      if (!sh) return null;
      const ans = sh.shenZhu(c);
      const pool = ['火星', '天相', '天梁', '天同', '文昌', '天機'];
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: '這張命盤的「身主」是哪一顆星？',
        options: choices, answer,
        basis: '生年地支為「' + Z.ZHI[c.yearZhi] + '」，依全書安星表對應身主為「' + ans + '」。',
        source: '紫微斗數全書（身主以生年地支起）',
      };
    },
    starBrightness(c, r) {
      const items = [];
      for (let i = 0; i < 12; i++) {
        const p = c.palaces[i];
        p.stars.forEach((s) => {
          const b = p.brightness && p.brightness[s];
          if (b && b !== '-') items.push([i, s, b]);
        });
      }
      if (!items.length) return null;
      const it = items[pick(r, items.length)];
      const p = c.palaces[it[0]];
      const bs = (c.school && c.school.brightnessSchool) || '全書';
      const pool = bs === '中州' ? ['廟', '旺', '平', '閒', '陷'] : ['廟', '旺', '得', '利', '平', '不', '陷'];
      const [choices, answer] = options(r, it[2], pool);
      return {
        prompt: '落在' + p.name + '（' + p.zhi + '宮）的「' + it[1] + '」亮度為何？',
        options: choices, answer,
        basis: it[1] + '在' + p.zhi + '宮為「' + it[2] + '」（' + bs + '亮度表）。',
        source: '星曜亮度表（' + bs + '）',
      };
    },
    starPalace(c, r) {
      const star = Z.MAIN_STARS[pick(r, Z.MAIN_STARS.length)];
      const i = starPalace(c, star);
      if (i < 0) return null;
      const ans = nameOf(c, i);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: '這張命盤的「' + star + '」落在哪一個宮位？',
        options: choices, answer,
        basis: star + '在本命盤的' + ans + '（' + c.palaces[i].gan + c.palaces[i].zhi + '）。',
        source: '十四主星安星',
      };
    },
    emptyBorrow(c, r) {
      const cands = [];
      for (let i = 0; i < 12; i++) {
        if (mainsOf(c, i).length) continue;
        const opp = Z.opposite(i);
        const om = mainsOf(c, opp);
        if (om.length) cands.push([i, opp, om.join('、')]);
      }
      if (!cands.length) return null;
      const hit = cands[pick(r, cands.length)];
      const poolSet = new Set();
      for (let k = 0; k < 12; k++) {
        const km = mainsOf(c, k);
        if (km.length) poolSet.add(km.join('、'));
      }
      ['紫微、天府', '天機、太陰', '太陽、巨門', '武曲、貪狼', '天同、天梁'].forEach((x) => poolSet.add(x));
      const pool = [...poolSet].filter((x) => x !== hit[2]);
      if (pool.length < 3) return null;
      const [choices, answer] = options(r, hit[2], pool);
      return {
        prompt: pn(c, hit[0]) + '沒有主星（空宮），借對宮（' + pn(c, hit[1]) + '）哪幾顆主星來用？',
        options: choices, answer,
        basis: pn(c, hit[0]) + '對宮為' + pn(c, hit[1]) + '，內有主星「' + hit[2] + '」，空宮時借入判讀。',
        source: '簡少年 ch11-1（空宮借對宮）',
      };
    },
    laiyinPalace(c, r) {
      const i = T.laiyinIndex(c);
      const p = c.palaces[i];
      const [choices, answer] = options(r, p.name, palaceNames(c));
      return {
        prompt: '這張命盤的「來因宮」是哪一個宮位？',
        options: choices, answer,
        basis: '生年天干為「' + Z.GAN[c.yearGan] + '」，本命盤同干「' + p.gan + '」在' + p.name + '（' + p.gan + p.zhi + '），即來因宮。',
        source: '欽天四化（來因宮＝與生年同干之宮）',
      };
    },
    twelveGods(c, r) {
      const sh = shOf();
      if (!sh) return null;
      const groups = sh.twelveGodsOf(c);
      const gInfo = sh.TWELVE_GOD_GROUPS[pick(r, sh.TWELVE_GOD_GROUPS.length)];
      const ring = groups[gInfo.key];
      const gName = gInfo.names[pick(r, gInfo.names.length)];
      const pos = ring.indexOf(gName);
      if (pos < 0) return null;
      const ans = nameOf(c, pos);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: '十二神煞的「' + gName + '」（' + gInfo.label + '）落在這張命盤哪一個宮位？',
        options: choices, answer,
        basis: gInfo.label + '依規則排布，「' + gName + '」位於' + c.palaces[pos].zhi + '宮（本命' + pn(c, pos) + '）。',
        source: '十二神煞（' + gInfo.label + '）',
      };
    },
    kongWang(c, r) {
      const sh = shOf();
      if (!sh) return null;
      const pos = sh.shenshaPositions({
        yearGan: c.yearGan, yearZhi: c.yearZhi, month: c.month, day: c.lunar.day,
        hourZhi: c.hourZhi, mingIndex: c.mingIndex, shenIndex: c.shenIndex,
        shenshaRule: (c.school && c.school.shenshaRule) || '通行順數',
        dayunDirection: c.dayunDirection,
      });
      const kind = pick(r, 2) === 0 ? '截空' : '旬空';
      const posIdx = pos[kind];
      if (posIdx == null) return null;
      const ans = nameOf(c, posIdx);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: '這張命盤的「' + kind + '」落在哪一個宮位？',
        options: choices, answer,
        basis: '生年干支為' + Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi] + '，正' + kind + '落在' + c.palaces[posIdx].zhi + '宮（本命' + pn(c, posIdx) + '）。',
        source: '雜曜空亡（五鼠遁定截空／六十甲子旬中空亡）',
      };
    },
    flyLu(c, r, cfg) {
      const f = focusOf(cfg), i = f != null ? f : pick(r, 12);
      const lu = T.flyingFrom(c, i).find((m) => m.hua === '祿');
      const ans = nameOf(c, lu.target);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: pn(c, i) + '（宮干' + c.palaces[i].gan + '）飛出的「化祿（' + lu.star + '）」落在哪一個宮位？',
        options: choices, answer,
        basis: c.palaces[i].gan + '干化祿在' + lu.star + '，' + lu.star + '位於' + pn(c, lu.target) + '。',
        source: '飛星四化（宮干四化）',
      };
    },
    birthSelfReact(c, r) {
      const list = T.birthSelfReactions(c);
      if (!list.length) return null;
      const rx = list[pick(r, list.length)];
      const kind = (rx.kind.startsWith('同象') && rx.kind.endsWith('出')) ? '同象流出' : rx.kind;
      const pool = ['同象聚氣', '同象流出', '祿忌交戰', '雙象交感'];
      const [choices, answer] = options(r, kind, pool);
      const shKind = rx.selfHua.kind || (rx.selfHua.centripetal ? '向心' : '離心');
      return {
        prompt: pn(c, rx.palace) + '有生年' + rx.birthStar + '化' + rx.birthHua + '，又逢' + shKind + '自化' + rx.selfHua.star + '化' + rx.selfHua.hua + '，這屬於哪一種四化感應？',
        options: choices, answer, basis: rx.summary,
        source: '欽天四化（生年與自化同宮互動）',
      };
    },
    luJiSame(c, r) {
      const mingFly = T.flyingFrom(c, c.mingIndex);
      const mingLu = mingFly.find((m) => m.hua === '祿');
      const mingJi = mingFly.find((m) => m.hua === '忌');
      const hits = [];
      for (let i = 0; i < 12; i++) {
        const marks = c.palaces[i].sihua;
        const bLu = Object.entries(marks).filter(([, h]) => h === '祿').map(([s]) => s);
        const bJi = Object.entries(marks).filter(([, h]) => h === '忌').map(([s]) => s);
        const hasLu = bLu.length > 0 || mingLu.target === i;
        const hasJi = bJi.length > 0 || mingJi.target === i;
        if (hasLu && hasJi) {
          const luText = bLu.length ? '生年' + bLu[0] + '化祿' : '命宮飛' + mingLu.star + '化祿';
          const jiText = bJi.length ? '生年' + bJi[0] + '化忌' : '命宮飛' + mingJi.star + '化忌';
          hits.push([i, luText + '與' + jiText + '同會於' + pn(c, i)]);
        }
      }
      if (!hits.length) return null;
      const h = hits[pick(r, hits.length)];
      const ans = nameOf(c, h[0]);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: '哪一個宮位同時會集了「化祿」與「化忌」（生年四化或命宮飛星疊合）？',
        options: choices, answer,
        basis: h[1] + '，形成祿忌雙象交會。',
        source: '四化象義（雙象／祿忌同宮）',
      };
    },
    traceStep(c, r, cfg) {
      const hua = pick(r, 2) === 0 ? '忌' : '祿';
      const f = focusOf(cfg), i = f != null ? f : pick(r, 12);
      const res = T.trace(c, i, hua);
      if (!res.steps.length) return null;
      const ans = nameOf(c, res.finalPalace);
      const [choices, answer] = options(r, ans, palaceNames(c));
      const path = res.steps.map((s) => s.sourceName + '(' + s.sourceGanZhi + ')化' + s.hua + '[' + s.star + ']→' + s.targetName).join('；');
      return {
        prompt: '從' + pn(c, i) + '發動「' + hua + '轉' + hua + '」（追到底），最終落點停在哪一個宮位？',
        options: choices, answer,
        basis: path + '。',
        source: '飛星四化追蹤（四化轉化追蹤）',
      };
    },
    faxiang(c, r) {
      const list = T.faxiangOf(c);
      if (!list.length) return null;
      const fx = list[pick(r, list.length)];
      const [choices, answer] = options(r, fx.birthPalaceName, palaceNames(c));
      return {
        prompt: pn(c, fx.palace) + '自化' + fx.selfHua[2] + '化' + fx.selfHua[1] + '（用位），往生年盤「法象歸體」會對應到哪一個宮位？',
        options: choices, answer,
        basis: pn(c, fx.palace) + '自化' + fx.selfHua[1] + '法象歸回生年' + fx.birthStar + '化' + fx.selfHua[1] + '所在的' + pn(c, fx.birthPalace) + '（' + fx.relationType + '）。',
        source: '欽天四化（體用對待與法象歸體）',
      };
    },
    specialJi(c, r) {
      const hits = T.scanSpecialJiPatterns(c);
      if (!hits.length) return null;
      const norm = (n) => (n.startsWith('絕命忌') ? '絕命忌' : n);
      const present = new Set(hits.map((h) => norm(h.name)));
      const pool = ['逆水忌', '順水忌', '拆馬忌', '絕命忌', '糾纏忌', '破庫忌', '庫忌'].filter((n) => !present.has(n));
      if (pool.length < 3) return null;
      const sp = hits[pick(r, hits.length)];
      const ans = norm(sp.name);
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: '這張命盤在' + pn(c, sp.sourcePalace) + '（相關星曜：' + sp.stars.join('、') + '）出現了哪一種特殊化忌格局？',
        options: choices, answer, basis: sp.summary,
        source: '飛星忌格（逆水／順水／拆馬／破庫等）',
      };
    },
    sixInOut(c, r, cfg) {
      const f = focusOf(cfg), src = f != null ? f : pick(r, 12);
      const hua = pick(r, 2) === 0 ? '忌' : '祿';
      const mark = T.flyingFrom(c, src).find((m) => m.hua === hua);
      const sIn = T.isInternalPalaceName(nameOf(c, src));
      const tIn = T.isInternalPalaceName(nameOf(c, mark.target));
      const ans = (sIn ? '我宮' : '他宮') + '飛' + (tIn ? '我宮' : '他宮') + '（' + (sIn ? '六內' : '六外') + '→' + (tIn ? '六內' : '六外') + '）';
      const pool = ['我宮飛我宮（六內→六內）', '我宮飛他宮（六內→六外）', '他宮飛我宮（六外→六內）', '他宮飛他宮（六外→六外）'];
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: pn(c, src) + '化' + hua + '（' + mark.star + '）飛入' + pn(c, mark.target) + '，依六內六外體系屬於哪一種流向？',
        options: choices, answer,
        basis: '六內（我宮）為命、兄、財、疾、官、田；六外（他宮）為夫、子、遷、友、福、父。' + nameOf(c, src) + '為' + (sIn ? '六內' : '六外') + '、' + nameOf(c, mark.target) + '為' + (tIn ? '六內' : '六外') + '。',
        source: '六內六外（我宮／他宮對待）',
      };
    },
    sanheGong(c, r) {
      const canon = (n) => (n === '左右拱' ? '左右拱（左輔右弼）' : n === '昌曲拱' ? '昌曲拱（文昌文曲）' : n === '魁鉞拱' ? '魁鉞拱（天魁天鉞）' : n === '祿馬拱' ? '祿馬拱（祿存天馬）' : n.startsWith('三奇拱') ? '三奇拱（祿權科）' : n);
      const allCanon = ['左右拱（左輔右弼）', '昌曲拱（文昌文曲）', '魁鉞拱（天魁天鉞）', '祿馬拱（祿存天馬）', '三奇拱（祿權科）'];
      const cands = [];
      for (let i = 0; i < 12; i++) {
        const rel = R.palaceRelations(c, i);
        const goods = rel.gong.filter((g) => g[1] === '吉').map((g) => canon(g[0]));
        if (!goods.length) continue;
        const present = new Set(goods);
        const pool = allCanon.filter((x) => !present.has(x));
        if (pool.length < 3) continue;
        goods.forEach((g) => cands.push([i, g, pool]));
      }
      if (!cands.length) return null;
      const h = cands[pick(r, cands.length)];
      const [choices, answer] = options(r, h[1], h[2]);
      return {
        prompt: '在' + pn(c, h[0]) + '的三方四正中，出現了哪一種吉格（雙星拱／三奇拱）？',
        options: choices, answer,
        basis: pn(c, h[0]) + '的三方四正同時集齊' + h[1] + '。',
        source: '簡少年 ch11-1（三方雙星拱）',
      };
    },
    anhePalace(c, r, cfg) {
      const f = focusOf(cfg), i = f != null ? f : pick(r, 12);
      const j = Z.anhe(i);
      const ans = nameOf(c, j);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: '這張命盤的「' + pn(c, i) + '（' + c.palaces[i].zhi + '）」暗合（六合）哪一個宮位？',
        options: choices, answer,
        basis: '地支六合（子丑、寅亥、卯戌、辰酉、巳申、午未），與' + c.palaces[i].zhi + '相合為' + c.palaces[j].zhi + '宮（' + pn(c, j) + '）。',
        source: '簡少年 ch10-1 p125（暗合宮六合）',
      };
    },
    anheHua(c, r) {
      const cands = [];
      for (let i = 0; i < 12; i++) {
        const rel = R.palaceRelations(c, i);
        rel.anhe.hua.forEach((h) => {
          if (h[0] === '本命' && HUA.includes(h[2])) cands.push([i, rel.anhe.index, h[1], h[2]]);
        });
      }
      if (!cands.length) return null;
      const it = cands[pick(r, cands.length)];
      const ansKey = '暗' + it[3];
      const mapDesc = {
        '暗祿': '暗祿（不為人知的財源或助力）',
        '暗權': '暗權（幕後實際掌握的權力）',
        '暗科': '暗科（小圈子或專業領域出名）',
        '暗忌': '暗忌（不為人知的煩惱或執著）',
      };
      const ans = mapDesc[ansKey];
      const [choices, answer] = options(r, ans, Object.values(mapDesc));
      return {
        prompt: pn(c, it[0]) + '的暗合宮（' + pn(c, it[1]) + '）帶有' + it[2] + '生年四化，稱為哪一種「暗化」？',
        options: choices, answer,
        basis: pn(c, it[0]) + '暗合' + pn(c, it[1]) + '，對側' + it[2] + '化' + it[3] + '形成「' + ansKey + '」：' + ((R.ANHE_MEANING && R.ANHE_MEANING[ansKey]) || '') + '。',
        source: '簡少年 ch10-1 p131（暗合宮四化）',
      };
    },
    decadeAge(c, r) {
      const withDec = c.palaces.filter((p) => p.decade);
      if (!withDec.length) return null;
      const p = withDec[pick(r, withDec.length)];
      const age = Math.floor((p.decade[0] + p.decade[1]) / 2);
      const [choices, answer] = options(r, p.name, palaceNames(c));
      return {
        prompt: '這張命盤在虛歲 ' + age + ' 歲時，大限命宮走進哪一個宮位？',
        options: choices, answer,
        basis: pn(c, p.index) + '大限區間為 ' + p.decade[0] + '–' + p.decade[1] + ' 虛歲，' + age + ' 歲正落於此限。',
        source: '大限起運與順逆（' + (c.dayunDirection > 0 ? '順行' : '逆行') + '）',
      };
    },
    xiaoxianPalace(c, r, opts) {
      const y = (opts && opts.year != null ? opts.year : 2026) + pick(r, 11) - 5;
      const age = y - c.lunar.year + 1;
      if (age < 1) return null;
      const sm = Z.xiaoxian(c, age);
      const ans = nameOf(c, sm.mingIndex);
      const [choices, answer] = options(r, ans, palaceNames(c));
      const xxRule = (c.school && c.school.xiaoxian) || '男順女逆';
      return {
        prompt: y + ' 年（虛歲 ' + age + ' 歲）這張命盤的「小限命宮」落在哪一個本命宮位？',
        options: choices, answer,
        basis: y + ' 年虛歲 ' + age + ' 歲，依「' + xxRule + '」推算，小限命宮在' + c.palaces[sm.mingIndex].zhi + '宮（本命' + pn(c, sm.mingIndex) + '）。',
        source: '小限運限',
      };
    },
    tongxianPalace(c, r) {
      const starts = c.palaces.filter((p) => p.decade).map((p) => p.decade[0]);
      if (!starts.length) return null;
      const start = Math.min(...starts);
      const maxAge = Math.min(6, start - 1);
      if (maxAge < 1) return null;
      const age = 1 + pick(r, maxAge);
      const tx = Z.tongxianOf(c, age);
      if (!tx) return null;
      const ans = nameOf(c, tx.mingIndex);
      const [choices, answer] = options(r, ans, Z.TONGXIAN_PALACES);
      return {
        prompt: '依簡少年講義童限次序（1命2財3疾4夫5福6官），虛歲 ' + age + ' 歲的「童限」應看本命哪一宮？',
        options: choices, answer,
        basis: '童限虛歲 1–6 歲依序看命、財、疾、夫、福、官，故 ' + age + ' 歲看「' + ans + '」。',
        source: '簡少年講義童限（1命2財3疾4夫5福6官）',
      };
    },
    annualHua(c, r, opts) {
      const y = (opts && opts.year != null ? opts.year : 2026) + pick(r, 11) - 5;
      const yp = Z.yearPeriod(c, y);
      const hua = HUA[pick(r, 4)];
      const ans = yp.sihua[hua];
      const pool = ['紫微', '天機', '太陽', '武曲', '天同', '廉貞', '太陰', '貪狼', '巨門',
        '天梁', '破軍', '文昌', '文曲', '左輔', '右弼'];
      const [choices, answer] = options(r, ans, pool);
      const quad = HUA.map((h) => yp.sihua[h] + '化' + h).join('、');
      return {
        prompt: y + ' 年（流年干「' + Z.GAN[yp.gan] + '」）的「流年化' + hua + '」是哪一顆星？',
        options: choices, answer,
        basis: y + ' 年流年天干為' + Z.GAN[yp.gan] + '，四化為' + quad + '，故化' + hua + '在' + ans + '。',
        source: '十天干四化（流年四化）',
      };
    },
    annualOverlay(c, r, opts) {
      const y = (opts && opts.year != null ? opts.year : 2026) + pick(r, 11) - 5;
      const yp = Z.yearPeriod(c, y);
      const targets = ['夫妻', '財帛', '官祿', '遷移', '福德', '田宅', '疾厄'];
      const target = targets[pick(r, targets.length)];
      let idxPal = -1;
      for (let k = 0; k < 12; k++) if (yp.names[k] === target) { idxPal = k; break; }
      if (idxPal < 0) return null;
      const ans = nameOf(c, idxPal);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: y + ' 年的「流年' + target + '」疊在本命盤的哪一個宮位？',
        options: choices, answer,
        basis: y + ' 年流年命宮在' + Z.ZHI[yp.zhi] + '（本命' + pn(c, yp.mingIndex) + '），逆排流年' + target + '落於' + c.palaces[idxPal].zhi + '宮，即本命' + pn(c, idxPal) + '。',
        source: '三盤疊宮（流年疊本命）',
      };
    },
    lunarMonthMing(c, r, opts) {
      const y = (opts && opts.year != null ? opts.year : 2026) + pick(r, 5) - 2;
      const m = 1 + pick(r, 12);
      const mp = Z.monthPeriod(c, y, m);
      const ans = nameOf(c, mp.mingIndex);
      const [choices, answer] = options(r, ans, palaceNames(c));
      return {
        prompt: y + ' 年「農曆 ' + m + ' 月」的流月命宮落在這張命盤的哪一個本命宮位？',
        options: choices, answer,
        basis: y + ' 年斗君在' + c.palaces[Z.doujun(c, y)].zhi + '宮為正月，順推至農曆 ' + m + ' 月在' + c.palaces[mp.mingIndex].zhi + '宮（本命' + pn(c, mp.mingIndex) + '）。',
        source: '大耕入門班 p21–22（斗君起正月定流月）',
      };
    },
    timeStackLayer(c, r, opts) {
      const y = (opts && opts.year != null ? opts.year : 2026) + pick(r, 11) - 5;
      if (y - c.lunar.year + 1 < 1) return null;
      const ov = Z.overlay(c, y);
      const jiStar = ov.annual.sihua['忌'];
      const i = starPalace(c, jiStar);
      if (i < 0) return null;
      const cell = Z.overlayCell(c, ov, i);
      const ans = '本命' + cell.natal + '・大限' + cell.decade + '・流年' + cell.annual;
      const pool = [];
      for (let k = 1; k <= 6; k++) {
        const d = ov.decade.names[(i + k) % 12];
        const a = ov.annual.names[(i + k * 2) % 12];
        const cand = '本命' + cell.natal + '・大限' + d + '・流年' + a;
        if (cand !== ans && !pool.includes(cand)) pool.push(cand);
      }
      if (pool.length < 3) return null;
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: y + ' 年流年化忌星「' + jiStar + '」落宮的三盤疊宮組合（本命・大限・流年）為何？',
        options: choices, answer,
        basis: jiStar + '落於本命' + cell.natal + '（' + c.palaces[i].zhi + '宮），' + y + ' 年該格同時疊大限' + cell.decade + '與流年' + cell.annual + '。',
        source: '時間疊併層（本命・大限・流年）',
      };
    },
    patternMatch(c, r, opts) {
      const data = (opts && opts.patterns) || root.PATTERNS || null;
      if (!data) return null;
      const hits = Z.findPatterns(c, data);
      if (!hits.length) return null;
      const hitNames = new Set(hits.map((h) => h.name));
      const pool = [], seen = new Set();
      (data.patterns || []).forEach((p) => {
        if (p.enabled === false) return;
        if (!hitNames.has(p.name) && !seen.has(p.name)) { seen.add(p.name); pool.push(p.name); }
      });
      if (pool.length < 3) return null;
      const h = hits[pick(r, hits.length)];
      const [choices, answer] = options(r, h.name, pool);
      return {
        prompt: '這張命盤符合下列哪一個傳統紫微格局（依星曜與四化條件判定）？',
        options: choices, answer,
        basis: h.name + '（' + h.kind + '・' + h.palace + '）：' + h.reading,
        source: '格局資料庫（patterns.json）',
      };
    },
    zhongzhouPattern(c, r) {
      if (!S || !S.scanZhongzhouPatterns) return null;
      const hits = S.scanZhongzhouPatterns(c);
      if (!hits.length) return null;
      const allNames = ['刑忌夾印格', '財蔭夾印格', '火貪格', '鈴貪格', '火羊格（火金鑄劍）', '鈴陀格（暗金琢磨）', '祿馬交馳格'];
      const hitNames = new Set(hits.map((h) => h.name));
      const pool = allNames.filter((n) => !hitNames.has(n));
      if (pool.length < 3) return null;
      const h = hits[pick(r, hits.length)];
      const [choices, answer] = options(r, h.name, pool);
      return {
        prompt: '以中州派格局條件掃描這張命盤，符合了下列哪一項特殊結構？',
        options: choices, answer, basis: h.summary,
        source: '中州派格局（星系與夾局掃描）',
      };
    },
    starInPalaceKb(c, r, opts) {
      const kb = (opts && opts.kb) || root.KB || null;
      if (!kb) return null;
      const hits = [];
      for (let i = 0; i < 12; i++) {
        const p = c.palaces[i];
        p.stars.forEach((s) => {
          if (!Z.MAIN_STARS.includes(s)) return;
          const e = kbById(kb, 'star.' + s + '.' + fullPalace(p.name));
          if (e && e.summary) hits.push({ star: s, palace: p.name, summary: e.summary, page: (e.source && e.source.page) || 0 });
        });
      }
      if (!hits.length) return null;
      const hit = hits[pick(r, hits.length)];
      const pool = [], seen = new Set([hit.summary]);
      (kb.entries || []).forEach((e) => {
        if (e.type !== 'star_palace' || !e.summary) return;
        if (!seen.has(e.summary)) { seen.add(e.summary); pool.push(e.summary); }
      });
      if (pool.length < 3) return null;
      const [choices, answer] = options(r, hit.summary, pool);
      return {
        prompt: '在簡少年講義裡，「' + hit.star + '」落在「' + hit.palace + '」通常代表什麼重點？',
        options: choices, answer,
        basis: hit.star + '在' + fullPalace(hit.palace) + '：' + hit.summary,
        source: '簡少年講義（入門班 p' + hit.page + '）',
      };
    },
    sihuaCardMeaning(c, r, opts) {
      const cd = cdOf(opts);
      if (!cd) return null;
      const pairs = [];
      for (let i = 0; i < 12; i++) {
        const marks = c.palaces[i].sihua;
        HUA.forEach((h) => {
          Object.entries(marks).forEach(([star, hv]) => { if (hv === h) pairs.push([star, h]); });
        });
      }
      if (!pairs.length) return null;
      const target = pairs[pick(r, pairs.length)];
      const card = cd.ALL_CARDS.find((x) => x.id === 'aux.化' + target[1]);
      if (!card) return null;
      const [choices, answer] = options(r, card.name, ['化祿', '化權', '化科', '化忌']);
      return {
        prompt: '大耕老師紫微牌卡關鍵詞為「' + card.keywords + '」，這對應本命盤「' + target[0] + '」的哪一個生年四化？',
        options: choices, answer,
        basis: card.name + '（此盤在' + target[0] + '）：' + card.uprightReading,
        source: '大耕《超準紫微牌》（' + card.id + '）',
      };
    },
    overlayRuleText(c, r, opts) {
      const rules = (opts && opts.overlayRules) || root.OVERLAY_RULES || null;
      if (!rules) return null;
      const y = (opts && opts.year != null ? opts.year : 2026) + pick(r, 11) - 5;
      if (y - c.lunar.year + 1 < 1) return null;
      const ov = Z.overlay(c, y);
      const hits = Z.overlayRuleHits(c, ov, rules);
      if (!hits.length) return null;
      const chosen = hits[pick(r, hits.length)];
      const rule = chosen.rule;
      const ans = rule.reading;
      const pool = [], seen = new Set([ans]);
      (rules.stack || []).forEach((s) => {
        if (s.reading && !seen.has(s.reading)) { seen.add(s.reading); pool.push(s.reading); }
      });
      if (pool.length < 3) return null;
      const w = rule.when || {};
      const condParts = [];
      if (w.annual) condParts.push('流年' + w.annual);
      if (w.decade) condParts.push('大限' + w.decade);
      if (w.natal) condParts.push('本命' + w.natal);
      const condText = condParts.join(' 疊 ');
      const page = (rule.source && rule.source.page != null) ? String(rule.source.page) : '';
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: y + ' 年疊宮觸發「' + condText + '」（' + c.palaces[chosen.index].zhi + '宮），依大耕進階班疊宮規則對應下列哪一項解讀？',
        options: choices, answer,
        basis: '「' + condText + '」：' + ans,
        source: '大耕進階班（疊宮規則 p' + page + '）',
      };
    },
    baziDayMaster(c, r, opts) {
      const bz = bzOf(opts);
      if (!bz) return null;
      const p = bz.baziPillars(c), ds = bz.dayStrength(c);
      const dm = Z.GAN[p[2][0]] + bz.WUXING[bz.ganElement(p[2][0])];
      const ans = dm + '・' + ds.label;
      const pool = ['身強', '偏強', '偏弱', '身弱'].map((t) => dm + '・' + t);
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: '依這張命盤的八字四柱排盤，日主五行與身強弱判定為何？',
        options: choices, answer,
        basis: '日柱干支為' + bz.gz(p[2]) + '，日主為' + dm + '，八字強弱計分 ' + ds.score + ' 分，判為「' + ds.label + '」。',
        source: '八字日主強弱（四柱計分）',
      };
    },
    baziTenGod(c, r, opts) {
      const bz = bzOf(opts);
      if (!bz) return null;
      const p = bz.baziPillars(c);
      const cols = [0, 1, 3], colNames = { 0: '年柱', 1: '月柱', 3: '時柱' };
      const pi = cols[pick(r, cols.length)];
      const ans = bz.TEN_GOD_NAMES[bz.tenGodIndex(p[2][0], p[pi][0])];
      const [choices, answer] = options(r, ans, bz.TEN_GOD_NAMES);
      return {
        prompt: '這張命盤八字的「' + colNames[pi] + '天干（' + Z.GAN[p[pi][0]] + '）」對日主（' + Z.GAN[p[2][0]] + '）而言是什麼十神？',
        options: choices, answer,
        basis: '日干為' + Z.GAN[p[2][0]] + '，見' + colNames[pi] + '天干' + Z.GAN[p[pi][0]] + '為「' + ans + '」。',
        source: '八字十神（四柱天干）',
      };
    },
    baziNayin(c, r, opts) {
      const bz = bzOf(opts);
      if (!bz) return null;
      const p = bz.baziPillars(c);
      const ans = bz.nayinName(p[0]);
      const [choices, answer] = options(r, ans, bz.NAYIN);
      return {
        prompt: '這張命盤八字年柱干支「' + bz.gz(p[0]) + '」的六十甲子納音為何？',
        options: choices, answer,
        basis: '生年柱' + bz.gz(p[0]) + '對應六十甲子納音為「' + ans + '」。',
        source: '六十甲子納音（年柱）',
      };
    },
    baziLuckAge(c, r, opts) {
      const bz = bzOf(opts);
      if (!bz) return null;
      const luck = bz.baziLuck(c);
      const dirText = luck.forward ? '順行' : '逆行', oppText = luck.forward ? '逆行' : '順行';
      const ans = '虛歲 ' + luck.startAge + ' 歲・' + dirText;
      const pool = ['虛歲 ' + luck.startAge + ' 歲・' + oppText];
      [1, -1, 2, -2].forEach((d) => {
        if (luck.startAge + d >= 1) {
          pool.push('虛歲 ' + (luck.startAge + d) + ' 歲・' + dirText);
          pool.push('虛歲 ' + (luck.startAge + d) + ' 歲・' + oppText);
        }
      });
      const [choices, answer] = options(r, ans, pool);
      return {
        prompt: '這張命盤的八字大運約在虛歲幾歲起運，大運干支順行或逆行？',
        options: choices, answer,
        basis: luck.startText + '，故虛歲 ' + luck.startAge + ' 歲起運；年柱' + bz.gz(bz.baziPillars(c)[0]) + c.gender + '，大運' + dirText + '。',
        source: '八字大運起運（節氣三天折一年）',
      };
    },
  };

  /** 出一題；這張盤出不了這種題時回傳 null */
  function question(chart, type, seed, opts) {
    const make = makers[type];
    if (!make) throw new Error('沒有這種題型：' + type);
    const q = make(chart, rng(seed), opts || {});
    if (!q) return null;
    const t = TYPES.find((x) => x.id === type);
    return { type, typeName: t.name, level: t.level, seed, ...q };
  }

  /** 依種子輪流挑題型；出不了就換下一個種子（最多 30 次） */
  function next(chart, types, seed, opts) {
    for (let k = 0; k < 30; k++) {
      const s = (seed + k * 7919) >>> 0;
      const type = types[pick(rng(s ^ 0x9E3779B9), types.length)];
      const q = question(chart, type, s, opts);
      if (q) return q;
    }
    return null;
  }

  /** 答錯變成複習卡（與教材複習卡同格式，source 標明題型） */
  function cardOf(q, label, now) {
    const at = (now || new Date());
    const d = new Date(at.getFullYear(), at.getMonth(), at.getDate() + 1);
    const p2 = (n) => String(n).padStart(2, '0');
    return {
      question: (label ? '【' + label + '】' : '') + q.prompt + '\n' + q.options.map((o, i) => 'ABCD'[i] + '. ' + o).join('\n'),
      answer: 'ABCD'[q.answer] + '. ' + q.options[q.answer] + '\n' + q.basis,
      source: '看盤題庫・' + q.typeName + '（' + q.source + '）',
      due: d.getFullYear() + '-' + p2(d.getMonth() + 1) + '-' + p2(d.getDate()),
      streak: 0, mistakes: 1, attempts: 1, lastResult: 'wrong', updatedAt: at.toISOString(),
    };
  }

  /** 各題型答對率：quiz-stat:<題型> { attempts, correct, updatedAt } */
  const statPrefix = 'quiz-stat:';
  function validStat(v) {
    return !!v && typeof v === 'object' && !Array.isArray(v) && Number.isSafeInteger(v.attempts) && v.attempts >= 0 &&
      Number.isSafeInteger(v.correct) && v.correct >= 0 && v.correct <= v.attempts && typeof v.updatedAt === 'string' && Number.isFinite(Date.parse(v.updatedAt));
  }
  function recorded(stat, correct, now) {
    const s = validStat(stat) ? stat : { attempts: 0, correct: 0 };
    return { attempts: s.attempts + 1, correct: s.correct + (correct ? 1 : 0), updatedAt: (now || new Date()).toISOString() };
  }
  function stats(learning) {
    return TYPES.map((t) => {
      const v = (learning || {})[statPrefix + t.id];
      const s = validStat(v) ? v : { attempts: 0, correct: 0 };
      return { id: t.id, name: t.name, attempts: s.attempts, correct: s.correct, rate: s.attempts ? Math.round(s.correct * 100 / s.attempts) : null };
    });
  }
  /** 最常錯的題型（至少答過 3 題、答對率最低；同率取答得多的） */
  function weakest(learning) {
    const rows = stats(learning).filter((s) => s.attempts >= 3);
    rows.sort((a, b) => a.rate - b.rate || b.attempts - a.attempts);
    return rows.length && rows[0].rate < 100 ? rows[0] : null;
  }

  return { TYPES, BOARD_STARS, CELL, rng, randomBirth, question, next, cardOf, statPrefix, validStat, recorded, stats, weakest, systemLabel, palaceLabel: pn };
});
