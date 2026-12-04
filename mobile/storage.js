/* PWA 儲存層：支援部署路徑隔離的 IndexedDB 大容量持久化＋localStorage 交易復原。
   寫入失敗必須可見；多 key 更新在 localStorage 先留復原紀錄，在 IndexedDB 採單一原子交易。 */
(function (root) {
  'use strict';
  const JOURNAL = 'ziwei.storage.pending';
  const META_MODE = '__meta__.mode';
  const META_SPILLED = '__meta__.spilled';
  const STORE_NAME = 'kv';
  const REC_STORE = 'recordings';
  const DEFAULT_SPILL_BYTES = 256 * 1024; // 256 KB 以上撞到 localStorage 配額才自動溢出到 IndexedDB

  class StorageError extends Error {
    constructor(cause) {
      super('資料未儲存：儲存空間不足或瀏覽器禁止儲存。請保留畫面內容，先匯出備份再重試。');
      this.name = 'ZiweiStorageError';
      this.cause = cause;
    }
  }

  function defaultDbName() {
    try {
      const p = root.location && root.location.pathname
        ? root.location.pathname.replace(/[^/]*$/, '')
        : '/';
      return 'ziwei-storage-' + encodeURIComponent(p || '/');
    } catch (_) {
      return 'ziwei-storage-default';
    }
  }

  function isQuotaError(e) {
    if (!e) return false;
    const name = String(e.name || '');
    const msg = String(e.message || '');
    return name === 'QuotaExceededError' || name === 'NS_ERROR_DOM_QUOTA_REACHED' ||
      /quota/i.test(name) || /quota/i.test(msg);
  }

  function storageUsageBytes(s) {
    let total = 0;
    try {
      if (typeof s.length === 'number' && typeof s.key === 'function') {
        for (let i = 0; i < s.length; i++) {
          const k = s.key(i);
          if (!k) continue;
          const v = s.getItem(k);
          total += (k.length + (v ? v.length : 0)) * 2;
        }
      }
    } catch (_) {}
    return total;
  }

  function listZiweiKeys(s) {
    const out = [];
    try {
      if (typeof s.length === 'number' && typeof s.key === 'function') {
        for (let i = 0; i < s.length; i++) {
          const k = s.key(i);
          if (k && k.startsWith('ziwei.') && k !== JOURNAL) out.push(k);
        }
      } else if (s && typeof s === 'object' && s.data && typeof s.data === 'object') {
        for (const k of Object.keys(s.data)) {
          if (k.startsWith('ziwei.') && k !== JOURNAL) out.push(k);
        }
      }
    } catch (_) {}
    return out;
  }

  function openIdb(idbFactory, dbName) {
    return new Promise((resolve, reject) => {
      try {
        const req = idbFactory.open(dbName, 2);
        req.onupgradeneeded = () => {
          const db = req.result;
          if (!db.objectStoreNames.contains(STORE_NAME)) {
            db.createObjectStore(STORE_NAME, { keyPath: 'k' });
          }
          if (!db.objectStoreNames.contains(REC_STORE)) {
            const rs = db.createObjectStore(REC_STORE, { keyPath: 'id' });
            if (rs && rs.createIndex) rs.createIndex('byRecord', 'recordId', { unique: false });
          }
        };
        req.onsuccess = () => resolve(req.result);
        req.onerror = () => reject(req.error || new Error('IndexedDB open failed'));
      } catch (e) {
        reject(e);
      }
    });
  }

  function idbGetAll(db) {
    return new Promise((resolve, reject) => {
      try {
        const tx = db.transaction(STORE_NAME, 'readonly');
        const req = tx.objectStore(STORE_NAME).getAll();
        req.onsuccess = () => resolve(Array.isArray(req.result) ? req.result : []);
        req.onerror = () => reject(req.error || new Error('IndexedDB read failed'));
      } catch (e) {
        reject(e);
      }
    });
  }

  function idbPutBatch(db, entries) {
    return new Promise((resolve, reject) => {
      try {
        const tx = db.transaction(STORE_NAME, 'readwrite');
        const st = tx.objectStore(STORE_NAME);
        for (const [k, v] of entries) {
          if (v === null || v === undefined) st.delete(k);
          else st.put({ k, v: String(v) });
        }
        tx.oncomplete = () => resolve(true);
        tx.onerror = () => reject(tx.error || new Error('IndexedDB write failed'));
        tx.onabort = () => reject(tx.error || new Error('IndexedDB transaction aborted'));
      } catch (e) {
        reject(e);
      }
    });
  }

  function create(getStorage, onError = () => {}, options = {}) {
    let blocked = null;
    let db = null;
    let mode = 'localStorage'; // 'localStorage' | 'hybrid' | 'idb-only'
    const idbCache = new Map();
    const spilledKeys = new Set();
    let pendingFlush = Promise.resolve();
    const dbName = options.dbName || defaultDbName();
    const spillThreshold = typeof options.spillThresholdBytes === 'number'
      ? options.spillThresholdBytes
      : DEFAULT_SPILL_BYTES;
    const getIdb = () => (options.indexedDB !== undefined ? options.indexedDB : root.indexedDB);

    const fail = (e) => {
      const error = e instanceof StorageError ? e : new StorageError(e);
      onError(error);
      throw error;
    };

    function queueIdbWrite(entries, rollback) {
      if (!db) return Promise.resolve(false);
      const next = pendingFlush.catch(() => {}).then(async () => {
        try {
          await idbPutBatch(db, entries);
          return true;
        } catch (e) {
          if (rollback) rollback();
          onError(new StorageError(e));
          return false;
        }
      });
      pendingFlush = next;
      return next;
    }

    function recover() {
      try {
        const s = getStorage(), raw = s.getItem(JOURNAL);
        if (raw) {
          const rows = JSON.parse(raw);
          if (!Array.isArray(rows) || rows.some((r) => !Array.isArray(r) || r.length !== 2 || !String(r[0]).startsWith('ziwei.') || r[0] === JOURNAL || (r[1] !== null && typeof r[1] !== 'string'))) {
            throw new Error('Invalid recovery journal');
          }
          // 尚未提交的交易一律回復舊值，含上次關閉頁面時中斷的交易。
          for (const [k, v] of rows) {
            if (v === null) s.removeItem(k);
            else s.setItem(k, v);
          }
          s.removeItem(JOURNAL);
        }
        blocked = null;
        return true;
      } catch (e) {
        blocked = e;
        onError(new StorageError(e));
        return false;
      }
    }

    async function hydrate() {
      const idb = getIdb();
      if (!idb || typeof idb.open !== 'function') {
        mode = 'localStorage';
        return { engine: mode, hydrated: 0, migrated: 0 };
      }
      try {
        db = await openIdb(idb, dbName);
        const rows = await idbGetAll(db);
        let savedMode = 'hybrid';
        idbCache.clear();
        spilledKeys.clear();
        for (const row of rows) {
          if (!row || typeof row.k !== 'string') continue;
          if (row.k === META_MODE) {
            if (row.v === 'idb-only' || row.v === 'hybrid') savedMode = row.v;
          } else if (row.k === META_SPILLED) {
            try {
              const arr = JSON.parse(row.v);
              if (Array.isArray(arr)) arr.forEach((k) => { if (typeof k === 'string') spilledKeys.add(k); });
            } catch (_) {}
          } else if (row.k.startsWith('ziwei.') && typeof row.v === 'string') {
            idbCache.set(row.k, row.v);
          }
        }
        // 自動將舊 localStorage 內的 ziwei.* 遷移到 IndexedDB（不覆蓋已溢出的新資料）
        const toMigrate = [];
        try {
          const s = getStorage();
          for (const k of listZiweiKeys(s)) {
            if (spilledKeys.has(k) || savedMode === 'idb-only') continue;
            const v = s.getItem(k);
            if (typeof v === 'string' && idbCache.get(k) !== v) {
              idbCache.set(k, v);
              toMigrate.push([k, v]);
            }
          }
        } catch (_) {}
        if (toMigrate.length) {
          await idbPutBatch(db, toMigrate);
        }
        mode = savedMode;
        return { engine: mode, hydrated: idbCache.size, migrated: toMigrate.length };
      } catch (_) {
        db = null;
        mode = 'localStorage';
        return { engine: mode, hydrated: 0, migrated: 0 };
      }
    }

    function read(k) {
      if (mode === 'idb-only' || spilledKeys.has(k)) {
        return idbCache.has(k) ? idbCache.get(k) : null;
      }
      try {
        const s = getStorage();
        // 若復原未完成，對外仍只呈現提交前的資料，禁止在半套資料上繼續寫入。
        const raw = s.getItem(JOURNAL);
        if (raw) {
          const row = JSON.parse(raw).find((r) => r[0] === k);
          if (row) return row[1];
        }
        const v = s.getItem(k);
        if (v !== null) return v;
      } catch (_) {}
      return idbCache.has(k) ? idbCache.get(k) : null;
    }

    function batch(values) {
      const rows = Object.entries(values).map(([k, v]) => [k, v === null ? null : String(v)]);
      const prevCache = rows.map(([k]) => [k, idbCache.has(k) ? idbCache.get(k) : null]);
      const prevSpilled = new Set(spilledKeys);
      const applyCache = () => {
        for (const [k, v] of rows) {
          if (v === null) idbCache.delete(k);
          else idbCache.set(k, v);
        }
      };
      const rollbackCache = () => {
        for (const [k, v] of prevCache) {
          if (v === null) idbCache.delete(k);
          else idbCache.set(k, v);
        }
        spilledKeys.clear();
        prevSpilled.forEach((k) => spilledKeys.add(k));
      };

      // 純 IndexedDB 大容量模式：直接寫入快取並以單一 IDB 交易原子提交
      if (mode === 'idb-only' && db) {
        applyCache();
        queueIdbWrite(rows, rollbackCache);
        return true;
      }

      const payloadBytes = rows.reduce((sum, [k, v]) => sum + (k.length + (v ? v.length : 0)) * 2, 0);
      try {
        if (blocked && !recover()) throw blocked;
        const s = getStorage();
        if (s.getItem(JOURNAL) && !recover()) throw blocked;
        const before = rows.map(([k]) => [k, s.getItem(k)]);
        // 預寫失敗時還沒有修改任何資料。
        s.setItem(JOURNAL, JSON.stringify(before));
        try {
          for (const [k, v] of rows) {
            if (v === null) s.removeItem(k);
            else s.setItem(k, v);
          }
          s.removeItem(JOURNAL); // 唯一提交點
        } catch (e) {
          recover();
          throw e;
        }
        applyCache();
        let spilledChanged = false;
        for (const [k] of rows) {
          if (spilledKeys.delete(k)) spilledChanged = true;
        }
        if (db) {
          const idbEntries = spilledChanged
            ? [...rows, [META_SPILLED, JSON.stringify([...spilledKeys])]]
            : rows;
          queueIdbWrite(idbEntries, rollbackCache);
        }
        return true;
      } catch (e) {
        // 大筆資料撞到 localStorage 5 MB 上限且 IndexedDB 就緒時，自動無痛溢出至 IndexedDB
        let currentUsage = 0;
        try { currentUsage = storageUsageBytes(getStorage()); } catch (_) {}
        if (db && isQuotaError(e) && (payloadBytes >= spillThreshold || currentUsage >= 1024 * 1024 || spilledKeys.size > 0)) {
          try {
            const s = getStorage();
            try { s.removeItem(JOURNAL); } catch (_) {}
            for (const [k] of rows) {
              try { s.removeItem(k); } catch (_) {}
              spilledKeys.add(k);
            }
          } catch (_) {
            for (const [k] of rows) spilledKeys.add(k);
          }
          applyCache();
          blocked = null;
          queueIdbWrite([...rows, [META_SPILLED, JSON.stringify([...spilledKeys])]], rollbackCache);
          return true;
        }
        return fail(e);
      }
    }

    function write(k, v) { return batch({ [k]: v }); }

    async function enableIdbOnly() {
      if (!db) throw new Error('目前瀏覽器環境未啟用 IndexedDB');
      const entries = [];
      try {
        const s = getStorage();
        for (const k of listZiweiKeys(s)) {
          const v = read(k);
          if (typeof v === 'string') {
            idbCache.set(k, v);
            entries.push([k, v]);
          }
        }
      } catch (_) {}
      for (const [k, v] of idbCache.entries()) {
        if (!entries.some(([ek]) => ek === k)) entries.push([k, v]);
      }
      entries.push([META_MODE, 'idb-only'], [META_SPILLED, '[]']);
      await idbPutBatch(db, entries);
      // 驗證讀回確認資料安全在 IndexedDB 內，才清理 localStorage 空間
      const verify = await idbGetAll(db);
      const map = new Map(verify.map((r) => [r.k, r.v]));
      if (map.get(META_MODE) !== 'idb-only') throw new Error('IndexedDB 寫入驗證失敗');
      mode = 'idb-only';
      spilledKeys.clear();
      try {
        const s = getStorage();
        for (const k of listZiweiKeys(s)) {
          s.removeItem(k);
        }
      } catch (_) {}
      return info();
    }

    async function syncNow() {
      if (!db) return info();
      const entries = [];
      for (const [k, v] of idbCache.entries()) entries.push([k, v]);
      if (mode !== 'idb-only') {
        try {
          const s = getStorage();
          for (const k of listZiweiKeys(s)) {
            if (spilledKeys.has(k)) continue;
            const v = s.getItem(k);
            if (typeof v === 'string') {
              idbCache.set(k, v);
              entries.push([k, v]);
            }
          }
        } catch (_) {}
      }
      if (entries.length) await idbPutBatch(db, entries);
      return info();
    }

    function info() {
      let bytes = 0;
      if (mode === 'idb-only' || spilledKeys.size > 0) {
        for (const [k, v] of idbCache.entries()) bytes += (k.length + v.length) * 2;
      } else {
        try { bytes = storageUsageBytes(getStorage()); } catch (_) {}
        if (!bytes) {
          for (const [k, v] of idbCache.entries()) bytes += (k.length + v.length) * 2;
        }
      }
      return {
        engine: mode,
        idbReady: !!db,
        keys: idbCache.size,
        spilled: spilledKeys.size,
        bytes,
        dbName,
      };
    }

    const memRecs = new Map();

    async function recPut(item) {
      if (!item || !item.id) throw new Error('無效的錄音項目');
      if (!db || !db.objectStoreNames || !db.objectStoreNames.contains(REC_STORE)) {
        memRecs.set(item.id, item);
        return true;
      }
      return new Promise((resolve, reject) => {
        try {
          const tx = db.transaction(REC_STORE, 'readwrite');
          tx.objectStore(REC_STORE).put(item);
          tx.oncomplete = () => resolve(true);
          tx.onerror = () => reject(tx.error || new Error('錄音寫入失敗'));
          tx.onabort = () => reject(tx.error || new Error('錄音交易中止'));
        } catch (e) { reject(e); }
      });
    }

    async function recGet(id) {
      if (!db || !db.objectStoreNames || !db.objectStoreNames.contains(REC_STORE)) {
        return memRecs.get(id) || null;
      }
      return new Promise((resolve, reject) => {
        try {
          const tx = db.transaction(REC_STORE, 'readonly');
          const req = tx.objectStore(REC_STORE).get(id);
          req.onsuccess = () => resolve(req.result || null);
          req.onerror = () => reject(req.error || new Error('錄音讀取失敗'));
        } catch (e) { reject(e); }
      });
    }

    async function recList(recordId) {
      let rows;
      if (!db || !db.objectStoreNames || !db.objectStoreNames.contains(REC_STORE)) {
        rows = [...memRecs.values()];
      } else {
        rows = await new Promise((resolve, reject) => {
          try {
            const tx = db.transaction(REC_STORE, 'readonly');
            const req = tx.objectStore(REC_STORE).getAll();
            req.onsuccess = () => resolve(Array.isArray(req.result) ? req.result : []);
            req.onerror = () => reject(req.error || new Error('錄音清單讀取失敗'));
          } catch (e) { reject(e); }
        });
      }
      return rows
        .filter((r) => r && (!recordId || r.recordId === recordId))
        .sort((a, b) => String(b.createdAt || '').localeCompare(String(a.createdAt || '')));
    }

    async function recDelete(id) {
      if (!db || !db.objectStoreNames || !db.objectStoreNames.contains(REC_STORE)) {
        memRecs.delete(id);
        return true;
      }
      return new Promise((resolve, reject) => {
        try {
          const tx = db.transaction(REC_STORE, 'readwrite');
          tx.objectStore(REC_STORE).delete(id);
          tx.oncomplete = () => resolve(true);
          tx.onerror = () => reject(tx.error || new Error('錄音刪除失敗'));
        } catch (e) { reject(e); }
      });
    }

    return {
      read,
      write,
      batch,
      recover,
      hydrate,
      flush: () => pendingFlush,
      enableIdbOnly,
      syncNow,
      info,
      recPut,
      recGet,
      recList,
      recDelete,
      StorageError,
    };
  }

  const api = { create, StorageError, JOURNAL };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiStorage = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
