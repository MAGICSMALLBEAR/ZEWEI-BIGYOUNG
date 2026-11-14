/* 「適合什麼工作」：與 Flutter 版 lib/career_fit.dart 逐條對應（app/fixtures/career.json 對跑）。 */
(function (root) {
  'use strict';
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;

  const LUCKY_SHA = new Set(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '祿存']);
  const full = (p) => (p.endsWith('宮') ? p : p + '宮');

  /** kb：{ id → entry }；teachers：條目陣列 */
  function careerFit(chart, kb, teachers) {
    const MAIN = new Set(Z.MAIN_STARS);
    const ZHI = Z.ZHI;
    const idxOf = (name) => chart.palaces.findIndex((p) => p.name === name);
    const mains = (i) => chart.palaces[i].stars.filter((s) => MAIN.has(s));
    const text = (e) => e.text.join('；');
    const src = (e) => (e.source && typeof e.source === 'object' ? e.source : {});
    const sameStars = (e, stars) => (e.stars || [e.star || '']).slice().sort().join('+') === stars.slice().sort().join('+');
    const teach = (type, stars, palace) => teachers.filter((e) => e.type === type && (e.palace || e.field) === palace && sameStars(e, stars));
    const item = (teacher, title, t, source) => ({ teacher, title, text: t, source });

    const guan = idxOf('官祿');
    let guanStars = mains(guan);
    let lead1 = pn('官祿') + '宮在' + ZHI[guan] + '，主星 ' + guanStars.join('、');
    if (!guanStars.length) {
      guanStars = mains((guan + 6) % 12);
      lead1 = pn('官祿') + '宮在' + ZHI[guan] + '為空宮，借對宮（夫妻宮）' + guanStars.join('、') + '來看';
    }
    const items1 = [];
    const keywords = [];
    guanStars.forEach((s) => {
      const e = kb['star.' + s + '.官祿宮'];
      if (e) {
        items1.push(item('大耕', s + '在' + pn('官祿') + '宮', String(e.summary), src(e)));
        (e.tags || []).forEach((t) => { if (!keywords.includes(t)) keywords.push(t); });
      }
      teach('star_palace', [s], '官祿').forEach((t) => items1.push(item(String(t.teacher), s + '在' + pn('官祿') + '宮', text(t), src(t))));
    });
    if (guanStars.length === 2) {
      teach('star_palace', guanStars, '官祿').forEach((t) => items1.push(item(String(t.teacher), guanStars.join('') + '在' + pn('官祿') + '宮', text(t), src(t))));
    }
    chart.palaces[guan].stars.filter((s) => LUCKY_SHA.has(s)).forEach((s) => {
      teach('star_palace', [s], '官祿').forEach((t) => items1.push(item(String(t.teacher), s + '在' + pn('官祿') + '宮', text(t), src(t))));
    });

    const ming = chart.mingIndex;
    let mingStars = mains(ming);
    let lead2 = '命宮在' + ZHI[ming] + '，主星 ' + mingStars.join('、');
    if (!mingStars.length) {
      mingStars = mains((ming + 6) % 12);
      lead2 = '命宮在' + ZHI[ming] + '為空宮，借對宮（遷移宮）' + mingStars.join('、') + '來看';
    }
    const items2 = [];
    mingStars.forEach((s) => {
      const n = kb['nature.' + s];
      if (n) items2.push(item('大耕', s + ' 星性', String(n.summary), src(n)));
      teach('star_nature', [s], '事件形象').forEach((t) => items2.push(item(String(t.teacher), s + ' 事件形象', text(t), src(t))));
    });

    const items3 = [];
    const hits = [];
    ['官祿', '財帛', '命宮', '遷移'].forEach((name) => {
      const p = chart.palaces[idxOf(name)];
      Object.keys(p.sihua).forEach((star) => {
        const mk = p.sihua[star];
        hits.push(star + '化' + mk + '在' + full(pn(name)));
        teach('sihua_palace', ['化' + mk], name).forEach((t) => items3.push(item(String(t.teacher), '化' + mk + '在' + full(pn(name)) + '（' + star + '）', text(t), src(t))));
      });
    });
    const lead3 = hits.length ? '生年四化：' + hits.join('、') : '生年四化都不在命、財、官、遷四宮。';

    return {
      sections: [
        { title: '工作舞台', lead: lead1, items: items1 },
        { title: '做事風格', lead: lead2, items: items2 },
        { title: '生年四化與工作', lead: lead3, items: items3 },
      ],
      keywords: keywords.slice(0, 8),
    };
  }

  const api = { careerFit };
  if (isNode) module.exports = api;
  else root.ZiweiCareer = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
