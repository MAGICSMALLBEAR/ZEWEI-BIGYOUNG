// mobile/usage_stats.js - 本機功能使用統計（U2），與 flutter_app/lib/usage_stats.dart 同規則；只存在本機，不上傳
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiUsageStats = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  /** 功能名稱去掉尾端動態數字，例如「命盤庫（12）」→「命盤庫」 */
  const baseLabel = (label) => String(label || '').replace(/（[^）]*）$/, '').trim();
  const pad = (n) => String(n).padStart(2, '0');
  const ymd = (d) => String(d.getFullYear()).padStart(4, '0') + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());

  /** 讀出 {功能: {n, first, last}}；格式不對的項目略過 */
  function read(raw) {
    const out = {};
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return out;
    for (const [k, v] of Object.entries(raw)) {
      if (v && typeof v === 'object' && typeof v.n === 'number' && v.n > 0) {
        out[k] = { n: Math.trunc(v.n), first: String(v.first != null ? v.first : v.last != null ? v.last : ''), last: String(v.last != null ? v.last : '') };
      }
    }
    return out;
  }

  /** 記一次使用，回傳新的統計（不改動傳入的） */
  function record(raw, label, now) {
    const stats = read(raw);
    const name = baseLabel(label);
    if (!name) return stats;
    const day = ymd(now || new Date());
    const cur = stats[name];
    stats[name] = { n: (cur ? cur.n : 0) + 1, first: cur ? cur.first : day, last: day };
    return stats;
  }

  /** 依次數由多到少（同次數看最近使用、再看名稱）→ [[名稱, {n, first, last}], …] */
  function ranked(raw) {
    const cmp = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
    return Object.entries(read(raw)).sort((a, b) => (b[1].n - a[1].n) || cmp(b[1].last, a[1].last) || cmp(a[0], b[0]));
  }

  /** 常用功能：至少用過 minUses 次的前 n 名 */
  function top(raw, n = 6, minUses = 2) {
    return ranked(raw).filter(([, v]) => v.n >= minUses).slice(0, n).map(([k]) => k);
  }

  return { baseLabel, read, record, ranked, top };
});
