// mobile/report_ui.js - 完整排盤報告匯出（PWA）：TXT 下載與 PDF 列印、隱私遮罩
// 由 app.js 拆出（T4）：程式原樣搬移，app.js 內部共用的狀態與函式經 create(ctx) 傳入（ctx 為 app.js 的 appCtx）
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiReportUi = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  function create(ctx) {
    // app.js 的狀態與常數（建立時讀取）
    const { MAIN, Z, state } = ctx;
    // app.js 的函式（呼叫時才向 ctx 取，避免載入順序問題）
    const $ = (...a) => ctx.$(...a);
    const escHtml = (...a) => ctx.escHtml(...a);
    const pad = (...a) => ctx.pad(...a);
    const palaceNotes = (...a) => ctx.palaceNotes(...a);
    const pn = (...a) => ctx.pn(...a);
    const printWhenReady = (...a) => ctx.printWhenReady(...a);
    const saveBlob = (...a) => ctx.saveBlob(...a);
    const showSheet = (...a) => ctx.showSheet(...a);
    const store = (...a) => ctx.store(...a);

    // ---------------------------------------------------------- 完整排盤報告匯出（TXT / PDF 列印）
    function buildReportText(privacy) {
      if (!state.chart) return '';
      const chart = state.chart;
      const ov = state.ov;
      const b = state.birth;
      const ZHI = Z.ZHI;
      const GAN = Z.GAN;
      const gz = chart.yearGz || (GAN[chart.yearGan] + ZHI[chart.yearZhi]);

      const lines = [];
      lines.push('======================================================');
      lines.push('         紫微斗數・完整排盤與命格論斷詳批報告');
      lines.push('======================================================');
      lines.push('【命主資料】');
      lines.push('命主姓名：' + (privacy ? '某君（隱私遮罩）' : '當事人'));
      lines.push('出生性別：' + (chart.gender || '男') + '命');
      lines.push('出生西曆：' + (privacy ? '****-**-** ' + chart.birthTime : (b.y + '-' + pad(b.m) + '-' + pad(b.d) + ' ' + chart.birthTime)));
      lines.push('出生農曆：' + gz + '年 ' + (privacy ? '〔生辰隱匿〕' : ((chart.lunar.isLeap ? '閏' : '') + chart.lunar.month + '月' + chart.lunar.day + '日')) + ' ' + ZHI[chart.hourZhi] + '時');
      lines.push('五行局數：' + chart.bureau);
      lines.push('本命命宮：' + ZHI[chart.mingIndex] + '宮　　本命身宮：' + ZHI[chart.shenIndex] + '宮');
      if (window.Shensha) {
        lines.push('命主星曜：' + window.Shensha.mingZhu(chart) + '　　身主星曜：' + window.Shensha.shenZhu(chart));
      }
      const sc = (chart && chart.school) || {};
      const ds = Z.DEFAULT_SCHOOL;
      const extraSchool = [
        sc.wu && sc.wu !== ds.wu ? '戊干【' + sc.wu + '】' : '',
        sc.ren && sc.ren !== ds.ren ? '壬干【' + sc.ren + '】' : '',
        sc.gui && sc.gui !== ds.gui ? '癸干【' + sc.gui + '】' : '',
        sc.yearSwitch && sc.yearSwitch !== ds.yearSwitch ? '換年【' + sc.yearSwitch + '】' : '',
        sc.huoLing && sc.huoLing !== ds.huoLing ? '火鈴【' + sc.huoLing + '】' : '',
        sc.kuiyue && sc.kuiyue !== ds.kuiyue ? '魁鉞【' + sc.kuiyue + '】' : '',
        sc.tianma && sc.tianma !== ds.tianma ? '天馬【' + sc.tianma + '】' : '',
        sc.xiaoxian && sc.xiaoxian !== ds.xiaoxian ? '小限【' + sc.xiaoxian + '】' : '',
        sc.shenshaRule && sc.shenshaRule !== ds.shenshaRule ? '雜曜【' + sc.shenshaRule + '】' : '',
        sc.flowStarLevel && sc.flowStarLevel !== ds.flowStarLevel ? '流曜【' + sc.flowStarLevel + '】' : '',
        sc.brightnessSchool && sc.brightnessSchool !== ds.brightnessSchool ? '亮度【' + sc.brightnessSchool + '】' : '',
        sc.childhood === '??' ? '???????' : '',
        chart.twinOrder >= 3 ? '? ' + chart.twinOrder + ' ????' + sc.multipleBirthPalace + '????????' : '',
        sc.chartMode && sc.chartMode !== ds.chartMode ? '立極【中州' + sc.chartMode + '】' : '',
      ].filter(Boolean);
      lines.push('門派參數：庚干四化【' + chart.geng + '】；晚子時【' + (sc.lateZi || store('ziwei.lateZi') || ds.lateZi) + '】；閏月【' + (sc.leap || store('ziwei.leap') || ds.leap) + '】' + (extraSchool.length ? '；' + extraSchool.join('；') : ''));
      lines.push('------------------------------------------------------');

      lines.push('【本命十二宮詳情】');
      chart.palaces.forEach((p) => {
        const mains = p.stars.filter((s) => MAIN.has(s));
        const aux = p.stars.filter((s) => !MAIN.has(s));
        const pName = p.name.endsWith('宮') ? p.name : (p.name + '宮');
        const huaList = Object.keys(p.sihua || {}).map((s) => s + '化' + p.sihua[s]);
        lines.push('［' + pName + '］（' + p.gan + p.zhi + '）' + (p.decade ? ' 大限：' + p.decade[0] + '–' + p.decade[1] + '歲' : ''));
        lines.push('  ・主星：' + (mains.length ? mains.join('、') : '空宮（借對宮）'));
        if (aux.length) lines.push('  ・吉煞：' + aux.join('、'));
        if (huaList.length) lines.push('  ・生年四化：' + huaList.join('、'));
      });
      lines.push('------------------------------------------------------');

      if (window.ZiweiTools) {
        const laiyin = window.ZiweiTools.laiyinIndex(chart);
        const lp = chart.palaces[laiyin];
        lines.push('【生年四化與來因宮解讀】');
        lines.push('來因宮：' + (lp ? pn(lp.name) + '宮（' + lp.gan + lp.zhi + '）' : '無'));
        lines.push('啟示：' + ((lp && window.ZiweiTools.LAIYIN_MEANING[lp.name]) || '生年天干所在，為一生造化因緣之源頭。'));
        lines.push('------------------------------------------------------');
      }

      if (ov) {
        lines.push('【當前歲運概況】');
        lines.push('流年歲次：' + ov.year + '年（' + ov.annual.gan + ov.annual.zhi + '）');
        lines.push('流年命宮：落本命【' + pn(ov.annual.names[ov.annual.mingIndex]) + '宮】（' + ZHI[ov.annual.mingIndex] + '）');
        lines.push('流年四化：祿【' + ov.annual.sihua['祿'] + '】、權【' + ov.annual.sihua['權'] + '】、科【' + ov.annual.sihua['科'] + '】、忌【' + ov.annual.sihua['忌'] + '】');
        lines.push('大限命宮：落本命【' + pn(ov.decade.names[ov.decade.mingIndex]) + '宮】（' + ZHI[ov.decade.mingIndex] + '）');
        lines.push('------------------------------------------------------');
      }

      const myNotes = palaceNotes();
      if (Object.keys(myNotes).length) {
        lines.push('【我的宮位筆記】');
        Z.PALACE_NAMES.forEach((n) => { if (myNotes[n]) lines.push(pn(n) + (n.endsWith('宮') ? '' : '宮') + '：' + myNotes[n]); });
        lines.push('------------------------------------------------------');
      }

      lines.push('【大耕老師自我覺察建議】');
      lines.push('1. 命盤為心性與環境互動之地圖，非宿命定論。');
      lines.push('2. 化忌落宮為今生功課，知忌避忌、以祿隨喜，自可化險為夷。');
      lines.push('3. 運勢起伏時，依大耕流日與時辰走勢調配步調，方收事半功倍之效。');
      lines.push('======================================================');
      lines.push('匯出時間：' + new Date().toLocaleString());
      lines.push('本報告僅供學習與自我覺察，不構成醫療、法律或投資建議。');

      return lines.join('\n');
    }

    function openExportReportModal() {
      if (!state.chart) return;
      let privacy = false;

      function renderModal() {
        const text = buildReportText(privacy);
        const html = '<h2>📄 多頁完整排盤報告匯出</h2>' +
          '<p class="meta">整合命主生辰、十二宮星曜格局、生年四化、來因宮、當前流年走勢與核心診斷錦囊。</p>' +
          '<label style="display:flex;align-items:center;gap:6px;font-size:calc(12px * var(--fs, 1));cursor:pointer;margin-bottom:10px;">' +
          '  <input type="checkbox" id="repPrivacyCheck"' + (privacy ? ' checked' : '') + '> <b>隱私遮罩</b>（姓名隱匿為某君、生日去日月）' +
          '</label>' +
          '<pre style="max-height:45vh;overflow:auto;background:var(--bg);color:var(--text);border:1px solid var(--line);border-radius:8px;padding:12px;font-family:monospace;font-size:calc(11.5px * var(--fs, 1));line-height:1.5;white-space:pre-wrap;word-break:break-all;margin-bottom:12px;">' +
          escHtml(text) +
          '</pre>' +
          '<div style="display:flex;gap:6px;flex-wrap:wrap;">' +
          '  <button type="button" class="cand" id="repCopyBtn" style="flex:1;padding:10px;font-size:calc(12px * var(--fs, 1));">📋 複製純文字</button>' +
          '  <button type="button" class="cand" id="repSaveTxtBtn" style="flex:1;padding:10px;font-size:calc(12px * var(--fs, 1));">💾 下載 TXT 檔</button>' +
          '  <button type="button" class="go" id="repPrintPdfBtn" style="flex:1;padding:10px;font-size:calc(12px * var(--fs, 1));font-weight:700;">🖨️ 列印／存 PDF</button>' +
          '</div>';

        showSheet(html);

        const pc = $('repPrivacyCheck');
        if (pc) pc.onchange = () => { privacy = pc.checked; renderModal(); };

        const copyBtn = $('repCopyBtn');
        if (copyBtn) {
          copyBtn.onclick = () => {
            if (navigator.clipboard && navigator.clipboard.writeText) {
              navigator.clipboard.writeText(text).then(() => {
                $('hint').textContent = '已複製完整排盤報告到剪貼簿';
              }).catch(() => {});
            }
          };
        }

        const saveTxtBtn = $('repSaveTxtBtn');
        if (saveTxtBtn) {
          saveTxtBtn.onclick = () => {
            const blob = new Blob([text], { type: 'text/plain;charset=utf-8' });
            const name = 'ziwei-report-' + (privacy ? 'anon' : $('date').value) + '.txt';
            saveBlob(blob, name);
          };
        }

        const printPdfBtn = $('repPrintPdfBtn');
        if (printPdfBtn) {
          printPdfBtn.onclick = () => {
            const printWin = window.open('', '_blank');
            if (!printWin) {
              alert('請允許開啟彈跳視窗以進行列印或另存 PDF');
              return;
            }
            printWin.document.write('<!DOCTYPE html><html><head><meta charset="utf-8"><title>紫微斗數排盤報告</title>' +
              '<style>' +
              'body { font-family: "PingFang TC", "Microsoft JhengHei", sans-serif; padding: 24px; color: #222; max-width: 800px; margin: 0 auto; line-height: 1.6; }' +
              'h1 { text-align: center; border-bottom: 2px solid #333; padding-bottom: 8px; font-size: 22px; }' +
              'pre { white-space: pre-wrap; word-break: break-all; font-family: inherit; font-size: 13px; }' +
              '@media print { @page { margin: 1.5cm; } body { padding: 0; } }' +
              '</style></head><body>' +
              '<h1>紫微斗數・命盤詳批報告</h1>' +
              '<pre>' + escHtml(text) + '</pre>' +
              '</body></html>');
            printWin.document.close();
            printWhenReady(printWin);
          };
        }
      }

      renderModal();
    }

    return {
      openExportReportModal,
    };
  }

  return { create };
});
