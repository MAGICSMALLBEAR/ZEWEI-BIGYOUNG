/* localStorage 寫入失敗必須可見；多 key 更新先留復原紀錄，成功後才移除。 */
(function (root) {
  'use strict';
  const JOURNAL = 'ziwei.storage.pending';
  class StorageError extends Error {
    constructor(cause) { super('資料未儲存：儲存空間不足或瀏覽器禁止儲存。請保留畫面內容，先匯出備份再重試。'); this.name = 'ZiweiStorageError'; this.cause = cause; }
  }
  function create(getStorage, onError = () => {}) {
    let blocked = null;
    const fail = (e) => { const error = e instanceof StorageError ? e : new StorageError(e); onError(error); throw error; };
    function recover() {
      try {
        const s = getStorage(), raw = s.getItem(JOURNAL);
        if (raw) {
          const rows = JSON.parse(raw);
          if (!Array.isArray(rows) || rows.some((r) => !Array.isArray(r) || r.length !== 2 || !String(r[0]).startsWith('ziwei.') || r[0] === JOURNAL || (r[1] !== null && typeof r[1] !== 'string'))) throw new Error('Invalid recovery journal');
          // 尚未提交的交易一律回復舊值，含上次關閉頁面時中斷的交易。
          for (const [k, v] of rows) { if (v === null) s.removeItem(k); else s.setItem(k, v); }
          s.removeItem(JOURNAL);
        }
        blocked = null;
        return true;
      } catch (e) { blocked = e; onError(new StorageError(e)); return false; }
    }
    function read(k) {
      try {
        const s = getStorage();
        // 若復原未完成，對外仍只呈現提交前的資料，禁止在半套資料上繼續寫入。
        const raw = s.getItem(JOURNAL);
        if (raw) { const row = JSON.parse(raw).find((r) => r[0] === k); if (row) return row[1]; }
        return s.getItem(k);
      } catch (_) { return null; }
    }
    function batch(values) {
      const rows = Object.entries(values).map(([k, v]) => [k, v === null ? null : String(v)]);
      try {
        if (blocked && !recover()) throw blocked;
        const s = getStorage();
        if (s.getItem(JOURNAL) && !recover()) throw blocked;
        const before = rows.map(([k]) => [k, s.getItem(k)]);
        // 預寫失敗時還沒有修改任何資料。
        s.setItem(JOURNAL, JSON.stringify(before));
        try {
          for (const [k, v] of rows) { if (v === null) s.removeItem(k); else s.setItem(k, v); }
          s.removeItem(JOURNAL); // 唯一提交點
        } catch (e) { recover(); throw e; }
        return true;
      } catch (e) { return fail(e); }
    }
    function write(k, v) { return batch({ [k]: v }); }
    return { read, write, batch, recover, StorageError };
  }
  const api = { create, StorageError, JOURNAL };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiStorage = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
