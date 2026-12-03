/* PWA 本機自動還原點（方案 A：不保存加密密碼，僅存於本機 IndexedDB / storage.js 防誤刪；
   保留最近 5 份，超過 7 天另有手動密碼加密匯出提醒）。
   瀏覽器：window.ZiweiAutoBackup；node：module.exports。 */
(function (root) {
  'use strict';

  const KEY_SNAPSHOTS = 'ziwei.autoSnapshots';
  const KEY_STATE = 'ziwei.autoSnapshotState';
  const INTERVAL_DAYS = 7;
  const MAX_KEEP = 5;

  function fnvHash(str) {
    let h1 = 0x811c9dc5;
    let h2 = 0x9e3779b9;
    for (let i = 0; i < str.length; i++) {
      const c = str.charCodeAt(i);
      h1 ^= c;
      h1 = Math.imul(h1, 0x01000193) >>> 0;
      h2 ^= (c + i) & 0xff;
      h2 = Math.imul(h2, 0x85ebca6b) >>> 0;
    }
    return (h1.toString(16).padStart(8, '0') + h2.toString(16).padStart(8, '0'));
  }

  function canonical(v) {
    if (Array.isArray(v)) return '[' + v.map(canonical).join(',') + ']';
    if (v && typeof v === 'object') {
      return '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + canonical(v[k])).join(',') + '}';
    }
    return JSON.stringify(v);
  }

  function hasUserData(backupData) {
    const d = (backupData && backupData.data) || backupData || {};
    return (Array.isArray(d.records) && d.records.length > 0) ||
      (Array.isArray(d.events) && d.events.length > 0) ||
      (Array.isArray(d.snapshots) && d.snapshots.length > 0) ||
      (Array.isArray(d.divinations) && d.divinations.length > 0) ||
      (d.learning && Object.keys(d.learning).length > 0) ||
      (Array.isArray(d.partners) && d.partners.length > 0) ||
      (Array.isArray(d.assessments) && d.assessments.length > 0);
  }

  function contentHash(backupObj) {
    const data = (backupObj && backupObj.data) || backupObj || {};
    return fnvHash(canonical(data));
  }

  function readJson(store, key, fallback) {
    try {
      const raw = store(key);
      if (!raw) return fallback;
      const parsed = JSON.parse(raw);
      return parsed == null ? fallback : parsed;
    } catch (_) {
      return fallback;
    }
  }

  function readState(store) {
    const s = readJson(store, KEY_STATE, {});
    return {
      enabled: s.enabled !== false,
      lastAt: typeof s.lastAt === 'string' ? s.lastAt : null,
      lastHash: typeof s.lastHash === 'string' ? s.lastHash : null,
    };
  }

  function listSnapshots(store) {
    const arr = readJson(store, KEY_SNAPSHOTS, []);
    if (!Array.isArray(arr)) return [];
    return arr.filter((x) => x && typeof x === 'object' && x.id && x.backup && x.createdAt);
  }

  function shouldRun(backupObj, state, opts) {
    const o = opts || {};
    const intervalDays = o.intervalDays == null ? INTERVAL_DAYS : o.intervalDays;
    if (!state || state.enabled === false) return false;
    if (!hasUserData(backupObj)) return false;
    const hash = contentHash(backupObj);
    if (state.lastHash === hash) return false;
    if (!state.lastAt) return true;
    const lastMs = Date.parse(state.lastAt);
    if (!Number.isFinite(lastMs)) return true;
    const nowMs = (o.now ? new Date(o.now) : new Date()).getTime();
    return (nowMs - lastMs) >= intervalDays * 86400 * 1000;
  }

  function createSnapshot(store, backupObj, opts) {
    const o = opts || {};
    const keep = o.keep == null ? MAX_KEEP : o.keep;
    const nowIso = (o.now ? new Date(o.now) : new Date()).toISOString();
    const jsonText = JSON.stringify(backupObj);
    const data = (backupObj && backupObj.data) || {};
    const hash = contentHash(backupObj);
    const entry = {
      id: 'snap-' + Date.now() + '-' + Math.random().toString(36).slice(2, 6),
      createdAt: nowIso,
      records: Array.isArray(data.records) ? data.records.length : 0,
      bytes: jsonText.length,
      hash,
      backup: backupObj,
    };
    const next = [entry].concat(listSnapshots(store)).slice(0, Math.max(1, keep));
    store(KEY_SNAPSHOTS, JSON.stringify(next));
    const curState = readState(store);
    store(KEY_STATE, JSON.stringify({
      enabled: curState.enabled,
      lastAt: nowIso,
      lastHash: hash,
    }));
    return entry;
  }

  function maybeRun(store, backupObj, opts) {
    const state = readState(store);
    if (!shouldRun(backupObj, state, opts)) return null;
    return createSnapshot(store, backupObj, opts);
  }

  function deleteSnapshot(store, id) {
    const next = listSnapshots(store).filter((x) => x.id !== id);
    store(KEY_SNAPSHOTS, JSON.stringify(next));
    return next;
  }

  function setEnabled(store, enabled) {
    const cur = readState(store);
    const next = { ...cur, enabled: !!enabled };
    store(KEY_STATE, JSON.stringify(next));
    return next;
  }

  const api = {
    KEY_SNAPSHOTS, KEY_STATE, INTERVAL_DAYS, MAX_KEEP,
    contentHash, hasUserData, readState, listSnapshots,
    shouldRun, createSnapshot, maybeRun, deleteSnapshot, setEnabled,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiAutoBackup = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
