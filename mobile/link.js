/* 命盤連結：生辰、出生地、門派編成 base64url 代碼（放進網址 #chart=… 或 QR code）。
 * 與 Flutter 版 lib/chart_link.dart 逐條對應（app/fixtures/link.json 對跑）。 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;

  const APP_BASE = 'ziwei://chart';
  const SCHOOL_KEYS = ['geng', 'wu', 'ren', 'gui', 'lateZi', 'leap', 'huoLing', 'kuiyue', 'tianma', 'xiaoxian', 'shenshaRule',
    'yearSwitch', 'flowStarLevel', 'brightnessSchool', 'chartMode', 'childhood', 'multipleBirthPalace', 'customSihua'];

  function b64urlEncode(str) {
    const bytes = new TextEncoder().encode(str);
    let bin = '';
    bytes.forEach((b) => { bin += String.fromCharCode(b); });
    const b64 = typeof btoa === 'function' ? btoa(bin) : Buffer.from(bin, 'binary').toString('base64');
    return b64.replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }
  function b64urlDecode(code) {
    let b64 = code.replace(/-/g, '+').replace(/_/g, '/');
    while (b64.length % 4) b64 += '=';
    const bin = typeof atob === 'function' ? atob(b64) : Buffer.from(b64, 'base64').toString('binary');
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  }

  /** 只留與預設不同的門派設定 */
  function schoolDiff(school) {
    const full = Z.schoolFrom({ ...Z.DEFAULT_SCHOOL, ...(school || {}) });
    const out = {};
    SCHOOL_KEYS.forEach((k) => { if (full[k] != null && full[k] !== Z.DEFAULT_SCHOOL[k]) out[k] = String(full[k]); });
    return out;
  }

  /** link：{date,time,gender,place,customPlace:{name,longitude,zone,offsetMinutes},twinOrder,school,name,year} */
  function toJson(l) {
    const o = { v: 1, d: l.date, t: l.time, g: l.gender };
    if (l.place) o.p = l.place;
    if (l.customPlace) {
      const cp = l.customPlace;
      o.pl = { n: cp.name, lon: Math.round(cp.longitude * 10000) };
      if (cp.zone) o.pl.z = cp.zone;
      if (cp.offsetMinutes != null) o.pl.o = cp.offsetMinutes;
    }
    if (l.twinOrder > 1) o.tw = l.twinOrder;
    if (l.dstOverride != null) o.dst = l.dstOverride;
    const s = l.school || {};
    if (Object.keys(s).length) { o.s = {}; SCHOOL_KEYS.forEach((k) => { if (s[k] != null) o.s[k] = s[k]; }); }
    if (l.name) o.n = l.name;
    if (l.year != null) o.y = l.year;
    return o;
  }
  const encode = (l) => b64urlEncode(JSON.stringify(toJson(l)));
  const link = (l, base) => (base || APP_BASE) + '#chart=' + encode(l);

  function fail(msg) { const e = new Error(msg); e.name = 'FormatException'; throw e; }

  function parse(text) {
    const t = String(text || '').trim();
    const m = /chart=([A-Za-z0-9_-]+)/.exec(t);
    const code = m ? m[1] : (/^[A-Za-z0-9_-]{16,}$/.test(t) ? t : null);
    if (!code) fail('找不到命盤代碼（連結裡應有 chart=…）');
    let raw;
    try { raw = JSON.parse(b64urlDecode(code)); } catch (e) { fail('命盤代碼不完整或已損壞'); }
    if (!raw || typeof raw !== 'object' || Array.isArray(raw) || raw.v !== 1) fail('無法辨認的命盤連結版本');
    const d = raw.d, tm = raw.t, g = raw.g;
    if (typeof d !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(d)) fail('命盤連結的生日格式不正確');
    const [yy, mm, dd] = d.split('-').map(Number);
    const dt = new Date(Date.UTC(yy, mm - 1, dd));
    if (dt.getUTCMonth() !== mm - 1 || dt.getUTCDate() !== dd || yy < 1600 || yy > 2600) fail('命盤連結的生日不存在或超出 1600–2600');
    if (typeof tm !== 'string' || !/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(tm)) fail('命盤連結的時間格式不正確');
    if (g !== '男' && g !== '女') fail('命盤連結的性別不正確');
    let customPlace = null;
    const pl = raw.pl;
    if (pl && typeof pl === 'object') {
      if (typeof pl.n !== 'string' || !Number.isInteger(pl.lon) || Math.abs(pl.lon) > 1800000) fail('命盤連結的出生地不正確');
      const o = Number.isInteger(pl.o) && pl.o >= -720 && pl.o <= 840 ? pl.o : null;
      customPlace = { name: pl.n, longitude: pl.lon / 10000, zone: typeof pl.z === 'string' ? pl.z : null, offsetMinutes: o };
      if (customPlace.zone == null && customPlace.offsetMinutes == null) fail('命盤連結的出生地缺少時區');
    }
    const y = raw.y;
    if (raw.tw != null && (!Number.isInteger(raw.tw) || raw.tw < 1 || raw.tw > 12)) fail('胎次需為 1–12');
    return {
      date: d, time: tm, gender: g,
      place: typeof raw.p === 'string' ? raw.p : '',
      customPlace,
      dstOverride: typeof raw.dst === 'boolean' ? raw.dst : null,
      twinOrder: Number.isInteger(raw.tw) && raw.tw >= 1 && raw.tw <= 12 ? raw.tw : 1,
      school: raw.s && typeof raw.s === 'object' ? schoolDiff(raw.s) : {},
      name: typeof raw.n === 'string' ? raw.n.trim() : '',
      year: Number.isInteger(y) && y >= 1599 && y <= 2600 ? y : null,
    };
  }

  /** 完整門派設定 */
  const fullSchool = (l) => Z.schoolFrom({ ...Z.DEFAULT_SCHOOL, ...(l.school || {}) });

  const api = { APP_BASE, SCHOOL_KEYS, encode, link, parse, toJson, schoolDiff, fullSchool };
  if (isNode) module.exports = api;
  else root.ZiweiLink = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
