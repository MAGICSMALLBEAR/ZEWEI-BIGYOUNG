/* 宮干飛出的連線版面（對應 flutter_app/lib/flying_painter.dart、arrow_style.dart drawArrowHead）
   只算幾何，輸出圖形清單；app.js 再轉成 SVG。宮格位置用實際量到的矩形（PWA 每列高度會變）。
   瀏覽器：window.ZiweiFlying；node：module.exports。 */
(function (root) {
  'use strict';

  const ORDER = ['祿', '權', '科', '忌'];
  const SOURCE_COLOR = 'rgba(255,87,34,0.85)';

  const bezier = (a, c, b, t) => ({
    x: (1 - t) * (1 - t) * a.x + 2 * (1 - t) * t * c.x + t * t * b.x,
    y: (1 - t) * (1 - t) * a.y + 2 * (1 - t) * t * c.y + t * t * b.y,
  });
  const overlaps = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
  const inflate = (r, d) => ({ x: r.x - d, y: r.y - d, w: r.w + 2 * d, h: r.h + 2 * d });

  /** 在候選點中找第一個不與已放標籤重疊、也不出畫布的位置（同 FlyingLinesPainter.place） */
  function place(candidates, box, taken, size) {
    const at = (c) => {
      const r = { x: c.x - box.w / 2, y: c.y - box.h / 2, w: box.w, h: box.h };
      const dx = r.x < 1 ? 1 - r.x : (r.x + r.w > size.w - 1 ? size.w - 1 - (r.x + r.w) : 0);
      const dy = r.y < 1 ? 1 - r.y : (r.y + r.h > size.h - 1 ? size.h - 1 - (r.y + r.h) : 0);
      return { x: r.x + dx, y: r.y + dy, w: r.w, h: r.h };
    };
    const hit = (r) => taken.some((t) => overlaps(inflate(t, 2), r));
    for (const c of candidates) { const r = at(c); if (!hit(r)) return r; }
    const first = at(candidates[0]);
    for (let k = 1; k < 40; k++) {
      for (const sign of [1, -1]) {
        const r = at({ x: first.x + first.w / 2, y: first.y + first.h / 2 + sign * k * (box.h * 0.5 + 2) });
        if (!hit(r)) return r;
      }
    }
    return first;
  }

  /** 箭頭頭部（同 drawArrowHead） */
  function arrowHead(p, angle, color, style) {
    const s = 7 + style.width;
    const pt = (r, a) => (p.x - r * Math.cos(a)).toFixed(1) + ' ' + (p.y - r * Math.sin(a)).toFixed(1);
    switch (style.head) {
      case 'dot':
        return { t: 'circle', cx: p.x - Math.cos(angle) * s * 0.35, cy: p.y - Math.sin(angle) * s * 0.35, r: s * 0.38, color };
      case 'open':
        return { t: 'stroke', d: 'M' + pt(s, angle - 0.5) + ' L' + p.x.toFixed(1) + ' ' + p.y.toFixed(1) + ' L' + pt(s, angle + 0.5),
          color, width: Math.max(1.4, style.width) };
      case 'triangle':
        return { t: 'fill', d: 'M' + p.x.toFixed(1) + ' ' + p.y.toFixed(1) + ' L' + pt(s, angle - 0.42) + ' L' + pt(s, angle + 0.42) + ' Z', color };
      default:
        return { t: 'fill', d: 'M' + p.x.toFixed(1) + ' ' + p.y.toFixed(1) + ' L' + pt(s, angle - 0.5) + ' L' + pt(s * 0.6, angle) +
          ' L' + pt(s, angle + 0.5) + ' Z', color };
    }
  }

  /**
   * @param flyingFrom ZiweiTools.flyingFrom
   * @param rects      地支索引 → {x,y,w,h}（覆蓋層座標）
   * @param gridPos    地支索引 → [col,row]（0–3）
   * @param size       覆蓋層 {w,h}
   * @param style      prefs.arrowStyleOf 的結果；color(hua) 由 colorOf 給
   * @param measure    (文字, 字級) → 寬度
   */
  function layout(opts) {
    const { chart, source, rects, gridPos, size, style, colorOf, flyingFrom } = opts;
    const measure = opts.measure || ((text, font) => text.length * font);
    const shapes = [];
    if (!(source >= 0 && source < 12)) return shapes;
    const cw = Math.min(...Object.values(rects).map((r) => r.w));
    const ch = Math.min(...Object.values(rects).map((r) => r.h));
    const anchor = (i) => {
      const [col, row] = gridPos[i], r = rects[i];
      const inset = Math.min(r.w, r.h) * 0.12;
      return {
        x: col === 0 ? r.x + r.w - inset : col === 3 ? r.x + inset : r.x + r.w / 2,
        y: row === 0 ? r.y + r.h - inset : row === 3 ? r.y + inset : r.y + r.h / 2,
      };
    };
    const marks = flyingFrom(chart, source);
    const pS = anchor(source);
    // 宮名先佔位（opts.avoid：app.js 量到的宮名位置）：飛出標籤與自化標籤都不蓋宮名
    const taken = (opts.avoid || []).map((r) => ({ x: r.x, y: r.y, w: r.w, h: r.h }));
    const sr = rects[source];
    shapes.push({ t: 'frame', x: sr.x + 2, y: sr.y + 2, w: sr.w - 4, h: sr.h - 4, rx: 4, color: SOURCE_COLOR, width: 3.5 });

    const byHua = (a, b) => ORDER.indexOf(a.hua) - ORDER.indexOf(b.hua);
    const measureRows = (rows, font) => {
      const th = font * 1.3;
      const w = Math.max(...rows.map((r) => measure(r.text, font) + 12));
      return { w, h: rows.length * (th + 5) + 2 * (rows.length - 1), th };
    };
    const stack = (area, rows, th, selfJi) => {
      let y = area.y;
      return {
        t: 'labels', selfJi: !!selfJi, x: area.x, y: area.y, w: area.w, h: area.h,
        rows: rows.map((r) => {
          const w = measure(r.text, 10) + 12, h = th + 5;
          const out = { text: r.text, color: r.color, x: area.x + area.w / 2 - w / 2, y, w, h };
          y += h + 2;
          return out;
        }),
      };
    };

    // 飛出：同一目標宮一組，線條錯開
    const byTarget = new Map();
    marks.filter((m) => !m.self).forEach((m) => { if (!byTarget.has(m.target)) byTarget.set(m.target, []); byTarget.get(m.target).push(m); });
    const labels = [];
    byTarget.forEach((group, target) => {
      group.sort(byHua);
      const pT = anchor(target);
      const dx = pT.x - pS.x, dy = pT.y - pS.y;
      const len = Math.sqrt(dx * dx + dy * dy);
      if (len < 1) return;
      const nx = -dy / len, ny = dx / len;
      const mid = { x: (pS.x + pT.x) / 2, y: (pS.y + pT.y) / 2 };
      const spread = Math.min(22, len / 6);
      group.forEach((mark, i) => {
        const color = colorOf(mark.hua);
        const k = i - (group.length - 1) / 2;
        let d, angle, tip;
        if (style.curved) {
          const off = k * spread * 2;
          const cp = { x: mid.x + nx * off, y: mid.y + ny * off };
          d = 'M' + pS.x.toFixed(1) + ' ' + pS.y.toFixed(1) + ' Q' + cp.x.toFixed(1) + ' ' + cp.y.toFixed(1) + ' ' + pT.x.toFixed(1) + ' ' + pT.y.toFixed(1);
          const t = 0.92;
          angle = Math.atan2(2 * (1 - t) * (cp.y - pS.y) + 2 * t * (pT.y - cp.y), 2 * (1 - t) * (cp.x - pS.x) + 2 * t * (pT.x - cp.x));
          tip = pT;
        } else {
          const sh = k * Math.max(5, style.width * 2.4);
          const a = { x: pS.x + nx * sh, y: pS.y + ny * sh };
          tip = { x: pT.x + nx * sh, y: pT.y + ny * sh };
          d = 'M' + a.x.toFixed(1) + ' ' + a.y.toFixed(1) + ' L' + tip.x.toFixed(1) + ' ' + tip.y.toFixed(1);
          angle = Math.atan2(dy, dx);
        }
        if (style.halo) shapes.push({ t: 'path', d, color, width: style.width + 2.8, opacity: 0.3 });
        shapes.push({ t: 'path', d, color, width: style.width, opacity: 1 });
        shapes.push(arrowHead(tip, angle, color, style));
      });
      const normal = { x: nx * (spread * 2 + 14), y: ny * (spread * 2 + 14) };
      const onLine = [0.55, 0.45, 0.65, 0.35, 0.75].map((t) => bezier(pS, mid, pT, t));
      const beside = [];
      [0.55, 0.4, 0.7].forEach((t) => [1, -1].forEach((side) => {
        const b = bezier(pS, mid, pT, t);
        beside.push({ x: b.x + normal.x * side, y: b.y + normal.y * side });
      }));
      const short = len < Math.min(cw, ch) * 1.2;
      labels.push({ candidates: short ? beside.concat(onLine) : onLine.concat(beside),
        rows: group.map((m) => ({ text: m.hua + '・' + m.star, color: colorOf(m.hua) })) });
    });

    // 自化：同宮多顆堆成一塊放宮格中段，外框一次（有自化忌用忌色）
    const selfBy = new Map();
    marks.filter((m) => m.self).sort(byHua).forEach((m) => { if (!selfBy.has(m.target)) selfBy.set(m.target, []); selfBy.get(m.target).push(m); });
    selfBy.forEach((list, target) => {
      const r = rects[target];
      const hasJi = list.some((m) => m.hua === '忌');
      const color = hasJi ? colorOf('忌') : colorOf(list[0].hua);
      shapes.push({ t: 'frame', x: r.x + 4, y: r.y + 4, w: r.w - 8, h: r.h - 8, rx: 6, color, width: hasJi ? 3 : 2 });
      const rows = list.map((m) => ({ text: '⟲ 自化' + m.hua + '（' + m.star + '）', color: colorOf(m.hua) }));
      const box = measureRows(rows, 10);
      const c = { x: r.x + r.w / 2, y: r.y + r.h / 2 };
      const area = place([c, { x: c.x, y: c.y + box.h }], box, taken, size);
      taken.push(area);
      shapes.push(stack(area, rows, box.th, hasJi));
    });

    // 飛出標籤最後放，避開自化標籤與彼此
    labels.forEach(({ candidates, rows }) => {
      const box = measureRows(rows, 10);
      const area = place(candidates, box, taken, size);
      taken.push(area);
      shapes.push(stack(area, rows, box.th, false));
    });
    return shapes;
  }

  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  /** 圖形清單 → SVG 字串 */
  function toSvg(shapes, size) {
    const body = shapes.map((s) => {
      switch (s.t) {
        case 'frame':
          return '<rect x="' + s.x.toFixed(1) + '" y="' + s.y.toFixed(1) + '" width="' + s.w.toFixed(1) + '" height="' + s.h.toFixed(1) +
            '" rx="' + s.rx + '" fill="none" stroke="' + s.color + '" stroke-width="' + s.width + '"/>';
        case 'path':
          return '<path d="' + s.d + '" fill="none" stroke="' + s.color + '" stroke-width="' + s.width + '" stroke-linecap="round"' +
            (s.opacity < 1 ? ' stroke-opacity="' + s.opacity + '"' : '') + '/>';
        case 'fill': return '<path d="' + s.d + '" fill="' + s.color + '"/>';
        case 'stroke':
          return '<path d="' + s.d + '" fill="none" stroke="' + s.color + '" stroke-width="' + s.width + '" stroke-linecap="round" stroke-linejoin="round"/>';
        case 'circle': return '<circle cx="' + s.cx.toFixed(1) + '" cy="' + s.cy.toFixed(1) + '" r="' + s.r.toFixed(1) + '" fill="' + s.color + '"/>';
        case 'labels':
          return (s.selfJi ? '<rect x="' + (s.x - 3).toFixed(1) + '" y="' + (s.y - 3).toFixed(1) + '" width="' + (s.w + 6).toFixed(1) + '" height="' +
            (s.h + 6).toFixed(1) + '" rx="12" fill="rgba(244,67,54,0.35)"/>' : '') +
            s.rows.map((r) => '<rect x="' + r.x.toFixed(1) + '" y="' + r.y.toFixed(1) + '" width="' + r.w.toFixed(1) + '" height="' + r.h.toFixed(1) +
              '" rx="9" fill="' + r.color + '" stroke="rgba(255,255,255,0.7)"/><text x="' + (r.x + r.w / 2).toFixed(1) + '" y="' + (r.y + r.h / 2).toFixed(1) +
              '" fill="#fff" font-size="10" font-weight="700" text-anchor="middle" dominant-baseline="central">' + esc(r.text) + '</text>').join('');
        default: return '';
      }
    }).join('');
    return '<svg class="flysvg" xmlns="http://www.w3.org/2000/svg" width="' + size.w + '" height="' + size.h + '" viewBox="0 0 ' + size.w + ' ' + size.h + '">' + body + '</svg>';
  }

  /** 設定預覽：四條化祿權科忌的線（同 ArrowPreviewPainter） */
  function previewSvg(style, colorOf, w, h) {
    w = w || 300; h = h || 92;
    const shapes = [];
    ORDER.forEach((hua, i) => {
      const color = colorOf(hua);
      const y = h * (i + 0.5) / 4;
      const a = { x: 52, y }, b = { x: w - 18, y };
      let d, angle = 0;
      if (style.curved) {
        const cp = { x: (a.x + b.x) / 2, y: y - 8 };
        d = 'M' + a.x + ' ' + a.y + ' Q' + cp.x + ' ' + cp.y + ' ' + b.x + ' ' + b.y;
        angle = Math.atan2(b.y - cp.y, b.x - cp.x);
      } else d = 'M' + a.x + ' ' + a.y + ' L' + b.x + ' ' + b.y;
      if (style.halo) shapes.push({ t: 'path', d, color, width: style.width + 2.8, opacity: 0.3 });
      shapes.push({ t: 'path', d, color, width: style.width, opacity: 1 });
      shapes.push(arrowHead(b, angle, color, style));
    });
    const labels = ORDER.map((hua, i) => '<text x="8" y="' + (h * (i + 0.5) / 4).toFixed(1) + '" fill="' + colorOf(hua) +
      '" font-size="11" font-weight="600" dominant-baseline="central">化' + hua + '</text>').join('');
    return toSvg(shapes, { w, h }).replace('</svg>', labels + '</svg>');
  }

  /**
   * 自化箭頭（同 flying_painter.dart selfHuaArrows）：方向一律「由盤心往外」——
   * 離心畫在宮格外緣往盤外指；向心畫在宮格內緣由盤心指進宮內；角落宮走斜向，同邊多支沿邊錯開 9px。
   * opts.long：向心改畫長線——由對宮內緣穿過中宮指進本宮內緣，同一組對宮（互相向心時合併）沿宮格邊錯開 9px（平行線）；
   * opts.hidden：不畫的四化（祿權科忌篩選）。同 App self_hua_geometry.dart selfHuaPoints。
   * @param list selfHuaOf(chart) 的結果 [{ palace, hua, star, centripetal }]
   * @param rects 宮位 → { x, y, w, h }；gridPos 宮位 → [col, row]
   */
  function selfHuaArrows(list, rects, gridPos, opts) {
    const o = opts || {};
    const hidden = o.hidden || [];
    list = list.filter((h) => !hidden.includes(h.hua));
    const out = [];
    for (let i = 0; i < 12; i++) {
      const [col, row] = gridPos[i];
      const r = rects[i];
      const dx = col === 0 ? -1 : (col === 3 ? 1 : 0), dy = row === 0 ? -1 : (row === 3 ? 1 : 0);
      const len = Math.hypot(dx, dy);
      const u = [dx / len, dy / len], perp = [-u[1], u[0]];
      const cx = r.x + r.w / 2, cy = r.y + r.h / 2, hx = dx * r.w / 2, hy = dy * r.h / 2;
      (o.long ? [false] : [false, true]).forEach((cp) => {
        const items = list.filter((h) => h.palace === i && !!h.centripetal === cp);
        const ex = cp ? cx - hx : cx + hx, ey = cp ? cy - hy : cy + hy;
        items.forEach((h, k) => {
          const sh = (k - (items.length - 1) / 2) * 9;
          const bx = ex + perp[0] * sh, by = ey + perp[1] * sh;
          const a = cp ? -10 : -2, b = cp ? 2 : 10;
          out.push({ palace: i, hua: h.hua, star: h.star, centripetal: cp,
            from: [bx + u[0] * a, by + u[1] * a], to: [bx + u[0] * b, by + u[1] * b] });
        });
      });
    }
    if (o.long) {
      // 宮格面向盤心的內緣點；角宮的內角再沿對角線往宮內移 inset，錯開的線頭才不會跑出宮格
      const inner = (i, inset) => {
        const [col, row] = gridPos[i];
        const r = rects[i];
        const dx = col === 0 ? -1 : (col === 3 ? 1 : 0), dy = row === 0 ? -1 : (row === 3 ? 1 : 0);
        const k = dx !== 0 && dy !== 0 ? inset / Math.SQRT2 : 0;
        return [r.x + r.w / 2 - dx * r.w / 2 + dx * k, r.y + r.h / 2 - dy * r.h / 2 + dy * k];
      };
      for (let a = 0; a < 6; a++) {
        const b = a + 6;
        const items = [a, b].flatMap((p) => list.filter((h) => h.centripetal && h.palace === p));
        if (!items.length) continue;
        const inset = 4 + (items.length - 1) / 2 * 9;
        const [ax, ay] = inner(a, inset), [bx, by] = inner(b, inset);
        // 錯開方向沿宮格邊（與短箭頭相同，取 a 宮往外方向的垂直向），兩端都留在宮緣上
        const [ca, ra] = gridPos[a];
        const dax = ca === 0 ? -1 : (ca === 3 ? 1 : 0), day = ra === 0 ? -1 : (ra === 3 ? 1 : 0), dal = Math.hypot(dax, day);
        const px = -day / dal, py = dax / dal;
        items.forEach((h, k) => {
          const sh = (k - (items.length - 1) / 2) * 9;
          const toA = h.palace === a;
          const sx = (toA ? bx : ax) + px * sh, sy = (toA ? by : ay) + py * sh;
          const ex = (toA ? ax : bx) + px * sh, ey = (toA ? ay : by) + py * sh;
          const vl = Math.hypot(ex - sx, ey - sy), vx = (ex - sx) / vl, vy = (ey - sy) / vl;
          out.push({ palace: h.palace, hua: h.hua, star: h.star, centripetal: true, long: true,
            from: [sx + vx * 3, sy + vy * 3], to: [ex + vx * 2, ey + vy * 2] });
        });
      }
    }
    return out;
  }

  function selfHuaSvg(arrows, size, colorOf) {
    const f = (n) => n.toFixed(1);
    const body = arrows.map((a) => {
      const [x1, y1] = a.from, [x2, y2] = a.to;
      const d = Math.hypot(x2 - x1, y2 - y1), ux = (x2 - x1) / d, uy = (y2 - y1) / d, nx = -uy, ny = ux;
      const c = colorOf(a.hua);
      // 長線穿過中宮：略透明，不完全蓋住中宮文字
      return '<line x1="' + f(x1) + '" y1="' + f(y1) + '" x2="' + f(x2) + '" y2="' + f(y2) + '" stroke="' + c + '" stroke-width="' + (a.long ? '1.6' : '1.8') + '"' +
        (a.long ? ' stroke-opacity="0.78" class="sh-long"' : '') + ' stroke-linecap="round"/>' +
        '<path d="M' + f(x2 + ux * 2) + ' ' + f(y2 + uy * 2) + 'L' + f(x2 - ux * 4 + nx * 3.2) + ' ' + f(y2 - uy * 4 + ny * 3.2) +
        'L' + f(x2 - ux * 4 - nx * 3.2) + ' ' + f(y2 - uy * 4 - ny * 3.2) + 'Z" fill="' + c + '"' + (a.long ? ' fill-opacity="0.78"' : '') + '><title>' + esc(a.star + (a.centripetal ? ' 向心自化' : ' 離心自化') + a.hua) + '</title></path>';
    }).join('');
    return '<svg xmlns="http://www.w3.org/2000/svg" width="' + size.w + '" height="' + size.h + '" style="overflow:visible">' + body + '</svg>';
  }

  const api = { layout, toSvg, previewSvg, place, arrowHead, selfHuaArrows, selfHuaSvg };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiFlying = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
