/* 離線城市表（cities.json，約 2,000 個）：搜尋、出生地鍵、出生當日 UTC 時差。
 * 與 Flutter 版 lib/cities.dart 逐條對應（app/fixtures/cities.json 對跑）。
 * 命盤紀錄的 place 存 `city:英文名,國家代碼,經度×100`，App 與 PWA 共用。 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;

  const LATIN = {
    'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a',
    'ç': 'c', 'ć': 'c', 'č': 'c', 'ď': 'd', 'đ': 'd',
    'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e',
    'ğ': 'g', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ı': 'i', 'İ': 'i',
    'ł': 'l', 'ñ': 'n', 'ń': 'n', 'ň': 'n',
    'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o',
    'ř': 'r', 'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', 'ß': 'ss', 'ť': 't', 'ț': 't', 'ţ': 't',
    'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u',
    'ý': 'y', 'ÿ': 'y', 'ź': 'z', 'ż': 'z', 'ž': 'z',
    'ạ': 'a', 'ả': 'a', 'ấ': 'a', 'ầ': 'a', 'ậ': 'a', 'ắ': 'a', 'ằ': 'a', 'ặ': 'a',
    'ẹ': 'e', 'ế': 'e', 'ề': 'e', 'ệ': 'e', 'ị': 'i', 'ọ': 'o', 'ố': 'o', 'ồ': 'o', 'ộ': 'o',
    'ơ': 'o', 'ớ': 'o', 'ờ': 'o', 'ợ': 'o', 'ụ': 'u', 'ư': 'u', 'ứ': 'u', 'ừ': 'u', 'ự': 'u',
    'ḩ': 'h', 'ḑ': 'd', 'ẕ': 'z', 'ḏ': 'd', 'ḥ': 'h', 'ṭ': 't', 'ṣ': 's', 'ẓ': 'z',
  };
  const DROP = /[\s\-'’‘`·.()（）̀-ͯ]/g;

  function cityKey(s) {
    let out = '';
    for (const ch of String(s).toLowerCase()) out += LATIN[ch] || ch;
    return out.replace(DROP, '');
  }

  let table = null;   // { cities: [{name,en,country,lon100,zone,cc,key,label}], byKey }

  function load(data) {
    const cities = data.cities.map((r) => {
      const c = { name: r[0], en: r[1], country: r[2], lon100: r[3], zone: data.zones[r[4]], cc: r[5] };
      c.longitude = c.lon100 / 100;
      c.key = 'city:' + c.en + ',' + c.cc + ',' + c.lon100;
      c.label = c.cc === 'TW' ? c.name : c.name + '（' + c.country + '）';
      return c;
    });
    const byKey = {};
    cities.forEach((c) => { byKey[c.key] = c; });
    table = { cities, byKey };
    return table;
  }
  const ready = () => !!table;
  const byKey = (k) => (table && table.byKey[k]) || null;

  function search(query, opts) {
    const o = opts || {};
    const limit = o.limit || 30;
    const exclude = o.exclude || new Set();
    if (!table) return [];
    const parts = String(query || '').split(/[,，、/]/).map(cityKey).filter(Boolean);
    if (!parts.length) return [];
    const hits = [];
    table.cities.forEach((c, i) => {
      if (c.cc === 'TW' && exclude.has(c.name)) return;
      const names = [cityKey(c.name), cityKey(c.en)];
      const keys = names.concat([cityKey(c.country), c.cc.toLowerCase()]);
      if (!parts.every((q) => keys.some((k) => k.includes(q)))) return;
      const q0 = parts[0];
      const rank = names.includes(q0) ? 0 : names.some((k) => k.startsWith(q0)) ? 1 : 2;
      hits.push([rank * 2 + (c.cc === 'TW' ? 0 : 1), i, c]);
    });
    hits.sort((a, b) => (a[0] !== b[0] ? a[0] - b[0] : a[1] - b[1]));
    return hits.slice(0, limit).map((h) => h[2]);
  }

  function match(name, longitude) {
    if (!table) return null;
    return table.cities.find((c) => Math.abs(c.longitude - longitude) <= 0.01 && (c.label === name || c.name === name || c.en === name)) || null;
  }

  /** 命盤連結的自訂地點 → 出生地鍵（找得到城市才有） */
  function placeKeyFor(cp) {
    if (!cp) return '';
    const c = match(cp.name, cp.longitude);
    return c ? c.key : '';
  }
  /** 出生地鍵 → 命盤連結的自訂地點 */
  function linkPlaceOf(key) {
    const c = byKey(key);
    return c ? { name: c.label, longitude: c.longitude, zone: c.zone, offsetMinutes: null } : null;
  }

  /** 某個 UTC 時刻在 zone 的 UTC 時差（分鐘），用瀏覽器內建的時區資料（含歷史日光節約） */
  function offsetAt(zone, utcMs) {
    const f = new Intl.DateTimeFormat('en-US', {
      timeZone: zone, hourCycle: 'h23', year: 'numeric', month: 'numeric', day: 'numeric',
      hour: 'numeric', minute: 'numeric', second: 'numeric',
    });
    const p = {};
    f.formatToParts(new Date(utcMs)).forEach((x) => { p[x.type] = x.value; });
    const asUtc = Date.UTC(+p.year, +p.month - 1, +p.day, +p.hour % 24, +p.minute, +p.second);
    return Math.round((asUtc - Math.floor(utcMs / 1000) * 1000) / 60000);
  }
  /** 當地鐘錶時間（y-m-d h:mi）在 zone 的 UTC 時差（分鐘） */
  function zoneOffset(zone, c) {
    const local = Date.UTC(c.y, c.m - 1, c.d, c.h, c.mi);
    let off = offsetAt(zone, local);
    for (let k = 0; k < 3; k++) {
      const next = offsetAt(zone, local - off * 60000);
      if (next === off) break;
      off = next;
    }
    return off;
  }

  /** 載入 cities.json（瀏覽器第一次用到才抓，service worker 快取後可離線） */
  function fetchTable() {
    if (table) return Promise.resolve(table);
    if (typeof fetch !== 'function') return Promise.reject(new Error('no fetch'));
    return fetch('cities.json').then((r) => r.json()).then(load);
  }

  const api = { cityKey, load, ready, byKey, search, match, placeKeyFor, linkPlaceOf, offsetAt, zoneOffset, fetchTable };
  if (isNode) module.exports = api;
  else root.ZiweiCities = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
