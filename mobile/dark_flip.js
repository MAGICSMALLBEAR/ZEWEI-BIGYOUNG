// mobile/dark_flip.js - 深色模式換色（同 Flutter dark_adapt.dart dkFlip）；由 app.js 拆出（T4）
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiDarkFlip = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // ---------------------------------------------------------------- 深色模式換色（同 dark_adapt.dart dkFlip）
  // 工具頁 HTML 寫死的淺色系 inline 顏色：深色模式保留色相、亮度反轉（淺底卡片變深底、深色字變淺字）。
  // 已跟著主題的顏色（盤面、配色預覽、色票、飛化總表的四化色）標 data-nodk 或在略過名單裡，不動。
  function dkFlipRgb(r, g, b) {
    r /= 255; g /= 255; b /= 255;
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b);
    let h = 0, s = 0;
    const l = (mx + mn) / 2;
    if (mx !== mn) {
      const d = mx - mn;
      s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
      h = mx === r ? (g - b) / d + (g < b ? 6 : 0) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
      h /= 6;
    }
    const l2 = Math.min(1, Math.max(0, 1 - 0.85 * l));
    const s2 = l2 < 0.3 ? s * 0.55 : s;
    const q = l2 < 0.5 ? l2 * (1 + s2) : l2 + s2 - l2 * s2, p2 = 2 * l2 - q;
    const ch = (t) => {
      if (t < 0) t += 1; if (t > 1) t -= 1;
      const v = t < 1 / 6 ? p2 + (q - p2) * 6 * t : t < 1 / 2 ? q : t < 2 / 3 ? p2 + (q - p2) * (2 / 3 - t) * 6 : p2;
      return Math.round(v * 255);
    };
    return s2 === 0 ? [Math.round(l2 * 255), Math.round(l2 * 255), Math.round(l2 * 255)] : [ch(h + 1 / 3), ch(h), ch(h - 1 / 3)];
  }
  function dkFlipCss(v) {
    return String(v).replace(/#([0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3,4})|rgba?\(([^)]*)\)/g, (m, hex, args) => {
      let r, g, b, a = null;
      if (hex) {
        const x = hex.length <= 4 ? hex.split('').map((c) => c + c).join('') : hex;
        r = parseInt(x.slice(0, 2), 16); g = parseInt(x.slice(2, 4), 16); b = parseInt(x.slice(4, 6), 16);
        if (x.length === 8) a = parseInt(x.slice(6, 8), 16) / 255;
      } else {
        const n = args.split(/[ ,/]+/).filter(Boolean).map(parseFloat);
        if (n.length < 3 || n.some((k) => Number.isNaN(k))) return m;
        [r, g, b] = n; if (n.length > 3) a = n[3];
      }
      if (a === 0) return m;
      const [R, G, B] = dkFlipRgb(r, g, b);
      return a == null ? 'rgb(' + R + ',' + G + ',' + B + ')' : 'rgba(' + R + ',' + G + ',' + B + ',' + a + ')';
    });
  }
  const DK_PROP = /^(color|background(-color|-image)?|border(-(top|right|bottom|left))?(-color)?|outline(-color)?|fill|stroke|text-decoration-color|accent-color)$/i;
  const DK_SKIP = '[data-nodk], #grid, .swatch, .dcell, .dcenter, .pv, .apcard, svg, canvas';
  function dkAdapt(node) {
    if (!node || node.nodeType !== 1 || !document.documentElement.classList.contains('dark')) return;
    const els = node.matches('[style]') ? [node] : [];
    node.querySelectorAll('[style]').forEach((e) => els.push(e));
    els.forEach((el) => {
      if (el.dataset.dk || el.closest(DK_SKIP)) return;
      const st = el.getAttribute('style') || '';
      if (!/#[0-9a-f]{3}|rgb/i.test(st)) return;
      el.dataset.dk = '1';
      el.setAttribute('style', st.replace(/(^|;)(\s*)([a-zA-Z-]+)(\s*:\s*)([^;]*)/g,
        (m, pre, sp, prop, colon, val) => (DK_PROP.test(prop) && !/var\(/.test(val) ? pre + sp + prop + colon + dkFlipCss(val) : m)));
    });
  }
  function dkWatch() {
    if (typeof MutationObserver !== 'function' || !document.body) return;
    const run = () => ['sheetContent', 'modalBody', 'dualView'].forEach((id) => { const el = document.getElementById(id); if (el) dkAdapt(el); });
    new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((n) => dkAdapt(n)))).observe(document.body, { childList: true, subtree: true });
    run();
  }

  return { flipRgb: dkFlipRgb, flipCss: dkFlipCss, adapt: dkAdapt, watch: dkWatch, SKIP: DK_SKIP };
});
