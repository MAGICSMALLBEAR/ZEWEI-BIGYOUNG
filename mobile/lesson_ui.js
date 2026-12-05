// mobile/lesson_ui.js - 講解與上課介面（PWA）：全螢幕看盤、講解錄音與同步回放、講解步驟與講義匯出、逐步揭露、投影上課；同 App lesson_part.dart
// 由 app.js 拆出（T4）：程式原樣搬移，app.js 內部共用的狀態與函式經 create(ctx) 傳入（ctx 為 app.js 的 appCtx）
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiLessonUi = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  function create(ctx) {
    // app.js 的狀態與常數（建立時讀取）
    const { AN, BOARD_LAYER_TIPS, PR, Z, disk, state } = ctx;
    // app.js 的函式（呼叫時才向 ctx 取，避免載入順序問題）
    const $ = (...a) => ctx.$(...a);
    const annoCommit = (...a) => ctx.annoCommit(...a);
    const annoDoc = (...a) => ctx.annoDoc(...a);
    const applyBoardPatch = (...a) => ctx.applyBoardPatch(...a);
    const applyPrefs = (...a) => ctx.applyPrefs(...a);
    const closeSheet = (...a) => ctx.closeSheet(...a);
    const currentInput = (...a) => ctx.currentInput(...a);
    const draw = (...a) => ctx.draw(...a);
    const drawAnno = (...a) => ctx.drawAnno(...a);
    const drawFlying = (...a) => ctx.drawFlying(...a);
    const escHtml = (...a) => ctx.escHtml(...a);
    const highlight = (...a) => ctx.highlight(...a);
    const histKey = (...a) => ctx.histKey(...a);
    const history = (...a) => ctx.history(...a);
    const pn = (...a) => ctx.pn(...a);
    const prefs = (...a) => ctx.prefs(...a);
    const printWhenReady = (...a) => ctx.printWhenReady(...a);
    const renderModeBar = (...a) => ctx.renderModeBar(...a);
    const saveBlob = (...a) => ctx.saveBlob(...a);
    const saveList = (...a) => ctx.saveList(...a);
    const savedEntry = (...a) => ctx.savedEntry(...a);
    const setBoardZoom = (...a) => ctx.setBoardZoom(...a);
    const shareBoardExtras = (...a) => ctx.shareBoardExtras(...a);
    const sharePalette = (...a) => ctx.sharePalette(...a);
    const showSheet = (...a) => ctx.showSheet(...a);
    const startAnnoReplay = (...a) => ctx.startAnnoReplay(...a);
    const stopAnnoReplay = (...a) => ctx.stopAnnoReplay(...a);
    const store = (...a) => ctx.store(...a);
    const submit = (...a) => ctx.submit(...a);

    /** 全螢幕看盤：只留命盤（其餘以 CSS 隱藏），瀏覽器支援時一併進入系統全螢幕 */
    function setBoardFullscreen(on) {
      state.boardFull = !!on;
      if (!on && state.projector) { state.projector = false; applyPrefs(); if (state.chart) draw(); }
      renderProjectorBar();
      if (document.body && document.body.classList) document.body.classList.toggle('board-full', state.boardFull);
      let x = $('boardFullExit');
      if (on && !x && document.createElement && document.body) {
        x = document.createElement('button');
        x.id = 'boardFullExit';
        x.type = 'button';
        x.textContent = '✕ 離開全螢幕';
        document.body.appendChild(x);
      }
      if (x) x.onclick = () => setBoardFullscreen(false);
      if (x && x.style) x.style.display = on ? '' : 'none';
      const de = document.documentElement;
      try {
        if (on && de && de.requestFullscreen && !document.fullscreenElement) de.requestFullscreen().catch(() => {});
        if (!on && document.fullscreenElement && document.exitFullscreen) document.exitFullscreen().catch(() => {});
      } catch (e) { /* 不支援系統全螢幕時只用版面全螢幕 */ }
      setBoardZoom(1);
      drawFlying();
    }

    // ---------------------------------------------------------- 講解步驟（N1；同 App lesson_part.dart）
    const LSN = () => window.ZiweiLesson;
    const LREC = () => window.ZiweiLessonRecording;
    const fmtRecMmSs = (ms) => {
      const s = Math.max(0, Math.min(3600, Math.floor((ms || 0) / 1000)));
      return String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(s % 60).padStart(2, '0');
    };
    function recRecordKey() {
      const s = savedEntry();
      return s ? histKey(s) : null;
    }
    function recordEvent(type, payload) {
      const r = state.recActive;
      if (!r) return;
      const maxMs = LREC() ? LREC().MAX_RECORDING_MS : 3600000;
      const t = Math.max(0, Math.min(maxMs, Date.now() - r.startMs));
      r.events.push({ t, type, ...(payload || {}) });
    }
    async function startLessonRecording() {
      const key = recRecordKey();
      if (!key) { $('hint').textContent = '請先儲存這張命盤，再錄製講解'; return; }
      if (!LREC()) { $('hint').textContent = '錄音模組尚未載入'; return; }
      if (state.recActive) return;
      if (state.recPlay) stopRecordingPlayback();

      const rId = 'rec_' + Date.now();
      const ov = state.ov;
      const a = state.anno || {};
      const initialState = {
        palace: state.hlIdx != null ? state.hlIdx : state.flySource,
        year: ov ? ov.year : null,
        month: ov && state.flow ? state.flow.month : null,
        monthLeap: !!(ov && state.flow && state.flow.leap),
        reveal: state.reveal,
        lessonStep: state.lessonAt,
        hiddenLayers: (a.layers || []).map((l, k) => (l && l.h ? k : -1)).filter((k) => k >= 0),
        strokes: (a.strokes || []).slice(),
      };

      let recorder;
      try {
        recorder = await LREC().createRecorder(() => stopLessonRecording(true));
      } catch (e) {
        $('hint').textContent = (e && e.message) || '無法存取麥克風';
        return;
      }

      const r = {
        id: rId,
        recordId: key,
        startMs: Date.now(),
        elapsedMs: 0,
        seq: 0,
        activeStrokeId: null,
        lastPeriodKey: initialState.year + '|' + initialState.month + '|' + initialState.monthLeap,
        recorder,
        initialState,
        events: [],
        timerId: null,
      };
      r.timerId = setInterval(() => {
        if (!state.recActive) return;
        const maxMs = LREC().MAX_RECORDING_MS;
        state.recActive.elapsedMs = Math.min(maxMs, Date.now() - state.recActive.startMs);
        renderRevealBar();
        if (state.recActive.elapsedMs >= maxMs) stopLessonRecording(true);
      }, 250);
      state.recActive = r;
      renderRevealBar();
    }
    async function stopLessonRecording(save) {
      const r = state.recActive;
      if (!r) return;
      if (r.timerId != null) clearInterval(r.timerId);
      state.recActive = null;
      let stopOut = { blob: null, mimeType: (r.recorder && r.recorder.mimeType) || 'audio/webm', durationMs: Date.now() - r.startMs };
      try {
        if (save && r.recorder && r.recorder.stop) stopOut = await r.recorder.stop();
        else if (!save && r.recorder && r.recorder.cancel) r.recorder.cancel();
      } catch (e) { /* 忽略錄音器結束錯誤 */ }

      renderRevealBar();
      if (!save) { $('hint').textContent = '已取消錄音'; return; }

      const mime = (stopOut && stopOut.mimeType) || 'audio/webm';
      const ext = mime.includes('mp4') ? 'm4a' : mime.includes('wav') ? 'wav' : 'webm';
      const audioFile = r.id + '.' + ext;
      const nowIso = new Date().toISOString();
      const title = '講解錄音 ' + nowIso.slice(5, 16).replace('T', ' ');
      const session = LREC().sessionOf({
        v: 1,
        id: r.id,
        recordId: r.recordId,
        title,
        createdAt: nowIso,
        durationMs: Math.max(0, (stopOut && stopOut.durationMs) || (Date.now() - r.startMs)),
        audioFile,
        mimeType: mime,
        initialState: r.initialState,
        events: r.events,
      });
      const recObj = {
        id: r.id,
        recordId: r.recordId,
        title,
        createdAt: nowIso,
        durationMs: session.durationMs,
        mimeType: mime,
        audioBlob: stopOut && stopOut.blob ? stopOut.blob : null,
        timeline: session,
      };
      await disk.recPut(recObj);
      state.recList = await disk.recList(r.recordId);
      $('hint').textContent = '已儲存講解錄音（' + fmtRecMmSs(session.durationMs) + '）';
    }
    function applyRecordingFrame(posMs) {
      const p = state.recPlay;
      if (!p || !LREC()) return;
      const frame = LREC().evaluateAt(p.session, posMs);
      p.posMs = frame.atMs;
      p.frame = frame;

      const curYear = $('year') && $('year').value ? Number($('year').value) : null;
      const curMonth = state.flow ? state.flow.month : null;
      const curLeap = !!(state.flow && state.flow.leap);
      const periodChanged = curYear !== frame.year || curMonth !== frame.month || curLeap !== frame.monthLeap;

      state.reveal = frame.reveal;
      state.lessonAt = frame.lessonStep;
      state.flySource = frame.palace;
      state.flyHidden = false;
      state.hlIdx = frame.palace;

      if (periodChanged) {
        if ($('year')) $('year').value = frame.year ? String(frame.year) : '';
        state.flow = frame.year && frame.month ? { month: frame.month, leap: !!frame.monthLeap, day: null, hour: null } : null;
        state.ptab = state.flow ? '流月' : '流年';
        submit();
      } else {
        highlight(frame.palace);
        drawFlying();
      }
      drawAnno();
      renderRevealBar();
    }
    async function startRecordingPlayback(rec) {
      if (!rec || !LREC()) return;
      if (state.recActive) await stopLessonRecording(false);
      if (state.recPlay) stopRecordingPlayback();

      const full = (await disk.recGet(rec.id)) || rec;
      const session = LREC().sessionOf(full.timeline || full);
      if (!session) return;

      const backup = {
        year: $('year') ? $('year').value : '',
        flow: state.flow ? { ...state.flow } : null,
        ptab: state.ptab,
        hlIdx: state.hlIdx,
        flySource: state.flySource,
        flyHidden: state.flyHidden,
        reveal: state.reveal,
        lessonAt: state.lessonAt,
      };

      let player = null;
      if (full.audioBlob) {
        try {
          player = LREC().createPlayer(full.audioBlob);
          if (player && player.play) {
            const pr = player.play();
            if (pr && pr.catch) pr.catch(() => {});
          }
        } catch (e) { player = null; }
      }

      const p = {
        session,
        player,
        paused: false,
        posMs: 0,
        frame: null,
        backup,
        timerId: null,
      };
      state.recPlay = p;
      applyRecordingFrame(0);

      p.timerId = setInterval(() => {
        const cur = state.recPlay;
        if (!cur || cur.paused) return;
        let nextPos = cur.posMs + 50;
        if (cur.player && cur.player.playing && cur.player.playing()) {
          nextPos = cur.player.positionMs();
        }
        if (nextPos >= cur.session.durationMs) {
          cur.paused = true;
          applyRecordingFrame(cur.session.durationMs);
          return;
        }
        applyRecordingFrame(nextPos);
      }, 50);
    }
    function toggleRecordingPlayPause() {
      const p = state.recPlay;
      if (!p) return;
      if (p.paused) {
        if (p.posMs >= p.session.durationMs) seekRecordingPlayback(0);
        p.paused = false;
        if (p.player && p.player.play) { try { const pr = p.player.play(); if (pr && pr.catch) pr.catch(() => {}); } catch (e) {} }
      } else {
        p.paused = true;
        if (p.player && p.player.pause) p.player.pause();
      }
      renderRevealBar();
    }
    function seekRecordingPlayback(ms) {
      const p = state.recPlay;
      if (!p) return;
      const clamped = Math.max(0, Math.min(p.session.durationMs, Math.round(ms)));
      if (p.player && p.player.seek) p.player.seek(clamped);
      applyRecordingFrame(clamped);
    }
    function stopRecordingPlayback() {
      const p = state.recPlay;
      if (!p) return;
      if (p.timerId != null) clearInterval(p.timerId);
      if (p.player && p.player.dispose) p.player.dispose();
      state.recPlay = null;
      const bk = p.backup;
      if (bk) {
        if ($('year')) $('year').value = bk.year;
        state.flow = bk.flow;
        state.ptab = bk.ptab;
        state.hlIdx = bk.hlIdx;
        state.flySource = bk.flySource;
        state.flyHidden = bk.flyHidden;
        state.reveal = bk.reveal;
        state.lessonAt = bk.lessonAt;
        submit();
        highlight(bk.hlIdx);
        drawFlying();
      }
      drawAnno();
      renderRevealBar();
    }
    async function exportRecordingZip(rec) {
      if (!rec || !LREC()) return;
      const full = (await disk.recGet(rec.id)) || rec;
      const session = LREC().sessionOf(full.timeline || full);
      if (!session) return;
      const files = {
        'timeline.json': new TextEncoder().encode(JSON.stringify(session, null, 2)),
      };
      if (full.audioBlob && typeof full.audioBlob.arrayBuffer === 'function') {
        const buf = await full.audioBlob.arrayBuffer();
        const name = session.audioFile || (session.id + '.webm');
        files[name] = new Uint8Array(buf);
      }
      const zip = LREC().buildZipArchive(files);
      state.lastRecordingZipSize = zip.length;
      saveBlob(new Blob([zip], { type: 'application/zip' }), session.id + '.zip');
      $('hint').textContent = '已匯出錄音教學包（' + session.id + '.zip）';
    }
    /** 目前命盤（已儲存）的講解步驟 */
    function lessonSteps() {
      const s = savedEntry();
      return LSN() && s ? LSN().stepsOf(s.lessonSteps) : [];
    }
    function lessonPalaceLabel(i) {
      const n = state.chart ? pn(state.chart.palaces[i].name) : '';
      return (n ? (n.endsWith('宮') ? n : n + '宮') : '') + '（' + Z.ZHI[i] + '）';
    }
    function writeLessonSteps(steps) {
      const k = histKey(currentInput());
      saveList('ziwei.history', history().map((i) => {
        if (histKey(i) !== k) return i;
        const r = { ...i };
        if (steps.length) r.lessonSteps = steps.map(LSN().stepJson); else delete r.lessonSteps;
        return r;
      }));
    }
    /** 把目前畫面記成一步 */
    function captureLessonStep(note) {
      const ov = state.ov;
      const a = state.anno;
      return LSN().stepOf({
        note,
        palace: state.hlIdx != null ? state.hlIdx : state.flySource,
        year: ov ? ov.year : null,
        month: ov && state.flow ? state.flow.month : null,
        monthLeap: !!(ov && state.flow && state.flow.leap),
        reveal: state.reveal,
        hidden: (a && a.layers ? a.layers : []).map((l, k) => (l && l.h ? k : -1)).filter((k) => k >= 0),
      });
    }
    const lessonAutoReplay = () => prefs().lessonAutoReplay === true;
    function visibleAnnoLayerSet() {
      const a = state.anno;
      const out = new Set();
      if (a && a.layers) a.layers.forEach((l, k) => { if (!l || !l.h) out.add(k); });
      return out;
    }
    /** 套用一步：流年流月、逐步揭露、選宮與飛星、筆跡圖層 */
    function applyLessonStep(s, prevVisible) {
      const before = prevVisible || visibleAnnoLayerSet();
      $('year').value = s.year == null ? '' : String(s.year);
      state.flow = s.year != null && s.month != null ? { month: s.month, leap: !!s.monthLeap, day: null, hour: null } : null;
      state.ptab = s.month != null ? '流月' : '流年';
      state.reveal = s.reveal;
      submit();
      const a = state.anno;
      if (a && AN && a.layers && a.layers.some((l, k) => !!l.h !== s.hidden.includes(k))) {
        let d = annoDoc();
        a.layers.forEach((l, k) => { d = AN.setLayerHidden(d, k, s.hidden.includes(k)); });
        annoCommit(a.strokes, d.layers);
      }
      state.flySource = s.palace;
      state.flyHidden = false;
      state._recSuppressHooks = true;
      highlight(s.palace);
      state._recSuppressHooks = false;
      drawFlying();
      renderRevealBar();
      if (state.recActive) {
        recordEvent('lesson_step', {
          step: state.lessonAt,
          palace: s.palace,
          year: s.year,
          month: s.month,
          monthLeap: s.monthLeap,
          reveal: s.reveal,
          hidden: s.hidden,
        });
      }
      const after = visibleAnnoLayerSet();
      const newlyShown = new Set([...after].filter((k) => !before.has(k)));
      if (lessonAutoReplay() && newlyShown.size && a && a.strokes.some((st) => newlyShown.has(st.l || 0))) {
        startAnnoReplay(newlyShown);
      } else if (a && a.replay) {
        stopAnnoReplay();
      }
    }
    function startLesson(i) {
      const steps = lessonSteps();
      if (!steps.length) return;
      state.lessonAt = Math.max(0, Math.min(steps.length - 1, i || 0));
      applyLessonStep(steps[state.lessonAt], new Set());
      renderProjectorBar();
    }
    function stepLesson(d) {
      const steps = lessonSteps();
      if (state.lessonAt == null || !steps.length) return;
      const next = Math.max(0, Math.min(steps.length - 1, state.lessonAt + d));
      if (next === state.lessonAt) return;
      state.lessonAt = next;
      applyLessonStep(steps[next]);
    }
    function endLesson() {
      state.lessonAt = null;
      state.reveal = null;
      stopAnnoReplay(true);
      if (state.chart) draw();
      renderRevealBar();
      renderProjectorBar();
    }
    /** 講解中：盤面上方顯示第幾步與講稿（放在逐步揭露列的位置） */
    function lessonBarHtml() {
      const steps = lessonSteps();
      const i = Math.max(0, Math.min(steps.length - 1, state.lessonAt || 0));
      const note = steps[i] ? steps[i].note : '';
      const autoOn = lessonAutoReplay();
      return '<button type="button" class="mini" data-ls="prev"' + (i > 0 ? '' : ' disabled') + ' title="上一步（←）">‹</button>' +
        '<span class="ls-text"><b>講解 ' + (i + 1) + '/' + steps.length + '</b>' + (note ? '<span class="ls-note">' + escHtml(note) + '</span>' : '') + '</span>' +
        '<button type="button" class="pchip' + (autoOn ? ' on' : '') + '" data-ls="autoReplay" title="切步時自動回放新出現圖層的筆跡">▶ 自動回放</button>' +
        '<button type="button" class="mini" data-ls="next"' + (i < steps.length - 1 ? '' : ' disabled') + ' title="下一步（→）">›</button>' +
        '<button type="button" class="mini" data-ls="end" title="結束講解">✕</button>';
    }
    /** 講解步驟面板（同 App _openLessonSheet） */
    function openLesson() {
      if (!state.chart || !LSN()) return;
      if (!savedEntry()) { $('hint').textContent = '講解步驟存在命盤紀錄裡，請先儲存這張命盤'; return; }
      let sheetOpen = true;
      const render = () => {
        const steps = lessonSteps();
        const recs = state.recList || [];
        const editing = state.lessonEditing;
        const autoOn = lessonAutoReplay();
        showSheet('<h2>講解步驟</h2><p class="meta">先把盤面調到要講的樣子（選宮、流年流月、逐步揭露、筆跡圖層），再寫講稿按「記下目前畫面」。講解時按下一步自動切換。</p>' +
          '<label class="row" style="margin:6px 0"><input type="checkbox" id="lsAutoReplay"' + (autoOn ? ' checked' : '') + ' data-act="lsAutoReplay"> 切步時自動回放新圖層筆跡</label>' +
          '<textarea id="lsNote" rows="3" maxlength="' + LSN().MAX_NOTE + '" placeholder="這一步的講稿，例如：先看命宮主星，再看三方四正">' +
          (editing != null && steps[editing] ? escHtml(steps[editing].note) : '') + '</textarea>' +
          '<div class="cmenu-row">' +
          (editing != null
            ? '<button type="button" class="pchip on" data-act="lsSaveNote" data-v="' + editing + '">更新第 ' + (editing + 1) + ' 步講稿</button><button type="button" class="mini" data-act="lsCancel">取消</button>'
            : '<button type="button" class="pchip on" data-act="lsAdd"' + (steps.length >= LSN().MAX_STEPS ? ' disabled' : '') + '>📷 記下目前畫面</button>') +
          '<button type="button" class="pchip" data-act="lsPlay" data-v="0"' + (steps.length ? '' : ' disabled') + '>▶ 開始講解</button>' +
          '<button type="button" class="pchip" data-act="lsCopy"' + (steps.length ? '' : ' disabled') + '>複製講稿</button>' +
          '<button type="button" class="pchip" data-act="lsExport"' + (steps.length ? '' : ' disabled') + '>📄 匯出講義</button>' +
          '<button type="button" class="pchip" data-act="lsRecStart"' + (state.recActive || state.recPlay ? ' disabled' : '') + '>🎙 錄製講解</button></div>' +
          (steps.length ? steps.map((s, i) => '<div class="tch ls-step"><span class="k">' + (i + 1) + '. ' + escHtml(s.note || '（沒有講稿）') + '</span>' +
            '<span class="v"><small>' + escHtml(LSN().summary(s, lessonPalaceLabel)) + '</small><br>' +
            '<button type="button" class="mini" data-act="lsPlay" data-v="' + i + '">從這步講</button>' +
            '<button type="button" class="mini" data-act="lsEdit" data-v="' + i + '">改講稿</button>' +
            '<button type="button" class="mini" data-act="lsRecap" data-v="' + i + '">改成目前畫面</button>' +
            (i > 0 ? '<button type="button" class="mini" data-act="lsUp" data-v="' + i + '">上移</button>' : '') +
            (i < steps.length - 1 ? '<button type="button" class="mini" data-act="lsDown" data-v="' + i + '">下移</button>' : '') +
            '<button type="button" class="mini" data-act="lsDel" data-v="' + i + '">刪除</button></span></div>').join('')
            : '<p class="meta">還沒有步驟</p>') +
          '<h3>已錄製講解（' + recs.length + ' 段）</h3>' +
          '<p class="meta">錄音與時間軸獨立存在本機 IndexedDB，不會進入 JSON 備份或雲端。</p>' +
          (recs.length ? recs.map((r, i) => '<div class="tch ls-rec"><span class="k">' + escHtml(r.title || '講解錄音') + '</span>' +
            '<span class="v"><small>' + fmtRecMmSs(r.durationMs) + '・' + ((r.timeline && r.timeline.events) ? r.timeline.events.length : 0) + ' 筆操作</small><br>' +
            '<button type="button" class="mini" data-act="lsRecPlay" data-v="' + i + '">▶ 播放</button>' +
            '<button type="button" class="mini" data-act="lsRecZip" data-v="' + i + '">📦 .zip</button>' +
            '<button type="button" class="mini" data-act="lsRecDel" data-v="' + i + '">刪除</button></span></div>').join('')
            : '<p class="meta">還沒有講解錄音</p>'));
      };
      state.lessonEditing = null;
      render();
      const rk = recRecordKey();
      if (rk && disk.recList) {
        disk.recList(rk).then((rows) => {
          state.recList = rows || [];
          if (sheetOpen && state.sheetAct) render();
        }).catch(() => {});
      }
      state.sheetAct = (d) => {
        const steps = lessonSteps();
        const recs = state.recList || [];
        const i = Number(d.v);
        const note = () => ($('lsNote') ? String($('lsNote').value || '') : '');
        switch (d.act) {
          case 'lsAutoReplay':
            store('ziwei.prefs', JSON.stringify({ ...prefs(), lessonAutoReplay: !lessonAutoReplay() }));
            renderRevealBar();
            break;
          case 'lsAdd': writeLessonSteps(steps.concat([captureLessonStep(note())])); break;
          case 'lsEdit': state.lessonEditing = i; break;
          case 'lsCancel': state.lessonEditing = null; break;
          case 'lsSaveNote': if (steps[i]) { steps[i] = LSN().stepOf({ ...LSN().stepJson(steps[i]), note: note() }); writeLessonSteps(steps); } state.lessonEditing = null; break;
          case 'lsRecap': if (steps[i]) { steps[i] = captureLessonStep(steps[i].note); writeLessonSteps(steps); } break;
          case 'lsUp': if (i > 0) { steps.splice(i - 1, 0, steps.splice(i, 1)[0]); writeLessonSteps(steps); } break;
          case 'lsDown': if (i < steps.length - 1) { steps.splice(i + 1, 0, steps.splice(i, 1)[0]); writeLessonSteps(steps); } break;
          case 'lsDel': steps.splice(i, 1); writeLessonSteps(steps); break;
          case 'lsCopy': {
            const s = savedEntry();
            const title = state.privacy || !s || !s.name ? '這張命盤' : s.name;
            const text = LSN().script(title, steps, lessonPalaceLabel);
            try { navigator.clipboard.writeText(text); } catch (e) { /* 不支援剪貼簿時略過 */ }
            state.lessonScript = text;
            $('hint').textContent = '已複製講稿（' + steps.length + ' 步）';
            return;
          }
          case 'lsExport':
            sheetOpen = false;
            openLessonExport(steps);
            return;
          case 'lsRecStart':
            sheetOpen = false;
            state.sheetAct = null;
            closeSheet();
            startLessonRecording();
            return;
          case 'lsRecPlay':
            if (recs[i]) {
              sheetOpen = false;
              state.sheetAct = null;
              closeSheet();
              startRecordingPlayback(recs[i]);
            }
            return;
          case 'lsRecZip':
            if (recs[i]) exportRecordingZip(recs[i]);
            return;
          case 'lsRecDel':
            if (recs[i]) {
              disk.recDelete(recs[i].id).then(() => disk.recList(recRecordKey())).then((rows) => {
                state.recList = rows || [];
                if (sheetOpen) render();
              });
            }
            return;
          case 'lsPlay': sheetOpen = false; state.sheetAct = null; closeSheet(); startLesson(i); return;
          default: return;
        }
        render();
      };
    }

    /** 講解步驟匯出講義（多頁列印 PDF／長圖 PNG，上限 8 步） */
    function openLessonExport(steps) {
      if (!state.chart || !LSN() || !steps || !steps.length) return;
      let isPdf = true;
      let start = 0;
      let end = steps.length - 1;
      let privacy = !!state.privacy;

      const hasStrokesIn = (lo, hi) => {
        const strokes = (state.anno && state.anno.strokes) || [];
        if (!strokes.length) return false;
        for (let i = lo; i <= hi; i++) {
          const hid = new Set((steps[i] && steps[i].hidden) || []);
          if (strokes.some((st) => !hid.has(st.l || 0))) return true;
        }
        return false;
      };

      const render = () => {
        const r = LSN().clampExportRange(steps.length, start, end, isPdf);
        start = r.start;
        end = r.end;
        const warn = privacy && hasStrokesIn(start, end);
        showSheet('<h2>📄 匯出講解講義</h2>' +
          '<div class="dsrow">' +
          '<button type="button" class="pchip' + (isPdf ? ' on' : '') + '" data-act="leFmt" data-v="pdf">多頁 PDF 講義（推薦）</button>' +
          '<button type="button" class="pchip' + (!isPdf ? ' on' : '') + '" data-act="leFmt" data-v="png">長圖講義 PNG（上限 ' + LSN().MAX_LONG_STEPS + ' 步）</button>' +
          '</div>' +
          (!isPdf && steps.length > LSN().MAX_LONG_STEPS
            ? '<p class="meta">長圖模式單次最多 ' + LSN().MAX_LONG_STEPS + ' 步（總高上限 ' + LSN().MAX_LONG_HEIGHT + ' px）；超過請分批選取或改用多頁 PDF。</p>' : '') +
          '<div class="synform" style="gap:6px;align-items:center">' +
          '<span>範圍：</span>' +
          '<select id="leStart">' + steps.map((_, i) => '<option value="' + i + '"' + (i === start ? ' selected' : '') + '>第 ' + (i + 1) + ' 步</option>').join('') + '</select>' +
          '<span>到</span>' +
          '<select id="leEnd">' + steps.map((_, i) => (i >= start && (isPdf || i < start + LSN().MAX_LONG_STEPS))
            ? '<option value="' + i + '"' + (i === end ? ' selected' : '') + '>第 ' + (i + 1) + ' 步</option>' : '').join('') + '</select>' +
          '</div>' +
          '<label class="row"><input type="checkbox" id="lePriv"' + (privacy ? ' checked' : '') + '> 隱私遮罩（隱藏姓名與生辰）</label>' +
          (warn ? '<p class="warn" id="leWarn">⚠ 隱私遮罩不會遮住手寫筆跡；若筆跡裡寫了姓名或生日，請先隱藏該圖層再匯出。</p>' : '') +
          '<div class="cmenu-row">' +
          '<button type="button" class="go" data-act="leGo">' + (isPdf ? '產生多頁 PDF 講義（' + (end - start + 1) + ' 頁）' : '下載長圖講義（' + (end - start + 1) + ' 步）') + '</button>' +
          '<button type="button" class="mini" data-act="leBack">返回講解步驟</button>' +
          '</div>');
        if ($('leStart')) $('leStart').onchange = () => {
          start = Number($('leStart').value);
          if (end < start) end = start;
          render();
        };
        if ($('leEnd')) $('leEnd').onchange = () => { end = Number($('leEnd').value); render(); };
        if ($('lePriv')) $('lePriv').onchange = () => { privacy = !!$('lePriv').checked; render(); };
      };

      render();
      state.sheetAct = (d) => {
        if (d.act === 'leFmt') { isPdf = d.v === 'pdf'; render(); return; }
        if (d.act === 'leBack') { openLesson(); return; }
        if (d.act !== 'leGo') return;
        const r = LSN().clampExportRange(steps.length, start, end, isPdf);
        const s = savedEntry();
        const b = state.chart.birthSolar;
        const p2 = (n) => String(n).padStart(2, '0');
        const birthSummary = b ? (b.y + '-' + p2(b.m) + '-' + p2(b.d) + ' ' + p2(b.h) + ':' + p2(b.mi) + ' ' + state.chart.gender) : '';
        const hdr = LSN().exportHeaderTitle(s && s.name, birthSummary, '', privacy);
        const pal = sharePalette();
        const extras = shareBoardExtras();
        const selSteps = [];
        for (let i = r.start; i <= r.end; i++) {
          const st = steps[i];
          const ov = st.year != null ? Z.overlay(state.chart, st.year) : null;
          const hiddenSet = new Set(st.hidden || []);
          const annos = (state.anno && AN && state.anno.strokes)
            ? AN.visibleStrokes(state.anno.strokes, (state.anno.layers || []).map((l, k) => ({ ...(l || {}), h: hiddenSet.has(k) })))
            : [];
          selSteps.push({
            stepIndex: i,
            totalSteps: steps.length,
            chart: state.chart,
            ov,
            summary: LSN().summary(st, lessonPalaceLabel),
            note: st.note,
            boardExtras: extras,
            annotations: annos,
          });
        }

        if (isPdf) {
          const htmlItems = selSteps.map((it) => {
            const cv = document.createElement('canvas');
            const built = window.ShareImage.buildOps(it.chart, it.ov, 900, Z.ZHI, Object.assign({
              template: 'classic',
              privacy: !!privacy,
              palette: pal,
              annotations: it.annotations,
            }, it.boardExtras));
            cv.width = built.size.width;
            cv.height = built.size.height;
            window.ShareImage.drawTo(cv.getContext('2d'), built.ops);
            let dataUrl = '';
            try { dataUrl = cv.toDataURL ? cv.toDataURL('image/png') : ''; } catch (_) {}
            return { stepIndex: it.stepIndex, totalSteps: it.totalSteps, summary: it.summary, note: it.note, imageDataUrl: dataUrl };
          });
          const html = window.ShareImage.buildLessonPrintHtml(htmlItems, { headerTitle: hdr.title, headerSubtitle: hdr.subtitle });
          state.lastLessonExportHtml = html;
          const w = window.open ? window.open('', '_blank') : null;
          if (w) {
            w.opener = null;
            w.document.write(html);
            w.document.close();
            printWhenReady(w);
            $('hint').textContent = '已開啟多頁講解講義列印視窗（可另存 PDF，共 ' + htmlItems.length + ' 頁）';
          } else {
            saveBlob(new Blob([html], { type: 'text/html;charset=utf-8' }), 'ziwei-lesson-export.html');
            $('hint').textContent = '已下載講義列印檔（請以瀏覽器開啟並列印另存 PDF）';
          }
        } else {
          const built = window.ShareImage.buildLessonLongOps(selSteps, {
            width: 1080,
            headerTitle: hdr.title,
            headerSubtitle: hdr.subtitle,
            palette: pal,
            privacy: !!privacy,
            zhiArg: Z.ZHI,
          });
          const cv = document.createElement('canvas');
          cv.width = built.size.width;
          cv.height = built.size.height;
          window.ShareImage.drawTo(cv.getContext('2d'), built.ops);
          const now = new Date();
          const fname = 'ziwei-lesson-' + now.getFullYear() + p2(now.getMonth() + 1) + p2(now.getDate()) + (privacy ? '-anonymous' : '') + '.png';
          if (cv.toBlob) {
            cv.toBlob((blob) => {
              if (blob) saveBlob(blob, fname);
              $('hint').textContent = '已匯出長圖講義（共 ' + selSteps.length + ' 步）';
            }, 'image/png');
          } else {
            $('hint').textContent = '已產生長圖講義（共 ' + selSteps.length + ' 步）';
          }
        }
        state.sheetAct = null;
        closeSheet();
      };
    }

    /** 逐步揭露：這一層是否已打開（未開啟揭露時全部顯示；同 App _revealAt） */
    function revealAt(step) { return state.reveal == null || state.reveal >= step; }
    function startReveal() { state.reveal = 0; if (state.chart) draw(); renderRevealBar(); renderProjectorBar(); }
    function endReveal() { state.reveal = null; if (state.chart) draw(); renderRevealBar(); renderProjectorBar(); }
    function stepReveal(d) {
      if (state.reveal == null) return;
      const next = Math.max(0, Math.min(PR.REVEAL_STEPS.length - 1, state.reveal + d));
      if (next !== state.reveal) { state.reveal = next; if (state.chart) draw(); }
    }
    /** 盤面上方的逐步揭露列（同 App _revealBar） */
    function renderRevealBar() {
      const bar = $('revealBar');
      if (!bar) return;
      if (state.recActive) {
        const r = state.recActive;
        bar.innerHTML = '<div id="recBar" class="dsrow" style="align-items:center;gap:6px;flex-wrap:wrap;width:100%">' +
          '<b style="color:#d32f2f">● 錄音中 ' + fmtRecMmSs(r.elapsedMs) + ' / 60:00</b>' +
          '<button type="button" class="mini" data-rec="cancel">取消</button>' +
          '<button type="button" class="pchip on" data-rec="stopSave">停止並儲存</button></div>';
        bar.onclick = (e) => {
          const b = e && e.target && e.target.closest ? e.target.closest('[data-rec]') : null;
          if (!b || !b.dataset) return;
          if (b.dataset.rec === 'stopSave') stopLessonRecording(true);
          else if (b.dataset.rec === 'cancel') stopLessonRecording(false);
        };
        return;
      }
      if (state.recPlay) {
        const p = state.recPlay;
        const dur = Math.max(1, p.session.durationMs || 0);
        const val = Math.max(0, Math.min(dur, p.posMs || 0));
        bar.innerHTML = '<div id="recPlayBar" class="dsrow" style="align-items:center;gap:6px;flex-wrap:wrap;width:100%">' +
          '<button type="button" class="pchip on" data-rec="playToggle">' + (p.paused ? '▶ 播放' : '⏸ 暫停') + '</button>' +
          '<input type="range" id="recPlaySlider" min="0" max="' + dur + '" value="' + val + '" style="flex:1;min-width:120px">' +
          '<span class="meta">' + fmtRecMmSs(p.posMs) + ' / ' + fmtRecMmSs(p.session.durationMs) + '</span>' +
          '<button type="button" class="mini" data-rec="playClose">✕</button></div>';
        const sl = $('recPlaySlider');
        if (sl) sl.oninput = () => seekRecordingPlayback(+sl.value);
        bar.onclick = (e) => {
          const b = e && e.target && e.target.closest ? e.target.closest('[data-rec]') : null;
          if (!b || !b.dataset) return;
          if (b.dataset.rec === 'playToggle') toggleRecordingPlayPause();
          else if (b.dataset.rec === 'playClose') stopRecordingPlayback();
        };
        return;
      }
      // 講解中由步驟控制揭露，這一列改顯示講解列（同 App _lessonBar）
      if (state.lessonAt != null) {
        bar.innerHTML = lessonBarHtml();
        bar.onclick = (e) => {
          const b = e && e.target && e.target.closest ? e.target.closest('[data-ls]') : null;
          if (!b || !b.dataset || b.disabled) return;
          if (b.dataset.ls === 'end') { endLesson(); return; }
          if (b.dataset.ls === 'autoReplay') {
            store('ziwei.prefs', JSON.stringify({ ...prefs(), lessonAutoReplay: !lessonAutoReplay() }));
            renderRevealBar();
            return;
          }
          stepLesson(b.dataset.ls === 'prev' ? -1 : 1);
        };
        return;
      }
      if (state.reveal == null) { bar.innerHTML = ''; return; }
      const r = state.reveal, last = PR.REVEAL_STEPS.length - 1;
      bar.innerHTML = '<b title="' + escHtml(PR.REVEAL_STEP_DESC[r]) + '">逐步揭露 ' + (r + 1) + '/' + PR.REVEAL_STEPS.length + '・' + PR.REVEAL_STEPS[r] + '</b>' +
        '<button type="button" class="mini" data-rv="prev"' + (r > 0 ? '' : ' disabled') + ' title="上一步（←）">‹</button>' +
        '<button type="button" class="pchip on" data-rv="next"' + (r < last ? '' : ' disabled') + '>' + (r < last ? '下一步：' + PR.REVEAL_STEPS[r + 1] : '已全部打開') + '</button>' +
        '<button type="button" class="mini" data-rv="all"' + (r < last ? '' : ' disabled') + '>全部打開</button>' +
        '<button type="button" class="mini" data-rv="end" title="結束逐步揭露">✕</button>';
      bar.onclick = (e) => {
        const b = e && e.target && e.target.closest ? e.target.closest('[data-rv]') : null;
        if (!b || !b.dataset || b.disabled) return;
        const v = b.dataset.rv;
        if (v === 'end') { endReveal(); return; }
        if (v === 'all') { state.reveal = last; if (state.chart) draw(); return; }
        stepReveal(v === 'prev' ? -1 : 1);
      };
    }

    /** 投影／上課模式：全螢幕＋字放大＋自動隱私遮罩（不存檔，離開全螢幕即結束；同 App _startProjector） */
    function startProjector() {
      state.projector = true;
      applyPrefs();
      if (!state.boardFull) setBoardFullscreen(true);
      if (state.chart) draw();
      renderProjectorBar();
    }
    /** 投影頂列：只顯示歲數、聚焦遮罩、離開（同 App _projectorBar） */
    function renderProjectorBar() {
      let bar = $('projBar');
      if (!bar && state.projector && document.createElement && document.body) {
        bar = document.createElement('div');
        bar.id = 'projBar';
        document.body.appendChild(bar);
      }
      if (!bar) return;
      if (bar.style) bar.style.display = state.projector ? '' : 'none';
      if (!state.projector) { bar.innerHTML = ''; return; }
      const p = prefs();
      bar.innerHTML = '<b>投影上課</b>' +
        '<button type="button" class="pchip' + (PR.projectorAgeOnlyOf(p) ? ' on' : '') + '" data-proj="age" title="中宮不列生日與時間，改顯示虛歲">只顯示歲數</button>' +
        '<button type="button" class="pchip' + (PR.focusMaskOf(p) ? ' on' : '') + '" data-proj="focus" title="' + escHtml(BOARD_LAYER_TIPS.focus) + '">聚焦</button>' +
        '<button type="button" class="pchip' + (state.reveal != null ? ' on' : '') + '" data-proj="reveal" title="從只有宮名開始，依序打開主星、四化、輔煞、運限">逐步揭露</button>' +
        (lessonSteps().length ? '<button type="button" class="pchip' + (state.lessonAt != null ? ' on' : '') + '" data-proj="lesson" title="依記下的步驟逐步講解（→ 下一步）">講解步驟</button>' : '') +
        '<button type="button" class="mini" data-proj="exit">✕ 離開投影（Esc）</button>';
      bar.onclick = (e) => {
        const b = e && e.target && e.target.closest ? e.target.closest('[data-proj]') : null;
        if (!b || !b.dataset) return;
        if (b.dataset.proj === 'exit') { setBoardFullscreen(false); return; }
        if (b.dataset.proj === 'reveal') { if (state.reveal == null) startReveal(); else endReveal(); return; }
        if (b.dataset.proj === 'lesson') { if (state.lessonAt == null) startLesson(0); else endLesson(); return; }
        if (b.dataset.proj === 'age') applyBoardPatch({ projectorAgeOnly: !PR.projectorAgeOnlyOf(prefs()) });
        if (b.dataset.proj === 'focus') { applyBoardPatch({ focusMask: !PR.focusMaskOf(prefs()) }); highlight(state.hlIdx); renderModeBar(); }
        if (state.chart) draw();
        renderProjectorBar();
      };
    }

    return {
      setBoardFullscreen, recordEvent, lessonSteps, stepLesson, openLesson, revealAt, startReveal,
      endReveal, stepReveal, renderRevealBar, startProjector,
    };
  }

  return { create };
});
