// mobile/learning_path.js - 學習路徑（U5），與 flutter_app/lib/learning_path.dart 同規則
// 路徑內容：mobile/learning_path.json（與 App assets 同一份）；進度存在 ziwei.prefs 的 learningPath，隨備份與 App 互通
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiLearningPath = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const pad = (n) => String(n).padStart(2, '0');

  function make(data) {
    const levels = (data && data.levels) || [];
    const steps = levels.flatMap((l) => l.steps);
    const ids = new Set(steps.map((s) => s.id));
    /** 讀出進度（只留路徑裡還存在的步驟） */
    function progress(raw) {
      const out = {};
      if (raw && typeof raw === 'object' && !Array.isArray(raw)) {
        for (const [k, v] of Object.entries(raw)) if (ids.has(k) && v != null) out[k] = String(v);
      }
      return out;
    }
    /** 切換一步的完成狀態，回傳新的進度 */
    function toggle(raw, id, now) {
      const p = progress(raw);
      if (id in p) delete p[id];
      else { const d = now || new Date(); p[id] = String(d.getFullYear()).padStart(4, '0') + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); }
      return p;
    }
    /** 下一步：第一個還沒完成的步驟 */
    const next = (raw) => { const p = progress(raw); return steps.find((s) => !(s.id in p)) || null; };
    return { note: (data && data.meta && data.meta.note) || '', levels, steps, progress, toggle, next };
  }

  let cached = null;
  function load() {
    if (cached) return cached;
    cached = fetch('learning_path.json')
      .then((r) => { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
      .then(make)
      .catch((e) => { cached = null; throw e; });
    return cached;
  }

  return { make, load };
});
