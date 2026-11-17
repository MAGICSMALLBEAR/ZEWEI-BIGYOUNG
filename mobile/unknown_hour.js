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

  /** 給 AI 助教的「時辰不詳」文字（同 unknown_hour.dart 的 unknownHourText）：不附任何單一時辰的命盤 */
  function unknownHourText(u, gender) {
    const c0 = u.charts[0];
    const pad2 = (n) => String(n).padStart(2, '0');
    const B = isNode ? require('./bazi.js')(Z) : root.Bazi;
    const P = globalThis.ZiweiPrefs;
    const b = c0.birthSolar;
    const lunar = c0.lunar.year + '年' + (c0.lunar.isLeap ? '閏' : '') + c0.lunar.month + '月' + c0.lunar.day + '日';
    const lines = [
      '【紫微斗數命盤：出生時辰不詳】',
      '性別：' + gender,
      '公曆：' + b.y + '-' + pad2(b.m) + '-' + pad2(b.d) + '（時辰不詳）',
      '農曆：' + lunar + '，' + Z.GAN[c0.yearGan] + Z.ZHI[c0.yearZhi] + '年',
      '八字：' + B.pillarsText(B.baziPillars(c0).slice(0, 3)) + '（年月日三柱；時柱未知）',
      '生年四化：' + u.sihua.map(([h, s]) => s + '化' + h).join('、'),
      '',
      '【不論哪個時辰都落在同一地支的星曜】（落在哪個宮名要看時辰）',
      ...Object.keys(u.fixedStars).map((i) => Z.ZHI[i] + '宮：' + u.fixedStars[i].join('、')),
      '',
      '【生年四化落在哪一宮】（括號內為 12 個時辰中有幾個）',
      ...u.sihua.map(([h, s, t]) => s + '化' + h + '：' + tallyText(t)),
      '',
      '【各宮主星的可能】（括號內為 12 個時辰中有幾個）',
      ...u.palaces.map(([n, t]) => pn(n) + '：' + tallyText(t)),
      '',
      '（出生時辰不詳：以上是子時到亥時 12 張盤的比較，每個時辰機率相同。請只依不論時辰都成立的部分與各宮分布回答，' +
        '不要假定特定時辰；需要確定時辰時，建議用人生事件定盤。）',
    ];
    const text = lines.join('\n');
    return P ? P.palaceText(text) : text;
  }

  const api = { unknownHour, tallyText, unknownHourText };
  if (isNode) module.exports = api;
  else root.ZiweiUnknownHour = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
