// mobile/escape.js - 統一的 HTML／屬性跳脫（PWA & Node）
// 所有組 innerHTML 的地方都用這裡的 html()，不要再各自寫一份：
// 以前 7 處各有一份，有的少跳脫單引號（'），放進單引號屬性時會被截斷。
// 必須在其他模組之前載入（index.html 第一個 script 標籤）。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiEscape = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const MAP = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };

  /** 文字或屬性值放進 HTML／SVG 前一律經過這裡；null／undefined 視為空字串 */
  function html(value) {
    return String(value == null ? '' : value).replace(/[&<>"']/g, (c) => MAP[c]);
  }

  return { html };
});
