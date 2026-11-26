// mobile/quiz.js - 看盤題庫：從命盤自動出選擇題、答案由排盤程式算出（與 flutter_app/lib/quiz.dart 同規則，app/fixtures/quiz_questions.json 對跑）
// 題目只用排盤結果，不用人工出題；同一個種子永遠出同一題。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'), require('./tools.js'), require('./relations.js'), require('./star_system.js'));
  } else {
    root.ZiweiQuiz = factory(root.Ziwei, root.ZiweiTools, root.ZiweiRelations, root.ZiweiStarSystem);
  }
})(typeof self !== 'undefined' ? self : this, function (Z, T, R, S) {
  'use strict';

  const TYPES = [
    { id: 'mingSystem', name: '命宮主星與星系', level: '初' },
    { id: 'birthHua', name: '生年四化落宮', level: '初' },
    { id: 'flyJi', name: '宮干化忌沖哪宮', level: '中' },
    { id: 'selfHua', name: '自化', level: '中' },
    { id: 'sanfangSha', name: '三方四正的煞', level: '中' },
    { id: 'flank', name: '夾宮', level: '中' },
    { id: 'annualMing', name: '流年命宮', level: '初' },
    { id: 'decadeJi', name: '大限化忌', level: '中' },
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
