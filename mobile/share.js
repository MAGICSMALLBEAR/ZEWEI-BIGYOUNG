/* 命盤分享圖：把十二宮畫成可下載／分享的 PNG。
   版面計算與繪製分離，方便在 Node 裡測試（不需要 canvas）。 */
(function (root) {
  'use strict';

  const GRID = {
    5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0],
    4: [0, 1], 9: [3, 1],
    3: [0, 2], 10: [3, 2],
    2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3],
  };
  // 四化標籤依層上色：本命紅、大限綠、流年藍（與 ziwei.js LAYER_COLOR、PWA 宮格一致）
  const LAYER_COLOR = { '本命': '#c0392b', '大限': '#1e8449', '流年': '#1f5fa8' };
  // 經典分享圖的預設配色（opts.palette 可逐項覆寫）
  const CLASSIC_PALETTE = {
    bg: '#ffffff', grid: '#333', title: '#111', sub: '#555', key: '#999', val: '#222', name: '#111',
    faint: '#aaa', main: '#111', bright: '#8a8378', minor: '#444', annual: '#b3121b', decade: '#14508c',
    xiaoxian: '#c2185b', dir: '#8a8378', gz: '#999', foot: '#c9c3b8', onBadge: '#ffffff',
  };
  // 自化箭頭預設四化色（opts.huaColors 可覆寫，PWA 傳目前盤面的箭頭配色）
  const HUA_COLOR = { '祿': '#1e8449', '權': '#8e44ad', '科': '#1f5fa8', '忌': '#c0392b' };
  const MAIN = new Set(['紫微', '天機', '太陽', '武曲', '天同', '廉貞',
                        '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍']);

  /** 從第 start 個字起取 n 個字，後面還有就把最後一字換成「…」 */
  const clip = (s, start, n) => {
    const a = Array.from(String(s).replace(/\s+/g, ' '));
    const t = a.slice(start, start + n).join('');
    return a.length > start + n ? Array.from(t).slice(0, -1).join('') + '…' : t;
  };

  function buildOps(chart, ov, W, zhiArg, options) {
    const opts = options || {};
    if (opts.template === 'modern' || opts.template === 'elegance') return buildModernOps(chart, ov, W, opts);
    if (opts.template === 'ink') return buildInkOps(chart, ov, W, opts);
    if (opts.template === 'starry') return buildStarryOps(chart, ov, W, opts);
    if (opts.template === 'royal') return buildRoyalOps(chart, ov, W, opts);
    if (opts.template === 'bamboo') return buildBambooOps(chart, ov, W, opts);
    if (opts.template === 'obsidian') return buildObsidianOps(chart, ov, W, opts);
    if (opts.template === 'four') return buildFourOps(chart, ov, W, opts);
    if (opts.template === 'hires') return buildLongOps(chart, ov, W, zhiArg, opts);

    const isPrivacy = !!opts.privacy;
    // 每宮歲數：[流年虛歲[12], 小限虛歲[12]]（PWA 依顯示設定傳入）
    const ages = Array.isArray(opts.ages) && opts.ages.length === 2 ? opts.ages : null;
    // 配色：沒給就用原本的白底黑字；PWA 依目前盤面主題與四化配色傳入（sharePalette）
    const P = Object.assign({}, CLASSIC_PALETTE, opts.palette || {});
    P.layer = Object.assign({}, LAYER_COLOR, (opts.palette && opts.palette.layer) || {});
    const ZHI = zhiArg || (root.Ziwei && root.Ziwei.ZHI) ||
      '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = W;                                  // 正方形
    // 外圍標方位時留寬一點的邊（同 PWA 盤面 .dir 標在格外）
    const dirs = Array.isArray(opts.directions) && opts.directions.length === 12 ? opts.directions : null;
    // 方位與自化箭頭同時開：邊再寬一點，方位字放在箭頭外側
    const shArrows = Array.isArray(opts.selfHua) && opts.selfHua.length > 0;
    const M = Math.round(W * (dirs ? (shArrows ? 0.065 : 0.05) : 0.025));
    const dirAt = shArrows ? M * 0.3 : M / 2;
    const cell = (W - 2 * M) / 4;
    const ops = [];
    const line = (x1, y1, x2, y2, color, width) =>
      ops.push({ t: 'line', x1, y1, x2, y2, color, width });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    // 小標籤：底色矩形＋白字，回傳寬度
    const badge = (x, y, s, size, color) => {
      const w = size * 1.15, h = size * 1.2;
      rect(x, y - h / 2, w, h, color);
      text(x + w / 2, y, s, size, P.onBadge, 'bold', 'center', 'middle');
      return w + size * 0.12;
    };
    const huaOf = (s) => (root.Ziwei && root.Ziwei.huaOf ? root.Ziwei.huaOf(chart, ov, s) :
      (Object.keys(chart.palaces.find((q) => q.stars.includes(s)).sihua).includes(s) ?
        [['本命', chart.palaces.find((q) => q.stars.includes(s)).sihua[s]]] : []));
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color,
                 weight: weight || 'normal', align: align || 'left',
                 baseline: baseline || 'alphabetic' });

    ops.push({ t: 'fill', color: P.bg });

    const lw = Math.max(1, W / 700);
    // 外框
    line(M, M, M + 4 * cell, M, P.grid, lw);
    line(M, M + 4 * cell, M + 4 * cell, M + 4 * cell, P.grid, lw);
    line(M, M, M, M + 4 * cell, P.grid, lw);
    line(M + 4 * cell, M, M + 4 * cell, M + 4 * cell, P.grid, lw);
    // 內部格線（避開中央 2×2 區塊）
    [1, 2, 3].forEach((r) => {
      if (r === 2) {
        line(M, M + r * cell, M + cell, M + r * cell, P.grid, lw);
        line(M + 3 * cell, M + r * cell, M + 4 * cell, M + r * cell, P.grid, lw);
      } else {
        line(M, M + r * cell, M + 4 * cell, M + r * cell, P.grid, lw);
      }
    });
    [1, 2, 3].forEach((c) => {
      if (c === 2) {
        line(M + c * cell, M, M + c * cell, M + cell, P.grid, lw);
        line(M + c * cell, M + 3 * cell, M + c * cell, M + 4 * cell, P.grid, lw);
      } else {
        line(M + c * cell, M, M + c * cell, M + 4 * cell, P.grid, lw);
      }
    });
    // 中央區塊邊界
    line(M + cell, M + cell, M + 3 * cell, M + cell, P.grid, lw);
    line(M + cell, M + 3 * cell, M + 3 * cell, M + 3 * cell, P.grid, lw);
    line(M + cell, M + cell, M + cell, M + 3 * cell, P.grid, lw);
    line(M + 3 * cell, M + cell, M + 3 * cell, M + 3 * cell, P.grid, lw);

    // 中央資訊
    const cx = M + cell, cy = M + cell;
    const cw = cell * 2;
    const titleY = cy + cell * 0.30;
    text(cx + cw / 2, titleY, '紫微斗數命盤', W * 0.038, P.title, 'bold', 'center', 'middle');
    text(cx + cw / 2, titleY + W * 0.046,
      gz + '年　' + (isPrivacy ? '某君（隱私模式）' : (chart.gender + '命')) + '　' + chart.bureau,
      W * 0.025, P.sub, 'normal', 'center', 'middle');

    const rows = [
      ['西曆', isPrivacy ? '****-**-**　' + chart.birthTime : (chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' +
        String(chart.birthSolar.d).padStart(2, '0') + '　' + chart.birthTime)],
      ['農曆', chart.lunar.year + '年' + (isPrivacy ? '〔生辰隱匿〕' : ((chart.lunar.isLeap ? '閏' : '') +
        chart.lunar.month + '月' + chart.lunar.day + '日'))],
      ['命宮', ZHI[chart.mingIndex] + '　身宮 ' + ZHI[chart.shenIndex]],
    ];
    if (ov) {
      rows.push(['流年', ov.year + '　' + ov.annual.gz + '年　虛歲 ' + ov.age]);
      rows.push(['大限', ov.decade.label + '　' + ov.decade.gz + '　斗君 ' + ZHI[ov.doujunIndex]]);
    } else {
      rows.push(['大限', '起運 ' + chart.bureau[1] + ' 歲　' + (chart.dayunDirection > 0 ? '順行' : '逆行')]);
    }

    let ry = cy + cell * 1.05;
    rows.forEach(([k, v]) => {
      text(cx + cw * 0.14, ry, k, W * 0.019, P.key, 'normal', 'left', 'middle');
      text(cx + cw * 0.27, ry, v, W * 0.024, P.val, 'normal', 'left', 'middle');
      ry += W * 0.040;
    });
    // 四化顏色圖例
    let lx = cx + cw * 0.14;
    (ov ? ['本命', '大限', '流年'] : ['本命']).forEach((layer) => {
      const fs = W * 0.016;
      const w = fs * 2.6, h = fs * 1.35;
      rect(lx, ry - h / 2, w, h, P.layer[layer]);
      text(lx + w / 2, ry, layer, fs, P.onBadge, 'bold', 'center', 'middle');
      lx += w + fs * 0.6;
    });

    // 十二宮
    chart.palaces.forEach((p, i) => {
      const [c, r] = GRID[i];
      const x0 = M + c * cell, y0 = M + r * cell;
      const x1 = x0 + cell, y1 = y0 + cell;

      text(x1 - W * 0.010, y0 + cell * 0.13, p.name + (p.index === chart.shenIndex ? '・身' : ''),
        W * 0.027, P.name, 'bold', 'right', 'middle');
      if (p.decade) {
        text(x0 + W * 0.010, y0 + cell * 0.12, p.decade[0] + '-' + p.decade[1],
          W * 0.016, P.faint, 'normal', 'left', 'middle');
      }

      // 星曜（置中），流年／大限層放在下方，避免疊字
      const mains = p.stars.filter((s) => MAIN.has(s));
      const aux = p.stars.filter((s) => !MAIN.has(s));
      let sy = y0 + cell * (mains.length >= 2 ? 0.40 : 0.46);
      mains.forEach((s) => {
        text(x0 + cell / 2, sy, s, W * 0.028, P.main, 'bold', 'center', 'middle');
        // 星名右側：廟旺小字，再接各層四化標籤（以字數估寬，buildOps 不依賴 canvas）
        let bx = x0 + cell / 2 + s.length * W * 0.014 + W * 0.003;
        const b = p.brightness && p.brightness[s];
        if (b) {
          text(bx, sy, b, W * 0.014, P.bright, 'normal', 'left', 'middle');
          bx += W * 0.016;
        }
        huaOf(s).forEach(([layer, mk]) => { bx += badge(bx, sy, mk, W * 0.015, P.layer[layer]); });
        sy += W * 0.038;
      });
      // 輔星／煞星放右上（宮名下方），每行 3 顆，避免與置中的主星、下方的流年標籤打架
      if (aux.length) {
        // 逐顆由右往左畫，星名後接該星各層四化標籤（文昌化科這類輔星四化也要看得到）
        const fs = W * 0.015;
        for (let k = 0; k < aux.length; k += 3) {
          const ay = y0 + cell * 0.26 + (k / 3) * W * 0.019;
          let ax = x1 - W * 0.010;
          aux.slice(k, k + 3).reverse().forEach((s) => {
            huaOf(s).reverse().forEach(([layer, mk]) => {
              const bw = fs * 0.85;
              ax -= bw + fs * 0.08;
              rect(ax, ay - fs * 0.5, bw, fs, P.layer[layer]);
              text(ax + bw / 2, ay, mk, fs * 0.8, P.onBadge, 'bold', 'center', 'middle');
            });
            text(ax, ay, s, fs, P.minor, 'normal', 'right', 'middle');
            ax -= s.length * fs + fs * 0.6;
          });
        }
      }
      if (!mains.length) {   // 空宮：借對宮主星
        const opp = chart.palaces[(i + 6) % 12].stars.filter((s) => MAIN.has(s));
        text(x0 + cell / 2, y0 + cell * 0.46, '空宮' + (opp.length ? '（借 ' + opp.join('、') + '）' : ''),
          W * 0.017, P.faint, 'normal', 'center', 'middle');
      }

      if (ov) {
        text(x0 + W * 0.010, y1 - cell * 0.21, '流年 ' + ov.annual.names[i],
          W * 0.017, P.annual, 'normal', 'left', 'middle');
        text(x0 + W * 0.010, y1 - cell * 0.09, '大限 ' + ov.decade.names[i],
          W * 0.017, P.decade, 'normal', 'left', 'middle');
      }
      text(x1 - W * 0.010, y1 - cell * 0.09, p.gan + p.zhi, W * 0.016, P.gz, 'normal', 'right', 'middle');

      // 每宮流年／小限虛歲（顯示設定「每宮歲數」；有運限時放在流年、大限宮名上方）
      if (ages && ages[0][i] && ages[1][i]) {
        const ay0 = ov ? 0.655 : 0.79, ay1 = ov ? 0.725 : 0.91;
        text(x0 + W * 0.010, y0 + cell * ay0, '流年 ' + ages[0][i].join(','), W * 0.012, P.annual, 'normal', 'left', 'middle');
        text(x0 + W * 0.010, y0 + cell * ay1, '小限 ' + ages[1][i].join(','), W * 0.012, P.xiaoxian, 'normal', 'left', 'middle');
      }
      // 外圍方位：上南下北、左東右西；左右兩側直書
      if (dirs && dirs[i]) {
        const d = dirs[i];
        const side = { '南': 'top', '北': 'bottom', '東': 'left', '西': 'right' }[d[0] === '正' ? d[1] : d[0]];
        const fs = W * 0.018;
        if (side === 'top') text(x0 + cell / 2, dirAt, d, fs, P.dir, 'normal', 'center', 'middle');
        else if (side === 'bottom') text(x0 + cell / 2, H - dirAt, d, fs, P.dir, 'normal', 'center', 'middle');
        else {
          const tx = side === 'left' ? dirAt : W - dirAt;
          const chars = Array.from(d);
          chars.forEach((ch, k) => text(tx, y0 + cell / 2 + (k - (chars.length - 1) / 2) * fs * 1.15, ch, fs, P.dir, 'normal', 'center', 'middle'));
        }
      }
    });

    // 自化邊緣箭頭（顯示設定「自化與箭頭」選箭頭時；幾何同盤面 flying.js selfHuaArrows，以 100 為一格再放大）
    const F = root.ZiweiFlying;
    if (Array.isArray(opts.selfHua) && opts.selfHua.length && F && F.selfHuaArrows) {
      const unit = {};
      Object.keys(GRID).forEach((k) => { const [c, r] = GRID[k]; unit[k] = { x: c * 100, y: r * 100, w: 100, h: 100 }; });
      const k = cell / 100;
      const pt = (q) => [M + q[0] * k, M + q[1] * k];
      const HC = Object.assign({}, HUA_COLOR, opts.huaColors || {});
      F.selfHuaArrows(opts.selfHua, unit, GRID).forEach((a) => {
        const [x1, y1] = pt(a.from), [x2, y2] = pt(a.to);
        const d = Math.hypot(x2 - x1, y2 - y1);
        if (d < 0.5) return;
        const ux = (x2 - x1) / d, uy = (y2 - y1) / d, nx = -uy, ny = ux, c = HC[a.hua] || P.main;
        ops.push({ t: 'polyline', points: [[x1, y1], [x2, y2]], color: c, width: 1.8 * k, alpha: 1 });
        ops.push({ t: 'poly', color: c, alpha: 1, points: [
          [x2 + ux * 2 * k, y2 + uy * 2 * k],
          [x2 - ux * 4 * k + nx * 3.2 * k, y2 - uy * 4 * k + ny * 3.2 * k],
          [x2 - ux * 4 * k - nx * 3.2 * k, y2 - uy * 4 * k - ny * 3.2 * k],
        ] });
      });
    }

    text(W - M, H - W * 0.024, '紫微斗數　排盤／解讀', W * 0.015, P.foot, 'normal', 'right', 'middle');

    // 畫筆標註：與盤面同一組繪圖指令（annotate.js renderOps），平移到十二宮區域
    const AN = root.ZiweiAnnotate || (typeof require === 'function' ? require('./annotate.js') : null);
    if (AN && Array.isArray(opts.annotations) && opts.annotations.length) {
      const gx = M, gy = M, gw = 4 * cell, gh = 4 * cell;
      const shift = (pts) => pts.map(([x, y]) => [gx + x, gy + y]);
      AN.renderOps(opts.annotations.filter((s) => s && Array.isArray(s.p) && s.p.length), gw, gh).forEach((o) => {
        if (o.t === 'text') ops.push(Object.assign({}, o, { x: gx + o.x, y: gy + o.y, weight: 'bold' }));
        else if (o.t === 'ring') ops.push({ t: 'strokeOval', cx: gx + o.x, cy: gy + o.y, rx: o.r, ry: o.r, color: o.color, width: o.width, alpha: o.alpha });
        else if (o.t === 'circle') ops.push(Object.assign({}, o, { x: gx + o.x, y: gy + o.y }));
        else if (o.t === 'strokeOval') ops.push(Object.assign({}, o, { cx: gx + o.cx, cy: gy + o.cy }));
        else if (o.t === 'rect' || o.t === 'strokeRect') ops.push(Object.assign({}, o, { x: gx + o.x, y: gy + o.y }));
        else if (o.points) ops.push(Object.assign({}, o, { points: shift(o.points) }));
      });
    }

    return { ops, size: { width: W, height: H } };
  }

  // 估字寬（不依賴 canvas）：中日韓與全形字 1 個字寬，其他 0.56
  const charW = (ch) => {
    const c = ch.codePointAt(0);
    return c >= 0x2E80 || (c >= 0xFF00 && c <= 0xFFEF) ? 1 : 0.56;
  };
  /** 依字寬把一行切成多行（寬度以字級為單位） */
  function wrapLine(line, maxEm) {
    const out = [];
    let cur = '', w = 0;
    const indent = /^[　 ]+/.exec(line);
    const ind = indent ? indent[0] : '';
    for (const ch of Array.from(line)) {
      const cw = charW(ch);
      if (w + cw > maxEm && cur.trim()) { out.push(cur); cur = ind + '　'; w = Array.from(cur).reduce((n, x) => n + charW(x), 0); }
      cur += ch; w += cw;
    }
    out.push(cur);
    return out;
  }

  /** 高解析長圖：上半經典全盤（可附筆跡、歲數、方位、自化箭頭），下半整盤文字（opts.lines），可加姓名生辰浮水印（opts.watermark） */
  function buildLongOps(chart, ov, W, zhiArg, options) {
    const opts = options || {};
    const P = Object.assign({}, CLASSIC_PALETTE, opts.palette || {});
    const board = buildOps(chart, ov, W, zhiArg, Object.assign({}, opts, { template: 'classic' }));
    const FOOT = '紫微斗數　排盤／解讀';
    const ops = board.ops.filter((o) => !(o.t === 'text' && o.text === FOOT));
    const pad = W * 0.045, fs = W * 0.019, lh = fs * 1.62;
    const maxEm = (W - 2 * pad) / fs;
    let y = W + pad * 0.4;
    ops.push({ t: 'line', x1: pad, y1: y, x2: W - pad, y2: y, color: P.grid, width: Math.max(1, W / 900) });
    y += pad * 0.7;
    const lines = Array.isArray(opts.lines) ? opts.lines : [];
    lines.forEach((raw) => {
      const line = String(raw);
      if (!line.trim()) { y += lh * 0.5; return; }
      const head = line.startsWith('【');
      wrapLine(line, maxEm).forEach((part) => {
        ops.push({ t: 'text', x: pad, y, text: part, size: head ? fs * 1.12 : fs, color: head ? P.title : P.val,
          weight: head ? 'bold' : 'normal', align: 'left', baseline: 'top' });
        y += head ? lh * 1.12 : lh;
      });
    });
    y += pad * 0.6;
    ops.push({ t: 'text', x: W - pad, y, text: FOOT, size: W * 0.015, color: P.foot, weight: 'normal', align: 'right', baseline: 'top' });
    const H = Math.ceil(y + pad);
    // 浮水印：斜放的姓名與生辰，鋪滿全圖（隱私遮罩時由呼叫端不傳）
    if (opts.watermark && !opts.privacy) {
      const ws = W * 0.03;
      for (let wy = W * 0.12, row = 0; wy < H; wy += W * 0.32, row++) {
        for (let wx = (row % 2) * W * 0.27 + W * 0.1; wx < W; wx += W * 0.55) {
          ops.push({ t: 'text', x: wx, y: wy, text: String(opts.watermark), size: ws, color: P.title, weight: 'bold',
            align: 'center', baseline: 'middle', rotate: -Math.PI / 7, alpha: 0.08 });
        }
      }
    }
    return { ops, size: { width: W, height: H } };
  }

  /** 現代極簡社群卡片（小紅書／IG 風格，4:5 比例） */
  function buildModernOps(chart, ov, W, options) {
    const opts = options || {};
    const privacy = !!opts.privacy;
    const ZHI = (root.Ziwei && root.Ziwei.ZHI) || '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = Math.round(W * 1.25); // 4:5 社群比例
    const ops = [];
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color, weight: weight || 'normal', align: align || 'left', baseline: baseline || 'alphabetic' });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    const line = (x1, y1, x2, y2, color, width) => ops.push({ t: 'line', x1, y1, x2, y2, color, width });

    ops.push({ t: 'fill', color: '#1a1918' });
    const pad = W * 0.05;

    rect(pad, pad, W - pad * 2, H - pad * 2, '#23211f');
    line(pad, pad, W - pad, pad, '#c5a059', 2);
    line(W - pad, pad, W - pad, H - pad, '#c5a059', 2);
    line(W - pad, H - pad, pad, H - pad, '#c5a059', 2);
    line(pad, H - pad, pad, pad, '#c5a059', 2);

    let cy = pad + W * 0.07;
    text(W / 2, cy, '紫微斗數・命格詳批', W * 0.052, '#e5c07b', 'bold', 'center', 'middle');
    cy += W * 0.045;
    text(W / 2, cy, '大耕紫微・三師論斷精華', W * 0.026, '#8a8378', 'normal', 'center', 'middle');

    cy += W * 0.05;
    const cardH = W * 0.16;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, cardH, '#2b2826');
    const midY = cy + cardH / 2;
    text(pad + W * 0.06, midY - W * 0.025, privacy ? '命主：某君（隱私模式）' : ('命主：' + (chart.gender || '男') + '命　' + chart.bureau), W * 0.030, '#ffffff', 'bold', 'left', 'middle');
    text(pad + W * 0.06, midY + W * 0.025, privacy ? '生辰：****-**-**　' + gz + '年' : ('生辰：' + chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' + String(chart.birthSolar.d).padStart(2, '0') + ' ' + chart.birthTime), W * 0.024, '#bbbbbb', 'normal', 'left', 'middle');
    text(W - pad - W * 0.06, midY, gz + '年・' + chart.bureau, W * 0.026, '#e5c07b', 'bold', 'right', 'middle');

    cy += cardH + W * 0.04;
    const mingPalace = chart.palaces[chart.mingIndex];
    const mains = mingPalace.stars.filter((s) => MAIN.has(s));
    const mingH = W * 0.28;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, mingH, '#141312');
    line(pad + W * 0.03, cy, W - pad - W * 0.03, cy, '#554422', 1);
    line(pad + W * 0.03, cy + mingH, W - pad - W * 0.03, cy + mingH, '#554422', 1);
    text(W / 2, cy + W * 0.05, '【 命宮主星格局 】', W * 0.026, '#e5c07b', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.14, mains.length ? mains.join('  ') : '空宮借對宮星曜', W * 0.068, '#ffffff', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.22, '身宮在【' + (chart.palaces[chart.shenIndex].name) + '】：後半生重在修為與格局拓展', W * 0.024, '#aaaaaa', 'normal', 'center', 'middle');

    cy += mingH + W * 0.04;
    text(W / 2, cy, '【 生年四化分布 】', W * 0.026, '#e5c07b', 'bold', 'center', 'middle');
    cy += W * 0.04;
    const sihua = chart.sihuaMap || {};
    const huas = [
      ['祿', sihua['祿'] || '', '#2e7d32'],
      ['權', sihua['權'] || '', '#512da8'],
      ['科', sihua['科'] || '', '#1565c0'],
      ['忌', sihua['忌'] || '', '#c62828'],
    ];
    const bw = W * 0.19, bh = W * 0.065;
    const startX = (W - (bw * 4 + W * 0.02 * 3)) / 2;
    huas.forEach(([h, s, c], idx) => {
      const bx = startX + idx * (bw + W * 0.02);
      rect(bx, cy, bw, bh, c);
      text(bx + bw / 2, cy + bh / 2, h + '：' + (s || '無'), W * 0.025, '#ffffff', 'bold', 'center', 'middle');
    });

    cy += bh + W * 0.05;
    const quoteH = W * 0.18;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, quoteH, '#262320');
    const mingNote = opts.notes && opts.notes['命宮'];
    if (mingNote) {
      // 使用者的命宮筆記取代箴言（最多兩行）
      const per = 22;
      text(W / 2, cy + W * 0.05, '✦ 我的命宮筆記 ✦', W * 0.026, '#e5c07b', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, clip(mingNote, 0, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
      if (Array.from(mingNote).length > per) text(W / 2, cy + W * 0.14, clip(mingNote, per, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
    } else {
      text(W / 2, cy + W * 0.05, '✦ 大耕老師指引箴言 ✦', W * 0.026, '#e5c07b', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, '「命運非定數，知命而後能掌運。」', W * 0.028, '#ffffff', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.14, '以星為體、以化為用；順天應時、趨吉避凶。', W * 0.024, '#c9c3b8', 'normal', 'center', 'middle');
    }

    text(W / 2, H - pad - W * 0.03, '大耕紫微斗數・專業排盤與解讀系統', W * 0.020, '#666666', 'normal', 'center', 'middle');

    return { ops, size: { width: W, height: H } };
  }

  /** 古典水墨風海報（太極墨韻、宣紙水墨、朱砂印記） */
  function buildInkOps(chart, ov, W, options) {
    const opts = options || {};
    const privacy = !!opts.privacy;
    const ZHI = (root.Ziwei && root.Ziwei.ZHI) || '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = Math.round(W * 1.30);
    const ops = [];
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color, weight: weight || 'normal', align: align || 'left', baseline: baseline || 'alphabetic' });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    const line = (x1, y1, x2, y2, color, width) => ops.push({ t: 'line', x1, y1, x2, y2, color, width });

    ops.push({ t: 'fill', color: '#f5f1e8' });
    const pad = W * 0.05;

    // 雙層古風水墨邊框
    rect(pad, pad, W - pad * 2, H - pad * 2, '#faf7f0');
    line(pad, pad, W - pad, pad, '#2c2724', 2.5);
    line(W - pad, pad, W - pad, H - pad, '#2c2724', 2.5);
    line(W - pad, H - pad, pad, H - pad, '#2c2724', 2.5);
    line(pad, H - pad, pad, pad, '#2c2724', 2.5);

    const innerPad = pad + W * 0.015;
    line(innerPad, innerPad, W - innerPad, innerPad, '#8c8275', 1);
    line(W - innerPad, innerPad, W - innerPad, H - innerPad, '#8c8275', 1);
    line(W - innerPad, H - innerPad, innerPad, H - innerPad, '#8c8275', 1);
    line(innerPad, H - innerPad, innerPad, innerPad, '#8c8275', 1);

    // 右上角朱砂小方印
    rect(W - innerPad - W * 0.14, innerPad + W * 0.02, W * 0.12, W * 0.05, '#a8322d');
    text(W - innerPad - W * 0.08, innerPad + W * 0.045, '大耕審定', W * 0.020, '#ffffff', 'bold', 'center', 'middle');

    let cy = pad + W * 0.08;
    text(W / 2, cy, '紫微斗數・命格玄覽', W * 0.052, '#1b1917', 'bold', 'center', 'middle');
    cy += W * 0.045;
    text(W / 2, cy, '古籍今用・太極墨韻', W * 0.026, '#6b635b', 'normal', 'center', 'middle');

    cy += W * 0.05;
    const cardH = W * 0.16;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, cardH, '#eae3d2');
    line(pad + W * 0.03, cy, pad + W * 0.03, cy + cardH, '#a8322d', 3);
    const midY = cy + cardH / 2;
    text(pad + W * 0.06, midY - W * 0.025, privacy ? '命主：某君（隱私模式）' : ('命主：' + (chart.gender || '男') + '命　' + chart.bureau), W * 0.030, '#1b1917', 'bold', 'left', 'middle');
    text(pad + W * 0.06, midY + W * 0.025, privacy ? '生辰：****-**-**　' + gz + '年' : ('西曆：' + chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' + String(chart.birthSolar.d).padStart(2, '0') + ' ' + chart.birthTime), W * 0.024, '#4a423a', 'normal', 'left', 'middle');
    text(W - pad - W * 0.06, midY, gz + '年・' + chart.bureau, W * 0.026, '#a8322d', 'bold', 'right', 'middle');

    cy += cardH + W * 0.04;
    const mingPalace = chart.palaces[chart.mingIndex];
    const mains = mingPalace.stars.filter((s) => MAIN.has(s));
    const mingH = W * 0.28;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, mingH, '#e4dcd0');
    line(pad + W * 0.03, cy, W - pad - W * 0.03, cy, '#4a423a', 1);
    line(pad + W * 0.03, cy + mingH, W - pad - W * 0.03, cy + mingH, '#4a423a', 1);
    text(W / 2, cy + W * 0.05, '【 命宮主星格局 】', W * 0.026, '#a8322d', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.14, mains.length ? mains.join('  ') : '空宮借對宮星曜', W * 0.068, '#1b1917', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.22, '身宮坐【' + (chart.palaces[chart.shenIndex].name) + '】：後半生修持重心與立足點', W * 0.024, '#59524c', 'normal', 'center', 'middle');

    cy += mingH + W * 0.04;
    text(W / 2, cy, '【 生年四化分布 】', W * 0.026, '#1b1917', 'bold', 'center', 'middle');
    cy += W * 0.04;
    const sihua = chart.sihuaMap || {};
    const huas = [
      ['祿', sihua['祿'] || '', '#2e5a36'],
      ['權', sihua['權'] || '', '#4a385f'],
      ['科', sihua['科'] || '', '#28486b'],
      ['忌', sihua['忌'] || '', '#a8322d'],
    ];
    const bw = W * 0.19, bh = W * 0.065;
    const startX = (W - (bw * 4 + W * 0.02 * 3)) / 2;
    huas.forEach(([h, s, c], idx) => {
      const bx = startX + idx * (bw + W * 0.02);
      rect(bx, cy, bw, bh, c);
      text(bx + bw / 2, cy + bh / 2, h + '：' + (s || '無'), W * 0.025, '#ffffff', 'bold', 'center', 'middle');
    });

    cy += bh + W * 0.05;
    const quoteH = W * 0.18;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, quoteH, '#eae3d2');
    const mingNote = opts.notes && opts.notes['命宮'];
    if (mingNote) {
      const per = 22;
      text(W / 2, cy + W * 0.05, '✦ 我的命宮筆記 ✦', W * 0.026, '#a8322d', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, clip(mingNote, 0, per), W * 0.026, '#1b1917', 'normal', 'center', 'middle');
      if (Array.from(mingNote).length > per) text(W / 2, cy + W * 0.14, clip(mingNote, per, per), W * 0.026, '#1b1917', 'normal', 'center', 'middle');
    } else {
      text(W / 2, cy + W * 0.05, '✦ 大師解厄心法 ✦', W * 0.026, '#a8322d', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, '「命非定數，知命而後掌運。」', W * 0.028, '#1b1917', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.14, '以星為體、以化為用；順天應時、趨吉避凶。', W * 0.024, '#4a423a', 'normal', 'center', 'middle');
    }

    text(W / 2, H - pad - W * 0.03, '大耕紫微・古籍研習專用', W * 0.020, '#8c8275', 'normal', 'center', 'middle');
    return { ops, size: { width: W, height: H } };
  }

  /** 深色科技星空風海報（深邃星河、天青霓虹、宇宙全息座標） */
  function buildStarryOps(chart, ov, W, options) {
    const opts = options || {};
    const privacy = !!opts.privacy;
    const ZHI = (root.Ziwei && root.Ziwei.ZHI) || '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = Math.round(W * 1.30);
    const ops = [];
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color, weight: weight || 'normal', align: align || 'left', baseline: baseline || 'alphabetic' });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    const line = (x1, y1, x2, y2, color, width) => ops.push({ t: 'line', x1, y1, x2, y2, color, width });

    ops.push({ t: 'fill', color: '#090d18' });
    const pad = W * 0.05;

    // 科技外框與瞄準角線
    rect(pad, pad, W - pad * 2, H - pad * 2, '#0c1322');
    line(pad, pad, W - pad, pad, '#00e5ff', 2);
    line(W - pad, pad, W - pad, H - pad, '#00e5ff', 2);
    line(W - pad, H - pad, pad, H - pad, '#00e5ff', 2);
    line(pad, H - pad, pad, pad, '#00e5ff', 2);

    // 四角坐標裝飾微線
    line(pad, pad + W * 0.03, pad + W * 0.03, pad, '#7c4dff', 2);
    line(W - pad, pad + W * 0.03, W - pad - W * 0.03, pad, '#7c4dff', 2);
    line(pad, H - pad - W * 0.03, pad + W * 0.03, H - pad, '#7c4dff', 2);
    line(W - pad, H - pad - W * 0.03, W - pad - W * 0.03, H - pad, '#7c4dff', 2);

    let cy = pad + W * 0.08;
    text(W / 2, cy, '紫微星河・宇宙全息命圖', W * 0.052, '#00e5ff', 'bold', 'center', 'middle');
    cy += W * 0.045;
    text(W / 2, cy, 'COSMIC ZIWEI MATRIX SYSTEM', W * 0.024, '#7c4dff', 'normal', 'center', 'middle');

    cy += W * 0.05;
    const cardH = W * 0.16;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, cardH, '#121b2d');
    line(pad + W * 0.03, cy, pad + W * 0.03, cy + cardH, '#00e5ff', 3);
    const midY = cy + cardH / 2;
    text(pad + W * 0.06, midY - W * 0.025, privacy ? '天體座標：某君（隱私遮罩）' : ('命主特質：' + (chart.gender || '男') + '命　' + chart.bureau), W * 0.030, '#ffffff', 'bold', 'left', 'middle');
    text(pad + W * 0.06, midY + W * 0.025, privacy ? '時空定位：****-**-**　' + gz + '年' : ('時空坐標：' + chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' + String(chart.birthSolar.d).padStart(2, '0') + ' ' + chart.birthTime), W * 0.024, '#80d8ff', 'normal', 'left', 'middle');
    text(W - pad - W * 0.06, midY, gz + '年・' + chart.bureau, W * 0.026, '#00e5ff', 'bold', 'right', 'middle');

    cy += cardH + W * 0.04;
    const mingPalace = chart.palaces[chart.mingIndex];
    const mains = mingPalace.stars.filter((s) => MAIN.has(s));
    const mingH = W * 0.28;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, mingH, '#131f3d');
    line(pad + W * 0.03, cy, W - pad - W * 0.03, cy, '#3d5afe', 1);
    line(pad + W * 0.03, cy + mingH, W - pad - W * 0.03, cy + mingH, '#3d5afe', 1);
    text(W / 2, cy + W * 0.05, '【 核心能量星譜 】', W * 0.026, '#00e5ff', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.14, mains.length ? mains.join('  ') : '空宮借對宮星曜', W * 0.068, '#ffffff', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.22, '身宮落點【' + (chart.palaces[chart.shenIndex].name) + '】：後天能量聚合與軌道調校', W * 0.024, '#b0bec5', 'normal', 'center', 'middle');

    cy += mingH + W * 0.04;
    text(W / 2, cy, '【 四化能量躍遷 】', W * 0.026, '#00e5ff', 'bold', 'center', 'middle');
    cy += W * 0.04;
    const sihua = chart.sihuaMap || {};
    const huas = [
      ['祿', sihua['祿'] || '', '#00e676'],
      ['權', sihua['權'] || '', '#b388ff'],
      ['科', sihua['科'] || '', '#40c4ff'],
      ['忌', sihua['忌'] || '', '#ff5252'],
    ];
    const bw = W * 0.19, bh = W * 0.065;
    const startX = (W - (bw * 4 + W * 0.02 * 3)) / 2;
    huas.forEach(([h, s, c], idx) => {
      const bx = startX + idx * (bw + W * 0.02);
      rect(bx, cy, bw, bh, c);
      text(bx + bw / 2, cy + bh / 2, h + '：' + (s || '無'), W * 0.025, '#090d18', 'bold', 'center', 'middle');
    });

    cy += bh + W * 0.05;
    const quoteH = W * 0.18;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, quoteH, '#0f182e');
    const mingNote = opts.notes && opts.notes['命宮'];
    if (mingNote) {
      const per = 22;
      text(W / 2, cy + W * 0.05, '✦ 我的命宮筆記 ✦', W * 0.026, '#00e5ff', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, clip(mingNote, 0, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
      if (Array.from(mingNote).length > per) text(W / 2, cy + W * 0.14, clip(mingNote, per, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
    } else {
      text(W / 2, cy + W * 0.05, '✦ 立體引動與能量破局 ✦', W * 0.026, '#00e5ff', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, '「全息天體映射，化忌為凝聚奇點。」', W * 0.028, '#ffffff', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.14, '聚散皆有期，調和四正，順應星軌躍遷。', W * 0.024, '#80d8ff', 'normal', 'center', 'middle');
    }

    text(W / 2, H - pad - W * 0.03, '大耕紫微・全息天體矩陣分析', W * 0.020, '#7c4dff', 'normal', 'center', 'middle');
    return { ops, size: { width: W, height: H } };
  }

  /** 紫微帝闕金版海報（皇家紫金、尊榮金闕、天子帝座） */
  function buildRoyalOps(chart, ov, W, options) {
    const opts = options || {};
    const privacy = !!opts.privacy;
    const ZHI = (root.Ziwei && root.Ziwei.ZHI) || '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = Math.round(W * 1.30);
    const ops = [];
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color, weight: weight || 'normal', align: align || 'left', baseline: baseline || 'alphabetic' });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    const line = (x1, y1, x2, y2, color, width) => ops.push({ t: 'line', x1, y1, x2, y2, color, width });

    ops.push({ t: 'fill', color: '#180b26' });
    const pad = W * 0.05;

    // 皇家鎏金雙線邊框
    rect(pad, pad, W - pad * 2, H - pad * 2, '#231037');
    line(pad, pad, W - pad, pad, '#ffd700', 2.5);
    line(W - pad, pad, W - pad, H - pad, '#ffd700', 2.5);
    line(W - pad, H - pad, pad, H - pad, '#ffd700', 2.5);
    line(pad, H - pad, pad, pad, '#ffd700', 2.5);

    const innerPad = pad + W * 0.015;
    line(innerPad, innerPad, W - innerPad, innerPad, '#b8860b', 1);
    line(W - innerPad, innerPad, W - innerPad, H - innerPad, '#b8860b', 1);
    line(W - innerPad, H - innerPad, innerPad, H - innerPad, '#b8860b', 1);
    line(innerPad, H - innerPad, innerPad, innerPad, '#b8860b', 1);

    let cy = pad + W * 0.08;
    text(W / 2, cy, '紫微帝闕・至尊命圖', W * 0.052, '#ffd700', 'bold', 'center', 'middle');
    cy += W * 0.045;
    text(W / 2, cy, 'IMPERIAL PALACE ZIWEI DOUSHU', W * 0.024, '#e1bee7', 'normal', 'center', 'middle');

    cy += W * 0.05;
    const cardH = W * 0.16;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, cardH, '#2f1548');
    line(pad + W * 0.03, cy, pad + W * 0.03, cy + cardH, '#ffd700', 3);
    const midY = cy + cardH / 2;
    text(pad + W * 0.06, midY - W * 0.025, privacy ? '天命御碟：某君（隱私模式）' : ('天命帝造：' + (chart.gender || '男') + '命　' + chart.bureau), W * 0.030, '#ffffff', 'bold', 'left', 'middle');
    text(pad + W * 0.06, midY + W * 0.025, privacy ? '御制生辰：****-**-**　' + gz + '年' : ('御制生辰：' + chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' + String(chart.birthSolar.d).padStart(2, '0') + ' ' + chart.birthTime), W * 0.024, '#ffd54f', 'normal', 'left', 'middle');
    text(W - pad - W * 0.06, midY, gz + '年・' + chart.bureau, W * 0.026, '#ffd700', 'bold', 'right', 'middle');

    cy += cardH + W * 0.04;
    const mingPalace = chart.palaces[chart.mingIndex];
    const mains = mingPalace.stars.filter((s) => MAIN.has(s));
    const mingH = W * 0.28;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, mingH, '#381855');
    line(pad + W * 0.03, cy, W - pad - W * 0.03, cy, '#ffd700', 1);
    line(pad + W * 0.03, cy + mingH, W - pad - W * 0.03, cy + mingH, '#ffd700', 1);
    text(W / 2, cy + W * 0.05, '【 命宮紫微帝闕格局 】', W * 0.026, '#ffd700', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.14, mains.length ? mains.join('  ') : '空宮借對宮星曜', W * 0.068, '#ffd700', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.22, '身宮輔座【' + (chart.palaces[chart.shenIndex].name) + '】：立業展布之基石', W * 0.024, '#e1bee7', 'normal', 'center', 'middle');

    cy += mingH + W * 0.04;
    text(W / 2, cy, '【 皇家金榜生年四化 】', W * 0.026, '#ffd700', 'bold', 'center', 'middle');
    cy += W * 0.04;
    const sihua = chart.sihuaMap || {};
    const huas = [
      ['祿', sihua['祿'] || '', '#ffd700'],
      ['權', sihua['權'] || '', '#e040fb'],
      ['科', sihua['科'] || '', '#40c4ff'],
      ['忌', sihua['忌'] || '', '#ff5252'],
    ];
    const bw = W * 0.19, bh = W * 0.065;
    const startX = (W - (bw * 4 + W * 0.02 * 3)) / 2;
    huas.forEach(([h, s, c], idx) => {
      const bx = startX + idx * (bw + W * 0.02);
      rect(bx, cy, bw, bh, '#2f1548');
      line(bx, cy, bx + bw, cy, c, 1.5);
      line(bx, cy + bh, bx + bw, cy + bh, c, 1.5);
      text(bx + bw / 2, cy + bh / 2, h + '：' + (s || '無'), W * 0.025, c, 'bold', 'center', 'middle');
    });

    cy += bh + W * 0.05;
    const quoteH = W * 0.18;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, quoteH, '#28113c');
    const mingNote = opts.notes && opts.notes['命宮'];
    if (mingNote) {
      const per = 22;
      text(W / 2, cy + W * 0.05, '✦ 我的命宮筆記 ✦', W * 0.026, '#ffd700', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, clip(mingNote, 0, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
      if (Array.from(mingNote).length > per) text(W / 2, cy + W * 0.14, clip(mingNote, per, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
    } else {
      text(W / 2, cy + W * 0.05, '✦ 帝王之學立業箴言 ✦', W * 0.026, '#ffd700', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, '「順天應時，執紫微以御萬星。」', W * 0.028, '#ffffff', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.14, '見吉昇華，化煞為權，成就非凡氣象。', W * 0.024, '#ffd54f', 'normal', 'center', 'middle');
    }

    text(W / 2, H - pad - W * 0.03, '大耕紫微・帝王命理研習典藏', W * 0.020, '#ffd700', 'normal', 'center', 'middle');
    return { ops, size: { width: W, height: H } };
  }

  /** 青竹幽蘭淡雅風海報（淡雅水玉綠、竹墨風骨、文人身心和合） */
  function buildBambooOps(chart, ov, W, options) {
    const opts = options || {};
    const privacy = !!opts.privacy;
    const ZHI = (root.Ziwei && root.Ziwei.ZHI) || '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = Math.round(W * 1.30);
    const ops = [];
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color, weight: weight || 'normal', align: align || 'left', baseline: baseline || 'alphabetic' });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    const line = (x1, y1, x2, y2, color, width) => ops.push({ t: 'line', x1, y1, x2, y2, color, width });

    ops.push({ t: 'fill', color: '#f1f6f2' });
    const pad = W * 0.05;

    // 清新竹綠框線
    rect(pad, pad, W - pad * 2, H - pad * 2, '#f6faf7');
    line(pad, pad, W - pad, pad, '#2d5a3f', 2.5);
    line(W - pad, pad, W - pad, H - pad, '#2d5a3f', 2.5);
    line(W - pad, H - pad, pad, H - pad, '#2d5a3f', 2.5);
    line(pad, H - pad, pad, pad, '#2d5a3f', 2.5);

    const innerPad = pad + W * 0.015;
    line(innerPad, innerPad, W - innerPad, innerPad, '#81c784', 1);
    line(W - innerPad, innerPad, W - innerPad, H - innerPad, '#81c784', 1);
    line(W - innerPad, H - innerPad, innerPad, H - innerPad, '#81c784', 1);
    line(innerPad, H - innerPad, innerPad, innerPad, '#81c784', 1);

    let cy = pad + W * 0.08;
    text(W / 2, cy, '青竹幽蘭・身心安和圖', W * 0.052, '#1e3f20', 'bold', 'center', 'middle');
    cy += W * 0.045;
    text(W / 2, cy, 'BAMBOO & ORCHID HARMONY', W * 0.024, '#4caf50', 'normal', 'center', 'middle');

    cy += W * 0.05;
    const cardH = W * 0.16;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, cardH, '#e4ede6');
    line(pad + W * 0.03, cy, pad + W * 0.03, cy + cardH, '#2d5a3f', 3);
    const midY = cy + cardH / 2;
    text(pad + W * 0.06, midY - W * 0.025, privacy ? '命主：某君（隱私模式）' : ('命主心性：' + (chart.gender || '男') + '命　' + chart.bureau), W * 0.030, '#1e3f20', 'bold', 'left', 'middle');
    text(pad + W * 0.06, midY + W * 0.025, privacy ? '生辰：****-**-**　' + gz + '年' : ('生辰：' + chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' + String(chart.birthSolar.d).padStart(2, '0') + ' ' + chart.birthTime), W * 0.024, '#388e3c', 'normal', 'left', 'middle');
    text(W - pad - W * 0.06, midY, gz + '年・' + chart.bureau, W * 0.026, '#2d5a3f', 'bold', 'right', 'middle');

    cy += cardH + W * 0.04;
    const mingPalace = chart.palaces[chart.mingIndex];
    const mains = mingPalace.stars.filter((s) => MAIN.has(s));
    const mingH = W * 0.28;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, mingH, '#dce7df');
    line(pad + W * 0.03, cy, W - pad - W * 0.03, cy, '#2d5a3f', 1);
    line(pad + W * 0.03, cy + mingH, W - pad - W * 0.03, cy + mingH, '#2d5a3f', 1);
    text(W / 2, cy + W * 0.05, '【 命身心性本質 】', W * 0.026, '#1e3f20', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.14, mains.length ? mains.join('  ') : '空宮借對宮星曜', W * 0.068, '#1e3f20', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.22, '身宮歸處【' + (chart.palaces[chart.shenIndex].name) + '】：修己安人與精神寧和之境', W * 0.024, '#4a5d4e', 'normal', 'center', 'middle');

    cy += mingH + W * 0.04;
    text(W / 2, cy, '【 和合格局四化 】', W * 0.026, '#1e3f20', 'bold', 'center', 'middle');
    cy += W * 0.04;
    const sihua = chart.sihuaMap || {};
    const huas = [
      ['祿', sihua['祿'] || '', '#2e7d32'],
      ['權', sihua['權'] || '', '#388e3c'],
      ['科', sihua['科'] || '', '#1976d2'],
      ['忌', sihua['忌'] || '', '#c62828'],
    ];
    const bw = W * 0.19, bh = W * 0.065;
    const startX = (W - (bw * 4 + W * 0.02 * 3)) / 2;
    huas.forEach(([h, s, c], idx) => {
      const bx = startX + idx * (bw + W * 0.02);
      rect(bx, cy, bw, bh, c);
      text(bx + bw / 2, cy + bh / 2, h + '：' + (s || '無'), W * 0.025, '#ffffff', 'bold', 'center', 'middle');
    });

    cy += bh + W * 0.05;
    const quoteH = W * 0.18;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, quoteH, '#e4ede6');
    const mingNote = opts.notes && opts.notes['命宮'];
    if (mingNote) {
      const per = 22;
      text(W / 2, cy + W * 0.05, '✦ 我的命宮筆記 ✦', W * 0.026, '#1e3f20', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, clip(mingNote, 0, per), W * 0.026, '#1e3f20', 'normal', 'center', 'middle');
      if (Array.from(mingNote).length > per) text(W / 2, cy + W * 0.14, clip(mingNote, per, per), W * 0.026, '#1e3f20', 'normal', 'center', 'middle');
    } else {
      text(W / 2, cy + W * 0.05, '✦ 恬淡安身養生手記 ✦', W * 0.026, '#1e3f20', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, '「非淡泊無以明志，非寧靜無以致遠。」', W * 0.028, '#1e3f20', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.14, '順性調和，心神安泰，自得天地福祿。', W * 0.024, '#388e3c', 'normal', 'center', 'middle');
    }

    text(W / 2, H - pad - W * 0.03, '大耕紫微・文人身心和合研習', W * 0.020, '#2d5a3f', 'normal', 'center', 'middle');
    return { ops, size: { width: W, height: H } };
  }

  /** 硃砂曜石暗黑風海報（曜石黑底、烈焰硃砂、逆風破局） */
  function buildObsidianOps(chart, ov, W, options) {
    const opts = options || {};
    const privacy = !!opts.privacy;
    const ZHI = (root.Ziwei && root.Ziwei.ZHI) || '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = Math.round(W * 1.30);
    const ops = [];
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color, weight: weight || 'normal', align: align || 'left', baseline: baseline || 'alphabetic' });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    const line = (x1, y1, x2, y2, color, width) => ops.push({ t: 'line', x1, y1, x2, y2, color, width });

    ops.push({ t: 'fill', color: '#111113' });
    const pad = W * 0.05;

    // 曜石硃砂幾何切角框
    rect(pad, pad, W - pad * 2, H - pad * 2, '#18181c');
    line(pad, pad, W - pad, pad, '#d32f2f', 2.5);
    line(W - pad, pad, W - pad, H - pad, '#d32f2f', 2.5);
    line(W - pad, H - pad, pad, H - pad, '#d32f2f', 2.5);
    line(pad, H - pad, pad, pad, '#d32f2f', 2.5);

    line(pad, pad + W * 0.02, pad + W * 0.02, pad, '#ff1744', 2);
    line(W - pad, pad + W * 0.02, W - pad - W * 0.02, pad, '#ff1744', 2);
    line(pad, H - pad - W * 0.02, pad + W * 0.02, H - pad, '#ff1744', 2);
    line(W - pad, H - pad - W * 0.02, W - pad - W * 0.02, H - pad, '#ff1744', 2);

    let cy = pad + W * 0.08;
    text(W / 2, cy, '曜石硃砂・破局轉運策', W * 0.052, '#ff1744', 'bold', 'center', 'middle');
    cy += W * 0.045;
    text(W / 2, cy, 'CINNABAR OBSIDIAN BREAKTHROUGH', W * 0.024, '#ff8a80', 'normal', 'center', 'middle');

    cy += W * 0.05;
    const cardH = W * 0.16;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, cardH, '#202026');
    line(pad + W * 0.03, cy, pad + W * 0.03, cy + cardH, '#ff1744', 3);
    const midY = cy + cardH / 2;
    text(pad + W * 0.06, midY - W * 0.025, privacy ? '破局命格：某君（隱私模式）' : ('戰略命造：' + (chart.gender || '男') + '命　' + chart.bureau), W * 0.030, '#ffffff', 'bold', 'left', 'middle');
    text(pad + W * 0.06, midY + W * 0.025, privacy ? '出生時刻：****-**-**　' + gz + '年' : ('生辰出處：' + chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' + String(chart.birthSolar.d).padStart(2, '0') + ' ' + chart.birthTime), W * 0.024, '#e0e0e0', 'normal', 'left', 'middle');
    text(W - pad - W * 0.06, midY, gz + '年・' + chart.bureau, W * 0.026, '#ff5252', 'bold', 'right', 'middle');

    cy += cardH + W * 0.04;
    const mingPalace = chart.palaces[chart.mingIndex];
    const mains = mingPalace.stars.filter((s) => MAIN.has(s));
    const mingH = W * 0.28;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, mingH, '#25252d');
    line(pad + W * 0.03, cy, W - pad - W * 0.03, cy, '#ff1744', 1);
    line(pad + W * 0.03, cy + mingH, W - pad - W * 0.03, cy + mingH, '#ff1744', 1);
    text(W / 2, cy + W * 0.05, '【 破局開創星曜 】', W * 0.026, '#ff1744', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.14, mains.length ? mains.join('  ') : '空宮借對宮星曜', W * 0.068, '#ffffff', 'bold', 'center', 'middle');
    text(W / 2, cy + W * 0.22, '身宮淬煉【' + (chart.palaces[chart.shenIndex].name) + '】：突破瓶頸與逆風展翼', W * 0.024, '#cfd8dc', 'normal', 'center', 'middle');

    cy += mingH + W * 0.04;
    text(W / 2, cy, '【 硃砂生年四化 】', W * 0.026, '#ff1744', 'bold', 'center', 'middle');
    cy += W * 0.04;
    const sihua = chart.sihuaMap || {};
    const huas = [
      ['祿', sihua['祿'] || '', '#00e676'],
      ['權', sihua['權'] || '', '#7c4dff'],
      ['科', sihua['科'] || '', '#00b0ff'],
      ['忌', sihua['忌'] || '', '#d50000'],
    ];
    const bw = W * 0.19, bh = W * 0.065;
    const startX = (W - (bw * 4 + W * 0.02 * 3)) / 2;
    huas.forEach(([h, s, c], idx) => {
      const bx = startX + idx * (bw + W * 0.02);
      rect(bx, cy, bw, bh, c);
      text(bx + bw / 2, cy + bh / 2, h + '：' + (s || '無'), W * 0.025, '#ffffff', 'bold', 'center', 'middle');
    });

    cy += bh + W * 0.05;
    const quoteH = W * 0.18;
    rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, quoteH, '#202026');
    const mingNote = opts.notes && opts.notes['命宮'];
    if (mingNote) {
      const per = 22;
      text(W / 2, cy + W * 0.05, '✦ 我的命宮筆記 ✦', W * 0.026, '#ff1744', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, clip(mingNote, 0, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
      if (Array.from(mingNote).length > per) text(W / 2, cy + W * 0.14, clip(mingNote, per, per), W * 0.026, '#ffffff', 'normal', 'center', 'middle');
    } else {
      text(W / 2, cy + W * 0.05, '✦ 逆境逆轉勝破局策 ✦', W * 0.026, '#ff1744', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.10, '「忌非終點乃功力蓄積之所！」', W * 0.028, '#ffffff', 'bold', 'center', 'middle');
      text(W / 2, cy + W * 0.14, '化煞為刃，逆風展翼，破繭方能重生成蝶。', W * 0.024, '#ff8a80', 'normal', 'center', 'middle');
    }

    text(W / 2, H - pad - W * 0.03, '大耕紫微・逆勢開拓實戰戰略', W * 0.020, '#ff5252', 'normal', 'center', 'middle');
    return { ops, size: { width: W, height: H } };
  }

  /** 四大核心宮位長圖（命宮、事業、財帛、夫妻） */
  function buildFourOps(chart, ov, W, options) {
    const opts = options || {};
    const privacy = !!opts.privacy;
    const ZHI = (root.Ziwei && root.Ziwei.ZHI) || '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = Math.round(W * 1.55); // 高長圖比例
    const ops = [];
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color, weight: weight || 'normal', align: align || 'left', baseline: baseline || 'alphabetic' });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    const line = (x1, y1, x2, y2, color, width) => ops.push({ t: 'line', x1, y1, x2, y2, color, width });

    ops.push({ t: 'fill', color: '#faf8f4' });
    const pad = W * 0.05;

    rect(pad, pad, W - pad * 2, H - pad * 2, '#ffffff');
    line(pad, pad, W - pad, pad, '#e3ddd3', 1.5);
    line(W - pad, pad, W - pad, H - pad, '#e3ddd3', 1.5);
    line(W - pad, H - pad, pad, H - pad, '#e3ddd3', 1.5);
    line(pad, H - pad, pad, pad, '#e3ddd3', 1.5);

    let cy = pad + W * 0.06;
    text(W / 2, cy, '紫微斗數・四大核心宮位詳解', W * 0.046, '#1c1a17', 'bold', 'center', 'middle');
    cy += W * 0.04;
    text(W / 2, cy, privacy ? '命主：某君（隱私遮罩）' : ('命主：' + (chart.gender || '男') + '命　' + gz + '年・' + chart.bureau), W * 0.024, '#7a746c', 'normal', 'center', 'middle');

    // 四大核心宮位名稱
    const fourNames = ['命宮', '官祿', '財帛', '夫妻'];
    const pCardH = W * 0.28;
    fourNames.forEach((pName) => {
      cy += W * 0.04;
      const p = chart.palaces.find((q) => q.name === pName);
      if (!p) return;
      const pMains = p.stars.filter((s) => MAIN.has(s));
      const pOthers = p.stars.filter((s) => !MAIN.has(s));

      rect(pad + W * 0.03, cy, W - (pad + W * 0.03) * 2, pCardH, '#fbf9f6');
      line(pad + W * 0.03, cy, pad + W * 0.03, cy + pCardH, '#9c2b23', 4);

      const topY = cy + W * 0.05;
      const nameWithGong = p.name.endsWith('宮') ? p.name : (p.name + '宮');
      text(pad + W * 0.06, topY, '【 ' + nameWithGong + ' 】（' + p.gan + p.zhi + '）', W * 0.032, '#1c1a17', 'bold', 'left', 'middle');

      const starY = cy + W * 0.12;
      text(pad + W * 0.06, starY, '主星：' + (pMains.length ? pMains.join('、') : '空宮借對宮'), W * 0.028, '#9c2b23', 'bold', 'left', 'middle');

      const auxY = cy + W * 0.18;
      text(pad + W * 0.06, auxY, '吉煞雜曜：' + (pOthers.join('、') || '無'), W * 0.022, '#555555', 'normal', 'left', 'middle');

      const descY = cy + W * 0.23;
      const descMap = {
        '命宮': '核心心性特質與一生立足點',
        '官祿': '工作事業開創力、專業發展與處事風格',
        '財帛': '求財賺錢路徑、理財風險與金錢流向',
        '夫妻': '感情緣分、婚戀相處盲點與另一半特質',
      };
      const note = opts.notes && opts.notes[pName];
      if (note) text(pad + W * 0.06, descY, '📝 我的筆記：' + clip(note, 0, 36), W * 0.020, '#8a5a00', 'normal', 'left', 'middle');
      else text(pad + W * 0.06, descY, '意涵：' + (descMap[pName] || ''), W * 0.020, '#7a746c', 'normal', 'left', 'middle');

      cy += pCardH;
    });

    cy += W * 0.05;
    text(W / 2, cy, '大耕紫微斗數・四大宮位長圖分析', W * 0.020, '#999999', 'normal', 'center', 'middle');

    return { ops, size: { width: W, height: H } };
  }

  function drawTo(ctx, ops) {
    ops.forEach((o) => {
      if (o.t === 'fill') {
        ctx.fillStyle = o.color;
        ctx.fillRect(0, 0, ctx.canvas.width, ctx.canvas.height);
      } else if (o.t === 'line') {
        ctx.strokeStyle = o.color; ctx.lineWidth = o.width;
        ctx.beginPath(); ctx.moveTo(o.x1, o.y1); ctx.lineTo(o.x2, o.y2); ctx.stroke();
      } else if (o.t === 'rect') {
        if (o.alpha != null) { ctx.save(); ctx.globalAlpha = o.alpha; }
        ctx.fillStyle = o.color;
        ctx.fillRect(o.x, o.y, o.w, o.h);
        if (o.alpha != null) ctx.restore();
      } else if (o.t === 'text') {
        const tr = o.rotate || o.alpha != null;
        if (tr) {
          ctx.save();
          if (o.alpha != null) ctx.globalAlpha = o.alpha;
          ctx.translate(o.x, o.y);
          if (o.rotate) ctx.rotate(o.rotate);
        }
        ctx.fillStyle = o.color;
        ctx.font = (o.weight === 'bold' ? '700 ' : '400 ') + o.size + 'px "PingFang TC","Microsoft JhengHei",sans-serif';
        ctx.textAlign = o.align; ctx.textBaseline = o.baseline;
        ctx.fillText(o.text, tr ? 0 : o.x, tr ? 0 : o.y);
        if (tr) ctx.restore();
      } else if (o.t === 'polyline') {
        if (!o.points || !o.points.length) return;
        ctx.save();
        if (o.alpha != null) ctx.globalAlpha = o.alpha;
        ctx.strokeStyle = o.color; ctx.lineWidth = o.width;
        ctx.lineCap = 'round'; ctx.lineJoin = 'round';
        ctx.beginPath();
        ctx.moveTo(o.points[0][0], o.points[0][1]);
        for (let i = 1; i < o.points.length; i++) ctx.lineTo(o.points[i][0], o.points[i][1]);
        ctx.stroke();
        ctx.restore();
      } else if (o.t === 'strokeRect') {
        ctx.save();
        if (o.alpha != null) ctx.globalAlpha = o.alpha;
        ctx.strokeStyle = o.color; ctx.lineWidth = o.width;
        ctx.lineJoin = 'round';
        ctx.strokeRect(o.x, o.y, o.w, o.h);
        ctx.restore();
      } else if (o.t === 'strokeOval') {
        ctx.save();
        if (o.alpha != null) ctx.globalAlpha = o.alpha;
        ctx.strokeStyle = o.color; ctx.lineWidth = o.width;
        ctx.beginPath();
        ctx.ellipse(o.cx, o.cy, Math.max(0.5, o.rx), Math.max(0.5, o.ry), 0, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
      } else if (o.t === 'poly') {
        if (!o.points || !o.points.length) return;
        ctx.save();
        if (o.alpha != null) ctx.globalAlpha = o.alpha;
        ctx.fillStyle = o.color;
        ctx.beginPath();
        ctx.moveTo(o.points[0][0], o.points[0][1]);
        for (let i = 1; i < o.points.length; i++) ctx.lineTo(o.points[i][0], o.points[i][1]);
        ctx.closePath();
        ctx.fill();
        ctx.restore();
      } else if (o.t === 'circle') {
        ctx.save();
        if (o.alpha != null) ctx.globalAlpha = o.alpha;
        ctx.fillStyle = o.color;
        ctx.beginPath();
        ctx.arc(o.x, o.y, o.r, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      }
    });
  }

  /**
   * 講解步驟長圖講義繪圖指令（最多 8 步，總高限制 12,000 px）。
   * items: [{ chart, ov, stepIndex, summary, note, boardExtras, annotations }]
   */
  function buildLessonLongOps(items, options) {
    const opts = options || {};
    const W = opts.width || 1080;
    const P = Object.assign({}, CLASSIC_PALETTE, opts.palette || {});
    const capped = (Array.isArray(items) ? items : []).slice(0, 8);
    const pad = W * 0.045;
    const innerW = W - pad * 2;
    const ops = [];
    const headerTitle = String(opts.headerTitle || '紫微斗數講解講義');
    const headerSub = String(opts.headerSubtitle || '');
    const zhiArg = opts.zhiArg || (typeof ZHI !== 'undefined' ? ZHI : ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥']);

    // 先計算每個區塊與總高（超過 12,000 px 時等比縮放）
    let y = pad;
    const opsRaw = [];
    const titleFs = W * 0.028;
    const subFs = W * 0.017;
    const stepTitleFs = W * 0.024;
    const sumFs = W * 0.017;
    const noteFs = W * 0.020;
    const noteLh = noteFs * 1.5;

    wrapLine(headerTitle, innerW / titleFs).forEach((ln) => {
      opsRaw.push({ t: 'text', x: pad, y, text: ln, size: titleFs, color: P.title, weight: 'bold', align: 'left', baseline: 'top' });
      y += titleFs * 1.35;
    });
    if (headerSub) {
      y += 4;
      wrapLine(headerSub, innerW / subFs).forEach((ln) => {
        opsRaw.push({ t: 'text', x: pad, y, text: ln, size: subFs, color: P.sub, weight: 'normal', align: 'left', baseline: 'top' });
        y += subFs * 1.35;
      });
    }
    y += 10;
    opsRaw.push({ t: 'line', x1: pad, y1: y, x2: W - pad, y2: y, color: P.grid, width: 2 });
    y += 18;

    capped.forEach((it, idx) => {
      opsRaw.push({ t: 'text', x: pad, y, text: '第 ' + (it.stepIndex + 1) + ' 步', size: stepTitleFs, color: P.title, weight: 'bold', align: 'left', baseline: 'top' });
      y += stepTitleFs * 1.4;
      if (it.summary) {
        wrapLine(String(it.summary), innerW / sumFs).forEach((ln) => {
          opsRaw.push({ t: 'text', x: pad, y, text: ln, size: sumFs, color: P.sub, weight: 'normal', align: 'left', baseline: 'top' });
          y += sumFs * 1.38;
        });
      }
      y += 10;
      const boardBuilt = buildOps(it.chart, it.ov || null, innerW, zhiArg, Object.assign({
        template: 'classic',
        privacy: !!opts.privacy,
        palette: P,
        annotations: it.annotations || [],
      }, it.boardExtras || {}));
      const bw = boardBuilt.size.width;
      const bh = boardBuilt.size.height;
      // 平移盤面操作到 (pad, y)
      boardBuilt.ops.forEach((bo) => {
        if (bo.t === 'fill') {
          opsRaw.push({ t: 'rect', x: pad, y, w: bw, h: bh, color: bo.color });
        } else if (bo.t === 'line') {
          opsRaw.push({ ...bo, x1: bo.x1 + pad, y1: bo.y1 + y, x2: bo.x2 + pad, y2: bo.y2 + y });
        } else if (bo.t === 'rect' || bo.t === 'strokeRect') {
          opsRaw.push({ ...bo, x: bo.x + pad, y: bo.y + y });
        } else if (bo.t === 'strokeOval') {
          opsRaw.push({ ...bo, cx: bo.cx + pad, cy: bo.cy + y });
        } else if (bo.t === 'polyline' || bo.t === 'poly') {
          opsRaw.push({ ...bo, points: bo.points.map(([px, py]) => [px + pad, py + y]) });
        } else {
          opsRaw.push({ ...bo, x: (bo.x || 0) + pad, y: (bo.y || 0) + y });
        }
      });
      y += bh + 12;
      const cleanNote = String(it.note || '').trim();
      if (cleanNote) {
        cleanNote.split(/\r?\n/).forEach((para) => {
          if (!para.trim()) { y += noteLh * 0.5; return; }
          wrapLine(para, innerW / noteFs).forEach((ln) => {
            opsRaw.push({ t: 'text', x: pad, y, text: ln, size: noteFs, color: P.val, weight: 'normal', align: 'left', baseline: 'top' });
            y += noteLh;
          });
        });
        y += 10;
      }
      if (idx < capped.length - 1) {
        opsRaw.push({ t: 'line', x1: pad, y1: y, x2: W - pad, y2: y, color: P.grid, width: 1 });
      }
      y += 20;
    });
    const footFs = W * 0.015;
    opsRaw.push({ t: 'text', x: W - pad, y, text: '紫微斗數講解講義（共 ' + capped.length + ' 步）', size: footFs, color: P.foot, weight: 'normal', align: 'right', baseline: 'top' });
    const rawH = Math.ceil(y + footFs + pad);
    const MAX_H = 12000;
    const scale = rawH > MAX_H ? MAX_H / rawH : 1;
    const outW = Math.max(1, Math.round(W * scale));
    const outH = Math.max(1, Math.round(rawH * scale));
    ops.push({ t: 'fill', color: P.bg });
    if (scale === 1) {
      opsRaw.forEach((o) => ops.push(o));
    } else {
      opsRaw.forEach((o) => {
        if (o.t === 'line') ops.push({ ...o, x1: o.x1 * scale, y1: o.y1 * scale, x2: o.x2 * scale, y2: o.y2 * scale, width: Math.max(0.5, o.width * scale) });
        else if (o.t === 'rect' || o.t === 'strokeRect') ops.push({ ...o, x: o.x * scale, y: o.y * scale, w: o.w * scale, h: o.h * scale, width: o.width ? Math.max(0.5, o.width * scale) : o.width });
        else if (o.t === 'strokeOval') ops.push({ ...o, cx: o.cx * scale, cy: o.cy * scale, rx: o.rx * scale, ry: o.ry * scale, width: Math.max(0.5, o.width * scale) });
        else if (o.t === 'polyline' || o.t === 'poly') ops.push({ ...o, points: o.points.map(([px, py]) => [px * scale, py * scale]), width: o.width ? Math.max(0.5, o.width * scale) : o.width });
        else if (o.t === 'circle') ops.push({ ...o, x: o.x * scale, y: o.y * scale, r: o.r * scale });
        else if (o.t === 'text') ops.push({ ...o, x: o.x * scale, y: o.y * scale, size: o.size * scale });
        else ops.push(o);
      });
    }
    return { ops, size: { width: outW, height: outH } };
  }

  /**
   * 講解步驟多頁列印 PDF HTML（每頁一個 @media print break-after: page）。
   * items: [{ stepIndex, totalSteps, summary, note, imageDataUrl }]
   */
  function buildLessonPrintHtml(items, options) {
    const opts = options || {};
    const esc = (s) => String(s || '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const list = Array.isArray(items) ? items : [];
    const headerTitle = esc(opts.headerTitle || '紫微斗數講解講義');
    const headerSub = esc(opts.headerSubtitle || '');
    const pagesHtml = list.map((it, idx) => {
      const note = String(it.note || '').trim() || '（此步驟無文字講稿）';
      return '<section class="step-page">' +
        (idx === 0 ? '<header class="doc-head"><h1>' + headerTitle + '</h1>' + (headerSub ? '<p class="sub">' + headerSub + '</p>' : '') + '</header>' : '') +
        '<div class="step-meta"><h2>第 ' + (it.stepIndex + 1) + ' 步（共 ' + (it.totalSteps || list.length) + ' 步）</h2>' +
        '<p class="sum">' + esc(it.summary || '') + '</p></div>' +
        '<div class="board-wrap"><img src="' + esc(it.imageDataUrl || '') + '" alt="第 ' + (it.stepIndex + 1) + ' 步命盤"></div>' +
        '<div class="note-box">' + esc(note) + '</div>' +
        '<footer>紫微斗數講解講義 · 第 ' + (idx + 1) + ' / ' + list.length + ' 頁</footer>' +
        '</section>';
    }).join('');
    return '<!doctype html><html lang="zh-Hant"><head><meta charset="utf-8"><title>' + headerTitle + '</title>' +
      '<style>@page{size:A4 portrait;margin:12mm}body{font-family:"Noto Sans TC","PingFang TC","Microsoft JhengHei",sans-serif;margin:0;color:#222;background:#fff}' +
      '.step-page{box-sizing:border-box;padding:10mm 12mm;min-height:265mm;display:flex;flex-direction:column;page-break-after:always;break-after:page}' +
      '.step-page:last-child{page-break-after:auto;break-after:auto}' +
      '.doc-head{border-bottom:2px solid #8a6d3b;margin-bottom:8px;padding-bottom:6px}.doc-head h1{margin:0;font-size:18px;color:#5c3d1e}.doc-head .sub{margin:3px 0 0;font-size:12px;color:#666}' +
      '.step-meta h2{margin:4px 0 2px;font-size:15px;color:#5c3d1e}.step-meta .sum{margin:0 0 8px;font-size:12px;color:#666}' +
      '.board-wrap{flex:1;display:flex;align-items:center;justify-content:center;margin:4px 0 8px}.board-wrap img{max-width:100%;max-height:145mm;object-fit:contain;border:1px solid #ddd}' +
      '.note-box{border-top:1px solid #d9cbb6;padding-top:8px;font-size:13px;line-height:1.6;white-space:pre-wrap;overflow-wrap:anywhere}' +
      'footer{margin-top:10px;text-align:right;font-size:11px;color:#888}</style></head><body>' +
      pagesHtml + '</body></html>';
  }

  const api = {
    buildOps,
    buildClassicOps: buildOps,
    buildModernOps,
    buildInkOps,
    buildStarryOps,
    buildRoyalOps,
    buildBambooOps,
    buildObsidianOps,
    buildFourOps,
    buildLongOps,
    buildLessonLongOps,
    buildLessonPrintHtml,
    wrapLine,
    drawTo,
    GRID,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ShareImage = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
