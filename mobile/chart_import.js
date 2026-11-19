(function (root) {
  'use strict';
  const O = root.ZiweiOrganizer || require('./organizer.js');
  const P = root.ZiweiPersonal || require('./personal_data.js');
  const B = root.ZiweiBackup || require('./backup.js');
  const R = root.ZiweiResearch || require('./research.js');
  const X = root.ZiweiXlsx || (typeof require === 'function' ? require('./xlsx_reader.js') : null);
  const template = '姓名,出生日期,出生時間,性別,出生地,UTC時差,經度,時辰不詳,分類,標籤,備註\r\n' +
    '範例,1990-07-12,08:30,女,台北,,,,家人,範例|待查,此列可刪除\r\n';
  const fieldLabels = {
    name: '姓名', date: '出生日期 *', time: '出生時間', gender: '性別 *',
    place: '出生地', offset: 'UTC時差', longitude: '經度', unknown: '時辰不詳',
    category: '分類', tags: '標籤', notes: '備註', relationship: '關係',
  };
  const fields = {
    name: ['姓名','名字','name'], date: ['出生日期','生日','出生年月日','date','birthdate'],
    time: ['出生時間','時間','time','birthtime'], gender: ['性別','gender','sex'],
    place: ['出生地','城市','place','city'], offset: ['utc時差','時差','utcoffset','offset'],
    longitude: ['經度','longitude'], unknown: ['時辰不詳','未知時辰','hourunknown'],
    category: ['分類','category'], tags: ['標籤','tags'], notes: ['備註','筆記','notes'], relationship: ['關係','relationship'],
  };

  function parse(input) {
    if (input.length > 1000000) throw new Error('CSV 超過 100 萬字元');
    const text = input.replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');
    const rows = [];
    let cells = [], field = '', line = 1, rowLine = 1, quoted = false, closed = false;
    function finishField() {
      cells.push(field);
      field = '';
      closed = false;
    }
    function finishRow() {
      finishField();
      if (cells.some(c => c.trim())) rows.push({ line: rowLine, cells });
      if (rows.length > 1001) throw new Error('每次最多匯入 1000 筆');
      cells = [];
    }
    for (let i = 0; i < text.length; i++) {
      const c = text[i];
      if (quoted) {
        if (c === '"') {
          if (text[i + 1] === '"') { field += '"'; i++; }
          else { quoted = false; closed = true; }
        } else {
          field += c;
          if (c === '\n') line++;
        }
      } else if (c === ',') finishField();
      else if (c === '\n') { finishRow(); rowLine = ++line; }
      else if (c === '"' && !field && !closed) quoted = true;
      else if (closed || c === '"') throw new Error('第 ' + line + ' 行的引號格式不正確');
      else field += c;
    }
    if (quoted) throw new Error('第 ' + rowLine + ' 行的引號未結束');
    finishRow();
    return rows;
  }

  const name = value => String(value ?? '').trim().toLowerCase().replace(/\s+/g, ' ');
  const birthKey = r => P.canonical([r.date, r.hourUnknown ? '' : r.time, r.gender, r.place || '', r.twinOrder || 1]);
  const importKey = r => P.canonical([name(r.name), birthKey(r)]);
  function autoMapColumns(header, throwOnDuplicate = true) {
    const index = {};
    header.forEach((label, i) => {
      const key = Object.keys(fields).find(k => fields[k].includes(name(label).replace(/[\s_-]+/g, '')));
      if (!key) return;
      if (Object.hasOwn(index, key)) {
        if (throwOnDuplicate) throw new Error('欄名重複：' + label);
        return;
      }
      index[key] = i;
    });
    return index;
  }

  function preview(input, records, resolvePlace) {
    const rows = parse(input);
    if (rows.length < 2) throw new Error('CSV 需要欄名及至少一筆資料');
    return previewRows(rows, records, resolvePlace, { strictWidth: true });
  }

  function previewRows(rows, records, resolvePlace, opts) {
    const o = opts || {};
    if (!rows || rows.length < 2) throw new Error('表格需要欄名及至少一筆資料');
    const header = rows[0].cells;
    const index = o.columnMap ? { ...o.columnMap } : autoMapColumns(header);
    if (!Object.hasOwn(index, 'date') || !Object.hasOwn(index, 'gender')) throw new Error('至少需要「出生日期」與「性別」欄');
    const seen = new Set(records.map(importKey));
    const date1904 = !!o.date1904, strictWidth = !!o.strictWidth;
    return rows.slice(1).map(({ line, cells }) => {
      const value = key => (index[key] != null && index[key] < cells.length ? String(cells[index[key]] ?? '') : '').trim();
      try {
        if (strictWidth && cells.length > header.length) throw new Error('欄位數超過標題列');
        let rawDate = value('date'), rawTime = value('time');
        if (X && /^\d+(?:\.\d+)?$/.test(rawDate)) {
          const serial = Number(rawDate);
          if (serial >= 1 && serial < 300000) {
            if (Math.abs(serial - Math.floor(serial)) > 1e-6) {
              const parts = X.formatExcelDateTime(serial, date1904).split(' ');
              rawDate = parts[0];
              if (!rawTime && parts[1]) rawTime = parts[1];
            } else {
              rawDate = X.formatExcelDate(serial, date1904);
            }
          }
        } else {
          const dtm = /^(\d{4})[-/](\d{1,2})[-/](\d{1,2})[ T]([01]?\d|2[0-3]):([0-5]\d)(?::\d{2})?$/.exec(rawDate);
          if (dtm) {
            rawDate = dtm[1] + '-' + dtm[2] + '-' + dtm[3];
            if (!rawTime) rawTime = dtm[4].padStart(2, '0') + ':' + dtm[5];
          }
        }
        const day = /^(\d{4})[-/](\d{1,2})[-/](\d{1,2})$/.exec(rawDate);
        const date = day ? [day[1], day[2].padStart(2,'0'), day[3].padStart(2,'0')].join('-') : '';
        if (!O.dateOK(date)) throw new Error('出生日期須為有效公曆 YYYY-MM-DD');
        const yes = ['1','true','yes','是','不詳','未知'], no = ['0','false','no','否'];
        const flag = name(value('unknown'));
        if (X && /^(?:0?\.\d+|0)$/.test(rawTime)) {
          const ts = Number(rawTime);
          if (ts >= 0 && ts < 1) rawTime = X.formatExcelTime(ts);
        } else {
          const hms = /^([01]?\d|2[0-3]):([0-5]\d):[0-5]\d$/.exec(rawTime);
          if (hms) rawTime = hms[1].padStart(2, '0') + ':' + hms[2];
        }
        if (flag && ![...yes,...no].includes(flag)) throw new Error('時辰不詳欄請填「是」或「否」');
        const unknown = yes.includes(flag) || (!rawTime && !no.includes(flag));
        const parsedTime = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec(rawTime);
        if (!parsedTime && (rawTime || !unknown)) throw new Error('出生時間須為 24 小時制 HH:mm');
        const time = parsedTime ? parsedTime[1].padStart(2,'0') + ':' + parsedTime[2] : '12:00';
        const gender = new Map([['男','男'],['男性','男'],['m','男'],['male','男'],['女','女'],['女性','女'],['f','女'],['female','女']]).get(name(value('gender')));
        if (!gender) throw new Error('性別須為男或女');
        const place = value('place'), offset = value('offset'), longitude = value('longitude');
        let addedPlace = null, resolved = { id: '', name: '' };
        if (offset || longitude) {
          const match = /^(?:UTC)?([+-])(\d{1,2})(?::(\d{2}))?$/i.exec(offset);
          if (!match || !/^[+-]?\d{1,3}(?:\.\d{1,6})?$/.test(longitude)) throw new Error('固定時區需同時填 UTC 時差與經度');
          const h = +match[2], m = +(match[3] || 0), lon = +longitude;
          const minutes = (match[1] === '-' ? -1 : 1) * (h * 60 + m);
          if (m >= 60 || minutes < -720 || minutes > 840 || lon < -180 || lon > 180) throw new Error('UTC 時差或經度超出範圍');
          resolved = { id: 'csv-place:' + minutes + ':' + Math.round(lon * 1000000), name: place || offset.replace(/^(?:UTC)?/i,'UTC') + '・' + longitude + '°' };
          addedPlace = { ...resolved, longitude: lon, offsetMinutes: minutes };
        } else if (place) {
          resolved = resolvePlace(place);
          if (!resolved) throw new Error('出生地找不到或不唯一，可改填固定 UTC 時差與經度');
        }
        const tags = [...new Set(value('tags').split(/[|、;；]/).map(t => t.trim()).filter(Boolean))];
        const record = B.checkRecord({
          name: value('name'), date, time, gender, place: resolved.id, placeName: resolved.name,
          ...(unknown ? { hourUnknown: true } : {}), category: value('category'), tags,
          notes: value('notes'), relationship: value('relationship'),
        });
        if (Object.values(record).some(v => typeof v === 'string' && v.length > 20000)) throw new Error('備註文字過長');
        const key = importKey(record);
        if (seen.has(key)) throw new Error('相同命盤已存在或在本次名單重複');
        seen.add(key);
        return { line, record, place: addedPlace };
      } catch (err) { return { line, error: err.message }; }
    });
  }

  function apply(data, entries, school) {
    const seen = new Set(data.records.map(importKey)), records = [...data.records], places = new Map((data.places || []).map(p => [p.id,p]));
    for (const { record, place } of entries) {
      if (!record) continue;
      const key = importKey(record);
      if (seen.has(key)) throw new Error('命盤庫已有相同資料，請重新預覽');
      seen.add(key);
      if (place && !places.has(place.id)) places.set(place.id, place);
      const id = typeof root.crypto?.randomUUID === 'function' ? root.crypto.randomUUID() : Date.now() + '-' + Math.random().toString(36).slice(2);
      records.push({ ...record, id: 'csv-' + id, savedAt: new Date().toISOString(), school });
    }
    if (records.length > 10000 || places.size > 10000) throw new Error('命盤庫或出生地超過 10000 筆上限');
    return { ...data, records, places: [...places.values()] };
  }

  function duplicates(records) {
    const byName = new Map(), byBirth = new Map();
    function add(map, key, row) { map.set(key, [...(map.get(key) || []), row]); }
    for (const row of records) {
      if (name(row.name)) add(byName, P.canonical([name(row.name), row.date]), row);
      if (!row.hourUnknown) add(byBirth, birthKey(row), row);
    }
    const seen = new Set();
    return [...byName.values(), ...byBirth.values()].filter(group => {
      if (group.length < 2) return false;
      const key = P.canonical(group.map(P.identity));
      if (seen.has(key)) return false;
      seen.add(key);
      return true;
    });
  }

  function mergeDuplicate(data, keepPreview, otherPreview) {
    const keepId = P.identity(keepPreview), otherId = P.identity(otherPreview);
    const keep = data.records.find(r => P.identity(r) === keepId), other = data.records.find(r => P.identity(r) === otherId);
    if (keepId === otherId || !keep || !other || P.canonical(keep) !== P.canonical(keepPreview) ||
        P.canonical(other) !== P.canonical(otherPreview)) throw new Error('命盤已變更，請重新比較');
    const owners = R.owners(other, data.records);
    const combine = (a,b) => [...new Set([String(a ?? '').trim(), String(b ?? '').trim()])].filter(Boolean).join('\n\n');
    const a = keep.palaceNotes || {}, b = other.palaceNotes || {};
    const merged = B.checkRecord({ ...keep,
      ...Object.fromEntries(['name','category','relationship'].filter(k => !String(keep[k] ?? '').trim() && other[k] != null).map(k => [k,other[k]])),
      notes: combine(keep.notes, other.notes), centerNote: combine(keep.centerNote, other.centerNote),
      palaceNotes: Object.fromEntries([...new Set([...Object.keys(a),...Object.keys(b)])].map(k => [k, combine(a[k],b[k])])),
      tags: [...new Set([...(keep.tags || []),...(other.tags || [])])],
    });
    if (merged.notes.length > 20000 || merged.centerNote.length > 20000) throw new Error('合併後的備註過長');
    const next = { ...data, records: data.records.filter(r => P.identity(r) !== otherId)
      .map(r => P.identity(r) === keepId ? merged : r) };
    for (const k of ['events','snapshots','assessments','divinations']) {
      next[k] = (data[k] || []).map(r => owners.has(r.profile) ? { ...r, profile: keepId } : r);
    }
    const captured = O.capture(data, next);
    captured.recovery.find(r => r.id === 'records/' + otherId).mergedInto = keepId;
    return O.normalize(captured);
  }

  const api = { template, fields, fieldLabels, autoMapColumns, preview, previewRows, apply, duplicates, mergeDuplicate };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiChartImport = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
