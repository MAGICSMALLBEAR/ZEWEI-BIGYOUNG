/* 畫筆標註（同 flutter_app/lib/annotation.dart）：筆跡存在命盤紀錄 annotations = { v:1, strokes:[{k,c,w,p,t}] }
   k 工具（pen／hl／arrow／line／rect／oval／text）、c 顏色 #rrggbb、w 筆寬（盤面寬度比例）、p 盤面比例座標 [[x,y]…]、t 文字。
   瀏覽器：window.ZiweiAnnotate；node：module.exports。 */
(function (root) {
  'use strict';

  const TOOLS = { pen: '筆', hl: '螢光筆', arrow: '箭頭', line: '直線', rect: '方框', oval: '圓圈', text: '文字', erase: '橡皮擦' };
  const COLORS = ['#d32f2f', '#1565c0', '#2e7d32', '#ef6c00', '#6a1b9a', '#212121'];
  const WIDTHS = [['細', 0.004], ['中', 0.007], ['粗', 0.012]];
  const MAX_STROKES = 400, MAX_POINTS = 2000, MAX_TEXT = 200;
  // 一張盤的總點數上限（約 300 KB），避免備份與 WebDAV 變大；筆與螢光筆收筆時先抽稀
  const MAX_TOTAL_POINTS = 20000, SIMPLIFY_EPS = 0.0008;
  const r4 = (v) => Math.round(v * 10000) / 10000;
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

  /** 一筆的格式檢查與正規化（不合格回 null） */
  function strokeOf(j) {
    if (!j || typeof j !== 'object') return null;
    const { k, c, w, p } = j;
    if (typeof k !== 'string' || !TOOLS[k] || k === 'erase') return null;
    if (typeof c !== 'string' || !/^#[0-9a-fA-F]{6}$/.test(c)) return null;
    if (typeof w !== 'number' || !(w > 0) || w > 0.1) return null;
    if (!Array.isArray(p) || !p.length || p.length > MAX_POINTS) return null;
    const pts = [];
    for (const e of p) {
      if (!Array.isArray(e) || e.length !== 2 || typeof e[0] !== 'number' || typeof e[1] !== 'number') return null;
      pts.push([clamp(e[0], -0.2, 1.2), clamp(e[1], -0.2, 1.2)]);
    }
    const text = typeof j.t === 'string' ? j.t.slice(0, MAX_TEXT) : '';
    if (k === 'text' && !text.trim()) return null;
    return { k, c: c.toLowerCase(), w, p: pts, t: text };
  }

  /** 從命盤紀錄讀筆跡（壞筆略過） */
  function strokesOf(record) {
    const list = record && record.annotations && record.annotations.strokes;
    if (!Array.isArray(list)) return [];
    return list.slice(0, MAX_STROKES).map(strokeOf).filter(Boolean);
  }

  const toJson = (strokes) => ({
    v: 1,
    strokes: strokes.slice(0, MAX_STROKES).map((s) => {
      const o = { k: s.k, c: s.c, w: r4(s.w), p: s.p.map(([x, y]) => [r4(x), r4(y)]) };
      if (s.t) o.t = s.t;
      return o;
    }),
  });

  function segDist(q, a, b) {
    const abx = b[0] - a[0], aby = b[1] - a[1];
    const len2 = abx * abx + aby * aby;
    if (!len2) return Math.hypot(q[0] - a[0], q[1] - a[1]);
    const t = clamp(((q[0] - a[0]) * abx + (q[1] - a[1]) * aby) / len2, 0, 1);
    return Math.hypot(q[0] - (a[0] + abx * t), q[1] - (a[1] + aby * t));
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

  /** 橡皮擦：點 p（盤面比例）最上層碰到的筆；aspect＝高／寬（同 annotation.dart hitStroke） */
  function hitStroke(strokes, p, aspect, tolerance) {
    const tolBase = tolerance == null ? 0.02 : tolerance;
    const sc = (o) => [o[0], o[1] * aspect];
    const q = sc(p);
    for (let i = strokes.length - 1; i >= 0; i--) {
      const s = strokes[i];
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
        const k = Math.sqrt(((q[0] - cx) ** 2) / (rx * rx) + ((q[1] - cy) ** 2) / (ry * ry));
        d = Math.abs(k - 1) * Math.min(rx, ry);
      } else if (s.k === 'text') {
        const size = 0.035 * (s.w / 0.007);
        const inside = q[0] >= a[0] - tolBase && q[0] <= a[0] + size * s.t.length + tolBase &&
          q[1] >= a[1] - tolBase && q[1] <= a[1] + size * 1.3 + tolBase;
        d = inside ? 0 : Infinity;
      } else if (pts.length === 1) {
        d = Math.hypot(q[0] - a[0], q[1] - a[1]);
      } else {
        d = Infinity;
        for (let k = 1; k < pts.length; k++) d = Math.min(d, segDist(q, pts[k - 1], pts[k]));
      }
      if (d <= tol) return i;
    }
    return null;
  }

  const esc = (s) => String(s).replace(/[&<>"]/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[ch]));

  /** 筆跡 → SVG（w、h 為盤面十二宮區域的像素大小） */
  function toSvg(strokes, w, h, preview) {
    const f = (n) => n.toFixed(1);
    const X = (o) => o[0] * w, Y = (o) => o[1] * h;
    const body = strokes.concat(preview ? [preview] : []).map((s) => {
      const sw = Math.max(1, s.w * w), hl = s.k === 'hl';
      const common = ' stroke="' + s.c + '" stroke-width="' + f(hl ? sw * 3 : sw) + '" fill="none" stroke-linecap="round" stroke-linejoin="round"' +
        (hl ? ' stroke-opacity="0.35"' : '');
      const a = s.p[0], b = s.p[s.p.length - 1];
      switch (s.k) {
        case 'text':
          return '<text x="' + f(X(a)) + '" y="' + f(Y(a)) + '" fill="' + s.c + '" font-size="' + f(Math.max(9, 0.035 * w * (s.w / 0.007))) +
            '" font-weight="600" dominant-baseline="hanging">' + esc(s.t) + '</text>';
        case 'rect':
          return '<rect x="' + f(Math.min(X(a), X(b))) + '" y="' + f(Math.min(Y(a), Y(b))) + '" width="' + f(Math.abs(X(b) - X(a))) +
            '" height="' + f(Math.abs(Y(b) - Y(a))) + '"' + common + '/>';
        case 'oval':
          return '<ellipse cx="' + f((X(a) + X(b)) / 2) + '" cy="' + f((Y(a) + Y(b)) / 2) + '" rx="' + f(Math.abs(X(b) - X(a)) / 2) +
            '" ry="' + f(Math.abs(Y(b) - Y(a)) / 2) + '"' + common + '/>';
        case 'line':
        case 'arrow': {
          let out = '<line x1="' + f(X(a)) + '" y1="' + f(Y(a)) + '" x2="' + f(X(b)) + '" y2="' + f(Y(b)) + '"' + common + '/>';
          const dx = X(b) - X(a), dy = Y(b) - Y(a), d = Math.hypot(dx, dy);
          if (s.k === 'arrow' && d > 1) {
            const ux = dx / d, uy = dy / d, nx = -uy, ny = ux, hs = Math.max(8, sw * 4);
            out += '<path d="M' + f(X(b)) + ' ' + f(Y(b)) + 'L' + f(X(b) - ux * hs + nx * hs * 0.5) + ' ' + f(Y(b) - uy * hs + ny * hs * 0.5) +
              'L' + f(X(b) - ux * hs - nx * hs * 0.5) + ' ' + f(Y(b) - uy * hs - ny * hs * 0.5) + 'Z" fill="' + s.c + '"/>';
          }
          return out;
        }
        default:
          if (s.p.length === 1) return '<circle cx="' + f(X(a)) + '" cy="' + f(Y(a)) + '" r="' + f((hl ? sw * 3 : sw) / 2) + '" fill="' + s.c + '"' + (hl ? ' fill-opacity="0.35"' : '') + '/>';
          return '<polyline points="' + s.p.map((o) => f(X(o)) + ',' + f(Y(o))).join(' ') + '"' + common + '/>';
      }
    }).join('');
    return '<svg xmlns="http://www.w3.org/2000/svg" width="' + f(w) + '" height="' + f(h) + '" style="overflow:visible">' + body + '</svg>';
  }

  const api = { TOOLS, COLORS, WIDTHS, MAX_STROKES, MAX_POINTS, MAX_TEXT, MAX_TOTAL_POINTS, SIMPLIFY_EPS, simplify, totalPoints, canAdd, finish, strokeOf, strokesOf, toJson, hitStroke, toSvg };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiAnnotate = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
