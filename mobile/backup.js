/* 完整備份：與 App 互通的格式（tw.dageng.ziwei.backup schema 1，對應 flutter_app/lib/library_data.dart）
   - 只匯出「已儲存」的命盤；Gemini 金鑰不入備份
   - App 獨有資料（事件、合盤對象、自訂出生地、定盤評估、PWA 用不到的設定）原樣保留，下次匯出再帶回去
   瀏覽器：window.ZiweiBackup；node：module.exports。 */
(function (root) {
  'use strict';
  const Personal = root.ZiweiPersonal || (typeof require === 'function' ? require('./personal_data.js') : null);

  const O = root.ZiweiOrganizer || (typeof require === 'function' ? require('./organizer.js') : null);
  const FORMAT = 'tw.dageng.ziwei.backup';
  const SCHEMA = 1;
  const MAX_BYTES = 20 * 1024 * 1024;
  /** 存在 PWA 顯示設定（ziwei.prefs）、與 App 設定同名的鍵 */
  const PREF_KEYS = ['textScale', 'fontKey', 'theme', 'palaceFriend', 'palaceCareer', 'arrowStyle', 'centerLayout', 'centerText',
    'boardDensity', 'boardTheme', 'quickBar', 'quickButtons', 'displayNames',
    'showPalaceAges', 'showDirections', 'boardFont', 'hiddenStarGroups', 'boardMode', 'boardLayout', 'selfHuaDisplay', 'selfHuaBadgeStyle',
    'calendarSolarBanner'];
  /** 只存在本機、不進備份的設定（App 與 PWA） */
  const SECRET_KEYS = ['gemini_api_key', 'gemini_model', 'gemini', 'ai', 'ai_api_keys', 'backupState', 'syncBaselines'];
  const PALACE_RE = /^\d{4}-\d{2}-\d{2}$/;
  const TIME_RE = /^(?:[01]\d|2[0-3]):[0-5]\d$/;
  const SCHOOL_DEFAULT = {
    geng: '陽武同相',
    wu: '貪陰右機',
    ren: '梁紫左武',
    lateZi: '隔日',
    leap: '月中',
    huoLing: '全書順行',
    tianma: '年馬',
    xiaoxian: '男順女逆',
    shenshaRule: '通行順數',
    gui: '破巨陰貪', yearSwitch: '正月初一', flowStarLevel: '精簡祿羊陀', brightnessSchool: '全書', chartMode: '天盤',
    childhood: '全書童限', multipleBirthPalace: '命宮',
  };
  const SCHOOL_KEYS = Object.keys(SCHOOL_DEFAULT);

  /** App 的命盤辨識：有 id 用 id，沒有用「日期｜時間｜性別｜出生地」 */
  const identity = (r) => r.id || ('legacy:' + [r.date, r.time, r.gender, r.place || ''].join('|') + ((r.twinOrder || r.twin || 1) > 1 ? '|birth:' + (r.twinOrder || r.twin) : ''));

  /** 檢查一筆命盤（規則同 LibraryData.record 的主要欄位） */
  function checkRecord(r) {
    if (!r || typeof r !== 'object') throw new Error('命盤格式不正確');
    if (typeof r.date !== 'string' || !PALACE_RE.test(r.date)) throw new Error('命盤生日格式不正確');
    const [y, m, d] = r.date.split('-').map(Number);
    const t = new Date(Date.UTC(y, m - 1, d));
    if (y < 1600 || y > 2600 || t.getUTCMonth() !== m - 1 || t.getUTCDate() !== d) throw new Error('命盤生日不存在或超出 1600–2600');
    if (typeof r.time !== 'string' || !TIME_RE.test(r.time)) throw new Error('命盤時間格式不正確');
    if (r.gender !== '男' && r.gender !== '女') throw new Error('命盤性別不正確');
    if (r.year != null && (!Number.isInteger(r.year) || r.year < 1599 || r.year > 2600)) throw new Error('流年年份不正確');
    if (r.tags != null && (!Array.isArray(r.tags) || r.tags.length > 50 || r.tags.some((t2) => typeof t2 !== 'string' || t2.length > 40))) {
      throw new Error('標籤格式不正確（最多 50 個，每個 40 字內）');
    }
    ['id', 'name', 'relationship', 'category', 'notes', 'place', 'placeName', 'savedAt', 'centerNote'].forEach((k) => {
      if (r[k] != null && typeof r[k] !== 'string') throw new Error(k + ' 必須是文字');
    });
    if (r.annotations != null && (typeof r.annotations !== 'object' || !Array.isArray(r.annotations.strokes) || r.annotations.strokes.length > 400)) {
      throw new Error('筆跡格式不正確（最多 400 筆）');
    }
    if (r.twinOrder != null && (!Number.isInteger(r.twinOrder) || r.twinOrder < 1 || r.twinOrder > 12)) throw new Error('胎次需為 1–12');
    if (r.hourUnknown != null && typeof r.hourUnknown !== 'boolean') throw new Error('時辰不詳必須是 true／false');
    if (r.palaceNotes != null) {
      const n = r.palaceNotes;
      if (typeof n !== 'object' || Array.isArray(n) || Object.keys(n).length > 12 ||
          Object.values(n).some((v) => typeof v !== 'string' || v.length > 2000)) throw new Error('宮位筆記格式不正確（12 宮，每則 2000 字內）');
    }
    return r;
  }

  const list = (v, what) => {
    if (v == null) return [];
    if (!Array.isArray(v) || v.length > 10000 || v.some((e) => !e || typeof e !== 'object')) throw new Error(what + ' 格式不正確或筆數過多');
    return v;
  };

  // ---------------------------------------------------------------- PWA → App
  /** PWA 命盤 → App 命盤（保留 App 帶來的其他欄位，例如 flow、privacy、placeName） */
  function toAppRecord(i, school) {
    const r = { ...i };
    delete r.saved; delete r.twin;
    SCHOOL_KEYS.forEach((k) => delete r[k]);
    r.id = i.id || identity(i);
    r.year = i.year === '' || i.year == null ? null : Number(i.year);
    if (!Number.isInteger(r.year)) r.year = null;
    r.place = i.place || '';
    r.placeName = i.placeName || (i.place || '未校正');
    r.twinOrder = i.twin || i.twinOrder || 1;
    r.school = {};
    SCHOOL_KEYS.forEach((k) => { r.school[k] = i[k] || school[k] || SCHOOL_DEFAULT[k]; });
    r.tags = Array.isArray(i.tags) ? i.tags : [];
    ['name', 'category', 'notes', 'centerNote'].forEach((k) => { if (r[k] == null) delete r[k]; });
    return r;
  }

  /**
   * @param snap { history, categories, divinations, divCats, divGroups, learning, prefs, school, labelLayers, showShensha, showGods, extra }
   */
  function toBackup(snap, now) {
    const school = { ...SCHOOL_DEFAULT, ...(snap.school || {}) };
    const extra = snap.extra || {};
    const settings = { ...(extra.settings || {}) };
    SECRET_KEYS.forEach((k) => delete settings[k]);
    PREF_KEYS.forEach((k) => { if (snap.prefs && snap.prefs[k] != null) settings[k] = snap.prefs[k]; });
    Object.assign(settings, school, {
      leapRuleVersion: 2,
      palaceLabelLayers: snap.labelLayers == null ? 1 : snap.labelLayers,
      showShensha: snap.showShensha !== false,
      showTwelveGods: !!snap.showGods,
      customCategories: snap.categories || [],
      divCategories: snap.divCats || [],
      divGroups: snap.divGroups || [],
    });
    if (settings.webdav && typeof settings.webdav === 'object') { settings.webdav = { ...settings.webdav }; delete settings.webdav.pass; }
    const records = (snap.history || []).filter((i) => i.saved).map((i) => toAppRecord(i, school));
    const owners = new Map();
    for (const r of records) {
      for (const key of [[r.date, r.time, r.gender].join('|'), [r.date, r.gender, r.place || ''].join('|')]) {
        const ids = owners.get(key) || new Set(); ids.add(r.id); owners.set(key, ids);
      }
    }
    const owned = rows => (rows || []).map(r => {
      const ids = owners.get(r.profile);
      return ids && ids.size === 1 ? { ...r, profile: [...ids][0], ...(r.input ? { input: { ...r.input, id: [...ids][0] } } : {}) } : r;
    });
    const output = {
      format: FORMAT,
      schema: SCHEMA,
      createdAt: (now || new Date()).toISOString(),
      data: {
        records,
        settings,
        learning: snap.learning || {},
        events: owned(extra.events),
        partners: extra.partners || [],
        places: extra.places || [],
        assessments: owned(extra.assessments),
        divinations: snap.divinations || [],
        ...((extra.snapshots || []).length ? { snapshots: owned(extra.snapshots) } : {}),
        ...((extra.recovery || []).length ? { recovery: extra.recovery } : {}),
        ...((extra.followups || []).length ? { followups: extra.followups } : {}),
      },
    };
    output.data = O.normalize(output.data);
    return output;
  }

  // ---------------------------------------------------------------- App → PWA
  function toPwaRecord(r) {
    const s = r.school && typeof r.school === 'object' ? r.school : {};
    const i = { ...r };
    delete i.school; delete i.twinOrder;
    i.id = r.id || identity(r);
    i.year = r.year == null ? '' : String(r.year);
    i.place = r.place || '';
    SCHOOL_KEYS.forEach((k) => { i[k] = s[k] || SCHOOL_DEFAULT[k]; });
    i.twin = r.twinOrder || 1;
    i.tags = Array.isArray(r.tags) ? r.tags : [];
    i.category = r.category || '未分類';
    i.saved = true;
    return i;
  }

  /** 解析備份檔：App／PWA 完整備份，或舊版單張命盤 JSON。錯誤時丟出可讀的訊息 */
  function parseBackup(text) {
    if (typeof text !== 'string') throw new Error('備份內容不是文字');
    if (new TextEncoder().encode(text).length > MAX_BYTES) throw new Error('備份超過 20 MB');
    let raw;
    try { raw = JSON.parse(text.replace(/^﻿/, '')); } catch (e) { throw new Error('不是有效的 JSON'); }
    if (raw && raw.app === 'ziwei' && raw.input) return { kind: 'single', input: raw.input };
    if (raw && !Array.isArray(raw) && raw.date) return { kind: 'single', input: raw };
    if (!raw || raw.format !== FORMAT || raw.schema !== SCHEMA || !raw.data || typeof raw.data !== 'object') {
      throw new Error('無法辨認的備份格式或版本');
    }
    const d = O.normalize(raw.data);
    for (const r of d.recovery || []) if (r.type === 'delete' && r.section === 'records' && r.before) checkRecord(r.before);
    const records = list(d.records, '命盤').map(checkRecord);
    if (d.settings != null && (typeof d.settings !== 'object' || Array.isArray(d.settings))) throw new Error('settings 格式不正確');
    const presets = d.settings?.schoolPresets;
    if (presets != null && (!Array.isArray(presets) || presets.length > 40 || presets.some(p => !p || typeof p.name !== 'string' || !p.name || p.name.length > 40 || !p.school || typeof p.school !== 'object'))) throw new Error('門派比較方案格式不正確');
    const research = root.ZiweiResearch || require('./research.js');
    const reportTemplates = d.settings?.reportTemplates;
    if (reportTemplates != null && (!Array.isArray(reportTemplates) || reportTemplates.length > 30 || reportTemplates.some(t => !research.validReportTemplate(t)))) throw new Error('報告章節範本格式不正確');
    if (d.learning != null && (typeof d.learning !== 'object' || Array.isArray(d.learning))) throw new Error('learning 格式不正確');
    for (const [key, card] of Object.entries(d.learning || {})) {
      if (key.startsWith(research.cardPrefix) && !research.validCard(card)) throw new Error('複習卡格式不正確');
      if (research.validLearningEntry(key, card) === false) throw new Error(key.startsWith('quiz-stat:') ? '題庫統計格式不正確' : key.startsWith('practice:') ? '範例盤練習紀錄格式不正確' : '講義書籤或影片筆記格式不正確');
    }
    const divinations = list(d.divinations, '占卦紀錄');
    divinations.forEach((v) => { if (typeof v.id !== 'string' || typeof v.time !== 'string' || typeof v.question !== 'string') throw new Error('占卦紀錄格式不正確'); });
    return {
      kind: 'full',
      createdAt: raw.createdAt,
      records,
      settings: { ...(d.settings || {}) },
      learning: d.learning || {},
      divinations,
      events: list(d.events, '事件'),
      partners: list(d.partners, '合盤對象'),
      places: list(d.places, '自訂出生地'),
      assessments: list(d.assessments, '定盤評估'),
      recovery: d.recovery || [], followups: d.followups || [],
      snapshots: Personal.validateSnapshots(d.snapshots).map(s => { checkRecord(s.input); return s; }),
    };
  }

  /**
   * 合併到本機：同編號的命盤、占卦預設保留本機（overwrite 時用備份）；
   * restoreSettings 時以備份的設定為主，本機的 Gemini 金鑰不受影響（金鑰本來就不在備份）。
   */
  function merge(snap, inc, opts) {
    const overwrite = !!(opts && opts.overwrite);
    const restoreSettings = !(opts && opts.restoreSettings === false);
    const combine = (a, b, key) => {
      const out = new Map(a.map((r) => [key(r), r]));
      b.forEach((r) => { if (overwrite || !out.has(key(r))) out.set(key(r), r); });
      return [...out.values()];
    };
    // PWA 一組生辰只存一筆：以生辰比對；保留本機那筆時接收 App 的 id，下次匯回 App 仍認得是同一筆
    const histKey = (i) => [i.date, i.time, i.gender, i.place || ''].join('|');
    const out = new Map((snap.history || []).map((i) => [histKey(i), i]));
    inc.records.map(toPwaRecord).forEach((r) => {
      const k = histKey(r), cur = out.get(k);
      if (!cur || !cur.saved || overwrite) out.set(k, cur && !overwrite ? { ...cur, ...r } : r);
      else if (!cur.id && r.id) out.set(k, { ...cur, id: r.id });
    });
    const all = [...out.values()];
    const history = [...all.filter((i) => i.saved), ...all.filter((i) => !i.saved)];
    const research = root.ZiweiResearch || require('./research.js');
    const learning = research.mergeLearning(snap.learning || {}, inc.learning || {}, overwrite);
    const s = inc.settings;
    const next = {
      ...snap,
      history,
      learning,
      divinations: combine(snap.divinations || [], inc.divinations, (r) => r.id),
      categories: [...new Set([...(snap.categories || []), ...(Array.isArray(s.customCategories) ? s.customCategories : [])])],
      divCats: [...new Set([...(snap.divCats || []), ...(Array.isArray(s.divCategories) ? s.divCategories : [])])],
      divGroups: [...new Set([...(snap.divGroups || []), ...(Array.isArray(s.divGroups) ? s.divGroups : [])])],
      extra: {
        events: combine((snap.extra && snap.extra.events) || [], inc.events, (r) => r.id || JSON.stringify(r)),
        partners: combine((snap.extra && snap.extra.partners) || [], inc.partners, identity),
        places: combine((snap.extra && snap.extra.places) || [], inc.places, (r) => r.id || r.name),
        assessments: combine((snap.extra && snap.extra.assessments) || [], inc.assessments, (r) => String(r.id)),
        snapshots: combine((snap.extra && snap.extra.snapshots) || [], inc.snapshots || [], (r) => r.id),
        recovery: O.mergeRows(snap.extra?.recovery, inc.recovery),
        followups: O.mergeRows(snap.extra?.followups, inc.followups),
        settings: restoreSettings ? { ...s } : ((snap.extra && snap.extra.settings) || {}),
      },
    };
    if (restoreSettings) {
      const prefs = { ...(snap.prefs || {}) };
      PREF_KEYS.forEach((k) => { if (s[k] !== undefined) prefs[k] = s[k]; });
      next.prefs = prefs;
      next.school = {};
      SCHOOL_KEYS.forEach((k) => {
        next.school[k] = s[k] || (snap.school || {})[k] || SCHOOL_DEFAULT[k];
      });
      if ([0, 1, 2].includes(s.palaceLabelLayers)) next.labelLayers = s.palaceLabelLayers;
      if (typeof s.showShensha === 'boolean') next.showShensha = s.showShensha;
      if (typeof s.showTwelveGods === 'boolean') next.showGods = s.showTwelveGods;
    }
    SECRET_KEYS.forEach((k) => delete next.extra.settings[k]);
    const normalized = O.normalize({ ...next.extra, records: next.history.filter(r => r.saved).map(r => toAppRecord(r, next.school || snap.school)), divinations: next.divinations });
    const alive = new Set(normalized.records.map(identity));
    next.history = next.history.filter(r => !r.saved || alive.has(identity(r)));
    next.divinations = normalized.divinations;
    for (const k of ['events','snapshots','assessments']) next.extra[k] = normalized[k] || [];
    if (!next.extra.recovery.length) delete next.extra.recovery;
    if (!next.extra.followups.length) delete next.extra.followups;
    return next;
  }

  /** 還原預覽的筆數 */
  function summary(snap, inc) {
    const histKey = (i) => [i.date, i.time, i.gender, i.place || ''].join('|');
    const local = new Set((snap.history || []).filter((i) => i.saved).map(histKey));
    return {
      records: inc.records.length,
      duplicates: inc.records.filter((r) => local.has(histKey(r))).length,
      learning: Object.keys(inc.learning).length,
      divinations: inc.divinations.length,
      appOnly: inc.events.length + inc.partners.length + inc.places.length + inc.assessments.length,
    };
  }

  const api = { FORMAT, SCHEMA, PREF_KEYS, SECRET_KEYS, identity, checkRecord, toAppRecord, toPwaRecord, toBackup, parseBackup, merge, summary };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiBackup = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
