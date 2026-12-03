/* 畫筆標註（同 flutter_app/lib/annotation.dart）：筆跡存在命盤紀錄 annotations = { v:1, strokes:[{k,c,w,p,t,l,f,b}], layers?:[{n,h}] }
   k 種類（pen／hl／arrow／line／rect／oval／text／fly 飛化箭頭／stamp 印章）、c 顏色 #rrggbb、w 筆寬（盤面寬度比例）、
   p 盤面比例座標 [[x,y]…]、t 文字（文字、印章符號、飛化的祿權科忌）、l 圖層序號（0 起，0 省略）、
   f 字級（盤面寬度比例，文字與印章；沒有時依筆寬換算，同舊版）、b 文字加底色。
   layers 只在不是預設單一圖層時才存：n 名稱、h 隱藏。雷射筆不存檔。
   畫法：renderOps 產生繪圖指令（App 畫布、PWA SVG、分享圖共用同一組，兩端以 app/fixtures/annotate.json 對跑）。
   瀏覽器：window.ZiweiAnnotate；node：module.exports。 */
(function (root) {
  'use strict';

  /** 工具列順序（select／erase／laser 不是筆跡種類） */
  const TOOLS = {
    pen: '筆', hl: '螢光筆', laser: '雷射筆', arrow: '箭頭', fly: '飛化', line: '直線', rect: '方框', oval: '圓圈',
    text: '文字', stamp: '印章', select: '選取', erase: '橡皮擦',
  };
  /** 會存檔的筆跡種類 */
  const KINDS = ['pen', 'hl', 'arrow', 'line', 'rect', 'oval', 'text', 'fly', 'stamp'];
  const COLORS = ['#d32f2f', '#1565c0', '#2e7d32', '#ef6c00', '#6a1b9a', '#212121'];
  const WIDTHS = [['細', 0.004], ['中', 0.007], ['粗', 0.012]];
  /** 文字與印章字級（盤面寬度比例） */
  const TEXT_SIZES = [['小', 0.025], ['中', 0.035], ['大', 0.05], ['特大', 0.07]];
  const HUA = ['祿', '權', '科', '忌'];
  /** 飛化箭頭與四化印章的顏色（同 App arrow_style.dart defaultHuaColors） */
  const HUA_COLORS = { '祿': '#107c41', '權': '#7a209e', '科': '#0078d4', '忌': '#d83b01' };
  /** 印章：# 為自動序號 */
  const STAMPS = [['#', '序號'], ['✓', '✓'], ['✗', '✗'], ['？', '？'], ['！', '！'], ['★', '★'], ['祿', '祿'], ['權', '權'], ['科', '科'], ['忌', '忌']];
  const MAX_STROKES = 400, MAX_POINTS = 2000, MAX_TEXT = 200, MAX_STAMP = 4;
  // 一張盤的總點數上限（約 300 KB），避免備份與 WebDAV 變大；筆與螢光筆收筆時先抽稀
  const MAX_TOTAL_POINTS = 20000, SIMPLIFY_EPS = 0.0008;
  const MAX_LAYERS = 6, MAX_LAYER_NAME = 10, DEFAULT_LAYER = '圖層 1';
  const LAYER_SUGGEST = ['本命', '大限', '流年', '流月', '流日', '補充'];
  /** 雷射筆：放開後停留 1.2 秒，再 0.6 秒淡出 */
  const LASER_HOLD = 1200, LASER_FADE = 600;
  /** 筆跡回放：兩筆間最長停頓、無時間戳舊筆跡預設間隔與倍速選項 */
  const REPLAY_MAX_GAP = 1500, REPLAY_DEFAULT_GAP = 200, REPLAY_SPEEDS = [0.5, 1, 2, 4];
  const r4 = (v) => Math.round(v * 10000) / 10000;
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const len = (x, y) => Math.sqrt(x * x + y * y);

  /** 一筆的格式檢查與正規化（不合格回 null） */
  function strokeOf(j) {
    if (!j || typeof j !== 'object') return null;
    const { k, c, w, p } = j;
    if (typeof k !== 'string' || !KINDS.includes(k)) return null;
    if (typeof c !== 'string' || !/^#[0-9a-fA-F]{6}$/.test(c)) return null;
    if (typeof w !== 'number' || !(w > 0) || w > 0.1) return null;
    if (!Array.isArray(p) || !p.length || p.length > MAX_POINTS) return null;
    const pts = [];
    for (const e of p) {
      if (!Array.isArray(e) || e.length !== 2 || typeof e[0] !== 'number' || typeof e[1] !== 'number') return null;
      pts.push([clamp(e[0], -0.2, 1.2), clamp(e[1], -0.2, 1.2)]);
    }
    const text = typeof j.t === 'string' ? j.t.slice(0, MAX_TEXT) : '';
    if ((k === 'text' || k === 'stamp') && !text.trim()) return null;
    if (k === 'stamp' && Array.from(text).length > MAX_STAMP) return null;
    if (k === 'fly' && (pts.length !== 2 || !HUA.includes(text))) return null;
    const o = { k, c: c.toLowerCase(), w, p: pts, t: text, l: Number.isInteger(j.l) && j.l >= 0 && j.l < MAX_LAYERS ? j.l : 0 };
    if (typeof j.f === 'number' && j.f >= 0.01 && j.f <= 0.2) o.f = j.f;
    if (j.b === true) o.b = true;
    if (Number.isInteger(j.at) && j.at >= 0 && j.at <= 86400000) o.at = j.at;
    if (Number.isInteger(j.du) && j.du >= 0 && j.du <= 60000) o.du = j.du;
    return o;
  }

  /** 從命盤紀錄讀筆跡（壞筆略過） */
  function strokesOf(record) {
    const list = record && record.annotations && record.annotations.strokes;
    if (!Array.isArray(list)) return [];
    return list.slice(0, MAX_STROKES).map(strokeOf).filter(Boolean);
  }

  const cleanName = (n, i) => {
    const s = typeof n === 'string' ? Array.from(n.trim()).slice(0, MAX_LAYER_NAME).join('').trim() : '';
    return s || ('圖層 ' + (i + 1));
  };
  /** 圖層清單（沒有就是預設單一圖層） */
  function layersOf(annotations) {
    const raw = annotations && Array.isArray(annotations.layers) ? annotations.layers.slice(0, MAX_LAYERS) : [];
    const out = raw.map((x, i) => ({ n: cleanName(x && x.n, i), h: !!(x && x.h === true) }));
    return out.length ? out : [{ n: DEFAULT_LAYER, h: false }];
  }
  const isDefaultLayers = (ls) => !ls || !ls.length || (ls.length === 1 && ls[0].n === DEFAULT_LAYER && !ls[0].h);
  /** 命盤紀錄 → { strokes, layers }（圖層序號超出的筆歸到第一層） */
  function docOf(record) {
    const layers = layersOf(record && record.annotations);
    const strokes = strokesOf(record).map((s) => (s.l < layers.length ? s : Object.assign({}, s, { l: 0 })));
    return { strokes, layers };
  }
  /** 沒有筆跡、圖層也是預設時不必存 */
  const isEmptyDoc = (strokes, layers) => !strokes.length && isDefaultLayers(layers);

  const toJson = (strokes, layers) => {
    const out = {
      v: 1,
      strokes: strokes.slice(0, MAX_STROKES).map((s) => {
        const o = { k: s.k, c: s.c, w: r4(s.w), p: s.p.map(([x, y]) => [r4(x), r4(y)]) };
        if (s.t) o.t = s.t;
        if (s.l) o.l = s.l;
        if (s.f != null) o.f = r4(s.f);
        if (s.b) o.b = true;
        if (Number.isInteger(s.at)) o.at = s.at;
        if (Number.isInteger(s.du)) o.du = s.du;
        return o;
      }),
    };
    if (!isDefaultLayers(layers)) out.layers = layers.slice(0, MAX_LAYERS).map((x) => (x.h ? { n: x.n, h: true } : { n: x.n }));
    return out;
  }

  // ------------------------------------------------------------ 筆跡回放（同 annotation.dart）
  function replayDurationMs(s) {
    if (s.k === 'text' || s.k === 'stamp') return 220;
    if (Number.isInteger(s.du)) return clamp(s.du, 120, 60000);
    return (s.k === 'pen' || s.k === 'hl') ? 450 : 350;
  }

  function nextStrokeTiming(existing, kind, downMs, upMs, prevUpMs) {
    const last = existing && existing.length ? existing[existing.length - 1] : null;
    const baseAt = last && Number.isInteger(last.at) ? last.at + (Number.isInteger(last.du) ? last.du : 0) : 0;
    const gap = prevUpMs != null
      ? clamp(downMs - prevUpMs, 0, REPLAY_MAX_GAP)
      : (last && Number.isInteger(last.at) ? REPLAY_DEFAULT_GAP : 0);
    const at = clamp(Math.round(baseAt + gap), 0, 86400000);
    const du = (kind === 'text' || kind === 'stamp') ? 0 : clamp(Math.round(upMs - downMs), 0, 60000);
    return { at, du };
  }

  function buildReplayTimeline(strokes, opts) {
    const o = opts || {};
    const visible = visibleStrokes(strokes, o.layers || [{ n: DEFAULT_LAYER, h: false }]);
    const only = o.onlyLayers ? (o.onlyLayers instanceof Set ? o.onlyLayers : new Set(o.onlyLayers)) : null;
    const useFilter = !!(only && only.size > 0);
    const animated = [], staticStrokes = [];
    visible.forEach((s) => {
      if (!useFilter || only.has(s.l || 0)) animated.push(s);
      else staticStrokes.push(s);
    });
    const items = [];
    for (let i = 0; i < animated.length; i++) {
      const s = animated[i], dur = replayDurationMs(s);
      let startMs = 0;
      if (i > 0) {
        const prevS = animated[i - 1], prevItem = items[i - 1];
        const gap = (Number.isInteger(prevS.at) && Number.isInteger(s.at))
          ? clamp(s.at - (prevS.at + (Number.isInteger(prevS.du) ? prevS.du : replayDurationMs(prevS))), 0, REPLAY_MAX_GAP)
          : REPLAY_DEFAULT_GAP;
        startMs = prevItem.endMs + gap;
      }
      items.push({ stroke: s, startMs, endMs: startMs + dur });
    }
    return { items, staticStrokes, totalMs: items.length ? items[items.length - 1].endMs : 0 };
  }

  function truncatePolyline(pts, p) {
    if (pts.length <= 1 || p >= 1) return pts;
    if (p <= 0) return [pts[0]];
    let total = 0;
    const segs = [];
    for (let i = 1; i < pts.length; i++) {
      const d = len(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]);
      segs.push(d);
      total += d;
    }
    if (total <= 1e-9) return pts;
    const target = total * p;
    let acc = 0;
    const out = [pts[0]];
    for (let i = 1; i < pts.length; i++) {
      const seg = segs[i - 1];
      if (acc + seg >= target) {
        const t = seg > 0 ? (target - acc) / seg : 0;
        const a = pts[i - 1], b = pts[i];
        out.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
        break;
      }
      out.push(pts[i]);
      acc += seg;
    }
    return out;
  }

  function replayStrokeOps(s, W, H, progress, out) {
    const p = clamp(progress, 0, 1);
    if (p <= 0) return;
    if (p >= 1) { strokeOps(s, W, H, out); return; }
    const X = (o) => o[0] * W, Y = (o) => o[1] * H;
    const sw = Math.max(1, s.w * W), hl = s.k === 'hl';
    const lw = hl ? sw * 3 : sw, alpha = hl ? 0.35 : 1;
    const a = s.p[0], b = s.p[s.p.length - 1];
    switch (s.k) {
      case 'text':
      case 'stamp': {
        const tmp = [];
        strokeOps(s, W, H, tmp);
        tmp.forEach((op) => {
          const baseA = op.alpha == null ? 1 : op.alpha;
          out.push(Object.assign({}, op, { alpha: baseA * p }));
        });
        return;
      }
      case 'fly': {
        const g = flyGeom(s, W, H);
        const cx = g.x1 + (g.x2 - g.x1) * p, cy = g.y1 + (g.y2 - g.y1) * p;
        out.push({ t: 'polyline', points: [[g.x1, g.y1], [cx, cy]], color: s.c, width: sw, alpha: 1 });
        if (p >= 0.85) {
          const ha = clamp((p - 0.85) / 0.15, 0, 1);
          const head = arrowHead(g.x1, g.y1, cx, cy, Math.max(8, sw * 4));
          if (head) out.push({ t: 'poly', points: head, color: s.c, alpha: ha });
          out.push({ t: 'circle', x: g.mx, y: g.my, r: g.r, color: s.c, alpha: ha });
          out.push({ t: 'text', x: g.mx, y: g.my, text: s.t, size: g.r * 1.3, color: '#ffffff', weight: 'bold', align: 'center', baseline: 'middle', alpha: ha });
        }
        return;
      }
      case 'line':
      case 'arrow': {
        const cur = [a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p];
        out.push({ t: 'polyline', points: [[X(a), Y(a)], [X(cur), Y(cur)]], color: s.c, width: lw, alpha });
        if (s.k === 'arrow' && p >= 0.85) {
          const ha = clamp((p - 0.85) / 0.15, 0, 1);
          const head = arrowHead(X(a), Y(a), X(cur), Y(cur), Math.max(8, sw * 4));
          if (head) out.push({ t: 'poly', points: head, color: s.c, alpha: ha });
        }
        return;
      }
      case 'rect': {
        const cur = [a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p];
        out.push({ t: 'strokeRect', x: Math.min(X(a), X(cur)), y: Math.min(Y(a), Y(cur)), w: Math.abs(X(cur) - X(a)), h: Math.abs(Y(cur) - Y(a)), color: s.c, width: lw, alpha });
        return;
      }
      case 'oval': {
        const cur = [a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p];
        out.push({ t: 'strokeOval', cx: (X(a) + X(cur)) / 2, cy: (Y(a) + Y(cur)) / 2, rx: Math.abs(X(cur) - X(a)) / 2, ry: Math.abs(Y(cur) - Y(a)) / 2, color: s.c, width: lw, alpha });
        return;
      }
      default: {
        if (s.p.length === 1) {
          out.push({ t: 'circle', x: X(a), y: Y(a), r: Math.max(0.5, (lw / 2) * p), color: s.c, alpha });
        } else {
          const pts = truncatePolyline(s.p, p);
          if (pts.length >= 2) out.push({ t: 'polyline', points: pts.map((o) => [X(o), Y(o)]), color: s.c, width: lw, alpha });
        }
      }
    }
  }

  function replayOps(strokes, W, H, atMs, opts) {
    const tl = buildReplayTimeline(strokes, opts);
    const out = [];
    tl.staticStrokes.forEach((s) => strokeOps(s, W, H, out));
    tl.items.forEach((it) => {
      if (atMs <= it.startMs) return;
      if (atMs >= it.endMs) strokeOps(it.stroke, W, H, out);
      else replayStrokeOps(it.stroke, W, H, (atMs - it.startMs) / (it.endMs - it.startMs), out);
    });
    return out;
  };

  const hiddenIn = (layers, s) => !!(layers && layers[s.l || 0] && layers[s.l || 0].h);
  /** 只留顯示中圖層的筆跡（分享圖、雙人看盤用） */
  const visibleStrokes = (strokes, layers) => strokes.filter((s) => !hiddenIn(layers, s));

  // ------------------------------------------------------------ 圖層操作（回傳新的 { strokes, layers }）
  function addLayer(doc, name) {
    if (doc.layers.length >= MAX_LAYERS) return doc;
    return { strokes: doc.strokes, layers: doc.layers.concat([{ n: cleanName(name, doc.layers.length), h: false }]) };
  }
  function renameLayer(doc, i, name) {
    if (i < 0 || i >= doc.layers.length) return doc;
    return { strokes: doc.strokes, layers: doc.layers.map((x, k) => (k === i ? { n: cleanName(name, i), h: x.h } : x)) };
  }
  function setLayerHidden(doc, i, hidden) {
    if (i < 0 || i >= doc.layers.length) return doc;
    return { strokes: doc.strokes, layers: doc.layers.map((x, k) => (k === i ? { n: x.n, h: !!hidden } : x)) };
  }
  /** 刪除圖層與該層筆跡，後面的圖層往前補；只剩一層時不刪 */
  function deleteLayer(doc, i) {
    if (doc.layers.length <= 1 || i < 0 || i >= doc.layers.length) return doc;
    const strokes = doc.strokes.filter((s) => (s.l || 0) !== i).map((s) => ((s.l || 0) > i ? Object.assign({}, s, { l: s.l - 1 }) : s));
    return { strokes, layers: doc.layers.filter((_, k) => k !== i) };
  }
  function suggestLayerName(layers) {
    const used = new Set(layers.map((x) => x.n));
    return LAYER_SUGGEST.find((n) => !used.has(n)) || ('圖層 ' + (layers.length + 1));
  }

  // ------------------------------------------------------------ 抽稀、上限
  function segDist(q, a, b) {
    const abx = b[0] - a[0], aby = b[1] - a[1];
    const len2 = abx * abx + aby * aby;
    if (!len2) return len(q[0] - a[0], q[1] - a[1]);
    const t = clamp(((q[0] - a[0]) * abx + (q[1] - a[1]) * aby) / len2, 0, 1);
    return len(q[0] - (a[0] + abx * t), q[1] - (a[1] + aby * t));
  }

  /** Douglas–Peucker 抽稀：離首尾連線不到 eps（盤面比例）的點去掉，保留首尾（同 annotation.dart simplifyPoints） */
  function simplify(p, eps) {
    const e = eps == null ? SIMPLIFY_EPS : eps;
    if (!Array.isArray(p) || p.length <= 2) return (p || []).slice();
    const keep = new Array(p.length).fill(false);
    keep[0] = keep[p.length - 1] = true;
    const stack = [[0, p.length - 1]];
    while (stack.length) {
      const [a, b] = stack.pop();
      let far = -1, dmax = 0;
      for (let i = a + 1; i < b; i++) {
        const d = segDist(p[i], p[a], p[b]);
        if (d > dmax) { dmax = d; far = i; }
      }
      if (far >= 0 && dmax > e) { keep[far] = true; stack.push([a, far], [far, b]); }
    }
    return p.filter((_, i) => keep[i]);
  }
  const totalPoints = (strokes) => strokes.reduce((n, s) => n + s.p.length, 0);
  /** 還能不能加這一筆（筆數與總點數上限） */
  const canAdd = (strokes, s) => strokes.length < MAX_STROKES && totalPoints(strokes) + s.p.length <= MAX_TOTAL_POINTS;
  /** 收筆：筆與螢光筆抽稀，其他工具原樣（沒有點被去掉時回傳同一筆） */
  function finish(s) {
    if (s.k !== 'pen' && s.k !== 'hl') return s;
    const p = simplify(s.p);
    return p.length === s.p.length ? s : Object.assign({}, s, { p });
  }

  // ------------------------------------------------------------ 幾何
  // 估字寬：中日韓與全形字 1 個字寬，其他 0.56（同 share.js）
  const charW = (ch) => {
    const c = ch.codePointAt(0);
    return c >= 0x2E80 || (c >= 0xFF00 && c <= 0xFFEF) ? 1 : 0.56;
  };
  const textEm = (t) => Array.from(t || '').reduce((n, ch) => n + charW(ch), 0);
  /** 字級（盤面寬度比例）：有 f 用 f；文字沒有 f 時依筆寬換算（舊版筆跡），印章預設 0.035 */
  const fontRatio = (s) => (s.f != null ? s.f : s.k === 'stamp' ? 0.035 : 0.035 * (s.w / 0.007));
  const isSolidStamp = (t) => /^\d{1,2}$/.test(t) || HUA.includes(t);

  /** 盤面比例座標所在的宮格（外圈 12 宮，[欄, 列]；中宮或盤外回 null） */
  function palaceCell(p) {
    if (!p) return null;
    const c = Math.floor(p[0] * 4), r = Math.floor(p[1] * 4);
    if (c < 0 || c > 3 || r < 0 || r > 3) return null;
    if (c >= 1 && c <= 2 && r >= 1 && r <= 2) return null;
    return [c, r];
  }
  const cellCenter = (cr) => [(cr[0] + 0.5) / 4, (cr[1] + 0.5) / 4];
  /** 飛化箭頭吸附到兩宮中心；起點或終點不在外圈 12 宮時回 null（同一宮＝自化） */
  function snapFly(a, b) {
    const ca = palaceCell(a), cb = palaceCell(b);
    return ca && cb ? [cellCenter(ca), cellCenter(cb)] : null;
  }

  /** 飛化箭頭的像素位置：兩宮中心連線，頭尾各內縮、往右偏一點（來回兩條不重疊）；同一宮畫成往盤外的自化箭頭 */
  function flyGeom(s, W, H) {
    const ax = s.p[0][0] * W, ay = s.p[0][1] * H, bx = s.p[1][0] * W, by = s.p[1][1] * H;
    const dx = bx - ax, dy = by - ay, d = len(dx, dy);
    let x1, y1, x2, y2;
    if (d < W * 0.002) {
      let vx = ax - W / 2, vy = ay - H / 2;
      const vl = len(vx, vy);
      if (vl < 1e-6) { vx = 0; vy = -1; } else { vx /= vl; vy /= vl; }
      x1 = ax + vx * 0.06 * W; y1 = ay + vy * 0.06 * W;
      x2 = ax + vx * 0.17 * W; y2 = ay + vy * 0.17 * W;
    } else {
      const ux = dx / d, uy = dy / d, nx = -uy, ny = ux, off = 0.012 * W, tr = Math.min(0.07 * W, d * 0.3);
      x1 = ax + ux * tr + nx * off; y1 = ay + uy * tr + ny * off;
      x2 = bx - ux * tr + nx * off; y2 = by - uy * tr + ny * off;
    }
    return { x1, y1, x2, y2, mx: (x1 + x2) / 2, my: (y1 + y2) / 2, r: Math.max(7, 0.02 * W) };
  }

  function arrowHead(x1, y1, x2, y2, hs) {
    const dx = x2 - x1, dy = y2 - y1, d = len(dx, dy);
    if (d <= 1) return null;
    const ux = dx / d, uy = dy / d, nx = -uy, ny = ux;
    return [[x2, y2], [x2 - ux * hs + nx * hs * 0.5, y2 - uy * hs + ny * hs * 0.5], [x2 - ux * hs - nx * hs * 0.5, y2 - uy * hs - ny * hs * 0.5]];
  }

  /** 雷射筆透明度（放開後經過 ms 毫秒） */
  const laserAlpha = (ms) => (ms <= LASER_HOLD ? 1 : ms >= LASER_HOLD + LASER_FADE ? 0 : 1 - (ms - LASER_HOLD) / LASER_FADE);

  /** 序號印章的下一個號碼（同一圖層最大號 + 1，最多 99） */
  function nextStampNumber(strokes, layer) {
    let n = 0;
    strokes.forEach((s) => { if (s.k === 'stamp' && (s.l || 0) === layer && /^\d{1,2}$/.test(s.t)) n = Math.max(n, +s.t); });
    return String(Math.min(99, n + 1));
  }

  /** 平移一筆（盤面比例），座標夾在 -0.2–1.2；飛化箭頭吸附在宮位上，不移動 */
  function translate(s, dx, dy) {
    if (s.k === 'fly') return s;
    return Object.assign({}, s, { p: s.p.map(([x, y]) => [clamp(x + dx, -0.2, 1.2), clamp(y + dy, -0.2, 1.2)]) });
  }

  /** 橡皮擦與選取：點 p（盤面比例）最上層碰到的筆；aspect＝高／寬；layers 給了就略過隱藏圖層（同 annotation.dart hitStroke） */
  function hitStroke(strokes, p, aspect, tolerance, layers) {
    const tolBase = tolerance == null ? 0.02 : tolerance;
    const sc = (o) => [o[0], o[1] * aspect];
    const q = sc(p);
    for (let i = strokes.length - 1; i >= 0; i--) {
      const s = strokes[i];
      if (hiddenIn(layers, s)) continue;
      const pts = s.p.map(sc);
      const tol = tolBase + s.w * (s.k === 'hl' ? 1.5 : 0.5);
      const a = pts[0], b = pts[pts.length - 1];
      let d;
      if (s.k === 'rect') {
        const l = Math.min(a[0], b[0]), r = Math.max(a[0], b[0]), t = Math.min(a[1], b[1]), bt = Math.max(a[1], b[1]);
        d = Math.min(segDist(q, [l, t], [r, t]), segDist(q, [r, t], [r, bt]), segDist(q, [r, bt], [l, bt]), segDist(q, [l, bt], [l, t]));
      } else if (s.k === 'oval') {
        const cx = (a[0] + b[0]) / 2, cy = (a[1] + b[1]) / 2;
        const rx = Math.max(Math.abs(b[0] - a[0]) / 2, 1e-6), ry = Math.max(Math.abs(b[1] - a[1]) / 2, 1e-6);
        const k = Math.sqrt(((q[0] - cx) * (q[0] - cx)) / (rx * rx) + ((q[1] - cy) * (q[1] - cy)) / (ry * ry));
        d = Math.abs(k - 1) * Math.min(rx, ry);
      } else if (s.k === 'text') {
        const size = fontRatio(s);
        const inside = q[0] >= a[0] - tolBase && q[0] <= a[0] + size * textEm(s.t) + tolBase &&
          q[1] >= a[1] - tolBase && q[1] <= a[1] + size * 1.3 + tolBase;
        d = inside ? 0 : Infinity;
      } else if (s.k === 'stamp') {
        d = len(q[0] - a[0], q[1] - a[1]) <= fontRatio(s) * 0.62 + tolBase ? 0 : Infinity;
      } else if (s.k === 'fly') {
        // 換算成「寬＝1、高＝aspect」的空間，和畫出來的位置相同
        const g = flyGeom(s, 1, aspect);
        d = Math.min(segDist(q, [g.x1, g.y1], [g.x2, g.y2]), Math.max(0, len(q[0] - g.mx, q[1] - g.my) - 0.02));
      } else if (pts.length === 1) {
        d = len(q[0] - a[0], q[1] - a[1]);
      } else {
        d = Infinity;
        for (let k = 1; k < pts.length; k++) d = Math.min(d, segDist(q, pts[k - 1], pts[k]));
      }
      if (d <= tol) return i;
    }
    return null;
  }

  // ------------------------------------------------------------ 繪圖指令
  // { t:'polyline', points, color, width, alpha }、{ t:'poly', points, color, alpha }（實心）、{ t:'circle', x, y, r, color, alpha }（實心）、
  // { t:'ring', x, y, r, color, width, alpha }、{ t:'strokeRect', x, y, w, h, color, width, alpha }、{ t:'strokeOval', cx, cy, rx, ry, color, width, alpha }、
  // { t:'rect', x, y, w, h, color, alpha }（實心底色）、{ t:'text', x, y, text, size, color, weight, align, baseline }、{ t:'dash', x, y, w, h, color }（選取框）
  function strokeOps(s, W, H, out) {
    const X = (o) => o[0] * W, Y = (o) => o[1] * H;
    const sw = Math.max(1, s.w * W), hl = s.k === 'hl';
    const lw = hl ? sw * 3 : sw, alpha = hl ? 0.35 : 1;
    const a = s.p[0], b = s.p[s.p.length - 1];
    switch (s.k) {
      case 'text': {
        const size = Math.max(9, fontRatio(s) * W);
        if (s.b) out.push({ t: 'rect', x: X(a) - size * 0.15, y: Y(a) - size * 0.05, w: size * textEm(s.t) + size * 0.3, h: size * 1.4, color: '#ffffff', alpha: 0.82 });
        out.push({ t: 'text', x: X(a), y: Y(a), text: s.t, size, color: s.c, weight: 'bold', align: 'left', baseline: 'top' });
        return;
      }
      case 'stamp': {
        const size = Math.max(9, fontRatio(s) * W), r = size * 0.62, solid = isSolidStamp(s.t);
        if (solid) out.push({ t: 'circle', x: X(a), y: Y(a), r, color: s.c, alpha: 1 });
        else {
          out.push({ t: 'circle', x: X(a), y: Y(a), r, color: '#ffffff', alpha: 0.88 });
          out.push({ t: 'ring', x: X(a), y: Y(a), r, color: s.c, width: Math.max(1.2, r * 0.12), alpha: 1 });
        }
        out.push({ t: 'text', x: X(a), y: Y(a), text: s.t, size: Array.from(s.t).length > 1 ? r * 1.0 : r * 1.25, color: solid ? '#ffffff' : s.c, weight: 'bold', align: 'center', baseline: 'middle' });
        return;
      }
      case 'fly': {
        const g = flyGeom(s, W, H);
        out.push({ t: 'polyline', points: [[g.x1, g.y1], [g.x2, g.y2]], color: s.c, width: sw, alpha: 1 });
        const head = arrowHead(g.x1, g.y1, g.x2, g.y2, Math.max(8, sw * 4));
        if (head) out.push({ t: 'poly', points: head, color: s.c, alpha: 1 });
        out.push({ t: 'circle', x: g.mx, y: g.my, r: g.r, color: s.c, alpha: 1 });
        out.push({ t: 'text', x: g.mx, y: g.my, text: s.t, size: g.r * 1.3, color: '#ffffff', weight: 'bold', align: 'center', baseline: 'middle' });
        return;
      }
      case 'rect':
        out.push({ t: 'strokeRect', x: Math.min(X(a), X(b)), y: Math.min(Y(a), Y(b)), w: Math.abs(X(b) - X(a)), h: Math.abs(Y(b) - Y(a)), color: s.c, width: lw, alpha });
        return;
      case 'oval':
        out.push({ t: 'strokeOval', cx: (X(a) + X(b)) / 2, cy: (Y(a) + Y(b)) / 2, rx: Math.abs(X(b) - X(a)) / 2, ry: Math.abs(Y(b) - Y(a)) / 2, color: s.c, width: lw, alpha });
        return;
      case 'line':
      case 'arrow': {
        out.push({ t: 'polyline', points: [[X(a), Y(a)], [X(b), Y(b)]], color: s.c, width: lw, alpha });
        if (s.k === 'arrow') {
          const head = arrowHead(X(a), Y(a), X(b), Y(b), Math.max(8, sw * 4));
          if (head) out.push({ t: 'poly', points: head, color: s.c, alpha: 1 });
        }
        return;
      }
      default:
        if (s.p.length === 1) out.push({ t: 'circle', x: X(a), y: Y(a), r: lw / 2, color: s.c, alpha });
        else out.push({ t: 'polyline', points: s.p.map((o) => [X(o), Y(o)]), color: s.c, width: lw, alpha });
    }
  }

  /** 雷射筆：外圈淡光＋實線，整組依 la 淡出 */
  function laserOps(list, W, H, la, out) {
    if (!(la > 0)) return;
    list.forEach((s) => {
      const sw = Math.max(1, s.w * W), X = (o) => o[0] * W, Y = (o) => o[1] * H;
      if (s.p.length === 1) {
        out.push({ t: 'circle', x: X(s.p[0]), y: Y(s.p[0]), r: sw * 1.75, color: s.c, alpha: 0.28 * la });
        out.push({ t: 'circle', x: X(s.p[0]), y: Y(s.p[0]), r: sw * 0.6, color: s.c, alpha: la });
        return;
      }
      const pts = s.p.map((o) => [X(o), Y(o)]);
      out.push({ t: 'polyline', points: pts, color: s.c, width: sw * 3.5, alpha: 0.28 * la });
      out.push({ t: 'polyline', points: pts, color: s.c, width: sw * 1.2, alpha: la });
    });
  }

  /** 一組繪圖指令的外框（像素） */
  function opsBounds(ops) {
    let l = Infinity, t = Infinity, r = -Infinity, b = -Infinity;
    const add = (x, y) => { l = Math.min(l, x); t = Math.min(t, y); r = Math.max(r, x); b = Math.max(b, y); };
    ops.forEach((o) => {
      if (o.points) o.points.forEach(([x, y]) => add(x, y));
      else if (o.t === 'circle' || o.t === 'ring') { add(o.x - o.r, o.y - o.r); add(o.x + o.r, o.y + o.r); }
      else if (o.t === 'strokeOval') { add(o.cx - o.rx, o.cy - o.ry); add(o.cx + o.rx, o.cy + o.ry); }
      else if (o.t === 'rect' || o.t === 'strokeRect') { add(o.x, o.y); add(o.x + o.w, o.y + o.h); }
      else if (o.t === 'text') {
        const w = o.size * textEm(o.text);
        const x0 = o.align === 'center' ? o.x - w / 2 : o.x, y0 = o.baseline === 'middle' ? o.y - o.size * 0.65 : o.y;
        add(x0, y0); add(x0 + w, y0 + o.size * 1.3);
      }
    });
    return l === Infinity ? null : { x: l, y: t, w: r - l, h: b - t };
  }

  /**
   * 整張盤的繪圖指令（W、H 為盤面十二宮區域的像素大小）
   * opts：layers（隱藏的圖層不畫）、preview（正在畫的一筆；雷射筆照雷射畫）、laser（雷射筆跡）、laserAlpha、selected（選取的筆序號，畫虛線框）
   */
  function renderOps(strokes, W, H, opts) {
    const o = opts || {}, out = [];
    strokes.forEach((s) => { if (!hiddenIn(o.layers, s)) strokeOps(s, W, H, out); });
    if (o.preview && o.preview.k !== 'laser') strokeOps(o.preview, W, H, out);
    const laser = (o.laser || []).concat(o.preview && o.preview.k === 'laser' ? [o.preview] : []);
    if (laser.length) laserOps(laser, W, H, o.laserAlpha == null ? 1 : o.laserAlpha, out);
    const sel = o.selected != null ? strokes[o.selected] : null;
    if (sel && !hiddenIn(o.layers, sel)) {
      const tmp = [];
      strokeOps(sel, W, H, tmp);
      const bx = opsBounds(tmp);
      if (bx) out.push({ t: 'dash', x: bx.x - 4, y: bx.y - 4, w: bx.w + 8, h: bx.h + 8, color: '#f5b400' });
    }
    return out;
  }

  // ------------------------------------------------------------ 筆跡回放（同 annotation.dart）
  function replayDurationMs(s) {
    if (s.k === 'text' || s.k === 'stamp') return 220;
    if (Number.isInteger(s.du)) return clamp(s.du, 120, 60000);
    return (s.k === 'pen' || s.k === 'hl') ? 450 : 350;
  }

  function nextStrokeTiming(existing, kind, downMs, upMs, prevUpMs) {
    const last = existing && existing.length ? existing[existing.length - 1] : null;
    const baseAt = last && Number.isInteger(last.at) ? last.at + (Number.isInteger(last.du) ? last.du : 0) : 0;
    const gap = prevUpMs != null
      ? clamp(downMs - prevUpMs, 0, REPLAY_MAX_GAP)
      : (last && Number.isInteger(last.at) ? REPLAY_DEFAULT_GAP : 0);
    const at = clamp(Math.round(baseAt + gap), 0, 86400000);
    const du = (kind === 'text' || kind === 'stamp') ? 0 : clamp(Math.round(upMs - downMs), 0, 60000);
    return { at, du };
  }

  function buildReplayTimeline(strokes, opts) {
    const o = opts || {};
    const visible = visibleStrokes(strokes, o.layers || [{ n: DEFAULT_LAYER, h: false }]);
    const only = o.onlyLayers ? (o.onlyLayers instanceof Set ? o.onlyLayers : new Set(o.onlyLayers)) : null;
    const useFilter = !!(only && only.size > 0);
    const animated = [], staticStrokes = [];
    visible.forEach((s) => {
      if (!useFilter || only.has(s.l || 0)) animated.push(s);
      else staticStrokes.push(s);
    });
    const items = [];
    for (let i = 0; i < animated.length; i++) {
      const s = animated[i], dur = replayDurationMs(s);
      let startMs = 0;
      if (i > 0) {
        const prevS = animated[i - 1], prevItem = items[i - 1];
        const gap = (Number.isInteger(prevS.at) && Number.isInteger(s.at))
          ? clamp(s.at - (prevS.at + (Number.isInteger(prevS.du) ? prevS.du : replayDurationMs(prevS))), 0, REPLAY_MAX_GAP)
          : REPLAY_DEFAULT_GAP;
        startMs = prevItem.endMs + gap;
      }
      items.push({ stroke: s, startMs, endMs: startMs + dur });
    }
    return { items, staticStrokes, totalMs: items.length ? items[items.length - 1].endMs : 0 };
  }

  function truncatePolyline(pts, p) {
    if (pts.length <= 1 || p >= 1) return pts;
    if (p <= 0) return [pts[0]];
    let total = 0;
    const segs = [];
    for (let i = 1; i < pts.length; i++) {
      const d = len(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]);
      segs.push(d);
      total += d;
    }
    if (total <= 1e-9) return pts;
    const target = total * p;
    let acc = 0;
    const out = [pts[0]];
    for (let i = 1; i < pts.length; i++) {
      const seg = segs[i - 1];
      if (acc + seg >= target) {
        const t = seg > 0 ? (target - acc) / seg : 0;
        const a = pts[i - 1], b = pts[i];
        out.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
        break;
      }
      out.push(pts[i]);
      acc += seg;
    }
    return out;
  }

  function replayStrokeOps(s, W, H, progress, out) {
    const p = clamp(progress, 0, 1);
    if (p <= 0) return;
    if (p >= 1) { strokeOps(s, W, H, out); return; }
    const X = (o) => o[0] * W, Y = (o) => o[1] * H;
    const sw = Math.max(1, s.w * W), hl = s.k === 'hl';
    const lw = hl ? sw * 3 : sw, alpha = hl ? 0.35 : 1;
    const a = s.p[0], b = s.p[s.p.length - 1];
    switch (s.k) {
      case 'text':
      case 'stamp': {
        const tmp = [];
        strokeOps(s, W, H, tmp);
        tmp.forEach((op) => {
          const baseA = op.alpha == null ? 1 : op.alpha;
          out.push(Object.assign({}, op, { alpha: baseA * p }));
        });
        return;
      }
      case 'fly': {
        const g = flyGeom(s, W, H);
        const cx = g.x1 + (g.x2 - g.x1) * p, cy = g.y1 + (g.y2 - g.y1) * p;
        out.push({ t: 'polyline', points: [[g.x1, g.y1], [cx, cy]], color: s.c, width: sw, alpha: 1 });
        if (p >= 0.85) {
          const ha = clamp((p - 0.85) / 0.15, 0, 1);
          const head = arrowHead(g.x1, g.y1, cx, cy, Math.max(8, sw * 4));
          if (head) out.push({ t: 'poly', points: head, color: s.c, alpha: ha });
          out.push({ t: 'circle', x: g.mx, y: g.my, r: g.r, color: s.c, alpha: ha });
          out.push({ t: 'text', x: g.mx, y: g.my, text: s.t, size: g.r * 1.3, color: '#ffffff', weight: 'bold', align: 'center', baseline: 'middle', alpha: ha });
        }
        return;
      }
      case 'line':
      case 'arrow': {
        const cur = [a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p];
        out.push({ t: 'polyline', points: [[X(a), Y(a)], [X(cur), Y(cur)]], color: s.c, width: lw, alpha });
        if (s.k === 'arrow' && p >= 0.85) {
          const ha = clamp((p - 0.85) / 0.15, 0, 1);
          const head = arrowHead(X(a), Y(a), X(cur), Y(cur), Math.max(8, sw * 4));
          if (head) out.push({ t: 'poly', points: head, color: s.c, alpha: ha });
        }
        return;
      }
      case 'rect': {
        const cur = [a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p];
        out.push({ t: 'strokeRect', x: Math.min(X(a), X(cur)), y: Math.min(Y(a), Y(cur)), w: Math.abs(X(cur) - X(a)), h: Math.abs(Y(cur) - Y(a)), color: s.c, width: lw, alpha });
        return;
      }
      case 'oval': {
        const cur = [a[0] + (b[0] - a[0]) * p, a[1] + (b[1] - a[1]) * p];
        out.push({ t: 'strokeOval', cx: (X(a) + X(cur)) / 2, cy: (Y(a) + Y(cur)) / 2, rx: Math.abs(X(cur) - X(a)) / 2, ry: Math.abs(Y(cur) - Y(a)) / 2, color: s.c, width: lw, alpha });
        return;
      }
      default: {
        if (s.p.length === 1) {
          out.push({ t: 'circle', x: X(a), y: Y(a), r: Math.max(0.5, (lw / 2) * p), color: s.c, alpha });
        } else {
          const pts = truncatePolyline(s.p, p);
          if (pts.length >= 2) out.push({ t: 'polyline', points: pts.map((o) => [X(o), Y(o)]), color: s.c, width: lw, alpha });
        }
      }
    }
  }

  function replayOps(strokes, W, H, atMs, opts) {
    const tl = buildReplayTimeline(strokes, opts);
    const out = [];
    tl.staticStrokes.forEach((s) => strokeOps(s, W, H, out));
    tl.items.forEach((it) => {
      if (atMs <= it.startMs) return;
      if (atMs >= it.endMs) strokeOps(it.stroke, W, H, out);
      else replayStrokeOps(it.stroke, W, H, (atMs - it.startMs) / (it.endMs - it.startMs), out);
    });
    return out;
  }

  const esc = (s) => String(s).replace(/[&<>"]/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[ch]));

  /** 繪圖指令 → SVG */
  function opsToSvg(ops, w, h) {
    const f = (n) => n.toFixed(1);
    const op = (a, attr) => (a != null && a < 1 ? ' ' + attr + '="' + (Math.round(a * 1000) / 1000) + '"' : '');
    const body = ops.map((o) => {
      switch (o.t) {
        case 'polyline':
          return '<polyline points="' + o.points.map(([x, y]) => f(x) + ',' + f(y)).join(' ') + '" stroke="' + o.color + '" stroke-width="' + f(o.width) +
            '" fill="none" stroke-linecap="round" stroke-linejoin="round"' + op(o.alpha, 'stroke-opacity') + '/>';
        case 'poly':
          return '<path d="M' + o.points.map(([x, y]) => f(x) + ' ' + f(y)).join('L') + 'Z" fill="' + o.color + '"' + op(o.alpha, 'fill-opacity') + '/>';
        case 'circle':
          return '<circle cx="' + f(o.x) + '" cy="' + f(o.y) + '" r="' + f(o.r) + '" fill="' + o.color + '"' + op(o.alpha, 'fill-opacity') + '/>';
        case 'ring':
          return '<circle cx="' + f(o.x) + '" cy="' + f(o.y) + '" r="' + f(o.r) + '" fill="none" stroke="' + o.color + '" stroke-width="' + f(o.width) + '"' + op(o.alpha, 'stroke-opacity') + '/>';
        case 'strokeRect':
          return '<rect x="' + f(o.x) + '" y="' + f(o.y) + '" width="' + f(o.w) + '" height="' + f(o.h) + '" stroke="' + o.color + '" stroke-width="' + f(o.width) +
            '" fill="none" stroke-linejoin="round"' + op(o.alpha, 'stroke-opacity') + '/>';
        case 'strokeOval':
          return '<ellipse cx="' + f(o.cx) + '" cy="' + f(o.cy) + '" rx="' + f(o.rx) + '" ry="' + f(o.ry) + '" stroke="' + o.color + '" stroke-width="' + f(o.width) +
            '" fill="none"' + op(o.alpha, 'stroke-opacity') + '/>';
        case 'rect':
          return '<rect x="' + f(o.x) + '" y="' + f(o.y) + '" width="' + f(o.w) + '" height="' + f(o.h) + '" rx="3" fill="' + o.color + '"' + op(o.alpha, 'fill-opacity') + '/>';
        case 'text':
          return '<text x="' + f(o.x) + '" y="' + f(o.y) + '" fill="' + o.color + '" font-size="' + f(o.size) + '" font-weight="700"' +
            (o.align === 'center' ? ' text-anchor="middle"' : '') + ' dominant-baseline="' + (o.baseline === 'middle' ? 'central' : 'hanging') + '"' +
            op(o.alpha, 'fill-opacity') + '>' + esc(o.text) + '</text>';
        case 'dash':
          return '<rect x="' + f(o.x) + '" y="' + f(o.y) + '" width="' + f(o.w) + '" height="' + f(o.h) + '" fill="none" stroke="' + o.color + '" stroke-width="1.5" stroke-dasharray="5 4"/>';
        default:
          return '';
      }
    }).join('');
    return '<svg xmlns="http://www.w3.org/2000/svg" width="' + f(w) + '" height="' + f(h) + '" style="overflow:visible">' + body + '</svg>';
  }

  /** 筆跡 → SVG（w、h 為盤面十二宮區域的像素大小；opts 同 renderOps） */
  function toSvg(strokes, w, h, preview, opts) {
    return opsToSvg(renderOps(strokes, w, h, Object.assign({}, opts || {}, { preview })), w, h);
  }

  const api = {
    TOOLS, KINDS, COLORS, WIDTHS, TEXT_SIZES, HUA, HUA_COLORS, STAMPS, MAX_STROKES, MAX_POINTS, MAX_TEXT, MAX_STAMP, MAX_TOTAL_POINTS, SIMPLIFY_EPS,
    MAX_LAYERS, MAX_LAYER_NAME, DEFAULT_LAYER, LAYER_SUGGEST, LASER_HOLD, LASER_FADE,
    REPLAY_MAX_GAP, REPLAY_DEFAULT_GAP, REPLAY_SPEEDS,
    simplify, totalPoints, canAdd, finish, strokeOf, strokesOf, layersOf, docOf, isDefaultLayers, isEmptyDoc, toJson, visibleStrokes,
    addLayer, renameLayer, setLayerHidden, deleteLayer, suggestLayerName,
    textEm, fontRatio, palaceCell, cellCenter, snapFly, flyGeom, laserAlpha, nextStampNumber, translate, hitStroke,
    renderOps, opsBounds, opsToSvg, toSvg,
    replayDurationMs, nextStrokeTiming, buildReplayTimeline, replayStrokeOps, replayOps,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiAnnotate = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
