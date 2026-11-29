/**
 * 撥盤與找同盤型（PWA 版）：逐項對應 flutter_app/lib/chart_type.dart；
 * 以 flutter_app/tool/export_chart_type.dart 產生的 app/fixtures/chart_type.json 對跑（chart_type_test.mjs）。依賴 ziwei.js。
 *
 * 盤型＝{ yearGan, yearZhi, gender, month（排盤月 1–12）, hourZhi, ziweiIndex }；命宮、身宮與五行局由此推得。
 * 同盤型的人只有依「日」安的雜曜（三台、八座、恩光、天貴）可能不同。
 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const YIN = 2;
  const WUHU = { 0: 2, 5: 2, 1: 4, 6: 4, 2: 6, 7: 6, 3: 8, 8: 8, 4: 0, 9: 0 };
  const NAYIN_WX = ['金', '火', '木', '土', '金', '火', '水', '土', '金', '木', '水', '土', '火', '木', '水',
    '金', '火', '木', '土', '金', '火', '水', '土', '金', '木', '水', '土', '火', '木', '水'];
  const BUREAU_OF_WX = { '水': '水二局', '木': '木三局', '金': '金四局', '土': '土五局', '火': '火六局' };
  const MONTH_NAMES = ['正', '二', '三', '四', '五', '六', '七', '八', '九', '十', '冬', '臘'];
  const mod = (a, n) => ((a % n) + n) % n;
  const sexagenary = (g, z) => { for (let i = 0; i < 60; i++) if (i % 10 === g && i % 12 === z) return i; throw new Error('干支不匹配'); };

  const of = (c) => ({ yearGan: c.yearGan, yearZhi: c.yearZhi, gender: c.gender, month: c.month, hourZhi: c.hourZhi, ziweiIndex: c.ziweiIndex });
  const keyOf = (t) => [t.yearGan, t.yearZhi, t.gender, t.month, t.hourZhi, t.ziweiIndex].join(',');
  const mingOf = (t) => mod(YIN + t.month - 1 - t.hourZhi, 12);
  const shenOf = (t) => mod(YIN + t.month - 1 + t.hourZhi, 12);
  const hourFor = (ming, month) => mod(YIN + month - 1 - ming, 12);
  const monthFor = (ming, hourZhi) => mod(ming - YIN + hourZhi, 12) + 1;
  function bureauFor(yearGan, ming) {
    const gan = (WUHU[yearGan] + mod(ming - YIN, 12)) % 10;
    return BUREAU_OF_WX[NAYIN_WX[Math.floor(sexagenary(gan, ming) / 2)]];
  }
  const bureauOf = (t) => bureauFor(t.yearGan, mingOf(t));
  /** 這個局在農曆初一到三十安紫微的位置：{ 地支: [生日…] }（鍵依地支序） */
  function ziweiDays(bureau) {
    const n = Z.BUREAU[bureau];
    const out = {};
    for (let d = 1; d <= 30; d++) {
      const z = Z.ziweiPosition(n, d);
      (out[z] = out[z] || []).push(d);
    }
    return out;
  }
  const yearZhiOptions = (yearGan) => { const o = []; for (let z = yearGan % 2; z < 12; z += 2) o.push(z); return o; };
  const valid = (t) => t.yearGan % 2 === t.yearZhi % 2 && ziweiDays(bureauOf(t))[t.ziweiIndex] != null;
  const label = (t) => Z.GAN[t.yearGan] + Z.ZHI[t.yearZhi] + '年・' + t.gender + '・' + MONTH_NAMES[t.month - 1] + '月' + Z.ZHI[t.hourZhi] + '時・命宮' +
    Z.ZHI[mingOf(t)] + '・' + bureauOf(t) + '・紫微' + Z.ZHI[t.ziweiIndex];

  /** 撥盤時改一項後修正其他項：年支換成同陰陽、紫微位置換成這個局排得到的（就近） */
  function normalized(t0) {
    let t = { ...t0 };
    if (t.yearZhi % 2 !== t.yearGan % 2) t = { ...t, yearZhi: (t.yearZhi + 1) % 12 };
    const days = ziweiDays(bureauOf(t));
    if (days[t.ziweiIndex] == null) {
      for (let k = 1; k < 12; k++) {
        for (const z of [mod(t.ziweiIndex + k, 12), mod(t.ziweiIndex - k, 12)]) {
          if (days[z] != null) return { ...t, ziweiIndex: z };
        }
      }
    }
    return t;
  }

  const hourOf = (hz) => (hz === 0 ? 0 : hz * 2 - 1);
  const pad = (n) => String(n).padStart(2, '0');
  /** 一筆生辰：{ y, m, d, hourZhi, hour, minute, lunar, dateText, hourText } */
  function hitOf(y, m, d, hz, lunar) {
    const s = hourOf(hz);
    return { y, m, d, hourZhi: hz, hour: s, minute: 30, lunar, dateText: y + '-' + pad(m) + '-' + pad(d),
      hourText: hz === 0 ? '子時（23–01）' : Z.ZHI[hz] + '時（' + pad(s) + '–' + pad(s + 2) + '）' };
  }

  /** 找同盤型：fromYear–toYear（國曆年）內所有排出同一盤型的出生日與時辰，依日期排序；逐筆排盤複核 */
  function findSameType(t, opts) {
    const o = opts || {};
    const from = o.fromYear == null ? 1900 : o.fromYear, to = o.toYear == null ? 2100 : o.toYear, limit = o.limit || 500;
    const school = Z.schoolFrom(o.school || {});
    if (!valid(t)) return [];
    const days = ziweiDays(bureauOf(t))[t.ziweiIndex];
    const target = sexagenary(t.yearGan, t.yearZhi);
    const lichun = school.yearSwitch === '立春';
    const key = keyOf(t);
    const hits = [], seen = new Set();
    for (let y = from - 1; y <= to + 1; y++) {
      for (const mo of Z.labeledMonths(y)) {
        const sk = Math.round(mo.s * 10);
        if (seen.has(sk)) continue;
        seen.add(sk);
        const off = mod(mod(mo.year - 4, 60) - target, 60);
        if (!(off === 0 || (lichun && (off === 1 || off === 59)))) continue;
        const len = Math.round(mo.e - mo.s);
        for (const d of days) {
          if (d > len) continue;
          if (Z.effectiveMonth(mo.month, mo.leap, d, school.leap) !== t.month) continue;
          const s = Z.dateFromJd(mo.s + d - 1 + 0.5);
          const sy = s.y, sm = s.m, sd = Math.floor(s.d);
          if (sy < from || sy > to) continue;
          const lunar = { year: mo.year, month: mo.month, day: d, isLeap: mo.leap };
          const c = Z.chartFromLunar({ y: sy, m: sm, d: sd, h: hourOf(t.hourZhi), mi: 30 }, t.gender, lunar, school);
          if (keyOf(of(c)) === key) hits.push(hitOf(sy, sm, sd, t.hourZhi, lunar));
        }
      }
    }
    hits.sort((a, b) => (a.y * 10000 + a.m * 100 + a.d) - (b.y * 10000 + b.m * 100 + b.d));
    return hits.length > limit ? hits.slice(0, limit) : hits;
  }

  /** 撥盤用的代表生辰：最接近 aroundYear 的一筆同盤型生辰；排不出時回傳 null */
  function representativeOf(t, aroundYear, school) {
    const ay = aroundYear == null ? 1990 : aroundYear;
    const from = Math.min(Math.max(ay - 31, 1600), 2540);
    const hits = findSameType(t, { fromYear: from, toYear: from + 62, school });
    if (!hits.length) return null;
    let best = hits[0];
    for (const h of hits) if (Math.abs(h.y - ay) < Math.abs(best.y - ay)) best = h;
    return best;
  }

  /** 共盤：依盤型分組，回傳盤型 key → 成員（照原順序），只留 2 人以上的組；typeOf 回傳 null 的不列入 */
  function sharedTypeGroups(items, typeOf) {
    const all = new Map();
    for (const it of items) {
      const t = typeOf(it);
      if (!t) continue;
      const k = keyOf(t);
      if (!all.has(k)) all.set(k, []);
      all.get(k).push(it);
    }
    for (const [k, v] of all) if (v.length < 2) all.delete(k);
    return all;
  }
  /** 同盤型兩人的三台、八座、恩光、天貴是否也全同：農曆日數相差 12 的倍數 */
  const sameDayStars = (a, b) => (((a - b) % 12) + 12) % 12 === 0;

  const api = { MONTH_NAMES, of, keyOf, mingOf, shenOf, bureauOf, bureauFor, hourFor, monthFor, ziweiDays, yearZhiOptions,
    valid, label, normalized, findSameType, representativeOf, sharedTypeGroups, sameDayStars };
  if (isNode) module.exports = api;
  else root.ZiweiChartType = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
