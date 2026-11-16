/**
 * 時辰不詳（PWA 版）：12 個時辰的盤都排出來，整理不論哪個時辰都成立的部分與各宮可能的樣子。
 * 逐項對應 flutter_app/lib/unknown_hour.dart；以 flutter_app/tool/export_unknown_hour.dart 產生的
 * app/fixtures/unknown_hour.json 對跑（unknown_hour_test.mjs）。依賴 ziwei.js。
 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };
  const HUAS = ['祿', '權', '科', '忌'];

  /** [[名稱, 時辰數]…]，依次數由多到少；同數依第一次出現的時辰先後 */
  function tally(items) {
    const count = new Map();
    items.forEach((s) => count.set(s, (count.get(s) || 0) + 1));
    return [...count.entries()].sort((a, b) => b[1] - a[1]);
  }

  const mains = (p) => { const m = p.stars.filter((s) => Z.MAIN_STARS.includes(s)); return m.length ? m.join('') : '空宮'; };

  /** opts：chartFromSolar 的門派選項（含 twinOrder） */
  function unknownHour(y, m, d, gender, opts) {
    const charts = [];
    for (let z = 0; z < 12; z++) charts.push(Z.chartFromSolar({ y, m, d, h: z * 2, mi: 0 }, gender, opts));
    const first = charts[0];
    const fixedStars = {};
    for (let i = 0; i < 12; i++) {
      const same = first.palaces[i].stars.filter((s) => charts.every((c) => c.palaces[i].stars.includes(s)));
      if (same.length) fixedStars[i] = same;
    }
    const quad = Z.sihuaQuad(first.yearGan, first.school || first.geng);
    const sihua = HUAS.map((h, k) => [h, quad[k],
      tally(charts.map((c) => c.palaces.find((p) => p.stars.includes(quad[k])).name))]);
    const palaces = Z.PALACE_NAMES.map((n) => [n, tally(charts.map((c) => mains(c.palaces.find((p) => p.name === n))))]);
    return { charts, fixedStars, sihua, palaces };
  }

  const tallyText = (t) => t.map(([k, n]) => pn(k) + '（' + n + '）').join('、');

  const api = { unknownHour, tallyText };
  if (isNode) module.exports = api;
  else root.ZiweiUnknownHour = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
