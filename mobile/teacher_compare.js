// mobile/teacher_compare.js - 三師說法對照（F8），與 flutter_app/lib/teacher_compare.dart 同規則
// 資料：mobile/teacher_compare.json（tools/build_teacher_compare.py 產生，和 App assets 同一份）；需要時才下載。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory(require('./ziwei.js'));
  else root.ZiweiTeacherCompare = factory(root.Ziwei);
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';

  const VERDICTS = ['分歧', '各有側重', '一致'];

  function make(data) {
    const items = (data && data.items) || [];
    const byKey = new Map(items.map((it) => [it.key, it]));
    const item = (kind, subject, palace) => byKey.get(kind + '|' + subject + '|' + palace) || null;

    /** 這一宮的對照：先主星、再其他星（照宮內順序），最後本宮的生年四化 */
    function forPalace(palace, stars, sihuaMarks) {
      const out = [], seen = new Set();
      const add = (it) => { if (it && !seen.has(it.key)) { seen.add(it.key); out.push(it); } };
      (stars || []).filter((s) => Z.MAIN_STARS.includes(s)).forEach((s) => add(item('star', s, palace)));
      (stars || []).filter((s) => !Z.MAIN_STARS.includes(s)).forEach((s) => add(item('star', s, palace)));
      Object.values(sihuaMarks || {}).forEach((h) => add(item('sihua', '化' + h, palace)));
      return out;
    }

    /** 瀏覽篩選：verdict 為 null 不篩；query 比對星名／宮名／說法 */
    function filter(verdict, query) {
      const q = String(query || '').trim();
      return items.filter((it) => (verdict == null || it.verdict === verdict) &&
        (!q || it.subject.includes(q) || it.palace.includes(q) ||
          it.views.some((v) => v.text.includes(q))));
    }

    return { items, note: (data && data.meta && data.meta.note) || '', item, forPalace, filter };
  }

  let cached = null;
  /** 瀏覽器：下載 teacher_compare.json（SW 會快取）；Node 測試直接用 make() */
  function load() {
    if (cached) return cached;
    cached = fetch('teacher_compare.json')
      .then((r) => { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
      .then(make)
      .catch((e) => { cached = null; throw e; });
    return cached;
  }

  return { VERDICTS, make, load };
});
