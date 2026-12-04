/**
 * 講解錄音與同步時間軸（PWA & Node；同 flutter_app/lib/lesson_recording.dart）。
 * 1. 時間軸模型與確定性狀態重現 evaluateAt(session, atMs)
 * 2. 純 JS Store-mode ZIP 封裝 buildZipArchive(entries)
 * 3. 瀏覽器 MediaRecorder / HTMLAudioElement 包裝（createRecorder, createPlayer）
 * 瀏覽器：window.ZiweiLessonRecording；node：module.exports。
 */
(function (root) {
  'use strict';
  const MAX_RECORDING_MS = 3600000;
  const LASER_HOLD_MS = 1200;
  const LASER_FADE_MS = 600;
  const MAX_LAYERS = 6;
  const EVENT_TYPES = new Set([
    'stroke_start',
    'stroke_end',
    'erase',
    'undo',
    'layer_toggle',
    'palace_select',
    'period_change',
    'lesson_step',
    'laser',
  ]);

  const clampMs = (v) => Math.max(0, Math.min(MAX_RECORDING_MS, Math.round(Number(v) || 0)));
  const rInt = (v, lo, hi) => (typeof v === 'number' && Number.isFinite(v) && Math.round(v) >= lo && Math.round(v) <= hi ? Math.round(v) : null);

  function cloneStroke(s) {
    if (!s || typeof s !== 'object') return null;
    if (typeof s.k !== 'string' || typeof s.c !== 'string' || typeof s.w !== 'number' || !Array.isArray(s.p)) return null;
    return {
      ...s,
      p: s.p.map((pt) => [Number(pt[0]) || 0, Number(pt[1]) || 0]),
    };
  }

  function eventOf(raw) {
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
    if (typeof raw.t !== 'number' || !EVENT_TYPES.has(raw.type)) return null;
    const payload = {};
    if (raw.payload && typeof raw.payload === 'object' && !Array.isArray(raw.payload)) {
      Object.assign(payload, raw.payload);
    }
    for (const [k, v] of Object.entries(raw)) {
      if (k !== 't' && k !== 'type' && k !== 'payload') payload[k] = v;
    }
    return { t: clampMs(raw.t), type: raw.type, payload };
  }

  function initialStateOf(raw) {
    const r = raw && typeof raw === 'object' && !Array.isArray(raw) ? raw : {};
    const month = rInt(r.month, 1, 12);
    const hiddenLayers = Array.isArray(r.hiddenLayers)
      ? [...new Set(r.hiddenLayers.filter((v) => typeof v === 'number' && Math.round(v) >= 0 && Math.round(v) < MAX_LAYERS).map((v) => Math.round(v)))].sort((a, b) => a - b)
      : [];
    const strokes = Array.isArray(r.strokes) ? r.strokes.map(cloneStroke).filter(Boolean) : [];
    return {
      palace: rInt(r.palace, 0, 11),
      year: rInt(r.year, 1600, 2600),
      month,
      monthLeap: month != null && r.monthLeap === true,
      reveal: rInt(r.reveal, 0, 4),
      lessonStep: rInt(r.lessonStep, 0, 59),
      hiddenLayers,
      strokes,
    };
  }

  function sessionOf(raw) {
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
    const id = typeof raw.id === 'string' ? raw.id.trim() : '';
    const recordId = typeof raw.recordId === 'string' ? raw.recordId.trim() : '';
    if (!id || !recordId) return null;
    const events = Array.isArray(raw.events) ? raw.events.map(eventOf).filter(Boolean).sort((a, b) => a.t - b.t) : [];
    return {
      v: typeof raw.v === 'number' ? Math.round(raw.v) : 1,
      id,
      recordId,
      title: typeof raw.title === 'string' && raw.title.trim() ? raw.title.trim() : '講解錄音',
      createdAt: typeof raw.createdAt === 'string' ? raw.createdAt : '',
      durationMs: clampMs(raw.durationMs),
      audioFile: typeof raw.audioFile === 'string' ? raw.audioFile : '',
      mimeType: typeof raw.mimeType === 'string' ? raw.mimeType : 'audio/webm',
      initialState: initialStateOf(raw.initialState),
      events,
    };
  }

  function partialStroke(s, p) {
    if (p >= 1) return s;
    const t = Math.max(0, Math.min(1, p));
    if ((s.k === 'pen' || s.k === 'hl') && s.p.length >= 2) {
      let total = 0;
      const segs = [];
      for (let i = 1; i < s.p.length; i++) {
        const dx = s.p[i][0] - s.p[i - 1][0];
        const dy = s.p[i][1] - s.p[i - 1][1];
        const d = Math.hypot(dx, dy);
        segs.push(d);
        total += d;
      }
      if (total <= 0) return s;
      const target = total * t;
      const out = [[s.p[0][0], s.p[0][1]]];
      let acc = 0;
      for (let i = 0; i < segs.length; i++) {
        const d = segs[i];
        if (acc + d <= target) {
          out.push([s.p[i + 1][0], s.p[i + 1][1]]);
          acc += d;
        } else {
          const r = d > 0 ? (target - acc) / d : 0;
          out.push([s.p[i][0] + (s.p[i + 1][0] - s.p[i][0]) * r, s.p[i][1] + (s.p[i + 1][1] - s.p[i][1]) * r]);
          break;
        }
      }
      if (out.length < 2) out.push([out[0][0], out[0][1]]);
      return { ...s, p: out };
    }
    if ((s.k === 'line' || s.k === 'arrow' || s.k === 'fly' || s.k === 'rect' || s.k === 'oval') && s.p.length >= 2) {
      const a = s.p[0], b = s.p[s.p.length - 1];
      return { ...s, p: [[a[0], a[1]], [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]] };
    }
    return s;
  }

  /** 依時間軸重算指定時間點 atMs 的盤面與筆跡狀態（確定性純函式） */
  function evaluateAt(rawSession, atMs) {
    const s = sessionOf(rawSession) || {
      initialState: initialStateOf({}),
      events: [],
    };
    const t = clampMs(atMs);
    const init = s.initialState;
    let palace = init.palace;
    let year = init.year;
    let month = init.month;
    let monthLeap = init.monthLeap;
    let reveal = init.reveal;
    let lessonStep = init.lessonStep;
    const hidden = new Set(init.hiddenLayers);
    let strokes = init.strokes.map(cloneStroke);
    const history = [];
    const activeStarts = new Map();
    let activeLaser = null;
    let laserAt = null;

    const pushUndo = () => {
      history.push(strokes.slice());
      if (history.length > 60) history.shift();
    };

    for (const ev of s.events) {
      if (ev.t > t) break;
      const p = ev.payload;
      if (ev.type === 'palace_select') {
        palace = rInt(p.palace, 0, 11);
      } else if (ev.type === 'period_change') {
        year = rInt(p.year, 1600, 2600);
        month = year != null ? rInt(p.month, 1, 12) : null;
        monthLeap = month != null && p.monthLeap === true;
      } else if (ev.type === 'lesson_step') {
        lessonStep = rInt(p.step, 0, 59);
        if ('palace' in p) palace = rInt(p.palace, 0, 11);
        if ('year' in p) year = rInt(p.year, 1600, 2600);
        if ('month' in p) {
          month = year != null ? rInt(p.month, 1, 12) : null;
          monthLeap = month != null && p.monthLeap === true;
        }
        if ('reveal' in p) reveal = rInt(p.reveal, 0, 4);
        if (Array.isArray(p.hidden)) {
          hidden.clear();
          p.hidden.forEach((x) => {
            if (typeof x === 'number' && Math.round(x) >= 0 && Math.round(x) < MAX_LAYERS) hidden.add(Math.round(x));
          });
        }
      } else if (ev.type === 'layer_toggle') {
        const l = rInt(p.layer, 0, MAX_LAYERS - 1);
        if (l != null) {
          if (p.hidden === true) hidden.add(l);
          else hidden.delete(l);
        }
      } else if (ev.type === 'stroke_start') {
        const sid = String(p.strokeId || '');
        activeStarts.set(sid, { tMs: ev.t, preview: cloneStroke(p.stroke) });
      } else if (ev.type === 'stroke_end') {
        const sid = String(p.strokeId || '');
        activeStarts.delete(sid);
        const st = cloneStroke(p.stroke);
        if (st) {
          pushUndo();
          strokes = strokes.concat([st]);
        }
      } else if (ev.type === 'erase') {
        pushUndo();
        if (typeof p.index === 'number' && Math.round(p.index) >= 0 && Math.round(p.index) < strokes.length) {
          strokes = strokes.slice();
          strokes.splice(Math.round(p.index), 1);
        } else if (strokes.length) {
          strokes = strokes.slice(0, -1);
        }
      } else if (ev.type === 'undo') {
        if (history.length) strokes = history.pop();
        else if (strokes.length) strokes = strokes.slice(0, -1);
      } else if (ev.type === 'laser') {
        const st = cloneStroke(p.stroke);
        if (st) {
          activeLaser = st;
          laserAt = ev.t;
        }
      }
    }

    if (activeStarts.size) {
      const matchingEnds = new Map();
      for (const ev of s.events) {
        if (ev.t <= t) continue;
        if (ev.type === 'stroke_end') {
          const sid = String(ev.payload.strokeId || '');
          if (activeStarts.has(sid) && !matchingEnds.has(sid)) {
            const st = cloneStroke(ev.payload.stroke);
            if (st) matchingEnds.set(sid, { tMs: ev.t, stroke: st });
          }
        }
      }
      for (const [sid, startInfo] of activeStarts.entries()) {
        const endInfo = matchingEnds.get(sid);
        if (endInfo) {
          const span = Math.max(1, endInfo.tMs - startInfo.tMs);
          const p = Math.max(0.05, Math.min(1, (t - startInfo.tMs) / span));
          strokes = strokes.concat([partialStroke(endInfo.stroke, p)]);
        } else if (startInfo.preview) {
          strokes = strokes.concat([startInfo.preview]);
        }
      }
    }

    let laser = null;
    let laserAlpha = 0;
    if (activeLaser && laserAt != null) {
      const elapsed = t - laserAt;
      if (elapsed >= 0 && elapsed < LASER_HOLD_MS + LASER_FADE_MS) {
        laser = activeLaser;
        laserAlpha = elapsed < LASER_HOLD_MS ? 1 : Math.max(0, 1 - (elapsed - LASER_HOLD_MS) / LASER_FADE_MS);
      }
    }

    return {
      atMs: t,
      palace,
      year,
      month,
      monthLeap,
      reveal,
      lessonStep,
      hiddenLayers: [...hidden].sort((a, b) => a - b),
      strokes,
      laser,
      laserAlpha,
    };
  }

  const CRC_TABLE = (() => {
    const t = new Uint32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
      t[n] = c >>> 0;
    }
    return t;
  })();

  function crc32(bytes) {
    let c = 0xffffffff;
    for (let i = 0; i < bytes.length; i++) c = CRC_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
  }

  /** 純 JS Store-mode ZIP 封裝器：entries 為 { [name]: Uint8Array } */
  function buildZipArchive(entries) {
    const enc = new TextEncoder();
    const localParts = [];
    const centralParts = [];
    let offset = 0;
    let count = 0;

    const u16 = (v) => [v & 0xff, (v >> 8) & 0xff];
    const u32 = (v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >>> 24) & 0xff];

    for (const [rawName, rawData] of Object.entries(entries || {})) {
      const cleanName = String(rawName).replace(/\\/g, '/').replace(/^\/+/, '');
      if (!cleanName || cleanName.includes('..')) continue;
      const nameBytes = enc.encode(cleanName);
      const data = rawData instanceof Uint8Array ? rawData : new Uint8Array(rawData);
      const crc = crc32(data);

      const lh = new Uint8Array(30 + nameBytes.length);
      lh.set([...u32(0x04034b50), ...u16(20), ...u16(0x0800), ...u16(0), ...u16(0), ...u16(0x5421),
        ...u32(crc), ...u32(data.length), ...u32(data.length), ...u16(nameBytes.length), ...u16(0)], 0);
      lh.set(nameBytes, 30);
      localParts.push(lh, data);

      const ch = new Uint8Array(46 + nameBytes.length);
      ch.set([...u32(0x02014b50), ...u16(20), ...u16(20), ...u16(0x0800), ...u16(0), ...u16(0), ...u16(0x5421),
        ...u32(crc), ...u32(data.length), ...u32(data.length), ...u16(nameBytes.length), ...u16(0), ...u16(0),
        ...u16(0), ...u16(0), ...u32(0), ...u32(offset)], 0);
      ch.set(nameBytes, 46);
      centralParts.push(ch);

      offset += lh.length + data.length;
      count++;
    }

    const cdSize = centralParts.reduce((n, b) => n + b.length, 0);
    const eocd = new Uint8Array(22);
    eocd.set([...u32(0x06054b50), ...u16(0), ...u16(0), ...u16(count), ...u16(count), ...u32(cdSize), ...u32(offset), ...u16(0)], 0);

    const total = offset + cdSize + 22;
    const out = new Uint8Array(total);
    let pos = 0;
    for (const part of [...localParts, ...centralParts, eocd]) {
      out.set(part, pos);
      pos += part.length;
    }
    return out;
  }

  /** 瀏覽器 MediaRecorder 包裝（單段上限 60 分鐘） */
  async function createRecorder(onMaxDuration) {
    if (!root.navigator || !root.navigator.mediaDevices || !root.navigator.mediaDevices.getUserMedia || !root.MediaRecorder) {
      throw new Error('此瀏覽器不支援麥克風錄音');
    }
    const stream = await root.navigator.mediaDevices.getUserMedia({ audio: true });
    const mimeCandidates = ['audio/mp4', 'audio/webm;codecs=opus', 'audio/webm'];
    const mime = mimeCandidates.find((m) => root.MediaRecorder.isTypeSupported && root.MediaRecorder.isTypeSupported(m)) || '';
    const rec = mime ? new root.MediaRecorder(stream, { mimeType: mime }) : new root.MediaRecorder(stream);
    const chunks = [];
    const startedAt = Date.now();
    rec.ondataavailable = (e) => { if (e && e.data && e.data.size > 0) chunks.push(e.data); };
    const timer = setTimeout(() => {
      if (rec.state !== 'inactive') {
        rec.stop();
        if (onMaxDuration) onMaxDuration();
      }
    }, MAX_RECORDING_MS);
    rec.start(500);

    return {
      mimeType: rec.mimeType || mime || 'audio/webm',
      stop() {
        clearTimeout(timer);
        return new Promise((resolve) => {
          const finish = () => {
            stream.getTracks().forEach((tr) => tr.stop());
            const type = rec.mimeType || mime || 'audio/webm';
            const blob = new root.Blob(chunks, { type });
            resolve({ blob, mimeType: type, durationMs: clampMs(Date.now() - startedAt) });
          };
          if (rec.state === 'inactive') {
            finish();
          } else {
            rec.onstop = finish;
            rec.stop();
          }
        });
      },
      cancel() {
        clearTimeout(timer);
        if (rec.state !== 'inactive') rec.stop();
        stream.getTracks().forEach((tr) => tr.stop());
      },
    };
  }

  /** 瀏覽器 HTMLAudioElement 包裝 */
  function createPlayer(blobOrUrl) {
    const AudioCtor = root.Audio;
    if (!AudioCtor) return null;
    const isBlob = typeof root.Blob !== 'undefined' && blobOrUrl instanceof root.Blob;
    const url = isBlob ? root.URL.createObjectURL(blobOrUrl) : String(blobOrUrl || '');
    const audio = new AudioCtor(url);
    return {
      play() { return audio.play(); },
      pause() { audio.pause(); },
      seek(ms) { audio.currentTime = Math.max(0, (Number(ms) || 0) / 1000); },
      positionMs() { return Math.round((audio.currentTime || 0) * 1000); },
      durationMs() { return Number.isFinite(audio.duration) ? Math.round(audio.duration * 1000) : 0; },
      playing() { return !audio.paused && !audio.ended; },
      onEnded(fn) { audio.onended = fn; },
      dispose() {
        audio.pause();
        if (isBlob && url) root.URL.revokeObjectURL(url);
      },
    };
  }

  const api = {
    MAX_RECORDING_MS,
    EVENT_TYPES,
    eventOf,
    initialStateOf,
    sessionOf,
    evaluateAt,
    buildZipArchive,
    createRecorder,
    createPlayer,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiLessonRecording = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
