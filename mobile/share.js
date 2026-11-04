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
  const MAIN = new Set(['紫微', '天機', '太陽', '武曲', '天同', '廉貞',
                        '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍']);

  function buildOps(chart, ov, W, zhiArg) {
    const ZHI = zhiArg || (root.Ziwei && root.Ziwei.ZHI) ||
      '子丑寅卯辰巳午未申酉戌亥'.split('');
    const GAN = (root.Ziwei && root.Ziwei.GAN) || '甲乙丙丁戊己庚辛壬癸'.split('');
    const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);
    const H = W;                                  // 正方形
    const M = Math.round(W * 0.025);
    const cell = (W - 2 * M) / 4;
    const ops = [];
    const line = (x1, y1, x2, y2, color, width) =>
      ops.push({ t: 'line', x1, y1, x2, y2, color, width });
    const rect = (x, y, w, h, color) => ops.push({ t: 'rect', x, y, w, h, color });
    // 小標籤：底色矩形＋白字，回傳寬度
    const badge = (x, y, s, size, color) => {
      const w = size * 1.15, h = size * 1.2;
      rect(x, y - h / 2, w, h, color);
      text(x + w / 2, y, s, size, '#ffffff', 'bold', 'center', 'middle');
      return w + size * 0.12;
    };
    const huaOf = (s) => (root.Ziwei && root.Ziwei.huaOf ? root.Ziwei.huaOf(chart, ov, s) :
      (Object.keys(chart.palaces.find((q) => q.stars.includes(s)).sihua).includes(s) ?
        [['本命', chart.palaces.find((q) => q.stars.includes(s)).sihua[s]]] : []));
    const text = (x, y, s, size, color, weight, align, baseline) =>
      ops.push({ t: 'text', x, y, text: s, size, color,
                 weight: weight || 'normal', align: align || 'left',
                 baseline: baseline || 'alphabetic' });

    ops.push({ t: 'fill', color: '#ffffff' });

    const lw = Math.max(1, W / 700);
    // 外框
    line(M, M, M + 4 * cell, M, '#333', lw);
    line(M, M + 4 * cell, M + 4 * cell, M + 4 * cell, '#333', lw);
    line(M, M, M, M + 4 * cell, '#333', lw);
    line(M + 4 * cell, M, M + 4 * cell, M + 4 * cell, '#333', lw);
    // 內部格線（避開中央 2×2 區塊）
    [1, 2, 3].forEach((r) => {
      if (r === 2) {
        line(M, M + r * cell, M + cell, M + r * cell, '#333', lw);
        line(M + 3 * cell, M + r * cell, M + 4 * cell, M + r * cell, '#333', lw);
      } else {
        line(M, M + r * cell, M + 4 * cell, M + r * cell, '#333', lw);
      }
    });
    [1, 2, 3].forEach((c) => {
      if (c === 2) {
        line(M + c * cell, M, M + c * cell, M + cell, '#333', lw);
        line(M + c * cell, M + 3 * cell, M + c * cell, M + 4 * cell, '#333', lw);
      } else {
        line(M + c * cell, M, M + c * cell, M + 4 * cell, '#333', lw);
      }
    });
    // 中央區塊邊界
    line(M + cell, M + cell, M + 3 * cell, M + cell, '#333', lw);
    line(M + cell, M + 3 * cell, M + 3 * cell, M + 3 * cell, '#333', lw);
    line(M + cell, M + cell, M + cell, M + 3 * cell, '#333', lw);
    line(M + 3 * cell, M + cell, M + 3 * cell, M + 3 * cell, '#333', lw);

    // 中央資訊
    const cx = M + cell, cy = M + cell;
    const cw = cell * 2;
    const titleY = cy + cell * 0.30;
    text(cx + cw / 2, titleY, '紫微斗數命盤', W * 0.038, '#111', 'bold', 'center', 'middle');
    text(cx + cw / 2, titleY + W * 0.046,
      gz + '年　' + chart.gender + '命　' + chart.bureau,
      W * 0.025, '#555', 'normal', 'center', 'middle');

    const rows = [
      ['西曆', chart.birthSolar.y + '-' + String(chart.birthSolar.m).padStart(2, '0') + '-' +
        String(chart.birthSolar.d).padStart(2, '0') + '　' + chart.birthTime],
      ['農曆', chart.lunar.year + '年' + (chart.lunar.isLeap ? '閏' : '') +
        chart.lunar.month + '月' + chart.lunar.day + '日'],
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
      text(cx + cw * 0.14, ry, k, W * 0.019, '#999', 'normal', 'left', 'middle');
      text(cx + cw * 0.27, ry, v, W * 0.024, '#222', 'normal', 'left', 'middle');
      ry += W * 0.040;
    });
    // 四化顏色圖例
    let lx = cx + cw * 0.14;
    (ov ? ['本命', '大限', '流年'] : ['本命']).forEach((layer) => {
      const fs = W * 0.016;
      const w = fs * 2.6, h = fs * 1.35;
      rect(lx, ry - h / 2, w, h, LAYER_COLOR[layer]);
      text(lx + w / 2, ry, layer, fs, '#ffffff', 'bold', 'center', 'middle');
      lx += w + fs * 0.6;
    });

    // 十二宮
    chart.palaces.forEach((p, i) => {
      const [c, r] = GRID[i];
      const x0 = M + c * cell, y0 = M + r * cell;
      const x1 = x0 + cell, y1 = y0 + cell;

      text(x1 - W * 0.010, y0 + cell * 0.13, p.name + (p.index === chart.shenIndex ? '・身' : ''),
        W * 0.027, '#111', 'bold', 'right', 'middle');
      if (p.decade) {
        text(x0 + W * 0.010, y0 + cell * 0.12, p.decade[0] + '-' + p.decade[1],
          W * 0.016, '#aaa', 'normal', 'left', 'middle');
      }

      // 星曜（置中），流年／大限層放在下方，避免疊字
      const mains = p.stars.filter((s) => MAIN.has(s));
      const aux = p.stars.filter((s) => !MAIN.has(s));
      let sy = y0 + cell * (mains.length >= 2 ? 0.40 : 0.46);
      mains.forEach((s) => {
        text(x0 + cell / 2, sy, s, W * 0.028, '#111', 'bold', 'center', 'middle');
        // 星名右側：廟旺小字，再接各層四化標籤（以字數估寬，buildOps 不依賴 canvas）
        let bx = x0 + cell / 2 + s.length * W * 0.014 + W * 0.003;
        const b = p.brightness && p.brightness[s];
        if (b) {
          text(bx, sy, b, W * 0.014, '#8a8378', 'normal', 'left', 'middle');
          bx += W * 0.016;
        }
        huaOf(s).forEach(([layer, mk]) => { bx += badge(bx, sy, mk, W * 0.015, LAYER_COLOR[layer]); });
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
              rect(ax, ay - fs * 0.5, bw, fs, LAYER_COLOR[layer]);
              text(ax + bw / 2, ay, mk, fs * 0.8, '#ffffff', 'bold', 'center', 'middle');
            });
            text(ax, ay, s, fs, '#444', 'normal', 'right', 'middle');
            ax -= s.length * fs + fs * 0.6;
          });
        }
      }
      if (!mains.length) {   // 空宮：借對宮主星
        const opp = chart.palaces[(i + 6) % 12].stars.filter((s) => MAIN.has(s));
        text(x0 + cell / 2, y0 + cell * 0.46, '空宮' + (opp.length ? '（借 ' + opp.join('、') + '）' : ''),
          W * 0.017, '#aaa', 'normal', 'center', 'middle');
      }

      if (ov) {
        text(x0 + W * 0.010, y1 - cell * 0.21, '流年 ' + ov.annual.names[i],
          W * 0.017, '#b3121b', 'normal', 'left', 'middle');
        text(x0 + W * 0.010, y1 - cell * 0.09, '大限 ' + ov.decade.names[i],
          W * 0.017, '#14508c', 'normal', 'left', 'middle');
      }
      text(x1 - W * 0.010, y1 - cell * 0.09, p.gan + p.zhi, W * 0.016, '#999', 'normal', 'right', 'middle');
    });

    text(W - M, H - W * 0.024, '紫微斗數　排盤／解讀', W * 0.015, '#c9c3b8', 'normal', 'right', 'middle');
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
        ctx.fillStyle = o.color;
        ctx.fillRect(o.x, o.y, o.w, o.h);
      } else if (o.t === 'text') {
        ctx.fillStyle = o.color;
        ctx.font = (o.weight === 'bold' ? '700 ' : '400 ') + o.size + 'px "PingFang TC","Microsoft JhengHei",sans-serif';
        ctx.textAlign = o.align; ctx.textBaseline = o.baseline;
        ctx.fillText(o.text, o.x, o.y);
      }
    });
  }

  const api = { buildOps, drawTo, GRID };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ShareImage = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
