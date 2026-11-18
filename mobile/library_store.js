/* 命盤庫資料操作與畫面分離；純函式，交由 storage 層一次提交。 */
(function (root) {
  'use strict';
  const identity = (i) => [i.date, i.time, i.gender, i.place || '', i.twin || i.twinOrder || 1].join('|');
  const matches = (row, input) => input.id ? row.id === input.id : identity(row) === identity(input);
  function remember(old, input, tags) {
    const prev = old.find((i) => matches(i, input));
    const meta = {};
    if (prev) ['id', 'name', 'category', 'notes', 'saved', 'centerNote', 'palaceNotes', 'hourUnknown'].forEach((k) => { if (prev[k] != null) meta[k] = prev[k]; });
    let unsaved = 0;
    return [{ ...meta, ...input, tags, savedAt: new Date().toISOString() },
      ...old.filter(i => i !== prev && (i.saved || !matches(i, input)))]
      .filter((i) => i.saved || ++unsaved <= 100);
  }
  const api = { identity, matches, remember };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiLibrary = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
