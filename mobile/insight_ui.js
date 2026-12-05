// mobile/insight_ui.js - 進階分析介面（PWA）：自訂格局、事件日誌與規則命中率、應期查詢、相似命盤、多人合盤、雙人時間軸
// 由 app.js 拆出（T4）：程式原樣搬移，app.js 內部共用的狀態與函式經 create(ctx) 傳入（ctx 為 app.js 的 appCtx）
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiInsightUi = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  function create(ctx) {
    // app.js 的狀態與常數（建立時讀取）
    const { PR, REL, X, Z, state } = ctx;
    // app.js 的函式（呼叫時才向 ctx 取，避免載入順序問題）
    const $ = (...a) => ctx.$(...a);
    const applyInput = (...a) => ctx.applyInput(...a);
    const chartOfInput = (...a) => ctx.chartOfInput(...a);
    const closeSheet = (...a) => ctx.closeSheet(...a);
    const currentEventOwner = (...a) => ctx.currentEventOwner(...a);
    const draw = (...a) => ctx.draw(...a);
    const dualLabel = (...a) => ctx.dualLabel(...a);
    const escHtml = (...a) => ctx.escHtml(...a);
    const history = (...a) => ctx.history(...a);
    const openDual = (...a) => ctx.openDual(...a);
    const openFlow = (...a) => ctx.openFlow(...a);
    const openRectify = (...a) => ctx.openRectify(...a);
    const opt = (...a) => ctx.opt(...a);
    const organizer = (...a) => ctx.organizer(...a);
    const organizerCore = (...a) => ctx.organizerCore(...a);
    const pn = (...a) => ctx.pn(...a);
    const readSchoolStore = (...a) => ctx.readSchoolStore(...a);
    const saveBlob = (...a) => ctx.saveBlob(...a);
    const savedEntry = (...a) => ctx.savedEntry(...a);
    const showSheet = (...a) => ctx.showSheet(...a);
    const store = (...a) => ctx.store(...a);
    const thisLunarYear = (...a) => ctx.thisLunarYear(...a);

    function readAppExtra() {
      let extra = {};
      try { const v = JSON.parse(store('ziwei.appExtra') || '{}'); if (v && typeof v === 'object' && !Array.isArray(v)) extra = v; } catch (e) {}
      if(Array.isArray(extra.events)) extra.events=extra.events.map(e=>e.id ? e : {...e,id:organizerCore().keyOf('events',e)});
      return extra;
    }
    function writeAppExtra(next) {
      store('ziwei.appExtra', JSON.stringify(next || {}));
    }
    function customPatternState() {
      const s = (readAppExtra().settings || {});
      return {
        rules: Array.isArray(s.customPatterns) ? s.customPatterns : [],
        disabled: Array.isArray(s.disabledPatterns) ? s.disabledPatterns : [],
      };
    }
    function saveCustomPatternState(rules, disabled) {
      const ex = readAppExtra();
      ex.settings = { ...(ex.settings || {}), customPatterns: rules, disabledPatterns: disabled };
      writeAppExtra(ex);
    }
    function effectivePatterns() {
      if (!window.PATTERNS) return null;
      const { rules, disabled } = customPatternState();
      if (!rules.length && !disabled.length) return window.PATTERNS;
      return Z.mergePatternsData(window.PATTERNS, rules, disabled);
    }

    function openCustomPatterns() {
      const base = window.PATTERNS || { groups: {}, patterns: [] };
      const { rules, disabled } = customPatternState();
      const disSet = new Set(disabled);
      const ep = effectivePatterns() || base;
      const hits = state.chart ? Z.findPatterns(state.chart, ep, null, true) : [];
      let html = '<h2>📐 格局規則與自訂判斷式</h2>';
      if (state.chart) {
        html += '<div class="item"><span class="k">目前命盤即時測試（命中 ' + hits.length + ' 條）</span>' +
          (hits.length ? '<div class="chips">' + hits.map((h) => '<span class="chip">' + Z.ZHI[h.index] + ' ' + escHtml(h.name) + '（' + h.kind + (h.borrowed ? '·借星' : '') + '）</span>').join('') + '</div>' : '<span class="meta">此盤未命中格局</span>') + '</div>';
      }
      html += '<div class="row" style="margin:8px 0"><button type="button" id="cpAddBtn" class="go">＋ 新增規則</button>' +
        '<button type="button" id="cpExportBtn" class="mini">匯出 JSON</button>' +
        '<button type="button" id="cpImportBtn" class="mini">匯入 JSON</button></div>';
      html += '<div id="cpEditorBox" style="display:none;margin:10px 0;padding:10px;border:1px solid var(--line);border-radius:10px"></div>';
      html += '<p class="k">自訂規則（' + rules.length + ' 條）</p>';
      html += rules.length
        ? rules.map((r, i) => '<div class="rec"><div style="flex:1"><b>' + escHtml(r.name) + '（' + r.kind + '）</b><br><small>定位 ' + escHtml(r.anchor) + '｜' + escHtml(r.reading) + '</small></div>' +
            '<button type="button" class="mini cp-tog" data-i="' + i + '">' + (r.enabled === false ? '啟用' : '停用') + '</button>' +
            '<button type="button" class="mini cp-del" data-i="' + i + '">刪除</button></div>').join('')
        : '<p class="meta">尚無自訂規則，點上方「新增規則」或複製內建規則建立。</p>';
      html += '<details style="margin-top:12px"><summary><b>內建格局清單（' + base.patterns.length + ' 條）</b></summary>' +
        base.patterns.map((p) => '<div class="rec"><div style="flex:1"><b>' + escHtml(p.name) + '（' + p.kind + '）</b><br><small>' + escHtml(p.reading) + '</small></div>' +
          '<button type="button" class="mini cp-btog" data-id="' + escHtml(p.id) + '">' + (disSet.has(p.id) ? '已停用' : '啟用中') + '</button></div>').join('') + '</details>';
      showSheet(html);

      const openEditor = () => {
        const box = $('cpEditorBox');
        box.style.display = 'block';
        box.innerHTML = '<div class="synform"><input id="cpName" placeholder="格局名稱"><select id="cpKind">' + opt('吉', '吉') + opt('中', '中') + opt('凶', '凶') + '</select>' +
          '<input id="cpAnchor" value="*" placeholder="定位星名或*"></div>' +
          '<div class="synform"><select id="cpLoc">' + [['szz', '三方四正'], ['self', '本宮'], ['opp', '對宮'], ['sanfang', '三合兩宮'], ['flank', '左右夾宮']].map(([k, l]) => opt(k, l)).join('') + '</select>' +
          '<select id="cpMode">' + [['any', '含任一'], ['all', '全含'], ['not_any', '排除不含']].map(([k, l]) => opt(k, l)).join('') + '</select>' +
          '<input id="cpTokens" value="化祿,化權" placeholder="星曜/記號逗號分隔"></div>' +
          '<input id="cpReading" placeholder="格局解讀說明" style="width:100%;margin:4px 0">' +
          '<div class="row"><button type="button" id="cpSaveRule" class="go">儲存規則</button><button type="button" id="cpCancelRule" class="mini">取消</button></div>';
        $('cpCancelRule').onclick = () => { box.style.display = 'none'; };
        $('cpSaveRule').onclick = () => {
          const name = ($('cpName').value || '').trim();
          if (!name) return;
          const toks = ($('cpTokens').value || '').split(/[,，、\s]+/).map((s) => s.trim()).filter(Boolean);
          const loc = $('cpLoc').value;
          const mode = $('cpMode').value;
          const condObj = mode === 'not_any' ? { not: { in: loc, any: toks } } : { in: loc, [mode]: toks };
          const rule = {
            id: 'custom_' + Date.now() % 100000,
            name,
            kind: $('cpKind').value || '吉',
            anchor: ($('cpAnchor').value || '*').trim() || '*',
            cond: [condObj],
            reading: ($('cpReading').value || name).trim(),
            source: { teacher: '自訂規則' },
            custom: true,
          };
          rules.push(rule);
          saveCustomPatternState(rules, disabled);
          openCustomPatterns();
        };
      };

      $('cpAddBtn').onclick = openEditor;
      $('cpExportBtn').onclick = () => {
        const payload = JSON.stringify({ format: 'tw.dageng.ziwei.patterns', version: 1, patterns: rules }, null, 2);
        saveBlob(new Blob([payload], { type: 'application/json' }), 'ziwei-custom-patterns.json');
      };
      $('cpImportBtn').onclick = () => {
        const box = $('cpEditorBox');
        box.style.display = 'block';
        box.innerHTML = '<textarea id="cpImpText" rows="5" style="width:100%" placeholder="貼上規則集 JSON"></textarea>' +
          '<div class="row"><button type="button" id="cpImpGo" class="go">確認匯入</button><button type="button" id="cpImpCancel" class="mini">取消</button></div>';
        $('cpImpCancel').onclick = () => { box.style.display = 'none'; };
        $('cpImpGo').onclick = () => {
          try {
            const parsed = JSON.parse(($('cpImpText').value || '').trim());
            const arr = Array.isArray(parsed) ? parsed : (parsed && parsed.patterns);
            if (!Array.isArray(arr)) throw new Error('格式需為陣列或含 patterns');
            arr.map(Z.normalizeCustomPattern).filter(Boolean).forEach((r) => {
              const idx = rules.findIndex((x) => x.id === r.id);
              if (idx >= 0) rules[idx] = r; else rules.push(r);
            });
            saveCustomPatternState(rules, disabled);
            openCustomPatterns();
          } catch (e) {
            box.insertAdjacentHTML('beforeend', '<p class="err">' + escHtml(e.message) + '</p>');
          }
        };
      };
      document.querySelectorAll('.cp-tog').forEach((b) => {
        b.onclick = () => {
          const idx = Number(b.dataset.i);
          rules[idx].enabled = rules[idx].enabled === false;
          saveCustomPatternState(rules, disabled);
          openCustomPatterns();
        };
      });
      document.querySelectorAll('.cp-del').forEach((b) => {
        b.onclick = () => {
          rules.splice(Number(b.dataset.i), 1);
          saveCustomPatternState(rules, disabled);
          openCustomPatterns();
        };
      });
      document.querySelectorAll('.cp-btog').forEach((b) => {
        b.onclick = () => {
          const id = b.dataset.id;
          if (disSet.has(id)) disSet.delete(id); else disSet.add(id);
          saveCustomPatternState(rules, Array.from(disSet));
          openCustomPatterns();
        };
      });
    }

    function openEventLogModal(tab, reviewYear, focusId) {
      if (!state.chart) return;
      const ex = readAppExtra();
      const events = Array.isArray(ex.events) ? ex.events.slice() : [];
      const archived = state.eventSnapshotOverride;
      const eventChart = state.eventChartOverride || state.chart;
      let ownerInfo = currentEventOwner();
      if (archived) {
        const i = archived.input, aliases = new Set([archived.profile, i.id, [i.date, i.time, i.gender].join('|'), [i.date, i.gender, i.place || ''].join('|')]);
        ownerInfo = { key: archived.profile, matches: (e) => aliases.has(e.profile) };
      }
      const owner = ownerInfo.key;
      const curTab = tab || 'log';
      let rYear = reviewYear || (state.ov ? state.ov.year : new Date().getFullYear());
      const saveEvents = (next) => {
        const curEx = readAppExtra();
        curEx.events = next;
        writeAppExtra(curEx);
      };

      /** 規則命中率（F7 事件回驗閉環，與 App rule_hits.dart 同一套） */
      const ruleHitsHtml = (mine) => {
        const RH = window.ZiweiRuleHits;
        if (!RH) return '<p class="meta">規則命中率模組未載入</p>';
        const all = !!state.ruleHitsAll && !archived;
        const pool = all ? events : mine.map((e) => Object.assign({}, e, { profile: owner }));
        const chartOf = (p) => {
          if (p === owner || ownerInfo.matches({ profile: p })) return eventChart;
          const rec = history().find((i) => i.id === p);
          try { return rec ? chartOfInput(rec) : null; } catch (_) { return null; }
        };
        const rep = RH.report(pool, chartOf, { patData: effectivePatterns() });
        const pct = (x) => (x == null ? '—' : Math.round(x * 100) + '%');
        const chip = (r) => {
          const [t, c] = !r.enough ? ['樣本不足', '#8a8378'] : r.lift == null ? ['無法比較', '#8a8378']
            : r.lift >= 1.2 ? ['比平常高 ×' + r.lift.toFixed(2), '#2e7d32'] : r.lift <= 0.8 ? ['比平常低 ×' + r.lift.toFixed(2), '#b3261e'] : ['和平常差不多', '#6d5d4b'];
          return '<span style="font-size:11px;padding:1px 6px;border:1px solid ' + c + ';color:' + c + ';border-radius:10px;white-space:nowrap">' + t + '</span>';
        };
        const line = (r) => r.enough
          ? '說中 ' + pct(r.hitRate) + '（' + r.fired + '/' + r.applicable + '）・平常年份 ' + pct(r.baseRate)
          : '說中 ' + r.fired + '/' + r.applicable + ' 筆（至少 ' + rep.minSample + ' 筆才列比例）';
        const byId = new Map(rep.events.map((e) => [e.id, e]));
        let h = '<p class="meta">拿事件日誌裡真實發生的事，反查事件那一年各條規則有沒有在事件宮位成立。「平常年份」是同一宮位在前後 ' + rep.window +
          ' 年的成立比例：規則本來就常成立時，說中不代表準；說中比例明顯高於平常，才表示這條規則對你的命例有參考價值。</p>';
        if (!archived) {
          h += '<div class="dsrow"><button type="button" class="pchip' + (all ? '' : ' on') + '" data-rulescope="mine">只看這張盤</button>' +
            '<button type="button" class="pchip' + (all ? ' on' : '') + '" data-rulescope="all">命盤庫全部事件</button></div>';
        }
        if (!rep.events.length) return h + '<p class="meta">還沒有可回驗的事件：事件要填年份、事件宮與吉凶。</p>';
        h += '<h3>依老師（' + rep.events.length + ' 筆事件）</h3>' + rep.teachers.map((t) =>
          '<div class="item"><span class="k">' + escHtml(t.teacher) + '（' + t.rules + ' 條規則，任一條成立就算） ' + chip(t) + '</span><span class="v">' + line(t) + '</span></div>').join('');
        h += '<h3>各條規則</h3>' + rep.rules.map((r) =>
          '<details class="rec" style="display:block"><summary><b>' + escHtml(r.teacher) + '・' + escHtml(r.label) + '</b> ' + chip(r) + '<br><small>' + line(r) + '</small></summary>' +
          (r.eventIds.length ? r.eventIds.map((id) => byId.get(id)).filter(Boolean).map((e) =>
            '<div><small>・' + e.year + (e.month ? ' 農曆' + e.month + '月' : '') + ' ' + escHtml(pn(e.palace)) + '（' + escHtml(e.direction) + '）' + escHtml(e.title) + '</small></div>').join('')
            : '<small class="meta">沒有說中的事件</small>') + '</details>').join('');
        if (rep.skipped.length) h += '<p class="meta">略過 ' + rep.skipped.length + ' 筆：' + escHtml([...new Set(rep.skipped.map((s) => s.reason))].join('、')) + '</p>';
        return h;
      };

      const render = () => {
        const mine = events.filter((e) => ownerInfo.matches(e));
        let html = '<h2>📅 個人事件日誌與年度回顧</h2>' + (archived ? '<p>'+(archived.organizer ? '指定命盤：' : '快照當時命盤：') + escHtml(archived.input.name || archived.input.date) + '</p>' : '') +
          '<div class="row" style="margin-bottom:8px;flex-wrap:wrap">' +
          '<button type="button" id="evTabLog" class="' + (curTab === 'log' ? 'go' : 'mini') + '">事件日誌（' + mine.length + '）</button>' +
          '<button type="button" id="evTabRev" class="' + (curTab === 'rev' ? 'go' : 'mini') + '">年度回顧</button>' +
          '<button type="button" id="evTabRules" class="' + (curTab === 'rules' ? 'go' : 'mini') + '">規則命中率</button>' +
          '<button type="button" id="evToRectifyBtn" class="mini"' + (archived ? ' disabled' : '') + '>🎯 拿本盤事件去定盤</button>' +
          '</div>';
        if (curTab === 'log') {
          html += '<div class="synform"><input id="evTitle" placeholder="事件名稱（如：升職、買房）">' +
            '<input id="evYear" type="number" min="1600" max="2600" value="' + rYear + '" style="width:82px">' +
            '<select id="evMonth">' + opt('', '不指定月') + Array.from({ length: 12 }, (_, k) => opt(k + 1, (k + 1) + '月')).join('') + '</select>' +
            '<select id="evPal">' + Z.PALACE_NAMES.map((p) => opt(p, pn(p))).join('') + '</select>' +
            '<select id="evDir">' + opt('吉', '吉') + opt('凶', '凶') + '</select>' +
            '<button type="button" id="evAddGo" class="go">新增</button></div>';
          const sorted = mine.filter(e => !focusId || e.id===focusId).slice().sort((a, b) => (b.year - a.year) || ((b.month || 0) - (a.month || 0)));
          html += sorted.length
            ? sorted.map((e) => '<div class="rec"><div style="flex:1"><b>[' + escHtml(e.direction) + '·' + escHtml(pn(e.palace)) + '] ' + escHtml(e.title) + '</b><br>' +
                '<small>' + e.year + ' 年' + (e.month ? ' 農曆 ' + e.month + ' 月' : '') + '｜驗證：' + escHtml(e.outcome || '待驗證') + '</small></div>' +
                '<button type="button" class="mini ev-ok" data-id="' + escHtml(e.id || '') + '">應驗</button>' +
                '<button type="button" class="mini ev-no" data-id="' + escHtml(e.id || '') + '">未應驗</button>' +
                '<button type="button" class="mini ev-schedule" data-id="' + escHtml(e.id || '') + '">安排回驗</button>' +
                '<button type="button" class="mini ev-del" data-id="' + escHtml(e.id || '') + '">刪</button></div>').join('')
            : '<p class="meta">尚無事件紀錄，可於上方快速新增。</p>';
        } else if (curTab === 'rules') {
          html += ruleHitsHtml(mine);
        } else {
          const rev = Z.annualReview(eventChart, rYear, mine);
          const hitStr = rev.hitRate == null ? '尚無已驗證事件' : Math.round(rev.hitRate * 100) + '%（' + rev.hitCount + '/' + rev.verifiedCount + '）';
          html += '<div class="row"><button type="button" id="evPrevY" class="mini">◀ ' + (rYear - 1) + '</button>' +
            '<b> ' + rYear + ' 年（虛歲 ' + rev.age + '）</b>' +
            '<button type="button" id="evNextY" class="mini">' + (rYear + 1) + ' ▶</button></div>' +
            '<div class="item"><span class="k">年度總覽（流年命宮：' + escHtml(pn(rev.annualMing)) + '）</span>' +
            '<span class="v">流年祿：' + escHtml(rev.annualLu) + ' ｜ 流年忌：' + escHtml(rev.annualJi) + '</span>' +
            '<span class="v">人工驗證應驗率：<b>' + hitStr + '</b> ｜ 命盤引動吻合：' + rev.alignedCount + ' 件</span></div>';
          rev.months.forEach((m) => {
            html += '<div class="rec" style="display:block"><div><b>' + escHtml(m.label) + '</b>（月命：' + escHtml(pn(m.mingPalace)) +
              '）<br><small>月祿：' + escHtml(m.luStar) + '（' + escHtml(pn(m.luPalace)) + '）｜月忌：' + escHtml(m.jiStar) + '（' + escHtml(pn(m.jiPalace)) + '）</small></div>' +
              m.events.map((er) => '<div class="mean" style="margin-top:4px;padding:4px 8px;border-radius:6px;background:' + (er.matched ? '#e8f5e9' : '#f5f5f5') + '">' +
                '<b>[' + escHtml(er.event.direction) + '·' + escHtml(pn(er.event.palace)) + '] ' + escHtml(er.event.title) + '</b>（' + escHtml(er.event.outcome || '待驗證') + '）' +
                (er.reasons.length ? '<br><small>✓ ' + er.reasons.map(escHtml).join('；') + '</small>' : '') + '</div>').join('') +
              '</div>';
          });
        }
        showSheet(html);
        $('evTabLog').onclick = () => openEventLogModal('log', rYear);
        $('evTabRev').onclick = () => openEventLogModal('rev', rYear);
        $('evTabRules').onclick = () => openEventLogModal('rules', rYear);
        document.querySelectorAll('[data-rulescope]').forEach((b) => {
          b.onclick = () => { state.ruleHitsAll = b.dataset.rulescope === 'all'; openEventLogModal('rules', rYear); };
        });
        if ($('evToRectifyBtn')) $('evToRectifyBtn').onclick = () => { if (!archived) openRectify('events'); };
        if (curTab === 'log') {
          $('evAddGo').onclick = () => {
            const title = ($('evTitle').value || '').trim();
            const year = Number($('evYear').value);
            const mon = Number($('evMonth').value) || undefined;
            if (!title || !year || year < 1600 || year > 2600) return;
            const item = { id: 'ev-' + Date.now(), profile: owner, title, year, palace: $('evPal').value, direction: $('evDir').value, outcome: '待驗證' };
            if (mon) item.month = mon;
            events.push(item);
            saveEvents(events);
            openEventLogModal('log', year);
          };
          document.querySelectorAll('.ev-schedule').forEach(b => { b.onclick=()=>organizer().schedule('events',b.dataset.id); });
          document.querySelectorAll('.ev-ok').forEach((b) => {
            b.onclick = () => { const it = events.find((x) => x.id === b.dataset.id); if (it) { it.outcome = '應驗'; saveEvents(events); openEventLogModal('log', rYear); } };
          });
          document.querySelectorAll('.ev-no').forEach((b) => {
            b.onclick = () => { const it = events.find((x) => x.id === b.dataset.id); if (it) { it.outcome = '未應驗'; saveEvents(events); openEventLogModal('log', rYear); } };
          });
          document.querySelectorAll('.ev-del').forEach((b) => {
            b.onclick = () => { const idx = events.findIndex((x) => x.id === b.dataset.id); if (idx >= 0) { events.splice(idx, 1); saveEvents(events); openEventLogModal('log', rYear); } };
          });
        } else if (curTab === 'rev') {
          $('evPrevY').onclick = () => openEventLogModal('rev', rYear - 1);
          $('evNextY').onclick = () => openEventLogModal('rev', rYear + 1);
        }
      };
      render();
    }

    /** 應期查詢：掃描未來 10 年（120 個流月） */
    function openYingqiModal(opts) {
      if (!state.chart) return;
      opts = opts || {};
      const birthY = (state.chart.birthSolar && state.chart.birthSolar.y) || state.chart.lunar.year;
      let startYear = Math.max(birthY, Math.min(2590, opts.startYear || (state.ov ? state.ov.year : new Date().getFullYear())));
      let targetId = opts.targetId || Z.DEFAULT_YINGQI_TARGETS[0].id;
      let customPalace = opts.customPalace || '夫妻';
      let customDir = opts.customDir || '吉';

      const opt = (v, label, sel) => '<option value="' + escHtml(v) + '"' + (sel ? ' selected' : '') + '>' + escHtml(label) + '</option>';
      const render = () => {
        const scanOpts = targetId === 'custom'
          ? { startYear, customPalace, customDirection: customDir }
          : { startYear, target: Z.DEFAULT_YINGQI_TARGETS.find((t) => t.id === targetId) || Z.DEFAULT_YINGQI_TARGETS[0] };
        const rep = Z.scanYingqi(state.chart, scanOpts);
        const isBad = rep.direction === '凶';
        const targetDesc = targetId === 'custom'
          ? '自訂目標宮位「' + pn(customPalace) + '」之' + (isBad ? '化忌避險' : '化祿／權科吉利') + '引動'
          : (Z.DEFAULT_YINGQI_TARGETS.find((t) => t.id === targetId) || {}).description || '';

        let html = '<h2>🔮 應期查詢（未來 10 年掃描）</h2>' +
          '<div class="row" style="margin-bottom:8px;align-items:center">' +
          '<button type="button" id="yqPrevY" class="mini">◀ 前一年</button>' +
          '<b>' + startYear + ' – ' + (startYear + 9) + '（10 年 120 月）</b>' +
          '<button type="button" id="yqNextY" class="mini">後一年 ▶</button></div>' +
          '<div class="synform">' +
          '<select id="yqTarget">' +
          Z.DEFAULT_YINGQI_TARGETS.map((t) => opt(t.id, t.label, t.id === targetId)).join('') +
          opt('custom', '自訂宮位', targetId === 'custom') + '</select>';
        if (targetId === 'custom') {
          html += '<select id="yqPal">' + Z.PALACE_NAMES.map((p) => opt(p, pn(p), p === customPalace)).join('') + '</select>' +
            '<select id="yqDir">' + opt('吉', '看祿／權／科（吉）', customDir === '吉') + opt('凶', '看忌／避險（凶）', customDir === '凶') + '</select>';
        }
        html += '</div><p class="meta">' + escHtml(targetDesc) + '</p>' +
          '<h3>年度最佳月份概覽</h3><div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:10px">' +
          rep.yearlyBest.map((h) => '<span class="pill" style="padding:4px 8px;border:1px solid #d4cfc3;border-radius:8px;font-size:12px"><b>' +
            h.year + '·' + h.month + '月</b>（' + h.age + '歲）' + h.score + '分</span>').join('') +
          '</div><h3>最強應期月排行（前 ' + rep.topMonths.length + ' 名）</h3>' +
          rep.topMonths.map((h, i) => '<div class="rec" style="flex-direction:column;align-items:flex-start">' +
            '<div class="row" style="width:100%;justify-content:space-between;align-items:center">' +
            '<b>#' + (i + 1) + ' ' + h.year + ' 年 農曆 ' + h.month + ' 月（' + h.age + ' 歲｜' + escHtml(h.monthLabel) + '）</b>' +
            '<span><b style="color:' + (isBad ? '#b22222' : '#1b7f4b') + '">' + h.score + ' 分</b> ' +
            '<button type="button" class="mini yq-jump" data-y="' + h.year + '" data-m="' + h.month + '">跳至此流月</button></span></div>' +
            '<div style="font-size:12.5px;margin-top:4px">' + h.evidence.map((e) => '• ' + escHtml(e)).join('<br>') +
            (h.caution ? '<br><span style="color:#a15c00">⚠ ' + escHtml(h.caution) + '</span>' : '') + '</div></div>').join('');
        showSheet(html);
        $('yqPrevY').onclick = () => { if (startYear > birthY) { startYear--; render(); } };
        $('yqNextY').onclick = () => { if (startYear < 2590) { startYear++; render(); } };
        $('yqTarget').onchange = () => { targetId = $('yqTarget').value; render(); };
        if ($('yqPal')) $('yqPal').onchange = () => { customPalace = $('yqPal').value; render(); };
        if ($('yqDir')) $('yqDir').onchange = () => { customDir = $('yqDir').value; render(); };
        document.querySelectorAll('.yq-jump').forEach((b) => {
          b.onclick = () => {
            const y = +b.dataset.y;
            const m = +b.dataset.m;
            if ($('year')) $('year').value = y;
            draw();
            openFlow({ month: m, leap: false, day: 1, hour: state.chart.hourZhi });
          };
        });
      };
      render();
    }

    /** 相似命盤比對：同命宮主星、同格局、同大限走向與事件交叉對照 */
    function openSimilarModal() {
      if (!state.chart) return;
      const ex = readAppExtra();
      const records = history().concat(Array.isArray(ex.partners) ? ex.partners : []);
      const events = Array.isArray(ex.events) ? ex.events : [];
      const curKey = ($('date').value || '') + '|' + ($('time').value || '') + '|' + $('gender').value;
      const allMatches = Z.compareSimilarCharts(state.chart, records, {
        patterns: effectivePatterns(),
        events,
        excludeKey: curKey,
      });
      let filterMode = 'all';
      let query = '';

      const render = () => {
        const q = query.trim().toLowerCase();
        const filtered = allMatches.filter((m) => {
          if (filterMode === 'star' && !m.sharedMingStars.length) return false;
          if (filterMode === 'pat' && !m.sharedPatterns.length) return false;
          if (filterMode === 'flow' && !m.sameDayunFlow) return false;
          if (filterMode === 'ev' && !m.events.length) return false;
          if (!q) return true;
          const hay = [m.label, m.mingStars.join(' '), m.sharedPatterns.join(' '), m.record.notes || '', (m.record.tags || []).join(' ')].join(' ').toLowerCase();
          return hay.includes(q);
        });

        const ownMing = state.chart.palaces[state.chart.mingIndex].stars.filter((s) => Z.MAIN_STARS.includes(s));
        const baseMing = ownMing.length ? ownMing : Z.borrowedStars(state.chart, state.chart.mingIndex).filter((s) => Z.MAIN_STARS.includes(s));
        const chip = (id, text) => '<button type="button" class="chip' + (filterMode === id ? ' on' : '') + '" data-simf="' + id + '">' + text + '</button>';
        let html = '<h2>🧬 相似命盤比對</h2>' +
          '<p class="meta">基準盤：命宮' + Z.ZHI[state.chart.mingIndex] + '（' + (baseMing.join('、') || '空宮') + '）｜' +
          state.chart.bureau + '｜大限' + (state.chart.dayunDirection === 1 ? '順行' : '逆行') + '</p>' +
          '<div class="synform"><input id="simQuery" value="' + escHtml(query) + '" placeholder="搜尋姓名、主星、格局、筆記或標籤"></div>' +
          '<div class="synform">' + chip('all', '全部（' + allMatches.length + '）') + chip('star', '同命宮主星') +
          chip('pat', '同格局') + chip('flow', '同大限走向') + chip('ev', '有事件經歷') + '</div>';

        if (!filtered.length) {
          html += '<p class="meta">' + (allMatches.length ? '此篩選條件下無相符命盤。' : '命盤庫中尚無結構相似的命盤，可多儲存幾張命盤紀錄後再比對。') + '</p>';
        } else {
          html += filtered.map((m, idx) => '<div class="rec" style="flex-direction:column;align-items:flex-start">' +
            '<div class="row" style="width:100%;justify-content:space-between;align-items:center">' +
            '<b>' + escHtml(m.label) + '</b>' +
            '<span><b style="color:#1b7f4b">相似度 ' + m.score + '%</b> ' +
            '<button type="button" class="mini sim-load" data-idx="' + idx + '">載入此盤</button></span></div>' +
            '<small>' + escHtml(m.record.date + ' ' + m.record.time + '（' + m.record.gender + '）｜命宮' + Z.ZHI[m.chart.mingIndex] + ' ' + (m.mingStars.join('、') || '空宮')) + '</small>' +
            '<div style="font-size:12px;margin-top:4px">' + m.reasons.map((r) => '• ' + escHtml(r)).join('<br>') + '</div>' +
            (m.record.notes ? '<div style="font-size:12px;color:#555;margin-top:4px">筆記：' + escHtml(m.record.notes) + '</div>' : '') +
            (m.events.length ? '<div style="font-size:12px;background:#f7f4ee;padding:6px 8px;border-radius:6px;width:100%;margin-top:6px"><b>交叉對照經歷（' + m.events.length + ' 筆）：</b><br>' +
              m.events.slice(0, 5).map((e) => '• ' + e.year + '年' + (e.month ? e.month + '月 ' : ' ') + '[' + (e.direction || '吉') + '·' + pn(e.palace || '') + '] ' + escHtml(e.title || '') + '（' + escHtml(e.outcome || '待驗證') + '）').join('<br>') + '</div>' : '') +
            '</div>').join('');
        }
        showSheet(html);
        $('simQuery').oninput = () => { query = $('simQuery').value; render(); };
        document.querySelectorAll('[data-simf]').forEach((b) => { b.onclick = () => { filterMode = b.dataset.simf; render(); }; });
        document.querySelectorAll('.sim-load').forEach((b) => {
          b.onclick = () => { const m = filtered[+b.dataset.idx]; if (m) applyInput(m.record); };
        });
      };
      render();
    }

    /** 多人關係圖：三人以上兩兩合盤矩陣與雙向太歲入卦 */
    function openGroupSynastryModal() {
      const ex = readAppExtra();
      const saved = history().concat(Array.isArray(ex.partners) ? ex.partners : []);
      const toMember = (rec) => {
        if (!rec || !rec.date || !rec.time || !rec.gender) return null;
        const d = String(rec.date).split('-').map(Number);
        const t = String(rec.time).split(':').map(Number);
        if (d.length !== 3 || t.length < 2 || d.some(Number.isNaN) || t.some(Number.isNaN)) return null;
        const birth = { y: d[0], m: d[1], d: d[2], h: t[0], mi: t[1] };
        const school = rec.school ? Z.schoolFrom(rec.school) : readSchoolStore();
        const chart = Z.chartFromSolar(birth, rec.gender, Object.assign({}, school, { twinOrder: rec.twinOrder || ((rec.twin || 1)) }));
        const label = (rec.name && String(rec.name).trim()) || (rec.date + '(' + rec.gender + ')');
        return { id: rec.id || (rec.date + '|' + rec.time + '|' + rec.gender), label, date: rec.date, time: rec.time, gender: rec.gender, birth, chart };
      };

      const members = [];
      if (state.chart) {
        const m = toMember({ id: 'current', name: '目前命盤', date: $('date').value, time: $('time').value, gender: $('gender').value, school: readSchoolStore(), twinOrder: state.twin || 1 });
        if (m) members.push(m);
      }
      saved.forEach((rec) => {
        if (members.length >= 4) return;
        const m = toMember(rec);
        if (m && !members.some((x) => x.id === m.id)) members.push(m);
      });

      let selectedPair = null; // [i, j]
      let tab = 'matrix'; // 'matrix' | 'network'
      let relType = 'general';
      let netPalace = '生年';
      let netLayer = '本命';
      let netYear = Number($('year').value) || thisLunarYear();
      let focusNode = null;

      const netSvg = (net) => {
        const n = members.length, size = 300, cx = 150, cy = 150, rad = 104, nodeR = 20;
        const pts = members.map((_, i) => {
          const ang = -Math.PI / 2 + i * 2 * Math.PI / n;
          return [cx + Math.cos(ang) * rad, cy + Math.sin(ang) * rad];
        });
        const pairSeq = {};
        const arrows = [];
        net.edges.forEach((e) => {
          const k = e.from + '>' + e.to, seq = pairSeq[k] || 0;
          pairSeq[k] = seq + 1;
          const [x1, y1] = pts[e.from], [x2, y2] = pts[e.to];
          const dx = x2 - x1, dy = y2 - y1, dist = Math.hypot(dx, dy) || 1;
          const ux = dx / dist, uy = dy / dist, px = -uy, py = ux;
          const curve = 14 + seq * 9;
          const sx = x1 + ux * nodeR, sy = y1 + uy * nodeR;
          const ex2 = x2 - ux * nodeR, ey2 = y2 - uy * nodeR;
          const mx = (sx + ex2) / 2 + px * curve, my = (sy + ey2) / 2 + py * curve;
          const active = focusNode == null || e.from === focusNode || e.to === focusNode;
          const col = e.hua === '祿' ? '#1b7f3a' : '#b71c1c';
          const op = active ? '0.88' : '0.16';
          const dash = e.clash ? ' stroke-dasharray="5,4"' : '';
          const tdx = ex2 - mx, tdy = ey2 - my, td = Math.hypot(tdx, tdy) || 1;
          const tux = tdx / td, tuy = tdy / td, tpx = -tuy, tpy = tux;
          const ax1 = (ex2 - tux * 7 + tpx * 3.5).toFixed(1), ay1 = (ey2 - tuy * 7 + tpy * 3.5).toFixed(1);
          const ax2 = (ex2 - tux * 7 - tpx * 3.5).toFixed(1), ay2 = (ey2 - tuy * 7 - tpy * 3.5).toFixed(1);
          arrows.push('<path d="M' + sx.toFixed(1) + ',' + sy.toFixed(1) + ' Q' + mx.toFixed(1) + ',' + my.toFixed(1) + ' ' + ex2.toFixed(1) + ',' + ey2.toFixed(1) +
            '" fill="none" stroke="' + col + '" stroke-width="' + (active ? 1.8 : 1) + '" opacity="' + op + '"' + dash + '/>' +
            '<polygon points="' + ex2.toFixed(1) + ',' + ey2.toFixed(1) + ' ' + ax1 + ',' + ay1 + ' ' + ax2 + ',' + ay2 + '" fill="' + col + '" opacity="' + op + '"/>');
        });
        const nodes = members.map((m, i) => {
          const [x, y] = pts[i], on = focusNode === i;
          return '<g class="grp-node" data-i="' + i + '" style="cursor:pointer">' +
            '<circle cx="' + x.toFixed(1) + '" cy="' + y.toFixed(1) + '" r="' + nodeR + '" fill="' + (on ? '#6b3fa0' : '#efe6d8') + '" stroke="#6b3fa0" stroke-width="' + (on ? 2.6 : 1.3) + '"/>' +
            '<text x="' + x.toFixed(1) + '" y="' + (y + 4).toFixed(1) + '" text-anchor="middle" font-size="10.5" font-weight="700" fill="' + (on ? '#fff' : '#2d241c') + '">' +
            escHtml(Array.from(m.label).slice(0, 3).join('')) + '</text></g>';
        }).join('');
        return '<svg viewBox="0 0 300 300" style="width:100%;max-width:320px;display:block;margin:6px auto">' + arrows.join('') + nodes + '</svg>' +
          '<div style="text-align:center;font-size:11.5px;margin-bottom:8px"><span style="color:#1b7f3a;font-weight:700">━ 化祿</span>　<span style="color:#b71c1c;font-weight:700">━ 化忌</span>　<span style="color:#b71c1c;font-weight:700">┄ 忌沖</span></div>';
      };

      const render = () => {
        const candidates = saved.map(toMember).filter((m) => m && !members.some((x) => x.id === m.id));
        let html = '<h2>🕸 多人關係圖</h2>' +
          '<div class="dsrow"><button type="button" id="grpTabMatrix" class="pchip' + (tab === 'matrix' ? ' on' : '') + '" data-grptab="matrix">評分矩陣</button>' +
          '<button type="button" id="grpTabNetwork" class="pchip' + (tab === 'network' ? ' on' : '') + '" data-grptab="network">祿忌流向圖</button></div>' +
          '<div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:8px">' +
          members.map((m, idx) => '<span class="pill" style="padding:4px 8px;border:1px solid #c9bfa9;border-radius:12px;font-size:12px">' +
            (idx + 1) + '. ' + escHtml(m.label) +
            (members.length > 1 ? ' <button type="button" class="mini grp-rm" data-i="' + idx + '" style="padding:0 4px">✕</button>' : '') +
            '</span>').join('') +
          '</div>' +
          '<div class="synform">' +
          (candidates.length
            ? '<select id="grpPick">' + candidates.map((c, idx) => '<option value="' + idx + '">' + escHtml(c.label + '（' + c.date + ' ' + c.gender + '）') + '</option>').join('') + '</select><button type="button" id="grpAddPick" class="mini">從命盤庫加入</button>'
            : '') +
          '</div>' +
          '<div class="synform">' +
          '<input id="grpName" placeholder="成員稱謂" style="width:96px">' +
          '<input id="grpDate" type="date" value="1992-06-15">' +
          '<input id="grpTime" type="time" value="10:00">' +
          '<select id="grpGender"><option value="女">女</option><option value="男">男</option></select>' +
          '<button type="button" id="grpAddManual" class="go">新增成員</button></div>' +
          (REL ? '<div class="dsrow" style="margin-top:6px"><span class="meta">關係類型：</span>' +
            REL.RELATION_TYPES.map((t) => '<button type="button" class="pchip' + (t.id === relType ? ' on' : '') + '" data-grptype="' + t.id + '">' + escHtml(t.label) + '</button>').join('') + '</div>' : '');

        if (tab === 'matrix') {
          if (members.length < 3) {
            html += '<p class="meta">目前已選 ' + members.length + ' 人；請至少加入 3 位成員（如家人或團隊夥伴）即可產生關係矩陣。</p>';
          } else {
            const mat = X.buildGroupMatrix(members, relType);
            html += '<p class="meta">團體平均契合度：<b>' + mat.averageScore + ' 分</b>' +
              (mat.bestPair ? '｜最佳默契：<b>' + escHtml(members[mat.bestPair.i].label + ' ↔ ' + members[mat.bestPair.j].label) + '</b>（' + mat.bestPair.mutualScore + '分）' : '') +
              (mat.cautionPair && mat.cautionPair !== mat.bestPair ? '｜磨合留意：<b>' + escHtml(members[mat.cautionPair.i].label + ' ↔ ' + members[mat.cautionPair.j].label) + '</b>（' + mat.cautionPair.mutualScore + '分）' : '') +
              '<br>橫列為主（我方）、直欄為客（對方入我方盤）；點擊格子看「雙向太歲入卦」。</p>';
            html += '<div style="overflow-x:auto"><table class="flow"><tr><th>主＼客</th>' +
              members.map((m) => '<th>' + escHtml(m.label) + '</th>').join('') + '</tr>' +
              members.map((rowM, i) => '<tr><th>' + escHtml(rowM.label) + '</th>' +
                members.map((colM, j) => {
                  if (i === j) return '<td style="text-align:center;color:#999">—</td>';
                  const cell = mat.cells[i][j];
                  const bg = cell.score >= 80 ? '#e8f5e9' : (cell.score >= 68 ? '#e3f2fd' : (cell.score >= 55 ? '#fff8e1' : '#ffebee'));
                  return '<td class="grp-cell" data-i="' + i + '" data-j="' + j + '" style="cursor:pointer;background:' + bg + ';text-align:center">' +
                    '<b>' + cell.score + '分</b><br><small>' + cell.tier + '・入' + pn(cell.synastry.palace) + '</small></td>';
                }).join('') + '</tr>').join('') +
              '</table></div>';

            if (selectedPair) {
              const [si, sj] = selectedPair;
              const a = mat.cells[si] && mat.cells[si][sj];
              const b = mat.cells[sj] && mat.cells[sj][si];
              if (a && b) {
                const side = (p) => '<div class="rec" style="flex-direction:column;align-items:flex-start">' +
                  '<b>' + escHtml(p.to.label + ' 入 ' + p.from.label + ' 盤（' + p.score + '分 · ' + p.tier + '）') + '</b>' +
                  '<small>以對方【' + p.synastry.level + '柱 ' + p.synastry.gan + p.synastry.zhi + '】入我方【' + pn(p.synastry.palace) + '】</small>' +
                  '<div style="font-size:12px;margin-top:4px">' + p.synastry.sihua.map(([h, s, pl]) => '化' + h + '(' + s + ')→' + (pl ? pn(pl) : '—')).join('　') + '</div></div>';
                html += '<h3>雙向太歲入卦：' + escHtml(members[si].label + ' ↔ ' + members[sj].label) + '</h3>' + side(a) + side(b);
                const gDeep = X.synastryDeep(members[si].chart, members[sj].chart, Number($('year').value) || new Date().getFullYear());
                html += '<div class="rec" style="flex-direction:column;align-items:flex-start">' +
                  '<b>進階合盤（綜合 ' + gDeep.compositeScore + ' 分）</b>' +
                  '<small>主星配對：' + escHtml(gDeep.starMatch.summary) + '</small>' +
                  '<small>大限同步：' + escHtml(gDeep.decadeSync.note) + '</small>' +
                  ([...gDeep.aCrossHighlights.slice(0, 3), ...gDeep.bCrossHighlights.slice(0, 3)].map((h) => '<div style="font-size:11.5px">・' + escHtml(h) + '</div>').join('')) +
                  '</div>';
              }
            }
          }
        } else if (REL) {
          html += '<div class="synform" style="margin-top:6px"><label>來源 <select id="grpNetPalace">' +
            '<option value="生年"' + (netPalace === '生年' ? ' selected' : '') + '>生年（太歲入卦）</option>' +
            Z.PALACE_NAMES.map((p) => '<option value="' + p + '"' + (netPalace === p ? ' selected' : '') + '>' + escHtml(pn(p)) + '</option>').join('') +
            '</select></label>' +
            (netPalace !== '生年' ? '<label>層 <select id="grpNetLayer">' + REL.LAYERS.map((l) => '<option value="' + l + '"' + (netLayer === l ? ' selected' : '') + '>' + l + '</option>').join('') + '</select></label>' : '') +
            (netPalace !== '生年' && netLayer !== '本命' ? '<button type="button" class="mini" id="grpNetPrev">‹</button><b>' + netYear + '</b><button type="button" class="mini" id="grpNetNext">›</button>' : '') +
            '</div>';
          if (members.length < 2) {
            html += '<p class="meta">請至少加入 2 位成員即可繪製祿忌流向圖。</p>';
          } else {
            const net = REL.groupNetwork(members, { type: relType, palace: netPalace, layer: netLayer, year: netYear });
            const shownEdges = focusNode == null ? net.edges : net.edges.filter((e) => e.from === focusNode || e.to === focusNode);
            html += '<p class="meta">看重宮位：' + escHtml(REL.typeOf(relType).palaces.map(pn).join('、')) + '。點節點或統計列篩選。</p>' +
              netSvg(net) +
              (net.notes.length ? '<div class="rec" style="flex-direction:column;align-items:flex-start"><b>流向重點</b>' + net.notes.map((n) => '<div>・' + escHtml(n) + '</div>').join('') + '</div>' : '') +
              '<div class="rec" style="flex-direction:column;align-items:flex-start"><b>個人祿忌收支統計</b>' +
              net.stats.map((s, idx) => '<div class="grp-stat" data-i="' + idx + '" style="cursor:pointer;width:100%;padding:2px 0' + (focusNode === idx ? ';font-weight:700' : '') + '">' +
                escHtml(s.label) + '：出祿 ' + s.luOut + ' · 入祿 ' + s.luIn + ' ／ 出忌 ' + s.jiOut + ' · 入忌 ' + s.jiIn + '</div>').join('') + '</div>' +
              '<div class="rec" style="flex-direction:column;align-items:flex-start"><b>團隊組成（星系格分布）</b>' +
              '<div><b>' + escHtml(net.team.summary) + '</b></div>' +
              '<small>' + Object.entries(net.team.counts).map(([k, v]) => k + ' ' + v + ' 人').join('　') + '</small>' +
              net.team.members.map((m) => '<div>・' + escHtml(m.label + '：' + m.system + '（' + m.family + '）') + '</div>').join('') + '</div>' +
              '<div class="rec" style="flex-direction:column;align-items:flex-start"><b>' +
              (focusNode == null ? '全部流向（' + shownEdges.length + ' 條）' : escHtml(members[focusNode].label) + ' 相關流向（' + shownEdges.length + ' 條）') + '</b>' +
              (shownEdges.length ? shownEdges.map((e) => '<div style="font-size:12px;color:' + (e.hua === '祿' ? '#1b7f3a' : '#b71c1c') + '">' +
                escHtml(members[e.from].label + ' → ' + members[e.to].label + '：化' + e.hua + '（' + e.star + '）' + (e.clash ? '沖' : '入') + pn(e.toPalace)) + '</div>').join('') : '<small>沒有符合條件的祿忌流向。</small>') +
              '</div>';
          }
        }

        showSheet(html);
        if ($('grpTabMatrix')) $('grpTabMatrix').onclick = () => { tab = 'matrix'; render(); };
        if ($('grpTabNetwork')) $('grpTabNetwork').onclick = () => { tab = 'network'; render(); };
        document.querySelectorAll('[data-grptab]').forEach((b) => {
          b.onclick = () => { tab = b.dataset.grptab; render(); };
        });
        document.querySelectorAll('[data-grptype]').forEach((b) => {
          b.onclick = () => { relType = b.dataset.grptype; render(); };
        });
        if ($('grpNetPalace')) $('grpNetPalace').onchange = () => { netPalace = $('grpNetPalace').value; render(); };
        if ($('grpNetLayer')) $('grpNetLayer').onchange = () => { netLayer = $('grpNetLayer').value; render(); };
        if ($('grpNetPrev')) $('grpNetPrev').onclick = () => { netYear--; render(); };
        if ($('grpNetNext')) $('grpNetNext').onclick = () => { netYear++; render(); };
        document.querySelectorAll('.grp-node, .grp-stat').forEach((el) => {
          el.onclick = () => { const i = +el.dataset.i; focusNode = focusNode === i ? null : i; render(); };
        });
        document.querySelectorAll('.grp-rm').forEach((b) => {
          b.onclick = () => { members.splice(+b.dataset.i, 1); selectedPair = null; focusNode = null; render(); };
        });
        if ($('grpAddPick')) {
          $('grpAddPick').onclick = () => {
            const c = candidates[+$('grpPick').value];
            if (c) { members.push(c); render(); }
          };
        }
        $('grpAddManual').onclick = () => {
          const m = toMember({
            id: 'manual-' + Date.now(),
            name: $('grpName').value.trim(),
            date: $('grpDate').value,
            time: $('grpTime').value,
            gender: $('grpGender').value,
          });
          if (m) { members.push(m); render(); }
        };
        document.querySelectorAll('.grp-cell').forEach((td) => {
          td.onclick = () => { selectedPair = [+td.dataset.i, +td.dataset.j]; render(); };
        });
      };
      render();
    }

    /** 雙人時間軸：疊合兩人流年運勢曲線、標記重點年份，點擊某年可直接開雙人看盤（0.59.0） */
    function openPairTimeline() {
      if (!state.chart || !REL) return;
      const hist = history();
      const saved = savedEntry();
      const baseYear = state.ov ? state.ov.year : thisLunarYear();
      let left = { name: (saved && saved.name) || '目前命盤', chart: state.chart, record: saved || null };
      let right = null;
      if (hist.length) {
        const cand = hist.find((r) => !saved || REL.memberKey(r) !== REL.memberKey(saved)) || hist[0];
        try {
          const c = chartOfInput(cand);
          if (c) right = { name: dualLabel(cand), chart: c, record: cand };
        } catch (e) { /* ignore */ }
      }
      let relType = right ? REL.relationTypeOf((right.record && right.record.relationship) || '') : 'general';
      let startY = baseYear - 5, endY = baseYear + 15, selY = baseYear;

      const chartSvg = (years) => {
        const W = 520, H = 190, padL = 28, padR = 12, padT = 12, padB = 24;
        const w = W - padL - padR, h = H - padT - padB;
        const xAt = (i) => padL + (years.length <= 1 ? w / 2 : w * i / (years.length - 1));
        const yAt = (s) => padT + h * (1 - Math.max(0, Math.min(1, (s - 35) / 60)));
        const grid = [40, 60, 80].map((s) => {
          const y = yAt(s).toFixed(1);
          return '<line x1="' + padL + '" y1="' + y + '" x2="' + (padL + w) + '" y2="' + y + '" stroke="#ccc" stroke-width="0.7"/>' +
            '<text x="4" y="' + (+y + 3) + '" font-size="9" fill="#888">' + s + '</text>';
        }).join('');
        const pathFor = (key, col) => {
          let d = '', open = false;
          years.forEach((r, i) => {
            if (r[key] == null) { open = false; return; }
            d += (open ? ' L' : ' M') + xAt(i).toFixed(1) + ',' + yAt(r[key]).toFixed(1);
            open = true;
          });
          return d ? '<path d="' + d + '" fill="none" stroke="' + col + '" stroke-width="2"/>' : '';
        };
        const selIdx = years.findIndex((r) => r.year === selY);
        const selLine = selIdx >= 0 ? '<line x1="' + xAt(selIdx).toFixed(1) + '" y1="' + padT + '" x2="' + xAt(selIdx).toFixed(1) + '" y2="' + (padT + h) + '" stroke="#888" stroke-width="1"/>' : '';
        const dots = years.map((r, i) => {
          const x = xAt(i).toFixed(1);
          const mk = r.marks.length ? '<circle cx="' + x + '" cy="' + (padT + h - 4) + '" r="3.2" fill="#b71c1c"/>' : '';
          const lbl = (i % 5 === 0 || i === years.length - 1) ? '<text x="' + x + '" y="' + (padT + h + 14) + '" text-anchor="middle" font-size="9" fill="#888">' + r.year + '</text>' : '';
          const hit = '<rect class="pt-yr" data-y="' + r.year + '" x="' + (+x - 10) + '" y="' + padT + '" width="20" height="' + (h + 16) + '" fill="transparent" style="cursor:pointer"/>';
          return mk + lbl + hit;
        }).join('');
        return '<svg viewBox="0 0 ' + W + ' ' + H + '" style="width:100%;height:auto;display:block">' + grid + selLine + pathFor('scoreA', '#1e5b94') + pathFor('scoreB', '#b45309') + dots + '</svg>';
      };

      const render = () => {
        const pickOpts = hist.map((r, i) => '<option value="' + i + '">' + escHtml(dualLabel(r) + '（' + r.date + '）') + '</option>').join('');
        let html = '<h2>📈 雙人時間軸</h2>' +
          '<div class="synform"><label>A：<b>' + escHtml(left.name) + '</b> <select id="ptPickA"><option value="">換人…</option>' + pickOpts + '</select></label>' +
          '<label>B：<b>' + escHtml(right ? right.name : '未選擇') + '</b> <select id="ptPickB"><option value="">' + (right ? '換人…' : '選擇對象…') + '</option>' + pickOpts + '</select></label></div>' +
          '<div class="dsrow"><span class="meta">關係類型：</span>' +
          REL.RELATION_TYPES.map((t) => '<button type="button" class="pchip' + (t.id === relType ? ' on' : '') + '" data-pttype="' + t.id + '">' + escHtml(t.label) + '</button>').join('') + '</div>' +
          '<div class="dsrow"><button type="button" class="mini" id="ptPrev10">◀ 前 10 年</button><b>' + startY + ' – ' + endY + ' 年</b>' +
          '<button type="button" class="mini" id="ptNext10">後 10 年 ▶</button>' +
          '<button type="button" class="mini" id="ptReset">今年前後</button></div>';

        if (!right) {
          html += '<p class="meta">請先選擇對象命盤（從上方選單挑選，命盤庫需有已存命盤）。</p>';
        } else {
          const tl = REL.pairTimeline(left.chart, right.chart, startY, endY, { type: relType });
          const selRow = tl.years.find((r) => r.year === selY) || tl.years[0];
          const marked = tl.years.filter((r) => r.marks.length > 0);
          html += chartSvg(tl.years) +
            '<div style="text-align:center;font-size:11.5px;margin-bottom:8px"><span style="color:#1e5b94;font-weight:700">━ ' + escHtml(left.name) + '</span>　' +
            '<span style="color:#b45309;font-weight:700">━ ' + escHtml(right.name) + '</span>　<span style="color:#b71c1c">● 有重要標記年份</span></div>';
          if (selRow) {
            const gz = Z.GAN[((selRow.year - 4) % 10 + 10) % 10] + Z.ZHI[((selRow.year - 4) % 12 + 12) % 12];
            html += '<div class="rec" id="ptSelected" style="flex-direction:column;align-items:flex-start">' +
              '<div style="display:flex;width:100%;justify-content:space-between;align-items:center;gap:8px">' +
              '<b>' + selRow.year + ' 年（' + gz + '）</b>' +
              '<button type="button" class="go" id="ptOpenDual" data-y="' + selRow.year + '">在雙人看盤打開 ' + selRow.year + ' 年</button></div>' +
              '<div style="color:#1e5b94">' + escHtml(left.name) + '：' + (selRow.scoreA == null ? '尚未出生／超出範圍' : selRow.scoreA + ' 分・流年命宮在' + escHtml(pn(selRow.annualA))) + '</div>' +
              '<div style="color:#b45309">' + escHtml(right.name) + '：' + (selRow.scoreB == null ? '尚未出生／超出範圍' : selRow.scoreB + ' 分・流年命宮在' + escHtml(pn(selRow.annualB))) + '</div>' +
              (selRow.marks.length ? selRow.marks.map((m) => '<div>・' + escHtml(PR.palaceText(m)) + '</div>').join('') : '<small class="meta">這一年沒有觸發特定疊併標記。</small>') +
              '</div>';
          }
          html += '<h3>區間重點年份（' + marked.length + ' 年）</h3>' +
            (marked.length ? marked.map((r) => '<div class="rec" style="justify-content:space-between">' +
              '<div class="pt-yr" data-y="' + r.year + '" style="cursor:pointer;flex:1"><b>' + r.year + ' 年（' +
              escHtml(left.name) + ' ' + (r.scoreA == null ? '—' : r.scoreA + '分') + '／' + escHtml(right.name) + ' ' + (r.scoreB == null ? '—' : r.scoreB + '分') + '）</b>' +
              '<small>' + escHtml(r.marks.map(PR.palaceText).join('；')) + '</small></div>' +
              '<button type="button" class="mini pt-dual" data-y="' + r.year + '">雙人看盤</button></div>').join('')
              : '<p class="meta">此區間沒有觸發特定標記年份。</p>') +
            '<p class="meta">' + escHtml(tl.note) + '</p>';
        }

        showSheet(html);
        const bindPick = (id, isLeft) => {
          if (!$(id)) return;
          $(id).onchange = () => {
            const r = hist[+$(id).value];
            if (!r) return;
            const c = chartOfInput(r);
            if (!c) return;
            const side = { name: dualLabel(r), chart: c, record: r };
            if (isLeft) left = side; else { right = side; relType = REL.relationTypeOf(r.relationship || ''); }
            render();
          };
        };
        bindPick('ptPickA', true);
        bindPick('ptPickB', false);
        document.querySelectorAll('[data-pttype]').forEach((b) => { b.onclick = () => { relType = b.dataset.pttype; render(); }; });
        if ($('ptPrev10')) $('ptPrev10').onclick = () => { startY -= 10; endY -= 10; selY = Math.max(startY, Math.min(endY, selY)); render(); };
        if ($('ptNext10')) $('ptNext10').onclick = () => { startY += 10; endY += 10; selY = Math.max(startY, Math.min(endY, selY)); render(); };
        if ($('ptReset')) $('ptReset').onclick = () => { startY = baseYear - 5; endY = baseYear + 15; selY = baseYear; render(); };
        document.querySelectorAll('.pt-yr').forEach((el) => { el.onclick = () => { selY = +el.dataset.y; render(); }; });
        const openAt = (y) => {
          state.chart = left.chart;
          closeSheet();
          openDual(right, y);
        };
        if ($('ptOpenDual')) $('ptOpenDual').onclick = () => openAt(selY);
        document.querySelectorAll('.pt-dual').forEach((b) => { b.onclick = () => openAt(+b.dataset.y); });
      };
      render();
    }

    return {
      readAppExtra, writeAppExtra, effectivePatterns, openCustomPatterns, openEventLogModal,
      openYingqiModal, openSimilarModal, openGroupSynastryModal, openPairTimeline,
    };
  }

  return { create };
});
