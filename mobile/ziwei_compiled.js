// mobile/ziwei_compiled.js - T3 轉接層：排盤改由 Dart 引擎編譯版（ziwei_dart.js，來源 flutter_app/lib/ziwei.dart）計算，
// 輸出與手寫 ziwei.js 的 chartFromSolar／chartFromLunar 完全相同形狀（由 engine_compiled_test.mjs 逐欄比對）。
//   create(H, engine) → { chartFromSolar, chartFromLunar }：H 為手寫 ziwei.js（僅借用輸入檢查以外不需要）、engine 為 ziweiDartEngine
//   install(H, engine, { lunar }) → 把 H（window.Ziwei）的排盤函式換成編譯版；回傳是否成功
// 第一階段（0.79.0）：瀏覽器載入時自動把 chartFromSolar（畫盤、命盤庫、定盤、時間軸等一次排一張的地方）換成編譯版；
// chartFromLunar（反查尋盤、找同盤型逐日掃描，一次幾萬張）先留手寫版：編譯版每張慢約 7 倍，兩者結果相同可混用。
// 運限、格局、疊宮等仍用手寫版，之後逐步改由 Dart 提供。網址加 ?engine=hand 可改回全用手寫版。
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else {
    const api = factory();
    root.ZiweiCompiled = api;
    const off = /[?&]engine=hand(?:&|$)/.test((root.location && root.location.search) || '');
    if (!off) { try { api.install(root.Ziwei, root.ziweiDartEngine); } catch (e) { /* 載入失敗時維持手寫版 */ } }
  }
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const DATE_ERROR = '生日需為 1600–2600 年內有效日期與時間';
  const TWIN_ERROR = '胎次需為 1–12';

  function create(H, engine) {
    if (typeof engine !== 'function') throw new Error('Dart 排盤引擎（ziwei_dart.js）尚未載入');

    function call(dt, gender, opts, lun) {
      const twinOrder = opts && opts.twinOrder != null ? opts.twinOrder : 1;
      if (!Number.isInteger(twinOrder) || twinOrder < 1 || twinOrder > 12) throw new Error(TWIN_ERROR);
      const req = { y: dt.y, m: dt.m, d: dt.d, h: dt.h, mi: dt.mi || 0, gender, school: opts || {}, twinOrder };
      if (lun) req.lunar = { year: lun.year, month: lun.month, day: lun.day, isLeap: !!lun.isLeap };
      const res = JSON.parse(engine(JSON.stringify(req)));
      if (res.error) throw new Error(res.error);
      const c = res.chart;
      // 與手寫版相同：birthSolar 與 lunar 沿用呼叫端傳入的物件，birthTime 為「時:分」不補零
      return {
        birthSolar: dt, birthTime: dt.h + ':' + (dt.mi || 0),
        gender: c.gender, lunar: lun || c.lunar, yearGan: c.yearGan, yearZhi: c.yearZhi, hourZhi: c.hourZhi,
        mingIndex: c.mingIndex, origMingIndex: c.origMingIndex, shenIndex: c.shenIndex, bureau: c.bureau, ziweiIndex: c.ziweiIndex,
        palaces: c.palaces, dayunDirection: c.dayunDirection, geng: c.geng, school: c.school, twinOrder: c.twinOrder, month: c.month,
      };
    }

    function chartFromSolar(dt, gender, opts) {
      const check = new Date(Date.UTC(dt.y, dt.m - 1, dt.d));
      if (![dt.y, dt.m, dt.d, dt.h, dt.mi || 0].every(Number.isInteger) || dt.y < 1600 || dt.y > 2600 ||
        check.getUTCMonth() !== dt.m - 1 || check.getUTCDate() !== dt.d || dt.h < 0 || dt.h > 23 || (dt.mi || 0) < 0 || (dt.mi || 0) > 59) {
        throw new Error(DATE_ERROR);
      }
      return call(dt, gender, opts, null);
    }

    function chartFromLunar(dt, gender, lun, opts) {
      return call(dt, gender, opts, lun);
    }

    return { chartFromSolar, chartFromLunar };
  }

  /** 把手寫引擎物件的排盤函式換成編譯版（其他模組都讀同一個 window.Ziwei，因此一起生效）；lunar 為 true 時連農曆直排一起換 */
  function install(H, engine, opts) {
    if (!H || typeof engine !== 'function') return false;
    const c = create(H, engine);
    H.chartFromSolar = c.chartFromSolar;
    if (opts && opts.lunar) H.chartFromLunar = c.chartFromLunar;
    H.engine = 'dart';
    return true;
  }

  return { create, install };
});
