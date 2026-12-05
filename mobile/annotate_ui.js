// mobile/annotate_ui.js - 畫筆標註介面（PWA）：筆、螢光筆、雷射筆、飛化箭頭、文字、印章、選取、圖層、筆跡回放；同 App annotation.dart／board_part.dart
// 由 app.js 拆出（T4）：程式原樣搬移，app.js 內部共用的狀態與函式經 create(ctx) 傳入（ctx 為 app.js 的 appCtx）
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.ZiweiAnnotateUi = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  function create(ctx) {
    // app.js 的狀態與常數（建立時讀取）
    const { AN, state } = ctx;
    // app.js 的函式（呼叫時才向 ctx 取，避免載入順序問題）
    const $ = (...a) => ctx.$(...a);
    const closeSheet = (...a) => ctx.closeSheet(...a);
    const currentInput = (...a) => ctx.currentInput(...a);
    const escHtml = (...a) => ctx.escHtml(...a);
    const histKey = (...a) => ctx.histKey(...a);
    const history = (...a) => ctx.history(...a);
    const prefs = (...a) => ctx.prefs(...a);
    const recordEvent = (...a) => ctx.recordEvent(...a);
    const saveList = (...a) => ctx.saveList(...a);
    const savedEntry = (...a) => ctx.savedEntry(...a);
    const setBoardZoom = (...a) => ctx.setBoardZoom(...a);
    const showSheet = (...a) => ctx.showSheet(...a);
    const store = (...a) => ctx.store(...a);

    // ---------------------------------------------------------- 畫筆標註（同 App annotation.dart；筆跡存在命盤紀錄 annotations）
    // 工具：筆、螢光筆、雷射筆（不存檔、約 2 秒淡出）、箭頭、飛化（吸附宮位）、直線、方框、圓圈、文字（字級、底色）、印章（序號、符號、四化）、選取（移動、改色）、橡皮擦；
    // 圖層（最多 6 層，可隱藏，隱藏的層不進分享圖）；只用觸控筆畫（手指一指捲動、兩指縮放）
    state.anno = {
      strokes: [], layers: AN ? AN.layersOf(null) : [], active: 0, undo: [], redo: [],
      tool: 'pen', color: AN ? AN.COLORS[0] : '#d32f2f', width: 0.007, textSize: 0.035, textBg: true, stamp: '#', flyHua: '祿',
      editing: false, visible: true, key: null, preview: null, selected: null, moving: null, laser: [], laserUp: null, laserTimer: null,
      replay: null,
    };
    /** 只用觸控筆畫（存在本機顯示設定，不進備份：手機沒有筆） */
    const annoStylusOnly = () => prefs().annoStylusOnly === true;
    const annoDoc = () => ({ strokes: state.anno.strokes, layers: state.anno.layers });
    function annoKey() {
      const s = savedEntry();
      if (s) return histKey(currentInput());
      const c = state.chart;
      return c ? 'unsaved:' + c.birthSolar.y + '-' + c.birthSolar.m + '-' + c.birthSolar.d + ' ' + c.birthTime + ' ' + c.gender : '';
    }
    /** 換盤時載入該盤筆跡與圖層；未存檔時畫的筆跡在儲存命盤後一併寫入 */
    function syncAnno() {
      if (!AN) return;
      const a = state.anno, k = annoKey();
      if (k === a.key) return;
      const saved = savedEntry();
      const c = state.chart;
      const unsavedSig = c ? 'unsaved:' + c.birthSolar.y + '-' + c.birthSolar.m + '-' + c.birthSolar.d + ' ' + c.birthTime + ' ' + c.gender : '';
      const carry = unsavedSig && a.key === unsavedSig && saved && AN.isEmptyDoc(AN.strokesOf(saved), AN.layersOf(saved.annotations)) &&
        !AN.isEmptyDoc(a.strokes, a.layers);
      a.key = k;
      if (carry) { saveAnno(); return; }
      const d = saved ? AN.docOf(saved) : { strokes: [], layers: AN.layersOf(null) };
      stopAnnoReplay(true);
      a.strokes = d.strokes; a.layers = d.layers; a.active = 0;
      a.undo = []; a.redo = []; a.preview = null; a.editing = false; a.tool = 'pen'; a.selected = null; a.moving = null; a.laser = []; a.laserUp = null;
    }
    function saveAnno() {
      const k = histKey(currentInput());
      if (!savedEntry()) return;
      const a = state.anno;
      saveList('ziwei.history', history().map((i) => {
        if (histKey(i) !== k) return i;
        const n = { ...i };
        if (!AN.isEmptyDoc(a.strokes, a.layers)) n.annotations = AN.toJson(a.strokes, a.layers); else delete n.annotations;
        return n;
      }));
    }
    function annoFix() {
      const a = state.anno;
      if (a.active >= a.layers.length) a.active = a.layers.length - 1;
      if (a.active < 0) a.active = 0;
      if (a.selected != null && (!a.strokes[a.selected] || (a.layers[a.strokes[a.selected].l || 0] || {}).h)) a.selected = null;
    }
    function annoCommit(next, nextLayers) {
      const a = state.anno;
      stopAnnoReplay(true);
      a.undo.push(annoDoc()); a.redo = [];
      a.strokes = next;
      if (nextLayers) a.layers = nextLayers;
      a.preview = null; a.moving = null; a.limitHit = false;
      annoFix();
      saveAnno(); drawAnno(); renderDrawBar();
    }
    function annoRestore(d) {
      const a = state.anno;
      stopAnnoReplay(true);
      a.strokes = d.strokes; a.layers = d.layers; a.selected = null; a.moving = null; a.limitHit = false;
      annoFix();
      saveAnno(); drawAnno();
    }
    /** 加一筆：畫在目前圖層（該層隱藏時一併顯示）；筆與螢光筆先抽稀；超過筆數或總點數上限就不加，工具列顯示提示（同 AnnotationController.add） */
    function annoAdd(stroke) {
      const a = state.anno, f = AN.finish(stroke);
      if (!AN.canAdd(a.strokes, f)) { a.limitHit = true; a.preview = null; drawAnno(); renderDrawBar(); return; }
      const l = f.l || 0;
      annoCommit(a.strokes.concat([f]), a.layers[l] && a.layers[l].h ? AN.setLayerHidden(annoDoc(), l, false).layers : null);
      if (state.recActive) {
        const sid = state.recActive.activeStrokeId || ('st_' + (++state.recActive.seq));
        state.recActive.activeStrokeId = null;
        recordEvent('stroke_end', { strokeId: sid, stroke: f });
      }
    }
    const annoSel = () => {
      const a = state.anno;
      return a.tool === 'select' && a.selected != null ? a.strokes[a.selected] || null : null;
    };
    function annoReplaceSelected(n) {
      const a = state.anno;
      if (a.selected == null || !a.strokes[a.selected]) return;
      const next = a.strokes.slice();
      next[a.selected] = n;
      annoCommit(next);
    }
    /** 文字工具的輸入面板（同 App 的「加入文字」對話框；取代瀏覽器內建 prompt）；initial 有值時為修改 */
    function annoAskText(initial, done) {
      showSheet('<h2>' + (initial ? '修改文字' : '加入文字') + '</h2>' +
        '<input type="text" id="annoTextIn" maxlength="' + AN.MAX_TEXT + '" value="' + escHtml(initial || '') + '" placeholder="例如：這一年換工作" style="width:100%;font-size:calc(15px * var(--fs, 1));padding:8px;" autocomplete="off">' +
        '<p class="meta" id="annoTextCount">' + String(initial || '').length + ' / ' + AN.MAX_TEXT + '</p>' +
        '<div class="dsrow" style="justify-content:flex-end;gap:8px;"><button type="button" class="cand" data-act="atCancel">取消</button>' +
        '<button type="button" class="go" data-act="atOk">' + (initial ? '修改' : '加入') + '</button></div>');
      const inp = $('annoTextIn');
      const ok = () => {
        const t = String((inp && inp.value) || '').trim().slice(0, AN.MAX_TEXT);
        closeSheet();
        if (t) done(t);
      };
      if (inp) {
        inp.oninput = () => { const c = $('annoTextCount'); if (c) c.textContent = inp.value.length + ' / ' + AN.MAX_TEXT; };
        inp.onkeydown = (e) => { if (e && e.key === 'Enter') { if (e.preventDefault) e.preventDefault(); ok(); } };
        if (inp.focus) setTimeout(() => { try { inp.focus(); } catch (err) { /* 忽略 */ } }, 50);
      }
      state.sheetAct = (d) => {
        if (d.act === 'atOk') ok();
        else if (d.act === 'atCancel') closeSheet();
      };
    }
    /** 圖層名稱輸入面板（新增、改名） */
    function annoAskName(title, initial, done) {
      showSheet('<h2>' + escHtml(title) + '</h2>' +
        '<input type="text" id="annoLayerIn" maxlength="' + AN.MAX_LAYER_NAME + '" value="' + escHtml(initial || '') + '" placeholder="例如：大限、流年" style="width:100%;font-size:calc(15px * var(--fs, 1));padding:8px;" autocomplete="off">' +
        '<div class="dsrow" style="justify-content:flex-end;gap:8px;margin-top:8px;"><button type="button" class="cand" data-act="alCancel">取消</button>' +
        '<button type="button" class="go" data-act="alOk">確定</button></div>');
      const inp = $('annoLayerIn');
      const ok = () => { const n = String((inp && inp.value) || ''); closeSheet(); done(n); };
      if (inp) inp.onkeydown = (e) => { if (e && e.key === 'Enter') { if (e.preventDefault) e.preventDefault(); ok(); } };
      state.sheetAct = (d) => {
        if (d.act === 'alOk') ok();
        else if (d.act === 'alCancel') closeSheet();
      };
    }
    function gridSize() {
      const g = $('grid');
      return { w: (g && g.clientWidth) || 400, h: (g && g.clientHeight) || 500 };
    }
    const annoLaserAlpha = () => (state.anno.laserUp == null ? 1 : AN.laserAlpha(Date.now() - state.anno.laserUp));
    /** 雷射筆淡出：每一格重畫，淡完就清掉 */
    function annoLaserTick() {
      const a = state.anno;
      if (a.laserTimer) return;
      const next = (f) => (typeof requestAnimationFrame === 'function' ? requestAnimationFrame(f) : setTimeout(f, 40)) || true;
      const step = () => {
        a.laserTimer = null;
        if (!a.laser.length || a.laserUp == null) return;
        if (annoLaserAlpha() <= 0) { a.laser = []; a.laserUp = null; drawAnno(); return; }
        drawAnno();
        a.laserTimer = next(step);
      };
      a.laserTimer = next(step);
    }
    function drawAnno() {
      const layer = state.annoLayer, a = state.anno;
      if (!layer || !AN) return;
      if (state.recPlay && state.recPlay.frame) {
        if (layer.classList && typeof layer.classList.toggle === 'function') layer.classList.toggle('editing', false);
        const { w, h } = gridSize();
        const fr = state.recPlay.frame;
        const hid = new Set(fr.hiddenLayers || []);
        const layers = (a.layers || [{ n: '圖層 1' }]).map((l, k) => ({ ...l, h: hid.has(k) }));
        const maxNeed = Math.max(0, ...fr.hiddenLayers, ...fr.strokes.map((s) => s.l || 0)) + 1;
        while (layers.length < maxNeed) layers.push({ n: '圖層 ' + (layers.length + 1), h: hid.has(layers.length) });
        layer.innerHTML = AN.toSvg(fr.strokes || [], w, h, null, {
          layers,
          selected: null,
          laser: fr.laser ? [fr.laser] : [],
          laserAlpha: fr.laserAlpha || 0,
        });
        return;
      }
      if (layer.classList && typeof layer.classList.toggle === 'function') layer.classList.toggle('editing', a.editing);
      if (a.replay) {
        const { w, h } = gridSize();
        const ops = AN.replayOps(a.strokes, w, h, a.replay.ms, { layers: a.layers, onlyLayers: a.replay.onlyLayers });
        layer.innerHTML = AN.opsToSvg(ops, w, h);
        return;
      }
      const laserOn = a.laser.length || (a.preview && a.preview.k === 'laser');
      if ((!a.visible && !a.editing) || (!a.strokes.length && !a.preview && !laserOn)) { layer.innerHTML = ''; return; }
      const { w, h } = gridSize();
      let strokes = a.strokes;
      if (a.moving && strokes[a.moving.i]) {
        strokes = strokes.slice();
        strokes[a.moving.i] = AN.translate(strokes[a.moving.i], a.moving.dx, a.moving.dy);
      }
      layer.innerHTML = AN.toSvg(strokes, w, h, a.preview, { layers: a.layers, selected: a.editing ? a.selected : null, laser: a.laser, laserAlpha: annoLaserAlpha() });
    }
    function annoPoint(e) {
      const g = $('grid');
      const r = g && g.getBoundingClientRect ? g.getBoundingClientRect() : { left: 0, top: 0, width: 400, height: 500 };
      return [(e.clientX - r.left) / (r.width || 1), (e.clientY - r.top) / (r.height || 1)];
    }
    function bindAnnoLayer(layer) {
      let start = null, pts = [], moved = false, dragSel = false, pid = null, pinch = null, downMs = 0, lastUpMs = null;
      const touches = new Map();
      const a = state.anno;
      const idOf = (e) => (e && e.pointerId != null ? e.pointerId : 'p');
      const isFinger = (e) => annoStylusOnly() && e && e.pointerType === 'touch';
      const aspect = () => { const { w, h } = gridSize(); return h / w; };
      const timed = (obj) => {
        const now = Date.now();
        const tm = AN.nextStrokeTiming(a.strokes, obj.k, downMs || now, now, lastUpMs);
        lastUpMs = now;
        return Object.assign({}, obj, { at: tm.at, du: tm.du });
      };
      const make = (s0, p) => ({ k: a.tool, c: a.color, w: a.width, p: a.tool === 'pen' || a.tool === 'hl' ? pts.slice() : [s0, p], t: '', l: a.active });
      const flyPreview = (s0, p) => {
        const cb = AN.palaceCell(p);
        return { k: 'fly', c: AN.HUA_COLORS[a.flyHua], w: a.width, p: [AN.cellCenter(AN.palaceCell(s0)), cb ? AN.cellCenter(cb) : p], t: a.flyHua, l: a.active };
      };
      const erase = (p) => {
        const i = AN.hitStroke(a.strokes, p, aspect(), null, a.layers);
        if (i == null) return;
        if (a.selected === i) a.selected = null; else if (a.selected != null && a.selected > i) a.selected--;
        annoCommit(a.strokes.filter((_, k) => k !== i));
        if (state.recActive) recordEvent('erase', { index: i });
      };
      // 只用觸控筆時，手指一指捲動、兩指縮放（畫筆層擋住了瀏覽器原生手勢，改由這裡處理）
      function fingerPan(e, phase) {
        const id = idOf(e);
        if (phase === 'down') {
          touches.set(id, [e.clientX, e.clientY]);
          if (touches.size === 2) {
            const [p, q] = [...touches.values()];
            pinch = { d: Math.hypot(p[0] - q[0], p[1] - q[1]) || 1, z: state.zoom || 1 };
          }
          return;
        }
        if (phase === 'move') {
          const prev = touches.get(id);
          if (!prev) return;
          touches.set(id, [e.clientX, e.clientY]);
          if (touches.size >= 2 && pinch) {
            const [p, q] = [...touches.values()];
            setBoardZoom(pinch.z * (Math.hypot(p[0] - q[0], p[1] - q[1]) / pinch.d));
            return;
          }
          const dx = e.clientX - prev[0], dy = e.clientY - prev[1], wrap = $('gridWrap');
          if (wrap && wrap.scrollWidth > wrap.clientWidth) wrap.scrollLeft -= dx;
          if (wrap && state.boardFull && wrap.scrollHeight > wrap.clientHeight) wrap.scrollTop -= dy;
          else if (typeof window.scrollBy === 'function') window.scrollBy(0, -dy);
          return;
        }
        touches.delete(id);
        if (touches.size < 2) pinch = null;
      }
      layer.onpointerdown = (e) => {
        if (!a.editing) return;
        if (e.preventDefault) e.preventDefault();
        if (isFinger(e)) { fingerPan(e, 'down'); return; }
        if (pid != null) return;
        const p0 = annoPoint(e);
        if (a.tool === 'fly' && !AN.palaceCell(p0)) return; // 飛化要從宮位開始拉
        pid = idOf(e);
        if (layer.setPointerCapture && e.pointerId != null) { try { layer.setPointerCapture(e.pointerId); } catch (err) { /* 忽略 */ } }
        start = p0; pts = [start]; moved = false; dragSel = false; downMs = Date.now();
        if (a.tool === 'select') {
          const i = AN.hitStroke(a.strokes, start, aspect(), null, a.layers);
          a.selected = i; a.moving = null;
          dragSel = i != null && a.strokes[i].k !== 'fly';
          drawAnno(); renderDrawBar();
        } else if (a.tool === 'laser') {
          a.laserUp = null;
        } else if (state.recActive && ['pen', 'hl', 'line', 'arrow', 'fly', 'rect', 'oval'].includes(a.tool)) {
          state.recActive.activeStrokeId = 'st_' + (++state.recActive.seq);
          recordEvent('stroke_start', { strokeId: state.recActive.activeStrokeId });
        }
      };
      layer.onpointermove = (e) => {
        if (!a.editing) return;
        if (isFinger(e)) { fingerPan(e, 'move'); return; }
        if (!start || idOf(e) !== pid) return;
        const p = annoPoint(e);
        if (Math.hypot(p[0] - start[0], p[1] - start[1]) > 0.005) moved = true;
        switch (a.tool) {
          case 'erase': erase(p); return;
          case 'text': case 'stamp': return;
          case 'select':
            if (dragSel) { a.moving = { i: a.selected, dx: p[0] - start[0], dy: p[1] - start[1] }; drawAnno(); }
            return;
          case 'fly': a.preview = flyPreview(start, p); drawAnno(); return;
          case 'laser':
            if (pts.length < AN.MAX_POINTS) pts.push(p);
            a.preview = { k: 'laser', c: a.color, w: a.width, p: pts.slice() }; drawAnno();
            return;
          default:
            if (pts.length < AN.MAX_POINTS) pts.push(p);
            a.preview = make(start, p); drawAnno();
        }
      };
      layer.onpointerup = (e) => {
        if (!a.editing) return;
        if (isFinger(e)) { fingerPan(e, 'up'); return; }
        if (!start || idOf(e) !== pid) return;
        const p = annoPoint(e), s0 = start;
        start = null; pid = null;
        switch (a.tool) {
          case 'erase': erase(p); return;
          case 'select':
            if (dragSel && moved && a.selected != null) {
              const n = AN.translate(a.strokes[a.selected], p[0] - s0[0], p[1] - s0[1]);
              a.moving = null;
              annoReplaceSelected(n);
            } else if (a.moving) { a.moving = null; drawAnno(); }
            dragSel = false;
            return;
          case 'text':
            annoAskText('', (t) => {
              const s = { k: 'text', c: a.color, w: a.width, p: [s0], t, l: a.active, f: a.textSize };
              if (a.textBg) s.b = true;
              annoAdd(timed(s));
            });
            return;
          case 'stamp': {
            const t = a.stamp === '#' ? AN.nextStampNumber(a.strokes, a.active) : a.stamp;
            annoAdd(timed({ k: 'stamp', c: AN.HUA_COLORS[t] || a.color, w: a.width, p: [s0], t, l: a.active, f: a.textSize }));
            return;
          }
          case 'fly': {
            const snap = AN.snapFly(s0, p);
            if (!snap) { a.preview = null; drawAnno(); return; }
            annoAdd(timed({ k: 'fly', c: AN.HUA_COLORS[a.flyHua], w: a.width, p: snap, t: a.flyHua, l: a.active }));
            return;
          }
          case 'laser': {
            if (pts.length < AN.MAX_POINTS) pts.push(p);
            const lStroke = { k: 'laser', c: a.color, w: a.width, p: pts.slice() };
            a.laser = a.laser.concat([lStroke]);
            a.laserUp = Date.now(); a.preview = null;
            drawAnno(); annoLaserTick();
            if (state.recActive) recordEvent('laser', { stroke: lStroke });
            return;
          }
          case 'pen': case 'hl':
            if (pts.length < AN.MAX_POINTS) pts.push(p);
            annoAdd(timed(make(s0, p)));
            return;
          default:
            if (!moved) { a.preview = null; drawAnno(); return; }
            annoAdd(timed(make(s0, p)));
        }
      };
      layer.onpointercancel = (e) => {
        if (isFinger(e)) { fingerPan(e, 'up'); return; }
        start = null; pid = null; dragSel = false; a.moving = null; a.preview = null; drawAnno();
      };
    }
    function setAnnoEditing(on) {
      const a = state.anno;
      a.editing = !!on;
      if (on) { a.visible = true; stopAnnoReplay(true); }
      else { a.selected = null; a.moving = null; a.laser = []; a.laserUp = null; }
      a.preview = null;
      drawAnno(); renderDrawBar(); setBoardZoom(state.zoom || 1);
    }
    function stopAnnoReplay(silent) {
      const a = state.anno;
      if (!a.replay) return;
      if (a.replay.timerId != null) {
        if (typeof cancelAnimationFrame === 'function') cancelAnimationFrame(a.replay.timerId);
        clearTimeout(a.replay.timerId);
      }
      a.replay = null;
      if (!silent) { drawAnno(); renderDrawBar(); setBoardZoom(state.zoom || 1); }
    }
    function scheduleAnnoReplayTick() {
      const a = state.anno, r = a.replay;
      if (!r || !r.playing) return;
      const sched = (f) => (typeof requestAnimationFrame === 'function' ? requestAnimationFrame(f) : setTimeout(f, 25));
      r.lastTick = Date.now();
      r.timerId = sched(() => {
        if (!state.anno.replay || !state.anno.replay.playing) return;
        const now = Date.now(), dt = Math.max(1, now - r.lastTick);
        r.lastTick = now;
        r.ms = Math.min(r.totalMs, r.ms + Math.max(1, Math.round(dt * r.speed)));
        if (r.ms >= r.totalMs) r.playing = false;
        drawAnno();
        renderDrawBar();
        if (r.playing) scheduleAnnoReplayTick();
      });
    }
    function startAnnoReplay(onlyLayers) {
      const a = state.anno;
      if (!AN) return;
      const tl = AN.buildReplayTimeline(a.strokes, { layers: a.layers, onlyLayers });
      if (!tl.items.length) { stopAnnoReplay(); return; }
      stopAnnoReplay(true);
      a.editing = false; a.visible = true; a.selected = null; a.moving = null; a.preview = null; a.laser = []; a.laserUp = null;
      a.replay = { playing: true, ms: 0, totalMs: tl.totalMs, speed: a.replaySpeed || 1, onlyLayers: onlyLayers || null, timeline: tl, timerId: null, lastTick: Date.now() };
      drawAnno(); renderDrawBar(); setBoardZoom(state.zoom || 1);
      scheduleAnnoReplayTick();
    }
    function toggleAnnoReplay() {
      const r = state.anno.replay;
      if (!r) return;
      if (!r.playing && r.ms >= r.totalMs) r.ms = 0;
      r.playing = !r.playing;
      drawAnno(); renderDrawBar();
      if (r.playing) scheduleAnnoReplayTick();
    }
    function restartAnnoReplay() {
      const r = state.anno.replay;
      if (!r) return;
      r.ms = 0; r.playing = true;
      drawAnno(); renderDrawBar();
      scheduleAnnoReplayTick();
    }
    function seekAnnoReplay(ms) {
      const r = state.anno.replay;
      if (!r) return;
      r.ms = Math.max(0, Math.min(r.totalMs, Math.round(ms)));
      drawAnno(); renderDrawBar();
    }
    function stepAnnoReplay(delta) {
      const r = state.anno.replay;
      if (!r || !r.timeline.items.length) return;
      r.playing = false;
      const items = r.timeline.items;
      if (delta > 0) {
        const hit = items.find((it) => it.endMs > r.ms);
        r.ms = hit ? hit.endMs : r.totalMs;
      } else if (delta < 0) {
        let hit = null;
        for (let i = items.length - 1; i >= 0; i--) { if (items[i].endMs < r.ms) { hit = items[i]; break; } }
        r.ms = hit ? hit.endMs : 0;
      }
      drawAnno(); renderDrawBar();
    }
    function setAnnoReplaySpeed(sp) {
      const a = state.anno;
      a.replaySpeed = sp;
      if (a.replay) a.replay.speed = sp;
      renderDrawBar();
    }
    /** 畫筆工具列（或筆跡回放控制列；顯示在盤面上方） */
    function renderDrawBar() {
      const bar = $('drawBar'), a = state.anno;
      if (!bar || !AN) return;
      if (a.replay) {
        const r = a.replay, items = r.timeline.items;
        let idx = 0;
        items.forEach((it) => { if (r.ms > it.startMs) idx++; });
        const fmt = (ms) => (ms / 1000).toFixed(1) + 's';
        bar.innerHTML = '<div id="annoReplayBar" class="dsrow" style="align-items:center;gap:6px;flex-wrap:wrap">' +
          '<button type="button" class="pchip on" data-draw="rpPlay">' + (r.playing ? '⏸ 暫停' : '▶ 播放') + '</button>' +
          '<button type="button" class="mini" data-draw="rpRestart" title="從頭重播">↺ 重播</button>' +
          '<button type="button" class="mini" data-draw="rpPrev"' + (r.ms > 0 ? '' : ' disabled') + ' title="上一筆">⏮</button>' +
          '<button type="button" class="mini" data-draw="rpNext"' + (r.ms < r.totalMs ? '' : ' disabled') + ' title="下一筆">⏭</button>' +
          '<span class="meta" id="annoReplayStatus">' + idx + '/' + items.length + ' 筆・' + fmt(r.ms) + '/' + fmt(r.totalMs) + '</span>' +
          AN.REPLAY_SPEEDS.map((sp) => '<button type="button" class="pchip' + (r.speed === sp ? ' on' : '') + '" data-draw="rpSpeed" data-v="' + sp + '">' + sp + '×</button>').join('') +
          '<button type="button" class="mini" data-draw="rpClose" title="結束回放">✕ 結束</button></div>' +
          (r.totalMs > 0 ? '<input type="range" id="annoReplaySlider" min="0" max="' + r.totalMs + '" value="' + r.ms + '" style="width:100%;margin-top:4px">' : '');
        const sl = $('annoReplaySlider');
        if (sl) sl.oninput = () => seekAnnoReplay(+sl.value);
        return;
      }
      if (!a.editing) { bar.innerHTML = ''; return; }
      const chip = (act, v, label, on, style) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-draw="' + act + '" data-v="' + escHtml(String(v)) + '"' +
        (style ? ' style="' + style + '"' : '') + '>' + escHtml(label) + '</button>';
      const note = (t) => '<span class="meta">' + t + '</span>';
      const sel = annoSel(), kind = sel ? sel.k : a.tool;
      const sizes = (cur) => note('字級') + AN.TEXT_SIZES.map(([l, v]) => chip('size', v, l, cur === v)).join('');
      const huaStyle = (h) => (AN.HUA_COLORS[h] ? 'color:' + AN.HUA_COLORS[h] + ';font-weight:700' : '');
      let opts = '';
      if (kind === 'fly') opts = AN.HUA.map((h) => chip('hua', h, h, (sel ? sel.t : a.flyHua) === h, huaStyle(h))).join('') + (sel ? '' : note('從一宮拖到另一宮；點同一宮是自化'));
      else if (kind === 'stamp') opts = (sel ? '' : AN.STAMPS.map(([v, l]) => chip('stamp', v, l, a.stamp === v, huaStyle(v))).join('')) + sizes(sel ? AN.fontRatio(sel) : a.textSize);
      else if (kind === 'text') opts = sizes(sel ? sel.f : a.textSize) + chip('bg', '', '底色', sel ? !!sel.b : a.textBg) + (sel ? '<button type="button" class="mini" data-draw="selText">✎ 改文字</button>' : '');
      else if (kind === 'laser') opts = note('放開後約 2 秒自動消失，不會存檔');
      else if (kind === 'select') opts = note('點一下筆跡選取，拖曳可移動（飛化箭頭固定在宮位）');
      if (sel) {
        if ((sel.l || 0) !== a.active && a.layers[a.active]) opts += '<button type="button" class="mini" data-draw="selLayer">移到「' + escHtml(a.layers[a.active].n) + '」</button>';
        opts += '<button type="button" class="mini" data-draw="selDel">🗑 刪除</button>';
      }
      const curColor = sel ? sel.c : a.color, curWidth = sel ? sel.w : a.width;
      bar.innerHTML = '<div class="dsrow">' + Object.keys(AN.TOOLS).map((k) => chip('tool', k, AN.TOOLS[k], a.tool === k)).join('') + '</div>' +
        (opts ? '<div class="dsrow annoopts">' + opts + '</div>' : '') +
        '<div class="dsrow">' + AN.COLORS.map((c) => '<button type="button" class="swatch' + (curColor === c ? ' on' : '') + '" data-draw="color" data-v="' + c +
          '" style="background:' + c + '" aria-label="顏色"></button>').join('') +
        AN.WIDTHS.map(([l, w]) => chip('width', w, l, curWidth === w)).join('') +
        '<button type="button" class="mini" data-draw="undo"' + (a.undo.length ? '' : ' disabled') + '>↶ 復原</button>' +
        '<button type="button" class="mini" data-draw="redo"' + (a.redo.length ? '' : ' disabled') + '>↷ 重做</button>' +
        '<button type="button" class="mini" data-draw="replay"' + (AN.visibleStrokes(a.strokes, a.layers).length ? '' : ' disabled') + '>▶ 回放</button>' +
        '<button type="button" class="mini" data-draw="clear"' + (a.strokes.length ? '' : ' disabled') + '>清除</button>' +
        '<button type="button" class="go" data-draw="done">完成</button></div>' +
        '<div class="dsrow annolayers">' + note('圖層') + a.layers.map((l, i) => chip('layer', i, l.n, a.active === i) +
          '<button type="button" class="mini" data-draw="eye" data-v="' + i + '" title="' + (l.h ? '顯示' : '隱藏') + '「' + escHtml(l.n) + '」">' + (l.h ? '🙈' : '👁') + '</button>').join('') +
        (a.layers.length < AN.MAX_LAYERS ? '<button type="button" class="mini" data-draw="layerAdd" title="新增圖層">＋ 圖層</button>' : '') +
        '<button type="button" class="mini" data-draw="layerRename" title="目前圖層改名">改名</button>' +
        (a.layers.length > 1 ? '<button type="button" class="mini" data-draw="layerDel" title="刪除目前圖層與這一層的筆跡">刪除圖層</button>' : '') +
        chip('stylus', '', '只用觸控筆畫', annoStylusOnly()) + '</div>' +
        (a.limitHit ? '<p class="meta" style="color:#b3121b;font-weight:600;">已達筆跡上限（每張盤 ' + AN.MAX_STROKES + ' 筆、' + AN.MAX_TOTAL_POINTS.toLocaleString('en-US') + ' 點），請擦掉部分筆跡再畫</p>' : '') +
        '<p class="meta">' + (savedEntry() ? '筆跡自動存在這張命盤，隨備份帶走；畫筆模式時暫停點宮位' : '這張盤還沒儲存：筆跡先留在畫面上，儲存命盤後才會保存') +
        (annoStylusOnly() ? '；手指一指捲動、兩指縮放' : '') + '</p>';
    }
    function onDrawBarClick(e) {
      const b = e && e.target && e.target.closest ? e.target.closest('[data-draw]') : null;
      const a = state.anno;
      if (!b || b.disabled) return;
      const v = b.dataset.v, sel = annoSel();
      switch (b.dataset.draw) {
        case 'tool':
          if (a.tool !== v) { a.selected = null; a.moving = null; }
          a.tool = v; a.preview = null; drawAnno();
          break;
        case 'color':
          a.color = v;
          if (sel && sel.k !== 'fly') { annoReplaceSelected(Object.assign({}, sel, { c: v })); return; }
          break;
        case 'width':
          a.width = +v;
          if (sel && sel.k !== 'text' && sel.k !== 'stamp') { annoReplaceSelected(Object.assign({}, sel, { w: +v })); return; }
          break;
        case 'size':
          a.textSize = +v;
          if (sel && (sel.k === 'text' || sel.k === 'stamp')) { annoReplaceSelected(Object.assign({}, sel, { f: +v })); return; }
          break;
        case 'bg': {
          const on = sel ? !sel.b : !a.textBg;
          a.textBg = on;
          if (sel && sel.k === 'text') {
            const n = Object.assign({}, sel);
            if (on) n.b = true; else delete n.b;
            annoReplaceSelected(n);
            return;
          }
          break;
        }
        case 'stamp': a.stamp = v; break;
        case 'hua':
          a.flyHua = v;
          if (sel && sel.k === 'fly') { annoReplaceSelected(Object.assign({}, sel, { t: v, c: AN.HUA_COLORS[v] })); return; }
          break;
        case 'selDel':
          if (sel) {
            const i = a.selected;
            a.selected = null;
            annoCommit(a.strokes.filter((_, k) => k !== i));
            if (state.recActive) recordEvent('erase', { index: i });
          }
          return;
        case 'selLayer':
          if (sel) annoReplaceSelected(Object.assign({}, sel, { l: a.active }));
          return;
        case 'selText':
          if (sel && sel.k === 'text') annoAskText(sel.t, (t) => annoReplaceSelected(Object.assign({}, sel, { t })));
          return;
        case 'layer': {
          const i = +v;
          if (!a.layers[i]) return;
          a.active = i;
          if (a.layers[i].h) { annoCommit(a.strokes, AN.setLayerHidden(annoDoc(), i, false).layers); return; }
          break;
        }
        case 'eye': {
          const i = +v;
          if (!a.layers[i]) return;
          const hidden = !a.layers[i].h;
          annoCommit(a.strokes, AN.setLayerHidden(annoDoc(), i, hidden).layers);
          if (state.recActive) recordEvent('layer_toggle', { layer: i, hidden });
          return;
        }
        case 'layerAdd':
          annoAskName('新增圖層', AN.suggestLayerName(a.layers), (n) => {
            const d = AN.addLayer(annoDoc(), n);
            a.active = d.layers.length - 1;
            annoCommit(d.strokes, d.layers);
          });
          return;
        case 'layerRename': {
          const i = a.active;
          annoAskName('圖層改名', a.layers[i].n, (n) => { const d = AN.renameLayer(annoDoc(), i, n); annoCommit(d.strokes, d.layers); });
          return;
        }
        case 'layerDel': {
          const i = a.active, n = a.strokes.filter((s) => (s.l || 0) === i).length;
          if (a.layers.length > 1 && (typeof window.confirm !== 'function' || window.confirm('刪除圖層「' + a.layers[i].n + '」？這一層的 ' + n + ' 筆筆跡會一起刪除（可按「復原」找回）'))) {
            const d = AN.deleteLayer(annoDoc(), i);
            if (a.active > i) a.active--;
            a.selected = null;
            annoCommit(d.strokes, d.layers);
          }
          return;
        }
        case 'stylus':
          store('ziwei.prefs', JSON.stringify({ ...prefs(), annoStylusOnly: !annoStylusOnly() }));
          break;
        case 'undo':
          if (a.undo.length) {
            a.redo.push(annoDoc());
            annoRestore(a.undo.pop());
            if (state.recActive) recordEvent('undo', {});
          }
          break;
        case 'redo': if (a.redo.length) { a.undo.push(annoDoc()); annoRestore(a.redo.pop()); } break;
        case 'replay': startAnnoReplay(); return;
        case 'rpPlay': toggleAnnoReplay(); return;
        case 'rpRestart': restartAnnoReplay(); return;
        case 'rpPrev': stepAnnoReplay(-1); return;
        case 'rpNext': stepAnnoReplay(1); return;
        case 'rpSpeed': setAnnoReplaySpeed(+v); return;
        case 'rpClose': stopAnnoReplay(); return;
        case 'clear':
          if (a.strokes.length && (typeof window.confirm !== 'function' || window.confirm('清除這張盤所有圖層的筆跡？（清除後仍可按「復原」找回）'))) { a.selected = null; annoCommit([]); }
          return;
        case 'done': setAnnoEditing(false); return;
        default: return;
      }
      renderDrawBar();
    }

    return {
      annoDoc, syncAnno, annoCommit, drawAnno, bindAnnoLayer, setAnnoEditing, stopAnnoReplay,
      startAnnoReplay, renderDrawBar, onDrawBarClick,
    };
  }

  return { create };
});
