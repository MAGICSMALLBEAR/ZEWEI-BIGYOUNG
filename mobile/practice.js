// mobile/practice.js - 講義範例盤練習：範例盤排盤（講義派別）、重點宮位的檢核題、結論提示的重點與關鍵字比對、練習紀錄
// 與 flutter_app/lib/practice.dart 同規則，app/fixtures/practice.json 對跑。
// 講義只有題目與命盤、完整解法在課程影音（專案沒有），所以這裡不自稱有老師解答：對照的是排盤事實、講義原字與實戰提示。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'), require('./quiz.js'), require('./tools.js'), require('./relations.js'), require('./star_system.js'));
  } else {
    root.ZiweiPractice = factory(root.Ziwei, root.ZiweiQuiz, root.ZiweiTools, root.ZiweiRelations, root.ZiweiStarSystem);
  }
})(typeof self !== 'undefined' ? self : this, function (Z, Q, T, R, S) {
  'use strict';

  /** 講義（文墨天機）的庚干四化；其餘同本 App 預設 */
  const SCHOOL = { geng: '陽武陰同' };
  const CHECK_TYPES = ['mingSystem', 'flyJi', 'sanfangSha', 'flank', 'birthHua'];
  const prefix = 'practice:';
  const SELF = ['會', '部分', '不會'];
  const FLANK_NAMES = ['紫府夾', '日月夾', '昌曲夾', '左右夾', '魁鉞夾', '火鈴夾', '空劫夾', '羊陀夾'];
  /** 宮名的常見寫法（結論提示比對用） */
  const ALIAS = {
    '命宮': ['命宮'], '兄弟': ['兄弟', '兄宮'], '夫妻': ['夫妻', '夫宮', '配偶'], '子女': ['子女', '子宮', '小孩'],
    '財帛': ['財帛', '財宮'], '疾厄': ['疾厄', '疾宮'], '遷移': ['遷移', '遷宮'], '交友': ['交友', '僕役', '朋友'],
    '官祿': ['官祿', '事業', '官宮'], '田宅': ['田宅', '田宮'], '福德': ['福德', '福宮'], '父母': ['父母', '父宮'],
  };

  function chartOf(ex) {
    const [y, m, d, h, mi] = ex.dt;
    return Z.chartFromSolar({ y, m, d, h, mi }, ex.gender, Object.assign({}, SCHOOL, { twinOrder: ex.twin || 1 }));
  }
  function focusIndex(chart, ex) {
    const i = chart.palaces.findIndex((p) => p.name === ex.focus);
    return i < 0 ? chart.mingIndex : i;
  }
  /** 這張盤和講義不同的地方（tests：app/test_stars.py 第 2 節） */
  function diffs(chart) {
    const out = [];
    if (chart.yearGan === 7) out.push('辛年天魁天鉞：講義天魁在寅、天鉞在午，本 App 天魁在午、天鉞在寅');
    if (chart.palaces[5].stars.includes('天梁')) out.push('天梁在巳：講義亮度為「得」，本 App 為「陷」');
    return out;
  }
  /** 檢核題：重點宮位的星系、宮干化忌沖、三方四正的煞、夾宮，加生年四化（種子＝頁碼×10＋序號） */
  function checkpoints(chart, ex) {
    const f = focusIndex(chart, ex);
    return CHECK_TYPES.map((t, k) => Q.question(chart, t, ex.page * 10 + k, t === 'birthHua' ? {} : { focus: f })).filter(Boolean);
  }

  const pn = (chart, i) => Q.palaceLabel(chart, i);
  /** 重點宮位該看的事實：每則有說明與關鍵字組（每一組至少提到一個才算有提到） */
  function keyPoints(chart, f) {
    const p = chart.palaces[f], out = [];
    const prof = S.identifyStarSystem(chart, f);
    if (prof.mainStars.length) out.push({ label: pn(chart, f) + '主星：' + prof.mainStars.join('、') + (prof.isBorrowed ? '（借對宮）' : ''), groups: [prof.mainStars.slice()] });
    else out.push({ label: pn(chart, f) + '空宮，對宮也沒有主星', groups: [['空宮', '無主星', '沒有主星']] });
    for (const s of Object.keys(p.sihua)) out.push({ label: '生年化' + p.sihua[s] + '（' + s + '）在' + pn(chart, f), groups: [[s], [p.sihua[s]]] });
    T.selfHuaOf(chart).filter((x) => x.palace === f && x.kind === '離心')
      .forEach((x) => out.push({ label: pn(chart, f) + '自化' + x.hua + '（' + x.star + '）', groups: [['自化'], [x.hua]] }));
    const ji = T.flyingFrom(chart, f).find((m) => m.hua === '忌');
    if (ji) {
      const chong = Z.opposite(ji.target);
      out.push({
        label: pn(chart, f) + '宮干化忌' + (ji.target === f ? '在本宮（自化忌）' : '入' + pn(chart, ji.target)) + '、沖' + pn(chart, chong),
        groups: [['忌'], [...ALIAS[chart.palaces[ji.target].name], ...ALIAS[chart.palaces[chong].name]]],
      });
    }
    const rel = R.palaceRelations(chart, f);
    const bad = [];
    rel.szz.forEach((x) => x.bad.forEach((s) => { if (!bad.includes(s)) bad.push(s); }));
    if (bad.length) out.push({ label: '三方四正的煞：' + bad.join('、'), groups: [bad] });
    rel.flank.pairs.forEach(([name, , pair, ok]) => {
      const base = FLANK_NAMES.find((x) => name.startsWith(x));
      out.push({
        label: name + '（' + pair.join('、') + '）' + (ok ? '' : '，本宮沒有煞忌所以不成立'),
        groups: [base ? [base, base.slice(0, 2)] : [name]],
      });
    });
    return out;
  }
  /** 結論提示：有提到／可以再看看（只當提示，不計分） */
  function match(points, text) {
    const t = String(text || '').replace(/\s+/g, '');
    const hit = [], miss = [];
    points.forEach((p) => (p.groups.every((g) => g.some((w) => t.includes(w))) ? hit : miss).push(p.label));
    return { hit, miss };
  }

  // ---------------------------------------------------------------- 練習紀錄 practice:<冊>:<頁>
  const keyOf = (ex) => prefix + ex.book + ':' + ex.page;
  const okInt = (v, lo, hi) => Number.isSafeInteger(v) && v >= lo && v <= hi;
  function validRecord(v) {
    if (!v || typeof v !== 'object' || Array.isArray(v)) return false;
    if (typeof v.conclusion !== 'string' || v.conclusion.length > 5000) return false;
    if (!Array.isArray(v.answers) || v.answers.length > 10 || !v.answers.every((a) => okInt(a, -1, 3))) return false;
    if (!okInt(v.total, 0, 10) || !okInt(v.score, 0, v.total) || !okInt(v.attempts, 1, 100000)) return false;
    if (v.self !== undefined && !SELF.includes(v.self)) return false;
    if (v.after !== undefined && (typeof v.after !== 'string' || v.after.length > 3000)) return false;
    return typeof v.updatedAt === 'string' && Number.isFinite(Date.parse(v.updatedAt));
  }
  /** 翻開對照時記一次（newAttempt）；之後補自評、看完課程的正解只更新內容 */
  function record(prev, data, now, newAttempt) {
    const old = validRecord(prev) ? prev : null;
    const v = {
      conclusion: String(data.conclusion || '').slice(0, 5000), answers: data.answers.map((a) => (a == null ? -1 : a)),
      score: data.score, total: data.total, attempts: (old ? old.attempts : 0) + (newAttempt || !old ? 1 : 0), updatedAt: (now || new Date()).toISOString(),
    };
    if (SELF.includes(data.self)) v.self = data.self;
    const after = String(data.after || '').trim();
    if (after) v.after = after.slice(0, 3000);
    return v;
  }
  /** 清單上每張的狀態 */
  function status(learning, ex) {
    const v = (learning || {})[keyOf(ex)];
    return validRecord(v) ? { done: true, score: v.score, total: v.total, self: v.self || null, attempts: v.attempts } : { done: false };
  }
  /** 自評「不會」的範例盤加入複習卡（與教材複習卡同格式） */
  function cardOf(ex, points, rec, now) {
    const at = now || new Date();
    const d = new Date(at.getFullYear(), at.getMonth(), at.getDate() + 1);
    const p2 = (n) => String(n).padStart(2, '0');
    return {
      question: '【講義範例盤】' + ex.book + ' p' + ex.page + '：' + ex.title + '\n（' + ex.chapter + '，重點看' + ex.focus + '）',
      answer: '重點：\n' + points.map((p) => '・' + p.label).join('\n') + (rec && rec.after ? '\n看完課程後的正解：' + rec.after : ''),
      source: '講義範例盤練習・' + ex.chapter + '（簡少年講義 ' + ex.book + ' p' + ex.page + '）',
      due: d.getFullYear() + '-' + p2(d.getMonth() + 1) + '-' + p2(d.getDate()),
      streak: 0, mistakes: 1, attempts: 1, lastResult: 'wrong', updatedAt: at.toISOString(),
    };
  }
  const cardKey = (ex) => 'study-card:practice-' + ex.id;

  return { SCHOOL, CHECK_TYPES, prefix, SELF, chartOf, focusIndex, diffs, checkpoints, keyPoints, match, keyOf, validRecord, record, status, cardOf, cardKey };
});
