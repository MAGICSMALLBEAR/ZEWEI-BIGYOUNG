/* 手機版介面邏輯：排盤、十二宮、解讀 */
(function () {
  'use strict';

  const APP_VERSION = '0.78.0';
  const APP_SW_VERSION = 'v88';
  window.ZIWEI_VERSION = { version: APP_VERSION, sw: APP_SW_VERSION };

  const Z = window.Ziwei;
  const X = window.ZiweiExtra;
  const KB = window.KB;
  const PR = window.ZiweiPrefs;
  const B = window.Bazi;
  const LS = window.ZiweiStorage || (typeof require === 'function' ? require('./storage.js') : null);
  const LIB = window.ZiweiLibrary || (typeof require === 'function' ? require('./library_store.js') : null);
  const disk = LS.create(() => globalThis.localStorage, (error) => {
    const hint = document.getElementById('hint');
    if (hint) { hint.textContent = error.message; hint.className = 'warn'; }
    let banner = document.getElementById('storageWarning');
    if (!banner && document.body) {
      banner = document.createElement('div');
      banner.id = 'storageWarning';
      banner.setAttribute('role', 'alert');
      banner.style.cssText = 'position:fixed;left:12px;right:12px;bottom:16px;z-index:1100;padding:12px;border-radius:8px;background:#9b2424;color:white';
      const message = document.createElement('p'); message.textContent = error.message; banner.appendChild(message);
      const backup = document.createElement('button'); backup.textContent = '匯出已存資料'; backup.onclick = exportBackup; banner.appendChild(backup);
      const close = document.createElement('button'); close.textContent = '關閉提示'; close.onclick = () => banner.remove(); banner.appendChild(close);
      document.body.appendChild(banner);
    }
  });
  disk.recover();
  // 真瀏覽器檢查（tools/pwa_browser_check）用的儲存接點；一般操作不受影響
  window.__ziweiDisk = disk;
  let aiUi = null;
  let organizerUi = null;
  let researchUi = null;
  const organizerCore = () => window.ZiweiOrganizer || require('./organizer.js');
  function research() {
    if (researchUi) return researchUi;
    const B = window.ZiweiBackup;
    const R = window.ZiweiResearch || require('./research.js');
    const I = window.ZiweiChartImport || require('./chart_import.js');
    const ui = window.ZiweiResearchUi || require('./research_ui.js');
    researchUi = ui.create({
      $, B, R, I, esc: escHtml, showSheet, setAction: fn => { state.sheetAct = fn; },
      data: () => B.toBackup(snapshot()).data,
      save: value => {
        const snap = snapshot(), extra = { ...snap.extra };
        for (const key of ['events','partners','places','assessments','snapshots','recovery','followups','settings']) {
          if (value[key] !== undefined) extra[key] = value[key];
        }
        const active = state.loadedRecord?.id;
        const redirect = value.recovery?.find(r => r.key === active && r.mergedInto && r.state !== 'restored');
        disk.batch({
          'ziwei.history': JSON.stringify([...value.records.map(B.toPwaRecord), ...snap.history.filter(r => !r.saved)]),
          'ziwei.divinations': JSON.stringify(value.divinations),
          'ziwei.learning': JSON.stringify(value.learning),
          'ziwei.appExtra': JSON.stringify(extra),
        });
        if (redirect) {
          const retained = value.records.find(r => r.id === redirect.mergedInto);
          if (retained) applyInput(B.toPwaRecord(retained));
        }
        personal().reminder();
        organizer().reminder();
        renderSummary();
      },
      openTarget: openOrganizerTarget, palaces: Z.PALACE_NAMES,
      chart: record => chartOfInput(B.toPwaRecord(record)),
      period: researchPeriod,
      year: () => state.ov?.year || new Date().getFullYear(),
      topics: () => window.TOPICS?.topics || [],
      chartChapters: (record, year, form) => researchChapters(chartOfInput(B.toPwaRecord(record)), year, form),
      materials: async () => {
        if (!teachersReady()) await loadTeachers();
        return window.ZiweiLearn.searchIndexFrom(window.KB,window.TEACHERS || {entries:[]},window.PATTERNS || {patterns:[]},window.LECTURES || {episodes:[]});
      },
      download: (name, text, mime) => saveBlob(new Blob([text], { type: mime + ';charset=utf-8' }), name),
      print: text => printResearchText(text, '紫微斗數整合報告'),
      openSource: source => {
        if (source.book && source.page != null) return openLecture(source.book, source.page);
        if (window.LECTURES?.episodes.some(c => c.video === source.video)) return openLectures('全部', {video: source.video, time: source.time});
        if (source.video != null && source.time) playVideo(source.video, source.time);
      },
      sourceText: raw => window.ZiweiLearn.sourceText(raw || {}),
      matches: (material, query) => window.ZiweiLearn.matches(material, query),
      today: organizerCore().today,
      school: readSchoolStore,
      placesReady: () => CT()?.fetchTable().catch(() => {}),
      resolvePlace: csvPlace,
      ai: () => aiFeature().currentSettings(),
      categories: () => uniq([...CHART_CATS, ...jsonList('ziwei.categories')]),
    });
    return researchUi;
  }

  function researchPeriod(chart, year) {
    const annual = Z.yearPeriod(chart, year);
    try {
      const decade = Z.decadeOf(chart, year - chart.lunar.year + 1);
      return annual.label + '・' + decade.kind + ' ' + decade.label;
    } catch (_) {
      return annual.label + '・大限超出排盤範圍';
    }
  }

  function researchChapters(chart, year, form) {
    const lines = [];
    if (form.summary) {
      lines.push(['【命盤摘要】', chart.bureau + '・命宮 ' + Z.ZHI[chart.mingIndex] + '・身宮 ' + Z.ZHI[chart.shenIndex],
        researchPeriod(chart, year)].join('\n'));
    }
    for (const id of form.topics) {
      const report = Z.topicReport(chart,year,id,window.TOPICS,effectivePatterns(),'流年',null,false);
      lines.push(['【流年主題・' + report.title + '】', report.question, report.verdict,
        ...report.palaces.map(p => pn(p.name) + '・吉 ' + p.good.score + '/4・凶 ' + p.bad.score + '/4'),
        ...report.notes,
        ...(form.sources ? ['出處 ' + window.ZiweiLearn.sourceText(report.source)] : []),
      ].join('\n'));
    }
    return lines;
  }
  function organizer() {
    if (!organizerUi) {
      const ui = window.ZiweiOrganizerUi || require('./organizer_ui.js');
      organizerUi = ui.create({ $, O: organizerCore(), B: window.ZiweiBackup, escHtml, showSheet, closeSheet, snapshot, state: () => state, applyInput,
        commit: commitOrganizer, openTarget: openOrganizerTarget, backupReminder: () => personal().reminder(),
        snippet: (item, query) => window.ZiweiLearn.snippet(item, query),
        sourceHtml: srcHtml, openCourse: (video, time) => openLectures('全部', {video, time}),
        saveCalendar: (ics) => saveBlob(new Blob([ics], {type:'text/calendar'}), 'ziwei-review.ics'),
        materials: async () => {
          if (!teachersReady()) await loadTeachers();
          const items = window.ZiweiLearn.searchIndexFrom(window.KB,window.TEACHERS || {entries:[]},window.PATTERNS || {patterns:[]},window.LECTURES || {episodes:[]});
          const labels = {};
          for (const c of window.LECTURES?.episodes || []) { labels['course:'+c.video] = '第 '+c.lesson+' 節 '+c.title; for (const s of c.sections || []) labels['section:'+c.video+':'+s.time] = c.title+'・'+s.title; }
          return {items,labels};
        } });
    }
    return organizerUi;
  }
  function commitOrganizer(data) {
    const snap = snapshot(), B = window.ZiweiBackup, extra = {...snap.extra};
    for (const key of ['events','partners','places','assessments','snapshots','recovery','followups','settings']) if (data[key] !== undefined) extra[key] = data[key];
    disk.batch({'ziwei.history':JSON.stringify([...(data.records || []).map(B.toPwaRecord),...snap.history.filter(r=>!r.saved)]), 'ziwei.divinations':JSON.stringify(data.divinations || []), 'ziwei.appExtra':JSON.stringify(extra)});
  }
  function openOrganizerTarget(section,id) {
    const snap=snapshot(), B=window.ZiweiBackup, value=B.toBackup(snap).data;
    const row=(value[section] || []).find(r=>r.id===id); if(!row) throw new Error('原始資料已不存在');
    if(section==='snapshots') { personal().openSnapshot(row); return; }
    if(section==='divinations') { state.divView=null; openDivRecords(null,id); return; }
    const exact=value.records.find(r=>B.identity(r)===row.profile), aliases=value.records.filter(r=>[r.date,r.gender,r.place || ''].join('|')===row.profile);
    const rec=exact || (aliases.length===1 ? aliases[0]:null);
    if(rec) { state.eventSnapshotOverride={input:rec,profile:row.profile,organizer:true};state.eventChartOverride=chartOfInput(B.toPwaRecord(rec)); }
    else if(currentEventOwner().matches(row)) { state.eventSnapshotOverride=null;state.eventChartOverride=null; }
    else {
      showSheet('<h2>'+escHtml(row.title)+'</h2><p>'+escHtml(row.year+'・'+(row.notes || '')+'・'+(row.outcome || '待驗證'))+'</p><button data-act="orgEventSchedule">安排回驗</button>');
      state.sheetAct=a=>{if(a.act==='orgEventSchedule') organizer().schedule('events',id);};return;
    }
    openEventLogModal('log',row.year,id);
  }
  let personalUi = null;
  function personal() {
    if (!personalUi) {
      const feature = window.ZiweiPersonalUi || (typeof require === 'function' ? require('./personal_ui.js') : null);
      personalUi = feature.create({ $, Z, B: window.ZiweiBackup, P: window.ZiweiPersonal || require('./personal_data.js'), C: window.ZiweiCompare || require('./chart_comparison_tools.js'),
        escHtml, showSheet, closeSheet, store, history, saveBlob, snapshot, readAppExtra, writeAppExtra, currentInput, chartOfInput, birthTime, applyInput, readSchoolStore, writeSchoolStore, submit, exportBackup, openEncryptedBackup: openEncryptedBackupSheet, restoreBackupObject: (obj) => openRestore(window.ZiweiBackup.parseBackup(JSON.stringify(obj))), organizerReminder: () => organizer().reminder(), schedule: (section,id) => organizer().schedule(section,id),
        state: () => state, openEvents: (s) => {
          const C = window.ZiweiCompare || require('./chart_comparison_tools.js');
          state.eventSnapshotOverride = s;
          state.eventChartOverride = C.snapshotChart(Z, s, s.effectiveBirth ? null : chartOfInput(window.ZiweiBackup.toPwaRecord(s.input)));
          openEventLogModal();
        } });
    }
    return personalUi;
  }
  if (typeof window.addEventListener === 'function') window.addEventListener('error', (e) => {
    if (e.error instanceof LS.StorageError) e.preventDefault();
  });
  /** 顯示用宮名（宮名切換）；內部查表一律用原名 */
  const pn = (n) => (PR ? PR.pn(n) : n);
  /** HTML 裡帶「宮」的宮名換成顯示名稱；<!--raw-->…<!--/raw--> 內的原文（逐字稿、講義）不動 */
  const ptext = (html) => (PR ? String(html).split(/(<!--raw-->[\s\S]*?<!--\/raw-->)/)
    .map((seg) => (seg.startsWith('<!--raw-->') ? seg : PR.palaceText(seg))).join('') : html);
  const byId = {};
  KB.entries.forEach((e) => { byId[e.id] = e; });

  const full = (p) => (p === '交友' ? '僕役宮' : (p.endsWith('宮') ? p : p + '宮'));
  const starEntry = (star, palace) => byId['star.' + star + '.' + full(palace)];
  const palaceEntry = (palace) => byId['palace.' + full(palace)];
  const natureEntry = (star) => byId['nature.' + star];

  const MAIN = new Set(Z.MAIN_STARS);

  // 盤面精簡度與配色（與 App lib/board_style.dart 相同的鍵與規則）
  const BOARD_DENSITIES = { compact: '精簡', standard: '標準', full: '完整' };
  const BOARD_DENSITY_DESC = {
    compact: '只留主星、四化與六吉六煞（左右昌曲魁鉞、羊陀火鈴空劫）及祿存天馬',
    standard: '所有輔星，不列神煞雜曜與十二神',
    full: '所有輔星＋神煞雜曜＋十二神，運限宮名兩層',
  };
  const COMPACT_AUX = new Set(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '祿存', '天馬']);
  // 盤面配色：色票在 board_themes.js（由 knowledge/board_themes.json 產生，與 App 相同），每個主題淺深各一組
  const BT = window.ZiweiBoardThemes || { THEME_NAMES: { default: '預設' }, THEME_HUA: { default: 'classic' }, THEME_COLORS: {}, HUA_NAMES: {}, HUA_COLORS: {} };
  const BOARD_THEMES = BT.THEME_NAMES;
  const THEME_NOTES = {
    default: '白底黑字，最接近一般排盤軟體', traditional: '紙本命盤的紅框紅主星', paper: '米色紙張、咖啡色字',
    purple: '淡紫底、深紫字', celadon: '天青淡綠底、墨綠字', indigo: '淡藍底、藏青字', darkGold: '深色為曜石黑金，淺色為象牙金',
    contrast: '純黑白底、加深的吉煞色，戶外或看不清時用', eyecare: '暖色低藍光，晚上看盤不刺眼', ink: '黑白灰，列印與黑白分享用',
  };
  const huaSchemeOf = (p) => (BT.HUA_NAMES[p.huaScheme] ? p.huaScheme : (BT.THEME_HUA[boardThemeOf(p)] || 'classic'));
  const LAYER_VAR = { '本命': 'n', '大限': 'd', '流年': 'a', '小限': 'xx', '流月': 'fm', '流日': 'fd', '流時': 'fh' };
  /** 主題與四化配色 → CSS 變數（--b-* 盤面角色、--h-* 祿權科忌、--l-* 層色標籤、--lb-* 運限宮名） */
  function themeVars(p, dark, theme, hua) {
    const m = dark ? 'dark' : 'light';
    const t = theme || boardThemeOf(p);
    const c = (BT.THEME_COLORS[t] || {})[m];
    const h = (BT.HUA_COLORS[hua || huaSchemeOf(p)] || {})[m];
    if (!c || !h) return {};
    const v = {};
    Object.keys(c).forEach((k) => { v['--b-' + k] = c[k]; });
    v['--b-grid'] = t === 'default' ? '' : c.border;   // 預設主題沿用淺色格線
    v['--bg'] = c.page; v['--accent'] = c.accent;
    [['祿', 'lu'], ['權', 'quan'], ['科', 'ke'], ['忌', 'ji']].forEach(([k, s]) => { v['--h-' + s] = h['hua.' + k]; });
    Object.keys(LAYER_VAR).forEach((k) => {
      v['--l-' + LAYER_VAR[k]] = h['layer.' + k];
      v['--lb-' + LAYER_VAR[k]] = h['label.' + k] || h['layer.' + k];
    });
    v['--on-badge'] = h.onBadge;
    return v;
  }
  /** 星曜顏色：淺色模式有選配色盤（或自訂）就用，否則跟隨主題；深色一律用主題的深色星曜色 */
  function starColorsFor(p, dark) {
    const c = (BT.THEME_COLORS[boardThemeOf(p)] || {})[dark ? 'dark' : 'light'];
    const custom = PR && !dark && (PR.STAR_COLOR_PRESETS[p.starPreset] || (p.starColors && !p.starPreset));
    if (custom || !c) return PR ? PR.starColorsOf(p) : {};
    return { major: c.main, auspicious: c.good, inauspicious: c.bad, auxiliary: c.minor };
  }
  const densityOf = (p) => (BOARD_DENSITIES[p.boardDensity] ? p.boardDensity : 'standard');
  // 十二宮方位（同 board_style.dart palaceDirections）：上南下北、左東右西，依主方向標在盤外哪一側
  const PALACE_DIRECTIONS = ['正北方', '北偏東', '東偏北', '正東方', '東偏南', '南偏東', '正南方', '南偏西', '西偏南', '正西方', '西偏北', '北偏西'];
  const directionSide = (z) => {
    const d = PALACE_DIRECTIONS[z];
    return { '南': 'top', '北': 'bottom', '東': 'left', '西': 'right' }[d[0] === '正' ? d[1] : d[0]];
  };
  const boardThemeOf = (p) => (BOARD_THEMES[p.boardTheme] ? p.boardTheme : 'default');

  // 各老師條目（knowledge/jian.json、wu.json）：依「類型｜星（排序）｜宮」索引
  // teachers.js 約 860 KB，啟動時不載入：首頁畫好後背景載入，用到時還沒好就等它（loadTeachers）
  let TEACH = null;
  let teachersLoading = null, teachersFailed = false;
  const teachEntries = () => (window.TEACHERS && window.TEACHERS.entries) || [];
  function teachIndex() {
    if (!TEACH && window.TEACHERS) {
      TEACH = {};
      teachEntries().forEach((e) => {
        const key = e.type + '|' + (e.stars ? e.stars.slice().sort().join('+') : e.star || '') + '|' + (e.palace || e.field || '');
        (TEACH[key] = TEACH[key] || []).push(e);
      });
    }
    return TEACH || {};
  }
  const teach = (type, stars, palace) => teachIndex()[type + '|' + stars.slice().sort().join('+') + '|' + palace] || [];
  const teachersReady = () => !!window.TEACHERS || teachersFailed;
  function loadTeachers() {
    if (teachersReady()) return Promise.resolve();
    if (!teachersLoading) {
      teachersLoading = new Promise((resolve) => {
        const el = document.createElement('script');
        el.src = 'teachers.js';
        el.onload = () => resolve();
        el.onerror = () => { teachersFailed = true; resolve(); };
        document.head.appendChild(el);
      });
    }
    return teachersLoading;
  }
  /** 需要三師教材的動作：已載入就直接做，否則載完再做 */
  const withTeachers = (fn) => (teachersReady() ? fn() : loadTeachers().then(fn));

  /** 本宮各老師說法：主星、雙星組合、四化在宮；星性與十二宮規則收在可展開區塊 */
  function teacherHtml(chart, p) {
    if (!teachersReady()) {
      // 還沒載完：先放占位，載完後換成內容（宮位面板已換別宮就不動）
      loadTeachers().then(() => {
        const box = $('tchLoading');
        if (box && box.dataset.palace === p.name && state.chart === chart) box.outerHTML = teacherHtml(chart, p);
      });
      return '<p class="meta" id="tchLoading" data-palace="' + p.name + '">三師說法載入中…</p>';
    }
    const mains = p.stars.filter((s) => MAIN.has(s));
    const items = [];
    mains.forEach((s) => teach('star_palace', [s], p.name).forEach((e) => items.push([s + '在' + pn(p.name), e])));
    if (mains.length === 2) teach('star_palace', mains, p.name).forEach((e) => items.push([mains.join('') + '在' + pn(p.name) + (e.topic ? '（' + e.topic + '）' : ''), e]));
    p.stars.filter((s) => !MAIN.has(s)).forEach((s) => teach('star_palace', [s], p.name).forEach((e) => items.push([(e.topic || s) + '在' + pn(p.name), e])));
    Object.keys(p.sihua).forEach((s) => teach('sihua_palace', ['化' + p.sihua[s]], p.name)
      .forEach((e) => items.push(['化' + p.sihua[s] + '在' + pn(p.name) + '（' + s + '）', e])));
    const seen = new Set();
    let html = items.filter(([, e]) => !seen.has(e.id) && seen.add(e.id)).map(([title, e]) => '<div class="tch"><span class="k">' + e.teacher + '・' + title + '</span>' +
      '<span class="v">' + e.text.join('；') + '</span>' + srcHtml(e.source) +
      (e.detail ? '<details class="notes"><summary>逐字稿</summary><p><!--raw-->' + e.detail + '<!--/raw--></p></details>' : '') + '</div>').join('');
    if (mains.length === 2) teach('combo_nature', mains, '特點').forEach((e) => {
      html = '<div class="tch"><span class="k">' + e.teacher + '・' + mains.join('') + ' 特點</span><span class="v">' + e.text.join('；') +
        '</span>' + srcHtml(e.source) + '</div>' + html;
    });
    const nat = [];
    mains.forEach((s) => ['人物形象', '事件形象', chart.gender + '命'].forEach((f) =>
      teach('star_nature', [s], f).forEach((e) => nat.push(e.teacher + '・' + s + ' ' + f + '：' + e.text.join('；')))));
    Object.keys(p.sihua).forEach((s) => ['人物形象', '事件形象'].forEach((f) => {   // 本宮生年四化的四化牌卡
      const k = s + '化' + p.sihua[s];
      teach('star_nature', [k], f).forEach((e) => nat.push(e.teacher + '・' + k + ' ' + f + '：' + e.text.join('；')));
    }));
    if (nat.length) html += '<details class="notes"><summary>星性（' + nat.length + '）</summary>' + nat.map((x) => '<p>' + x + '</p>').join('') + '</details>';
    const rules = teachEntries().filter((e) => e.type === 'palace_rule' && e.palace === p.name);
    if (rules.length) {
      html += '<details class="notes"><summary>簡少年 ' + pn(p.name) + '宮規則（' + rules.length + '）</summary>' +
        rules.map((e) => '<p><b>' + e.title + '</b>：' + e.text.join('；') + '</p>').join('') + '</details>';
    }
    return html;
  }
  // ---------------------------------------------------------- 三師說法對照（F8，與 App teacher_compare.dart 同一份資料）
  const TC_VERDICT_COLOR = { '分歧': '#b3261e', '一致': '#2e7d32', '各有側重': '#6d5d4b' };
  const TC_TONE_COLOR = { '吉': '#2e7d32', '凶': '#b3261e', '中': '#8a8378' };
  const tcBadge = (v) => '<span style="font-size:11px;padding:0 6px;border:1px solid ' + TC_VERDICT_COLOR[v] + ';color:' + TC_VERDICT_COLOR[v] + ';border-radius:10px;white-space:nowrap">' + escHtml(v) + '</span>';
  const tcSource = (s) => [s.book, s.page != null ? 'p' + s.page : '', Array.isArray(s.pages) && s.pages.length ? 'p' + s.pages.join('、') : '',
    s.video != null ? '第 ' + s.video + ' 集' : '', s.time || ''].filter(Boolean).join(' ');
  function teacherCompareCardHtml(it) {
    const meta = [it.sharedThemes.length ? '都談到：' + it.sharedThemes.join('、') : '', it.sharedWords.length ? '共同用詞：' + it.sharedWords.join('、') : ''].filter(Boolean).join('　');
    return (meta ? '<small class="meta">' + escHtml(meta) + '</small>' : '') + it.views.map((v) =>
      '<div class="tch"><span class="k">' + escHtml(v.teacher) + ' <small style="color:' + TC_TONE_COLOR[v.tone] + '">' + (v.tone === '中' ? '中性描述' : '偏' + v.tone) + '</small></span>' +
      '<span class="v">' + escHtml(v.text) + '</span><small class="meta">' + escHtml([v.pos.length ? '吉詞：' + v.pos.join('、') : '', v.neg.length ? '凶詞：' + v.neg.join('、') : '',
        tcSource(v.source || {}) ? '出處：' + tcSource(v.source || {}) : ''].filter(Boolean).join('　')) + '</small></div>').join('');
  }
  const teacherCompareTitle = (it) => it.subject + '在' + pn(it.palace);
  /** 宮位面板的「三師對照」：先放占位，資料下載後填入（已換別宮就不動） */
  function teacherCompareSlot(chart, p) {
    const TC = window.ZiweiTeacherCompare;
    if (!TC || typeof fetch !== 'function') return '';
    TC.load().then((tc) => {
      const box = $('tcmpSlot');
      if (!box || box.dataset.palace !== p.name || state.chart !== chart) return;
      const list = tc.forPalace(p.name, p.stars, p.sihua);
      box.innerHTML = list.length ? '<h3>三師對照（' + list.length + ' 項）</h3>' + list.map((it) =>
        '<details class="rec" style="display:block" data-tc="' + escHtml(it.key) + '"><summary>' + escHtml(teacherCompareTitle(it)) + ' ' + tcBadge(it.verdict) + '</summary>' +
        teacherCompareCardHtml(it) + '</details>').join('') + '<p class="meta">吉凶傾向依關鍵詞自動判讀，只用來找值得對照原文的地方。</p>' : '';
    }).catch(() => {});
    return '<div id="tcmpSlot" data-palace="' + escHtml(p.name) + '"></div>';
  }
  /** 瀏覽全部對照：依「分歧／各有側重／一致」篩選、搜尋星名宮名或說法 */
  function openTeacherCompareModal(verdict, query) {
    const TC = window.ZiweiTeacherCompare;
    if (!TC) return;
    verdict = verdict === undefined ? '分歧' : verdict;
    query = query || '';
    showSheet('<h2>三師說法對照</h2><p class="meta">載入中…</p>');
    TC.load().then((tc) => {
      const counts = Object.fromEntries(TC.VERDICTS.map((v) => [v, tc.filter(v, '').length]));
      const list = tc.filter(verdict, query);
      const chip = (v, label) => '<button type="button" class="pchip' + (verdict === v ? ' on' : '') + '" data-tcv="' + (v == null ? '' : v) + '">' + label + '</button>';
      showSheet('<h2>三師說法對照</h2><p class="meta">同一顆星（或四化）在同一宮，三位老師怎麼說：分歧＝有人偏吉、有人偏凶；各有側重＝沒有衝突但重點不同；一致＝吉凶傾向相同。' + escHtml(tc.note) + '</p>' +
        '<div class="dsrow">' + TC.VERDICTS.map((v) => chip(v, v + ' ' + counts[v])).join('') + chip(null, '全部 ' + tc.items.length) + '</div>' +
        '<div class="synform"><input id="tcQuery" placeholder="星名、宮名或說法（例如 天機、夫妻、固執）" value="' + escHtml(query) + '"><button type="button" class="mini" id="tcGo">搜尋</button></div>' +
        '<p class="meta">' + list.length + ' 項</p>' +
        list.slice(0, 200).map((it) => '<div class="rec" style="display:block"><b>' + escHtml(teacherCompareTitle(it)) + '</b> ' + tcBadge(it.verdict) + teacherCompareCardHtml(it) + '</div>').join('') +
        (list.length > 200 ? '<p class="meta">只列前 200 項，請用搜尋縮小範圍</p>' : ''));
      document.querySelectorAll('[data-tcv]').forEach((b) => { b.onclick = () => openTeacherCompareModal(b.dataset.tcv || null, $('tcQuery') ? $('tcQuery').value : query); });
      const go = () => openTeacherCompareModal(verdict, $('tcQuery').value);
      if ($('tcGo')) $('tcGo').onclick = go;
      if ($('tcQuery')) $('tcQuery').onchange = go;
    }).catch((e) => showSheet('<h2>三師說法對照</h2><p class="meta">載入失敗：' + escHtml(e.message || e) + '</p>'));
  }

  const SHA = new Set(['擎羊', '陀羅', '火星', '鈴星']);

  // 4x4 版面：地支索引 → [col,row]
  const GRID = {
    5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0],
    4: [0, 1], 9: [3, 1],
    3: [0, 2], 10: [3, 2],
    2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3],
  };
  const LAYER_CLASS = { '本命': 'n', '大限': 'd', '流年': 'a', '小限': 'xx', '流月': 'fm', '流日': 'fd', '流時': 'fh' };
  const HL_CLASS = { '本宮': 'hl-self', '對宮': 'hl-szz', '三方': 'hl-szz', '夾宮': 'hl-flank', '暗合': 'hl-anhe' };
  const cellsByIdx = [];

  /** 依目前選擇的流月／流日／流時建立實際週期陣列（無選擇時回空陣列） */
  /** 時間疊盤解析（大耕進階班 p7–9 疊宮；同 App time_stack_part.dart）：流月以下用運限列選好的盤 */
  /** pick：頁內自選日期 { month, leap, day, hour }（null＝跟著「流月・流日・流時」的選擇），只在這頁看，不改盤面 */
  function openTimeStack(focus, scale, pick) {
    const TS = window.ZiweiTimeStack;
    const { chart, ov } = state;
    if (!TS || !chart || !ov) return;
    if (pick === undefined) pick = state.tsPick || null;
    state.tsPick = pick;
    let periods;
    if (pick) periods = TS.stackPeriods(chart, ov.year, pick.month, pick.day, pick.hour, pick.leap);
    else {
      periods = { '大限': ov.decade, '流年': ov.annual, '小限': ov.small };
      activeFlowPeriods(chart, ov).forEach((per) => { periods[per.kind] = per; });
    }
    const usable = TS.SCALES.filter((s) => TS.WINDOWS[s].every((w) => w === '本命' || periods[w]));
    const sc = usable.includes(scale) ? scale : usable[usable.length - 1];
    const ts = TS.timeStack(chart, sc, periods);
    const topName = {};
    ts.cells.forEach((c) => { topName[c.layers[c.layers.length - 1].name] = c.index; });
    const idx = focus != null ? focus : topName['命宮'];
    const lines = TS.stackReading(ts, idx, (p) => (palaceEntry(p) || {}).summary || p, (s, p) => (starEntry(s, p) || {}).summary || '', pn, {
      natalStars: chart.palaces[idx].stars,
      auxPalace: teachersReady() ? (s, p) => TS.stackAuxText(teach('star_palace', [s], p)) : null,
      rules: window.OVERLAY_RULES || null,
    });
    if (!teachersReady()) loadTeachers().then(() => { if (state.sheetAct && $('tsMonth')) openTimeStack(idx, sc); });
    // 頁內選日期（農曆月、日、時辰）
    const year = ov.year, leapM = Z.leapMonthOf(year);
    const opt = (v, label, on) => '<option value="' + v + '"' + (on ? ' selected' : '') + '>' + label + '</option>';
    let monthOpts = opt('', '流月（不看）', !pick);
    for (let m = 1; m <= 12; m++) {
      monthOpts += opt(m, m + ' 月', pick && pick.month === m && !pick.leap);
      if (m === leapM) monthOpts += opt('L' + m, '閏 ' + m + ' 月', pick && pick.month === m && pick.leap);
    }
    let dayOpts = opt('', '流日（不看）', !pick || pick.day == null);
    if (pick) for (let d = 1; d <= Z.daysInLunarMonth(year, pick.month, pick.leap); d++) dayOpts += opt(d, d + ' 日', pick.day === d);
    let hourOpts = opt('', '流時（不看）', !pick || pick.hour == null);
    if (pick && pick.day != null) Array.from(Z.ZHI).forEach((z, h) => { hourOpts += opt(h, z + '時', pick.hour === h); });
    const now = new Date();
    const today = Z.toLunar({ y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate() });
    const picker = '<div class="dsrow tspick">' +
      '<select id="tsMonth">' + monthOpts + '</select>' +
      '<select id="tsDay"' + (pick ? '' : ' disabled') + '>' + dayOpts + '</select>' +
      '<select id="tsHour"' + (pick && pick.day != null ? '' : ' disabled') + '>' + hourOpts + '</select>' +
      (today.year === year ? '<button type="button" class="mini" data-act="tsNow">現在</button>' : '') +
      (pick ? '<button type="button" class="mini" data-act="tsBar">改回運限列</button>' : '') + '</div>' +
      '<p class="meta">' + (pick ? '在這頁選的日期（' + year + ' 流年），不會改動盤面與運限列。' : '目前跟著「流月・流日・流時」的選擇；在這裡選流月、流日、流時可以看更細的尺度（只在這頁）。') + '</p>';
    const chip = (act, v, label, on, off) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + v + '"' + (off ? ' disabled' : '') + '>' + label + '</button>';
    const lab = (x) => x.layer + pn(x.name);
    const hl = ts.highlights.slice(0, 6).map((i) => {
      const c = ts.cells[i], t = c.layers[c.layers.length - 1];
      return '<span class="r ok" data-act="tsFocus" data-v="' + i + '" style="cursor:pointer;color:' + (c.bad_layers > c.good_layers ? '#b3121b' : '#0a7d32') + (i === idx ? ';font-weight:700' : '') + '">' +
        escHtml(lab(t) + '（' + c.layers.slice(0, -1).reverse().map(lab).join('、') + '）：凶 ' + c.bad_layers + ' 層・吉 ' + c.good_layers + ' 層' +
          (c.reverse ? '・逆反' : '') + (c.weak.length ? '・影響較小' : '')) + '</span>';
    }).join('');
    const style = { head: 'font-size:15px;font-weight:600', pair: 'font-weight:600', note: 'color:#8a5a00', rule: 'color:#6b3fa0', src: 'font-size:11px;color:#8a8378' };
    const html = '<h2>時間疊盤解析</h2><p class="meta">三張盤一組：上面（時間單位小）是在乎與追求，下面是影響的基礎；大限到流時依大耕進階班 p7–9。</p>' +
      '<div class="dsrow">' + TS.SCALES.map((s) => chip('tsScale', s, s, s === sc, !usable.includes(s))).join('') + '</div>' +
      '<p class="meta">疊：' + ts.window.slice().reverse().join('・') + '（由上而下）</p>' + picker +
      '<div class="yd ts"><span class="k">全盤重點</span>' + (hl || '<span class="r">最上層沒有宮位出現四化或煞忌。</span>') + '</div>' +
      '<h3>看哪一宮（' + ts.window[ts.window.length - 1] + '）</h3><div class="dsrow">' +
      Z.PALACE_NAMES.filter((n) => topName[n] != null).map((n) => chip('tsFocus', topName[n], pn(n), topName[n] === idx)).join('') + '</div>' +
      '<div class="yd tsread">' + lines.map(([kind, text]) => '<span class="r ok ts-' + kind + '" style="' + (style[kind] || '') + '">' + escHtml(text) + '</span>').join('') + '</div>' +
      '<button type="button" class="btn secondary" data-act="tsPalace" data-v="' + idx + '">開啟這一格的宮位詳情</button>';
    showSheet(html);
    const pickBase = () => pick || { month: 1, leap: false, day: null, hour: null };
    $('tsMonth').addEventListener('change', (e) => {
      const v = e.target.value;
      openTimeStack(null, v ? '流月' : '流年', v ? { month: +v.replace('L', ''), leap: v[0] === 'L', day: null, hour: null } : null);
    });
    $('tsDay').addEventListener('change', (e) => {
      const v = e.target.value;
      openTimeStack(null, v ? '流日' : '流月', { ...pickBase(), day: v ? +v : null, hour: null });
    });
    $('tsHour').addEventListener('change', (e) => {
      const v = e.target.value;
      openTimeStack(null, v ? '流時' : '流日', { ...pickBase(), hour: v === '' ? null : +v });
    });
    state.sheetAct = (d) => {
      if (d.act === 'tsScale') openTimeStack(null, d.v);
      else if (d.act === 'tsFocus') openTimeStack(+d.v, sc);
      else if (d.act === 'tsPalace') openSheet(+d.v);
      else if (d.act === 'tsNow') {
        const n = new Date();
        openTimeStack(null, '流時', { month: today.month, leap: today.isLeap, day: today.day, hour: Math.floor((n.getHours() + 1) / 2) % 12 });
      } else if (d.act === 'tsBar') openTimeStack(null, null, null);
    };
  }

  function activeFlowPeriods(chart, ov) {
    if (!ov || !state.flow) return [];
    const f = state.flow;
    const mp = Z.monthPeriod(chart, ov.year, f.month, !!f.leap);
    const out = [mp];
    if (f.day != null) {
      const n = Z.daysInLunarMonth(ov.year, f.month, !!f.leap);
      const dayNum = Math.min(f.day, n);
      const dRes = Z.dayPeriod(chart, ov.year, f.month, dayNum, !!f.leap);
      out.push(dRes.period);
      if (f.hour != null) out.push(Z.hourPeriod(chart, dRes.period, f.hour));
    }
    return out;
  }

  /** 點宮位時高亮：本宮、三方四正、夾宮、暗合宮 */
  function highlight(idx) {
    state.hlIdx = idx == null ? null : idx;
    if (state.recActive && !state._recSuppressHooks) {
      recordEvent('palace_select', { palace: state.hlIdx });
    }
    cellsByIdx.forEach((c) => { if (c) Object.values(HL_CLASS).concat('focus-dim').forEach((k) => c.classList.remove(k)); });
    if (idx == null) return;
    const roles = Z.influence(idx);
    roles.forEach(([j, role]) => { if (cellsByIdx[j]) cellsByIdx[j].classList.add(HL_CLASS[role]); });
    // 聚焦遮罩：與本宮無關的宮調暗（同 App board_part.dart _palaceTile 的 dim）
    if (PR.focusMaskOf(prefs())) {
      const keep = new Set(roles.map(([j]) => j));
      cellsByIdx.forEach((c, j) => { if (c && !keep.has(j)) c.classList.add('focus-dim'); });
    }
  }

  const $ = (id) => document.getElementById(id);
  let state = { chart: null, ov: null, relativeTarget: null };

  function combosFor(palace, opp) {
    const here = palace.stars.filter((s) => MAIN.has(s));
    const there = opp.stars.filter((s) => MAIN.has(s));
    const out = [];
    KB.entries.forEach((e) => {
      if (e.type !== 'combo') return;
      if (e.kind === 'opposite') {
        if (here.length === 1 && e.subject === here[0] &&
            e.partners && e.partners.length === there.length &&
            e.partners.every((p) => there.includes(p))) out.push(e);
      } else if (here.length === 2 && e.stars.length === 2 &&
                 e.stars.every((s) => here.includes(s))) out.push(e);
    });
    return out.sort((a, b) => (a.source && a.source.page || 0) - (b.source && b.source.page || 0));
  }

  function reading(chart, idx) {
    const p = chart.palaces[idx];
    const opp = chart.palaces[(idx + 6) % 12];
    const stars = p.stars.filter((s) => MAIN.has(s) || SHA.has(s)).map((s) => ({
      name: s,
      sha: SHA.has(s),
      mark: p.sihua[s] || null,
      text: (starEntry(s, p.name) || {}).summary || '',
      src: (starEntry(s, p.name) || {}).source || null,
      nature: (natureEntry(s) || {}).summary || '',
    }));
    return {
      palace: p.name,
      meaning: (palaceEntry(p.name) || {}).summary || '',
      stars,
      combos: combosFor(p, opp).slice(0, 2),
      empty: p.stars.filter((s) => MAIN.has(s)).length === 0,
    };
  }

  function draw() {
    const { chart, ov } = state;
    const grid = $('grid');
    grid.innerHTML = '';
    const center = document.createElement('div');
    center.id = 'center';
    grid.appendChild(center);
    // 逐步揭露（N6）：0 宮名 → 1 主星 → 2 四化 → 3 輔煞 → 4 運限；未開啟時全部顯示（同 App _revealAt）
    const at = revealAt;

    // 計算 33 顆神煞雜曜
    const extStars = !!prefs().showExtendedStars;
    const shenshaByP = (window.Shensha && state.showShensha !== false && at(3))
      ? window.Shensha.shenshaByPalace(chart, extStars) : null;
    // 十二神（長生、博士、歲前、將前），預設不顯示
    const godsByP = (window.Shensha && state.showGods && at(3)) ? window.Shensha.twelveGodsOf(chart) : null;
    // 自化標記：↻＝離心（本宮干化本宮星）、向＝向心（對宮干化入）
    const hiddenHua = PR.hiddenHuaOf(prefs());
    const selfHua = (window.ZiweiTools && state.showSelfHua && at(2)) ? window.ZiweiTools.selfHuaOf(chart).filter((h) => !hiddenHua.includes(h.hua)) : [];
    const laiyin = window.ZiweiTools ? window.ZiweiTools.laiyinIndex(chart) : -1;
    const notesNow = palaceNotes();
    const compact = densityOf(prefs()) === 'compact';
    // 每宮流年／小限虛歲、外圍方位（預設關閉；完整盤開啟）
    const ages = prefs().showPalaceAges && at(4) ? [Z.annualAgesByPalace(chart), Z.xiaoxianAgesByPalace(chart)] : null;
    // 雜曜分組、自化顯示方式、盤面版型（同 board_style.dart）
    const hidden = PR.hiddenStarGroupsOf(prefs());
    const shArrows = PR.selfHuaDisplayOf(prefs()) === 'arrow';
    const trad = PR.boardLayoutOf(prefs()) === 'traditional';
    if (grid.classList) {
      if (typeof grid.classList.toggle === 'function') grid.classList.toggle('sh-arrows', shArrows);
      grid.classList[trad ? 'add' : 'remove']('layout-traditional');
    }
    const dirs = !!prefs().showDirections;
    const gw = $('gridWrap');
    if (gw && gw.classList && typeof gw.classList.toggle === 'function') gw.classList.toggle('dirs', dirs);
    const allAnnualAges = (trad || ages) ? (ages ? ages[0] : Z.annualAgesByPalace(chart)) : null;
    const allSmallAges = (trad || ages) ? (ages ? ages[1] : Z.xiaoxianAgesByPalace(chart)) : null;

    chart.palaces.forEach((p, i) => {
      const [c, r] = GRID[i];
      const cell = document.createElement('button');
      cell.className = 'cell';
      if (state.relativeTarget === i) cell.classList.add('hl-rel');
      cell.style.gridColumn = c + 1;
      cell.style.gridRow = r + 1;
      const mains = at(1) ? p.stars.filter((s) => MAIN.has(s)) : [];
      const aux = at(3) ? p.stars.filter((s) => !MAIN.has(s) && (!compact || COMPACT_AUX.has(s)) && !PR.starHidden(s, hidden, true)) : [];
      const flowPers = hidden.has('periodHua') || !at(4) ? [] : activeFlowPeriods(chart, ov);
      const activeFlow = flowPers.length ? flowPers[flowPers.length - 1] : null;
      const flowBadges = (s) => {
        if (!flowPers.length) return '';
        return flowPers.map((per) => {
          const mks = ['祿', '權', '科', '忌'].filter((mk) => per.sihua && per.sihua[mk] === s);
          return mks.map((mk) => '<i class="hua ' + (LAYER_CLASS[per.kind] || 'a') + '">' + mk + '</i>').join('');
        }).join('');
      };
      // 四化以小標籤顯示，顏色依層：本命紅、大限綠、流年藍（吳明光盤面的配色）
      // 強化三代飛星重疊碰撞標記（雙忌、三忌、疊祿等）
      const badges = (s) => {
        if (!at(2)) return '';
        const huaList = Z.huaOf(chart, ov, s).filter(([layer, mk]) => (!hidden.has('periodHua') || layer === '本命') && (layer !== '本命' || !hidden.has('birthHua')) && !hiddenHua.includes(mk));
        const jiCount = huaList.filter(([, mk]) => mk === '忌').length;
        const luCount = huaList.filter(([, mk]) => mk === '祿').length;
        let collisionHtml = '';
        if (jiCount >= 3) collisionHtml = '<i class="hua-collision ji-triple" title="三代忌星重逢">💥3忌</i>';
        else if (jiCount === 2) collisionHtml = '<i class="hua-collision ji-double" title="雙忌重逢">✦雙忌</i>';
        else if (luCount >= 3) collisionHtml = '<i class="hua-collision lu-triple" title="三代祿星交疊">✨3祿</i>';
        else if (luCount === 2) collisionHtml = '<i class="hua-collision lu-double" title="疊祿交馳">★疊祿</i>';

        return huaList.map(([layer, mk]) =>
          '<i class="hua ' + LAYER_CLASS[layer] + '">' + mk + '</i>').join('') + flowBadges(s) + collisionHtml;
      };
      const AUSPICIOUS_STARS = new Set(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬']);
      const INAUSPICIOUS_STARS = new Set(['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫']);
      const auxClass = (s) => (AUSPICIOUS_STARS.has(s) ? 'star-auspicious' : (INAUSPICIOUS_STARS.has(s) ? 'star-inauspicious' : 'star-aux'));
      const starHtml = mains.map((s) => {
        const b = p.brightness && p.brightness[s];
        return '<span class="star major-star">' + s + (b ? '<small class="br">' + escHtml(PR.displayName('brightness', b)) + '</small>' : '') +
          badges(s) + '</span>';
      }).join('') + (aux.length ? '<span class="aux">' + aux.map((s) => '<span class="aux-star ' + auxClass(s) + '">' + s + badges(s) + '</span>').join('　') + '</span>' : '');
      const borrowed = mains.length || !at(1) ? [] :
        chart.palaces[(i + 6) % 12].stars.filter((s) => MAIN.has(s));
      const flowHere = [];
      if (flowPers.length) {
        flowPers.forEach((per) => {
          Object.keys(per.stars || {}).forEach((k) => {
            if (per.stars[k] === i) flowHere.push(k);
          });
        });
      }

      // 神煞雜曜小標籤（依吉凶上色）
      let ssHtml = '';
      const ssHere = shenshaByP && shenshaByP[i] ? shenshaByP[i].filter((s) => !PR.starHidden(s, hidden)) : [];
      if (ssHere.length) {
        ssHtml = '<span class="shensha">' + ssHere.slice(0, 5).map(s => {
          const info = window.Shensha.byName[s] || {};
          const cls = info.kind === '吉' ? 'ss-good' : (info.kind === '凶' ? 'ss-bad' : 'ss-mid');
          return '<span class="' + cls + '">' + s + '</span>';
        }).join('') + (ssHere.length > 5 ? '<span class="ss-mid ss-more" title="點開看本宮全部星曜">+' + (ssHere.length - 5) + '</span>' : '') + '</span>';
      }

      const modeTag = (p.name === '命宮' && chart.school && chart.school.chartMode && chart.school.chartMode !== '天盤')
        ? '(' + chart.school.chartMode.charAt(0) + ')' : '';

      // 運限宮名標籤堆疊（流年、大限、小限、流月、流日、流時）
      const activeLabels = [];
      if (ov && labelLayers() >= 1) activeLabels.push('<span class="annual">流年 ' + pn(ov.annual.names[i]) + '</span>');
      if (ov && labelLayers() >= 2) activeLabels.push('<span class="dlimit">大限 ' + pn(ov.decade.names[i]) + '</span>');
      if (ov && state.showXiaoxian && ov.small) activeLabels.push('<span class="xiaoxian">小限 ' + pn(ov.small.names[i]) + '</span>');
      flowPers.forEach((per) => {
        const cls = per.kind === '流月' ? 'flow-month' : (per.kind === '流日' ? 'flow-day' : 'flow-hour');
        activeLabels.push('<span class="' + cls + '">' + per.kind + ' ' + pn(per.names[i]) + '</span>');
      });
      const maxL = !at(4) ? 0 : state.fullLayers ? 99 : (labelLayers() === 0 ? 0 : Math.max(labelLayers(), flowPers.length ? 3 : 2));
      const shownLabelsHtml = (maxL === 0) ? '' : activeLabels.slice(0, maxL).join('');

      if (trad) {
        const vCol = (s, cls, withBr) => {
          const b = withBr && p.brightness && p.brightness[s];
          const bHtml = b ? '<span class="t-br">' + escHtml(PR.displayName('brightness', b)) + '</span>' : '';
          return '<div class="t-col ' + cls + '"><span class="t-name">' + s.split('').map(escHtml).join('<br>') + '</span>' +
            bHtml + '<div class="t-huas">' + badges(s) + '</div></div>';
        };
        const tMainHtml = mains.length
          ? mains.map((s) => vCol(s, 'major', true)).join('')
          : !at(1) ? '' : '<div class="t-col empty"><span class="t-name">空<br>宮</span>' +
            (borrowed.length ? '<span class="t-br">借' + escHtml(borrowed.join('')) + '</span>' : '') + '</div>';
        const tAuxHtml = aux.map((s) => vCol(s, auxClass(s), true)).join('');
        const tSsHtml = ssHere.slice(0, 5).map((s) => vCol(s, 'shensha', false)).join('');
        const tFlowHtml = flowHere.map((s) => vCol(s, 'flowstars', false)).join('');
        const activeDec = !!(ov && p.decade && ov.age >= p.decade[0] && ov.age <= p.decade[1]);
        const ageShow = at(4) && !!(ages || !(hidden.has('misc') && prefs().showPalaceAges === false));
        const tLayers = [];
        if (ov && at(4) && labelLayers() >= 1) tLayers.push('<span class="annual">年' + escHtml(pn(ov.annual.names[i])) + '</span>');
        if (ov && at(4) && labelLayers() >= 2) tLayers.push('<span class="dlimit">限' + escHtml(pn(ov.decade.names[i])) + '</span>');
        if (ov && at(4) && state.showXiaoxian && ov.small) tLayers.push('<span class="xiaoxian">小' + escHtml(pn(ov.small.names[i])) + '</span>');
        const tShen = i === chart.shenIndex ? '<i class="t-shen">身宮</i>' : '';
        cell.innerHTML =
          '<div class="t-stars">' + tMainHtml + tAuxHtml + tSsHtml + tFlowHtml + '</div>' +
          '<div class="t-mid">' +
            (p.decade && at(4) ? '<div class="t-dec' + (activeDec ? ' on' : '') + '">' + p.decade[0] + '~' + p.decade[1] + '</div>' : '') +
            (ageShow && allAnnualAges ? '<div class="t-age">流年:' + allAnnualAges[i].slice(0, 6).join(',') + '</div>' : '') +
            (ageShow && allSmallAges ? '<div class="t-age">小限:' + allSmallAges[i].slice(0, 6).join(',') + '</div>' : '') +
            (godsByP ? '<div class="t-gods">' + window.Shensha.TWELVE_GOD_GROUPS.filter((g) => !PR.starHidden(godsByP[g.key][i], hidden))
              .map((g) => escHtml(PR.displayName(g.key, godsByP[g.key][i]))).join(' ') + '</div>' : '') +
          '</div>' +
          '<div class="t-foot"><span class="t-fl">' + tLayers.join('') + tShen + '<b class="t-pname">' + pn(p.name) + modeTag + ' ' + p.zhi + '</b></span>' +
            '<span class="t-fr">' + (notesNow[p.name] ? '<i class="pnmark" title="有筆記">✎</i>' : '') +
            (i === laiyin ? '<i class="laiyin">因</i>' : '') + '<b class="t-gan">' + p.gan + '</b></span></div>' +
          (dirs ? '<span class="dir dir-' + directionSide(i) + '">' + PALACE_DIRECTIONS[i] + '</span>' : '');
      } else {
        cell.innerHTML =
          '<span class="decade">' + (p.decade && at(4) ? p.decade[0] + '-' + p.decade[1] : '') + '</span>' +
          '<span class="name">' + pn(p.name) + modeTag + (i === laiyin ? '<i class="laiyin">因</i>' : '') + (notesNow[p.name] ? '<i class="pnmark" title="有筆記">✎</i>' : '') + '</span>' +
          shownLabelsHtml +
          '<span class="stars">' + (mains.length || !at(1) ? '' : '<span class="empty">空宮' +
            (borrowed.length ? '（借 ' + borrowed.join('、') + '）' : '') + '</span>') + starHtml +
            (flowHere.length ? '<span class="flowstars">' + flowHere.join(' ') + '</span>' : '') +
            (!shArrows && selfHua.some((h) => h.palace === i) ? '<span class="selfhua">' + selfHua.filter((h) => h.palace === i)
              .map((h) => {
                const sym = PR.selfHuaSymbol(h.centripetal, prefs().selfHuaBadgeStyle);
                const cls = h.hua === '忌' ? 'ji' : (h.hua === '祿' ? 'lu' : (h.hua === '權' ? 'quan' : 'ke'));
                return '<i class="' + cls + ' sh-' + (prefs().selfHuaBadgeStyle || 'classic') + '">' + h.star + sym + h.hua + '</i>';
              }).join('') + '</span>' : '') +
            ssHtml + '</span>' +
          (ages ? '<span class="ages"><span class="ag-a">流年 ' + ages[0][i].join(',') + '</span><span class="ag-x">小限 ' + ages[1][i].join(',') + '</span></span>' : '') +
          (dirs ? '<span class="dir dir-' + directionSide(i) + '">' + PALACE_DIRECTIONS[i] + '</span>' : '') +
          (godsByP ? '<span class="gods">' + window.Shensha.TWELVE_GOD_GROUPS.filter((g) => !PR.starHidden(godsByP[g.key][i], hidden))
            .map((g) => escHtml(PR.displayName(g.key, godsByP[g.key][i]))).join(' ') + '</span>' : '') +
          '<span class="gz">' + p.gan + p.zhi + '</span>';
      }
      // 神煞「+N」：開宮位面板看本宮全部星曜（同 App 宮格的 +N）
      cell.onclick = (e) => {
        const t = e && e.target;
        if (t && t.classList && t.classList.contains('ss-more')) { openSheet(i); return; }
        onCellTap(i);
      };
      cell.oncontextmenu = (e) => { if (e && e.preventDefault) e.preventDefault(); openSheet(i); };
      cellsByIdx[i] = cell;
      grid.appendChild(cell);
    });

    const layer = document.createElement('div');
    layer.id = 'flyLayer';
    layer.className = 'flylayer';
    grid.appendChild(layer);
    state.flyLayer = layer;
    const annoLayer = document.createElement('div');
    annoLayer.id = 'annoLayer';
    annoLayer.className = 'flylayer annolayer';
    grid.appendChild(annoLayer);
    state.annoLayer = annoLayer;
    bindAnnoLayer(annoLayer);
    const shLayer = document.createElement('div');
    shLayer.id = 'shLayer';
    shLayer.className = 'flylayer shlayer';
    grid.appendChild(shLayer);
    state.shLayer = shLayer;
    if (state.hlIdx != null) highlight(state.hlIdx);
    drawFlying();
    drawSelfHuaArrows();
    syncAnno();
    drawAnno();
    renderDrawBar();
    renderRevealBar();
    renderModeBar();
    renderDialPanel();

    // 主題報告按鈕：要有流年才能做三代判斷
    const bar = $('topics');
    if (bar && window.TOPICS) {
      bar.innerHTML = '';
      if (ov) {
        const label = document.createElement('span');
        label.className = 'tlabel';
        label.textContent = ov.year + ' 主題報告';
        bar.appendChild(label);
        // 14 個主題分「生活」「關係」兩組（同 App topics.dart 的 topicGroups）
        const TOPIC_GROUPS = [['生活', ['career', 'wealth', 'study', 'documents', 'home', 'travel', 'health', 'safety', 'mind']],
          ['關係', ['love', 'family', 'children', 'social', 'partner']]];
        const listed = new Set(TOPIC_GROUPS.flatMap((g) => g[1]));
        TOPIC_GROUPS.forEach(([group, ids]) => {
          const gl = document.createElement('span');
          gl.className = 'tlabel tgroup';
          gl.textContent = group;
          bar.appendChild(gl);
          const ts = ids.map((id) => window.TOPICS.topics.find((t) => t.id === id)).filter(Boolean)
            .concat(group === '生活' ? window.TOPICS.topics.filter((t) => !listed.has(t.id)) : []);
          ts.forEach((t) => {
            const b = document.createElement('button');
            b.type = 'button';
            b.textContent = t.title;
            b.onclick = () => openTopic(t.id);
            bar.appendChild(b);
          });
        });
      }
    }

    const info = $('center');
    info.innerHTML = centerHtml(chart, ov);
    info.onclick = openChartInfo;
    renderPeriodBar();
    renderSummary();
    renderCalBanner();
    renderQuick();
    if (window.ZiweiCompanion) {
      window.ZiweiCompanion.chart = chart;
      window.ZiweiCompanion.overlay = ov;
      window.ZiweiCompanion.openAi = openAi;
      window.ZiweiCompanion.mount();
    }
  }

  // ---------------------------------------------------------- 0.23.0 版面：摘要列、運限列、中宮資料、底部導覽列
  /** 宮格下方顯示幾層運限宮名（0～2，預設 1：只有流年） */
  const labelLayers = () => (state.labelLayers == null ? 1 : state.labelLayers);

  function renderSummary() {
    const s = $('summary');
    if (!s) return;
    const esc = window.ZiweiEscape.html;
    // 已存命盤標記「時辰不詳」：時間是暫填，摘要列改顯示「時辰不詳（暫排 hh:mm）」
    const hu = savedEntry() && savedEntry().hourUnknown === true;
    s.innerHTML = '<span class="sm-main">' + esc((state.privacy ? '****-**-**' : $('date').value) + '　' + (hu ? '時辰不詳（暫排 ' + $('time').value + '）' : $('time').value) + '　' + $('gender').value +
      (state.twin === 2 ? '（次胎）' : state.twin >= 3 ? '（第 ' + state.twin + ' 胎・原盤' + readSchoolStore().multipleBirthPalace + '立極）' : '')) + '</span><span class="sm-sub">出生地 ' + esc($('place').value || '不校正') +
      '</span><span class="sm-edit">' + (state.formOpen ? '收合 ▲' : '✎ 修改') + '</span>';
    if (document.body && document.body.classList) document.body.classList.toggle('form-open', !!state.formOpen);
    renderSaveBtn();
    personal().reminder();
  }

  /** 運限列：大限／流年分頁＋該層選項；流月流日流時開面板 */
  function renderPeriodBar() {
    const { chart, ov } = state;
    if (!chart || !$('ptabs')) return;
    const decs = chart.palaces.filter((p) => p.decade).sort((a, b) => a.decade[0] - b.decade[0]);
    const cur = ov ? decs.find((p) => ov.age >= p.decade[0] && ov.age <= p.decade[1]) : null;
    // 童限：起大限前（虛歲 1 到局數減 1），依《紫微斗數全書》安童限訣取宮
    const start = decs[0].decade[0];
    const inTong = !!ov && ov.age >= 1 && ov.age < start;
    const tab = state.ptab === '大限' ? '大限' : '流年';
    const t = (k, cls, v) => '<button type="button" class="ptab ' + cls + (k === tab ? ' on' : '') + '" data-pt="' + k + '"><small>' +
      k + '</small><b>' + v + '</b></button>';
    const flowPers = activeFlowPeriods(chart, ov);
    const activeFlow = flowPers.length ? flowPers[flowPers.length - 1] : null;
    $('ptabs').innerHTML = t('大限', 'd', inTong ? (chart.school.childhood === '小限' ? '起運前小限' : '童限') : cur ? cur.decade[0] + '–' + cur.decade[1] : '—') + t('流年', 'a', ov ? ov.year : '不疊') +
      '<button type="button" class="ptab f' + (activeFlow ? ' on' : '') + '" data-pt="flow"' + (ov ? '' : ' disabled') + '><small>流月・日・時</small><b>' +
      (activeFlow ? escHtml(activeFlow.label) : '查看 ›') + '</b></button>';
    const ly = chart.lunar.year;
    const gz = (y) => Z.GAN[((y - 4) % 10 + 10) % 10] + Z.ZHI[((y - 4) % 12 + 12) % 12];
    const chip = (label, on, y, k) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-y="' + y + '"' +
      (k ? ' data-k="' + k + '"' : '') + '>' + label + '</button>';
    let html = '';
    if (tab === '大限') {
      html = (start > 1 ? chip((chart.school.childhood === '小限' ? '起運前小限' : '童限') + ' 1-' + (start - 1), inTong, ly, 'd') : '') + decs.map((p) => chip(p.decade[0] + '-' + p.decade[1] + ' ' + p.gan + p.zhi, p === cur, ly + p.decade[0] - 1, 'd')).join('');
    } else {
      // 快捷鍵：今年依農曆年（春節前仍是前一年），可跳出目前大限
      const ty = thisLunarYear();
      html = [['去年', ty - 1], ['今年', ty], ['明年', ty + 1]].map(([l, y]) => chip(l + ' ' + gz(y), !!ov && ov.year === y, y, 'q')).join('');
      html += chip('本月', false, '', 'month') + chip('今日', false, '', 'day');
      html += chip('📍 此時此刻', false, '', 'now');
      if (inTong) {
        html += '<span class="psep"></span>';
        for (let a = 1; a < start; a++) html += chip((ly + a - 1) + ' ' + gz(ly + a - 1), ly + a - 1 === ov.year, ly + a - 1);
      }
      if (cur) {
        html += '<span class="psep"></span>';
        for (let a = cur.decade[0]; a <= cur.decade[1]; a++) html += chip((ly + a - 1) + ' ' + gz(ly + a - 1), ly + a - 1 === ov.year, ly + a - 1);
      }
      html += chip('不疊', !ov, '', '');
    }
    $('pchips').innerHTML = html;
    // 大限分頁下方：八字大運十步（同 App _baziLuckRow），點選跳到該步起始年
    if ($('pbazi')) {
      if (tab === '大限' && B) {
        const l = B.baziLuck(chart);
        const curStep = ov ? l.stepAtAge(ov.age) : null;
        $('pbazi').innerHTML = '<span class="plabel" title="' + escHtml(l.startText + '（' + (l.forward ? '順' : '逆') + '行，以' + l.term.name + '計）') + '">八字大運</span>' +
          l.pillars.map((p, i) => chip(B.gz(p) + ' ' + l.ageAt(i), i === curStep, l.yearAt(i), 'd')).join('');
      } else $('pbazi').innerHTML = '';
    }
    // 選中的選項捲到這一列中間（只動這一列）
    const box = $('popts');
    const on = $('pchips').querySelector && $('pchips').querySelector('.on');
    if (on && box && typeof box.scrollTo === 'function') box.scrollTo({ left: on.offsetLeft - box.clientWidth / 2 + on.offsetWidth / 2 });
  }

  function syncToNow() {
    const now = new Date();
    const lDate = Z.toLunar({ y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate() });
    const hz = Z.hourZhi(now.getHours(), now.getMinutes());
    $('year').value = lDate.year;
    state.flow = { month: lDate.month, leap: !!lDate.isLeap, day: lDate.day, hour: hz };
    state.ptab = '流年';
    submit();
  }

  function onPeriodClick(e) {
    const b = e && e.target && e.target.closest ? e.target.closest('[data-pt],[data-y]') : null;
    if (!b || b.disabled) return;
    if (b.dataset.k === 'now') { syncToNow(); return; }
    if (b.dataset.k === 'month' || b.dataset.k === 'day') { jumpToNow(b.dataset.k === 'month' ? 1 : 2); return; }
    if (b.dataset.pt === 'flow') { openFlow(); return; }
    if (b.dataset.pt) { state.ptab = b.dataset.pt; renderPeriodBar(); return; }
    if (b.dataset.k === 'd') state.ptab = '流年';
    $('year').value = b.dataset.y;
    submit();
  }

  // ---------------------------------------------------------- 流年快捷鍵：今天的農曆年（每天算一次）
  function thisLunarYear() {
    const t = new Date();
    const key = t.getFullYear() * 10000 + (t.getMonth() + 1) * 100 + t.getDate();
    if (!state.lunarYear || state.lunarYear[0] !== key) {
      state.lunarYear = [key, Z.toLunar({ y: t.getFullYear(), m: t.getMonth() + 1, d: t.getDate() }).year];
    }
    return state.lunarYear[1];
  }

  // ---------------------------------------------------------- 宮干飛星連線（單擊顯示、再點解讀、長按解讀、雙擊隱藏）
  const arrowStyle = () => PR.arrowStyleOf(prefs().arrowStyle);
  const arrowCustomColors = (st) => Object.keys(PR.DEFAULT_HUA_COLORS).some((h) => st.colors[h] !== PR.DEFAULT_HUA_COLORS[h]);
  /** 盤面與飛化總表用的箭頭樣式：四化顏色沒自訂時跟著四化配色（同 ArrowStyle.followHua） */
  function boardArrowStyle() {
    const st = arrowStyle();
    if (arrowCustomColors(st)) return st;
    const p = prefs();
    const h = (BT.HUA_COLORS[huaSchemeOf(p)] || {})[prefersDark(p) ? 'dark' : 'light'];
    if (!h) return st;
    const colors = {};
    Object.keys(PR.DEFAULT_HUA_COLORS).forEach((k) => { colors[k] = 0xFF000000 + parseInt(String(h['hua.' + k]).slice(1), 16); });
    return { ...st, colors };
  }
  const DOUBLE_TAP_MS = 300;

  /** 有飛星時才等雙擊判定；沒有飛星時單擊立刻反應 */
  function onCellTap(i) {
    if (state.flySource == null) { singleTap(i); return; }
    const now = Date.now();
    if (state.tapTimer && state.tapIdx === i && now - state.tapAt < DOUBLE_TAP_MS) {
      clearTimeout(state.tapTimer);
      state.tapTimer = null;
      toggleFlyHidden();
      return;
    }
    if (state.tapTimer) clearTimeout(state.tapTimer);
    state.tapIdx = i;
    state.tapAt = now;
    state.tapTimer = setTimeout(() => { state.tapTimer = null; singleTap(i); }, DOUBLE_TAP_MS - 20);
  }

  function singleTap(i) {
    if (state.flySource === i && !state.flyHidden) { openSheet(i); return; }
    state.flySource = i;
    state.flyHidden = false;
    highlight(i); // 同 App：點宮位即標出本宮、三方四正、夾宮、暗合
    drawFlying();
    if (window.ZiweiCompanion && state.chart) {
      window.ZiweiCompanion.onPalaceTap(i, state.chart, state.overlay);
    }
  }

  function toggleFlyHidden() {
    state.flyHidden = !state.flyHidden;
    drawFlying();
    $('hint').textContent = state.flyHidden ? '已隱藏飛星，雙擊宮位可再顯示' : '已顯示飛星';
  }

  function clearFlying() {
    state.flySource = null;
    state.flyHidden = false;
    highlight(null);
    drawFlying();
  }

  function renderFlyBar() {
    const b = $('flyBar');
    if (!b) return;
    const { chart } = state;
    if (!chart || state.flySource == null) { b.innerHTML = ''; return; }
    const n = pn(chart.palaces[state.flySource].name);
    const name = n.endsWith('宮') ? n : n + '宮'; // 命宮不再補「宮」
    b.innerHTML = '<span>' + (state.flyHidden ? '飛星已隱藏：' + name + '（雙擊宮位顯示）' : '飛星：' + name + '（再點看解讀・雙擊隱藏・長按看解讀）') +
      '</span><button type="button" class="mini" data-fly="clear" aria-label="清除飛星">✕</button>';
  }

  /** 依實際宮格位置畫 SVG；測試環境量不到大小時用 100×125 的等大宮格 */
  /** 宮格邊緣的自化箭頭（顯示設定「自化與箭頭」選箭頭時常駐） */
  function drawSelfHuaArrows() {
    const layer = state.shLayer;
    const { chart } = state;
    if (!layer) return;
    if (!chart || PR.selfHuaDisplayOf(prefs()) !== 'arrow' || !revealAt(2) || !window.ZiweiFlying || !window.ZiweiTools) { layer.innerHTML = ''; return; }
    const rects = {};
    let size;
    if (cellsByIdx[0] && cellsByIdx[0].offsetWidth) {
      cellsByIdx.forEach((c, i) => { rects[i] = { x: c.offsetLeft, y: c.offsetTop, w: c.offsetWidth, h: c.offsetHeight }; });
      size = { w: $('grid').clientWidth, h: $('grid').clientHeight };
    } else {
      Object.keys(GRID).forEach((i) => { const [c, r] = GRID[i]; rects[i] = { x: c * 100, y: r * 125, w: 100, h: 125 }; });
      size = { w: 400, h: 500 };
    }
    const st = boardArrowStyle();
    const arrows = window.ZiweiFlying.selfHuaArrows(window.ZiweiTools.selfHuaOf(chart), rects, GRID,
      { long: PR.selfHuaLongOf(prefs()), hidden: PR.hiddenHuaOf(prefs()) });
    layer.innerHTML = window.ZiweiFlying.selfHuaSvg(arrows, size, (h) => PR.cssColor(st.colors[h]));
  }

  /** 盤面模式一鍵切換（三合／自化／教學）＋ 版型切換（現代卡片／傳統直書） */
  function renderModeBar() {
    const bar = $('modeBar');
    if (!bar) return;
    const cur = PR.boardModeOf(prefs());
    const curLayout = PR.boardLayoutOf(prefs());
    bar.innerHTML = '<button type="button" class="pchip cmenu-btn" data-cmenu="1" title="盤式、截圖、命例、格局、匿名與快速定位">▦ 命盤 ▾</button>' +
      '<button type="button" class="pchip cmenu-btn' + (state.dialOpen ? ' on' : '') + '" data-dial="1" title="以年干、年支、命宮、紫微、月、時直接組盤，反查同盤型的生辰">' + (state.dialOpen ? '✕ 收起撥盤' : '⟲ 撥盤') + '</button>' +
      '<span class="mlabel" style="margin-left:8px">盤面</span>' + Object.keys(PR.BOARD_MODES).map((k) =>
      '<button type="button" class="pchip' + (k === cur ? ' on' : '') + '" data-mode="' + k + '" title="' + escHtml(PR.BOARD_MODE_DESC[k]) + '">' +
      PR.BOARD_MODES[k] + '</button>').join('') +
      '<span class="mlabel" style="margin-left:8px">版型</span>' + Object.keys(PR.BOARD_LAYOUTS).map((k) =>
      '<button type="button" class="pchip' + (k === curLayout ? ' on' : '') + '" data-layout="' + k + '" title="' + escHtml(PR.BOARD_LAYOUT_DESC[k]) + '">' +
      PR.BOARD_LAYOUTS[k].slice(0, 2) + '</button>').join('') +
      '<span class="mlabel" style="margin-left:8px">圖層</span>' + BOARD_LAYER_CHIPS.map(([k, label]) =>
      '<button type="button" class="pchip' + (layerOn(k) ? ' on' : '') + '" data-layer="' + k + '" title="' + escHtml(BOARD_LAYER_TIPS[k]) + '">' + label + '</button>').join('') +
      '<span class="mlabel" style="margin-left:8px">四化</span>' + (() => {
        const hh = PR.hiddenHuaOf(prefs()), st = boardArrowStyle();
        return PR.HUA_ORDER.map((h) => '<button type="button" class="pchip' + (hh.includes(h) ? '' : ' on') + '" data-hua="' + h + '" title="盤面顯示化' + h + '（星曜四化、自化與飛星連線）"' +
          (hh.includes(h) ? '' : ' style="color:' + PR.cssColor(st.colors[h]) + '"') + '>' + h + '</button>').join('');
      })() +
      (PR.selfHuaDisplayOf(prefs()) === 'arrow' ? '<button type="button" class="pchip' + (PR.selfHuaLongOf(prefs()) ? ' on' : '') + '" data-shlong="1" title="向心自化改畫成由對宮穿過中宮的長線">向心長線</button>' : '');
    bar.onclick = (e) => {
      const cm = e && e.target && e.target.closest ? e.target.closest('[data-cmenu]') : null;
      if (cm && cm.dataset && cm.dataset.cmenu) { openChartMenu(); return; }
      const hb = e && e.target && e.target.closest ? e.target.closest('[data-hua]') : null;
      if (hb && hb.dataset && hb.dataset.hua) { toggleHua(hb.dataset.hua); return; }
      const sl = e && e.target && e.target.closest ? e.target.closest('[data-shlong]') : null;
      if (sl && sl.dataset && sl.dataset.shlong) { applyBoardPatch({ selfHuaLong: !PR.selfHuaLongOf(prefs()) }); return; }
      const dl = e && e.target && e.target.closest ? e.target.closest('[data-dial]') : null;
      if (dl && dl.dataset && dl.dataset.dial) { if (state.dialOpen) closeDial(); else openDial(); return; }
      const ly = e && e.target && e.target.closest ? e.target.closest('[data-layer]') : null;
      if (ly && ly.dataset && ly.dataset.layer) { toggleLayer(ly.dataset.layer); return; }
      const b = e && e.target && e.target.closest ? e.target.closest('[data-mode]') : null;
      if (b) { applyBoardPatch(PR.boardModePreset(b.dataset.mode)); return; }
      const l = e && e.target && e.target.closest ? e.target.closest('[data-layout]') : null;
      if (l) applyBoardPatch({ boardLayout: l.dataset.layout });
    };
  }

  /** 套用盤面設定（鍵名同 App）：神煞、十二神、宮名層數在 PWA 另存，其餘寫進顯示設定 */
  function applyBoardPatch(patch) {
    const rest = { ...patch };
    if ('showShensha' in rest) { state.showShensha = !!rest.showShensha; store('ziwei.showShensha', String(state.showShensha)); delete rest.showShensha; }
    if ('showTwelveGods' in rest) { state.showGods = !!rest.showTwelveGods; store('ziwei.showGods', String(state.showGods)); delete rest.showTwelveGods; }
    if ('palaceLabelLayers' in rest) { state.labelLayers = rest.palaceLabelLayers; store('ziwei.labelLayers', String(state.labelLayers)); delete rest.palaceLabelLayers; }
    setPrefs(rest);
    setBoardZoom(state.zoom || 1);
  }

  // ---------------------------------------------------------- 命盤選單（盤旁「命盤 ▾」）與圖層開關（同 App chart_menu_part.dart）
  /** 祿權科忌篩選：切換一種四化在盤面上顯示與否（同 App chart_menu_part.dart _toggleHua） */
  function toggleHua(h) {
    const hh = PR.hiddenHuaOf(prefs());
    const next = hh.includes(h) ? hh.filter((x) => x !== h) : hh.concat(h);
    applyBoardPatch({ hiddenHua: PR.HUA_ORDER.filter((x) => next.includes(x)) });
  }
  const BOARD_LAYER_CHIPS = [['birthHua', '生年'], ['selfHua', '自化'], ['shensha', '神煞'], ['zuoyou', '左右'], ['changqu', '昌曲'], ['focus', '聚焦']];
  const BOARD_LAYER_TIPS = {
    birthHua: '標示本命（生年）祿權科忌',
    selfHua: '宮格邊緣畫自化箭頭（往外離心、往內向心）；關閉改為宮名旁徽章',
    shensha: '列出神煞雜曜',
    zuoyou: '顯示左輔、右弼（依生月）',
    changqu: '顯示文昌、文曲（依生時）',
    focus: '聚焦遮罩：點宮位時，本宮、三方四正、夾宮、暗合以外的宮調暗',
  };
  function layerOn(k) {
    if (k === 'selfHua') return PR.selfHuaDisplayOf(prefs()) === 'arrow';
    if (k === 'shensha') return !!state.showShensha;
    if (k === 'focus') return PR.focusMaskOf(prefs());
    return !PR.hiddenStarGroupsOf(prefs()).has(k);
  }
  function toggleLayer(k) {
    const on = !layerOn(k);
    if (k === 'selfHua') applyBoardPatch({ selfHuaDisplay: on ? 'arrow' : 'badge' });
    else if (k === 'shensha') applyBoardPatch({ showShensha: on });
    else if (k === 'focus') { applyBoardPatch({ focusMask: on }); highlight(state.hlIdx); }
    else {
      const h = PR.hiddenStarGroupsOf(prefs());
      if (on) h.delete(k); else h.add(k);
      applyBoardPatch({ hiddenStarGroups: [...h].sort() });
    }
    renderModeBar();
  }
  /** 快速定位：0＝今年、1＝本月、2＝今日、3＝此時 */
  function jumpToNow(level) {
    if (level >= 3) { syncToNow(); return; }
    const now = new Date();
    const l = Z.toLunar({ y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate() });
    $('year').value = l.year;
    state.flow = level >= 1 ? { month: l.month, leap: !!l.isLeap, day: level >= 2 ? l.day : null, hour: null } : null;
    state.ptab = '流年';
    submit();
  }
  /** 本命格局數（不含只在疊盤才成立的） */
  function natalPatternCount() {
    try {
      const o = state.chart && patternOverviewData();
      return o ? o.items.filter((e) => !e.flow).length : null;
    } catch (e) { return null; }
  }
  /** 另存為新命例：同生辰另開一筆（新編號），再開儲存面板填姓名分類 */
  function saveAsNewRecord() {
    const id = 'r' + Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
    const rec = { ...currentInput(), id, saved: true, name: '', category: '未分類', tags: [], savedAt: new Date().toISOString() };
    saveList('ziwei.history', [rec, ...history()]);
    state.loadedRecord = rec;
    openSave();
  }
  function openChartMenu() {
    if (!state.chart) return;
    const item = (act, icon, label, trail, disabled) => '<button type="button" class="cmenu-item" data-act="' + act + '"' + (disabled ? ' disabled' : '') + '><span>' + icon + '　' + escHtml(label) + '</span>' +
      (trail ? '<small>' + escHtml(trail) + '</small>' : '') + '</button>';
    const render = () => {
      const saved = savedEntry();
      const sch = readSchoolStore();
      const n = natalPatternCount();
      showSheet('<h2>命盤</h2><h3>盤式（中州天地人三盤立極）</h3><div class="cmenu-row">' +
        Object.keys(Z.CHART_MODE_OPTIONS).map((m) => '<button type="button" class="pchip' + (sch.chartMode === m ? ' on' : '') + '" data-act="cmMode" data-v="' + m + '" title="' + escHtml(Z.CHART_MODE_OPTIONS[m]) + '">' + m + '</button>').join('') +
        '<button type="button" class="pchip' + (state.twin === 2 ? ' on' : '') + '" data-act="cmTwin"' + ((state.twin || 1) >= 3 ? ' disabled' : '') + ' title="同性別雙胞胎的弟妹：以遷移宮立極（第 3 胎以上在門派設定）">雙胞胎次胎</button></div>' +
        '<div class="cmenu-list">' +
        item('cmShare', '📷', '命盤截圖') + item('cmAi', '🤖', '複製命盤問 AI') + item('cmIntro', '📖', '紫微斗數－初識命盤') +
        item('cmProjector', '🎦', '投影上課模式', '全螢幕・自動遮生辰') +
        item('cmLesson', '🎓', '講解步驟', savedEntry() ? lessonSteps().length + ' 步' : '先儲存命盤') +
        item('cmReveal', '▶', state.reveal == null ? '逐步揭露盤面' : '結束逐步揭露', '宮名→主星→四化→輔煞→運限') +
        '</div><h3>命例</h3><div class="cmenu-list">' +
        item('cmUpdate', '⬇', saved ? '更新這筆命例' : '儲存這筆命例', saved ? (saved.name || '未命名') : '') +
        item('cmSaveAs', '➕', '另存為新命例') + item('cmBirth', '📅', '編輯生辰') +
        item('cmInfo', '👤', '編輯命例資料', saved ? '' : '尚未儲存', !saved) +
        item('cmPatterns', '🏛', '本命格局', n == null ? '' : n + ' 格') +
        (CTY() ? item('cmShared', '👥', '命盤庫共盤', sharedCount(CTY().of(state.chart)) + ' 人') : '') +
        '</div><h3>顯示</h3><div class="cmenu-row"><button type="button" class="pchip' + (state.privacy ? ' on' : '') + '" data-act="cmPrivacy">' + (state.privacy ? '✓ ' : '') + '匿名顯示</button>' +
        '<span class="meta">隱藏姓名與出生年月日，方便截圖分享</span></div>' +
        '<h3>快速定位</h3><div class="cmenu-row">' + ['今年', '本月', '今日', '此時'].map((t, i) => '<button type="button" class="pchip" data-act="cmJump" data-v="' + i + '">' + t + '</button>').join('') + '</div>');
    };
    state.sheetAct = (d) => {
      const close = () => { state.sheetAct = null; closeSheet(); };
      switch (d.act) {
        case 'cmMode': writeSchoolStore({ ...readSchoolStore(), chartMode: d.v }); submit(); render(); return;
        case 'cmTwin': state.twin = state.twin === 2 ? 1 : 2; submit(); render(); return;
        case 'cmPrivacy': state.privacy = !state.privacy; renderSummary(); if (state.chart) draw(); render(); return;
        case 'cmShare': close(); openShareModal(); return;
        case 'cmAi': close(); copyChartText(); return;
        case 'cmIntro': close(); openEncyclopediaModal(); return;
        case 'cmProjector': close(); startProjector(); return;
        case 'cmReveal': close(); if (state.reveal == null) startReveal(); else endReveal(); return;
        case 'cmLesson': close(); openLesson(); return;
        case 'cmUpdate': case 'cmInfo': close(); openSave(); return;
        case 'cmSaveAs': close(); saveAsNewRecord(); return;
        case 'cmBirth': close(); state.formOpen = true; renderSummary(); return;
        case 'cmPatterns': close(); openPatternOverview(); return;
        case 'cmShared': close(); openSharedType(CTY().of(state.chart)); return;
        case 'cmJump': close(); jumpToNow(+d.v); return;
      }
    };
    render();
  }

  // ---------------------------------------------------------- 撥盤與找同盤型（同 App chart_menu_part.dart／dial_chart_ui.dart）
  const CTY = () => window.ZiweiChartType;
  /** 小方盤上的地支位置（同盤面：巳午未申在上、寅丑子亥在下） */
  const DIAL_POS = { 5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0], 4: [0, 1], 9: [3, 1], 3: [0, 2], 10: [3, 2], 2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3] };
  function openDial() {
    if (!state.chart || !CTY()) return;
    if (!state.dialBackup) {
      state.dialBackup = { date: $('date').value, time: $('time').value, gender: $('gender').value, place: $('place').value, twin: state.twin || 1, record: state.loadedRecord };
    }
    state.dialOpen = true;
    renderModeBar();
    renderDialPanel();
  }
  /** 關閉撥盤，保留目前撥出來的盤 */
  function closeDial() {
    state.dialOpen = false;
    state.dialBackup = null;
    renderModeBar();
    renderDialPanel();
  }
  /** 還原開啟撥盤前的生辰 */
  function restoreDial() {
    const b = state.dialBackup;
    state.dialOpen = false;
    state.dialBackup = null;
    if (b) {
      $('date').value = b.date; $('time').value = b.time; $('gender').value = b.gender; $('place').value = b.place;
      state.twin = b.twin; state.loadedRecord = b.record;
    }
    submit();
    renderSummary();
  }
  /** 載入一筆生辰（撥盤代表生辰、同盤型結果）：不校正真太陽時、不帶命盤庫紀錄 */
  function loadBirthHit(h, gender) {
    $('date').value = h.dateText;
    $('time').value = pad(h.hour) + ':' + pad(h.minute);
    $('gender').value = gender;
    $('place').value = NO_FIX;
    state.loadedRecord = null;
    state.flow = null;
    submit();
    renderSummary();
  }
  function setDial(t0) {
    const T = CTY();
    const t = T.normalized(t0);
    if (T.keyOf(t) === T.keyOf(T.of(state.chart))) return;
    const y = Number(($('date').value || '1990').slice(0, 4)) || 1990;
    const hit = T.representativeOf(t, y, readSchoolStore());
    if (!hit) { $('hint').textContent = '這個盤型在 1600–2600 年排不出生辰'; return; }
    loadBirthHit(hit, t.gender);
  }
  function renderDialPanel() {
    const box = $('dialPanel');
    if (!box) return;
    const T = CTY();
    if (!state.dialOpen || !state.chart || !T) { box.innerHTML = ''; box.onclick = null; return; }
    const t = T.of(state.chart), ming = T.mingOf(t), bureau = T.bureauOf(t), zd = T.ziweiDays(bureau);
    const chip = (k, v, text, on, dis) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-dk="' + k + '" data-dv="' + v + '"' + (dis ? ' disabled' : '') + '>' + text + '</button>';
    const row = (title, html) => '<div class="dial-row"><span class="mlabel">' + title + '</span><div>' + html + '</div></div>';
    const grid = (k, title, sub, sel, enabled) => '<div class="dial-grid" data-grid="' + k + '">' +
      Object.keys(DIAL_POS).map((z) => { const [c, r] = DIAL_POS[z]; const zi = +z;
        return '<button type="button" class="dial-cell' + (zi === sel ? ' on' : '') + '" data-dk="' + k + '" data-dv="' + zi + '" style="grid-column:' + (c + 1) + ';grid-row:' + (r + 1) + '"' +
          (enabled(zi) ? '' : ' disabled') + '>' + Z.ZHI[zi] + '</button>'; }).join('') +
      '<div class="dial-mid"><small>' + title + '</small><b>' + Z.ZHI[sel] + '</b><small>' + escHtml(sub) + '</small></div></div>';
    const b = state.chart;
    const days = zd[t.ziweiIndex] || [];
    box.innerHTML = '<div class="dial-head"><b>撥盤</b><span class="meta">' + escHtml(T.label(t)) + '</span>' +
      '<button type="button" class="mini" data-dk="restore">還原原盤</button><button type="button" class="mini" data-dk="close" title="關閉撥盤（保留目前的盤）">✕</button></div>' +
      row('年干', [...Z.GAN].map((g, i) => chip('gan', i, g, i === t.yearGan)).join('') + '<span class="psep"></span>' + ['男', '女'].map((g) => chip('gender', g, g, g === t.gender)).join('')) +
      row('年支', T.yearZhiOptions(t.yearGan).map((z) => chip('zhi', z, Z.ZHI[z], z === t.yearZhi)).join('')) +
      '<div class="dial-grids">' + grid('ziwei', '紫微', days.length ? '初' + days[0] + '等日' : '', t.ziweiIndex, (z) => zd[z] != null) +
      grid('ming', '命宮', bureau, ming, () => true) +
      '<div class="dial-mh">' + row('月', T.MONTH_NAMES.map((n, i) => chip('month', i + 1, n, i + 1 === t.month)).join('')) +
      row('時', [...Z.ZHI].map((n, i) => chip('hour', i, n, i === t.hourZhi)).join('')) + '</div></div>' +
      '<div class="dial-foot"><button type="button" class="go" data-dk="same">🔍 找同盤型</button>' +
      (() => { const n = sharedCount(t); return '<button type="button" class="mini" data-dk="shared"' + (n ? '' : ' disabled') + '>命盤庫共盤 ' + n + ' 人</button>'; })() + '<span class="meta">代表生辰 ' + escHtml($('date').value + ' ' + Z.ZHI[b.hourZhi] + '時') +
      '。換月或換時，命宮不動；同盤型的人只有三台、八座、恩光、天貴（依生日）可能不同。</span></div>';
    box.onclick = (e) => {
      const el = e && e.target && e.target.closest ? e.target.closest('[data-dk]') : null;
      if (!el || el.disabled) return;
      const k = el.dataset.dk, v = el.dataset.dv, n = Number(v);
      const cur = T.of(state.chart), m0 = T.mingOf(cur);
      switch (k) {
        case 'restore': restoreDial(); return;
        case 'close': closeDial(); return;
        case 'same': openSameType(cur); return;
        case 'shared': openSharedType(cur); return;
        case 'gan': setDial({ ...cur, yearGan: n }); return;
        case 'gender': setDial({ ...cur, gender: v }); return;
        case 'zhi': setDial({ ...cur, yearZhi: n }); return;
        case 'ziwei': setDial({ ...cur, ziweiIndex: n }); return;
        case 'ming': setDial({ ...cur, hourZhi: T.hourFor(n, cur.month) }); return;
        case 'month': setDial({ ...cur, month: n, hourZhi: T.hourFor(m0, n) }); return;
        case 'hour': setDial({ ...cur, hourZhi: n, month: T.monthFor(m0, n) }); return;
      }
    };
  }
  // ---------------------------------------------------------- 共盤（命盤庫依盤型分組，同 App chart_menu_part.dart）
  const typeMemo = new Map();
  /** 已儲存命盤的盤型與農曆日：依該筆自己的門派、出生地與雙胞胎排盤；時辰不詳不列入 */
  function recordTypeInfo(i) {
    const T = CTY();
    if (!T || !i || i.hourUnknown) return null;
    const k = JSON.stringify([i.date, i.time, i.gender, i.place, i.twin || 1, Z.schoolFrom(i)]);
    if (typeMemo.size > 4000) typeMemo.clear();
    if (!typeMemo.has(k)) {
      let v = null;
      try { const c = chartOfInput(i); v = { type: T.of(c), day: c.lunar.day }; } catch (e) { v = null; }
      typeMemo.set(k, v);
    }
    return typeMemo.get(k);
  }
  const recordType = (i) => (recordTypeInfo(i) || {}).type || null;
  /** 命盤庫（已儲存）裡與 t 同盤型的紀錄 */
  function sameTypeRecords(t) {
    const T = CTY(), k = T.keyOf(t);
    return history().filter((i) => i.saved && recordType(i) && T.keyOf(recordType(i)) === k);
  }
  /** 同盤型人數（不含目前這筆已存命例） */
  function sharedCount(t) {
    const self = savedEntry();
    return sameTypeRecords(t).filter((i) => !self || histKey(i) !== histKey(self)).length;
  }
  /** 共盤名單：命盤庫裡與 t 同盤型的人，標出三台八座恩光天貴是否也相同 */
  function openSharedType(t) {
    const T = CTY();
    if (!T) return;
    const c = state.chart;
    const curDay = c && T.keyOf(T.of(c)) === T.keyOf(t) ? c.lunar.day : null;
    const self = savedEntry();
    const members = sameTypeRecords(t);
    showSheet('<h2>命盤庫共盤</h2><p><b>' + escHtml(T.label(t)) + '</b></p>' +
      '<p class="meta">命盤庫裡排出同一盤型的人，依各筆自己的門派與出生地排盤，時辰不詳的不列入。三台、八座、恩光、天貴依農曆生日安星，生日相差 12 天的倍數才落同宮。</p>' +
      (members.length ? '<div class="cmenu-list">' + members.map((i, k) => {
        const info = recordTypeInfo(i);
        const isSelf = !!self && histKey(self) === histKey(i);
        const note = isSelf || curDay == null || !info ? '' : (T.sameDayStars(info.day, curDay) ? '　三台八座恩光天貴也相同' : '　三台八座恩光天貴不同');
        return '<button type="button" class="cmenu-item" data-act="sharedLoad" data-i="' + k + '"><span>' + escHtml((i.name || '未命名') + (isSelf ? '（目前的命例）' : '')) + '</span>' +
          '<small>' + escHtml(i.date + ' ' + i.time + ' ' + i.gender + '命' + (info ? '・農曆 ' + info.day + ' 日' : '') + note) + '</small></button>';
      }).join('') + '</div>' : '<p class="mean" id="sharedEmpty">命盤庫裡沒有同盤型的命盤。</p>') +
      '<p><button type="button" data-act="sharedFind">🔍 找同盤型生辰（不限命盤庫）</button></p>');
    state.sheetAct = (d) => {
      if (d.act === 'sharedLoad') {
        const rec = members[+d.i];
        if (!rec) return;
        state.sheetAct = null;
        closeSheet();
        applyInput(rec);
        $('hint').textContent = '已載入命盤' + (rec.name ? '「' + rec.name + '」' : '') + '（共盤）';
      } else if (d.act === 'sharedFind') openSameType(t);
    };
  }

  /** 找同盤型：列出年份範圍內排出同一盤型的生辰，點選載入 */
  function openSameType(t, range) {
    const T = CTY();
    const [from, to] = range || [1900, 2100];
    const hits = T.findSameType(t, { fromYear: from, toYear: to, school: readSchoolStore() });
    const c = state.chart;
    const isCur = (h) => c && c.birthSolar && h.y === c.birthSolar.y && h.m === c.birthSolar.m && h.d === c.birthSolar.d && h.hourZhi === c.hourZhi;
    const savedAt = {};
    sameTypeRecords(t).forEach((i) => { try { const rc = chartOfInput(i); savedAt[rc.birthSolar.y + '-' + rc.birthSolar.m + '-' + rc.birthSolar.d + '-' + rc.hourZhi] = i.name || '未命名'; } catch (e) { /* 排不出的略過 */ } });
    const savedMark = (h) => { const n = savedAt[h.y + '-' + h.m + '-' + h.d + '-' + h.hourZhi]; return n ? '　★ ' + escHtml(n) : ''; };
    showSheet('<h2>找同盤型</h2><p><b>' + escHtml(T.label(t)) + '</b></p>' +
      '<p class="meta">同盤型：十四主星、六吉六煞、祿存天馬、生年四化、宮干與大限全同；只有三台、八座、恩光、天貴依生日可能不同。子時以 00:30 代表；閏月、換年與晚子時依目前門派設定。</p>' +
      '<div class="synform"><input id="sameFrom" type="number" value="' + from + '" style="width:6em"> – <input id="sameTo" type="number" value="' + to + '" style="width:6em"><button type="button" class="go" data-act="sameSearch">查詢</button></div>' +
      '<p class="meta" id="sameCount">' + from + '–' + to + ' 年共 ' + hits.length + ' 筆' + (hits.length >= 500 ? '（只列前 500 筆）' : '') + '</p>' +
      '<div class="cmenu-list">' + hits.map((h, i) => '<button type="button" class="cmenu-item" data-act="sameLoad" data-i="' + i + '"><span>' + h.dateText + '　' + h.hourText + (isCur(h) ? '　（目前的盤）' : '') + savedMark(h) +
        '</span><small>農曆 ' + Z.GAN[((h.lunar.year - 4) % 10 + 10) % 10] + Z.ZHI[((h.lunar.year - 4) % 12 + 12) % 12] + '年' + (h.lunar.isLeap ? '閏' : '') + h.lunar.month + '月' + h.lunar.day + '日</small></button>').join('') + '</div>');
    state.sheetAct = (d) => {
      if (d.act === 'sameSearch') {
        const f = Number($('sameFrom').value), e = Number($('sameTo').value);
        if (!(f >= 1600 && e <= 2600 && f <= e)) { $('sameCount').textContent = '年份範圍需在 1600–2600 之間'; return; }
        openSameType(t, [f, e]);
        return;
      }
      if (d.act === 'sameLoad') {
        const h = hits[+d.i];
        if (!h) return;
        state.sheetAct = null;
        closeSheet();
        loadBirthHit(h, t.gender);
        $('hint').textContent = '已載入 ' + h.dateText + ' ' + h.hourText + '（同盤型）';
      }
    };
  }

  /** 各宮宮名在盤面上的位置（飛星標籤避開；相對於 #grid，與 rects 同座標） */
  function palaceNameRects() {
    const g = $('grid');
    if (!g || !g.getBoundingClientRect) return [];
    const gr = g.getBoundingClientRect(), out = [];
    cellsByIdx.forEach((c) => {
      const nm = c && c.querySelector ? c.querySelector('.name, .t-pname') : null;
      if (!nm || !nm.getBoundingClientRect) return;
      const r = nm.getBoundingClientRect();
      if (r.width > 0) out.push({ x: r.left - gr.left - (g.clientLeft || 0), y: r.top - gr.top - (g.clientTop || 0), w: r.width, h: r.height });
    });
    return out;
  }

  function drawFlying() {
    renderFlyBar();
    const layer = state.flyLayer;
    const { chart } = state;
    if (!layer) return;
    if (!chart || state.flySource == null || state.flyHidden || !revealAt(2) || !window.ZiweiFlying || !window.ZiweiTools) { layer.innerHTML = ''; return; }
    const rects = {};
    let size;
    if (cellsByIdx[0] && cellsByIdx[0].offsetWidth) {
      cellsByIdx.forEach((c, i) => { rects[i] = { x: c.offsetLeft, y: c.offsetTop, w: c.offsetWidth, h: c.offsetHeight }; });
      size = { w: $('grid').clientWidth, h: $('grid').clientHeight };
    } else {
      Object.keys(GRID).forEach((i) => { const [c, r] = GRID[i]; rects[i] = { x: c * 100, y: r * 125, w: 100, h: 125 }; });
      size = { w: 400, h: 500 };
    }
    const st = boardArrowStyle();
    const shapes = window.ZiweiFlying.layout({
      chart, source: state.flySource, rects, gridPos: GRID, size, style: st, avoid: palaceNameRects(),
      colorOf: (h) => PR.cssColor(st.colors[h]),
      flyingFrom: (c, src) => { const hh = PR.hiddenHuaOf(prefs()); return window.ZiweiTools.flyingFrom(c, src).filter((m) => m.self || !hh.includes(m.hua)); },
    });
    layer.innerHTML = window.ZiweiFlying.toSvg(shapes, size);
  }

  /** 顯示設定：宮干飛出箭頭（預覽、樣式組、線寬、箭頭、弧線、光暈、四化顏色） */
  function arrowSettingsHtml() {
    const st = arrowStyle();
    const col = (h) => PR.cssColor(st.colors[h]);
    const chip = (act, v, label, on) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + v + '">' + label + '</button>';
    const preset = PR.arrowPresetName(st);
    return '<h3>宮干飛出箭頭 <button type="button" class="mini" data-act="arReset"' + (PR.isDefaultArrow(st) ? ' disabled' : '') + '>恢復預設</button></h3>' +
      '<div class="arrowprev">' + (window.ZiweiFlying ? window.ZiweiFlying.previewSvg(st, col, 300, 92) : '') + '</div>' +
      '<div class="dsrow">' + Object.keys(PR.ARROW_PRESETS).map((k) => chip('arPreset', k, k, preset === k)).join('') + '</div>' +
      '<p class="meta">樣式組只換線條與箭頭，顏色保留自己選的。</p>' +
      '<p class="meta" id="arrowColorNote">' + (arrowCustomColors(st) ? '四化顏色已自訂：盤面箭頭照下面選的顏色；按「恢復預設」改回跟著四化配色。' : '四化顏色沒自訂時，盤面箭頭跟著「配色與深淺色」的四化配色（經典、色弱友善、單色）。') + '</p>' +
      '<div class="dsrow"><span class="dslabel">線寬</span>' + PR.LINE_WIDTHS.map(([l, w]) => chip('arWidth', w, l, st.width === w)).join('') + '</div>' +
      '<div class="dsrow"><span class="dslabel">箭頭</span>' + Object.keys(PR.ARROW_HEADS).map((k) => chip('arHead', k, PR.ARROW_HEADS[k], st.head === k)).join('') + '</div>' +
      '<div class="dsrow"><span class="dslabel">線條</span>' + chip('arCurved', '1', '弧線', st.curved) + chip('arCurved', '0', '直線', !st.curved) +
      chip('arHalo', '1', '光暈', st.halo) + chip('arHalo', '0', '無光暈', !st.halo) + '</div>' +
      PR.HUA_ORDER.map((h) => '<div class="dsrow" data-nodk><span class="dslabel" style="color:' + col(h) + ';font-weight:600;">化' + h + '</span>' +
        PR.HUA_PALETTE.map((c) => '<button type="button" class="swatch' + (st.colors[h] === c ? ' on' : '') + '" data-act="arColor" data-h="' + h +
          '" data-v="' + c + '" style="background:' + PR.cssColor(c) + '" aria-label="化' + h + '顏色"></button>').join('') + '</div>').join('');
  }

  // ---------------------------------------------------------- 本盤格局總覽
  // 全盤格局（有流年時三層疊盤；本命沒有、疊盤才成立的標 flow），與 Flutter _patternOverviewData 同規則
  function patternOverviewData() {
    const { chart, ov } = state;
    const ep = effectivePatterns();
    if (!chart || !ep) return null;
    const natal = Z.findPatterns(chart, ep, null, true);
    const all = ov ? Z.findPatterns(chart, ep, Z.boardTokens(Z.layerItems(ov)), true) : null;
    return Z.patternOverview(natal, all);
  }

  /** 一條格局的成立條件（同 App _patternConditions） */
  function patternConditionsHtml(pat) {
    const data = effectivePatterns() || {};
    return '<div class="pat-cond"><b>成立條件（全部符合才算）</b>' +
      Z.patternConditionLines(pat, data.groups || {}).map((l) => '<div>・' + escHtml(ptext(l)) + '</div>').join('') + '</div>';
  }
  const patternDef = (id) => ((effectivePatterns() || {}).patterns || []).find((p) => p.id === id) || null;

  /** 全部格局一覽（N8；同 App _openPatternCatalog）：成立條件、出處、本盤是否成立 */
  function openPatternCatalog() {
    const { chart } = state;
    const data = effectivePatterns();
    if (!chart || !data) return;
    const pats = data.patterns || [];
    const hitAt = {};
    Z.findPatterns(chart, data, null, true).forEach((h) => { (hitAt[h.id] = hitAt[h.id] || []).push(h); });
    const hitCount = pats.filter((p) => hitAt[p.id]).length;
    const f = { filter: 'all', kind: null };
    const status = (p) => (p.enabled === false ? '已停用（自訂格局設定）' : !hitAt[p.id] ? '本盤未成立'
      : '✓ 本盤成立：' + hitAt[p.id].map((h) => pn(h.palace) + '宮' + (h.borrowed ? '（借星）' : '')).join('、'));
    const listHtml = () => {
      const q = ($('pcQ') && $('pcQ').value || '').trim();
      const rows = pats.filter((p) => {
        const on = !!hitAt[p.id];
        if (f.filter === 'hit' && !on) return false;
        if (f.filter === 'miss' && on) return false;
        if (f.kind && p.kind !== f.kind) return false;
        return !q || (p.name + p.reading).includes(q);
      });
      if (!rows.length) return '<p>這個篩選條件下沒有格局。</p>';
      return rows.map((p) => '<div class="pat ' + escHtml(p.kind) + '" data-pc="' + escHtml(p.id) + '"><span class="k">' + escHtml(p.name) + ' <small>' + escHtml(p.kind) + '格</small></span>' +
        '<span class="pc-status' + (hitAt[p.id] ? ' on' : '') + '">' + escHtml(status(p)) + '</span>' +
        patternConditionsHtml(p) + '<span class="v">' + ptext(p.reading) + '</span>' + srcHtml(p.source || { teacher: '自訂規則' }) + '</div>').join('');
    };
    const chips = () => {
      const chip = (act, v, label, on) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + v + '">' + label + '</button>';
      return chip('pcFilter', 'all', '全部 ' + pats.length, f.filter === 'all') + chip('pcFilter', 'hit', '本盤成立 ' + hitCount, f.filter === 'hit') +
        chip('pcFilter', 'miss', '未成立 ' + (pats.length - hitCount), f.filter === 'miss') +
        Z.PATTERN_KIND_ORDER.filter((k) => pats.some((p) => p.kind === k)).map((k) => chip('pcKind', k, k + '格', f.kind === k)).join('');
    };
    showSheet('<h2>全部格局一覽</h2><p class="meta">共 ' + pats.length + ' 條規則（含自訂），本盤成立 ' + hitCount +
      ' 條（含空宮借星，不含運限疊盤）。條件由規則自動轉成文字，「本宮」指格局所在的宮。</p>' +
      '<input id="pcQ" type="search" placeholder="搜尋格局名稱或解讀">' +
      '<div class="dsrow" id="pcChips">' + chips() + '</div><div id="pcList">' + listHtml() + '</div>');
    const refresh = () => { $('pcChips').innerHTML = chips(); $('pcList').innerHTML = listHtml(); };
    if ($('pcQ')) $('pcQ').oninput = refresh;
    state.sheetAct = (d) => {
      if (d.act === 'pcFilter') { f.filter = d.v; refresh(); }
      else if (d.act === 'pcKind') { f.kind = f.kind === d.v ? null : d.v; refresh(); }
    };
  }

  function openPatternOverview(kind, palace) {
    const { chart, ov } = state;
    const o = patternOverviewData();
    if (!chart || !o) return;
    kind = kind || null;
    palace = palace == null || palace === '' ? null : +palace;
    const rules = ((effectivePatterns() || {}).patterns || []).length;
    const chip = (v, label, on) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-act="poKind" data-v="' + v + '">' + label + '</button>';
    let html = '<h2>本盤格局總覽</h2><p class="meta">以 ' + rules + ' 條格局規則（含自訂）檢查全盤，含空宮借星。' +
      (ov ? '已疊入目前運限：只在疊盤才成立的標「流年」。' : '') + '</p>' +
      '<p><button type="button" class="pchip" data-act="poCatalog">📋 全部格局一覽與成立條件（' + rules + ' 條）</button></p>';
    if (!o.total) {
      html += '<p>本盤沒有符合的格局。</p><button type="button" data-act="poRules">查看或自訂格局規則</button>';
    } else {
      html += '<div class="dsrow">' + chip('', '全部 ' + o.total, !kind) +
        Z.PATTERN_KIND_ORDER.filter((k) => o.count(k)).map((k) => chip(k, k + '格 ' + o.count(k), kind === k)).join('') + '</div>' +
        '<p class="meta">宮位分布（點選只看該宮）</p><div class="dsrow">' +
        o.perPalace.map((r) => '<button type="button" class="pchip' + (palace === r.index ? ' on' : '') + '" data-act="poPal" data-v="' + r.index + '">' +
          pn(r.palace) + ' ' + r.count + '</button>').join('') + '</div>';
      const shown = o.filter(kind, palace);
      if (!shown.length) html += '<p>這個篩選條件下沒有格局。</p>';
      Z.PATTERN_KIND_ORDER.forEach((k) => {
        const rows = shown.filter((e) => e.hit.kind === k);
        if (!rows.length) return;
        html += '<h3 class="po-h ' + k + '">' + k + '格（' + rows.length + '）</h3>' + rows.map(({ hit: h, flow }) =>
          '<div class="pat ' + h.kind + '"><span class="k">' + escHtml(h.name) + ' <small>' + pn(h.palace) + '宮' +
          (h.borrowed ? '・借星' : '') + (flow ? '・流年' : '') + '</small>' +
          ' <button type="button" class="pchip" data-act="poGo" data-v="' + h.index + '">看這一宮</button></span>' +
          '<span class="v">' + h.reading + '</span>' + (patternDef(h.id) ? patternConditionsHtml(patternDef(h.id)) : '') + srcHtml(h.source) + '</div>').join('');
      });
    }
    showSheet(html);
    state.sheetAct = (d) => {
      if (d.act === 'poKind') openPatternOverview(d.v, palace);
      else if (d.act === 'poPal') openPatternOverview(kind, palace === +d.v ? null : d.v);
      else if (d.act === 'poRules') { state.sheetAct = null; openCustomPatterns(); }
      else if (d.act === 'poCatalog') { state.sheetAct = null; openPatternCatalog(); }
      else if (d.act === 'poGo') { state.sheetAct = null; openSheet(+d.v); }
    };
  }

  // ---------------------------------------------------------- 十二宮飛化總表
  function openFlyTable(mode) {
    const { chart } = state;
    if (!chart || !window.ZiweiTools) return;
    mode = mode === 'out' || mode === 'karma' ? mode : 'in';
    const t = PR.flyingTable(chart, window.ZiweiTools.flyingFrom);
    const st = boardArrowStyle();
    const col = (h) => PR.cssColor(st.colors[h]);
    const names = (ps) => ps.map((i) => pn(chart.palaces[i].name)).join('、');
    const chip = (v, label) => '<button type="button" class="pchip' + (mode === v ? ' on' : '') + '" data-act="ftMode" data-v="' + v + '">' + label + '</button>';
    const pcell = (i) => '<td><button type="button" class="ftp" data-act="ftGo" data-v="' + i + '"><b>' + pn(chart.palaces[i].name) + '</b><small>' +
      chart.palaces[i].gan + chart.palaces[i].zhi + '</small></button></td>';
    const head = '<tr><th>宮位</th>' + (mode === 'in' ? '<th>生年</th>' : '') + PR.HUA_ORDER.map((h) => '<th data-nodk style="color:' + col(h) + '">化' + h + '</th>').join('') + (mode === 'in' ? '<th style="color:' + col('忌') + '">忌沖</th>' : '') + '</tr>';
    const rowIn = (i) => {
      const cn = t.clashCount(i);
      const ctip = t.clashInto(i).map((m) => pn(chart.palaces[m.source].name) + '干 ' + m.star + '化忌入對宮（' + pn(chart.palaces[m.target].name) + '）沖本宮').join('\n');
      return '<tr>' + pcell(i) + '<td>' + t.birthHua(i).join('') + '</td>' + PR.HUA_ORDER.map((h) => {
        const n = t.count(i, h);
        const strong = n >= 2 && (h === '忌' || h === '祿');
        const tip = t.into(i, h).map((m) => pn(chart.palaces[m.source].name) + '干 ' + m.star + '化' + h + (m.self ? '（自化）' : '')).join('\n');
        return '<td class="ftn' + (strong ? ' strong' + (h === '忌' ? 'ji' : 'lu') : '') + '" title="' + escHtml(tip) + '">' + (n === 0 ? '·' : n) + '</td>';
      }).join('') + '<td class="ftn' + (cn >= 2 ? ' strongji' : '') + '" title="' + escHtml(ctip) + '">' + (cn === 0 ? '·' : cn) + '</td></tr>';
    };
    const rowOut = (i) => '<tr>' + pcell(i) + t.out[i].map((m) => '<td>' + (m.self
      ? '<b data-nodk style="color:' + col(m.hua) + '">自化</b>' : pn(chart.palaces[m.target].name)) + '<small>' + m.star + '</small></td>').join('') + '</tr>';
    const ji = t.mostHit('忌'), lu = t.mostHit('祿'), clash = t.mostClashed();
    const html = '<h2>十二宮飛化總表</h2><p class="meta">各宮以宮干起四化（庚干：' + chart.geng + '）。點宮名在盤上看該宮飛星。</p>' +
      '<div class="dsrow">' + chip('in', '飛入統計') + chip('out', '飛出去向') + chip('karma', '因果忌格') + '</div>' +
      (mode === 'karma' ? flyKarmaHtml(chart) :
      (mode === 'in' ? (ji.length ? '<p data-nodk style="color:' + col('忌') + '">忌入最多：' + names(ji) + '（' + t.count(ji[0], '忌') + ' 次）</p>' : '') +
        (clash.length ? '<p data-nodk style="color:' + col('忌') + '">被忌沖最多：' + names(clash) + '（' + t.clashCount(clash[0]) + ' 次）</p>' : '') +
        (lu.length ? '<p data-nodk style="color:' + col('祿') + '">祿入最多：' + names(lu) + '（' + t.count(lu[0], '祿') + ' 次）</p>' : '') : '') +
      '<table class="ftable">' + head + t.order.map(mode === 'in' ? rowIn : rowOut).join('') + '</table>' +
      '<p class="meta">' + (mode === 'in' ? '數字＝12 個宮干的該化飛入本宮幾次（含本宮自化）；「忌沖」＝他宮化忌入對宮而直沖本宮次數。2 次以上標紅／標綠；長按或滑過數字看明細。'
        : '格內為化入的宮位與星曜；「自化」＝本宮宮干化本宮的星。') + '</p>');
    showSheet(html);
    state.sheetAct = (d) => {
      if (d.act === 'ftMode') openFlyTable(d.v);
      else if (d.act === 'ftGo') {
        state.sheetAct = null;
        closeSheet();
        state.flySource = +d.v;
        state.flyHidden = false;
        drawFlying();
      }
    };
  }

  // 飛化總表第三分頁（同 App flying_table_ui.dart _buildKarmaAndMatrix）：六內六外體用得失、特殊忌格、自化法象生年
  function flyKarmaHtml(chart) {
    const T = window.ZiweiTools;
    const mx = T.evaluateInternalExternalMatrix(chart);
    const sj = T.scanSpecialJiPatterns(chart);
    const fx = T.faxiangOf(chart);
    const card = (title, color, body) => '<div style="margin:0 0 12px;padding:12px;background:#faf7f2;border:1px solid #e8e0d5;border-radius:8px;">' +
      '<div style="font-weight:700;margin-bottom:6px;color:' + color + '">' + title + '</div>' + body + '</div>';
    const tag = (text, bg, fg) => '<span style="display:inline-block;padding:2px 8px;margin:0 6px 4px 0;border-radius:12px;background:' + bg + ';color:' + fg + ';font-size:calc(12px * var(--fs, 1));font-weight:600;">' + text + '</span>';
    const g = (o) => o.total + '（祿' + o.lu + ' 權' + o.quan + ' 科' + o.ke + ' 忌' + o.ji + '）';
    const line = (s) => '<div style="font-size:calc(12px * var(--fs, 1));line-height:1.6;">' + s + '</div>';
    const small = 'font-size:calc(12.5px * var(--fs, 1));line-height:1.5;';
    return card('六內（我宮）vs 六外（他宮）體用得失', '#6c3483',
        '<div>' + tag(escHtml(mx.archetype), '#ecdff2', '#6c3483') +
        tag('淨受益：' + (mx.netBenefit >= 0 ? '+' : '') + mx.netBenefit, mx.netBenefit >= 0 ? '#dcefe3' : '#fbe3d9', mx.netBenefit >= 0 ? '#107c41' : '#d83b01') +
        tag('外流耗損分：' + mx.lossRisk, '#ececec', '#555555') + '</div>' +
        '<div style="' + small + 'margin:2px 0 8px;">' + escHtml(mx.archetypeDesc) + '</div>' +
        line('・我宮化入我宮（內飛內）：' + g(mx.inToIn) + ' · 自得自受、能力累積') +
        line('・我宮化入他宮（內飛外）：' + g(mx.inToOut) + ' · 資源外溢、布施牽掛') +
        line('・他宮化入我宮（外飛內）：' + g(mx.outToIn) + ' · 外界滋養、貴人利益') +
        line('・他宮化入他宮（外飛外）：' + g(mx.outToOut) + ' · 外事自轉、隨緣隨境')) +
      card('飛星特殊忌格（十二忌論）', '#b3121b', sj.length
        ? sj.map((x) => '<div style="display:flex;gap:6px;align-items:flex-start;margin-bottom:6px;">' +
            '<span style="flex:0 0 auto;padding:2px 6px;margin-top:2px;border-radius:4px;background:' + (x.isAuspicious ? '#107c41' : '#d83b01') + ';color:#ffffff;font-size:calc(10px * var(--fs, 1));font-weight:700;">' +
            (x.isAuspicious ? '反發吉格' : '凶格警報') + '</span><span style="' + small + '">' + escHtml(x.summary) + '</span></div>').join('')
        : '<div class="meta" style="' + small + '">全盤無逆水忌、順水忌、拆馬忌、絕命忌等極端凶忌格，氣機流轉平和。</div>') +
      card('欽天自化法象生年（自化尋根·體用因果）', '#14508c',
        '<div class="meta" style="font-size:calc(12px * var(--fs, 1));margin-bottom:6px;">「自化為用，生年為體；自化必法象生年」。透過後天自化回溯先天定業因由：</div>' +
        (fx.length
          ? fx.map((f) => '<div style="margin-bottom:6px;"><div style="display:flex;gap:6px;align-items:center;' + small + 'font-weight:700;">' +
              '<span style="flex:1">【' + pn(f.palaceName) + '】' + (f.selfHua[3] ? '向心' : '離心') + '自化' + f.selfHua[1] + ' ➔ 法象生年' + f.selfHua[1] + '【' + pn(f.birthPalaceName) + '】</span>' +
              '<span style="flex:0 0 auto;padding:1px 5px;border-radius:4px;background:#f1e4f5;color:#7b1fa2;font-size:calc(10.5px * var(--fs, 1));font-weight:600;">' + f.relationType + '</span></div>' +
              '<div class="meta" style="font-size:calc(11.5px * var(--fs, 1));line-height:1.4;">' + escHtml(f.summary) + '</div></div>').join('')
          : '<div class="meta" style="' + small + '">本盤無向心或離心自化，無須法象生年。</div>'));
  }


  // ---------------------------------------------------------- 教材出處：講義頁碼（開講義原文）、影片（播放本機影片並跳秒）
  function srcHtml(s, teacher) {
    if (!s) return '';
    const who = s.teacher || teacher || '';
    if (s.book) {
      const pages = s.pages || (s.page != null ? [s.page] : []);
      return '<span class="src">' + escHtml(who + ' ' + s.book) + pages.map((p) => ' <a class="lec" data-lec="' + escHtml(s.book) + '|' + p + '">講義 p' + p + '</a>').join('') + '</span>';
    }
    if (s.video != null) {
      return '<span class="src">' + (s.time ? '<a class="lec" data-vid="' + s.video + '|' + s.time + '">▶ ' + escHtml(who) + ' 第 ' + s.video + ' 集 ' + s.time + '</a>'
        : escHtml(who + ' 第 ' + s.video + ' 集')) + '</span>';
    }
    return '<span class="src">' + escHtml(who) + '</span>';
  }

  function showModal(html) {
    $('modalBody').innerHTML = html;
    $('modal').classList.add('open');
  }
  function closeModal() {
    const v = $('vidPlayer');
    if (v && v.pause) v.pause();
    $('modal').classList.remove('open');
    $('modalBody').innerHTML = '';
  }

  /** 講義逐頁 OCR（lecture_pages.json，第一次點才下載；離線快取後可用） */
  function lecturePages() {
    if (!state.lecPages) {
      state.lecPages = window.ZiweiLecturePages ? Promise.resolve(window.ZiweiLecturePages)
        : fetch('lecture_pages.json').then((r) => { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); });
    }
    return state.lecPages;
  }

  async function openLecture(book, page) {
    let data;
    try {
      data = await lecturePages();
    } catch (e) {
      state.lecPages = null;
      showModal('<h2>講義原文</h2><p class="meta">講義文字載入失敗（第一次需連網）：' + escHtml(e && e.message ? e.message : e) +
        '</p><div class="lecbtns"><button type="button" class="go" data-lp="close">關閉</button></div>');
      return;
    }
    const b = data.books[book];
    const pages = b ? Object.keys(b.pages).map(Number).sort((x, y) => x - y) : [];
    const i = pages.indexOf(+page);
    const text = b && b.pages[String(page)];
    state.modalBook = book;
    // 書籤與劃線（ziwei.learning，鍵與 App 相同）
    const SM = window.ZiweiStudyMarks;
    const marks = SM ? SM.marksOf(learning(), book, +page) : [];
    const bm = marks.find(([, v]) => v.kind === 'bookmark');
    state.lecCur = { book, page: +page, text: text || '' };
    state.lecSel = null;
    const body = !text ? escHtml('這一頁沒有可辨識的文字（可能是範例盤或插圖）。') : !SM ? escHtml(text)
      : SM.segments(text, marks.map(([, v]) => v)).map((s) => s.color ? '<mark class="hl-' + s.color + '">' + escHtml(s.text) + '</mark>' : escHtml(s.text)).join('');
    const markList = !marks.length ? '' : '<div class="lecmarks"><b>本頁書籤與劃線</b>' + marks.map(([k, v]) => '<div class="lecmark">' +
      (v.kind === 'bookmark' ? '🔖 書籤' : '<span class="dot hl-' + v.color + '"></span>「' + escHtml(v.quote) + '」' +
        (SM.locate(text || '', v.quote, v.start).status === 'changed' ? '<span class="warn">（原文已變動，找不到這段）</span>' : '')) +
      (v.note ? '<br><span class="mynote">' + escHtml(v.note) + '</span>' : '') +
      ' <button type="button" class="mini" data-lm="edit" data-k="' + escHtml(k) + '">附註</button>' +
      '<button type="button" class="mini" data-lm="del" data-k="' + escHtml(k) + '">刪除</button></div>').join('') + '</div>';
    showModal('<h2>' + escHtml((b ? b.teacher : '') + '講義 ' + book + '　第 ' + page + ' 頁') +
      (SM ? ' <button type="button" class="mini" data-lm="bm">' + (bm ? '🔖 移除書籤' : '🔖 加書籤') + '</button>' : '') + '</h2>' +
      '<pre class="lectext" id="lecText">' + body + '</pre>' +
      '<p class="meta">OCR 辨識文字：圖表、命盤與排版可能錯亂，以原講義為準。' + (SM && text ? '要劃線：先選取一段文字再按「劃線」。' : '') + '</p>' + markList + '<div class="lecbtns">' +
      (SM && text ? '<button type="button" data-lm="hl">劃線</button>' : '') +
      '<button type="button" data-lp="' + (i > 0 ? pages[i - 1] : '') + '"' + (i > 0 ? '' : ' disabled') + '>上一頁</button>' +
      '<button type="button" data-lp="' + (i >= 0 && i < pages.length - 1 ? pages[i + 1] : '') + '"' + (i >= 0 && i < pages.length - 1 ? '' : ' disabled') + '>下一頁</button>' +
      '<button type="button" class="go" data-lp="close">關閉</button></div>');
  }

  function putLearning(key, value) {
    const all = learning();
    all[key] = value;
    store('ziwei.learning', JSON.stringify(all));
  }
  /** 目前在講義文字裡選取的一段：{quote, hint}（hint 是在本頁文字裡的位置） */
  function lectureSelection() {
    const pre = $('lecText');
    const sel = typeof window.getSelection === 'function' ? window.getSelection() : null;
    if (!pre || !sel || !sel.rangeCount || sel.isCollapsed) return null;
    const r = sel.getRangeAt(0);
    if (!pre.contains || !pre.contains(r.startContainer) || typeof document.createTreeWalker !== 'function') return null;
    let hint = 0;
    const w = document.createTreeWalker(pre, 4 /* NodeFilter.SHOW_TEXT */);
    for (let n = w.nextNode(); n; n = w.nextNode()) {
      if (n === r.startContainer) { hint += r.startOffset; break; }
      hint += n.nodeValue.length;
    }
    return { quote: String(sel.toString()), hint };
  }
  function lectureMarkForm(f) {
    const SM = window.ZiweiStudyMarks;
    state.lecForm = f;
    const chips = f.bookmark ? '' : SM.colors.map((c) => '<button type="button" class="pchip' + (c === f.color ? ' on' : '') +
      '" data-lm="color" data-v="' + c + '"><span class="dot hl-' + c + '"></span>' + SM.colorNames[c] + '</button>').join('');
    showModal('<h2>' + (f.bookmark ? '書籤附註' : f.key ? '劃線附註' : '劃線') + '</h2>' +
      (f.bookmark ? '' : '<p class="meta">劃線文字（先在講義上選取，或輸入本頁的一段字）</p><textarea id="lhQuote" rows="3" maxlength="' + SM.MAX_QUOTE + '"' +
        (f.key ? ' readonly' : '') + ' style="width:100%">' + escHtml(f.quote || '') + '</textarea><div class="dsrow">' + chips + '</div>') +
      '<p class="meta">' + (f.bookmark ? '為什麼要回來看這頁（可留空）' : '附註（可留空）') + '</p><textarea id="lhNote" rows="3" maxlength="' + SM.MAX_NOTE + '" style="width:100%">' + escHtml(f.note || '') + '</textarea>' +
      '<p class="meta warn" id="lhErr"></p><div class="lecbtns"><button type="button" data-lm="cancel">取消</button><button type="button" class="go" data-lm="save">儲存</button></div>');
  }
  /** 影片筆記：時間預設帶入該節起點，±10 秒、±1 分快速調整（同 App） */
  function videoNoteForm(episode, seconds, note, error) {
    const SM = window.ZiweiStudyMarks;
    state.vnForm = { episode };
    showModal('<h2>第 ' + episode + ' 集　記一筆</h2><p class="meta">影片時間（分:秒，超過一小時寫 時:分:秒）</p>' +
      '<input id="vnTime" value="' + escHtml(SM.formatTime(seconds)) + '" inputmode="numeric" style="width:100%">' +
      '<div class="dsrow">' + [[-60, '−1 分'], [-10, '−10 秒'], [10, '+10 秒'], [60, '+1 分']].map(([d, label]) =>
        '<button type="button" class="mini" data-lm="vnShift" data-v="' + d + '">' + label + '</button>').join('') + '</div>' +
      '<p class="meta">筆記</p><textarea id="vnNote" rows="3" maxlength="' + SM.MAX_NOTE + '" style="width:100%">' + escHtml(note || '') + '</textarea>' +
      '<p class="meta warn" id="vnErr">' + escHtml(error || '') + '</p>' +
      '<div class="lecbtns"><button type="button" data-lp="close">取消</button><button type="button" class="go" data-lm="vnSave">儲存</button></div>');
  }
  function videoNoteAct(d) {
    const SM = window.ZiweiStudyMarks, f = state.vnForm;
    if (!SM || !f) return;
    const typed = SM.parseTime($('vnTime').value), note = String($('vnNote').value || '');
    if (d.lm === 'vnShift') {
      videoNoteForm(f.episode, Math.min(Math.max((typed == null ? 0 : typed) + Number(d.v), 0), 36000), note, '');
    } else if (d.lm === 'vnSave') {
      if (typed == null) { $('vnErr').textContent = '時間格式不正確，例如 12:34 或 1:02:03'; return; }
      if (!note.trim()) { $('vnErr').textContent = '請輸入筆記'; return; }
      putLearning(...SM.videoNote(f.episode, typed, note));
      closeModal();
      state.lecOpen = f.episode;
      openLectures();
    }
  }

  /** 我的書籤與筆記：講義書籤、劃線與影片時間筆記（同 App StudyMarksPage） */
  function openStudyMarks(filter) {
    const SM = window.ZiweiStudyMarks;
    if (!SM) return;
    filter = filter || state.smFilter || '全部';
    state.smFilter = filter;
    const L = learning(), marks = SM.allMarks(L), videos = SM.videoNotes(L);
    const rows = filter === '書籤' ? marks.filter(([, v]) => v.kind === 'bookmark') : filter === '劃線' ? marks.filter(([, v]) => v.kind === 'highlight')
      : filter === '影片' ? videos : [...marks, ...videos];
    const count = (kind) => marks.filter(([, v]) => v.kind === kind).length;
    showSheet('<h2>我的書籤與筆記</h2><p class="meta">講義書籤 ' + count('bookmark') + '、劃線 ' + count('highlight') + '、影片筆記 ' + videos.length +
      '。在講義頁按「劃線」或「加書籤」，在課程分節按「記一筆」新增；會包含在完整備份與 WebDAV 同步。</p>' +
      '<div class="dsrow">' + ['全部', '書籤', '劃線', '影片'].map((f) => '<button type="button" class="pchip' + (f === filter ? ' on' : '') + '" data-act="smFilter" data-v="' + f + '">' + f + '</button>').join('') +
      (marks.length || videos.length ? '<button type="button" class="mini" data-act="smCopy">複製成文字</button>' : '') + '</div><p class="meta" id="smMsg"></p>' +
      (rows.length ? rows.map(([k, v]) => {
        const s = SM.searchEntry(k, v);
        const lead = v.kind === 'bookmark' ? '🔖 ' : v.kind === 'highlight' ? '<span class="dot hl-' + v.color + '"></span>' : '▶ ';
        return '<div class="smrow"><button type="button" class="cand" data-act="smOpen" data-k="' + escHtml(k) + '"><b>' + lead + escHtml(s.title) + '</b><br><span class="mynote">' +
          escHtml(s.text) + '</span></button><button type="button" class="mini" data-act="smDel" data-k="' + escHtml(k) + '">刪除</button></div>';
      }).join('') : '<p class="mean">還沒有符合的書籤或筆記。</p>'));
    state.sheetAct = (d) => {
      if (d.act === 'smFilter') { openStudyMarks(d.v); return; }
      if (d.act === 'smCopy') {
        const txt = SM.asText(learning());
        const say = (m) => { if ($('smMsg')) $('smMsg').textContent = m; };
        if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(txt).then(() => say('已複製書籤與筆記'), () => say('無法存取剪貼簿'));
        else say('這個瀏覽器不支援複製');
        return;
      }
      const v = learning()[d.k];
      if (!v || SM.validEntry(d.k, v) !== true) { openStudyMarks(); return; }
      if (d.act === 'smDel') { putLearning(d.k, SM.removed(v)); openStudyMarks(); return; }
      if (d.act === 'smOpen') {
        if (v.kind) openLecture(v.book, v.page);
        else playVideo(v.episode, SM.formatTime(v.seconds));
      }
    };
  }

  /** 看盤題庫小盤：地支位置排 12 宮，只列答題用得到的星（同 App QuizBoard） */
  function quizBoardHtml(chart, showHua, label) {
    const Q = window.ZiweiQuiz, p2 = (n) => String(n).padStart(2, '0'), b = chart.birthSolar;
    const cells = chart.palaces.map((p) => {
      const [row, col] = Q.CELL[p.index];
      const stars = p.stars.filter((s) => Q.BOARD_STARS.includes(s)).map((s) => {
        const mk = showHua && p.sihua[s] ? p.sihua[s] : '';
        return '<span class="' + (Z.MAIN_STARS.includes(s) ? 'qzmain' : '') + (mk === '忌' ? ' qzji' : '') + '">' + escHtml(s + mk) + '</span>';
      }).join(' ');
      return '<div class="qzcell' + (p.index === chart.mingIndex ? ' qzming' : '') + '" style="grid-row:' + (row + 1) + ';grid-column:' + (col + 1) + '">' +
        '<b>' + escHtml(p.name + '　' + p.gan + p.zhi) + '</b><div class="qzstars">' + stars + '</div>' +
        (p.decade ? '<small>' + p.decade[0] + '-' + p.decade[1] + '</small>' : '') + '</div>';
    }).join('');
    return '<div class="qzboard" id="quizBoard">' + cells + '<div class="qzcenter">' + (label ? escHtml(label) + '<br>' : '') +
      b.y + '-' + p2(b.m) + '-' + p2(b.d) + ' ' + p2(b.h) + ':' + p2(b.mi) + '<br>' + Z.GAN[chart.yearGan] + Z.ZHI[chart.yearZhi] + '年生　' + escHtml(chart.gender) +
      '<br>' + escHtml(chart.bureau) + '</div></div>';
  }

  /** 看盤題庫：選題目來源與題型 → 看小盤作答 → 對答案看依據；答錯進複習卡、各題型答對率（同 App QuizPage） */
  function openQuiz() {
    const Q = window.ZiweiQuiz;
    if (!Q) return;
    const recs = history();
    const avail = (s) => s === '隨機生辰' || s === '講義範例盤' || (s === '目前命盤' && !!state.chart) || (s === '命盤庫隨機' && recs.length > 0);
    if (!state.qz) {
      state.qz = { source: state.chart ? '目前命盤' : recs.length ? '命盤庫隨機' : '隨機生辰', level: '全部', types: Q.TYPES.map((t) => t.id),
        hideHua: true, autoCard: true, seed: typeof window.__quizSeed === 'number' ? window.__quizSeed : (Date.now() & 0x7FFFFFFF), q: null }; // __quizSeed：測試固定種子
    }
    const z = state.qz;
    if (!z.level) z.level = '全部';
    if (!avail(z.source)) z.source = '隨機生辰';
    const L = learning(), stats = Q.stats(L), weak = Q.weakest(L), q = z.q;
    const sw = (act, on, text) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-act="' + act + '">' + (on ? '☑ ' : '☐ ') + text + '</button>';
    const shownTypes = Q.TYPES.filter((t) => z.level === '全部' || t.level === z.level);
    showSheet('<h2>看盤題庫</h2><p class="meta">從命盤自動出選擇題（共 ' + Q.TYPES.length + ' 種題型），答案由排盤程式算出並附依據；定義以宮位四面（簡少年 ch11-1）為準。</p>' +
      '<div class="dsrow">' + ['目前命盤', '命盤庫隨機', '講義範例盤', '隨機生辰'].map((s) => '<button type="button" class="pchip' + (s === z.source ? ' on' : '') + '" data-act="qzSource" data-v="' + s + '"' +
        (avail(s) ? '' : ' disabled') + '>' + s + '</button>').join('') + '</div>' +
      '<div class="dsrow"><span class="meta">難度：</span>' + ['全部', '初', '中', '進'].map((lv) => '<button type="button" class="pchip' + (lv === z.level ? ' on' : '') + '" data-act="qzLevel" data-v="' + lv + '">' + lv + '</button>').join('') +
        '<button type="button" class="mini" data-act="qzSelectLevel">' + (z.level === '全部' ? '全選全部' : '只選' + z.level + '級') + '</button></div>' +
      '<div class="dsrow">' + shownTypes.map((t) => '<button type="button" class="pchip' + (z.types.includes(t.id) ? ' on' : '') + '" data-act="qzType" data-v="' + t.id + '">' +
        escHtml(t.name + '（' + t.level + '）') + '</button>').join('') + '</div>' +
      '<div class="dsrow">' + sw('qzHide', z.hideHua, '小盤隱藏四化') + sw('qzAuto', z.autoCard, '答錯加入複習卡') + '</div>' +
      '<button type="button" class="go" data-act="qzNext">' + (q ? '下一題' : '開始出題') + '</button>' +
      (z.msg ? '<p class="meta" id="qzMsg">' + escHtml(z.msg) + '</p>' : '') +
      (q && z.chart ? quizBoardHtml(z.chart, !z.hideHua, z.label) +
        '<p class="meta">' + escHtml(q.typeName + '（' + q.level + '）') + '</p><p class="qzprompt">' + escHtml(q.prompt) + '</p>' +
        q.options.map((o, i) => '<button type="button" class="cand qzopt' + (z.picked == null ? '' : i === q.answer ? ' qzok' : i === z.picked ? ' qzbad' : '') + '" data-act="qzPick" data-v="' + i + '"' +
          (z.picked == null ? '' : ' disabled') + '>' + 'ABCD'[i] + '. ' + escHtml(o) + '</button>').join('') +
        (z.picked == null ? '' : '<p class="qzresult ' + (z.picked === q.answer ? 'qzok' : 'warn') + '">' + (z.picked === q.answer ? '答對了' : '答錯了，正解是 ' + 'ABCD'[q.answer]) + '</p>' +
          '<p>依據：' + escHtml(q.basis) + '</p><p class="meta">出處：' + escHtml(q.source) + '</p>') : '') +
      '<hr><b>各題型答對率</b>' + (weak ? '<p class="warn">最常錯：' + escHtml(weak.name) + '（' + weak.rate + '%，' + weak.attempts + ' 題）</p>' : '') +
      stats.map((s) => '<div class="meta">' + escHtml(s.name) + '：' + (s.attempts ? s.correct + '/' + s.attempts + '（' + s.rate + '%）' : '還沒答過') + '</div>').join(''));
    state.sheetAct = (d) => {
      if (d.act === 'qzSource') { if (avail(d.v)) z.source = d.v; }
      else if (d.act === 'qzLevel') { z.level = d.v; }
      else if (d.act === 'qzSelectLevel') {
        const ids = Q.TYPES.filter((t) => z.level === '全部' || t.level === z.level).map((t) => t.id);
        if (ids.length) z.types = ids;
      } else if (d.act === 'qzType') {
        if (z.types.includes(d.v)) { if (z.types.length > 1) z.types = z.types.filter((t) => t !== d.v); } else z.types = Q.TYPES.map((t) => t.id).filter((t) => t === d.v || z.types.includes(t));
      } else if (d.act === 'qzHide') z.hideHua = !z.hideHua;
      else if (d.act === 'qzAuto') z.autoCard = !z.autoCard;
      else if (d.act === 'qzNext') quizNext(recs);
      else if (d.act === 'qzPick' && z.q && z.picked == null) {
        const i = +d.v, ok = i === z.q.answer, key = Q.statPrefix + z.q.type;
        putLearning(key, Q.recorded(learning()[key], ok));
        z.picked = i;
        z.msg = null;
        if (!ok && z.autoCard) {
          putLearning('study-card:quiz-' + z.q.type + '-' + z.q.seed, Q.cardOf(z.q, z.label));
          z.msg = '已加入複習卡（教材複習卡與錯題本）';
        }
      } else return;
      openQuiz();
    };
  }
  function quizNext(recs) {
    const Q = window.ZiweiQuiz, PR = window.ZiweiPractice, z = state.qz;
    z.msg = null;
    let exList = state.prExamples || (window.ZiweiJianExamples && window.ZiweiJianExamples.examples) || null;
    if (z.source === '講義範例盤' && !exList) {
      z.msg = '正在載入講義範例盤…';
      practiceExamples().then((data) => {
        state.prExamples = (data && data.examples) || [];
        quizNext(recs);
        openQuiz();
      }).catch((e) => {
        z.msg = '講義範例盤載入失敗：' + (e && e.message ? e.message : e);
        openQuiz();
      });
      return;
    }
    for (let tries = 0; tries < 8; tries++) {
      z.seed = (z.seed + 1) & 0x7FFFFFFF;
      let chart = null, label = null;
      try {
        if (z.source === '目前命盤') chart = state.chart;
        else if (z.source === '命盤庫隨機') {
          const r = recs[Math.floor(Q.rng(z.seed)() * recs.length)];
          chart = chartOfInput(r);
          label = r.name || '';
        } else if (z.source === '講義範例盤') {
          if (!PR || !exList.length) continue;
          const ex = exList[Math.floor(Q.rng(z.seed)() * exList.length)];
          chart = PR.chartOf(ex);
          label = '講義 ' + ex.book + ' p' + ex.page + '｜' + ex.title;
        } else {
          const b = Q.randomBirth(z.seed);
          chart = Z.chartFromSolar({ y: b.y, m: b.m, d: b.d, h: b.h, mi: b.mi }, b.gender, schoolOpts());
          label = '隨機生辰';
        }
      } catch (e) { chart = null; }
      if (!chart) continue;
      const next = Q.next(chart, Q.TYPES.map((t) => t.id).filter((t) => z.types.includes(t)), z.seed, { year: new Date().getFullYear() });
      if (!next) continue;
      Object.assign(z, { q: next, chart, label, picked: null });
      return;
    }
    z.msg = '這個來源出不了選到的題型，換個來源或多選幾種題型。';
  }

  // ---------------------------------------------------------- 講義範例盤練習（同 App PracticeListPage／PracticePage）
  function practiceExamples() {
    if (!state.prData) {
      state.prData = window.ZiweiJianExamples ? Promise.resolve(window.ZiweiJianExamples)
        : fetch('jian_examples.json').then((r) => { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); });
    }
    return state.prData;
  }
  function practiceStatusText(s) {
    return !s.done ? '還沒做' : '做過 ' + s.attempts + ' 次・檢核 ' + s.score + '/' + s.total + (s.self ? '・自評 ' + s.self : '');
  }
  async function openPractice(chapter) {
    const PR = window.ZiweiPractice;
    if (!PR) return;
    let data;
    try { data = await practiceExamples(); } catch (e) {
      state.prData = null;
      showSheet('<h2>講義範例盤練習</h2><p class="meta">範例盤載入失敗（第一次需連網）：' + escHtml(e && e.message ? e.message : e) + '</p>');
      return;
    }
    const list = data.examples, L = learning();
    state.prChapter = chapter || state.prChapter || '全部';
    const chapters = ['全部', ...new Set(list.map((e) => e.chapter))];
    const rows = list.filter((e) => state.prChapter === '全部' || e.chapter === state.prChapter);
    const done = list.filter((e) => PR.status(L, e).done).length;
    showSheet('<h2>講義範例盤練習</h2><p class="meta">簡少年講義 ' + list.length + ' 張範例盤（已做 ' + done + ' 張）。講義只有題目與命盤、完整解法在課程影音，' +
      '這裡對照的是排盤事實、講義原字與同章節實戰提示，不是老師的解答。</p>' +
      '<div class="dsrow">' + chapters.map((c) => '<button type="button" class="pchip' + (c === state.prChapter ? ' on' : '') + '" data-act="prCh" data-v="' + escHtml(c) + '">' + escHtml(c) + '</button>').join('') + '</div>' +
      rows.map((e) => '<button type="button" class="cand" data-act="prOpen" data-v="' + escHtml(e.id) + '"><b>' + escHtml(e.book + ' p' + e.page + '　' + e.title + (e.check ? '（題目待確認）' : '')) +
        '</b><br><small>' + escHtml(e.chapter + '・重點看' + e.focus + '・' + practiceStatusText(PR.status(L, e))) + '</small></button>').join(''));
    state.sheetAct = (d) => {
      if (d.act === 'prCh') openPractice(d.v);
      else if (d.act === 'prOpen') { const ex = list.find((e) => e.id === d.v); if (ex) openPracticeExample(ex); }
    };
  }
  function openPracticeExample(ex) {
    const PR = window.ZiweiPractice;
    if (!state.pr || state.pr.ex.id !== ex.id) {
      const chart = PR.chartOf(ex), prev = learning()[PR.keyOf(ex)], ok = PR.validRecord(prev);
      const checks = PR.checkpoints(chart, ex);
      state.pr = { ex, chart, checks, points: PR.keyPoints(chart, PR.focusIndex(chart, ex)), answers: checks.map(() => null), revealed: false, hideHua: true,
        conclusion: ok ? prev.conclusion : '', after: ok ? (prev.after || '') : '', self: ok ? (prev.self || null) : null, msg: null };
    }
    const s = state.pr, diffs = PR.diffs(s.chart);
    const score = s.checks.filter((q, k) => s.answers[k] === q.answer).length;
    const m = PR.match(s.points, s.conclusion);
    showSheet('<h2>' + escHtml(ex.title) + '</h2><p class="meta">' + escHtml(ex.book + ' p' + ex.page + '・' + ex.chapter + '・重點看' + ex.focus + (ex.check ? '・題目待對照原講義確認' : '')) + '</p>' +
      (diffs.length ? '<p class="meta warn">與講義不同：' + escHtml(diffs.join('；')) + '。</p>' : '') +
      '<div class="dsrow"><button type="button" class="pchip' + (s.hideHua ? ' on' : '') + '" data-act="prHide">' + (s.hideHua ? '☑ ' : '☐ ') + '小盤隱藏四化</button>' +
      '<button type="button" class="mini" data-act="prBack">← 回清單</button></div>' +
      quizBoardHtml(s.chart, !s.hideHua, '講義 ' + ex.book + ' p' + ex.page) +
      '<b>檢核題（答了馬上看對錯）</b>' + s.checks.map((q, k) => '<p class="qzprompt">' + (k + 1) + '. ' + escHtml(q.prompt) + '</p><div class="dsrow">' +
        q.options.map((o, i) => '<button type="button" class="mini' + (s.answers[k] == null ? '' : i === q.answer ? ' qzok' : i === s.answers[k] ? ' qzbad' : '') + '" data-act="prPick" data-k="' + k + '" data-v="' + i + '"' +
          (s.answers[k] == null ? '' : ' disabled') + '>' + 'ABCD'[i] + '. ' + escHtml(o) + '</button>').join('') + '</div>' +
        (s.answers[k] == null ? '' : '<p class="meta">' + (s.answers[k] === q.answer ? '✓ ' : '✗ ') + escHtml(q.basis) + '</p>')).join('') +
      '<p class="meta">我的結論（寫下怎麼判斷這一題）</p><textarea id="prConclusion" rows="4" maxlength="5000" style="width:100%">' + escHtml(s.conclusion) + '</textarea>' +
      '<button type="button" class="go" data-act="prReveal"' + (s.revealed ? ' disabled' : '') + '>翻開對照</button>' +
      (!s.revealed ? '' : '<hr><b id="prScore">檢核題 ' + score + '/' + s.checks.length + '</b>' +
        '<p><b>結論提示</b>（比對你寫的字，只當提示、不計分）</p>' +
        (m.hit.length ? '<p class="qzok" style="white-space:pre-wrap">你有提到：\n' + escHtml(m.hit.map((x) => '・' + x).join('\n')) + '</p>' : '') +
        (m.miss.length ? '<p class="warn" style="white-space:pre-wrap">可以再看看：\n' + escHtml(m.miss.map((x) => '・' + x).join('\n')) + '</p>' : '') +
        '<p><a class="lec" data-lec="' + escHtml(ex.book) + '|' + ex.page + '">📖 看講義原文 ' + escHtml(ex.book + ' p' + ex.page) + '</a></p>' +
        (ex.hints.length ? '<b>同章節實戰提示（簡少年講義）</b>' + ex.hints.map((h) => '<p class="meta" style="white-space:pre-wrap">' +
          escHtml(h.title + '（p' + h.pages.join('、p') + '）\n' + h.text.join('\n')) + '</p>').join('') : '') +
        '<p><b>自評</b>（「不會」會加入複習卡）</p><div class="dsrow">' + PR.SELF.map((x) => '<button type="button" class="pchip' + (s.self === x ? ' on' : '') + '" data-act="prSelf" data-v="' + x + '">' + x + '</button>').join('') + '</div>' +
        '<p class="meta">看完課程後的正解（可留空，之後再補）</p><textarea id="prAfter" rows="3" maxlength="3000" style="width:100%">' + escHtml(s.after) + '</textarea>' +
        '<button type="button" class="go" data-act="prSave">儲存</button>' + (s.msg ? '<p class="meta" id="prMsg">' + escHtml(s.msg) + '</p>' : '') +
        '<p class="meta">排盤用講義的庚干四化「陽武陰同」。</p>'));
    state.sheetAct = (d) => {
      if ($('prConclusion')) s.conclusion = String($('prConclusion').value || '');
      if ($('prAfter')) s.after = String($('prAfter').value || '');
      const save = (newAttempt) => {
        const rec = PR.record(learning()[PR.keyOf(ex)], { conclusion: s.conclusion, answers: s.answers, score: s.checks.filter((q, k) => s.answers[k] === q.answer).length,
          total: s.checks.length, self: s.self, after: s.after }, new Date(), newAttempt);
        putLearning(PR.keyOf(ex), rec);
        if (!newAttempt && s.self === '不會') { putLearning(PR.cardKey(ex), PR.cardOf(ex, s.points, rec)); s.msg = '已存檔，並加入複習卡（教材複習卡與錯題本）'; } else if (!newAttempt) s.msg = '已存檔';
      };
      if (d.act === 'prBack') { state.pr = null; openPractice(); return; }
      if (d.act === 'prHide') s.hideHua = !s.hideHua;
      else if (d.act === 'prPick') { if (s.answers[+d.k] == null) s.answers[+d.k] = +d.v; }
      else if (d.act === 'prReveal') { if (!s.revealed) { s.revealed = true; save(true); } }
      else if (d.act === 'prSelf') s.self = d.v;
      else if (d.act === 'prSave') save(false);
      else return;
      openPracticeExample(ex);
    };
  }

  /** 講義視窗裡的書籤、劃線操作（data-lm） */
  function lectureMarkAct(d) {
    const SM = window.ZiweiStudyMarks, cur = state.lecCur;
    if (!SM || !cur) return;
    const reopen = () => openLecture(cur.book, cur.page);
    if (d.lm === 'bm') {
      const k = SM.bookmarkKey(cur.book, cur.page), old = learning()[k];
      if (old && SM.validMark(old) && !old.deleted) putLearning(k, SM.removed(old));
      else putLearning(...SM.bookmark(cur.book, cur.page, ''));
      reopen();
    } else if (d.lm === 'del') {
      const old = learning()[d.k];
      if (old && SM.validMark(old)) putLearning(d.k, SM.removed(old));
      reopen();
    } else if (d.lm === 'edit') {
      const v = learning()[d.k];
      if (!v || !SM.validMark(v)) { reopen(); return; }
      lectureMarkForm(v.kind === 'bookmark' ? { bookmark: true, key: d.k, note: v.note || '' } : { key: d.k, quote: v.quote, color: v.color, note: v.note || '' });
    } else if (d.lm === 'hl') {
      const sel = lectureSelection() || state.lecSel;
      lectureMarkForm({ quote: sel ? sel.quote : '', hint: sel ? sel.hint : 0, color: 'yellow', note: '' });
    } else if (d.lm === 'color') {
      const f = state.lecForm;
      lectureMarkForm({ ...f, color: d.v, quote: $('lhQuote') ? $('lhQuote').value : f.quote, note: $('lhNote').value });
    } else if (d.lm === 'cancel') {
      reopen();
    } else if (d.lm === 'save') {
      const f = state.lecForm, note = String($('lhNote').value || '');
      try {
        if (f.bookmark) putLearning(...SM.bookmark(cur.book, cur.page, note));
        else if (f.key) {
          const next = { ...learning()[f.key], color: f.color, updatedAt: new Date().toISOString() };
          delete next.note;
          if (note.trim()) next.note = note.trim().slice(0, SM.MAX_NOTE);
          putLearning(f.key, next);
        } else putLearning(...SM.highlight(cur.text, cur.book, cur.page, $('lhQuote').value, f.hint || 0, f.color, note));
      } catch (err) {
        $('lhErr').textContent = err && err.message ? err.message : String(err);
        return;
      }
      reopen();
    }
  }

  /** 本機課程影片：檔名以集數開頭（06_第6节…mp4）；瀏覽器只在這次開啟期間記得選過的檔案 */
  const videoMatch = (ep, name) => new RegExp('^0?' + ep + '[_\\s-].*\\.(mp4|m4v|mov|mkv|webm)$', 'i').test(name);
  function playVideo(video, time) {
    const sec = (window.ZiweiStudyMarks && window.ZiweiStudyMarks.parseTime(time)) || 0;
    const f = (state.videoFiles || []).find((x) => videoMatch(video, x.name));
    if (!f) {
      showModal('<h2>播放 第 ' + video + ' 集 ' + time + '</h2><p class="meta">選取本機的課程影片（可一次選多部；檔名要以集數開頭，例如 06_第6节…mp4）。' +
        '瀏覽器不會記住影片位置，重新開啟 PWA 後要再選一次；App 版會記住。</p>' +
        (state.videoFiles && state.videoFiles.length ? '<p class="meta" style="color:var(--accent)">已選的影片裡沒有第 ' + video + ' 集。</p>' : '') +
        '<label class="tool"><b>選取影片</b><small>可多選</small><input type="file" id="vidPick" accept="video/*" multiple style="display:none"></label>' +
        '<div class="lecbtns"><button type="button" data-lp="close">取消</button></div>');
      $('vidPick').addEventListener('change', (e) => {
        state.videoFiles = [...(state.videoFiles || []), ...Array.from((e.target && e.target.files) || [])];
        playVideo(video, time);
      });
      return;
    }
    if (state.videoUrl) URL.revokeObjectURL(state.videoUrl);
    state.videoUrl = URL.createObjectURL(f);
    state.lastVideoPos = state.lastVideoPos || {};
    state.lastVideoPos[video] = sec;
    showModal('<h2>第 ' + video + ' 集　' + time + '</h2><video id="vidPlayer" controls playsinline src="' + state.videoUrl + '"></video>' +
      '<div class="lecbtns"><button type="button" class="mini" id="vidNoteBtn">⏱ 記一筆</button><button type="button" class="go" data-lp="close">返回</button></div>');
    const v = $('vidPlayer');
    v.addEventListener('loadedmetadata', () => {
      v.currentTime = Math.min(sec, Math.max(0, (v.duration || sec + 1) - 1));
      if (v.play) { const pr = v.play(); if (pr && pr.catch) pr.catch(() => {}); }
    });
    v.addEventListener('timeupdate', () => {
      if (Number.isFinite(v.currentTime)) state.lastVideoPos[video] = Math.floor(v.currentTime);
    });
    if ($('vidNoteBtn')) {
      $('vidNoteBtn').onclick = () => {
        const cur = Number.isFinite(v.currentTime) ? Math.floor(v.currentTime) : (state.lastVideoPos[video] ?? sec);
        state.lastVideoPos[video] = cur;
        if (v.pause) v.pause();
        videoNoteForm(video, cur, '', '');
      };
    }
  }

  // ---------------------------------------------------------- 課程：收藏、已讀、筆記（ziwei.learning，鍵與 App 相同）
  function learning() {
    try { const v = JSON.parse(store('ziwei.learning') || '{}'); return v && typeof v === 'object' && !Array.isArray(v) ? v : {}; } catch (e) { return {}; }
  }
  function setLearning(key, values) {
    const all = learning();
    all[key] = { ...(all[key] || {}), ...values, updatedAt: new Date().toISOString() };
    store('ziwei.learning', JSON.stringify(all));
  }

  function openLectures(filter, focus) {
    filter = typeof filter === 'string' ? filter : (state.lecFilter || '全部');
    state.lecFilter = filter;
    if (focus) state.lecOpen = focus.video;
    const L = learning();
    const get = (k) => L[k] || {};
    const secKey = (e, s) => 'section:' + e.video + ':' + s.time;
    const eps = ((window.LECTURES && window.LECTURES.episodes) || []).filter((e) => filter === '全部' ||
      (filter === '收藏' && (get('course:' + e.video).favorite || e.sections.some((s) => get(secKey(e, s)).favorite))) ||
      (filter === '未讀' && e.sections.some((s) => !get(secKey(e, s)).read)));
    const chips = ['全部', '收藏', '未讀'].map((f) => '<button type="button" class="pchip' + (f === filter ? ' on' : '') + '" data-act="lcFilter" data-v="' + f + '">' + f + '</button>').join('');
    const btn = (act, k, ep, label) => '<button type="button" class="mini" data-act="' + act + '" data-k="' + k + '" data-ep="' + ep + '">' + label + '</button>';
    const SM = window.ZiweiStudyMarks;
    // 這一節的影片筆記：從本節起點到下一節起點（第一節從 0 秒起），同 App
    const secNotes = (e, n) => {
      if (!SM) return '';
      const from = n <= 0 ? 0 : SM.parseTime(e.sections[n].time) || 0;
      const to = n + 1 < e.sections.length ? SM.parseTime(e.sections[n + 1].time) ?? Infinity : Infinity;
      return SM.videoNotes(L, e.video).filter(([, v]) => v.seconds >= from && v.seconds < to).map(([k, v]) =>
        '<div class="vnote"><a class="lec" data-vid="' + e.video + '|' + SM.formatTime(v.seconds) + '">▶ ' + SM.formatTime(v.seconds) + '</a> ' +
        escHtml(v.note) + ' <button type="button" class="mini" data-act="vnDel" data-k="' + escHtml(k) + '" data-ep="' + e.video + '">刪除</button></div>').join('');
    };
    const sec = (e, s, n) => {
      const k = secKey(e, s), st = get(k), id = 'note-' + e.video + '-' + n;
      const focused = focus && focus.video === e.video && focus.time === s.time;
      return '<div class="lsec' + (focused ? ' focus' : '') + '"><b>' + escHtml(s.time) + '　' + escHtml(s.title) + '</b>' +
        (s.points.length ? '<br>' + s.points.map(escHtml).join('<br>') : '') +
        '<div class="dsrow"><a class="lec" data-vid="' + e.video + '|' + s.time + '">▶ 播放 ' + s.time + '</a>' +
        btn('lcRead', k, e.video, st.read ? '✓ 已讀' : '○ 標記已讀') + btn('lcFav', k, e.video, st.favorite ? '🔖 已收藏' : '收藏分節') +
        (SM ? '<button type="button" class="mini" data-act="vnAdd" data-ep="' + e.video + '" data-t="' + escHtml(s.time) + '">⏱ 記一筆</button>' : '') + '</div>' +
        (st.note ? '<p class="mynote">我的筆記：' + escHtml(st.note) + '</p>' : '') + secNotes(e, n) +
        '<div class="synform"><textarea id="' + id + '" rows="2" placeholder="我的筆記" style="flex:1;padding:6px;">' + escHtml(st.note || '') + '</textarea></div>' +
        '<button type="button" class="mini" data-act="lcNote" data-k="' + k + '" data-ep="' + e.video + '" data-id="' + id + '">儲存筆記</button></div>';
    };
    const html = '<h2>吳明光課程大綱</h2><p class="meta">第 12–28 節課程摘要與重點；▶ 播放本機影片並跳到該秒數。可收藏、標記已讀、寫筆記（存在這台裝置的瀏覽器）。</p>' +
      '<div class="dsrow">' + chips + '</div>' +
      (eps.length ? eps.map((e) => {
        const read = e.sections.filter((s) => get(secKey(e, s)).read).length;
        const fav = get('course:' + e.video).favorite;
        return '<details class="notes"' + (state.lecOpen === e.video ? ' open' : '') + '><summary>' + (fav ? '★ ' : '') + '第 ' + e.lesson + ' 節　' +
          escHtml(e.title) + '（影片 ' + e.video + '）　已讀 ' + read + '/' + e.sections.length + '</summary>' +
          (e.summary ? '<p class="mean">' + escHtml(e.summary) + '</p>' : '') +
          btn('lcCourseFav', 'course:' + e.video, e.video, fav ? '★ 取消收藏課程' : '☆ 收藏課程') +
          e.sections.map((s, n) => sec(e, s, n)).join('') + '</details>';
      }).join('') : '<p class="mean">沒有符合條件的課程。</p>');
    const top = $('sheetBody').scrollTop;
    showSheet(html);
    if (!focus) $('sheetBody').scrollTop = top;
    state.sheetAct = (d) => {
      if (d.act === 'lcFilter') { openLectures(d.v); return; }
      const cur = learning()[d.k] || {};
      if (d.act === 'lcRead') setLearning(d.k, { read: !cur.read });
      else if (d.act === 'lcFav' || d.act === 'lcCourseFav') setLearning(d.k, { favorite: !cur.favorite });
      else if (d.act === 'lcNote') setLearning(d.k, { note: String($(d.id).value || '').trim() });
      else if (d.act === 'vnAdd') {
        const ep = +d.ep;
        const pre = (state.lastVideoPos && state.lastVideoPos[ep] != null) ? state.lastVideoPos[ep] : (SM.parseTime(d.t) || 0);
        videoNoteForm(ep, pre, '', '');
        return;
      }
      else if (d.act === 'vnDel') { const v = learning()[d.k]; if (v && SM.validVideoNote(v)) putLearning(d.k, SM.removed(v)); }
      else return;
      state.lecOpen = +d.ep;
      openLectures();
    };
  }

  // ---------------------------------------------------------- 教材全文搜尋
  function openKbSearch() {
    if (!teachersReady()) { loadTeachers().then(openKbSearch); return; }
    const L = window.ZiweiLearn;
    if (!state.kbIndex) {
      state.kbIndex = L.searchIndexFrom(window.KB, window.TEACHERS || { entries: [] }, window.PATTERNS || { patterns: [] }, window.LECTURES || { episodes: [] });
    }
    state.ksKind = state.ksKind || '全部';
    showSheet('<h2>教材全文搜尋</h2><div class="synform"><input id="ksQ" placeholder="搜尋星曜、宮位、課程或逐字稿" value="' + escHtml(state.ksQ || '') + '"></div>' +
      '<div class="dsrow">' + ['全部', '課程', '星曜', '格局', '逐字稿'].map((k) => '<button type="button" class="pchip' + (k === state.ksKind ? ' on' : '') +
        '" data-act="ksKind" data-v="' + k + '">' + k + '</button>').join('') + '</div><div id="ksOut"></div>');
    $('ksQ').addEventListener('input', () => { state.ksQ = $('ksQ').value; renderKs(); });
    state.sheetAct = (d) => {
      if (d.act === 'ksKind') { state.ksKind = d.v; openKbSearch(); } else if (d.act === 'ksOpen') openKsItem(+d.v);
    };
    renderKs();
  }

  function renderKs() {
    const L = window.ZiweiLearn, q = state.ksQ || '';
    const found = q.trim() ? state.kbIndex.map((e, i) => [e, i])
      .filter(([e]) => (state.ksKind === '全部' || e.kinds.includes(state.ksKind)) && L.matches(e, q)) : [];
    $('ksOut').innerHTML = '<p class="meta">' + (q.trim() ? '找到 ' + found.length + ' 筆' + (found.length > 100 ? '（顯示前 100 筆）' : '') : '輸入關鍵字；可用空格同時搜尋多個詞。') + '</p>' +
      found.slice(0, 100).map(([e, i]) => '<button type="button" class="cand" data-act="ksOpen" data-v="' + i + '"><b>' + escHtml(ptext(e.title)) + '</b><br><small>' +
        escHtml(e.source) + '</small><br>' + escHtml(L.snippet(e, q)) + '</button>').join('');
  }

  function openKsItem(i) {
    const e = state.kbIndex[i];
    if (e.kinds.includes('課程') && e.video != null) { openLectures('全部', { video: e.video, time: e.time }); return; }
    showSheet('<h2>' + escHtml(e.title) + '</h2>' + srcHtml(e.raw.source || e.raw, e.raw.teacher ? '' : '大耕') +
      '<p class="mean" style="white-space:pre-wrap"><!--raw-->' + escHtml(e.text) + '<!--/raw--></p>' +
      '<button type="button" class="tool" data-act="ksBack"><b>← 回搜尋結果</b></button>');
    state.sheetAct = (d) => { if (d.act === 'ksBack') openKbSearch(); };
  }

  function currentEventOwner() {
    const s = savedEntry();
    const curTimeKey = ($('date').value || '') + '|' + ($('time').value || '') + '|' + $('gender').value;
    const altKey = ($('date').value || '') + '|' + $('gender').value + '|' + ($('place').value || '');
    return {
      key: (s && s.id) ? s.id : curTimeKey,
      timeKey: curTimeKey,
      altKey,
      saved: s,
      matches(e) {
        if (!e || !e.profile) return true;
        return (s && s.id && e.profile === s.id) || e.profile === curTimeKey || e.profile === altKey;
      },
    };
  }

  // ---------------------------------------------------------- AI 助教：三師本地論斷、Gemini 多輪問答（金鑰只存在這台裝置）
  function aiFeature() {
    if (!aiUi) {
      const feature = window.ZiweiAiUi || (typeof require === 'function' ? require('./ai_ui.js') : null);
      aiUi = feature.create({ $, store, escHtml, ptext, pn, srcHtml, showSheet, loadTeachers,
        byId, teachEntries, effectivePatterns, currentChartText, readAppExtra,
        snapshotInput: () => window.ZiweiBackup.toAppRecord({ ...(savedEntry() || {}), ...currentInput() }, readSchoolStore()),
        saveSnapshot: (row) => personal().saveSnapshot(row),
        currentEventOwner, palaceNotes, view: () => state, setAction: (fn) => { state.sheetAct = fn; },
        showPalace: showPalaceOnBoard });
    }
    return aiUi;
  }
  function openAi(tab, custom) { return aiFeature().open(tab, custom); }
  /** 從 AI 回答點宮名回到盤面：標出本宮、三方四正並畫該宮飛星（同 App _showPalaceOnBoard） */
  function showPalaceOnBoard(i) {
    if (!state.chart) return;
    closeSheet();
    state.flySource = i;
    state.flyHidden = false;
    highlight(i);
    drawFlying();
    const n = pn(state.chart.palaces[i].name);
    if ($('hint')) $('hint').textContent = '已在盤面標出' + (n.endsWith('宮') ? n : n + '宮');
  }

  /** 點中宮：完整命盤資料（命主身主、來因、斗君、門派） */
  function openChartInfo() {
    const { chart, ov } = state;
    if (!chart) return;
    const row = (k, v) => '<div class="crow"><b>' + k + '</b>' + v + '</div>';
    let html = '<h2>命盤資料</h2>' +
      row('命局', Z.GAN[chart.yearGan] + Z.ZHI[chart.yearZhi] + '年　' + chart.gender + '命　' + chart.bureau) +
      row('西曆', chart.birthSolar.y + '-' + pad(chart.birthSolar.m) + '-' + pad(chart.birthSolar.d) + '　' + chart.birthTime) +
      row('農曆', chart.lunar.year + '年' + (chart.lunar.isLeap ? '閏' : '') + chart.lunar.month + '月' + chart.lunar.day + '日');
    if (B) {
      // 四柱年月依農曆（與排盤一致）；八字年以立春、月以節氣交接
      const zp = B.ziweiPillars(chart), bp = B.baziPillars(chart), t = B.birthTerm(chart);
      const differs = B.pillarsText(bp) !== B.pillarsText(zp);
      html += row('四柱', B.pillarsText(zp)) + row('納音', B.nayinText(zp)) +
        (differs ? row('八字', B.pillarsText(bp) + '（節氣）') : '') +
        row('節氣', B.birthTermText(t) + (t.nearJie ? '<br>⚠ 出生在交節前後 ' + B.NEAR_TERM_HOURS + ' 小時內，八字月柱可能有誤差，請以萬年曆核對。' : '')) +
        '<p class="meta">' + (differs ? '四柱年月依農曆，與排盤一致；八字年以立春、月以節氣交接，所以兩者不同。日柱、時柱相同。'
          : '四柱年月依農曆，與排盤一致；此盤依節氣排的八字四柱也相同。') + '</p>';
      // 八字整合：十神、藏干、起運、大運、日主強弱（同 App 命盤資料）
      const names = ['年', '月', '日', '時'], gods = B.stemTenGods(bp), hid = B.hiddenTenGods(bp);
      const luck = B.baziLuck(chart), st = B.dayStrength(chart);
      const pts = (t) => (t % 10 === 0 ? String(t / 10) : (t / 10).toFixed(1));
      html += row('十神', names.map((n, i) => n + ' ' + Z.GAN[bp[i][0]] + gods[i]).join('　')) +
        row('藏干', bp.map((p, i) => Z.ZHI[p[1]] + ' ' + B.HIDDEN[p[1]].map((g, k) => Z.GAN[g] + hid[i][k]).join('')).join('　')) +
        row('起運', B.baziLuckText(chart)) +
        row('大運', luck.pillars.map((p, i) => B.gz(p) + ' ' + luck.ageAt(i)).join('・')) +
        row('日主', B.dayStrengthText(chart) + '（' + (st.deLing ? '得令' : '失令') + '）<br>計分：' +
          st.parts.filter((e) => e[3] > 0).map((e) => e[0] + e[1] + e[2] + ' ' + pts(e[3])).join('、')) +
        '<p class="meta">天干每字 10 分；地支年 10、月令 30、日 15、時 15，依藏干本氣／中氣／餘氣分配；比劫與印星合計，滿 100。' +
        '60 以上身強、50–59 偏強、40–49 偏弱、未滿 40 身弱（標準計分，各派算法不同，僅供參考）。</p>';
    }
    html += row('命宮', Z.ZHI[chart.mingIndex] + '　<b>身宮</b>' + Z.ZHI[chart.shenIndex]);
    if (window.Shensha) html += row('命主', window.Shensha.mingZhu(chart) + '　<b>身主</b>' + window.Shensha.shenZhu(chart));
    if (window.ZiweiTools) {
      const lp = chart.palaces[window.ZiweiTools.laiyinIndex(chart)];
      html += row('來因', pn(lp.name) + '（' + lp.gan + lp.zhi + '）');
    }
    if (ov) {
      html += row('流年', ov.year + '　' + ov.annual.gz + '年　虛歲 ' + ov.age) +
        row('大限', ov.decade.label + '　' + ov.decade.gz) + row('斗君', Z.ZHI[ov.doujunIndex]);
    }
    // 這張盤的中宮文字（存在命盤紀錄 centerNote）
    const saved = savedEntry();
    html += schoolNote(chart) + '<h3>這張盤的中宮文字</h3>' + (saved
      ? '<div class="synform"><textarea id="ciNote" rows="2" maxlength="200" style="flex:1;padding:6px;">' + escHtml(saved.centerNote || '') +
        '</textarea></div><p class="meta">可用 {姓名}{虛歲}{流年} 等代碼；顯示設定要勾選「自訂文字」。</p>' +
        '<button type="button" class="go" data-act="ciSave">儲存</button>'
      : '<p class="meta">命盤儲存後才能寫這張盤自己的中宮文字。</p><button type="button" class="tool" data-act="ciSaveChart"><b>儲存命盤</b></button>');
    showSheet(html);
    state.sheetAct = (d) => {
      if (d.act === 'ciSave') {
        const k = histKey(currentInput()), note = String($('ciNote').value || '').trim();
        saveList('ziwei.history', history().map((i) => (histKey(i) === k ? { ...i, centerNote: note } : i)));
        state.sheetAct = null;
        closeSheet();
        draw();
      } else if (d.act === 'ciSaveChart') {
        state.sheetAct = null;
        closeSheet();
        openSave();
      }
    };
  }

  /** 中宮八字表（同 App _baziTable）：時日月年由左而右，天干十神在上、干支依五行上色、藏干十神在下 */
  const WUXING_CLASS = ['wx-mu', 'wx-huo', 'wx-tu', 'wx-jin', 'wx-shui'];
  const ZHI_ELEMENT = [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4];
  function baziTableHtml(value) {
    const parts = String(value).split('／');
    if (parts.length !== 3) return '';
    const gods = parts[0].split(' '), ps = parts[1].split(' '), hid = parts[2].split(' ');
    const el = (ch) => { const g = Z.GAN.indexOf(ch); return g >= 0 ? Math.floor(g / 2) : ZHI_ELEMENT[Z.ZHI.indexOf(ch)]; };
    const col = (i) => '<div class="bzcol"><small>' + ['年', '月', '日', '時'][i] + '</small><i>' + gods[i] + '</i>' +
      ps[i].split('').map((ch) => '<b class="' + WUXING_CLASS[el(ch)] + '">' + ch + '</b>').join('') +
      hid[i].split('').map((h) => '<small>' + h + '</small>').join('') + '</div>';
    return '<div class="cbazi">' + [3, 2, 1, 0].map(col).join('') + '</div>';
  }

  /** 中宮內容（傳統直書固定納入四柱與圖例；現代卡片依「中宮顯示」設定） */
  function centerHtml(chart, ov) {
    const p = prefs();
    const trad = PR.boardLayoutOf(p) === 'traditional';
    const centerLay = trad
      ? ['summary', 'solar', 'lunar', 'mingzhu', 'laiyin', 'qiyun', 'strength', 'baziTable', 'annual', 'decade', 'custom'].map((id) => ({ id, on: true }))
      : PR.centerLayoutOf(p.centerLayout);
    const lines = PR.center.centerLines({ chart, ov, record: savedEntry() || {}, sharedText: p.centerText || '', privacy: !!(state.privacy || state.projector), ageOnly: !!state.projector && PR.projectorAgeOnlyOf(p) }, centerLay);
    const st = boardArrowStyle();
    const legend = PR.selfHuaDisplayOf(p) === 'arrow' ? '<div class="shlegend" data-nodk>' + PR.HUA_ORDER.filter((h) => !PR.hiddenHuaOf(p).includes(h)).map((h) =>
      '<span style="color:' + PR.cssColor(st.colors[h]) + '">● ' + h + '</span>').join('') +
      '<small>' + (PR.selfHuaLongOf(p) ? '自化：往外離心；向心由對宮穿過中宮' : '自化：往外離心、往內向心') + '</small></div>' : '';
    const tradLegend = trad
      ? '<div class="t-cleg"><span class="t-sq n"></span>祿 <span class="t-sq a"></span>權 <span class="t-sq d"></span>科 <span class="t-sq f"></span>忌</div>'
      : '';
    return legend + ptext(lines.map((l) => {
      switch (l.kind) {
        case 'title': return '<div class="ctitle">' + escHtml(l.value) + '</div>';
        case 'summary': return '<div class="csub">' + escHtml(l.value) + '</div>';
        case 'row': return '<div class="crow"><b>' + l.label + '</b>' + escHtml(l.value) + '</div>';
        case 'text': return '<div class="ctext">' + escHtml(l.value).replace(/\n/g, '<br>') + '</div>';
        case 'layers': return '<div class="legend"><i class="hua n">本命</i>' + (ov ? '<i class="hua d">大限</i><i class="hua a">流年</i>' : '') + '</div>';
        case 'bazi': return baziTableHtml(l.value);
        case 'hint': return '<div class="cmore">' + l.value + '</div>';
        default: return '';
      }
    }).join('') + tradLegend + schoolNote(chart));
  }

  // ---------------------------------------------------------- 顯示設定：字級、字型、深色模式、宮名、中宮
  const BASE_FONT = '"PingFang TC","Microsoft JhengHei",system-ui,-apple-system,sans-serif';
  function prefs() {
    try {
      const v = JSON.parse(store('ziwei.prefs') || '{}');
      return v && typeof v === 'object' && !Array.isArray(v) ? v : {};
    } catch (e) { return {}; }
  }
  function prefersDark(p) {
    if (p.theme === 'dark') return true;
    if (p.theme === 'light') return false;
    return !!(typeof window.matchMedia === 'function' && window.matchMedia('(prefers-color-scheme: dark)').matches);
  }
  function loadFontCss(f) {
    const id = 'font-' + f.key;
    if (!document.head || document.getElementById(id)) return;
    const l = document.createElement('link');
    l.id = id; l.rel = 'stylesheet'; l.href = PR.fontCssUrl(f);
    document.head.appendChild(l);
  }
  function applyPrefs() {
    if (!PR) return;
    const p = prefs();
    PR.applyNaming(p);
    PR.applyDisplayNames(p);
    const root = document.documentElement;
    if (root && root.style && root.style.setProperty) {
      const sc = PR.scaleOf(p.textScale);
      root.style.setProperty('--fs', String(sc));
      root.style.setProperty('--fs-user', String(sc));
      const f = PR.fontByKey(p.fontKey);
      root.style.setProperty('--font', f.family ? '"' + f.family + '",' + BASE_FONT : BASE_FONT);
      if (f.family) loadFontCss(f);

      // 盤面主題、四化配色與星曜顏色（每個主題淺深各一組）
      const vars = themeVars(p, prefersDark(p));
      Object.keys(vars).forEach((k) => root.style.setProperty(k, vars[k]));
      const scColors = starColorsFor(p, prefersDark(p));
      root.style.setProperty('--star-major', scColors.major);
      root.style.setProperty('--star-auspicious', scColors.auspicious);
      root.style.setProperty('--star-inauspicious', scColors.inauspicious);
      root.style.setProperty('--star-aux', scColors.auxiliary);
      // 盤面字級分項（主星、輔星、宮名、運限、十二神）
      const bf = state.projector ? PR.projectorFont(PR.boardFontOf(p)) : PR.boardFontOf(p);
      Object.keys(bf).forEach((k) => root.style.setProperty('--bf-' + k, String(bf[k])));
    }
    const dark = prefersDark(p);
    if (root && root.classList && root.classList.toggle) {
      root.classList.toggle('dark', dark);
    }
    const gridEl = $('grid');
    if (gridEl && gridEl.classList) {
      const bStyle = PR.borderStyleOf(p);
      gridEl.classList.remove('border-classic', 'border-rounded', 'border-traditional', 'border-minimal');
      gridEl.classList.add('border-' + bStyle);
    }
    const meta = document.querySelector && document.querySelector('meta[name="theme-color"]');
    const pageC = (BT.THEME_COLORS[boardThemeOf(p)] || {})[dark ? 'dark' : 'light'];
    if (meta) meta.setAttribute('content', pageC ? pageC.page : (dark ? '#141418' : '#faf8f4'));
  }
  function setPrefs(patch) {
    store('ziwei.prefs', JSON.stringify({ ...prefs(), ...patch }));
    applyPrefs();
    renderCalBanner();
    if (state.chart) draw();
  }

  function displayNamesHtml() {
    return '<h3>星曜與亮度名稱 <button type="button" class="mini" data-act="dsNamesReset">恢復預設</button></h3><p class="meta">只改顯示，不改計算與教材；空白恢復預設，最多 8 字。修改後離開欄位儲存並預覽。</p>' + Object.entries(PR.DISPLAY_NAME_GROUPS).map(([g, ns]) => '<details><summary>' + PR.DISPLAY_NAME_LABELS[g] + '</summary>' + ns.map((n) => '<label style="display:block;margin:6px">' + n + ' <input maxlength="8" data-name-key="' + g + ':' + n + '" value="' + escHtml((prefs().displayNames || {})[g + ':' + n] || '') + '" placeholder="' + n + '"> 預覽：' + escHtml(PR.displayName(g, n)) + '</label>').join('') + '</details>').join('');
  }

  function borderSettingsHtml() {
    const p = prefs();
    const cur = PR.borderStyleOf(p);
    const chip = (v, label) => '<button type="button" class="pchip' + (v === cur ? ' on' : '') + '" data-act="dsBorder" data-v="' + v + '">' + label + '</button>';
    return '<h3>宮位邊框風格</h3><div class="dsrow">' +
      Object.entries(PR.BOARD_BORDER_STYLES).map(([k, label]) => chip(k, label)).join('') +
      '</div><p class="meta">切換現代圓角卡片、古典雙線、簡約或經典實線邊框。</p>';
  }

  function starColorsSettingsHtml() {
    const p = prefs();
    const sc = PR.starColorsOf(p);
    const curPreset = p.starPreset || 'classic';
    const chip = (k, name) => '<button type="button" class="pchip' + (k === curPreset ? ' on' : '') + '" data-act="dsStarPreset" data-v="' + k + '">' + name + '</button>';
    return '<h3>星曜配色盤 <button type="button" class="mini" data-act="dsStarReset">恢復預設</button></h3>' +
      '<div class="dsrow">' + Object.entries(PR.STAR_COLOR_PRESETS).map(([k, pr]) => chip(k, pr.name)).join('') + '</div>' +
      '<div class="synform" style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:6px;">' +
      Object.entries(PR.STAR_CATEGORIES).map(([cat, label]) =>
        '<label style="display:flex;align-items:center;justify-content:space-between;padding:4px 6px;background:var(--card-bg,#fff);border:1px solid var(--line);border-radius:6px;font-size:12px;">' +
        '<span>' + label + '</span>' +
        '<input type="color" data-star-cat="' + cat + '" value="' + sc[cat] + '" style="width:36px;height:24px;padding:0;border:0;cursor:pointer;">' +
        '</label>'
      ).join('') +
      '</div>' +
      '<p class="meta">可快速套用主題預設或點選色盤自由調整 14 主星、六吉、六煞與神煞雜曜色彩。</p>';
  }

  function selfHuaSettingsHtml() {
    const p = prefs();
    const cur = PR.selfHuaBadgeStyleOf(p);
    const chip = (v, label) => '<button type="button" class="pchip' + (v === cur ? ' on' : '') + '" data-act="dsSelfHua" data-v="' + v + '">' + label + '</button>';
    return '<h3>自化微徽章風格</h3><div class="dsrow">' +
      Object.entries(PR.SELF_HUA_BADGE_STYLES).map(([k, label]) => chip(k, label)).join('') +
      '</div><p class="meta">向心與離心自化微徽章標記（經典符號、微光環、動態箭頭、精緻徽章）。</p>';
  }

  /** 配色預覽：四宮（選取、三方、夾宮、暗合）與四化、運限標籤，用指定明暗畫 */
  function appearancePreview(p, dark) {
    const v = themeVars(p, dark), sc = starColorsFor(p, dark);
    if (!v['--b-tile']) return '';
    const badge = (t, bg) => '<i style="background:' + bg + ';color:' + v['--on-badge'] + '">' + t + '</i>';
    const cell = (name, bg, ring, star, mk, layer, a1, a2) => '<div class="c" style="background:' + bg + ';box-shadow:inset 0 0 0 ' + (ring ? '2px ' + ring : '0.6px ' + v['--b-border']) + '">' +
      '<span class="n" style="color:' + v['--b-palaceName'] + '">' + name + '</span>' +
      '<span style="text-align:right"><b style="color:' + sc.auspicious + '">' + a1 + '</b> <b style="color:' + sc.inauspicious + '">' + a2 + '</b></span>' +
      '<span class="s" style="color:' + sc.major + '">' + star + badge(mk, v['--l-' + LAYER_VAR[layer]]) + '</span>' +
      '<span style="display:flex;justify-content:space-between"><span style="color:' + v['--lb-a'] + '">流年 財</span><span style="color:' + v['--b-ganZhi'] + '">甲子</span></span></div>';
    return '<div class="pv" data-pv="' + (dark ? 'dark' : 'light') + '" style="background:' + v['--b-board'] + '"><div class="g">' +
      cell('命宮', v['--b-selfBg'], v['--b-selfRing'], '紫微', '祿', '本命', '文昌', '擎羊') +
      cell('財帛', v['--b-szzBg'], '', '武曲', '忌', '流年', '左輔', '地劫') +
      cell('兄弟', v['--b-flankBg'], '', '天機', '權', '大限', '天魁', '火星') +
      cell('交友', v['--b-tile'], v['--b-anheRing'], '太陽', '科', '本命', '天鉞', '鈴星') + '</div>' +
      '<div style="text-align:center">' + ['祿', '權', '科', '忌'].map((m) => badge('自化' + m, v['--h-' + { '祿': 'lu', '權': 'quan', '科': 'ke', '忌': 'ji' }[m]])).join('') +
      ['本命', '大限', '流年'].map((l) => badge(l, v['--l-' + LAYER_VAR[l]])).join('') +
      '<div style="font-size:9px;color:' + v['--b-muted'] + '">' + (dark ? '深色' : '淺色') + '</div></div></div>';
  }

  /** 配色與深淺色（同 App appearance_ui.dart）：明暗、盤面主題、四化與運限顏色、星曜顏色 */
  function openAppearance() {
    const p = prefs();
    const dark = prefersDark(p);
    const cur = boardThemeOf(p);
    const huaKey = BT.HUA_NAMES[p.huaScheme] ? p.huaScheme : 'theme';
    const starKey = PR.STAR_COLOR_PRESETS[p.starPreset] ? p.starPreset : (p.starColors && !p.starPreset ? 'custom' : 'theme');
    const chip = (act, v, label, on) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + v + '">' + label + '</button>';
    const dots = (k) => ['祿', '權', '科', '忌'].map((m) => '<span class="apdot" style="background:' +
      ((BT.HUA_COLORS[k === 'theme' ? BT.THEME_HUA[cur] : k] || {})[dark ? 'dark' : 'light'] || {})['hua.' + m] + '"></span>').join('');
    const card = (k) => {
      const c = BT.THEME_COLORS[k][dark ? 'dark' : 'light'];
      const t = (bg, txt, fg, ring) => '<b style="background:' + bg + ';color:' + fg + ';box-shadow:inset 0 0 0 ' + (ring ? '1.6px ' + ring : '0.6px ' + c.border) + '">' + txt + '</b>';
      return '<button type="button" class="apcard' + (k === cur ? ' on' : '') + '" data-act="apTheme" data-v="' + k + '" style="background:' + c.board + '">' +
        '<span class="t">' + t(c.selfBg, '紫微', c.main, c.selfRing) + t(c.tile, '文昌', c.good) + t(c.flankBg, '擎羊', c.bad) + '</span>' +
        '<small style="color:' + c.text + '">' + BOARD_THEMES[k] + '</small></button>';
    };
    const html = '<div data-nodk><h2>配色與深淺色</h2>' +
      '<div class="appv">' + appearancePreview(p, false) + appearancePreview(p, true) + '</div>' +
      '<p class="meta">左淺色、右深色；每個主題都有兩套，手機切深色模式時自動換。</p>' +
      '<h3>明暗</h3><div class="dsrow">' + [['system', '跟隨系統'], ['light', '淺色'], ['dark', '深色']]
        .map(([v, l]) => chip('apMode', v, l, (p.theme || 'system') === v)).join('') + '</div>' +
      '<h3>盤面主題</h3><div class="apcards">' + Object.keys(BOARD_THEMES).map(card).join('') + '</div>' +
      '<p class="meta">' + (THEME_NOTES[cur] || '') + '</p>' +
      '<h3>四化與運限顏色</h3><div class="dsrow">' +
        chip('apHua', 'theme', '跟隨主題（' + (BT.HUA_NAMES[BT.THEME_HUA[cur]] || '') + '）' + dots('theme'), huaKey === 'theme') +
        Object.keys(BT.HUA_NAMES).map((k) => chip('apHua', k, BT.HUA_NAMES[k] + dots(k), huaKey === k)).join('') + '</div>' +
      '<p class="meta">色弱友善：祿權科忌與本命／大限／流年改用藍、橘、紫等不靠紅綠分辨的顏色；徽章上的字照樣標示。</p>' +
      '<h3>星曜顏色</h3><div class="dsrow">' + chip('apStar', 'theme', '跟隨主題', starKey === 'theme') +
        Object.entries(PR.STAR_COLOR_PRESETS).map(([k, pr]) => chip('apStar', k, pr.name, starKey === k)).join('') +
        (starKey === 'custom' ? chip('apStar', 'custom', '自訂', true) : '') + '</div>' +
      '<div class="synform" style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:6px;">' +
      Object.entries(PR.STAR_CATEGORIES).map(([cat, label]) =>
        '<label style="display:flex;align-items:center;justify-content:space-between;padding:4px 6px;border:1px solid var(--line);border-radius:6px;font-size:12px;">' +
        '<span>' + label + '</span><input type="color" data-ap-star="' + cat + '" value="' + starColorsFor(p, false)[cat] + '" style="width:36px;height:24px;padding:0;border:0;cursor:pointer;"></label>').join('') +
      '</div><p class="meta">配色盤與自訂色只用在淺色模式；深色時一律用主題的深色星曜色，免得深色字落在深底上。</p></div>';
    const top = $('sheetBody') ? $('sheetBody').scrollTop : 0;
    showSheet(html);
    if ($('sheetBody')) $('sheetBody').scrollTop = top;
    document.querySelectorAll('[data-ap-star]').forEach((el) => el.addEventListener('change', () => {
      const sc = starColorsFor(prefs(), false);
      sc[el.dataset.apStar] = el.value;
      setPrefs({ starColors: sc, starPreset: null });
      openAppearance();
    }));
    state.sheetAct = (d) => {
      switch (d.act) {
        case 'apMode': setPrefs({ theme: d.v }); break;
        case 'apTheme': setPrefs({ boardTheme: d.v }); break;
        case 'apHua': setPrefs({ huaScheme: d.v === 'theme' ? null : d.v }); break;
        case 'apStar':
          if (d.v === 'custom') return;
          setPrefs(d.v === 'theme' ? { starPreset: null, starColors: null } : { starPreset: d.v, starColors: { ...PR.STAR_COLOR_PRESETS[d.v] } });
          break;
        default: return;
      }
      openAppearance();
    };
  }

  function openDisplay() {
    const p = prefs();
    const layout = PR.centerLayoutOf(p.centerLayout);
    const sc = PR.scaleOf(p.textScale);
    const chip = (act, v, label, on) => '<button type="button" class="pchip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + v + '">' + label + '</button>';
    const fontBtn = (f) => '<button type="button" class="cand' + ((p.fontKey || 'system') === f.key ? ' cur' : '') +
      '" data-act="dsFont" data-v="' + f.key + '"' + (f.family ? ' style="font-family:&quot;' + f.family + '&quot;,inherit"' : '') + '><b>' + f.label +
      '</b>　紫微斗數 命宮 化祿<br><small>' + f.note + '</small></button>';
    const item = (it, k) => '<div class="dsitem"><label><input type="checkbox" data-act="dsToggle" data-k="' + k + '"' + (it.on ? ' checked' : '') +
      '> ' + PR.CENTER_ITEMS[it.id] + '</label><span><button type="button" class="mini" data-act="dsUp" data-k="' + k + '"' + (k === 0 ? ' disabled' : '') +
      '>▲</button><button type="button" class="mini" data-act="dsDown" data-k="' + k + '"' + (k === layout.length - 1 ? ' disabled' : '') + '>▼</button></span></div>';
    // 分頁：文字與字型／盤面字級／顯示項目／自化與箭頭／中宮／安星規則（同 App 顯示設定）
    const DS_TABS = [['text', '文字與字型'], ['font', '盤面字級'], ['items', '顯示項目'], ['hua', '自化與箭頭'], ['center', '中宮'], ['rules', '安星規則']];
    const tab = DS_TABS.some(([k]) => k === state.dsTab) ? state.dsTab : 'text';
    const toggle = (act, k, on, label, note) => '<label class="dstoggle"><input type="checkbox" data-act="' + act + '" data-k="' + k + '"' + (on ? ' checked' : '') + '> ' +
      label + (note ? '<br><small class="meta">' + note + '</small>' : '') + '</label>';
    const bf = PR.boardFontOf(p), hidden = PR.hiddenStarGroupsOf(p), dens = densityOf(p);
    const sections = {
      font: () => '<h3>盤面字級 <button type="button" class="mini" data-act="bfReset">全部恢復標準</button></h3>' +
        '<p class="meta">命盤各部分分開調整大小，會再乘上全站字級。</p>' +
        Object.keys(PR.BOARD_FONT_PARTS).map((k) => '<div class="dsrow"><span class="dslabel">' + PR.BOARD_FONT_PARTS[k] + '</span>' +
          PR.BOARD_FONT_STEPS.map(([l, v]) => '<button type="button" class="pchip' + (Math.abs(bf[k] - v) < 0.001 ? ' on' : '') +
            '" data-act="bfSet" data-k="' + k + '" data-v="' + v + '">' + l + '</button>').join('') + '</div>').join(''),
      items: () => '<h3>盤面版型</h3><div class="dsrow">' + Object.keys(PR.BOARD_LAYOUTS).map((k) => chip('dsLayout', k, PR.BOARD_LAYOUTS[k], PR.boardLayoutOf(p) === k)).join('') + '</div>' +
        '<p class="meta">' + PR.BOARD_LAYOUT_DESC[PR.boardLayoutOf(p)] + '</p>' +
        '<h3>盤面精簡度</h3><div class="dsrow">' + Object.keys(BOARD_DENSITIES).map((k) => chip('dsDensity', k, BOARD_DENSITIES[k], dens === k)).join('') + '</div>' +
        '<p class="meta">' + BOARD_DENSITY_DESC[dens] + '</p>' +
        toggle('dsFlag', 'showPalaceAges', !!p.showPalaceAges, '每宮列出流年、小限歲數', '1–72 虛歲；完整盤預設開啟') +
        toggle('dsFlag', 'showDirections', !!p.showDirections, '盤外圍標示方位', '上南下北、左東右西；完整盤預設開啟') +
        toggle('dsFlag', 'showShensha', state.showShensha !== false, '顯示神煞雜曜') +
        toggle('dsFlag', 'showTwelveGods', !!state.showGods, '顯示十二神（長生、博士、歲前、將前）') +
        toggle('dsFlag', 'showExtendedStars', !!p.showExtendedStars, '顯示延伸古法小星') +
        '<h3>雜曜分組</h3>' + Object.keys(PR.STAR_GROUP_LABELS).map((k) =>
          toggle('sgToggle', k, !hidden.has(k), '顯示' + PR.STAR_GROUP_LABELS[k], PR.STAR_GROUP_NOTES[k])).join('') +
        borderSettingsHtml() + '<p class="meta">星曜、四化與盤面顏色在「配色與深淺色」。</p>',
      hua: () => '<h3>自化顯示</h3><div class="dsrow">' + Object.keys(PR.SELF_HUA_DISPLAYS).map((k) =>
        chip('shDisplay', k, PR.SELF_HUA_DISPLAYS[k], PR.selfHuaDisplayOf(p) === k)).join('') + '</div>' +
        '<p class="meta">徽章：點宮位後在星曜旁標向心／離心；箭頭：宮格邊緣常駐彩色小箭頭，往外為離心（本宮干化本宮星）、往內為向心（對宮干化入）。</p>' +
        selfHuaSettingsHtml() + arrowSettingsHtml(),
      center: () => '<h3>中宮顯示 <button type="button" class="mini" data-act="dsCenterReset">恢復預設</button></h3>' +
        '<p class="meta">勾選要顯示的項目，▲▼ 調整順序。項目多時中宮字會變小。</p>' +
        layout.map(item).join('') +
        '<h3>自訂文字（全部命盤共用）</h3><div class="synform"><textarea id="dsText" rows="2" maxlength="200" style="flex:1;padding:6px;" placeholder="例如：大耕紫微工作室　{今天}">' +
        escHtml(p.centerText || '') + '</textarea></div>' +
        '<div class="dsrow">' + Object.keys(PR.PLACEHOLDERS).map((k) => '<button type="button" class="pchip" data-act="dsCode" data-v="' + k + '" title="' +
          PR.PLACEHOLDERS[k] + '">{' + k + '}</button>').join('') + '</div>' +
        '<p class="meta">每張盤各自的文字：點中宮 →「命盤資料」裡編輯（命盤要先儲存）。「自訂文字」項目要勾選才會顯示。</p>',
      rules: () => '<h3>安星規則</h3><p class="meta">四化版本、換年分界、晚子時、閏月、火鈴、天馬、小限順逆、雜曜安星、亮度流派與天地人盤，都在「門派設定」調整；改了會立即重排。</p>' +
        '<button type="button" class="btn secondary" data-act="dsOpenSchool">開啟門派設定</button>',
    };
    const html = '<h2>顯示設定</h2><div class="dsrow dstabs">' + DS_TABS.map(([k, l]) => chip('dsTab', k, l, tab === k)).join('') + '</div>' +
      (sections[tab] ? sections[tab]() :
      '<h3>字級</h3><div class="dsrow">' + PR.TEXT_SCALES.map(([l, v]) => chip('dsScale', v, l, v === sc)).join('') + '</div>' +
      '<p class="meta">全站文字一起放大縮小；命盤宮格最多放大到 1.15 倍，免得塞不下。</p>' +
      '<h3>深色模式</h3><div class="dsrow">' + [['system', '跟隨系統'], ['light', '淺色'], ['dark', '深色']]
        .map(([v, l]) => chip('dsTheme', v, l, (p.theme || 'system') === v)).join('') + '</div>' +
      '<p class="meta">盤面主題、四化顏色與星曜顏色在「配色與深淺色」，可預覽淺色與深色。 <button type="button" class="mini" data-act="dsOpenAppearance">開啟配色</button></p>' +
      '<h3>字型</h3>' + PR.FONTS.map(fontBtn).join('') +
      '<p class="meta">系統預設以外的字型，第一次使用時從 Google Fonts 下載，之後由瀏覽器快取。皆為 SIL Open Font License。</p>' +
      '<h3>宮名</h3><div class="dsrow">' + PR.FRIEND_OPTIONS.map((o) => chip('dsFriend', o, o + '宮', PR.naming.friend === o)).join('') +
      '　' + PR.CAREER_OPTIONS.map((o) => chip('dsCareer', o, o + '宮', PR.naming.career === o)).join('') + '</div>' +
      '<p class="meta">只換顯示名稱，排盤與教材查詢不受影響；教材逐字稿保留原文。</p>' +
      displayNamesHtml());
    const top = $('sheetBody').scrollTop;
    showSheet(html);
    $('sheetBody').scrollTop = top;
    document.querySelectorAll('[data-name-key]').forEach((el) => el.addEventListener('change', () => {
      const values = PR.normalizeDisplayNames({ ...(prefs().displayNames || {}), [el.dataset.nameKey]: el.value });
      setPrefs({ displayNames: values });
      openDisplay();
    }));
    document.querySelectorAll('[data-star-cat]').forEach((el) => el.addEventListener('change', () => {
      const cat = el.dataset.starCat;
      const curSc = PR.starColorsOf(prefs());
      curSc[cat] = el.value;
      setPrefs({ starColors: curSc, starPreset: null });
      openDisplay();
    }));
    if (tab === 'center' && $('dsText')) $('dsText').addEventListener('input', () => setPrefs({ centerText: $('dsText').value }));
    state.sheetAct = (d) => {
      const lay = PR.centerLayoutOf(prefs().centerLayout);
      const k = +d.k;
      switch (d.act) {
        case 'dsTab': state.dsTab = d.v; break;
        case 'dsOpenSchool': closeSheet(); openSchool(); return;
        case 'dsOpenAppearance': openAppearance(); return;
        case 'bfSet': setPrefs({ boardFont: { ...PR.boardFontOf(prefs()), [d.k]: +d.v } }); break;
        case 'bfReset': setPrefs({ boardFont: {} }); break;
        case 'dsDensity': applyBoardPatch(PR.densityPreset(d.v)); break;
        case 'dsFlag': {
          const on = d.k === 'showShensha' ? state.showShensha === false : d.k === 'showTwelveGods' ? !state.showGods : !prefs()[d.k];
          applyBoardPatch({ [d.k]: on });
          break;
        }
        case 'sgToggle': {
          const h = PR.hiddenStarGroupsOf(prefs());
          if (h.has(d.k)) h.delete(d.k); else h.add(d.k);
          setPrefs({ hiddenStarGroups: [...h].sort() });
          break;
        }
        case 'shDisplay': setPrefs({ selfHuaDisplay: d.v }); break;
        case 'dsNamesReset': setPrefs({ displayNames: {} }); break;
        case 'dsSelfHua': setPrefs({ selfHuaBadgeStyle: d.v }); break;
        case 'dsBorder': setPrefs({ boardBorderStyle: d.v }); break;
        case 'dsStarPreset': setPrefs({ starPreset: d.v, starColors: { ...PR.STAR_COLOR_PRESETS[d.v] } }); break;
        case 'dsStarReset': setPrefs({ starPreset: 'classic', starColors: { ...PR.DEFAULT_STAR_COLORS } }); break;
        case 'dsScale': setPrefs({ textScale: +d.v }); break;
        case 'dsLayout': setPrefs({ boardLayout: d.v }); break;
        case 'dsTheme': setPrefs({ theme: d.v }); break;
        case 'dsFont': setPrefs({ fontKey: d.v }); break;
        case 'dsFriend': setPrefs({ palaceFriend: d.v }); break;
        case 'dsCareer': setPrefs({ palaceCareer: d.v }); break;
        case 'dsToggle': lay[k] = { id: lay[k].id, on: !lay[k].on }; setPrefs({ centerLayout: lay }); break;
        case 'dsUp': if (k > 0) { [lay[k - 1], lay[k]] = [lay[k], lay[k - 1]]; setPrefs({ centerLayout: lay }); } break;
        case 'dsDown': if (k < lay.length - 1) { [lay[k + 1], lay[k]] = [lay[k], lay[k + 1]]; setPrefs({ centerLayout: lay }); } break;
        case 'dsCenterReset': setPrefs({ centerLayout: null }); break;
        case 'arReset': setPrefs({ arrowStyle: null }); break;
        case 'arPreset': setPrefs({ arrowStyle: PR.withPreset(arrowStyle(), d.v) }); break;
        case 'arWidth': setPrefs({ arrowStyle: { ...arrowStyle(), width: +d.v } }); break;
        case 'arHead': setPrefs({ arrowStyle: { ...arrowStyle(), head: d.v } }); break;
        case 'arCurved': setPrefs({ arrowStyle: { ...arrowStyle(), curved: d.v === '1' } }); break;
        case 'arHalo': setPrefs({ arrowStyle: { ...arrowStyle(), halo: d.v === '1' } }); break;
        case 'arColor': { const st = arrowStyle(); setPrefs({ arrowStyle: { ...st, colors: { ...st.colors, [d.h]: +d.v } } }); break; }

        case 'dsCode': {
          const t = $('dsText'), code = '{' + d.v + '}';
          const a = typeof t.selectionStart === 'number' ? t.selectionStart : t.value.length;
          const b = typeof t.selectionEnd === 'number' ? t.selectionEnd : t.value.length;
          t.value = t.value.slice(0, a) + code + t.value.slice(b);
          setPrefs({ centerText: t.value });
          return;
        }
        default: return;
      }
      openDisplay();
    };
  }

  // 功能選單定義（五組、分段、口語別名、找功能比對）在 tool_menu.js（同 App layout_ui.dart／tool_menu.dart）
  const { TOOL_GROUPS, toolMatches } = window.ZiweiToolMenu || require('./tool_menu.js');

  // ---------------------------------------------------------- 本機使用統計（U2，與 App usage_stats.dart 同規則；存在 ziwei.prefs，隨備份與 App 互通）
  const USAGE = () => window.ZiweiUsageStats;
  const toolById = (id) => { for (const [g, , items] of TOOL_GROUPS) for (const it of items) if (it[0] === id) return [g, it]; return null; };
  function noteToolUse(id) {
    const U = USAGE(), hit = toolById(id);
    if (!U || !hit || prefs().usageStatsOff === true) return;
    try { setPrefs({ usageStats: U.record(prefs().usageStats, hit[1][1], new Date()) }); } catch (_) { /* 存不了就不記 */ }
  }
  function openUsageStats() {
    const U = USAGE();
    if (!U) return;
    const p = prefs(), off = p.usageStatsOff === true, list = U.ranked(p.usageStats);
    const total = list.reduce((a, [, v]) => a + v.n, 0);
    showSheet('<h2>使用統計</h2><p class="meta">只記在這台裝置（隨完整備份一起備份），不會上傳。用來在「找功能」上方列出常用功能，也讓你看看自己最常用什麼。</p>' +
      '<label class="dsrow"><input type="checkbox" id="usageOn"' + (off ? '' : ' checked') + '> 記錄功能使用次數</label>' +
      '<p class="meta">' + (list.length ? '共 ' + list.length + ' 個功能、' + total + ' 次' : '還沒有紀錄') + '</p>' +
      list.map(([k, v]) => '<div class="item"><span class="k">' + escHtml(k) + ' <b>' + v.n + ' 次</b></span><span class="v"><small>最近 ' +
        escHtml(v.last) + '・第一次 ' + escHtml(v.first) + '</small></span></div>').join('') +
      (list.length ? '<button type="button" class="mini" id="usageClear">清除統計</button>' : ''));
    $('usageOn').onchange = () => { setPrefs({ usageStatsOff: !$('usageOn').checked }); openUsageStats(); };
    if ($('usageClear')) $('usageClear').onclick = () => { setPrefs({ usageStats: {} }); openUsageStats(); };
  }

  /** 學習路徑（U5）：三級共 18 步，每步可打勾、開啟對應功能（與 App learning_path.dart 同一份 JSON） */
  const toolByLabel = (label) => { for (const [g, , items] of TOOL_GROUPS) for (const it of items) if (it[1] === label) return [g, it]; return null; };
  function openLearningPath() {
    const LP = window.ZiweiLearningPath;
    if (!LP) return;
    showSheet('<h2>學習路徑</h2><p class="meta">載入中…</p>');
    LP.load().then((lp) => {
      const raw = prefs().learningPath, p = lp.progress(raw), next = lp.next(raw), done = Object.keys(p).length;
      const toolBtn = (s) => {
        if (!s.tool) return '';
        const hit = toolByLabel(s.tool);
        if (!hit) return '';
        return '<button type="button" class="mini" data-lptool="' + hit[1][0] + '">開啟「' + escHtml(s.tool) + '」</button>';
      };
      showSheet('<h2>學習路徑</h2><p class="meta">' + escHtml(lp.note) + '</p>' +
        '<progress max="' + lp.steps.length + '" value="' + done + '" style="width:100%" aria-label="總進度 ' + done + ' / ' + lp.steps.length + ' 步"></progress>' +
        '<p><b>' + (next ? '已完成 ' + done + ' / ' + lp.steps.length + ' 步・下一步：' + escHtml(next.title) : '全部完成，恭喜！') + '</b></p>' +
        lp.levels.map((l) => '<h3>' + escHtml(l.title) + '（' + l.steps.filter((s) => s.id in p).length + '/' + l.steps.length + '）</h3><p class="meta">' + escHtml(l.goal) + '</p>' +
          l.steps.map((s) => '<div class="rec" style="display:block"><label><input type="checkbox" data-lpstep="' + s.id + '"' + (s.id in p ? ' checked' : '') + '> <b>' +
            escHtml(s.title) + '</b></label>' + (s.id in p ? ' <small class="meta">完成於 ' + escHtml(p[s.id]) + '</small>' : '') +
            '<div>' + escHtml(s.learn) + '</div><small class="meta">做到：' + escHtml(s.done) + '</small><div>' + toolBtn(s) + '</div></div>').join('')).join(''));
      document.querySelectorAll('[data-lpstep]').forEach((c) => {
        c.onchange = () => { setPrefs({ learningPath: lp.toggle(prefs().learningPath, c.dataset.lpstep, new Date()) }); openLearningPath(); };
      });
      document.querySelectorAll('[data-lptool]').forEach((b) => {
        b.onclick = () => { closeSheet(); noteToolUse(b.dataset.lptool); runTool(b.dataset.lptool); };
      });
    }).catch((e) => showSheet('<h2>學習路徑</h2><p class="meta">載入失敗：' + escHtml(e.message || e) + '</p>'));
  }

  function runTool(id) {
    if (id === 'dialBtn') { openDial(); return; }
    if (id === 'sharedBtn') { if (CTY() && state.chart) openSharedType(CTY().of(state.chart)); return; }
    if (id === 'dualBtn') { openDual(); return; }
    if (id === 'crossFlyBtn') { openCrossFly(); return; }
    if (id === 'peopleBtn') { openPeopleBoard(); return; }
    if (id === 'researchTimelineBtn') { research().timeline(); return; }
    if (id === 'integratedReportBtn') { research().report(); return; }
    if (id === 'studyCardsBtn') { research().study(); return; }
    if (id === 'quizBtn') { openQuiz(); return; }
    if (id === 'practiceBtn') { state.pr = null; openPractice(); return; }
    if (id === 'studyMarksBtn') { openStudyMarks(); return; }
    if (id === 'chartDataToolsBtn') { research().dataTools(); return; }
    if (id === 'exportEncryptedBtn') { openEncryptedBackupSheet(); return; }
    if(id==='recoveryBtn') {organizer().recovery();return;}
    if(id==='unifiedSearchBtn') {organizer().search();return;}
    if(id==='followupsBtn') {organizer().followups();return;}
    if (id === 'backupStatusBtn') { personal().backup(); return; }
    if (id === 'batchLibraryBtn') { personal().batch(); return; }
    if (id === 'snapshotsBtn') { personal().snapshots(); return; }
    if (id === 'boundaryBtn') { personal().boundary(); return; }
    if (id === 'schoolCompareBtn') { personal().school(); return; }
    if (id === 'starSystemBtn') { openStarSystemModal(); return; }
    if (id === 'collisionRadarBtn') { openCollisionRadarModal(); return; }
    if (id === 'timeStackBtn') { openTimeStack(null, null, null); return; }
    if (id === 'taijiBtn') { openTaijiModal(); return; }
    if (id === 'flow') { openFlow(); return; }
    if (id === 'displayBtn') { openDisplay(); return; }
    if (id === 'appearanceBtn') { openAppearance(); return; }
    if (id === 'companionBtn') { if (window.ZiweiCompanion) window.ZiweiCompanion.openSwitchModal(); return; }
    if (id === 'companionTourBtn') { if (window.ZiweiCompanion) window.ZiweiCompanion.startOnboardingTour({ force: true }); return; }
    if (id === 'encyclopediaBtn') { openEncyclopediaModal(); return; }
    if (id === 'teacherCompareBtn') { openTeacherCompareModal(); return; }
    if (id === 'usageStatsBtn') { openUsageStats(); return; }
    if (id === 'learningPathBtn') { openLearningPath(); return; }
    if (id === 'flyTableBtn') { openFlyTable(); return; }
    if (id === 'patternOverviewBtn') { openPatternOverview(); return; }
    if (id === 'kbSearchBtn') { openKbSearch(); return; }
    if (id === 'aiBtn') { openAi(); return; }
    if (id === 'copyChartTextBtn') { copyChartText(); return; }
    if (id === 'unknownHourBtn') { openUnknownHour(); return; }
    if (id === 'turnBtn') { openRelativePalace(); return; }
    if (id === 'flyBtn') { if (!state.chart) return; state.flySource = state.chart.mingIndex; state.flyHidden = false; drawFlying(); return; }
    if (id === 'customPatternsBtn') { openCustomPatterns(); return; }
    if (id === 'yingqiBtn') { openYingqiModal(); return; }
    if (id === 'similarBtn') { openSimilarModal(); return; }
    if (id === 'natalBtn') { openNatalMenu(); return; }
    if (id === 'groupSynBtn') { openGroupSynastryModal(); return; }
    if (id === 'pairTimelineBtn') { openPairTimeline(); return; }
    if (id === 'eventLogBtn') { state.eventOwnerOverride = null; state.eventSnapshotOverride = null; state.eventChartOverride = null; openEventLogModal(); return; }
    if (id === 'reportExportBtn') { openExportReportModal(); return; }
    if (id === 'voiceBirthBtn') { if (window.VoiceBirth) window.VoiceBirth.openVoiceBirthModal(); return; }
    if (id === 'chartOcrBtn') { openChartOcr(); return; }
    if (id === 'dailyBtn') { openDaily(); return; }
    if (id === 'linkBtn') { openLink(); return; }
    const b = $(id);
    if (b && b.onclick) b.onclick();
  }

  /** 整張盤（含目前疊上的運限）轉成結構化文字，複製後貼到外部 AI */
  function currentChartText(footer) {
    const chart = state.chart, ov = state.ov;
    const periods = ov ? [ov.decade, ov.annual, ov.small, ...activeFlowPeriods(chart, ov)] : [];
    return window.ZiweiChartText.chartText(chart, { periods, year: ov ? ov.year : null, age: ov ? ov.age : null, footer: footer !== false });
  }

  function copyChartText() {
    if (!state.chart || !window.ZiweiChartText) return;
    const text = currentChartText();
    const msg = state.ov ? '已複製命盤文字（含' + state.ov.year + '年運限），可貼到 ChatGPT、Claude 等 AI' : '已複製命盤文字，可貼到 ChatGPT、Claude 等 AI';
    const done = () => { $('hint').textContent = msg; closeSheet(); };
    if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(text).then(done, () => { $('hint').textContent = '無法存取剪貼簿'; });
  }

  /** 時辰不詳：12 時辰都成立的部分、生年四化落宮與各宮主星的可能分布 */
  function openUnknownHour() {
    const U = window.ZiweiUnknownHour;
    const dateStr = $('date').value;
    if (!U || !dateStr) return;
    const [y, m, d] = dateStr.split('-').map(Number);
    const gender = $('gender').value;
    const u = U.unknownHour(y, m, d, gender, schoolOpts());
    const c0 = u.charts[0];
    const pnx = (n) => (window.ZiweiPrefs ? window.ZiweiPrefs.pn(n) : n);
    const lunar = c0.lunar.year + '年' + (c0.lunar.isLeap ? '閏' : '') + c0.lunar.month + '月' + c0.lunar.day + '日';
    const pillars = window.Bazi ? window.Bazi.pillarsText(window.Bazi.baziPillars(c0).slice(0, 3)) : '';
    const row = (k, v) => '<div class="uh-row"><b>' + escHtml(k) + '</b>　' + escHtml(v) + '</div>';
    let html = '<h2>時辰不詳</h2>' +
      '<p class="meta">' + escHtml(dateStr + '　' + gender) + '：把子時到亥時 12 張盤都排出來比較。宮位要靠時辰才能定，下面先列出不論哪個時辰都成立的部分，' +
      '再列各宮在 12 個時辰下可能的主星。想確定時辰請用「定盤」。</p>' +
      '<button type="button" class="pchip" id="uhRectify">去定盤（十二時辰逐一比對、以人生事件驗證）</button>' +
      '<button type="button" class="pchip" id="uhAskAi">問 AI（附 12 時辰比較，不假定時辰）</button>' +
      '<h3 class="tp">一、不論哪個時辰都一樣</h3>' +
      row('農曆', lunar + '，' + Z.GAN[c0.yearGan] + Z.ZHI[c0.yearZhi] + '年') +
      (pillars ? row('八字', pillars + '（年月日三柱；時柱未知）') : '') +
      row('生年四化', u.sihua.map(([h, s]) => s + '化' + h).join('、')) +
      Object.keys(u.fixedStars).map((i) => row(Z.ZHI[i] + '宮', u.fixedStars[i].join('、'))).join('') +
      '<p class="meta">以上星曜不論哪個時辰都落在同一地支；落在哪個宮名，要看時辰決定的命宮。</p>' +
      '<h3 class="tp">二、生年四化落在哪一宮（12 個時辰中有幾個）</h3>' +
      u.sihua.map(([h, s, t]) => row(s + '化' + h, U.tallyText(t))).join('') +
      '<h3 class="tp">三、各宮主星的可能（12 個時辰中有幾個）</h3>' +
      u.palaces.map(([n, t]) => row(pnx(n), U.tallyText(t))).join('') +
      '<p class="meta">次數越多，表示越多時辰會得到這個組合；但每個時辰的機率相同，仍須以定盤確認。</p>';
    showSheet(html);
    const go = $('uhRectify');
    if (go) go.onclick = () => openRectify();
    const ask = $('uhAskAi');
    if (ask) ask.onclick = () => openAi('gemini', {
      title: 'AI 時辰不詳問答',
      note: '只附上 12 個時辰都成立的部分與各宮主星分布，不附任何單一時辰的命盤。',
      chartNote: '本次提問只附 12 時辰比較（不假定時辰）；盤面時間是暫填，所以預設不附教材條目（支援多輪追問）。',
      chartDoc: U.unknownHourText(u, gender),
      noRefs: true,
      quickPrompts: [
        '不論出生時辰，這張盤一定成立的個性與優勢是什麼？',
        '生年化忌在不同時辰會落在哪些宮？各代表要注意什麼？',
        '要確定我的出生時辰，應該先回想哪些人生事件？',
      ],
    });
  }

  // 功能清單：上方「找功能」可跨五組搜尋名稱、說明與口語別名；k 為 null 時直接進入搜尋
  function openGroup(k) {
    const grp = k == null ? null : TOOL_GROUPS[k];
    if (grp && grp[2].length === 1) { runTool(grp[2][0][0]); return; }
    state.toolQ = '';
    showSheet('<h2>' + (grp ? grp[0] : '找功能') + '</h2><div class="synform"><input id="toolQ" type="search" ' +
      'placeholder="找功能：例如 備份、轉宮、格局、時辰" aria-label="找功能"></div><div id="toolOut"></div>');
    $('toolQ').addEventListener('input', () => { state.toolQ = $('toolQ').value; renderToolList(k); });
    renderToolList(k);
  }

  function renderToolList(k) {
    const q = (state.toolQ || '').trim();
    const head = (t) => '<div class="tool-section-header" style="font-size:12px;font-weight:700;color:var(--accent,#c5a059);padding:10px 4px 4px;margin-top:6px;border-bottom:1px dashed var(--line);">' + t + '</div>';
    const btn = ([id, label, desc], where) => '<button type="button" class="tool" data-tool="' + id + '"><b>' + label + '</b><small>' +
      (where ? escHtml(where) + '・' : '') + desc + '</small></button>';
    let html = '';
    // 常用功能：沒在搜尋時列在最上方（本組已列出的不重複；與 App 相同）
    if (!q && USAGE() && prefs().usageStatsOff !== true) {
      const frequent = USAGE().top(prefs().usageStats, 8).map((l) => {
        for (const [g, , items] of TOOL_GROUPS) for (const it of items) if (it[1] === l) return [g, it];
        return null;
      }).filter((x) => x && (k == null || x[0] !== TOOL_GROUPS[k][0])).slice(0, 4);
      if (frequent.length) html += head('常用功能') + frequent.map(([g, it]) => btn(it, g)).join('');
    }
    if (q || k == null) {
      const hits = [];
      TOOL_GROUPS.forEach(([g, , items]) => items.forEach((it) => { if (toolMatches(q, it[1], it[2], g, it[3])) hits.push([g, it]); }));
      html += head(q ? '找到 ' + hits.length + ' 項' : '輸入關鍵字，跨五組找功能') +
        hits.map(([g, it]) => btn(it, g + (it[3] ? '・' + it[3] : ''))).join('') +
        (q && !hits.length ? '<p class="meta">沒有符合的功能，換個說法試試，例如「報告」「健康」「合盤」。</p>' : '');
    } else {
      let cur = null;
      for (const it of TOOL_GROUPS[k][2]) {
        if (it[3] && it[3] !== cur) { cur = it[3]; html += head(cur); }
        html += btn(it);
      }
      if (TOOL_GROUPS[k][0] === '我的') {
        html += '<p class="meta" style="text-align:center;margin:14px 0 4px">紫微斗數 v' + APP_VERSION + '（PWA 快取 ' + APP_SW_VERSION + '）</p>';
      }
    }
    $('toolOut').innerHTML = html;
  }

  function schoolNote(chart) {
    const s = chart.school || Z.DEFAULT_SCHOOL;
    const parts = [];
    if (s.geng !== Z.DEFAULT_GENG) parts.push('庚' + s.geng);
    if (s.wu && s.wu !== Z.DEFAULT_WU) parts.push('戊' + s.wu);
    if (s.ren && s.ren !== Z.DEFAULT_REN) parts.push('壬' + s.ren);
    if (s.gui && s.gui !== Z.DEFAULT_GUI) parts.push('癸' + s.gui);
    if (s.yearSwitch && s.yearSwitch !== '正月初一') parts.push(s.yearSwitch + '換年');
    if (s.lateZi !== '隔日') parts.push('晚子當日');
    if (s.leap !== '月中') parts.push('閏月' + s.leap);
    if (s.huoLing && s.huoLing !== '全書順行') parts.push('火鈴' + s.huoLing);
    if (s.kuiyue && s.kuiyue !== '通行午寅') parts.push('魁鉞' + s.kuiyue);
    if (s.tianma && s.tianma !== '年馬') parts.push(s.tianma);
    if (s.xiaoxian && s.xiaoxian !== '男順女逆') parts.push('小限' + s.xiaoxian);
    if (s.shenshaRule && s.shenshaRule !== '通行順數') parts.push('雜曜' + s.shenshaRule);
    if (s.flowStarLevel && s.flowStarLevel !== '精簡祿羊陀') parts.push(s.flowStarLevel);
    if (s.brightnessSchool && s.brightnessSchool !== '全書') parts.push(s.brightnessSchool + '亮度');
    if (s.chartMode && s.chartMode !== '天盤') parts.push('中州' + s.chartMode);
    if (s.childhood === '小限') parts.push('起運前小限');
    if (s.customSihua) parts.push('自訂四化（' + Object.keys(Z.parseCustomSihua(s.customSihua)).map((g) => Z.GAN[g]).join('') + '干）');
    if (chart.twinOrder >= 3) parts.push('第 ' + chart.twinOrder + ' 胎・原盤' + s.multipleBirthPalace + '立極（手動指定）');
    if (chart.twinOrder === 2) parts.push('雙胞胎次胎');
    return parts.length ? '<div class="crow"><b>門派</b>' + parts.join('、') + '</div>' : '';
  }

  // ---------------------------------------------------------- 自訂十干四化（門派 customSihua；同 App settings_part.dart _customSihuaItems）
  function customSihuaHtml() {
    const s = readSchoolStore();
    const custom = Z.parseCustomSihua(s.customSihua);
    return '<h3>自訂十干四化' + (Object.keys(custom).length ? ' <button type="button" class="mini" data-csclear="1">全部恢復</button>' : '') + '</h3>' +
      '<p class="meta">依自己採用的派別逐干改祿權科忌；自訂的干優先於上面的庚戊壬癸選項，會影響生年、宮干、運限四化與飛星。</p>' +
      [...Array(10).keys()].map((g) => {
        const q = Z.sihuaQuad(g, s);
        return '<div class="dsrow cs-row"><b>' + Z.GAN[g] + '</b>' + q.map((st, i) => '<select id="cs_' + g + '_' + i + '" data-csg="' + g + '" aria-label="' + Z.GAN[g] + '干化' + '祿權科忌'[i] + '">' +
          Z.SIHUA_STAR_CHOICES.map((c) => '<option value="' + c + '"' + (c === st ? ' selected' : '') + '>' + c + '祿權科忌'[i] + '</option>').join('') + '</select>').join('') +
          (custom[g] ? '<small>已自訂</small><button type="button" class="mini" data-csreset="' + g + '">恢復</button>' : '') + '</div>';
      }).join('') + '<p class="meta" id="csWarn"></p>';
  }
  /** 存一個干的自訂四化；quad 為 null 或與預設相同時移除自訂 */
  function setCustomSihua(g, quad) {
    const s = readSchoolStore();
    const map = { ...Z.parseCustomSihua(s.customSihua) };
    const dflt = Z.sihuaQuad(g, { ...s, customSihua: '' });
    if (!quad || quad.join(',') === dflt.join(',')) delete map[g]; else map[g] = quad;
    const raw = Object.keys(map).map((k) => Z.GAN[k] + ':' + map[k].join(',')).join(';');
    writeSchoolStore({ ...s, customSihua: Z.normalizeCustomSihua(raw) });
    submit();
    if ($('schCustomSihua')) { $('schCustomSihua').innerHTML = customSihuaHtml(); bindCustomSihua(); }
  }
  function bindCustomSihua() {
    const box = $('schCustomSihua');
    if (!box) return;
    box.onchange = (e) => {
      const t = e && e.target;
      if (!t || !t.dataset || t.dataset.csg == null) return;
      const g = +t.dataset.csg;
      const quad = [0, 1, 2, 3].map((i) => $('cs_' + g + '_' + i).value);
      if (new Set(quad).size !== 4) { $('csWarn').textContent = Z.GAN[g] + '干：四顆星不能重複，尚未套用'; return; }
      setCustomSihua(g, quad);
    };
    box.onclick = (e) => {
      const b = e && e.target && e.target.closest ? e.target.closest('[data-csreset],[data-csclear]') : null;
      if (!b || !b.dataset) return;
      if (b.dataset.csclear) { writeSchoolStore({ ...readSchoolStore(), customSihua: '' }); submit(); box.innerHTML = customSihuaHtml(); bindCustomSihua(); return; }
      setCustomSihua(+b.dataset.csreset, null);
    };
  }

  // ---------------------------------------------------------- 門派設定
  function openSchool() {
    const s = schoolOpts();
    const sel = (id, options, cur) => '<select id="' + id + '">' + Object.keys(options).map((k) =>
      '<option value="' + k + '"' + (k === cur ? ' selected' : '') + '>' + k + '：' + options[k] + '</option>').join('') + '</select>';
    const sihuaMap = (variants) => {
      const o = {};
      Object.keys(variants).forEach((k) => { o[k] = variants[k].map((x, i) => x + '祿權科忌'[i]).join('、'); });
      return o;
    };
    const html = '<h2>門派設定</h2><p class="meta">預設值依大耕講義（入門班 p013）；改變後立即重新排盤，設定存在本機。</p>' +
      '<div class="schoolform">' +
      '<label>庚干四化' + sel('schGeng', sihuaMap(Z.GENG_VARIANTS), s.geng) + '</label>' +
      '<label>戊干四化' + sel('schWu', sihuaMap(Z.WU_VARIANTS), s.wu) + '</label>' +
      '<label>壬干四化' + sel('schRen', sihuaMap(Z.REN_VARIANTS), s.ren) + '</label>' +
      '<label>癸干四化' + sel('schGui', sihuaMap(Z.GUI_VARIANTS), s.gui) + '</label>' +
      '<div id="schCustomSihua">' + customSihuaHtml() + '</div>' +
      '<label>換年分界（正月初一／立春）' + sel('schYearSwitch', Z.YEAR_SWITCH_OPTIONS, s.yearSwitch) + '</label>' +
      '<label>晚子時（23:00–24:00）' + sel('schLateZi', Z.LATE_ZI_OPTIONS, s.lateZi) + '</label>' +
      '<label>閏月' + sel('schLeap', Z.LEAP_OPTIONS, s.leap) + '</label>' +
      '<label>火星／鈴星起法' + sel('schHuoLing', Z.HUOLING_OPTIONS, s.huoLing) + '</label>' +
      '<label>天魁／天鉞起法' + sel('schKuiyue', Z.KUIYUE_OPTIONS, s.kuiyue) + '</label>' +
      '<label>天馬起法' + sel('schTianma', Z.TIANMA_OPTIONS, s.tianma) + '</label>' +
      '<label>起運前童限算法' + sel('schChildhood', Z.CHILDHOOD_OPTIONS, s.childhood) + '</label>' +
      '<label>第三胎起原盤立極宮位（手動指定）' + sel('schMultiPalace', Z.MULTIPLE_BIRTH_PALACE_OPTIONS, s.multipleBirthPalace) + '</label>' +
      '<label>小限順逆' + sel('schXiaoxian', Z.XIAOXIAN_OPTIONS, s.xiaoxian) + '</label>' +
      '<label>雜曜安星（天才天壽／三台八座）' + sel('schShenshaRule', Z.SHENSHA_RULE_OPTIONS, s.shenshaRule) + '</label>' +
      '<label>流月／流日／流時流曜' + sel('schFlowStarLevel', Z.FLOW_STAR_LEVEL_OPTIONS, s.flowStarLevel) + '</label>' +
      '<label>星曜亮度流派' + sel('schBrightnessSchool', Z.BRIGHTNESS_SCHOOL_OPTIONS, s.brightnessSchool) + '</label>' +
      '<label>中州天地人三盤立極' + sel('schChartMode', Z.CHART_MODE_OPTIONS, s.chartMode) + '</label>' +
      '<label>多胞胎胎次（第三胎起請選原盤立極宮位）' + sel('schTwin', Object.fromEntries(Array.from({length:12}, (_,i) => [i+1, i===0 ? '長胎或一般盤' : i===1 ? '次胎：遷移立極' : '第 ' + (i+1) + ' 胎（手動指定）'])), String(s.twinOrder)) + '</label>' +
      '<label>宮格下方的運限宮名' + sel('schLabels', { 1: '一層（流年宮名）', 2: '兩層（流年＋大限）', 3: '三層（流年＋大限＋流月/流日）', 0: '不顯示' }, String(labelLayers())) + '</label>' +
      '<label><input type="checkbox" id="schXiaoxianLayer"' + (state.showXiaoxian ? ' checked' : '') + '> 顯示小限宮名標籤（虛歲個人心境與主觀狀態）</label>' +
      '<label><input type="checkbox" id="schFullLayers"' + (state.fullLayers ? ' checked' : '') + '> 疊盤全層展開模式（不限制最多三層，大限/流年/流月/流日/流時全顯）</label>' +
      '<label>盤面精簡度' + sel('schDensity', BOARD_DENSITY_DESC, densityOf(prefs())).replace(/>(compact|standard|full)：/g, (m, k) => '>' + BOARD_DENSITIES[k] + '：') + '</label>' +
      '<label>盤面配色（淺深各一組；更多在「配色與深淺色」）' + sel('schTheme', BOARD_THEMES, boardThemeOf(prefs())).replace(/>[A-Za-z]+：/g, '>') + '</label>' +
      '<label><input type="checkbox" id="schPalaceAges"' + (prefs().showPalaceAges ? ' checked' : '') + '> 每宮列出流年、小限歲數（1–72 虛歲；完整盤預設開啟）</label>' +
      '<label><input type="checkbox" id="schDirections"' + (prefs().showDirections ? ' checked' : '') + '> 盤外圍標示方位（上南下北、左東右西；完整盤預設開啟）</label>' +
      '<label><input type="checkbox" id="schExtendedStars"' + (prefs().showExtendedStars ? ' checked' : '') + '> 顯示延伸古法小星（月馬、副截空、副旬空、月破、天赦、劫煞）</label>' +
      '<label>首頁四個問題（今年感情、今年財運、適合什麼工作、今天宜忌）' + sel('schQuick', { on: '顯示', off: '不顯示' }, prefs().quickBar === false ? 'off' : 'on').replace(/>(on|off)：/g, '>') + '</label>' +
      '<label><input type="checkbox" id="schCalBanner"' + (prefs().calendarBanner !== false ? ' checked' : '') + '> 首頁今日曆訊列（國農曆、干支與節氣，點一下開萬年曆）</label>' +
      quickKeys().map((k, i) => '<label>首頁按鈕 ' + (i + 1) + '<select id="schQ' + i + '">' + quickChoices().map((c) =>
        '<option value="' + escHtml(c.key) + '"' + (c.key === k ? ' selected' : '') + '>' + escHtml(c.label + '（' + c.sub + '）') + '</option>').join('') + '</select></label>').join('') +
      '<div style="margin-top:10px"><button type="button" class="btn secondary" id="schReset">恢復大耕預設</button></div>' +
      '</div>';
    showSheet(html);
    bindCustomSihua();
    const apply = () => {
      $('geng').value = $('schGeng').value;
      writeSchoolStore({
        geng: $('schGeng').value, wu: $('schWu').value, ren: $('schRen').value, gui: $('schGui').value,
        yearSwitch: $('schYearSwitch').value, lateZi: $('schLateZi').value, leap: $('schLeap').value,
        huoLing: $('schHuoLing').value, kuiyue: $('schKuiyue').value, tianma: $('schTianma').value,
        xiaoxian: $('schXiaoxian').value, shenshaRule: $('schShenshaRule').value,
        flowStarLevel: $('schFlowStarLevel').value,
        brightnessSchool: $('schBrightnessSchool').value,
        chartMode: $('schChartMode').value,
        childhood: $('schChildhood').value, multipleBirthPalace: $('schMultiPalace').value,
        customSihua: readSchoolStore().customSihua, // 自訂四化另由下方逐干編輯，這裡原樣保留
      });
      state.twin = Number($('schTwin').value);
      const lv = $('schLabels').value;
      if (lv === '0' || lv === '1' || lv === '2' || lv === '3') { state.labelLayers = +lv; store('ziwei.labelLayers', lv); }
      submit();
    };
    if ($('schXiaoxianLayer')) $('schXiaoxianLayer').onchange = () => {
      state.showXiaoxian = $('schXiaoxianLayer').checked;
      store('ziwei.showXiaoxian', String(state.showXiaoxian));
      if (state.chart) draw();
    };
    if ($('schFullLayers')) $('schFullLayers').onchange = () => {
      state.fullLayers = $('schFullLayers').checked;
      store('ziwei.fullLayers', String(state.fullLayers));
      if (state.chart) draw();
    };
    ['schGeng', 'schWu', 'schRen', 'schGui', 'schYearSwitch', 'schLateZi', 'schLeap', 'schHuoLing',
     'schTianma', 'schXiaoxian', 'schShenshaRule', 'schFlowStarLevel', 'schBrightnessSchool', 'schChartMode',
     'schTwin', 'schChildhood', 'schMultiPalace', 'schLabels'].forEach((id) => $(id).addEventListener('change', apply));
    // 精簡度：順便設好神煞雜曜、十二神、運限宮名層數（之後仍可個別調整）
    $('schDensity').addEventListener('change', () => {
      applyBoardPatch(PR.densityPreset($('schDensity').value));
      openSchool();
    });
    $('schTheme').addEventListener('change', () => setPrefs({ boardTheme: $('schTheme').value }));
    $('schPalaceAges').addEventListener('change', () => setPrefs({ showPalaceAges: $('schPalaceAges').checked }));
    $('schDirections').addEventListener('change', () => { setPrefs({ showDirections: $('schDirections').checked }); setBoardZoom(state.zoom || 1); });
    $('schExtendedStars').addEventListener('change', () => { setPrefs({ showExtendedStars: $('schExtendedStars').checked }); if (state.chart) draw(); });
    $('schQuick').addEventListener('change', () => setPrefs({ quickBar: $('schQuick').value !== 'off' }));
    if ($('schCalBanner')) $('schCalBanner').addEventListener('change', () => setPrefs({ calendarBanner: $('schCalBanner').checked }));
    [0, 1, 2, 3].forEach((i) => $('schQ' + i).addEventListener('change', () => {
      setPrefs({ quickButtons: [0, 1, 2, 3].map((k) => $('schQ' + k).value), quickBar: true });
    }));
    $('schReset').onclick = () => {
      writeSchoolStore(Z.DEFAULT_SCHOOL);
      $('geng').value = Z.DEFAULT_GENG;
      submit();
      openSchool();
    };
  }

  // ---------------------------------------------------------- 流月／流日／流時
  function openFlow(sel) {
    const { chart, ov } = state;
    if (!chart || !ov) return;
    const year = ov.year;
    const leapM = Z.leapMonthOf(year);
    const months = [];
    for (let m = 1; m <= 12; m++) {
      months.push([m, false]);
      if (m === leapM) months.push([m, true]);
    }
    const cur = sel || state.flow || { month: 1, leap: false, day: 1, hour: chart.hourZhi };
    const n = Z.daysInLunarMonth(year, cur.month, cur.leap);
    if (cur.day > n) cur.day = n;
    const mp = Z.monthPeriod(chart, year, cur.month, cur.leap);
    const { period: dp, solar } = Z.dayPeriod(chart, year, cur.month, cur.day, cur.leap);
    const hp = Z.hourPeriod(chart, dp, cur.hour);
    const where = (i) => pn(chart.palaces[i].name) + '（' + Z.ZHI[i] + '）';
    const starIdx = (star) => { const p = chart.palaces.find((q) => q.stars.includes(star)); return p ? p.index : -1; };
    const huaCell = (per, star) => {
      const i = starIdx(star);
      return star + (i < 0 ? '' : ' → 本命' + where(i) + '，' + per.kind + '盤的' + pn(per.names[i]));
    };
    const row = (per) => {
      const starKeys = Object.keys(per.stars || {});
      const flowTitle = starKeys.length > 3 ? '十流曜' : '祿羊陀';
      const stemHua = ['祿', '權', '科', '忌'].map((mk) => per.sihua[mk] + mk).join('・');
      return '<table class="flow"><tr><th>' + per.kind + '</th><td><b>' + per.label + '</b>（' + Z.GAN[per.gan] + '干四化：' + stemHua + '）<br>命宮在本命' + where(per.mingIndex) + '</td></tr>' +
        ['祿', '權', '科', '忌'].map((mk) => '<tr><th>化' + mk + '</th><td>' + huaCell(per, per.sihua[mk]) + '</td></tr>').join('') +
        '<tr><th>' + flowTitle + '</th><td>' + starKeys.map((k) => k + ' ' + Z.ZHI[per.stars[k]]).join('　') + '</td></tr></table>';
    };
    const opt = (v, label, on) => '<option value="' + v + '"' + (on ? ' selected' : '') + '>' + label + '</option>';
    let html = '<h2>' + year + ' 流月／流日／流時</h2><p class="meta">大耕入門班 p021–022：斗君起正月順行；流日自流月宮位起初一、' +
      '流時自流日宮位起子時，皆順行。四化用月／日／時干（目前流曜設定：' + ((chart.school && chart.school.flowStarLevel) || '精簡祿羊陀') + '）。國曆 ' + solar.y + '-' + pad(solar.m) + '-' + pad(solar.d) + '。</p>' +
      '<div class="flowform"><select id="flowMonth">' + months.map(([m, lp], k) => opt(k, (lp ? '閏' : '') + m + '月', m === cur.month && lp === cur.leap)).join('') + '</select>' +
      '<select id="flowDay">' + Array.from({ length: n }, (_, k) => opt(k + 1, (k + 1) + '日', k + 1 === cur.day)).join('') + '</select>' +
      '<select id="flowHour">' + Z.ZHI.split('').map((z, k) => opt(k, z + '時', k === cur.hour)).join('') + '</select></div>' +
      '<div class="row" style="margin:6px 0"><button type="button" class="go" id="flowApply">套用到盤面看流曜／日干時干四化</button>' +
      (state.flow ? '<button type="button" class="secondary" id="flowClear">清除盤面流時</button>' : '') + '</div>' +
      row(mp) + row(dp) + row(hp);
    showSheet(html);
    const readCur = () => {
      const [m, lp] = months[+$('flowMonth').value];
      return { month: m, leap: lp, day: +$('flowDay').value, hour: +$('flowHour').value };
    };
    const reopen = () => openFlow(readCur());
    ['flowMonth', 'flowDay', 'flowHour'].forEach((id) => $(id).addEventListener('change', reopen));
    if ($('flowApply')) $('flowApply').onclick = () => { state.flow = readCur(); draw(); closeSheet(); };
    if ($('flowClear')) $('flowClear').onclick = () => { state.flow = null; draw(); closeSheet(); };
  }

  // 本宮全部星曜（盤面格子放不下或精簡盤沒列的，在這裡都看得到）
  function allStarsHtml(chart, idx) {
    const p = chart.palaces[idx];
    const aux = p.stars.filter((s) => !MAIN.has(s));
    const S = window.Shensha;
    const ss = S ? S.shenshaByPalace(chart, !!prefs().showExtendedStars)[idx] : [];
    const gods = S ? S.twelveGodsOf(chart) : null;
    const godNames = gods ? S.TWELVE_GOD_GROUPS.map((g) => PR.displayName(g.key, gods[g.key][idx])) : [];
    const bs = (chart.school && chart.school.brightnessSchool) || '全書';
    const withBr = (s) => {
      const br = Z.starBrightness ? Z.starBrightness(s, idx, bs) : '';
      return br ? `${s}（${br}）` : s;
    };
    const rows = [['輔星', aux.map(withBr)], ['神煞雜曜', ss.map(withBr)], ['十二神', godNames]].filter(([, v]) => v.length);
    if (!rows.length) return '';
    return '<div class="yd allstars"><span class="k">本宮全部星曜</span>' +
      rows.map(([k, v]) => '<span class="r"><b>' + k + '</b>　' + v.map(escHtml).join('　') + '</span>').join('') + '</div>';
  }

  // 宮位四面：三方四正（含三合拱）→ 夾宮 → 暗合宮（簡少年 ch11-1 看一個宮位的順序；與 App relations.dart 相同）
  const REL_READING = {
    '紫府夾': '尊貴', '日月夾': '太陽太陰相夾，主名聲', '昌曲夾': '文藝、藝術類',
    '左右夾': '左輔右弼相夾，貴人幫襯', '魁鉞夾': '天魁天鉞相夾，長輩幫忙',
    '火鈴夾': '爆發式憤怒、瞬間、燒起來', '火鈴夾忌': '化忌被火鈴所夾，突發變故',
    '空劫夾': '虛無、反潮流、異於平常',
    '羊陀夾': '被夾的宮位負面化才成立', '羊陀夾忌': '化忌被羊陀所夾，進退兩難',
    '雙祿夾': '吉利的夾', '雙權夾': '吉利的夾', '雙科夾': '吉利的夾',
    '祿權夾': '吉利的夾', '科權夾': '吉利的夾', '祿科夾': '吉利的夾',
    '雙忌夾': '被夾的宮位有雙化忌特質', '雙忌夾忌': '等同被夾的宮位有三個忌',
    '左右拱': '左輔右弼在三方四正同拱本宮', '昌曲拱': '文昌文曲在三方四正同拱本宮',
    '魁鉞拱': '天魁天鉞在三方四正同拱本宮', '祿馬拱': '祿與天馬在三方四正會合',
    '三奇拱': '同一層的祿權科都在三方四正', '煞忌沖': '對宮或三方有煞星、化忌來沖',
    '明祿暗祿': '三方四正有祿、暗合宮也有祿（財帛宮最好的格局）',
    '明祿暗忌': '表面賺錢、私下賠錢', '明科暗祿': '表面有名聲、私下有錢',
  };
  function relationsHtml(chart, ov, idx) {
    const R = window.ZiweiRelations;
    if (!R) return '';
    const layers = R.relationLayers(chart, ov);
    const r = R.palaceRelations(chart, idx, layers);
    const multi = layers.length > 1;
    const at = (j) => Z.ZHI[j] + '・' + pn(chart.palaces[j].name);
    const hua = (h) => (multi ? h[0] : '') + h[1] + '化' + h[2];
    const num = (v) => String(Math.round(v * 100) / 100);
    const rd = (name) => { const s = REL_READING[name.split('（')[0]]; return s ? ' — ' + s : ''; };
    const cls = (kind) => (kind === '吉' ? 'ss-good' : kind === '凶' ? 'ss-bad' : 'ss-mid');
    const row = (kind, title, rest) => '<span class="r ok"><b class="' + cls(kind) + '">' + escHtml(title) + '</b>' + escHtml(rest) + '</span>';
    const t = r.tally;
    let h = '<div class="yd rel"><span class="k">三方四正・夾宮・暗合' +
      (multi ? '（含' + layers.slice(1).map((l) => l[0]).join('、') + '）' : '') + '</span>' +
      '<span class="r ok">加權：祿 ' + num(t['祿']) + '・權 ' + num(t['權']) + '・科 ' + num(t['科']) + '・忌 ' + num(t['忌']) +
      '｜吉星 ' + num(t['吉']) + '・煞星 ' + num(t['煞']) + '</span>' +
      '<span class="r">本宮、對宮、夾宮、暗合宮各 100%，三方 50%；夾宮只算成對的星與四化。</span>';
    h += '<span class="r ok"><b>三方四正與三合拱</b></span>';
    r.szz.forEach((x) => {
      const parts = [];
      if (x.main.length) parts.push(x.main.join(''));
      if (x.good.length) parts.push('吉 ' + x.good.join(' '));
      if (x.bad.length) parts.push('煞 ' + x.bad.join(' '));
      if (x.hua.length) parts.push(x.hua.map(hua).join(' '));
      h += '<span class="r ok">' + x.role + ' ' + at(x.index) + '（' + Math.round(x.weight * 100) + '%）：' +
        escHtml(parts.length ? parts.join('｜') : '空宮') + '</span>';
    });
    r.gong.forEach(([name, kind, ms]) => {
      h += row(kind, name, '：' + ms.map(([s, j]) => s + '（' + pn(chart.palaces[j].name) + '）').join('、') + rd(name));
    });
    h += '<span class="r ok"><b>夾宮 ' + at(r.flank.index[0]) + '／' + at(r.flank.index[1]) + '</b></span>';
    if (!r.flank.pairs.length) h += '<span class="r">左右兩宮沒有成對的星或四化，夾宮不起作用（星星成對相夾才有效果）。</span>';
    r.flank.pairs.forEach(([name, kind, pair, ok]) => {
      h += row(kind, name, '：' + pair.join('｜') + (ok ? (name === '羊陀夾' ? '（本宮見煞，成立）' : '') : '（本宮未見忌、煞，不成立）') + rd(name));
    });
    h += '<span class="r ok"><b>暗合 ' + at(r.anhe.index) + '</b></span>';
    if (!r.anhe.hua.length) h += '<span class="r">' + pn(chart.palaces[r.anhe.index].name) + '沒有四化或祿，暗合宮看有四化的主星和輔星。</span>';
    const LU = ['祿存', '大祿', '年祿'];
    r.anhe.hua.forEach((x) => {
      h += row(x[2] === '忌' ? '凶' : '吉', '暗' + x[2], '：' + (LU.includes(x[1]) ? x[1] : hua(x)) + ' — ' + R.ANHE_MEANING[x[2]]);
    });
    r.anhe.combos.forEach(([name, kind]) => { h += row(kind, name, rd(name)); });
    r.anhe.notes.forEach(([text, page]) => { h += '<span class="r">簡少年 p' + page + '：' + escHtml(text) + '</span>'; });
    h += '<span class="r">簡少年 ch11 p14–19、ch10 p124–131；大耕入門班 p34–36。暗合宮最常用在副業與不為人知的事。</span></div>';
    return h;
  }

  function openSheet(idx) {
    const { chart, ov } = state;
    highlight(idx);
    const p = chart.palaces[idx];
    const r = reading(chart, idx);
    let html = '<h2>' + pn(p.name) + '（' + Z.ZHI[idx] + p.gan + '）</h2>' +
      '<p class="meta">盤面標示：本宮金框、三方四正淡黃、夾宮淡藍、暗合宮紫框</p>';
    if (ov) {
      const flowPers = activeFlowPeriods(chart, ov);
      html += '<p class="meta">流年 ' + pn(ov.annual.names[idx]) + '／大限 ' +
        pn(ov.decade.names[idx]) + '／小限 ' + pn(ov.small.names[idx]) +
        flowPers.map((per) => '／' + per.kind + ' ' + pn(per.names[idx])).join('') + '</p>';
      // 大限／流年／流月／流日／流時的四化落在本宮哪顆星，以及本宮有哪些流曜
      [['大限', ov.decade], ['流年', ov.annual]].concat(flowPers.map((p2) => [p2.kind, p2])).forEach(([label, per]) => {
        const hua = Object.keys(per.sihua).filter((mk) => p.stars.includes(per.sihua[mk]))
          .map((mk) => per.sihua[mk] + '化' + mk);
        const flow = Object.keys(per.stars).filter((s) => per.stars[s] === idx);
        if (hua.length || flow.length) {
          html += '<p class="meta">' + label + '：' + hua.concat(flow).join('、') + '</p>';
        }
      });
    }
    html += allStarsHtml(chart, idx);
    html += '<div id="pnBox">' + palaceNoteHtml(p.name) + '</div>';
    html += '<p class="mean">' + r.meaning + '</p>';
    r.stars.forEach((s) => {
      html += '<div class="item' + (s.sha ? ' sha' : '') + '">' +
        '<span class="k">' + (s.sha ? '煞星 ' : '') + s.name +
        (s.mark ? '（' + s.mark + '）' : '') + '</span>' +
        '<span class="v">' + (s.text || '（尚無條目）') + '</span>' + srcHtml(s.src, '大耕') + '</div>';
    });
    html += teacherHtml(chart, p);
    html += teacherCompareSlot(chart, p);
    r.combos.forEach((c) => {
      html += '<div class="combo"><span class="k">組合 ' + c.title + '</span>' +
        '<span class="v">' + c.summary + '</span>' +
        srcHtml({ teacher: '大耕', book: '初階班', page: c.source.page });
      if (c.notes && c.notes.length) {
        html += '<details class="notes"><summary>補充 ' + c.notes.length + ' 段</summary>' +
          c.notes.map((n) => '<p>' + n + '</p>').join('') + '</details>';
      }
      html += '</div>';
    });
    // 三代論與引動（有流年時）：以本宮宮名為主題，吉凶各四條判斷式
    if (ov) {
      ['凶', '吉'].forEach((dir) => {
        const tc = Z.topicCheck(chart, ov.year, p.name, dir);
        html += '<div class="yd ' + dir + '"><span class="k">' + ov.year + ' ' + tc.topic + '・' + dir +
          '　判斷式 ' + tc.score + '/4</span>' +
          tc.rules.map((r) => '<span class="r' + (r.ok ? ' ok' : '') + '">' + (r.ok ? '✓ ' : '・') +
            r.rule + '：' + r.detail + '</span>').join('') + '</div>';
      });
      const items = Z.layerItems(ov);
      const here = Z.yearOverview(chart, ov.year).stacks.filter((s) => s.index === idx);
      const yj = Z.yuji(items).filter((y) => y.index === idx);
      if (here.length || yj.length) {
        html += '<div class="yd"><span class="k">本宮引動</span>' +
          here.map((s) => '<span class="r">' + s.kind + '：' + s.items.join('、') + '</span>').join('') +
          yj.map((y) => '<span class="r">雙忌找餘忌：' + y.rest.map((r) => r[1] + '（' + Z.ZHI[r[0]] + '宮）').join('、') +
            '</span>').join('') + '</div>';
      }
      // 大耕進階班：本格命中的疊宮規則、本宮與暗合宮的講義示例（沒有就不顯示）
      const OR = window.OVERLAY_RULES;
      if (OR) {
        const hits = Z.overlayRuleHits(chart, ov, OR).filter((h) => h.index === idx);
        const k = Z.anheRuleIndex(chart, OR)[idx];
        if (hits.length || k >= 0) {
          const esc = window.ZiweiEscape.html;
          const layers = (w) => [['annual', '流年'], ['small', '小限'], ['decade', '大限'], ['natal', '本命']]
            .filter(([key]) => w[key]).map(([key, label]) => label + pn(w[key])).join('疊');
          const partner = chart.palaces[Z.anhe(idx)];
          html += '<div class="yd ovr"><span class="k">疊宮（大耕進階班）</span>' +
            hits.map((h) => '<span class="r">' + layers(h.rule.when) + '：' + esc(h.rule.reading) + ' ' + srcHtml(h.rule.source, '大耕') + '</span>').join('') +
            (k >= 0 ? '<span class="r">暗合' + Z.ZHI[Z.anhe(idx)] + '宮・' + pn(partner.name) + '：' + esc(OR.anhe[k].reading) + ' ' +
              srcHtml(OR.anhe[k].source, '大耕') + '</span>' : '') +
            '<span class="r meta">講義：下面的宮位是影響的基礎，會影響上面宮位的狀況；怎麼影響要看宮位內的星曜。</span></div>';
        }
      }
    }
    html += relationsHtml(chart, ov, idx);
    // 格局判斷式：本宮命中的格局（吉／凶／中以顏色區分）；有流年時用三層疊盤，流年才出現的標「流年」
    const po = patternOverviewData();
    if (po) {
      po.filter(null, idx).forEach(({ hit: h, flow }) => {
        const tag = (flow ? '流年格局 ' : '格局 ') + (h.borrowed ? '〔借星〕' : '');
        html += '<div class="pat ' + h.kind + '"><span class="k">' + tag + h.name +
          '（' + h.kind + '）</span><span class="v">' + h.reading + '</span>' +
          srcHtml(h.source) + '</div>';
      });
    }

    // 神煞雜曜明細
    if (window.Shensha) {
      const ssList = window.Shensha.shenshaByPalace(chart, !!prefs().showExtendedStars)[idx] || [];
      if (ssList.length) {
        html += '<div class="item"><span class="k">神煞雜曜（' + ssList.length + '顆）</span>';
        ssList.forEach(name => {
          const info = window.Shensha.byName[name] || {};
          const cls = info.kind === '吉' ? 'ss-good' : (info.kind === '凶' ? 'ss-bad' : 'ss-mid');
          html += '<span class="v"><b class="' + cls + '">[' + (info.kind || '中') + '] ' + name + '</b>（' + (info.basis || '') + '系）：' + (info.meaning || '') + '</span>';
        });
        html += '</div>';
      }
    }
    // 來因宮體用、向心／離心自化、生年交感與河洛／暗合
    if (window.ZiweiTools) {
      const T = window.ZiweiTools;
      const here = T.selfHuaOf(chart).filter((h) => h.palace === idx);
      const laiyin = T.laiyinDetail(chart);
      const isLaiyin = laiyin.palace === idx;
      const reactions = T.birthSelfReactions(chart).filter((r) => r.palace === idx);
      const chains = T.selfHuaChains(chart).filter((c) => c.items.some((s) => s.palace === idx));
      const rel = T.heluoAndAnheOf(chart, idx);
      const fmtLinks = (ls) => ls.map((m) => pn(chart.palaces[m.source].name) + '→' + pn(chart.palaces[m.target].name) + '(' + m.star + '化' + m.hua + ')').join('；');
      if (isLaiyin) {
        html += '<div class="item"><span class="k">來因宮（生年干 ' + Z.GAN[chart.yearGan] + ' 所在）</span><span class="v">' +
          laiyin.meaning + '<br>' + laiyin.tiYongSummary + '</span></div>';
      }
      if (here.length) {
        html += '<div class="item"><span class="k">向心／離心自化</span>' + here.map((h) => '<span class="v"><b>' + h.kind +
          '自化' + h.hua + '</b>：' + h.star + '（' + T.starGenderLabel(h.star) + '）' + (h.centripetal ? '（' + pn(chart.palaces[(idx + 6) % 12].name) +
          '宮干化入，力量灌入本宮）' : '（本宮宮干自化，力量往外洩）') + '</span>').join('') +
          reactions.map((r) => '<span class="v" style="color:#b3121b">・' + r.kind + '：' + r.summary + '</span>').join('') +
          chains.map((c) => '<span class="v" style="color:#6c3483">・' + c.group + '：' + c.summary + '</span>').join('') + '</div>';
      }
      const fxList = T.faxiangOf(chart).filter((f) => f.palace === idx);
      if (fxList.length) {
        html += '<div class="item"><span class="k" style="color:#14508c">欽天自化法象生年（因果溯源）</span>' + fxList.map((f) =>
          '<span class="v" style="color:#14508c">・法象生年' + f.selfHua[1] + '【' + pn(f.birthPalaceName) + '】（' + f.birthStar + '）：' + escHtml(f.summary) + '</span>').join('') + '</div>';
      }
      const sjList = T.scanSpecialJiPatterns(chart).filter((x) => x.sourcePalace === idx || x.targetPalace === idx);
      if (sjList.length) {
        html += '<div class="item"><span class="k" style="color:#b3121b">飛星特殊忌格</span>' + sjList.map((x) =>
          '<span class="v" style="color:' + (x.isAuspicious ? '#107c41' : '#b3121b') + '">・' + x.name + '：' + escHtml(x.summary) + '</span>').join('') + '</div>';
      }
      if (rel.heluoLinks.length || rel.anheLinks.length || rel.sharedTargets.length) {
        html += '<div class="item"><span class="k">河洛共宗與暗合互照</span>' +
          (rel.heluoLabel && rel.heluoLinks.length ? '<span class="v">' + rel.heluoLabel + '：' + fmtLinks(rel.heluoLinks) + '</span>' : '') +
          (rel.anheLinks.length ? '<span class="v">暗合' + pn(chart.palaces[rel.anhePartner].name) + '：' + fmtLinks(rel.anheLinks) + '</span>' : '') +
          rel.sharedTargets.map((s) => '<span class="v" style="color:#14508c">・' + s + '</span>').join('') + '</div>';
      }
      if (T.periodFlyingFrom) {
        const layers = [['本命', null], ...(ov ? [['大限', ov.decade], ['流年', ov.annual]] : [])];
        const pf = T.periodFlyingFrom(chart, idx, layers);
        html += '<div class="item"><span class="k">本宮宮干飛星（' + chart.palaces[idx].gan + '干）</span>' +
          pf.map((pm) => {
            const m = pm.mark;
            const roleTxt = layers.length > 1 ? '（' + pm.targetRoles.map((r) => r.layer + pn(r.palaceName)).join('／') + (m.hua === '忌' ? '；沖 ' + pm.clashRoles.map((r) => r.layer + pn(r.palaceName)).join('／') : '') + '）' : (m.hua === '忌' && !m.self ? '（忌沖' + pn(chart.palaces[(m.target + 6) % 12].name) + '）' : '');
            return '<span class="v">化' + m.hua + '：' + m.star + '（' + T.starGenderLabel(m.star) + '）→ ' + (m.self ? '本宮自化' : pn(chart.palaces[m.target].name)) + roleTxt + '</span>';
          }).join('') + '</div>';
      }
    }
    // 十二神：本命四組；有流年再加流年歲前、將前
    if (window.Shensha) {
      const S = window.Shensha;
      const gods = S.twelveGodsOf(chart);
      const line = (label, key, name) => '<span class="v"><b class="gd">' + label + '　' + escHtml(PR.annotatedName(key, name)) + '</b>：' +
        S.twelveGodMeaning(key, name) + '</span>';
      html += '<div class="item"><span class="k">十二神</span>' +
        S.TWELVE_GOD_GROUPS.map((g) => line(g.label, g.key, gods[g.key][idx])).join('') +
        (ov ? line(ov.year + ' 流年歲前', 'suiqian', S.suiqianOf(ov.annual.zhi)[idx]) +
              line(ov.year + ' 流年將前', 'jiangqian', S.jiangqianOf(ov.annual.zhi)[idx]) : '') +
        '</div>';
    }
    if (r.empty) html += '<p class="meta">空宮：借對宮（' + pn(chart.palaces[(idx + 6) % 12].name) + '）看。</p>';
    if (window.StarSystem) {
      const SS = window.StarSystem;
      const sys = SS.identifyStarSystem(chart, idx);
      const ev = SS.evaluateSanfangWeights(chart, idx);
      html += '<div style="background:var(--card-bg, #f0f4f8);border:1px solid var(--line);border-radius:8px;padding:10px 12px;margin:10px 0;">' +
        '<div style="font-weight:700;color:#14508c;font-size:calc(13px * var(--fs, 1));margin-bottom:4px;">🪐 中州派星系：' + escHtml(sys.systemName) + '</div>' +
        '<div style="font-size:calc(12px * var(--fs, 1));margin-bottom:4px;"><b>本質特徵：</b>' + escHtml(sys.essence) + '</div>' +
        '<div style="font-size:calc(11.5px * var(--fs, 1));color:var(--muted);margin-bottom:4px;"><b>見吉格局：</b>' + escHtml(sys.auspicious) + '<br><b>見煞破格：</b>' + escHtml(sys.inauspicious) + '</div>' +
        '<div style="margin-top:6px;padding-top:6px;border-top:1px dashed var(--line);font-size:calc(12px * var(--fs, 1));display:flex;justify-content:space-between;flex-wrap:wrap;gap:4px;">' +
        '<span>三方力量：<b>' + ev.level + '</b>（吉 +' + ev.auspiciousScore.toFixed(1) + '／煞 -' + ev.inauspiciousScore.toFixed(1) + '）</span>' +
        '<span>百官朝拱度：<b>' + ev.baiguanRatio.toFixed(0) + '%</b>（' + ev.baiguanCount + '吉曜）</span>' +
        '</div></div>';
    }
    html += '<div style="margin-top:12px;padding-top:10px;border-top:1px solid var(--line);display:flex;gap:8px;flex-direction:column;">' +
      '<button type="button" class="cand" id="sheetStarSysBtn" style="width:100%;padding:8px;font-size:calc(12px * var(--fs, 1));font-weight:600;background:rgba(20,80,140,0.08);color:#14508c;border-color:rgba(20,80,140,0.25);">🪐 深入中州派星系與三方四正力量評析</button>' +
      '<button type="button" class="go" id="sheetTaijiBtn" style="width:100%;padding:8px;font-size:calc(12px * var(--fs, 1));">🔄 以本宮【' + pn(p.name) + '】借宮立極（太極翻轉）</button>' +
      '<button type="button" class="cand" id="sheetTurnBtn" style="width:100%;padding:7px;font-size:calc(11.5px * var(--fs, 1));">🔄 以本宮【' + pn(p.name) + '】為基準轉宮反查</button>' +
      (state.ov && window.ZiweiTimeStack ? '<button type="button" class="cand" id="sheetTimeStackBtn" style="width:100%;padding:7px;font-size:calc(11.5px * var(--fs, 1));">🧱 這一格的時間疊盤（大限到流時）</button>' : '') +
      '</div>';
    $('sheetBody').scrollTop = 0;
    $('sheetContent').innerHTML = ptext(html);
    $('sheet').classList.add('open');
    const tsb = $('sheetTimeStackBtn');
    if (tsb) tsb.onclick = () => openTimeStack(idx, null, null);
    const ssb = $('sheetStarSysBtn');
    if (ssb) ssb.onclick = () => { closeSheet(); openStarSystemModal(idx); };
    const stjb = $('sheetTaijiBtn');
    if (stjb) stjb.onclick = () => { closeSheet(); openTaijiModal(idx); };
    const stb = $('sheetTurnBtn');
    if (stb) stb.onclick = () => openRelativePalace(p.name);
    bindPalaceNote(p.name);
  }

  /** 出生地選單要有這個城市的選項（從紀錄、連結套用時用） */
  function ensureCityOption(key) {
    const custom = customBirthPlace(key);
    const c = custom ? { label: custom.name, en: '' } : CT()?.byKey(key);
    if (!c) return false;
    const sel = $('place');
    const has = sel.options ? Array.from(sel.options).some((o) => o.value === key) : String(sel.innerHTML).includes('value="' + escHtml(key) + '"');
    if (!has) {
      if (sel.appendChild && document.createElement && sel.options) {
        const o = document.createElement('option');
        o.value = key;
        o.textContent = c.label + '　' + c.en;
        sel.appendChild(o);
      } else {
        sel.innerHTML += '<option value="' + escHtml(key) + '">' + escHtml(c.label) + '</option>';
      }
    }
    return true;
  }


  // ---------------------------------------------------------- 問題導向首頁（今年感情、今年財運、適合什麼工作、今天宜忌）
  // 首頁四個按鈕可自選（prefs.quickButtons，與 App settings.quickButtons 相同鍵）：y:流年主題、n:本命主題、today
  const QUICK_DEFAULT = ['y:love', 'y:wealth', 'n:career', 'today'];
  const QUICK_ALIAS = { 'y:love': 'love', 'y:wealth': 'wealth', 'n:career': 'career' };
  const TOPIC_ICON = { love: '💗', career: '💼', wealth: '💰', health: '🏥', family: '👨‍👩‍👧', social: '🤝', mind: '🧘', travel: '✈️',
    home: '🏠', children: '👶', study: '📚', documents: '📝', partner: '🤝', safety: '🛡️', personality: '🧭', marriage: '💞', kin: '👪' };
  function quickChoices() {
    const y = thisLunarYear();
    const out = ((window.TOPICS && window.TOPICS.topics) || []).map((t) => ({ key: 'y:' + t.id, icon: TOPIC_ICON[t.id] || '✨', label: '今年' + t.title, sub: y + ' 流年' }));
    out.push({ key: 'n:career', icon: '💼', label: '適合什麼工作', sub: '本命官祿與命宮' });
    ((window.NATAL_TOPICS && window.NATAL_TOPICS.topics) || []).forEach((t) => out.push({ key: 'n:' + t.id, icon: TOPIC_ICON[t.id] || '✨', label: t.title, sub: '本命' }));
    out.push({ key: 'today', icon: '☀️', label: '今天宜忌', sub: '流日四化' });
    return out;
  }
  function quickKeys() {
    const q = prefs().quickButtons;
    return Array.isArray(q) && q.length === 4 && q.every((k) => typeof k === 'string') ? q : QUICK_DEFAULT;
  }
  function runQuick(key) {
    const y = thisLunarYear();
    if (key === 'today') openToday();
    else if (key === 'n:career') openCareer();
    else if (key.startsWith('n:')) openNatal(key.slice(2));
    else if (key.startsWith('y:')) {
      state.topicScope = '流年';
      if (String($('year').value) !== String(y)) { $('year').value = String(y); submit(); }
      openTopic(key.slice(2));
    }
  }

  function renderQuick() {
    const box = $('quick');
    if (!box) return;
    if (prefs().quickBar === false || !state.chart) { box.innerHTML = ''; return; }
    const choices = {};
    quickChoices().forEach((c) => { choices[c.key] = c; });
    box.innerHTML = quickKeys().map((k) => {
      const c = choices[k] || { icon: '✨', label: k, sub: '' };
      return '<button type="button" class="qbtn" data-q="' + escHtml(k) + '" data-qk="' + escHtml(QUICK_ALIAS[k] || k) + '"><span>' + c.icon + '</span><b>' +
        escHtml(c.label) + '</b><small>' + escHtml(c.sub) + '</small></button>';
    }).join('') + '<button type="button" class="qhide" data-q="hide" title="收起（可在門派與盤面設定打開）">×</button>';
    box.onclick = (e) => {
      const t = e && e.target && e.target.closest ? e.target.closest('[data-q]') : null;
      if (!t) return;
      const k = t.dataset.q;
      if (k === 'hide') { setPrefs({ quickBar: false }); $('hint').textContent = '已收起首頁四個問題，可在「門派與盤面設定」重新打開'; return; }
      // 舊版按鈕代碼（love、wealth、career）仍可用
      runQuick({ love: 'y:love', wealth: 'y:wealth', career: 'n:career' }[k] || k);
    };
  }

  /** 教材整理頁（適合什麼工作、本命主題共用） */
  function openFit(title, intro, fit) {
    const color = { '大耕': '#9c2b23', '簡少年': '#14508c', '吳明光': '#2e7d32', '格局': '#8e44ad' };
    let html = '<h2>' + escHtml(title) + '</h2><p class="meta">' + escHtml(intro) + '</p>';
    if (fit.keywords.length) html += '<p>' + fit.keywords.map((k) => '<span class="pill kw">' + escHtml(k) + '</span>').join(' ') + '</p>';
    fit.sections.forEach((s) => {
      html += '<h3>' + escHtml(s.title) + '</h3><p class="meta">' + escHtml(s.lead) + '</p>';
      if (!s.items.length) html += '<p>教材裡沒有對應的說法。</p>';
      s.items.forEach((it) => {
        html += '<div class="tch"><span class="k" style="color:' + (color[it.teacher] || '#8a6d3b') + '">' + escHtml(it.teacher + '・' + it.title) + '</span>' +
          '<span class="v">' + escHtml(it.text) + '</span>' + (it.teacher === '格局' ? '' : srcHtml(it.source, it.teacher)) + '</div>';
      });
    });
    showSheet(html);
  }

  function openCareer() {
    if (!state.chart || !window.ZiweiCareer) return;
    if (!teachersReady()) { loadTeachers().then(openCareer); return; }
    const fit = window.ZiweiCareer.careerFit(state.chart, byId, teachEntries());
    openFit('💼 適合什麼工作', '依本命盤的官祿宮（工作舞台）、命宮（做事風格）與生年四化，列出三位老師教材裡的說法。流年的工作運勢請看「事業」主題報告。', fit);
  }

  /** 本命主題：個性與天賦、婚姻型態、財富格局、健康體質、六親緣分 */
  function openNatal(id) {
    if (!state.chart || !window.ZiweiNatal || !window.NATAL_TOPICS) return;
    if (!teachersReady()) { loadTeachers().then(() => openNatal(id)); return; }
    const t = window.ZiweiNatal.natalTopic(state.chart, id, window.NATAL_TOPICS, byId, teachEntries(), effectivePatterns());
    openFit((TOPIC_ICON[id] || '🧭') + ' ' + t.title, t.question + '　' + t.intro, t);
  }

  function openNatalMenu() {
    if (!state.chart || !window.NATAL_TOPICS) return;
    const list = [{ id: 'career', title: '工作方向', question: '適合什麼工作？' }].concat(window.NATAL_TOPICS.topics);
    showSheet('<h2>🧭 本命主題</h2><p class="meta">看一生的傾向：只整理三位老師教材原文與本盤命中的格局。某一年的運勢請看主題列的流年主題。</p>' +
      list.map((t) => '<button type="button" class="tool" data-act="natal" data-v="' + escHtml(t.id) + '"><b>' + (TOPIC_ICON[t.id] || '💼') + ' ' +
        escHtml(t.title) + '</b><small>' + escHtml(t.question) + '</small></button>').join(''));
    state.sheetAct = (d) => { if (d.act === 'natal') { state.sheetAct = null; if (d.v === 'career') openCareer(); else openNatal(d.v); } };
  }

  const ALM = () => window.ZiweiAlmanac;
  function readyAlmanac(isOpen, rerender) {
    const A = ALM();
    if (!A) return null;
    if (A.ready()) return A;
    A.fetchTable().then(() => { if (isOpen()) rerender(); }).catch(() => {});
    return null;
  }

  function openToday() {
    const chart = state.chart;
    if (!chart || !DLY) return;
    const now = new Date();
    const [y, m, d] = [now.getFullYear(), now.getMonth() + 1, now.getDate()];
    const b = DLY.brief(chart, y, m, d);
    const alm = readyAlmanac(() => !!$('tdFlow'), openToday);
    const a = alm ? alm.day(y, m, d) : null;
    const almHtml = a ? '<p class="alm" id="tdAlmanac">農民曆：' + escHtml(a.summary) + '<br><span class="alm-yi">宜：' +
      escHtml(a.yi.join('、')) + '</span><br><span class="alm-ji">忌：' + escHtml(a.ji.join('、')) + '</span></p>' : '';
    const totals = new Array(12).fill(0);
    window.Zeri.EVENTS.forEach((ev) => window.Zeri.day(chart, ev.key, y, m, d).hours.forEach((h) => { totals[h.hourZhi] += h.score; }));
    const best = [...Array(12).keys()].sort((a, c) => (totals[a] !== totals[c] ? totals[c] - totals[a] : a - c)).slice(0, 3).filter((z) => totals[z] > 0);
    showSheet('<h2>☀️ 今天宜忌　' + escHtml(b.title) + '</h2><p>' + escHtml(b.body).replace(/\n/g, '<br>') + '</p>' + almHtml +
      '<p>較好的時辰：' + (best.length ? best.map((z) => window.Zeri.hourText(z)).join('、') : '今天各時辰都平平') + '</p>' +
      '<p class="meta">與擇日同一套評分（流日四化落入九種事項的相關宮位），僅供參考。</p>' +
      '<div class="row"><button type="button" class="go" id="tdFlow">看今天的流日盤</button><button type="button" id="tdZeri">擇日</button><button type="button" id="tdDaily">每天提醒我</button></div>');
    $('tdFlow').onclick = () => {
      $('year').value = String(b.lunar.year);
      submit();
      closeSheet();
      openFlow({ month: b.lunar.month, leap: b.lunar.isLeap, day: b.lunar.day });
    };
    $('tdZeri').onclick = () => { closeSheet(); openZeri(); };
    $('tdDaily').onclick = () => { closeSheet(); openDaily(); };
  }

  // ---------------------------------------------------------- 盤面縮放（＋－鈕；手機也可直接用瀏覽器雙指縮放）
  function setBoardZoom(s) {
    s = Math.max(1, Math.min(3, s));
    state.zoom = s;
    const g = $('grid');
    const w = $('gridWrap');
    if (g && g.style) {
      g.style.transformOrigin = '0 0';
      g.style.transform = s > 1.001 ? 'scale(' + s + ')' : '';
    }
    const margin = prefs().showDirections ? 36 : 20;
    if (w && w.style && g) w.style.height = s > 1.001 && g.offsetHeight ? Math.round((g.offsetHeight + margin) * s) + 'px' : '';
    if ($('zoomBar')) {
      const an = state.anno;
      const canRp = an && AN && AN.visibleStrokes(an.strokes, an.layers).length > 0;
      $('zoomBar').innerHTML = (an && an.strokes.length && !an.editing
        ? (canRp || an.replay ? '<button type="button" data-z="annoReplay" title="' + (an.replay ? '結束回放' : '回放筆跡') + '">' +
            (an.replay ? '⏹ 結束回放' : '▶ 回放') + '</button>' : '') +
          '<button type="button" data-z="annoVis" title="' + (an.visible ? '隱藏筆跡（分享圖也不帶）' : '顯示筆跡') + '">' +
          (an.visible ? '🙈 隱藏筆跡' : '👁 顯示筆跡') + '</button>' : '') +
        '<button type="button" data-z="draw" class="zdraw' + (an && an.editing ? ' on' : '') + '" title="畫筆標註">' + (an && an.editing ? '✎ 結束畫筆' : '✎ 畫筆') + '</button>' +
        '<button type="button" data-z="full" title="全螢幕看盤">⛶ 全螢幕</button>' + (s > 1.001 ? '<button type="button" data-z="0" title="還原大小">⟲ ' + Math.round(s * 100) + '%</button>' : '') +
        '<button type="button" data-z="-" title="縮小"' + (s > 1.001 ? '' : ' disabled') + '>－</button>' +
        '<button type="button" data-z="+" title="放大"' + (s < 2.999 ? '' : ' disabled') + '>＋</button>';
    }
  }

  // ---------------------------------------------------------- 雙人看盤（同 App dual_chart_ui.dart）
  // 兩張完整命盤並排（寬螢幕左右、手機上下）；流運同步時兩盤看同一個農曆年；可左右對調、各自換人、切換八字資訊
  const dualLabel = (r) => (r && String(r.name || '').trim()) || (r ? r.date + ' ' + (r.time || '') : '');

  // ---------------------------------------------------------- 合盤與關係擴充（同 App relation_ui.dart；引擎 relation.js）
  const REL = window.ZiweiRelation;
  const REL_PREMISE = '合盤前提：彼此有密切互動才成立（簡少年 Ch21、吳明光第 21 與 25 節）。';
  const HUA_CLS = { 祿: 'lu', 權: 'quan', 科: 'ke', 忌: 'ji' };
  /** 「化祿(天梁)→福德」，忌加「（沖X）」；星不在盤上為「—」 */
  const hitText = (h) => '化' + h.hua + '(' + h.star + ')→' + (h.toPalace ? pn(h.toPalace) : '—') + (h.clashPalace ? '（沖' + pn(h.clashPalace) + '）' : '');
  function flySourceText(s) {
    if (s.kind === 'taisui') return '生年（' + s.level + '柱 ' + s.gan + s.zhi + '）';
    if (s.layer === '本命') return '本命' + pn(s.palace) + '（' + s.gan + s.zhi + '）';
    return (s.year || '') + s.layer + pn(s.palace) + '＝本命' + pn(s.natalPalace) + '（' + s.gan + s.zhi + '）';
  }
  function crossSummary(r, src, dst) {
    const land = '地支落' + dst + pn(r.landPalace) + (r.landStars.length ? '（' + r.landStars.join('') + '）' : '（空宮）');
    const period = r.periodHits.length ? '；流年四化：' + r.periodHits.map(hitText).join('、') : '';
    return src + ' ' + flySourceText(r.source) + ' → ' + dst + '：' + land + '；' + r.hits.map(hitText).join('、') + period;
  }
  /** 盤面標記小牌（雙人看盤、人物入盤共用；同 App BoardMarkChips） */
  function marksHtml(ms, maxPeople) {
    if (!ms || !ms.length) return '';
    const mp = maxPeople || 3;
    const people = ms.filter((m) => m.kind === 'person');
    const shown = people.length > mp + 1 ? people.slice(0, mp) : people;
    return '<span class="dmarks">' + ms.map((m) => {
      if (m.kind === 'land') return '<i class="mk-land">' + escHtml(m.text) + '落</i>';
      if (m.kind === 'hua') return '<i class="mk-hua ' + HUA_CLS[m.hua] + '">' + escHtml(m.who + m.hua) + '</i>';
      if (m.kind === 'clash') return '<i class="mk-clash">' + escHtml(m.who) + '沖</i>';
      return '';
    }).join('') + shown.map((m) => '<i class="mk-person">' + escHtml(Array.from(m.text).slice(0, 3).join('')) + '</i>').join('') +
      (people.length > mp + 1 ? '<i class="mk-more">+' + (people.length - mp) + '</i>' : '') + '</span>';
  }
  /** 命盤庫紀錄 → 成員；關係類型依「關係」欄位 */
  function relMember(rec) {
    let chart = null;
    try { chart = chartOfInput(rec); } catch (e) { chart = null; }
    return chart ? { id: REL.memberKey(rec), label: dualLabel(rec), chart, type: REL.relationTypeOf(rec) } : null;
  }
  /** 目前命盤當成員（鍵與命盤庫紀錄相同） */
  function meMember() {
    const saved = savedEntry();
    const input = { date: $('date').value, time: $('time').value, gender: $('gender').value };
    return { id: REL.memberKey(saved || input), label: (saved && saved.name) || '目前命盤', chart: state.chart };
  }
  function relSettings() { return (readAppExtra().settings || {}); }
  function saveRelSettings(patch) {
    const ex = readAppExtra();
    ex.settings = Object.assign({}, ex.settings || {}, patch);
    writeAppExtra(ex);
  }

  /** 雙人看盤「飛入對方」：來源邊的選取宮位（或生年）飛進另一邊 */
  function dualCross() {
    const d = state.dual;
    if (!d || !d.fly || d.flySrc == null || !REL) return null;
    const src = d.sides[d.flySrc], dst = d.sides[1 - d.flySrc];
    if (!src || !dst) return null;
    if (d.taisui === d.flySrc) return REL.taisuiInto(src.chart, dst.chart);
    const sel = d.sel[d.flySrc];
    return sel == null ? null : REL.crossFrom(src.chart, dst.chart, { palace: src.chart.palaces[sel].name });
  }
  function dualMarks(side) {
    const d = state.dual, r = dualCross();
    if (!r || d.flySrc === side) return [];
    return REL.marksOf(r, d.flySrc === 0 ? 'A' : 'B');
  }
  function dualFlySummary() {
    const d = state.dual;
    if (!d.fly) return '';
    const r = dualCross();
    if (!r) return '<p class="meta dsum">點任一張盤的宮位（或按「生年」），另一張盤會標出地支落點（落）、四化落點與忌沖。</p>';
    let extra = '';
    if (r.source.kind !== 'taisui') {
      const ov = dualOverlay(d.sides[d.flySrc].chart, d.years[d.flySrc]);
      if (ov) extra = '・大限' + pn(ov.decade.names[r.source.index]) + '・流年' + pn(ov.annual.names[r.source.index]);
    }
    return '<p class="dsum" data-dual-summary="1">' + escHtml(crossSummary(r, d.flySrc === 0 ? 'A' : 'B', d.flySrc === 0 ? 'B' : 'A') + extra) + '</p>';
  }

  /** 從命盤庫多選的 HTML（搜尋、勾選、全選結果、加入）；prefix 區分頁面 */
  function relPickerHtml(prefix, exclude, max) {
    const list = history().filter((r) => !exclude.has(REL.memberKey(r)));
    return '<details class="relpick"><summary>＋ 從命盤庫加入' + (max ? '（最多 ' + max + ' 人）' : '') + '</summary>' +
      '<input id="' + prefix + 'Q" placeholder="搜尋姓名、日期、分類、關係">' +
      '<div class="relpicklist">' + (list.length ? list.map((r) => {
        const k = REL.memberKey(r);
        const hay = [dualLabel(r), r.date, r.category || '', r.relationship || ''].join(' ');
        return '<label class="relpickrow" data-hay="' + escHtml(hay) + '"><input type="checkbox" class="' + prefix + 'Chk" value="' + escHtml(k) + '"> ' +
          escHtml(dualLabel(r)) + ' <small>' + escHtml(r.date + ' ' + (r.time || '') + ' ' + (r.gender || '') + (r.relationship ? '・' + r.relationship : '')) + '</small></label>';
      }).join('') : '<p class="meta">命盤庫沒有可加入的命盤；先在主畫面儲存命盤。</p>') + '</div>' +
      '<button type="button" class="mini" id="' + prefix + 'All">全選結果</button> <button type="button" class="go" id="' + prefix + 'Add">加入勾選</button></details>';
  }
  /** 綁定挑選器：搜尋過濾、全選、加入（回傳勾選的紀錄） */
  function bindRelPicker(prefix, onAdd, max) {
    const rows = () => Array.from(document.querySelectorAll('.relpickrow'));
    if ($(prefix + 'Q')) $(prefix + 'Q').oninput = () => {
      const q = $(prefix + 'Q').value.trim();
      rows().forEach((r) => { r.style.display = !q || (r.dataset.hay || '').includes(q) ? '' : 'none'; });
    };
    if ($(prefix + 'All')) $(prefix + 'All').onclick = () => {
      let n = 0;
      rows().forEach((r) => {
        const c = r.querySelector('input');
        if (r.style.display !== 'none' && c && (!max || n < max)) { c.checked = true; n++; }
      });
    };
    if ($(prefix + 'Add')) $(prefix + 'Add').onclick = () => {
      const keys = Array.from(document.querySelectorAll('.' + prefix + 'Chk')).filter((c) => c.checked).map((c) => c.value);
      const recs = history().filter((r) => keys.includes(REL.memberKey(r)));
      onAdd(max ? recs.slice(0, max) : recs);
    };
  }

  /** 宮位飛入：某人的某一宮（或生年）對多位對象；反查誰飛入某人的某一宮（同 App CrossFlyPage） */
  function openCrossFly() {
    if (!state.chart || !REL) return;
    const me = meMember();
    const y0 = state.ov ? state.ov.year : thisLunarYear();
    const keys = Array.isArray(relSettings().relationCrossTargets) ? relSettings().relationCrossTargets.map(String) : [];
    const targets = [];
    keys.forEach((k) => {
      const r = history().find((x) => REL.memberKey(x) === k);
      const m = r ? relMember(r) : null;
      if (m && m.id !== me.id) targets.push(m);
    });
    const st = state.cf = { tab: 'fwd', src: me, palace: '命宮', layer: '本命', year: y0, target: me.id, inPalace: '命宮', huas: ['祿', '忌'] };
    const saveTargets = () => saveRelSettings({ relationCrossTargets: targets.map((t) => t.id) });
    const all = () => [...(st.src.id !== me.id ? [st.src] : []), me, ...targets.filter((t) => t.id !== st.src.id)];
    const opt = (v, cur, text) => '<option value="' + escHtml(v) + '"' + (v === cur ? ' selected' : '') + '>' + escHtml(text) + '</option>';
    const yearCtl = () => '<span class="dstep"><button type="button" class="mini" id="cfPrev">‹</button><b id="cfYear">' + st.year + '</b><button type="button" class="mini" id="cfNext">›</button></span>';
    const hitLine = (h) => '<div class="' + (h.key ? 'relkey' : '') + '">' + escHtml(hitText(h)) + '</div>';
    const render = () => {
      let html = '<h2>宮位飛入</h2><div class="synform"><button type="button" class="pchip' + (st.tab === 'fwd' ? ' on' : '') + '" id="cfTabF">正查：飛入誰</button>' +
        '<button type="button" class="pchip' + (st.tab === 'back' ? ' on' : '') + '" id="cfTabB">反查：誰飛入</button></div>';
      const layerSel = (id) => '<label>' + (id === 'cfLayer' ? '層' : '來源層') + ' <select id="' + id + '">' + REL.LAYERS.map((l) => opt(l, st.layer, l)).join('') + '</select></label>';
      if (st.tab === 'fwd') {
        const rows = REL.crossTable(st.src.chart, all().filter((m) => m.id !== st.src.id), { palace: st.palace, layer: st.layer, year: st.year });
        html += '<div class="synform"><span>來源：<b>' + escHtml(st.src.label) + '</b></span>' +
          '<select id="cfSrc">' + opt('', '', '換來源…') + history().map((r, i) => opt(String(i), '', dualLabel(r) + '（' + r.date + '）')).join('') + '</select>' +
          (st.src.id !== me.id ? '<button type="button" class="mini" id="cfSrcMe">改回目前命盤</button>' : '') + '</div>' +
          '<div class="synform"><label>宮位 <select id="cfPalace">' + opt('生年', st.palace, '生年（太歲入卦）') + Z.PALACE_NAMES.map((n) => opt(n, st.palace, pn(n))).join('') + '</select></label>' +
          (st.palace !== '生年' ? layerSel('cfLayer') + (st.layer !== '本命' ? yearCtl() : '') : '') + '</div>' +
          '<div class="synform">對象：' + targets.map((t, i) => '<span class="pill">' + escHtml(t.label) + ' <button type="button" class="mini cf-rm" data-i="' + i + '">✕</button></span>').join(' ') + '</div>' +
          relPickerHtml('cf', new Set([me.id, ...targets.map((t) => t.id)])) +
          '<p class="meta">' + REL_PREMISE + '粗體＝落在該對象關係類型看重的宮位（關係類型依命盤庫的「關係」欄位）。</p>';
        html += rows.length ? rows.map((row) => {
          const ty = REL.typeOf(row.type), r = row.result;
          return '<div class="rec relrow" data-cf-row="' + escHtml(row.id) + '" style="flex-direction:column;align-items:flex-start"><b>' + escHtml(row.label + '（' + ty.label + '）') + '</b>' +
            '<small class="meta">看重：' + ty.palaces.map(pn).join('、') + '</small>' +
            (r ? '<div class="' + (r.landKey ? 'relkey' : '') + '">地支落對方' + pn(r.landPalace) + (r.landStars.length ? '（' + r.landStars.join('') + '）' : '（空宮）') + '</div>' +
              r.hits.map(hitLine).join('') + (r.periodHits.length ? '<small class="meta">流年四化：</small>' + r.periodHits.map(hitLine).join('') : '')
              : '<div>' + (st.layer === '本命' ? '找不到這一宮' : st.year + ' 年不在' + escHtml(st.src.label) + '的大限範圍內（或尚未出生）') + '</div>') + '</div>';
        }).join('') : '<p class="meta">先加入對象（從命盤庫選，可多選）。</p>';
      } else {
        const members = all();
        if (!members.some((m) => m.id === st.target)) st.target = me.id;
        const list = REL.incoming(members, st.target, st.inPalace, { huas: REL.HUA.filter((h) => st.huas.includes(h)), layer: st.layer, year: st.year });
        html += '<div class="synform"><label>誰的 <select id="cfTarget">' + members.map((m) => opt(m.id, st.target, m.label)).join('') + '</select></label>' +
          '<label>宮位 <select id="cfIn">' + Z.PALACE_NAMES.map((n) => opt(n, st.inPalace, pn(n))).join('') + '</select></label>' +
          layerSel('cfLayerB') + (st.layer !== '本命' ? yearCtl() : '') + '</div>' +
          '<div class="synform">' + REL.HUA.map((h) => '<button type="button" class="pchip cf-hua' + (st.huas.includes(h) ? ' on' : '') + '" data-h="' + h + '">化' + h + '</button>').join('') + '</div>' +
          '<p class="meta">列出其他人的生年與十二宮宮干，化星進入（或化忌沖）這一宮的情形。成員＝目前命盤與正查頁的對象。</p>';
        if (members.length < 2) html += '<p class="meta">先在「正查」加入對象。</p>';
        else if (!list.length) html += '<p class="meta">沒有人的化星進入或沖這一宮。</p>';
        else {
          const by = {};
          list.forEach((x) => { (by[x.label] = by[x.label] || []).push(x); });
          html += Object.keys(by).map((k) => '<div class="rec" data-cf-back="' + escHtml(k) + '" style="flex-direction:column;align-items:flex-start"><b>' + escHtml(k) + '</b>' +
            by[k].map((x) => '<div>' + escHtml(flySourceText(x.source) + '：' + hitText(x.hit)) + (x.via === 'clash' ? '　← 沖' : '') + '</div>').join('') + '</div>').join('');
        }
      }
      showSheet(html);
      const on = (id, ev, fn) => { if ($(id)) $(id)[ev] = fn; };
      on('cfTabF', 'onclick', () => { st.tab = 'fwd'; render(); });
      on('cfTabB', 'onclick', () => { st.tab = 'back'; render(); });
      on('cfPalace', 'onchange', () => { st.palace = $('cfPalace').value; render(); });
      on('cfLayer', 'onchange', () => { st.layer = $('cfLayer').value; render(); });
      on('cfLayerB', 'onchange', () => { st.layer = $('cfLayerB').value; render(); });
      on('cfPrev', 'onclick', () => { st.year--; render(); });
      on('cfNext', 'onclick', () => { st.year++; render(); });
      on('cfTarget', 'onchange', () => { st.target = $('cfTarget').value; render(); });
      on('cfIn', 'onchange', () => { st.inPalace = $('cfIn').value; render(); });
      on('cfSrcMe', 'onclick', () => { st.src = me; render(); });
      on('cfSrc', 'onchange', () => {
        const r = history()[+$('cfSrc').value];
        const m = r ? relMember(r) : null;
        if (m) { st.src = m; render(); }
      });
      document.querySelectorAll('.cf-rm').forEach((b) => { b.onclick = () => { targets.splice(+b.dataset.i, 1); saveTargets(); render(); }; });
      document.querySelectorAll('.cf-hua').forEach((b) => {
        b.onclick = () => {
          const h = b.dataset.h;
          st.huas = st.huas.includes(h) ? st.huas.filter((x) => x !== h) : [...st.huas, h];
          render();
        };
      });
      bindRelPicker('cf', (recs) => {
        recs.forEach((r) => { const m = relMember(r); if (m && m.id !== me.id && !targets.some((t) => t.id === m.id)) targets.push(m); });
        saveTargets();
        render();
      });
    };
    st.render = render;
    render();
  }

  // ---------------------------------------------------------- 關係判讀（同 App RelationReportCard；0.58.0）
  const fmtNum = (v) => String(v);
  const verdictStyle = (v) => {
    const c = /良好|成就/.test(v) ? 'var(--h-lu, #1e8449)' : /負面|消耗/.test(v) ? 'var(--h-ji, #c0392b)' : 'var(--h-ke, #1f5fa8)';
    return 'color:' + c + ';border:1px solid ' + c + ';border-radius:8px;padding:0 5px;font-size:11px;font-weight:600;margin-left:4px';
  };
  function traitRadarSvg(traits) {
    const W = 220, H = 200, cx = W / 2, cy = H / 2 + 6, R = Math.min(W, H) / 2 - 22;
    const pt = (k, v) => {
      const ang = -Math.PI / 2 + k * 2 * Math.PI / 5, rr = R * (v + 2) / 4;
      return [cx + Math.cos(ang) * rr, cy + Math.sin(ang) * rr];
    };
    const poly = (vals) => REL.TRAIT_AXES.map((a, k) => pt(k, vals[a.id]).map((x) => x.toFixed(1)).join(',')).join(' ');
    const ring = (lv) => REL.TRAIT_AXES.map((a, k) => pt(k, lv).map((x) => x.toFixed(1)).join(',')).join(' ');
    let svg = '<svg class="rradar" viewBox="0 0 ' + W + ' ' + H + '" width="' + W + '" height="' + H + '">';
    [-2, 0, 2].forEach((lv) => { svg += '<polygon points="' + ring(lv) + '" fill="none" stroke="var(--line, #ccc)" stroke-width="0.8"/>'; });
    REL.TRAIT_AXES.forEach((a, k) => {
      const [x, y] = pt(k, 2), [tx, ty] = pt(k, 2.9);
      svg += '<line x1="' + cx + '" y1="' + cy + '" x2="' + x.toFixed(1) + '" y2="' + y.toFixed(1) + '" stroke="var(--line, #ccc)" stroke-width="0.8"/>' +
        '<text x="' + tx.toFixed(1) + '" y="' + ty.toFixed(1) + '" font-size="9" text-anchor="middle" fill="currentColor">' + a.label +
        '<tspan x="' + tx.toFixed(1) + '" dy="10">' + a.neg + '↔' + a.pos + '</tspan></text>';
    });
    svg += '<polygon points="' + poly(traits.a.values) + '" fill="var(--l-d, #1e8449)" fill-opacity="0.18" stroke="var(--l-d, #1e8449)" stroke-width="1.6"/>';
    svg += '<polygon points="' + poly(traits.b.values) + '" fill="var(--l-a, #1f5fa8)" fill-opacity="0.18" stroke="var(--l-a, #1f5fa8)" stroke-width="1.6"/>';
    return svg + '</svg>';
  }
  function relDirectionHtml(dir, title) {
    const itemText = (it) => it.what + (it.star ? '(' + it.star + ')' : '') + ' ' + it.rel + '（' + (it.weight > 0 ? '+' : '') + fmtNum(it.weight) + '）';
    return '<details class="rrdir"><summary><b>' + escHtml(title) + '</b><span style="' + verdictStyle(dir.verdict) + '">' + dir.verdict + '</span>' +
      ' <small class="meta">良好 ' + dir.good + '、負面 ' + dir.bad + '／共 ' + dir.total + ' 宮</small></summary>' +
      dir.sources.map((src) => '<div class="rrsrc"><b>' + escHtml(flySourceText(src.source)) + '</b>' +
        src.targets.map((g) => '<div class="rrtgt"><div><b>' + pn(g.target) + '</b><span style="' + verdictStyle(g.verdict) + '">' + g.verdict + '</span>' +
          ' <small class="meta">底子' + g.base.level + '</small></div>' +
          '<div>' + (g.items.length ? g.items.map((it) => escHtml(itemText(it))).join('、') : '沒有項目落入、沖照、暗合、三合或夾這一宮') + '</div>' +
          '<small class="meta">' + escHtml([...g.base.info, ...(g.base.good.length ? ['吉：' + g.base.good.join('、')] : []), ...(g.base.bad.length ? ['凶：' + g.base.bad.join('、')] : [])].join('；')) + '</small></div>').join('') +
        '</div>').join('') + '</details>';
  }
  /** 關係判讀 HTML（prefix 區分合盤頁與雙人看盤）；回傳 { html, report } */
  function relationReportHtml(me, other, otherLabel, type, year, prefix) {
    const r = REL.relationReport(me, other, type, year != null ? { year } : {});
    const t = REL.typeOf(type), sys = r.systems, aff = r.affinity;
    let h = '<div class="rreport" data-rr="' + prefix + '"><h3>關係判讀</h3>' +
      '<label class="meta">' + escHtml(otherLabel) + '是你的：<select id="' + prefix + 'Type">' +
      REL.RELATION_TYPES.map((x) => '<option value="' + x.id + '"' + (x.id === type ? ' selected' : '') + '>' + x.label + '</option>').join('') + '</select></label>' +
      ' <button type="button" class="mini" id="' + prefix + 'Copy">複製判讀文字</button>' +
      '<p class="meta">看重的宮位：' + t.palaces.map(pn).join('、') + '（' + t.source + '）</p>' +
      '<h4>星系格</h4><p data-rr-systems="1"><b>你 ' + sys.me.name + '（' + sys.me.family + '）↔ ' + escHtml(otherLabel) + ' ' + sys.other.name + '（' + sys.other.family + '）</b><br>' + escHtml(sys.note) + '</p>' +
      '<h4>互動判斷</h4><p>整體：<b data-rr-balance="1">' + r.balance + '</b></p>' +
      relDirectionHtml(r.toMe, otherLabel + '帶給你') + relDirectionHtml(r.toOther, '你帶給' + otherLabel) +
      '<p class="meta">看對方的生年與宮干帶來的四化、祿存、羊陀、魁鉞，和你的目標宮位是入、沖、照、暗合、三合還是夾，再加上目標宮本身的底子。權重為程式整理。</p>' +
      '<h4>官非與小人提醒（' + r.alerts.length + '）</h4>' +
      (r.alerts.length ? r.alerts.map((a) => '<div class="rralert" data-rr-alert="' + a.dir + '-' + a.kind + '-' + a.at + '"><b style="color:var(--h-ji, #c0392b)">[' + a.kind + '｜' + a.cause + ']</b> ' +
        escHtml(a.text) + ' <small class="meta">' + escHtml(a.source) + '</small></div>').join('') +
        '<p class="meta">官非指約定的破壞，不一定是訴訟（大耕初階班 p75）；小人判斷很主觀，帶災講的是結果，不一定是對方有意（大耕進階班 p28、吳明光第 25 節）。</p>'
        : '<p class="meta">沒有疊加到需要提醒的跡象。</p>') +
      '<h4>緣分判斷：' + aff.pattern + '</h4>' +
      (aff.checks.filter((c) => c.hit).map((c) => '<div>・' + escHtml(c.label + '（' + c.detail + '；' + c.source + (c.extended ? '，延伸' : '') + '）') + '</div>').join('') || '<p class="meta">各項檢查都沒有命中。</p>') +
      aff.links.map((l) => '<div style="font-size:12px">・' + escHtml(crossSummary(l, otherLabel, '你')) + '</div>').join('') +
      '<p class="meta">' + escHtml(aff.note) + '</p>';
    r.details.forEach((d) => {
      h += '<h4>' + escHtml(d.title) + '</h4>' + d.lines.map((x) => '<div>・' + escHtml(x) + '</div>').join('') + '<p class="meta">' + escHtml(d.source) + '</p>';
    });
    const tr = r.traits;
    h += '<h4>性格對照（五軸）</h4><!--raw--><div style="text-align:center" data-rr-radar="1">' + traitRadarSvg(tr) + '</div><!--/raw-->' +
      '<p class="meta" style="text-align:center"><span style="color:var(--l-d, #1e8449)">■</span> 你　<span style="color:var(--l-a, #1f5fa8)">■</span> ' + escHtml(otherLabel) + '</p>' +
      tr.diffs.map((d) => '<div' + (d.tip ? ' style="font-weight:600"' : '') + '>' + REL.TRAIT_AXES.find((a) => a.id === d.axis).label + '：你 ' + fmtNum(d.a) + '／' + escHtml(otherLabel) + ' ' + fmtNum(d.b) +
        '（' + d.level + '）' + (d.tip ? ' ' + escHtml(d.tip) : '') + '</div>').join('') +
      '<p class="meta">依據：你 ' + escHtml(tr.a.basis.join('、')) + '；' + escHtml(otherLabel) + ' ' + escHtml(tr.b.basis.join('、')) +
      '。五軸分數是程式依大耕入門班星性關鍵詞整理的傾向，不是老師的定義；沒有算入四化、煞星與亮度。</p>';
    if (t.expect) {
      const mains = (c, i) => { const own = c.palaces[i].stars.filter((x) => MAIN.has(x)); return own.length ? own : c.palaces[Z.opposite(i)].stars.filter((x) => MAIN.has(x)); };
      const ei = me.palaces.findIndex((p) => p.name === t.expect);
      const hit = aff.checks.find((c) => c.method === '星系合婚' && c.dir === 'me→other');
      h += '<h4>期待對照：你的' + pn(t.expect) + '宮 ↔ ' + escHtml(otherLabel) + '的命宮</h4>' +
        mains(me, ei).map((st) => { const e = starEntry(st, t.expect); return '<div>你期待（' + st + '在' + pn(t.expect) + '宮）：' + escHtml(e ? e.summary : '—') + '</div>'; }).join('') +
        mains(other, other.mingIndex).map((st) => { const e = natureEntry(st); return '<div>' + escHtml(otherLabel) + '實際（命宮' + st + '）：' + escHtml(e ? e.summary : '—') + '</div>'; }).join('') +
        (hit ? '<div><b>' + escHtml(hit.hit ? '星系合婚：' + hit.label + '（' + hit.source + (hit.extended ? '，延伸' : '') + '）' : '星系合婚：沒有對上（' + hit.detail + '）') + '</b></div>' : '') +
        '<p class="meta">原句：大耕入門班主星入十二宮（p71–84）與星性（p38–55）。</p>';
    }
    h += '<p class="meta">' + escHtml(r.premise) + '</p></div>';
    return { html: ptext(h), report: r };
  }
  /** 放進容器並綁定類型切換與複製；onType 回報目前類型 */
  function mountRelationReport(boxId, prefix, me, other, otherLabel, type, year, onType) {
    const box = $(boxId);
    if (!box || !REL) return;
    const { html, report } = relationReportHtml(me, other, otherLabel, type, year, prefix);
    box.innerHTML = html;
    if ($(prefix + 'Type')) $(prefix + 'Type').onchange = () => {
      const t = $(prefix + 'Type').value;
      if (onType) onType(t);
      mountRelationReport(boxId, prefix, me, other, otherLabel, t, year, onType);
    };
    if ($(prefix + 'Copy')) $(prefix + 'Copy').onclick = () => {
      const text = PR ? PR.palaceText(REL.reportLines(report).join('\n')) : REL.reportLines(report).join('\n');
      try { navigator.clipboard.writeText(text); $('hint').textContent = '已複製關係判讀'; } catch (e) { /* 無剪貼簿 */ }
    };
  }

  const PEOPLE_MAX = 12;
  /** 人物入盤：命盤庫的人依太歲入卦落在目前命盤（同 App PeopleBoardPage） */
  function openPeopleBoard() {
    if (!state.chart || !REL) return;
    const me = meMember();
    const saved = savedEntry();
    const y0 = state.ov ? state.ov.year : thisLunarYear();
    const allMap = relSettings().relationPeople && typeof relSettings().relationPeople === 'object' ? relSettings().relationPeople : {};
    const people = [];
    (Array.isArray(allMap[me.id]) ? allMap[me.id] : []).forEach((k) => {
      const r = history().find((x) => REL.memberKey(x) === String(k));
      const m = r ? relMember(r) : null;
      if (m && people.length < PEOPLE_MAX) people.push(m);
    });
    const st = state.pb = { picked: null, reverse: false };
    const save = () => {
      const cur = relSettings().relationPeople && typeof relSettings().relationPeople === 'object' ? relSettings().relationPeople : {};
      saveRelSettings({ relationPeople: Object.assign({}, cur, { [me.id]: people.map((p) => p.id) }) });
    };
    const render = () => {
      const onBoard = REL.peopleOnBoard(state.chart, people);
      const sel = onBoard.find((p) => p.id === st.picked) || null;
      const marks = REL.personMarks(onBoard).concat(sel ? REL.marksOf(sel.result, '').filter((m) => m.kind !== 'land') : []);
      let html = '<h2>人物入盤</h2>' +
        boardGridHtml({ s: { name: me.label, chart: state.chart, record: saved || null }, year: y0, sel: sel ? sel.result.land : null, bazi: false, side: 0, act: 'people', marks }) +
        '<p class="meta">' + REL_PREMISE + '依簡少年 Ch21：先帶生肖（地支落在你的哪一宮），再帶天干（四化飛入你的盤）。點宮位或名字看細節。</p>' +
        '<div class="synform">' + onBoard.map((p) => '<span class="pill' + (st.picked === p.id ? ' on' : '') + '"><button type="button" class="mini pb-pick" data-id="' + escHtml(p.id) + '">' +
          escHtml(p.label + '・' + pn(p.result.landPalace)) + '</button><button type="button" class="mini pb-rm" data-id="' + escHtml(p.id) + '">✕</button></span>').join(' ') +
        '<button type="button" class="pchip' + (st.reverse ? ' on' : '') + '" id="pbRev">我在他們盤上</button></div>' +
        (people.length < PEOPLE_MAX ? relPickerHtml('pb', new Set([me.id, ...people.map((p) => p.id)]), PEOPLE_MAX - people.length) : '<p class="meta">已達 12 人上限。</p>');
      if (sel && !st.reverse) html += '<div class="rec" id="pbDetail">' + escHtml(crossSummary(sel.result, sel.label, '你')) + '</div>';
      if (st.reverse) html += people.map((m) => '<div class="rec" data-pb-rev="' + escHtml(m.id) + '">' + escHtml(crossSummary(REL.taisuiInto(state.chart, m.chart), me.label, m.label)) + '</div>').join('');
      if (!people.length) html += '<p class="meta">從命盤庫加入家人、伴侶或同事（最多 12 人）。</p>';
      showSheet(html);
      const sheet = $('sheetContent') || $('sheetBody');
      document.querySelectorAll('[data-people="cell"]').forEach((b) => {
        b.onclick = () => {
          const i = +b.dataset.i;
          const here = onBoard.filter((p) => p.result.land === i);
          if (!here.length) return;
          const at = here.findIndex((p) => p.id === st.picked);
          st.picked = here[(at + 1) % here.length].id;
          render();
        };
      });
      document.querySelectorAll('.pb-pick').forEach((b) => { b.onclick = () => { st.picked = st.picked === b.dataset.id ? null : b.dataset.id; render(); }; });
      document.querySelectorAll('.pb-rm').forEach((b) => {
        b.onclick = () => {
          const k = people.findIndex((p) => p.id === b.dataset.id);
          if (k >= 0) people.splice(k, 1);
          if (st.picked === b.dataset.id) st.picked = null;
          save();
          render();
        };
      });
      if ($('pbRev')) $('pbRev').onclick = () => { st.reverse = !st.reverse; render(); };
      bindRelPicker('pb', (recs) => {
        recs.forEach((r) => { const m = relMember(r); if (m && m.id !== me.id && people.length < PEOPLE_MAX && !people.some((p) => p.id === m.id)) people.push(m); });
        save();
        render();
      }, PEOPLE_MAX - people.length);
      return sheet;
    };
    st.render = render;
    st.people = people;
    render();
  }
  function dualOverlay(chart, year) {
    if (year == null || year < chart.lunar.year) return null;
    try { return Z.overlay(chart, year); } catch (e) { return null; }
  }
  function openDual(right, year) {
    if (!state.chart) return;
    const saved = savedEntry();
    const y = typeof year === 'number' ? year : (state.ov ? state.ov.year : thisLunarYear());
    state.dual = {
      sides: [{ name: (saved && saved.name) || '目前命盤', chart: state.chart, record: saved || null }, right || null],
      years: [y, y], sync: true, sel: [null, null], bazi: [false, false], today: y,
      fly: false, flySrc: null, taisui: null,
    };
    let el = $('dualView');
    if (!el || !el.classList || !document.body || el.parentNode !== document.body) {
      el = el || document.createElement('div');
      el.id = 'dualView';
      if (document.body && el.parentNode !== document.body) document.body.appendChild(el);
    }
    el.onclick = onDualClick;
    el.onchange = onDualChange;
    if (el.style) el.style.display = '';
    renderDual();
  }
  function closeDual() {
    state.dual = null;
    const el = $('dualView');
    if (el) { el.innerHTML = ''; if (el.style) el.style.display = 'none'; }
  }
  function dualSetYear(side, y) {
    const d = state.dual;
    if (d.sync) d.years = [y, y]; else d.years[side] = y;
    renderDual();
  }
  function onDualClick(e) {
    const b = e && e.target && e.target.closest ? e.target.closest('[data-dual]') : null;
    const d = state.dual;
    if (!b || !d) return;
    const side = +b.dataset.side || 0;
    switch (b.dataset.dual) {
      case 'close': closeDual(); return;
      case 'swap':
        d.sides.reverse(); d.years.reverse(); d.sel.reverse(); d.bazi.reverse();
        if (d.flySrc != null) d.flySrc = 1 - d.flySrc;
        if (d.taisui != null) d.taisui = 1 - d.taisui;
        break;
      case 'report':
        d.report = !d.report;
        break;
      case 'fly':
        d.fly = !d.fly;
        if (!d.fly) d.taisui = null;
        break;
      case 'taisui':
        d.taisui = d.taisui === side ? null : side;
        d.flySrc = side;
        break;
      case 'sync':
        d.sync = !d.sync;
        if (d.sync) d.years = [d.years[0], d.years[0]];
        break;
      case 'prev': dualSetYear(side, d.years[side] - 1); return;
      case 'next': dualSetYear(side, d.years[side] + 1); return;
      case 'today': dualSetYear(side, d.today); return;
      case 'bazi': d.bazi[side] = !d.bazi[side]; break;
      case 'cell': {
        const i = +b.dataset.i; d.sel[side] = d.sel[side] === i ? null : i;
        d.flySrc = side;
        if (d.taisui === side) d.taisui = null;
        break;
      }
      default: return;
    }
    renderDual();
  }
  function onDualChange(e) {
    const t = e && e.target;
    const d = state.dual;
    if (!t || !d || !t.dataset || t.dataset.dual !== 'pick') return;
    const side = +t.dataset.side || 0;
    const r = history()[+t.value];
    if (!r) return;
    let chart = null;
    try { chart = chartOfInput(r); } catch (err) { chart = null; }
    if (!chart) { $('hint').textContent = '這筆命盤資料不完整，無法排盤'; return; }
    d.sides[side] = { name: dualLabel(r), chart, record: r };
    d.sel[side] = null;
    if (d.taisui === side) d.taisui = null;
    if (side === 1) d.relType = null;
    renderDual();
  }
  function dualStepper(side) {
    const y = state.dual.years[side];
    const gz = Z.GAN[((y - 4) % 10 + 10) % 10] + Z.ZHI[((y - 4) % 12 + 12) % 12];
    return '<span class="dstep"><button type="button" class="mini" data-dual="prev" data-side="' + side + '" title="前一年">‹</button>' +
      '<b class="dyear" data-side="' + side + '">' + y + ' ' + gz + '</b>' +
      '<button type="button" class="mini" data-dual="next" data-side="' + side + '" title="後一年">›</button>' +
      '<button type="button" class="mini" data-dual="today" data-side="' + side + '">今年</button></span>';
  }
  function dualBoardHtml(side) {
    const d = state.dual;
    return boardGridHtml({ s: d.sides[side], year: d.years[side], sel: d.sel[side], bazi: d.bazi[side], side, act: 'dual', marks: dualMarks(side) });
  }
  /** 一張完整盤（雙人看盤、人物入盤共用）：o = { s, year, sel, bazi, side, act, marks } */
  function boardGridHtml(o) {
    const s = o.s, c = s.chart, year = o.year, side = o.side, act = o.act || 'dual', marks = o.marks || [];
    const ov = dualOverlay(c, year);
    const p0 = prefs(), hidden = PR.hiddenStarGroupsOf(p0), compact = densityOf(p0) === 'compact';
    const roles = {};
    if (o.sel != null) Z.influence(o.sel).forEach(([j, role]) => { roles[j] = role; });
    const badge = (st) => Z.huaOf(c, ov, st).map(([layer, mk]) => '<i class="hua ' + LAYER_CLASS[layer] + '">' + mk + '</i>').join('');
    const cells = c.palaces.map((p, i) => {
      const [col, row] = GRID[i];
      const mains = p.stars.filter((x) => MAIN.has(x));
      const aux = p.stars.filter((x) => !MAIN.has(x) && (!compact || COMPACT_AUX.has(x)) && !PR.starHidden(x, hidden, true));
      const hl = roles[i] ? ' ' + HL_CLASS[roles[i]] : '';
      const pm = marks.filter((m) => m.index === i);
      const landed = pm.some((m) => m.kind === 'land') ? ' landed' : '';
      return '<button type="button" class="dcell' + hl + landed + '" data-' + act + '="cell" data-side="' + side + '" data-i="' + i + '" style="grid-column:' + (col + 1) + ';grid-row:' + (row + 1) + '">' +
        '<span class="dtop"><small>' + (!o.noYear && p.decade ? p.decade[0] + '-' + p.decade[1] : '') + '</small><b>' + pn(p.name) + (i === c.shenIndex ? '・身' : '') + '</b></span>' +
        (aux.length ? '<span class="daux">' + aux.map((x) => x + badge(x)).join(' ') + '</span>' : '') + marksHtml(pm) +
        '<span class="dmain">' + (mains.length ? mains.map((x) => '<span class="star">' + x +
          (p.brightness && p.brightness[x] ? '<small class="br">' + escHtml(PR.displayName('brightness', p.brightness[x])) + '</small>' : '') + badge(x) + '</span>').join('')
          : '<span class="empty">空宮</span>') + '</span>' +
        '<span class="dfoot"><span>' + (ov ? '<i class="annual">流年 ' + pn(ov.annual.names[i]) + '</i><i class="dlimit">' + ov.decade.kind + ' ' + pn(ov.decade.names[i]) + '</i>' : '') +
        '</span><span class="gz">' + p.gan + p.zhi + '</span></span></button>';
    }).join('');
    const rows = [['命局', Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi] + '年 ' + c.gender + '命 ' + c.bureau],
      ['西曆', c.birthSolar.y + '-' + c.birthSolar.m + '-' + c.birthSolar.d + ' ' + c.birthTime]];
    if (ov) rows.push(['流年', year + ' ' + ov.annual.gz + '年 虛歲 ' + ov.age], [ov.decade.kind, ov.decade.label + ' ' + ov.decade.gz]);
    else if (!o.noYear) rows.push(['流年', year + (year < c.lunar.year ? ' 尚未出生' : ' 超出大限範圍')]);
    let bz = '';
    if (o.bazi && B) {
      const bp = B.baziPillars(c), l = B.baziLuck(c), step = ov ? l.stepAtAge(ov.age) : null;
      bz = '<div class="dbazi"><div>八字 ' + B.pillarsText(bp) + '</div><div>十神 ' + B.stemTenGods(bp).join(' ') + '</div>' +
        '<div class="meta">' + B.baziLuckText(c) + '</div><div><b>大運：' + (step == null ? '尚未起運' : B.gz(l.pillars[step]) + '（' + l.ageAt(step) + '–' + (l.ageAt(step) + 9) + ' 歲）') +
        '</b></div><div>' + B.dayStrengthText(c) + '</div></div>';
    }
    const center = '<div class="dcenter"><div class="ctitle">' + escHtml(s.name) + '</div>' +
      rows.map(([k, v]) => '<div class="crow"><b>' + k + '</b>' + escHtml(v) + '</div>').join('') + bz +
      '<div class="legend"><i class="hua n">本命</i>' + (ov ? '<i class="hua d">大限</i><i class="hua a">流年</i>' : '') + '</div></div>';
    const strokes = AN && s.record ? (() => { const d = AN.docOf(s.record); return AN.visibleStrokes(d.strokes, d.layers); })() : [];
    return '<div class="dgrid" data-side="' + side + '">' + cells + center +
      (strokes.length ? '<div class="flylayer dannolayer" data-side="' + side + '"></div>' : '') + '</div>';
  }
  function renderDual() {
    const d = state.dual, el = $('dualView');
    if (!d || !el) return;
    const hist = history();
    const side = (k) => {
      const s = d.sides[k];
      const pick = '<select data-dual="pick" data-side="' + k + '"><option value="">' + (s ? '換人…' : '選擇命盤…') + '</option>' +
        hist.map((r, i) => '<option value="' + i + '">' + escHtml(dualLabel(r) + '（' + r.date + '）') + '</option>').join('') + '</select>';
      return '<section class="dside" data-side="' + k + '"><div class="dhead"><span class="dab">' + (k ? 'B' : 'A') + '</span><b>' + escHtml(s ? s.name : '尚未選擇') + '</b>' +
        (s ? '<small>' + s.chart.gender + '・' + s.chart.lunar.year + '</small>' +
          (d.fly ? '<button type="button" class="pchip' + (d.taisui === k ? ' on' : '') + '" data-dual="taisui" data-side="' + k + '" title="把這個人的生年（太歲入卦）飛進另一張盤">生年</button>' : '') +
          '<button type="button" class="pchip' + (d.bazi[k] ? ' on' : '') + '" data-dual="bazi" data-side="' + k + '">八字</button>' : '') +
        pick + (!d.sync && s ? dualStepper(k) : '') + '</div>' +
        (s ? dualBoardHtml(k) : '<p class="meta dempty">' + (hist.length ? '從上方選單選擇要對照的命盤。' : '命盤庫沒有命盤；先在主畫面儲存命盤。') + '</p>') + '</section>';
    };
    el.innerHTML = '<div class="dbar"><b>雙人看盤</b><button type="button" class="pchip' + (d.sync ? ' on' : '') + '" data-dual="sync">流運同步</button>' +
      (d.sync ? dualStepper(0) : '') +
      '<button type="button" class="pchip' + (d.fly ? ' on' : '') + '" data-dual="fly" title="點一邊的宮位，另一張盤標出落點與四化">飛入對方</button>' +
      (d.sides[0] && d.sides[1] ? '<button type="button" class="pchip' + (d.report ? ' on' : '') + '" data-dual="report" title="互動、緣分、官非小人、性格對照">關係判讀</button>' : '') +
      '<span class="meta">' + (d.sync ? '兩盤看同一年，大限依各自虛歲對上' : '兩盤各自選流年') + '</span>' +
      '<button type="button" class="mini" data-dual="swap" title="左右對調">⇄ 對調</button><button type="button" class="mini" data-dual="close">✕ 關閉</button></div>' +
      dualFlySummary() +
      '<div class="dsides">' + side(0) + side(1) + '</div>' +
      (d.report && d.sides[0] && d.sides[1] ? '<section class="dreport"><p class="meta">' + escHtml(d.sides[0].name) + '（你）↔ ' + escHtml(d.sides[1].name) + '（對方）</p><div id="drBox"></div></section>' : '');
    if (d.report && d.sides[0] && d.sides[1]) {
      if (!d.relType) d.relType = REL ? REL.relationTypeOf(d.sides[1].record || '') : 'general';
      mountRelationReport('drBox', 'drr', d.sides[0].chart, d.sides[1].chart, d.sides[1].name, d.relType, d.years[0], (t) => { d.relType = t; });
    }
    // 筆跡依實際盤面大小畫（唯讀；在主盤用畫筆編輯）
    if (AN && el.querySelectorAll) {
      el.querySelectorAll('.dannolayer').forEach((ly) => {
        const s = d.sides[+ly.dataset.side], g = ly.parentNode;
        if (s && s.record && g) {
          const dd = AN.docOf(s.record);
          ly.innerHTML = AN.toSvg(dd.strokes, g.clientWidth || 400, g.clientHeight || 500, null, { layers: dd.layers });
        }
      });
    }
  }

  // ---------------------------------------------------------- 畫筆標註（同 App annotation.dart；筆跡存在命盤紀錄 annotations）
  // 工具：筆、螢光筆、雷射筆（不存檔、約 2 秒淡出）、箭頭、飛化（吸附宮位）、直線、方框、圓圈、文字（字級、底色）、印章（序號、符號、四化）、選取（移動、改色）、橡皮擦；
  // 圖層（最多 6 層，可隱藏，隱藏的層不進分享圖）；只用觸控筆畫（手指一指捲動、兩指縮放）
  const AN = window.ZiweiAnnotate;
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

  // ---------------------------------------------------------- 宮位筆記（存在已儲存命盤的 palaceNotes，隨備份與 App 互通）
  function palaceNotes() {
    const s = savedEntry();
    const n = s && s.palaceNotes && typeof s.palaceNotes === 'object' ? s.palaceNotes : {};
    const out = {};
    Object.keys(n).forEach((k) => { if (typeof n[k] === 'string' && n[k].trim()) out[k] = n[k].trim(); });
    return out;
  }
  function palaceNoteHtml(name) {
    if (!savedEntry()) {
      return '<div class="pnote"><span>📝 儲存命盤後，可以在每個宮位寫自己的筆記。</span><button type="button" id="pnSaveChart" class="mini">儲存</button></div>';
    }
    const t = palaceNotes()[name] || '';
    return '<div class="pnote"><span' + (t ? '' : ' class="muted"') + '>📝 ' + (t ? escHtml(t).replace(/\n/g, '<br>') : '我的筆記（點右邊新增）') +
      '</span><button type="button" id="pnEdit" class="mini">' + (t ? '修改' : '新增') + '</button></div>';
  }
  function setPalaceNote(name, text) {
    const k = histKey(currentInput());
    const t = String(text || '').trim();
    saveList('ziwei.history', history().map((i) => {
      if (histKey(i) !== k) return i;
      const n = { ...(i.palaceNotes || {}) };
      if (t) n[name] = t.slice(0, 2000); else delete n[name];
      return { ...i, palaceNotes: n };
    }));
  }
  function bindPalaceNote(name) {
    const box = $('pnBox');
    if (!box) return;
    if ($('pnSaveChart')) $('pnSaveChart').onclick = () => { closeSheet(); openSave(); };
    if (!$('pnEdit')) return;
    $('pnEdit').onclick = () => {
      box.innerHTML = '<div class="pnote edit"><textarea id="pnText" rows="4" maxlength="2000" placeholder="寫下你對這一宮的判斷、印證過的事">' +
        escHtml(palaceNotes()[name] || '') + '</textarea><div class="row"><button type="button" id="pnSave" class="go">儲存</button>' +
        '<button type="button" id="pnDel">刪除</button><button type="button" id="pnCancel">取消</button></div></div>';
      const done = (t) => { setPalaceNote(name, t); box.innerHTML = palaceNoteHtml(name); bindPalaceNote(name); draw(); };
      $('pnSave').onclick = () => done($('pnText').value);
      $('pnDel').onclick = () => done('');
      $('pnCancel').onclick = () => { box.innerHTML = palaceNoteHtml(name); bindPalaceNote(name); };
    };
  }

  // ---------------------------------------------------------- 主題式診斷報告（一鍵診斷）
  /** 主題報告的時間層：流年（今年）、大限（這十年）、流月（這個月，預設本月） */
  function topicScope() {
    if (!state.topicScope) state.topicScope = '流年';
    if (!state.topicMonth) {
      const now = new Date();
      const lun = Z.toLunar({ y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate() });
      state.topicMonth = state.ov && lun.year === state.ov.year ? lun.month : 1;
    }
    return { scope: state.topicScope, month: state.topicMonth };
  }
  const scopeQuestion = (r) => (r.scope === '流年' ? r.question : r.question.replace('今年', r.scope === '大限' ? '這十年' : '這個月'));
  const scopeHeading = (r) => (r.scope === '大限' ? '大限 ' + r.label : r.scope === '流月' ? r.year + '年 農曆 ' + r.label : r.year + '年（虛歲 ' + r.age + '）');

  /** 主題報告：主題宮（最上層）的三方四正・夾宮・暗合與時間疊盤摘要（同 App _topicPalaceExtras） */
  function topicPalaceExtrasHtml(r, month) {
    const TS = window.ZiweiTimeStack;
    const { chart, ov } = state;
    if (!chart || !ov || !r.palaces.length || !r.palaces[0].steps.length) return '';
    const idx = r.palaces[0].steps[0].index;
    let html = '<h3 class="tp" id="topicExtras">' + r.scope + pn(r.palaces[0].name) + '的宮位四面與時間疊盤</h3>' + relationsHtml(chart, ov, idx);
    if (TS) {
      const scale = r.scope === '流月' ? '流月' : (r.scope === '大限' ? '大限' : '流年');
      const ts = TS.timeStack(chart, scale, TS.stackPeriods(chart, r.year, scale === '流月' ? month : null));
      const lines = TS.stackReading(ts, idx, (p) => (palaceEntry(p) || {}).summary || p, (s, p) => (starEntry(s, p) || {}).summary || '', pn,
        { rules: window.OVERLAY_RULES || null }).filter(([k]) => ['head', 'pair', 'sign', 'note', 'rule'].includes(k));
      const style = { head: 'font-weight:600', pair: 'font-weight:600', note: 'color:#8a5a00', rule: 'color:#6b3fa0' };
      html += '<div class="yd tsread"><span class="k">時間疊盤（' + scale + ' 尺度，三張盤一組）</span>' +
        lines.map(([kind, text]) => '<span class="r ok ts-' + kind + '" style="' + (style[kind] || '') + '">' + escHtml(text) + '</span>').join('') + '</div>' +
        '<p class="meta">星曜解讀、輔星說法在完整頁；以上是參考整理，不是斷語。</p>' +
        '<button type="button" class="btn secondary" id="topicTsBtn">看完整時間疊盤</button>';
    }
    return html;
  }

  function openTopic(id) {
    const { chart, ov } = state;
    if (!ov) return;
    const sc = topicScope();
    const r = Z.topicReport(chart, ov.year, id, window.TOPICS, effectivePatterns(), sc.scope, sc.month, false);
    const list = (a) => a.join('、');
    const mainP = r.palaces[0];
    const goodSc = r.directions.includes('吉') ? mainP.good.score : 0;
    const badSc = mainP.bad.score;
    const total = Math.max(1, goodSc + badSc);
    const goodPct = Math.round((goodSc / total) * 100);

    let badgeClass = 'mid';
    let badgeText = '🟡 吉凶交雜 · 審慎而行';
    if (goodSc >= 3 && goodSc > badSc) {
      badgeClass = 'good';
      badgeText = '🟢 機遇大吉 · 積極開拓';
    } else if (badSc >= 3 && badSc > goodSc) {
      badgeClass = 'bad';
      badgeText = '🔴 警戒防守 · 避坑化煞';
    } else if (goodSc === 0 && badSc === 0) {
      badgeClass = 'mid';
      badgeText = '⚖️ 平穩蓄力 · 謀定後動';
    }

    // 頂部高顏值綜合診斷指標儀表盤
    let html = '<div class="diag-header">' +
      '<div class="diag-title"><span>' + r.title + '主題診斷報告</span><span class="diag-badge ' + badgeClass + '">' + badgeText + '</span></div>' +
      '<div style="font-size:calc(12px * var(--fs, 1));opacity:0.8;margin-top:4px;">' + scopeHeading(r) + '｜' + scopeQuestion(r) + '</div>' +
      '<div class="diag-verdict">' + r.verdict + '</div>' +
      '<div class="diag-bar-box"><div class="diag-bar" style="width:' + goodPct + '%;background:' + (badgeClass === 'good' ? '#4caf50' : (badgeClass === 'bad' ? '#e53935' : '#ff9800')) + '"></div></div>' +
      '<div style="display:flex;justify-content:space-between;font-size:calc(10px * var(--fs, 1));margin-top:4px;opacity:0.85;"><span>吉象指數 ' + goodPct + '% (' + goodSc + '/4)</span><span>風險指數 ' + (100 - goodPct) + '% (' + badSc + '/4)</span></div>' +
      '</div>';

    // 時間層切換：流年／大限／流月（流月可選月份）
    html = '<div class="dsrow" id="topicScope">' + ['流年', '大限', '流月'].map((v) => '<button type="button" class="pchip' + (v === sc.scope ? ' on' : '') +
      '" data-ts="' + v + '">' + v + '</button>').join('') +
      (sc.scope === '流月' ? '<select id="topicMonth">' + [...Array(12).keys()].map((k) => '<option value="' + (k + 1) + '"' + (k + 1 === sc.month ? ' selected' : '') + '>' + (k + 1) + '月</option>').join('') + '</select>' : '') +
      '</div>' + html;
    html += '<h2>' + r.title + '　' + scopeHeading(r) + '</h2>' +
      '<p class="meta">' + scopeQuestion(r) + '</p><p class="verdict">' + r.verdict + '</p>';

    r.palaces.forEach((p) => {
      html += '<h3 class="tp">' + pn(p.name) + '　凶 ' + p.bad.score + '/4' +
        (r.directions.includes('吉') ? '　吉 ' + p.good.score + '/4' : '') + '</h3>';
      p.steps.forEach((s) => {
        const stars = s.main_stars.map((m) => m + PR.displayName('brightness', s.brightness[m] || '')).join('、') ||
          '空宮（借對宮 ' + list(s.borrowed) + '）';
        html += '<div class="step"><span class="k">' + s.layer + pn(p.name) + '（' + s.zhi + '）　' + stars + '</span>';
        if (s.hua.length) html += '<span class="v">四化：' + list(s.hua) + '</span>';
        if (s.good.length || s.bad.length) {
          html += '<span class="v">吉：' + (list(s.good) || '—') + '　凶：' + (list(s.bad) || '—') + '</span>';
        }
        if (s.patterns.length) html += '<span class="v">格局：' + s.patterns.map((x) => x[0] + '（' + x[1] + '）').join('、') + '</span>';
        (s.main_stars.length ? s.main_stars : s.borrowed).forEach((m) => {
          const e = starEntry(m, p.name);
          if (e) html += '<span class="kb">' + m + '：' + e.summary + '</span>';
        });
        html += '</div>';
      });

      p.factors.filter((f) => f.found.length).forEach((f) => {
        html += '<p class="mean"><b>' + f.label + '</b>：' + list(f.found) + '</p>';
      });

      // 判斷式：第 2、3 條不分吉凶只列一次；第 1、4 條依主題方向列出
      const rows = [];
      p.bad.rules.forEach((x, k) => { if ((k === 1 || k === 2) && x[1]) rows.push('✓ ' + x[0] + '：' + x[2]); });
      [['bad', '凶'], ['good', '吉']].forEach(([side, label]) => {
        if (!r.directions.includes(label)) return;
        p[side].rules.forEach((x, k) => { if ((k === 0 || k === 3) && x[1]) rows.push('✓ ' + label + '・' + x[0] + '：' + x[2]); });
      });
      if (rows.length) html += '<div class="yd">' + rows.map((x) => '<span class="r ok">' + x + '</span>').join('') + '</div>';

      p.remedies.forEach((rm) => {
        html += '<div class="remedy"><b>建議（' + rm.layer + rm.star + '化忌）</b>' +
          rm.entries.map((e) => '<br>' + e.teacher + (e.issues ? '［' + list(e.issues) + '］' : '') + '：' + e.text.join('；')).join('') +
          '</div>';
      });
    });

    r.related.forEach((x) => {
      html += '<p class="meta">聯動 ' + r.scope + pn(x.name) + '（' + Z.ZHI[x.index] + '）凶 ' + x.bad + '/4 吉 ' + x.good + '/4' +
        (x.found && x.found.length ? '　' + list(x.found) : '') + '</p>';
    });
    r.notes.forEach((n) => { html += '<p class="mean">' + n + '</p>'; });
    html += topicPalaceExtrasHtml(r, sc.month);
    html += '<p class="src">' + r.teaching + '</p>';

    const prac = practiceList(id);
    if (prac) html += '<h3 class="tp">簡少年實戰提示</h3>' + prac;
    const lec = lectureList(id);
    if (lec) html += '<h3 class="tp">吳明光延伸觀看</h3>' + lec;

    // 複製與匯出操作
    html += '<div class="diag-actions">' +
      '<button type="button" id="copyTopicBtn" style="background:#2c3e50;color:#fff;border:none;">📋 複製診斷報告</button>' +
      '</div>';

    $('sheetBody').scrollTop = 0;
    $('sheetContent').innerHTML = ptext(html);
    $('sheet').classList.add('open');
    const tsBox = $('topicScope');
    if (tsBox) {
      tsBox.onclick = (e) => {
        const b = e && e.target && e.target.closest ? e.target.closest('[data-ts]') : null;
        if (b) { state.topicScope = b.dataset.ts; openTopic(id); }
      };
    }
    if ($('topicMonth')) $('topicMonth').onchange = () => { state.topicMonth = Number($('topicMonth').value); openTopic(id); };
    if ($('topicTsBtn')) $('topicTsBtn').onclick = () => openTimeStack(r.palaces[0].steps[0].index, null, null);

    // 綁定複製按鈕事件
    const copyBtn = $('copyTopicBtn');
    if (copyBtn) {
      copyBtn.onclick = function () {
        const textToCopy = `【${r.title}主題診斷報告】\n時間：${scopeHeading(r)}\n問事：${scopeQuestion(r)}\n評定：${badgeText}\n結論：${r.verdict}\n\n` +
          r.palaces.map(p => `【${pn(p.name)}】\n` + p.steps.map(s => `${s.layer}：${s.main_stars.join('、') || '空宮'}（四化：${s.hua.join('、') || '無'}）`).join('\n')).join('\n\n');
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(ptext(textToCopy)).then(() => {
            copyBtn.textContent = '✅ 已複製到剪貼簿！';
            setTimeout(() => { copyBtn.textContent = '📋 複製診斷報告'; }, 2000);
          }).catch(() => { alert(textToCopy); });
        } else {
          alert(textToCopy);
        }
      };
    }
  }

  // ---------------------------------------------------------- 一生大運走勢圖
  function openFortuneModal() {
    const { chart, ov } = state;
    if (!chart || !window.FortuneCurve) return;
    const report = window.FortuneCurve.evaluate(chart);

    let activeTab = 'decade'; // 'decade' | 'annual'
    let activeIdx = 0;

    function renderModalContent() {
      const isDecade = activeTab === 'decade';
      const points = isDecade ? report.decadePoints : report.annualPoints;
      const pt = points[activeIdx] || points[0];

      let html = '<h2>📈 一生大運起伏折線走勢圖</h2>' +
        '<p class="meta">大盤宏觀戰略：精確評估 9 大限與近 10 年流年運勢起伏與黃金高峰。</p>' +
        '<div class="fc-container">' +
        '<div class="fc-tabs">' +
        '<div class="fc-tab ' + (isDecade ? 'active' : '') + '" id="tabDecade">大限總覽（90年）</div>' +
        '<div class="fc-tab ' + (!isDecade ? 'active' : '') + '" id="tabAnnual">近10年流年走勢</div>' +
        '</div>' +
        '<canvas id="fcCanvas" class="fc-canvas"></canvas>' +
        '<div class="fc-detail-card">' +
        '<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">' +
        '<div>' +
        (pt.isPeak ? '<span class="fc-peak-badge">🏆 黃金頂峰</span>' : '') +
        (pt.isTrough ? '<span class="fc-trough-badge">🛡️ 防守低谷</span>' : '') +
        '<b style="font-size:calc(14px * var(--fs, 1));">' + pt.label + '</b>' +
        '</div>' +
        '<span style="font-size:calc(15px * var(--fs, 1));font-weight:700;color:' + (pt.score >= 70 ? '#2e7d32' : (pt.score <= 48 ? '#c62828' : '#e65100')) + ';">' + pt.score + ' 分</span>' +
        '</div>' +
        '<div style="font-size:calc(12px * var(--fs, 1));color:#2c3e50;font-weight:600;margin-bottom:4px;">' + pt.stageName + ' · ' + pt.keyword + '</div>' +
        (pt.highlights.length ? '<div style="font-size:calc(11px * var(--fs, 1));color:#7f8c8d;margin-bottom:6px;">亮點星曜：' + pt.highlights.join('、') + '</div>' : '') +
        '<div style="font-size:calc(12px * var(--fs, 1));line-height:1.6;color:#4a453f;background:#faf8f4;padding:8px;border-radius:6px;border-left:3px solid #c49a6c;">' + pt.advice + '</div>' +
        (!isDecade ? '<button type="button" id="jumpAnnualBtn" style="margin-top:10px;padding:8px;font-size:calc(12px * var(--fs, 1));width:100%;background:#14508c;color:#fff;border:none;border-radius:6px;">在命盤中查看此流年（' + pt.year + '年）</button>' : '') +
        '</div>' +
        '<div style="font-size:calc(11px * var(--fs, 1));color:#7a746c;margin-top:10px;line-height:1.6;padding:8px;background:#f3efe7;border-radius:6px;"><b>大盤心法：</b>' + report.lifeStrategySummary + '</div>' +
        '</div>';

      $('sheetBody').scrollTop = 0;
      $('sheetContent').innerHTML = ptext(html);
      $('sheet').classList.add('open');

      // 繪製 Canvas
      setTimeout(() => {
        const cv = $('fcCanvas');
        if (cv) {
          window.FortuneCurve.renderChart(cv, points, activeIdx, (newIdx) => {
            activeIdx = newIdx;
            renderModalContent();
          });
        }
      }, 50);

      // 綁定 Tab 切換
      const tDecade = $('tabDecade');
      const tAnnual = $('tabAnnual');
      if (tDecade) tDecade.onclick = () => { activeTab = 'decade'; activeIdx = 0; renderModalContent(); };
      if (tAnnual) tAnnual.onclick = () => { activeTab = 'annual'; activeIdx = 3; renderModalContent(); };

      // 綁定跳轉流年
      const jumpBtn = $('jumpAnnualBtn');
      if (jumpBtn) {
        jumpBtn.onclick = () => {
          $('year').value = String(pt.year);
          closeSheet();
          submit();
        };
      }
    }

    renderModalContent();
  }

  // ---------------------------------------------------------- 儲存命盤、分類（自建分類存在 ziwei.categories）
  const CHART_CATS = ['自己', '伴侶', '家人', '子女', '親戚', '長輩', '朋友', '同學', '同事', '主管', '客戶',
    '合作夥伴', '名人', '研究案例', '練習盤', '其他'];
  const DIV_CATS = ['事業工作', '財富求財', '感情姻緣', '合夥合作', '健康平安', '房產家宅', '綜合決策',
    '學業考試', '人際關係', '出行遷移', '尋物失物', '官司訴訟', '其他'];
  const DIV_OUTCOMES = ['未回饋', '應驗', '部分應驗', '不準'];
  const jsonList = (key) => { try { const v = JSON.parse(store(key) || '[]'); return Array.isArray(v) ? v : []; } catch (e) { return []; } };
  const saveList = (key, v) => store(key, JSON.stringify(v));
  const splitTags = (s) => [...new Set(String(s || '').split(/[,，、;；\s]+/).map((t) => t.trim()).filter(Boolean))].slice(0, 30);
  const uniq = (a) => [...new Set(a.filter(Boolean))];

  /** 晶片選單：內建＋自建＋已用過；自建的旁邊有 ✕；最後一格輸入新名稱 */
  function pickerHtml(kind, items, custom, selected, emptyLabel, addLabel) {
    const chip = (v, label) => '<button type="button" class="chip' + (v === selected ? ' on' : '') + '" data-act="pick" data-kind="' + kind +
      '" data-v="' + escHtml(v) + '">' + escHtml(label) + '</button>';
    let html = '<div class="synform">' + (emptyLabel ? chip('', emptyLabel) : '');
    items.forEach((v) => {
      html += custom.includes(v)
        ? '<span class="chipwrap">' + chip(v, v) + '<button type="button" class="chipx" title="刪除自建項目" data-act="delcustom" data-kind="' + kind +
          '" data-v="' + escHtml(v) + '">✕</button></span>'
        : chip(v, v);
    });
    return html + '</div><div class="synform"><input id="new_' + kind + '" maxlength="20" placeholder="' + addLabel + '">' +
      '<button type="button" data-act="addcustom" data-kind="' + kind + '">＋ 建立</button></div>';
  }

  /** 處理晶片選單的「選取／建立／刪除」；回傳 true 表示已處理 */
  function pickerAct(d, kinds, form) {
    const k = kinds[d.kind];
    if (!k) return false;
    if (d.act === 'pick') { form[k.field] = d.v; return true; }
    if (d.act === 'addcustom') {
      const v = String($('new_' + d.kind).value || '').trim().slice(0, 20);
      if (v) {
        if (!k.items().includes(v)) saveList(k.key, uniq([...jsonList(k.key), v]));
        form[k.field] = v;
      }
      return true;
    }
    if (d.act === 'delcustom') { saveList(k.key, jsonList(k.key).filter((x) => x !== d.v)); return true; }
    return false;
  }

  const savedEntry = () => {
    const input = currentInput();
    return history().find(i => i.saved && LIB.matches(i, input)) || null;
  };
  function renderSaveBtn() {
    const b = $('saveBtn');
    if (b) b.textContent = savedEntry() ? '★ 已存' : '☆ 儲存';
  }

  function openSave() {
    if (!state.chart) return;
    const inp = currentInput();
    const prev = history().find(i => LIB.matches(i, inp)) || {};
    if (prev.id) inp.id = prev.id;
    let confirmDelete = false;
    const f = { name: prev.name || '', category: prev.category || '家人', tags: (T ? T.tagsOf(prev) : []).join('、'), notes: prev.notes || '', hourUnknown: prev.hourUnknown === true };
    const catItems = () => uniq([...CHART_CATS, ...jsonList('ziwei.categories'), ...history().map((i) => i.category)]);
    const kinds = { cat: { field: 'category', key: 'ziwei.categories', items: catItems } };
    const sync = () => {
      if ($('svName')) f.name = String($('svName').value || '').trim();
      if ($('svTags')) f.tags = $('svTags').value;
      if ($('svNotes')) f.notes = $('svNotes').value;
      if ($('svHourUnknown')) f.hourUnknown = !!$('svHourUnknown').checked;
    };
    const render = () => {
      showSheet('<h2>' + (prev.saved ? '編輯已存命盤' : '儲存命盤') + '</h2><p class="meta">' + escHtml(inp.date + ' ' + inp.time + ' ' + inp.gender) +
        (inp.place ? '　' + escHtml(inp.place) : '') + '</p>' +
        '<div class="synform"><input id="svName" maxlength="40" placeholder="姓名／稱呼" value="' + escHtml(f.name) + '"></div>' +
        '<label class="row"><input type="checkbox" id="svHourUnknown"' + (f.hourUnknown ? ' checked' : '') + '> 時辰不詳（盤面時間只是暫填，開盤時直接進「時辰不詳」頁比較 12 個時辰）</label>' +
        '<h3>分類</h3>' + pickerHtml('cat', catItems(), jsonList('ziwei.categories'), f.category, '', '自建分類，例如：讀書會') +
        '<h3>標籤</h3><div class="synform"><input id="svTags" placeholder="以逗號、頓號或空白分隔" value="' + escHtml(f.tags) + '"></div>' +
        '<h3>備註</h3><div class="synform"><textarea id="svNotes" rows="2" style="flex:1;font-size:calc(13px * var(--fs, 1));padding:6px;">' + escHtml(f.notes) + '</textarea></div>' +
        '<button type="button" class="go" data-act="svSave">確定儲存</button>' + (prev.saved ? '<button type="button" data-act="svDelete">' + (confirmDelete ? '確認移至回收桶' : '移至回收桶') + '</button>' : ''));
      $('svName').value = f.name; $('svTags').value = f.tags; $('svNotes').value = f.notes;
    };
    state.sheetAct = (d) => {
      sync();
      if (pickerAct(d, kinds, f)) { render(); return; }
      if (d.act === 'svDelete' && prev.saved) {
        if (!confirmDelete) {confirmDelete=true;render();return;}
        saveList('ziwei.history',history().filter(r=>!LIB.matches(r,inp)));closeSheet();renderSummary();personal().reminder();$('hint').textContent='已移至回收桶，可在「我的」復原';return;
      }
      if (d.act === 'svSave') {
        const all = remembered(inp).map((i) => {
          if (!LIB.matches(i, inp)) return i;
          const r = { ...i, name: f.name, category: f.category || '未分類', tags: T ? T.normalizeTags(splitTags(f.tags)) : splitTags(f.tags), notes: f.notes, saved: true };
          if (f.hourUnknown) r.hourUnknown = true; else delete r.hourUnknown;
          return r;
        });
        saveList('ziwei.history', all);
        state.sheetAct = null;
        closeSheet();
        renderSummary();
        // 未存檔時畫的筆跡在這裡寫進剛存好的命盤
        syncAnno(); drawAnno(); renderDrawBar();
        $('hint').textContent = '已儲存' + (f.name ? '「' + f.name + '」' : '') + '至分類「' + (f.category || '未分類') + '」';
      }
    };
    render();
  }

  // ---------------------------------------------------------- 占卦紀錄庫（ziwei.divinations；自建分類 ziwei.divCats、組別 ziwei.divGroups）
  const divRecords = () => jsonList('ziwei.divinations');
  const fmtTime = (iso) => { const t = new Date(iso); return isNaN(t) ? String(iso) : t.getFullYear() + '-' + pad(t.getMonth() + 1) + '-' + pad(t.getDate()) + ' ' + pad(t.getHours()) + ':' + pad(t.getMinutes()); };
  const divCatItems = () => uniq([...DIV_CATS, ...jsonList('ziwei.divCats'), ...divRecords().map((r) => r.category)]);
  const divGroupItems = () => uniq([...jsonList('ziwei.divGroups'), ...divRecords().map((r) => r.group)]);
  const divTagItems = () => {
    const n = new Map();
    divRecords().forEach((r) => (r.tags || []).forEach((t) => n.set(t, (n.get(t) || 0) + 1)));
    return [...n.keys()].sort((a, b) => n.get(b) - n.get(a));
  };

  /** 存檔／編輯：問事、分類、組別、標籤、應驗結果、備註；完成後呼叫 done(紀錄) */
  /** 占卦的回饋提醒（待回驗清單 followups，section 'divinations'） */
  const divFeedback = (id) => (organizerCore() && window.ZiweiBackup ? (window.ZiweiBackup.toBackup(snapshot()).data.followups || []).find((x) => x.id === 'divinations/' + id) : null);
  const divOpenDue = (id) => { const x = divFeedback(id); return x && x.state === 'open' ? x.due : null; };
  /** 存檔後同步回饋提醒：remind null 保留、0 取消、正數＝幾天後；已記下應驗結果時，未完成的提醒自動標為完成 */
  function syncDivFeedback(rec, remind, now = new Date()) {
    const O = organizerCore(), B = window.ZiweiBackup;
    if (!O || !B) return;
    const due = divOpenDue(rec.id);
    let values = null;
    if ((rec.outcome || '未回饋') !== '未回饋') { if (due) values = { due, state: 'done' }; }
    else if (remind > 0) values = { due: O.today(new Date(now.getTime() + remind * 86400000)), state: 'open' };
    else if (remind === 0 && due) values = { due, state: 'dismissed' };
    if (!values) return;
    commitOrganizer(O.followup(B.toBackup(snapshot()).data, 'divinations', rec.id, { ...values, title: '占卦回饋：' + rec.question }));
    if (organizerUi) organizerUi.reminder();
  }

  function openDivSave(rec, done) {
    const f = { ...rec, tagText: (rec.tags || []).join('、') };
    const exists0 = divRecords().some((r) => r.id === rec.id);
    const due0 = divOpenDue(rec.id);
    let remind = due0 ? null : (exists0 ? 0 : window.ZiweiZigua ? window.ZiweiZigua.remindDays(rec.range) : 30);
    const kinds = {
      cat: { field: 'category', key: 'ziwei.divCats', items: divCatItems },
      grp: { field: 'group', key: 'ziwei.divGroups', items: divGroupItems },
      out: { field: 'outcome', key: '', items: () => DIV_OUTCOMES },
    };
    const sync = () => {
      if ($('dsQ')) f.question = String($('dsQ').value || '').trim() || rec.question;
      if ($('dsTags')) f.tagText = $('dsTags').value;
      if ($('dsNotes')) f.notes = $('dsNotes').value;
    };
    const render = () => {
      const exists = divRecords().some((r) => r.id === rec.id);
      showSheet('<h2>' + (exists ? '編輯占卦紀錄' : '存入占卦紀錄') + '</h2><p class="meta">' + escHtml(fmtTime(rec.time) + '　' + rec.verdictTitle) + '</p>' +
        '<div class="synform"><input id="dsQ" placeholder="問事" value="' + escHtml(f.question) + '"></div>' +
        '<h3>分類</h3>' + pickerHtml('cat', uniq([...divCatItems(), f.category]), jsonList('ziwei.divCats'), f.category, '', '自建分類，例如：搬家') +
        '<h3>組別</h3><p class="meta">同一件事或同一個人的卦放同一組。</p>' +
        pickerHtml('grp', divGroupItems(), jsonList('ziwei.divGroups'), f.group, '不分組', '自建組別，例如：2026 換工作') +
        '<h3>標籤</h3><div class="synform"><input id="dsTags" placeholder="以逗號、頓號或空白分隔" value="' + escHtml(f.tagText) + '"></div>' +
        (divTagItems().length ? '<div class="synform">' + divTagItems().slice(0, 16).map((t) =>
          '<button type="button" class="chip" data-act="dsAddTag" data-v="' + escHtml(t) + '">＋' + escHtml(t) + '</button>').join('') + '</div>' : '') +
        '<h3>應驗結果</h3><div class="synform">' + DIV_OUTCOMES.map((o) => '<button type="button" class="chip' + (f.outcome === o ? ' on' : '') +
          '" data-act="pick" data-kind="out" data-v="' + o + '">' + o + '</button>').join('') + '</div>' +
        ((f.outcome || '未回饋') === '未回饋'
          ? '<h3>回饋提醒（到期列入待回驗清單）</h3><div class="synform" data-zg="remind">' +
            (due0 ? '<button type="button" class="chip' + (remind == null ? ' on' : '') + '" data-act="dsRemind" data-v="keep">保留（' + escHtml(due0) + '）</button>' : '') +
            [0, 7, 30, 90, 180, 365].map((n) => '<button type="button" class="chip' + (remind === n ? ' on' : '') + '" data-act="dsRemind" data-v="' + n + '">' +
              (n ? n + ' 天後' : '不提醒') + '</button>').join('') + '</div>' +
            (!due0 && !exists0 ? '<p class="meta">預設依問題時間範圍：一個月內 30 天、三個月內 90 天、半年內 180 天、一年以上 365 天。</p>' : '')
          : (due0 ? '<p class="meta" data-zg="remind-done">記下應驗結果後，' + escHtml(due0) + ' 的回饋提醒會標為完成。</p>' : '')) +
        '<h3>備註</h3><div class="synform"><textarea id="dsNotes" rows="2" placeholder="後續發展、實際結果" style="flex:1;font-size:calc(13px * var(--fs, 1));padding:6px;">' +
        escHtml(f.notes) + '</textarea></div>' +
        '<button type="button" class="go" data-act="dsSave">確定儲存</button>');
      $('dsQ').value = f.question; $('dsTags').value = f.tagText; $('dsNotes').value = f.notes;
    };
    state.sheetAct = (d) => {
      sync();
      if (pickerAct(d, kinds, f)) { render(); return; }
      if (d.act === 'dsAddTag') { f.tagText = splitTags(f.tagText + '、' + d.v).join('、'); render(); return; }
      if (d.act === 'dsRemind') { remind = d.v === 'keep' ? null : +d.v; render(); return; }
      if (d.act === 'dsSave') {
        const { tagText, ...rest } = f;
        const out = { ...rest, tags: splitTags(tagText), category: f.category || '其他' };
        saveList('ziwei.divinations', [out, ...divRecords().filter((r) => r.id !== out.id)]);
        syncDivFeedback(out, remind);
        state.sheetAct = null;
        done(out);
      }
    };
    render();
  }

  /** 應驗統計：依版本、起卦方式、問題類型列出應驗、部分應驗、不準的筆數與比例（規劃文件 8.2） */
  function openDivStats(back) {
    const st = window.ZiweiZigua.outcomeStats(divRecords()), KEYS = ['應驗', '部分應驗', '不準'];
    const color = { 應驗: ZG_TONE.吉, 不準: ZG_TONE.凶 };
    const row = (r, bold) => '<tr data-zs="' + escHtml(r.key) + '"' + (bold ? ' style="font-weight:700"' : '') + '><td>' + escHtml(r.label) + '（' + r.n + '）</td>' +
      KEYS.map((k) => '<td style="text-align:right;color:' + (color[k] || 'inherit') + '">' + r.counts[k] + (r.pct ? '・' + r.pct[k] + '%' : '') + '</td>').join('') + '</tr>';
    const head = '<tr><th></th>' + KEYS.map((k) => '<th style="text-align:right">' + k + '</th>').join('') + '</tr>';
    let html = '<h2>📊 應驗統計</h2><div class="synform"><button type="button" data-act="zsBack">← 回紀錄庫</button></div>' +
      '<p data-zs="summary">已回饋 ' + st.judged + ' 筆・尚未回饋 ' + st.pending + ' 筆' + (st.legacy ? '・舊版時間盤 ' + st.legacy + ' 筆不列入' : '') + '</p>' +
      '<p class="meta">只算新版占卦且已記下應驗結果的紀錄；少於 5 筆只列筆數，不算比例。</p>';
    if (!st.judged) html += '<p class="mean" data-zs="empty">還沒有已回饋的占卦。到期時在紀錄裡記下「應驗／部分應驗／不準」，這裡就會開始累積。</p>';
    else {
      html += '<table style="width:100%;border-collapse:collapse">' + head + row(st.total, true) + '</table>';
      st.groups.filter((g) => g.rows.length).forEach((g) => {
        html += '<h3>' + escHtml(g.label) + '</h3><table style="width:100%;border-collapse:collapse">' + head + g.rows.map((r) => row(r)).join('') + '</table>';
      });
    }
    showSheet(html);
    state.sheetAct = (d) => { if (d.act === 'zsBack') back(); };
  }

  /** 占卦紀錄庫：搜尋，依分類／組別／標籤／應驗篩選，預設依組別分段 */
  function openDivRecords(back, initialRecordId) {
    const v = state.divView || (state.divView = { q: '', cat: '', grp: null, tag: '', out: '', byGroup: true, open: null, confirmDel: false, result: null });
    if (initialRecordId) v.open = initialRecordId;
    const all = divRecords();
    const match = (r) => {
      const text = [r.question, r.category, r.group, r.notes, r.verdictTitle, r.palace, ...(r.tags || [])].join(' ').toLowerCase();
      return (!v.q || text.includes(v.q.toLowerCase())) && (!v.cat || r.category === v.cat) &&
        (v.grp == null || (r.group || '') === v.grp) && (!v.out || (r.outcome || '未回饋') === v.out) &&
        (!v.tag || (r.tags || []).includes(v.tag));
    };
    const chip = (act, val, label, on) => '<button type="button" class="chip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + escHtml(val) + '">' + escHtml(label) + '</button>';
    let html;
    const cur = v.open && all.find((r) => r.id === v.open);
    if (cur) {
      const isZigua = cur.v === 2;
      const cast = isZigua && window.ZiweiZigua ? zgCastOfRecord(cur) : null;
      if (v.result) {
        html = '<h2>占卦紀錄</h2><div class="synform"><button type="button" data-act="dvCloseBoard">← 回紀錄詳情</button></div>' +
          zgResultHtml(v.result);
      } else {
        const summary = isZigua ? '事件宮：' + (cur.eventPalaces || []).map(pn).join('、') + (cur.range ? '　' + cur.range : '')
          : (cur.palace || '') + '　取數 ' + (cur.number || '-') + '（舊版時間盤）';
        const explanation = String(cur.explanation || '');
        html = '<h2 style="color:' + escHtml(cur.color || 'inherit') + '">' + escHtml(cur.verdictTitle || '') + '</h2>' +
        '<p><b>問事：' + escHtml(cur.question) + '</b></p><p class="meta">' + escHtml(fmtTime(cur.time) + '　' + (cur.topic || '') +
        '　' + summary) + '</p>' +
        (cast ? '<div class="synform"><button type="button" data-act="dvBoard">打開卦盤與解卦</button></div>' : '') +
        '<p class="meta">分類 ' + escHtml(cur.category) + (cur.group ? '　組別 ' + escHtml(cur.group) : '') +
        '　應驗 ' + escHtml(cur.outcome || '未回饋') + ((cur.tags || []).length ? '　🏷 ' + escHtml(cur.tags.join('、')) : '') + '</p>' +
        ((cur.mainStars || []).length || (cur.hua || []).length ? '<p class="meta">星曜：' + escHtml([...(cur.mainStars || []), ...(cur.hua || [])].join('、')) + '</p>' : '') +
        '<div class="mean" style="white-space:pre-line">' + escHtml(isZigua ? explanation : explanation.replaceAll('簡少年斷曰：', '舊版程式解讀：')) + '</div>' +
        (Array.isArray(cur.signs) ? cur.signs.slice(0, 40).map((s) => '<div class="tch">' + escHtml(s) + '</div>').join('') : '') +
        (cur.advice || []).map((a) => '<div class="mean">' + escHtml(a) + '</div>').join('') +
        (cur.notes ? '<h3>備註</h3><div class="mean">' + escHtml(cur.notes) + '</div>' : '') +
        '<div class="synform"><button type="button" data-act="dvEdit">✎ 編輯分類、組別、標籤</button>' +
        '<button type="button" data-act="dvDel">' + (v.confirmDel ? '再按一次確認刪除' : '🗑 刪除') + '</button>' +
        '<button type="button" data-act="dvBack">← 回紀錄庫</button></div>';
      }
    } else {
      const list = all.filter(match).sort((a, b) => String(b.time).localeCompare(String(a.time)));
      const judged = list.filter((r) => (r.outcome || '未回饋') !== '未回饋');
      const hit = judged.filter((r) => r.outcome === '應驗').length + judged.filter((r) => r.outcome === '部分應驗').length * 0.5;
      const cats = uniq(all.map((r) => r.category)), groups = divGroupItems(), tags = divTagItems();
      html = '<h2>📚 占卦紀錄庫（' + all.length + '）</h2>' +
        (back ? '<div class="synform"><button type="button" data-act="dvToCast">← 回去起卦</button></div>' : '') +
        '<div class="synform"><input id="dvQ" placeholder="搜尋問事、分類、組別、標籤或備註" value="' + escHtml(v.q) + '"><button type="button" data-act="dvSearch">搜尋</button></div>' +
        (cats.length ? '<div class="synform">分類 ' + chip('dvCat', '', '全部', !v.cat) + cats.map((c) => chip('dvCat', c, c, v.cat === c)).join('') + '</div>' : '') +
        (groups.length ? '<div class="synform">組別 ' + chip('dvGrp', '*', '全部', v.grp == null) + chip('dvGrp', '', '未分組', v.grp === '') +
          groups.map((g) => chip('dvGrp', g, g, v.grp === g)).join('') + '</div>' : '') +
        (tags.length ? '<div class="synform">標籤 ' + tags.map((t) => chip('dvTag', t, '#' + t, v.tag === t)).join('') + '</div>' : '') +
        '<div class="synform">應驗 ' + chip('dvOut', '', '全部', !v.out) + DIV_OUTCOMES.map((o) => chip('dvOut', o, o, v.out === o)).join('') + '</div>' +
        '<div class="synform">' + chip('dvMode', '', v.byGroup ? '改為依時間排列' : '改為依組別分段', false) +
        (window.ZiweiZigua ? '<button type="button" data-act="dvStats">📊 應驗統計</button>' : '') + '</div>' +
        '<p class="meta">共 ' + list.length + ' 筆' + (judged.length ? '・已回饋 ' + judged.length + ' 筆，應驗率 ' + Math.round(hit / judged.length * 100) + '%' : '') + '</p>';
      const item = (r) => '<button class="cand" type="button" data-act="dvOpen" data-v="' + escHtml(r.id) + '"><b style="color:' + escHtml(r.color || 'inherit') + '">' +
        escHtml(r.v === 2 ? zgLabel(r.school) : r.verdict || '舊版時間盤') + '</b>　' + escHtml(r.question) + '<br><small>' + escHtml([fmtTime(r.time), r.category, !v.byGroup && r.group ? '組別 ' + r.group : '',
          (r.outcome || '未回饋') !== '未回饋' ? r.outcome : '', (r.tags || []).map((t) => '#' + t).join(' ')].filter(Boolean).join('・')) + '</small></button>';
      if (!all.length) html += '<p class="mean">還沒有占卦紀錄。起卦後按「存入占卦紀錄」。</p>';
      else if (!list.length) html += '<p class="mean">沒有符合條件的紀錄</p>';
      else if (v.byGroup) {
        const by = new Map();
        list.forEach((r) => { const g = r.group || ''; if (!by.has(g)) by.set(g, []); by.get(g).push(r); });
        [...by.keys()].sort((a, b) => (!a ? 1 : !b ? -1 : a.localeCompare(b))).forEach((g) => {
          html += '<h3>' + escHtml(g || '未分組') + '（' + by.get(g).length + '）</h3>' + by.get(g).map(item).join('');
        });
      } else html += list.map(item).join('');
    }
    showSheet(html);
    const onAct = (d) => {
      const set = (fn) => { fn(); openDivRecords(back); };
      if (v.result && zgResultAct(v.result, d, () => openDivRecords(back))) return;
      if (d.act === 'dvBoard' && cur) {
        const cast = zgCastOfRecord(cur);
        if (cast) set(() => { v.result = zgResultContext(cast, cur.question); });
      }
      else if (d.act === 'dvCloseBoard') set(() => { v.result = null; });
      else if (d.act === 'dvSearch') set(() => { v.q = String($('dvQ').value || '').trim(); });
      else if (d.act === 'dvCat') set(() => { v.cat = v.cat === d.v ? '' : d.v; });
      else if (d.act === 'dvGrp') set(() => { v.grp = d.v === '*' || v.grp === d.v ? null : d.v; });
      else if (d.act === 'dvTag') set(() => { v.tag = v.tag === d.v ? '' : d.v; });
      else if (d.act === 'dvOut') set(() => { v.out = v.out === d.v ? '' : d.v; });
      else if (d.act === 'dvMode') set(() => { v.byGroup = !v.byGroup; });
      else if (d.act === 'dvStats') openDivStats(() => openDivRecords(back));
      else if (d.act === 'dvOpen') set(() => { v.open = d.v; v.confirmDel = false; v.result = null; });
      else if (d.act === 'dvBack') set(() => { v.open = null; v.result = null; });
      else if (d.act === 'dvToCast' && back) { state.sheetAct = null; back(); }
      else if (d.act === 'dvEdit' && cur) openDivSave(cur, () => openDivRecords(back));
      else if (d.act === 'dvDel' && cur) {
        if (!v.confirmDel) set(() => { v.confirmDel = true; });
        else set(() => { saveList('ziwei.divinations', divRecords().filter((r) => r.id !== cur.id)); v.open = null; v.confirmDel = false; });
      }
    };
    state.sheetAct = onAct;
    if (cur && v.result && !teachersReady()) {
      loadTeachers().then(() => { if (state.sheetAct === onAct) openDivRecords(back); });
    }
  }

  // ---------------------------------------------------------- 紫微流日運勢日曆
  function openCalendarModal() {
    if (!state.chart || !window.FortuneCalendar) return;
    const FC = window.FortuneCalendar;
    const chart = state.chart;

    const today = new Date();
    let displayYear = today.getFullYear();
    let displayMonth = today.getMonth() + 1;
    let selectedDay = today.getDate();

    function renderCalendar() {
      const days = FC.buildMonthDays(chart, displayYear, displayMonth);
      const selectedInfo = days.find((d) => d && d.solarDay === selectedDay);

      let html = '<h2>📅 紫微流日運勢日曆</h2>' +
        '<div class="cal-header">' +
        '  <button type="button" id="calPrevMonth" style="padding:4px 10px;border-radius:6px;border:1px solid var(--line);background:none;cursor:pointer;">◀ 上月</button>' +
        '  <b style="font-size:calc(15px * var(--fs, 1));">' + displayYear + ' 年 ' + displayMonth + ' 月</b>' +
        '  <button type="button" id="calNextMonth" style="padding:4px 10px;border-radius:6px;border:1px solid var(--line);background:none;cursor:pointer;">下月 ▶</button>' +
        '</div>';

      // 星期表頭
      html += '<div class="cal-weekdays">' +
        '<span style="color:#e53935;">日</span><span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span style="color:#e53935;">六</span>' +
        '</div>';

      // 日曆網格
      html += '<div class="cal-grid">';
      days.forEach((d) => {
        if (!d) {
          html += '<div class="cal-day empty"></div>';
          return;
        }
        const isSel = (d.solarDay === selectedDay);
        const cls = isSel ? 'selected' : (d.hasLu ? 'has-lu' : (d.hasJi ? 'has-ji' : ''));
        html += '<div class="cal-day ' + cls + '" data-day="' + d.solarDay + '">' +
          '  <div style="display:flex;justify-content:space-between;align-items:center;padding:0 2px;">' +
          '    <span style="font-weight:' + (isSel ? '700' : 'normal') + ';">' + d.solarDay + '</span>' +
          '    <div class="cal-dots">' +
          (d.hasLu ? '<span class="cal-dot lu"></span>' : '') +
          (d.hasJi ? '<span class="cal-dot ji"></span>' : '') +
          '    </div>' +
          '  </div>' +
          '  <div class="cal-die-palace">疊' + escHtml(d.displayPalaceName) + '</div>' +
          '  <div class="cal-lunar-day">' + d.lunar.day + '日</div>' +
          '</div>';
      });
      html += '</div>';

      // 當日運勢詳細面板
      if (selectedInfo) {
        const d = selectedInfo;
        html += '<div class="cal-detail-card">' +
          '<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">' +
          '  <b style="font-size:calc(15px * var(--fs, 1));">📅 ' + displayYear + '-' + displayMonth + '-' + d.solarDay + ' 運勢指南</b>' +
          '  <span style="font-size:calc(11px * var(--fs, 1));color:var(--muted);">' + escHtml(d.dayPeriod.label) + '</span>' +
          '</div>' +
          '<div style="background:rgba(46,125,50,0.08);padding:6px 10px;border-radius:6px;margin-bottom:8px;font-size:calc(12px * var(--fs, 1));">' +
          '  <b>流日命宮：</b><span style="color:#2e7d32;font-weight:700;">' + Z.ZHI[d.dayPeriod.zhi] + '宮（疊本命【' + d.displayPalaceName + '】）</span>' +
          '</div>' +
          '<div style="font-size:calc(12px * var(--fs, 1));font-weight:700;margin-bottom:4px;">【今日流日四化】</div>' +
          '<div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:8px;">' +
          '  <span style="background:rgba(46,125,50,0.1);color:#2e7d32;padding:3px 8px;border-radius:6px;font-size:calc(11px * var(--fs, 1));font-weight:700;">祿 ' + d.luStar + '</span>' +
          '  <span style="background:rgba(81,45,168,0.1);color:#512da8;padding:3px 8px;border-radius:6px;font-size:calc(11px * var(--fs, 1));font-weight:700;">權 ' + d.quanStar + '</span>' +
          '  <span style="background:rgba(21,101,192,0.1);color:#1565c0;padding:3px 8px;border-radius:6px;font-size:calc(11px * var(--fs, 1));font-weight:700;">科 ' + d.keStar + '</span>' +
          '  <span style="background:rgba(198,40,40,0.1);color:#c62828;padding:3px 8px;border-radius:6px;font-size:calc(11px * var(--fs, 1));font-weight:700;">忌 ' + d.jiStar + '</span>' +
          '</div>' +
          '<div style="background:#fffde7;border:1px solid #fff59d;padding:8px 10px;border-radius:6px;margin-bottom:10px;font-size:calc(11.5px * var(--fs, 1));color:#4a3b00;line-height:1.45;">' +
          '  <b style="color:#f57f17;">💡 大耕老師流日宜忌建議：</b><br>' +
          escHtml(d.advice).replace(/\n/g, '<br>') +
          '</div>' +
          '<details style="margin-bottom:12px;"><summary style="font-size:calc(12px * var(--fs, 1));font-weight:700;color:#1565c0;cursor:pointer;">【展開今日十二時辰流時走勢】</summary>' +
          '<div style="display:flex;flex-direction:column;gap:4px;margin-top:6px;">' +
          d.hours.map((h) =>
            '<div style="display:flex;align-items:center;gap:6px;font-size:calc(11px * var(--fs, 1));padding:3px 0;border-bottom:1px solid var(--line);">' +
            '  <b style="color:#1565c0;min-width:32px;">' + h.zhiChar + '時</b>' +
            '  <span style="color:var(--muted);font-size:calc(10px * var(--fs, 1));min-width:65px;">' + h.range + '</span>' +
            '  <span>疊【' + h.displayPalaceName + '】</span>' +
            '  <span style="margin-left:auto;color:#2e7d32;font-weight:700;">祿:' + h.lu + '</span>' +
            '  <span style="color:#c62828;font-weight:700;">忌:' + h.ji + '</span>' +
            '  <button type="button" class="cal-hour-btn" data-hz="' + h.hz + '" style="margin-left:6px;padding:2px 6px;border:1px solid #2e7d32;border-radius:4px;background:none;color:#2e7d32;font-size:calc(10px * var(--fs, 1));cursor:pointer;">時盤</button>' +
            '</div>'
          ).join('') +
          '</div></details>' +
          '<button type="button" id="calGoDayBtn" class="go" style="width:100%;padding:9px;font-size:calc(13px * var(--fs, 1));font-weight:700;">切換至此流日觀盤（流月・流日）</button>' +
          '</div>';
      }

      showSheet(html);

      // 事件綁定
      const prev = $('calPrevMonth');
      if (prev) {
        prev.onclick = () => {
          if (displayMonth === 1) { displayYear--; displayMonth = 12; }
          else displayMonth--;
          selectedDay = 1;
          renderCalendar();
        };
      }
      const next = $('calNextMonth');
      if (next) {
        next.onclick = () => {
          if (displayMonth === 12) { displayYear++; displayMonth = 1; }
          else displayMonth++;
          selectedDay = 1;
          renderCalendar();
        };
      }

      $('sheetContent').querySelectorAll('.cal-day[data-day]').forEach((cell) => {
        cell.onclick = () => {
          selectedDay = Number(cell.dataset.day);
          renderCalendar();
        };
      });

      $('sheetContent').querySelectorAll('.cal-hour-btn').forEach((btn) => {
        btn.onclick = () => {
          const hz = Number(btn.dataset.hz);
          if (selectedInfo) {
            openFlow({ month: selectedInfo.lunar.month, leap: selectedInfo.lunar.isLeap, day: selectedInfo.lunar.day, hour: hz });
          }
        };
      });

      const goDay = $('calGoDayBtn');
      if (goDay && selectedInfo) {
        goDay.onclick = () => {
          openFlow({ month: selectedInfo.lunar.month, leap: selectedInfo.lunar.isLeap, day: selectedInfo.lunar.day, hour: chart.hourZhi });
        };
      }
    }

    renderCalendar();
  }

  // ---------------------------------------------------------- 首頁今日曆訊列 & 萬年曆（一般／命理師雙模式）
  function renderCalBanner() {
    const box = $('calBanner');
    if (!box) return;
    const PC = window.PerpetualCalendar;
    if (!PC || prefs().calendarBanner === false) { box.innerHTML = ''; return; }
    const now = new Date();
    const y = Math.max(1600, Math.min(2600, now.getFullYear()));
    const m = now.getMonth() + 1;
    const d = now.getDate();
    const info = PC.dayInfo(y, m, d);
    const term = info.termToday ? ('今日交' + info.termToday.name) : ('距' + info.nextTerm.name + info.daysToNextTerm + '天');
    const txt = m + '/' + d + '（' + info.weekdayName + '）· 農曆' + PC.lunarMonthText(info.lunar.month, info.lunar.isLeap) + PC.lunarDayText(info.lunar.day) +
      ' · ' + info.dayGz + '日 · ' + term + (info.isTianShe ? ' · ★天赦' : '');
    box.innerHTML = '<div class="pcal-banner" id="calBannerBtn"><span class="pcal-btxt">📆 ' + escHtml(txt) +
      '</span><button type="button" class="pcal-bhid" id="calBannerHide" title="收起（可在門派與盤面設定打開）">×</button></div>';
    if ($('calBannerBtn')) {
      $('calBannerBtn').onclick = (e) => {
        if (e && e.target && e.target.id === 'calBannerHide') return;
        openPerpetualCalendarModal();
      };
    }
    if ($('calBannerHide')) {
      $('calBannerHide').onclick = (e) => {
        if (e && e.stopPropagation) e.stopPropagation();
        setPrefs({ calendarBanner: false });
        $('hint').textContent = '已收起首頁今日曆訊列，可在「門派與盤面設定」重新打開';
      };
    }
  }

  async function openEncyclopediaModal(initialTab) {
    const E = window.ZiweiEncyclopedia;
    const raw = window.CLASSICAL_ENCYCLOPEDIA;
    const textsLib = window.CLASSICAL_TEXTS || null;
    const SM = window.ZiweiStudyMarks;
    const T = window.ZiweiTools;
    const basePat = (typeof patternsData === 'function' ? patternsData() : null) || window.PATTERNS || { groups: {}, patterns: [] };
    if (!E || !raw) { showSheet('<p>紫微百科資料尚未載入</p>'); return; }

    let examples = (window.ZiweiJianExamples && window.ZiweiJianExamples.examples) || [];
    if (!examples.length) {
      try {
        const d = await practiceExamples();
        examples = (d && d.examples) || [];
      } catch (_) {}
    }

    let tab = typeof initialTab === 'number' ? initialTab : 0; // 0: 小百科, 1: 統計, 2: 學理驗證
    let view = 'hub'; // hub | classics | detail | intro | sn | marks | texts | dingza
    let query = '';
    let groupMode = 'book'; // book | star | table
    let activeKey = (raw.chapters && raw.chapters[0] && raw.chapters[0].id) || 'taiwei';
    let curPattern = raw.patterns[0];
    let textBookSlug = (textsLib && textsLib.books && textsLib.books[0] && textsLib.books[0].slug) || '';
    let textChapId = (textsLib && textsLib.books && textsLib.books[0] && textsLib.books[0].chapters && textsLib.books[0].chapters[0] && textsLib.books[0].chapters[0].id) || '';
    let textQuery = '';
    let textShowPlain = true;
    let highlightParaId = null;
    let sampleSource = history().length ? 'records' : 'examples';
    const statEncyLabel = raw.patterns.length + ' 古書格局出現排行';
    let statDim = statEncyLabel;
    let expandedStat = null;
    let verifyPid = raw.patterns[0].id;

    const currentHits = state.chart ? E.matchClassicalPatterns(Z, state.chart, raw, basePat, { includeBorrowed: true }) : [];
    const hitById = {};
    currentHits.forEach((h) => { (hitById[h.pattern.id] || (hitById[h.pattern.id] = [])).push(h); });

    function getSamples(src) {
      if (src === 'examples') {
        return E.chartsFromExamples(Z, examples, currentSchool());
      }
      const out = [];
      history().forEach((r) => {
        try {
          const ch = chartOfInput(r);
          out.push({ id: r.id || (r.date + '|' + r.time + '|' + r.gender), title: (r.name || '').trim() || (r.date + ' ' + r.time), subtitle: r.date + ' ' + r.time + ' ' + r.gender, chart: ch, record: r });
        } catch (_) {}
      });
      return out;
    }

    function render() {
      const L = learning();
      const clsMarks = SM ? E.allClassicMarks(SM, L, raw) : [];
      const markedIdx = new Set(clsMarks.map((x) => +x.entry[1].page));

      let html = '<h2>📖 紫微百科與驗證</h2>';
      if (view === 'hub') {
        html += '<div class="ency-tabs">' +
          '<button type="button" id="encyTab0" class="' + (tab === 0 ? 'on' : '') + '">小百科</button>' +
          '<button type="button" id="encyTab1" class="' + (tab === 1 ? 'on' : '') + '">統計</button>' +
          '<button type="button" id="encyTab2" class="' + (tab === 2 ? 'on' : '') + '">學理驗證</button>' +
          '</div>';
      }

      if (view === 'hub' && tab === 0) {
        const hitN = Object.keys(hitById).length;
        const textsCount = textsLib && Array.isArray(textsLib.books)
          ? textsLib.books.reduce((s, b) => s + (b.chapters || []).reduce((cs, c) => cs + (c.paragraphs || []).length, 0), 0)
          : 0;
        const dzHits = state.chart ? E.detectDingZa(Z, state.chart, { shensha: window.Shensha }) : [];
        html += '<div class="ency-card pri" id="encyGoClassics">' +
          '<div class="ency-card-t"><span>紫微斗數—古書格局</span><span>›</span></div>' +
          '<div class="ency-card-s">' + raw.patterns.length + ' 格・古書原文與白話・名家怎麼看' + (hitN ? '（本盤命中 ' + hitN + ' 格）' : '') + (clsMarks.length ? '・已劃線 ' + clsMarks.length + ' 筆' : '') + '</div>' +
          '<div class="ency-chips"><span class="ency-chip">日月反背</span><span class="ency-chip">馬頭帶箭</span><span class="ency-chip">石中隱玉</span><span class="ency-chip dash">+' + (raw.patterns.length - 3) + ' 格</span></div>' +
          '</div>' +
          (textsLib ? '<div class="ency-card" id="encyGoTexts">' +
            '<div class="ency-card-t"><span>古籍原典閱讀</span><span>›</span></div>' +
            '<div class="ency-card-s">《紫微斗數全書》・《骨髓賦》・《紫微斗數全集》共 ' + textsCount + ' 段｜跨書檢索與格局雙向溯源</div>' +
            '<div class="ency-chips"><span class="ency-chip">太微賦</span><span class="ency-chip">骨髓賦</span><span class="ency-chip">四張格表</span></div>' +
            '</div>' : '') +
          (state.chart ? '<div class="ency-card" id="encyGoDingZa">' +
            '<div class="ency-card-t"><span>本盤〈定雜局〉運限格（大限／流年）</span><span>›</span></div>' +
            '<div class="ency-card-s">《全書》卷一〈定雜局〉8 條行運格獨立判定（本盤命中 ' + dzHits.length + ' 條）</div>' +
            '</div>' : '') +
          '<div class="ency-card" id="encyGoIntro">' +
          '<div class="ency-card-t"><span>紫微斗數—初識命盤</span><span>›</span></div>' +
          '<div class="ency-card-s">8 段・排盤原理與基本盤構預覽（第二階段將新增互動教具）</div>' +
          '<div class="ency-chips">' + E.INTRO_SECTIONS.map((s) => '<span class="ency-chip">' + escHtml(s.title) + '</span>').join('') + '</div>' +
          '</div>' +
          '<div class="ency-card" id="encyGoSn">' +
          '<div class="ency-card-t"><span>紫微斗數—初探南派・北派</span><span>›</span></div>' +
          '<div class="ency-card-s">4 段・兩大系統・同一張盤・派別地圖・共同古籍</div>' +
          '<div class="ency-chips"><span class="ency-chip">兩大系統</span><span class="ency-chip">同一張盤</span><span class="ency-chip">派別地圖</span><span class="ency-chip">共同古籍</span></div>' +
          '</div>';
      } else if (view === 'hub' && tab === 1) {
        const samples = getSamples(sampleSource);
        const dims = [statEncyLabel, ...Object.keys(T.STAT_DIMENSIONS)];
        html += '<div class="synform">' +
          '<button type="button" class="chip' + (sampleSource === 'records' ? ' on' : '') + '" id="encySrcRec">我的命盤庫（' + history().length + '）</button>' +
          '<button type="button" class="chip' + (sampleSource === 'examples' ? ' on' : '') + '" id="encySrcEx">講義 60 範例盤（' + examples.length + '）</button>' +
          '</div>' +
          '<div class="synform"><select id="encyStatDim">' + dims.map((d) => opt(d, d, d === statDim)).join('') + '</select></div>' +
          '<p class="meta">樣本共 ' + samples.length + ' 張命盤</p>';
        if (samples.length && statDim === statEncyLabel) {
          const rows = E.patternFrequencyStats(Z, samples, raw, basePat);
          rows.forEach((r) => {
            html += '<div class="statrow" style="cursor:pointer" data-epstat="' + escHtml(r.pattern.id) + '">' +
              '<span>' + escHtml(r.pattern.name) + '（' + escHtml(r.pattern.kind) + '）</span>' +
              '<span class="bar"><i style="width:' + Math.round(r.ratio * 100) + '%"></i></span>' +
              '<span>' + r.count + '／' + r.total + '</span></div>';
            if (expandedStat === r.pattern.id) {
              const vr = E.verifyClassicalPattern(Z, r.pattern, samples, raw, basePat, readAllEvents());
              html += '<div class="synform">' + vr.matches.slice(0, 16).map((m, i) => '<button type="button" class="chip" data-eload="' + escHtml(r.pattern.id) + '" data-idx="' + i + '">' + escHtml(m.sample.title) + '</button>').join('') + '</div>';
            }
          });
        } else if (samples.length) {
          const rows = T.distribution(samples.map((s) => s.chart), statDim);
          rows.forEach((r) => {
            html += '<div class="statrow" style="cursor:pointer" data-edstat="' + escHtml(r.value) + '">' +
              '<span>' + escHtml(r.value) + '</span>' +
              '<span class="bar"><i style="width:' + Math.round(r.ratio * 100) + '%"></i></span>' +
              '<span>' + r.count + '／' + r.total + '</span></div>';
            if (expandedStat === r.value) {
              const fn = T.STAT_DIMENSIONS[statDim];
              const list = samples.filter((s) => fn && fn(s.chart).includes(r.value)).slice(0, 16);
              html += '<div class="synform">' + list.map((s) => '<button type="button" class="chip" data-eloadrec="' + escHtml(s.id) + '">' + escHtml(s.title) + '</button>').join('') + '</div>';
            }
          });
        }
      } else if (view === 'hub' && tab === 2) {
        const samples = getSamples(sampleSource);
        const target = raw.patterns.find((x) => x.id === verifyPid) || raw.patterns[0];
        const vr = E.verifyClassicalPattern(Z, target, samples, raw, basePat, readAllEvents());
        const savedNote = E.readTheoryNote(L, target.id);
        const curVerdict = (savedNote && savedNote.verdict) || '待驗證';
        const curNoteTxt = (savedNote && savedNote.note) || '';
        html += '<div class="synform">' +
          '<button type="button" class="chip' + (sampleSource === 'records' ? ' on' : '') + '" id="encySrcRec">我的命盤庫（' + history().length + '）</button>' +
          '<button type="button" class="chip' + (sampleSource === 'examples' ? ' on' : '') + '" id="encySrcEx">講義 60 範例盤（' + examples.length + '）</button>' +
          '</div>' +
          '<div class="synform"><select id="encyVerifySel">' + raw.patterns.map((x) => '<option value="' + escHtml(x.id) + '"' + (x.id === target.id ? ' selected' : '') + '>' + x.index + '. ' + escHtml(x.name) + '（' + escHtml(x.kind) + '）</option>').join('') + '</select></div>' +
          '<div class="ency-box"><b>' + escHtml(target.name) + '</b>・命中 ' + vr.matchedCount + '／' + vr.totalSamples + '（' + (vr.rate * 100).toFixed(1) + '%）<p class="meta" style="margin:4px 0 0">條件：' + escHtml(target.condition) + '</p></div>' +
          '<div class="ency-box"><b>實證結論（存入學習紀錄）</b><div class="synform" style="margin-top:6px">' +
          E.THEORY_VERDICTS.map((v) => '<button type="button" class="chip' + (curVerdict === v ? ' on' : '') + '" data-everdict="' + escHtml(v) + '">' + escHtml(v) + '</button>').join('') +
          '</div><textarea id="encyVNote" rows="2" style="width:100%;margin-top:6px" placeholder="記錄此格局應驗與例外條件…">' + escHtml(curNoteTxt) + '</textarea>' +
          '<div style="text-align:right;margin-top:6px"><button type="button" class="go" id="encyVSave">儲存驗證結論</button></div></div>' +
          '<h3>命中命盤清單（' + vr.matchedCount + '）</h3>' +
          (vr.matches.length ? vr.matches.map((m, i) => '<button type="button" class="cand" data-vload="' + i + '"><b>' + escHtml(m.sample.title) + '</b>　' + escHtml(m.sample.subtitle) + '｜落點：' + escHtml(m.palaces.join('、')) + (m.events.length ? '<br>📌 事件：' + escHtml(m.events.map((e) => e.year + ' ' + e.title).join('；')) : '') + '</button>').join('') : '<p class="meta">目前樣本尚未出現符合此格的命盤。</p>');
      } else if (view === 'classics') {
        const groups = groupMode === 'table'
          ? E.groupByClassicTable(raw, query)
          : (groupMode === 'star' ? E.groupByStar(raw, query, Z) : E.groupByChapter(raw, query));
        const badgeOf = (cp) => {
          const ct = cp.classicTable;
          if (!ct) return '';
          if (ct.strictStatus === 'unreachable') return '・幾何無解';
          if (ct.unit === '運限') return '・運限格';
          if (ct.strictStatus === 'disputed') return '・古注分歧';
          return '';
        };
        html += '<div class="synform"><button type="button" class="chip" id="encyBackHub">‹ 返回小百科</button>' +
          '<button type="button" class="chip' + (groupMode === 'book' ? ' on' : '') + '" id="encyModeBook">古書</button>' +
          '<button type="button" class="chip' + (groupMode === 'star' ? ' on' : '') + '" id="encyModeStar">主星</button>' +
          '<button type="button" class="chip' + (groupMode === 'table' ? ' on' : '') + '" id="encyModeTable">四張格表</button>' +
          '<button type="button" class="chip" id="encyMyMarksBtn">🟡 我的劃線（' + clsMarks.length + '）</button></div>' +
          '<div class="synform"><input id="encyQ" type="search" placeholder="搜尋 ' + raw.patterns.length + ' 格" value="' + escHtml(query) + '"></div>' +
          '<div class="ency-split"><div class="ency-nav">' +
          groups.map((g) => '<button type="button" class="' + (activeKey === g.key ? 'on' : '') + '" data-enav="' + escHtml(g.key) + '">' + escHtml(g.shortLabel) + ' (' + g.patterns.length + ')</button>').join('') +
          '</div><div>' +
          groups.map((g) => '<div id="esec_' + escHtml(g.key) + '" style="margin-bottom:14px"><div class="ency-card-t"><span>' + escHtml(g.label) + '</span><span class="meta">' + g.patterns.length + ' 格</span></div><div class="ency-grid">' +
            g.patterns.map((cp) => '<button type="button" class="ency-pbtn' + (hitById[cp.id] ? ' hit' : '') + '" data-epat="' + escHtml(cp.id) + '">' + (markedIdx.has(cp.index) ? '🟡 ' : '') + escHtml(cp.name + badgeOf(cp)) + (hitById[cp.id] ? ' ★' : '') + '</button>').join('') +
            '</div></div>').join('') +
          '</div></div>';
      } else if (view === 'detail' && curPattern) {
        const cp = curPattern;
        const ch = raw.chapters.find((c) => c.id === cp.chapter);
        const hits = hitById[cp.id] || [];
        const marks = SM ? E.marksForClassicalPattern(SM, L, cp) : [];
        const fullTxt = E.patternFullText(cp);
        const segs = SM ? SM.segments(fullTxt, marks.map((m) => m[1])) : [{ text: fullTxt, color: null }];
        const tLinks = E.linkTeacherEntries(cp, teachEntries());
        const ct = cp.classicTable;
        const ctStatus = ct ? (ct.strictStatus === 'unreachable' ? '幾何無解' : (ct.strictStatus === 'disputed' ? '古注分歧' : '可演繹')) : '';
        html += '<div class="synform"><button type="button" class="chip" id="encyBackCls">‹ 返回古書格局</button>' +
          '<button type="button" class="chip" id="encyBmBtn">' + (marks.some(([k]) => SM && k === SM.bookmarkKey(E.CLASSIC_BOOK_ID, cp.index)) ? '★ 已書籤' : '☆ 書籤') + '</button>' +
          (cp.sourceRef && textsLib ? '<button type="button" class="chip" id="encyGoSourceRef">📖 查看古籍原文出處</button>' : '') +
          '</div>' +
          '<h3>' + escHtml(cp.name) + '（' + escHtml(ch ? ch.short : cp.chapter) + '・' + escHtml(cp.kind) + '）</h3>' +
          (hits.length ? '<div class="ency-box" style="border-color:#b3862c"><b>本盤命中！</b> 落於：' + escHtml(hits.map((h) => h.palaceName).join('、')) + '</div>' : '') +
          '<div class="ency-box"><b>古書原文</b><p style="margin:4px 0 0">' + escHtml(cp.original) + '</p></div>' +
          '<div class="ency-box"><b>白話翻譯</b><p style="margin:4px 0 0">' + escHtml(cp.plain) + '</p></div>' +
          '<div class="ency-box"><b>成格條件</b><p style="margin:4px 0 0">' + escHtml(cp.condition) + '</p></div>' +
          '<div class="ency-box"><b>名家怎麼看</b><p style="margin:4px 0 0">' + escHtml(cp.mastersView) + '</p></div>' +
          (ct ? '<div class="ency-box"><b>《全書》卷一〈' + escHtml(ct.table) + '〉第 ' + ct.no + ' 格（' + escHtml(ct.unit + '・' + ctStatus) + '）</b>' +
            (ct.note ? '<p style="margin:4px 0 0">卷一原注：' + escHtml(ct.note) + '</p>' : '') +
            (ct.geometryWhy ? '<p class="meta" style="margin:4px 0 0">數理幾何驗證：' + escHtml(ct.geometryWhy) + '</p>' : '') +
            '</div>' : '') +
          '<div class="ency-box"><b>劃線與個人筆記</b>' +
          (marks.length ? '<div style="margin:6px 0;line-height:1.6">' + segs.map((s) => s.color ? '<mark class="ency-hl-' + escHtml(s.color) + '">' + escHtml(s.text) + '</mark>' : escHtml(s.text).replace(/\n/g, '<br>')).join('') + '</div>' : '') +
          marks.map(([k, v]) => '<div style="display:flex;justify-content:space-between;align-items:center;border-top:1px solid var(--line);padding:4px 0"><span>' + escHtml(v.kind === 'bookmark' ? '🔖 書籤：' + (v.note || cp.name) : '🖍 ' + v.quote + (v.note ? '（' + v.note + '）' : '')) + '</span><button type="button" class="chip" data-delmark="' + escHtml(k) + '">刪</button></div>').join('') +
          '<div class="synform" style="margin-top:8px"><input id="encyHlQuote" value="' + escHtml(cp.original) + '" placeholder="輸入本頁欲劃線文句"><input id="encyHlNote" placeholder="筆記（選填）"><select id="encyHlColor"><option value="yellow">黃</option><option value="green">綠</option><option value="pink">粉</option></select><button type="button" class="go" id="encyHlSave">儲存劃線</button></div></div>' +
          (tLinks.length ? '<div class="ency-box"><b>三位老師教材自動串聯</b>' + tLinks.map((t) => '<p style="margin:6px 0 0"><b>' + escHtml(t.teacher + '・' + t.title) + '</b><br>' + escHtml(t.summary) + '</p>').join('') + '</div>' : '');
      } else if (view === 'marks') {
        html += '<div class="synform"><button type="button" class="chip" id="encyBackCls">‹ 返回古書格局</button></div><h3>古書格局・我的劃線與筆記</h3>' +
          (clsMarks.length ? clsMarks.map((x) => {
            const [k, v] = x.entry;
            return '<div class="ency-box" style="display:flex;justify-content:space-between;gap:8px"><div style="cursor:pointer;flex:1" data-jumpMark="' + escHtml(x.pattern ? x.pattern.id : '') + '"><b>' + escHtml(x.pattern ? x.pattern.name : ('#' + v.page)) + '</b><br>' + escHtml(v.kind === 'bookmark' ? (v.note || '書籤') : (v.quote + (v.note ? '｜' + v.note : ''))) + '</div><button type="button" class="chip" data-delmark="' + escHtml(k) + '">刪</button></div>';
          }).join('') : '<p class="meta">尚未建立任何古書格局劃線。</p>');
      } else if (view === 'intro') {
        html += '<div class="synform"><button type="button" class="chip" id="encyBackHub">‹ 返回小百科</button><button type="button" class="chip" id="encyGoSn2">初探南派・北派 ›</button></div>' +
          '<h3>紫微斗數—初識命盤（8 段摘要預覽）</h3>' +
          E.INTRO_SECTIONS.map((s) => '<div class="ency-box"><b>' + escHtml(s.title) + '</b><p style="margin:4px 0">' + escHtml(s.subtitle) + '</p><p class="meta" style="margin:0">' + escHtml(s.coreFormula) + '<br>' + escHtml(s.previewNote) + '</p></div>').join('');
      } else if (view === 'sn') {
        const sampleChart = state.chart || Z.chartFromSolar({ y: 1990, m: 5, d: 15, h: 10, mi: 0 }, '男', schoolOpts());
        const sn = E.analyzeSouthNorth(Z, T, sampleChart, raw, basePat);
        html += '<div class="synform"><button type="button" class="chip" id="encyBackHub">‹ 返回小百科</button></div>' +
          '<h3>紫微斗數—初探南派・北派</h3>' +
          '<div class="ency-box"><b>兩大系統</b><table class="ency-tbl"><tr><th>比較項</th><th>南派（三合派）</th><th>北派（四化・飛星派）</th></tr>' +
          E.SOUTH_NORTH_SYSTEM_TABLE.map((r) => '<tr><td><b>' + escHtml(r.aspect) + '</b></td><td>' + escHtml(r.south) + '</td><td>' + escHtml(r.north) + '</td></tr>').join('') +
          '</table>' + E.SOUTH_NORTH_DETAIL_COMPARE.map(([k, v]) => '<p style="margin:6px 0 0"><b>' + escHtml(k) + '：</b>' + escHtml(v) + '</p>').join('') + '</div>' +
          '<div class="ency-box"><b>同一張盤' + (state.chart ? '（目前命盤）' : '（示範盤）') + '</b><p class="meta">' + escHtml(sn.chartSummary) + '</p>' +
          '<p><b>南派視角：</b>命宮 ' + escHtml(sn.mingBrightnessSummary) + '；' + escHtml(sn.shenInfo) + '；格局：' + escHtml(sn.matchedClassics.length ? sn.matchedClassics.map((h) => h.pattern.name).join('、') : '以三方星情論斷') + '</p>' +
          '<p><b>北派視角：</b>來因宮 ' + escHtml(sn.laiyinPalace) + '；' + escHtml(sn.natalHuaRows.join('；')) + '</p>' +
          '<p class="meta"><b>合參：</b>' + escHtml(sn.synthesisComment) + '</p></div>' +
          '<div class="ency-box"><b>派別地圖</b>' + E.SOUTH_NORTH_SCHOOL_MAP.map((m) => '<p style="margin:6px 0 0"><b>' + escHtml(m.group + '｜' + m.name) + '</b>：' + escHtml(m.focus + ' — ' + m.notes) + '</p>').join('') + '</div>' +
          '<div class="ency-box"><b>共同古籍</b>' + E.COMMON_CLASSIC_BOOKS.map((b) => '<div style="display:flex;justify-content:space-between;align-items:center;padding:4px 0"><span><b>' + escHtml(b.title) + '</b>（' + escHtml(b.era) + '）</span><button type="button" class="chip" data-echap="' + escHtml(b.chapterId) + '">看格局 ›</button></div>').join('') + '</div>';
      } else if (view === 'texts' && textsLib) {
        const books = textsLib.books || [];
        const curBook = books.find((b) => b.slug === textBookSlug) || books[0];
        const chaps = (curBook && curBook.chapters) || [];
        const curChap = chaps.find((c) => c.id === textChapId) || chaps[0];
        const searching = !!textQuery.trim();
        const searchHits = searching ? E.searchClassicalTexts(textsLib, textQuery) : [];
        const patById = new Map((raw.patterns || []).map((p) => [p.id, p]));
        const renderPara = (p, srcLabel) => {
          const isHl = highlightParaId && p.id === highlightParaId;
          const chips = (p.patternIds || []).map((pid) => {
            const pat = patById.get(pid);
            return '<button type="button" class="chip" data-tpat="' + escHtml(pid) + '">' + escHtml(pat ? pat.name : pid) + ' ›</button>';
          }).join('');
          return '<div class="ency-box"' + (isHl ? ' id="epara_target" style="border-color:#b3862c;background:rgba(179,134,44,0.10)"' : '') + '>' +
            (srcLabel ? '<div class="meta" style="color:#b3862c;font-weight:700">' + escHtml(srcLabel) + '</div>' : '') +
            '<div style="display:flex;justify-content:space-between;align-items:center"><b>' + escHtml(p.title || ('第 ' + p.idx + ' 段')) + '</b>' +
            (isHl ? '<span class="ency-chip">目前出處</span>' : '') + '</div>' +
            '<p style="margin:6px 0 0;line-height:1.65">' + escHtml(p.text || '') + '</p>' +
            (textShowPlain && p.plain ? '<p class="meta" style="margin:6px 0 0;line-height:1.5">白話：' + escHtml(p.plain) + '</p>' : '') +
            (chips ? '<div class="synform" style="margin-top:8px">' + chips + '</div>' : '') +
            '</div>';
        };
        html += '<div class="synform"><button type="button" class="chip" id="encyBackHub">‹ 返回小百科</button>' +
          '<button type="button" class="chip' + (textShowPlain ? ' on' : '') + '" id="encyTextPlainBtn">' + (textShowPlain ? '白話語譯：開' : '白話語譯：關') + '</button></div>' +
          '<div class="synform"><input id="encyTextQ" type="search" placeholder="跨書檢索《全書》《骨髓賦》《全集》…" value="' + escHtml(textQuery) + '"></div>';
        if (searching) {
          html += '<p class="meta">檢索結果：共 ' + searchHits.length + ' 段</p>' +
            (searchHits.length ? searchHits.map((h) => renderPara(h.paragraph, h.book.title + '・' + h.chapter.title)).join('') : '<p class="meta">查無符合關鍵字的古籍段落。</p>');
        } else if (curBook) {
          html += '<div class="synform">' + books.map((b) => '<button type="button" class="chip' + (b.slug === curBook.slug ? ' on' : '') + '" data-tbook="' + escHtml(b.slug) + '">' + escHtml(b.title) + '</button>').join('') + '</div>' +
            (chaps.length ? '<div class="synform">' + chaps.map((c) => '<button type="button" class="chip' + (curChap && c.id === curChap.id ? ' on' : '') + '" data-tchap="' + escHtml(c.id) + '">' + escHtml(c.title) + ' (' + (c.paragraphs || []).length + ')</button>').join('') + '</div>' : '') +
            '<div class="ency-box"><b>' + escHtml(curBook.title + '（' + curBook.dynasty + '・' + curBook.author + '）') + '</b>' +
            (curBook.intro ? '<p class="meta" style="margin:4px 0 0">' + escHtml(curBook.intro) + '</p>' : '') +
            (curChap && curChap.subtitle ? '<p class="meta" style="margin:4px 0 0">' + escHtml(curChap.title + '：' + curChap.subtitle) + '</p>' : '') +
            '</div>' +
            (curChap ? (curChap.paragraphs || []).map((p) => renderPara(p, null)).join('') : '');
        }
      } else if (view === 'dingza' && state.chart) {
        const dzHits = E.detectDingZa(Z, state.chart, { shensha: window.Shensha });
        html += '<div class="synform"><button type="button" class="chip" id="encyBackHub">‹ 返回小百科</button></div>' +
          '<h3>本盤〈定雜局〉運限格（大限／流年）</h3>' +
          '<p class="meta">《紫微斗數全書》卷一〈定雜局〉共 8 條皆論大限與流年行運吉凶，不混入本命格局評分。</p>' +
          (dzHits.length
            ? dzHits.map((h) => '<div class="ency-box"><b>#' + h.no + ' ' + escHtml(h.name) + '（' + escHtml(h.unit + ' ' + h.startAge + '–' + h.endAge + ' 歲・' + h.palaceName) + '）</b>' +
                '<p style="margin:4px 0 0">原注：' + escHtml(h.note) + (h.detail ? '<br>' + escHtml(h.detail) : '') + '</p>' +
                '<p class="meta" style="margin:4px 0 0">判定性質：' + (h.status === 'disputed' ? '古注分歧（採通用現代運算定義）' : '可演繹') + '</p></div>').join('')
            : '<p class="meta">本盤各大限及流年暫無觸發〈定雜局〉條目。</p>');
      }

      showSheet(html);
      const bind = (id, fn) => { const el = $(id); if (el) el.onclick = fn; };
      bind('encyTab0', () => { tab = 0; render(); });
      bind('encyTab1', () => { tab = 1; render(); });
      bind('encyTab2', () => { tab = 2; render(); });
      bind('encyGoClassics', () => { view = 'classics'; render(); });
      bind('encyGoTexts', () => { highlightParaId = null; view = 'texts'; render(); });
      bind('encyGoDingZa', () => { view = 'dingza'; render(); });
      bind('encyGoIntro', () => { view = 'intro'; render(); });
      bind('encyGoSn', () => { view = 'sn'; render(); });
      bind('encyGoSn2', () => { view = 'sn'; render(); });
      bind('encyBackHub', () => { view = 'hub'; render(); });
      bind('encyBackCls', () => { view = 'classics'; render(); });
      bind('encyModeBook', () => { groupMode = 'book'; activeKey = (raw.chapters && raw.chapters[0] && raw.chapters[0].id) || 'taiwei'; render(); });
      bind('encyModeStar', () => { groupMode = 'star'; const gs = E.groupByStar(raw, '', Z); activeKey = (gs[0] && gs[0].key) || ''; render(); });
      bind('encyModeTable', () => { groupMode = 'table'; const gs = E.groupByClassicTable(raw, ''); activeKey = (gs[0] && gs[0].key) || ''; render(); });
      bind('encyTextPlainBtn', () => { textShowPlain = !textShowPlain; render(); });
      bind('encyGoSourceRef', () => {
        if (!curPattern || !curPattern.sourceRef || !textsLib) return;
        const found = E.findClassicalParagraph(textsLib, curPattern.sourceRef);
        if (found) {
          textBookSlug = found.book.slug;
          textChapId = found.chapter.id;
          highlightParaId = found.paragraph.id;
          textQuery = '';
        }
        view = 'texts';
        render();
        const tgt = $('epara_target');
        if (tgt && tgt.scrollIntoView) tgt.scrollIntoView({ behavior: 'smooth', block: 'start' });
      });
      bind('encyMyMarksBtn', () => { view = 'marks'; render(); });
      bind('encySrcRec', () => { sampleSource = 'records'; expandedStat = null; render(); });
      bind('encySrcEx', () => { sampleSource = 'examples'; expandedStat = null; render(); });
      if ($('encyStatDim')) $('encyStatDim').onchange = () => { statDim = $('encyStatDim').value; expandedStat = null; render(); };
      if ($('encyVerifySel')) $('encyVerifySel').onchange = () => { verifyPid = $('encyVerifySel').value; render(); };
      if ($('encyQ')) $('encyQ').oninput = () => { query = $('encyQ').value; render(); const q = $('encyQ'); if (q) { q.focus(); try { q.setSelectionRange(query.length, query.length); } catch (_) {} } };
      if ($('encyTextQ')) $('encyTextQ').oninput = () => { textQuery = $('encyTextQ').value; render(); const q = $('encyTextQ'); if (q) { q.focus(); try { q.setSelectionRange(textQuery.length, textQuery.length); } catch (_) {} } };

      const content = $('sheetContent');
      if (!content) return;
      content.querySelectorAll('[data-enav]').forEach((el) => {
        el.onclick = () => { activeKey = el.getAttribute('data-enav'); render(); const sec = $('esec_' + activeKey); if (sec && sec.scrollIntoView) sec.scrollIntoView({ behavior: 'smooth', block: 'start' }); };
      });
      content.querySelectorAll('[data-epat]').forEach((el) => {
        el.onclick = () => { const pid = el.getAttribute('data-epat'); curPattern = raw.patterns.find((p) => p.id === pid); view = 'detail'; render(); };
      });
      content.querySelectorAll('[data-epstat]').forEach((el) => {
        el.onclick = () => { const pid = el.getAttribute('data-epstat'); expandedStat = expandedStat === pid ? null : pid; render(); };
      });
      content.querySelectorAll('[data-edstat]').forEach((el) => {
        el.onclick = () => { const val = el.getAttribute('data-edstat'); expandedStat = expandedStat === val ? null : val; render(); };
      });
      const sampleInputOf = (s) => {
        if (s.record) return s.record;
        const ch = s.chart;
        const bs = ch.birthSolar || { y: ch.birthY, m: ch.birthM, d: ch.birthD, h: ch.birthH || 0, mi: 0 };
        const p2 = (n) => String(n).padStart(2, '0');
        return { date: bs.y + '-' + p2(bs.m) + '-' + p2(bs.d), time: ch.birthTime || (p2(bs.h || 0) + ':' + p2(bs.mi || 0)), gender: ch.gender, place: '' };
      };
      content.querySelectorAll('[data-eload]').forEach((el) => {
        el.onclick = () => {
          const samples = getSamples(sampleSource);
          const pid = el.getAttribute('data-eload');
          const target = raw.patterns.find((x) => x.id === pid);
          if (!target) return;
          const vr = E.verifyClassicalPattern(Z, target, samples, raw, basePat, readAllEvents());
          const m = vr.matches[+el.getAttribute('data-idx')];
          if (!m) return;
          closeSheet();
          applyInput(sampleInputOf(m.sample));
        };
      });
      content.querySelectorAll('[data-eloadrec]').forEach((el) => {
        el.onclick = () => {
          const samples = getSamples(sampleSource);
          const s = samples.find((x) => x.id === el.getAttribute('data-eloadrec'));
          if (!s) return;
          closeSheet();
          applyInput(sampleInputOf(s));
        };
      });
      content.querySelectorAll('[data-echap]').forEach((el) => {
        el.onclick = () => { activeKey = el.getAttribute('data-echap'); groupMode = 'book'; view = 'classics'; render(); };
      });
      content.querySelectorAll('[data-tbook]').forEach((el) => {
        el.onclick = () => {
          textBookSlug = el.getAttribute('data-tbook');
          const b = textsLib && (textsLib.books || []).find((x) => x.slug === textBookSlug);
          textChapId = (b && b.chapters && b.chapters[0] && b.chapters[0].id) || '';
          highlightParaId = null;
          render();
        };
      });
      content.querySelectorAll('[data-tchap]').forEach((el) => {
        el.onclick = () => { textChapId = el.getAttribute('data-tchap'); highlightParaId = null; render(); };
      });
      content.querySelectorAll('[data-tpat]').forEach((el) => {
        el.onclick = () => {
          const pid = el.getAttribute('data-tpat');
          const found = raw.patterns.find((p) => p.id === pid);
          if (!found) return;
          curPattern = found;
          view = 'detail';
          render();
        };
      });
      content.querySelectorAll('[data-jumpMark]').forEach((el) => {
        el.onclick = () => { const pid = el.getAttribute('data-jumpMark'); if (!pid) return; curPattern = raw.patterns.find((p) => p.id === pid); view = 'detail'; render(); };
      });
      content.querySelectorAll('[data-delmark]').forEach((el) => {
        el.onclick = () => {
          const k = el.getAttribute('data-delmark');
          const v = learning()[k];
          if (v && SM) putLearning(k, SM.removed(v));
          render();
        };
      });
      content.querySelectorAll('[data-everdict]').forEach((el) => {
        el.onclick = () => {
          const target = raw.patterns.find((x) => x.id === verifyPid) || raw.patterns[0];
          const v = el.getAttribute('data-everdict');
          const noteEl = $('encyVNote');
          putLearning(E.theoryNoteKey(target.id), E.buildTheoryNoteValue(target.id, v, noteEl ? noteEl.value : ''));
          render();
        };
      });
      bind('encyVSave', () => {
        const target = raw.patterns.find((x) => x.id === verifyPid) || raw.patterns[0];
        const prev = E.readTheoryNote(learning(), target.id);
        const noteEl = $('encyVNote');
        putLearning(E.theoryNoteKey(target.id), E.buildTheoryNoteValue(target.id, (prev && prev.verdict) || '待驗證', noteEl ? noteEl.value : ''));
        render();
      });
      content.querySelectorAll('[data-vload]').forEach((el) => {
        el.onclick = () => {
          const samples = getSamples(sampleSource);
          const target = raw.patterns.find((x) => x.id === verifyPid) || raw.patterns[0];
          const vr = E.verifyClassicalPattern(Z, target, samples, raw, basePat, readAllEvents());
          const idx = +el.getAttribute('data-vload');
          const m = vr.matches[idx];
          if (!m) return;
          closeSheet();
          applyInput(sampleInputOf(m.sample));
        };
      });
      bind('encyBmBtn', () => {
        if (!SM || !curPattern) return;
        const k = SM.bookmarkKey(E.CLASSIC_BOOK_ID, curPattern.index);
        const old = learning()[k];
        if (old && !old.deleted) putLearning(k, SM.removed(old));
        else putLearning(...SM.bookmark(E.CLASSIC_BOOK_ID, curPattern.index, curPattern.name));
        render();
      });
      bind('encyHlSave', () => {
        if (!SM || !curPattern) return;
        const q = ($('encyHlQuote') && $('encyHlQuote').value) || '';
        const n = ($('encyHlNote') && $('encyHlNote').value) || '';
        const c = ($('encyHlColor') && $('encyHlColor').value) || 'yellow';
        try {
          putLearning(...SM.highlight(E.patternFullText(curPattern), E.CLASSIC_BOOK_ID, curPattern.index, q, 0, c, n));
          render();
        } catch (err) { alert(err && err.message ? err.message : String(err)); }
      });
    }

    render();
  }

  function openPerpetualCalendarModal() {
    const PC = window.PerpetualCalendar;
    if (!PC) return;
    const now = new Date();
    let proMode = prefs().calendarProMode === true;
    let solarBanner = PC.normalizeSolarBannerMode(prefs().calendarSolarBanner);
    let focusedTermIndex = null;
    let displayYear = Math.max(1600, Math.min(2600, now.getFullYear()));
    let displayMonth = now.getMonth() + 1;
    let selectedDay = now.getDate();
    let tab = 0; // 0: 月曆, 1: 節氣, 2: 工具/找吉日, 3: 命理工具
    let monthFilter = 'none';
    let monthGzQuery = '';
    let showBirthdays = true;
    let showEvents = true;

    let convSY = displayYear, convSM = displayMonth, convSD = selectedDay;
    const initL = Z.toLunar({ y: convSY, m: convSM, d: convSD });
    let convLY = initL.year, convLM = initL.month, convLD = initL.day, convLLeap = initL.isLeap, convMsg = '';
    let diffA = displayYear + '-' + String(displayMonth).padStart(2, '0') + '-' + String(selectedDay).padStart(2, '0');
    const dtB = new Date(Date.UTC(displayYear, displayMonth - 1, selectedDay) + 100 * 86400000);
    let diffB = dtB.getUTCFullYear() + '-' + String(dtB.getUTCMonth() + 1).padStart(2, '0') + '-' + String(dtB.getUTCDate()).padStart(2, '0');
    let offsetDays = 100;
    let ageZodiacFilter = '';

    let yiKeyword = '', avoidZodiac = '', avoidTaboo = true, huangDaoOnly = false, weekendOnly = false, spanDays = 90;
    let gzYear = '', gzMonth = '', gzDay = '甲子', gzStart = 1950, gzEnd = 2050, gzHits = [];

    const readEvents = () => {
      try {
        const ex = readAppExtra();
        return Array.isArray(ex.events) ? ex.events : [];
      } catch (_) { return []; }
    };

    const matchesFilter = (item) => {
      if (monthFilter === 'tianshe') return item.isTianShe;
      if (monthFilter === 'huangdao') return item.isHuangDao;
      if (monthFilter === 'term') return !!item.termToday;
      if (monthFilter === 'gz') return !!monthGzQuery.trim() && item.dayGz.includes(monthGzQuery.trim());
      return false;
    };

    const fmtYmdMs = (ms) => {
      const dt = new Date(ms);
      return dt.getUTCFullYear() + '-' + String(dt.getUTCMonth() + 1).padStart(2, '0') + '-' + String(dt.getUTCDate()).padStart(2, '0');
    };
    const fmtMdMs = (ms) => {
      const dt = new Date(ms);
      return (dt.getUTCMonth() + 1) + '/' + dt.getUTCDate();
    };
    const renderSolarHero = (info) => {
      const meta = PC.solarTermMeta(info.prevTerm.index);
      const houIdx = PC.houIndexOf(info.daysSincePrevTerm);
      const ratio = PC.termProgressRatio(info.daysSincePrevTerm, info.daysToNextTerm);
      const pct = (ratio * 100).toFixed(1) + '%';
      const prevYmd = fmtYmdMs(info.prevTerm.at);
      const nextYmd = fmtYmdMs(info.nextTerm.at);
      const isJiePrev = (info.prevTerm.index * 15 - 315) % 30 === 0;
      return '<div id="pcalSolarHero" class="pcal-hero' + (solarBanner === 'minimal' ? ' minimal' : '') + '" style="--st-accent:' + meta.accent + '">' +
        (solarBanner === 'full' ? '<div class="pcal-hero-bg" style="background-image:url(\'' + escHtml(meta.assetPath) + '\')"></div>' : '') +
        '<div class="pcal-hero-fade"></div>' +
        '<div class="pcal-hero-body">' +
        '  <div class="pcal-hero-head">' +
        '    <span class="pcal-hero-season" style="color:' + meta.accent + '">' + escHtml(meta.season) + '季</span>' +
        '    <span class="pcal-hero-title">' + escHtml(meta.name) + '</span>' +
        '    <span class="pcal-hero-jie" style="background:' + (isJiePrev ? '#b3121b' : '#14508c') + '">' + (isJiePrev ? '節' : '氣') + '</span>' +
        (info.seasonTag ? '<span class="pill" style="color:' + meta.accent + '">' + escHtml(info.seasonTag) + '</span>' : '') +
        (info.moonPhase ? '<span style="font-size:12px">' + escHtml(info.moonPhase) + '</span>' : '') +
        '  </div>' +
        '  <div class="pcal-hero-meta">' + info.y + '/' + info.m + '/' + info.d + ' 星期' + escHtml(info.weekdayName) + ' · 農曆 ' + escHtml(info.lunarFull) + '</div>' +
        '  <div class="pcal-hero-hous">' +
        '    <span class="pcal-hero-hou" style="color:' + meta.accent + '">' + meta.houIcons[houIdx] + ' ' + PC.houStageLabel(houIdx) + '・' + escHtml(meta.hous[houIdx]) + ' · 第 ' + (info.daysSincePrevTerm + 1) + ' 天</span>' +
        (info.termToday ? '<span class="pcal-hero-hou" style="color:#b3121b;border-color:rgba(179,18,27,0.4)">✦ 今日 ' + PC.formatHm(info.termToday.at) + ' 交' + escHtml(info.termToday.name) + '</span>' : '') +
        '  </div>' +
        '</div>' +
        '<div id="pcalHouTl" class="pcal-tl">' +
        '  <div class="pcal-tl-ends">' +
        '    <span class="pcal-tl-end" data-pcal-jump="' + prevYmd + '"><span style="display:inline-block;width:7px;height:7px;border-radius:50%;background:' + (isJiePrev ? '#b3121b' : '#14508c') + '"></span>' + escHtml(info.prevTerm.name) + ' ' + fmtMdMs(info.prevTerm.at) + ' ' + PC.formatHm(info.prevTerm.at) + '</span>' +
        '    <span class="pcal-tl-end" style="color:' + meta.accent + '" data-pcal-jump="' + nextYmd + '">' + escHtml(info.nextTerm.name) + ' ' + (info.daysToNextTerm === 0 ? '今日' : '還有 ' + info.daysToNextTerm + ' 天') + ' →</span>' +
        '  </div>' +
        '  <div class="pcal-tl-rail"><div class="pcal-tl-track">' +
        '    <div class="pcal-tl-fill" style="width:' + pct + ';background:' + meta.accent + '"></div>' +
        [16, 50, 84].map((p) => '<span class="pcal-tl-tick" style="left:' + p + '%;background:' + (ratio * 100 >= p ? meta.accent : '#ccc5b8') + '"></span>').join('') +
        '    <span class="pcal-tl-dot" style="left:' + pct + ';background:' + meta.accent + '"></span>' +
        '  </div></div>' +
        '  <div class="pcal-tl-hous">' + [0, 1, 2].map((i) =>
          '<span class="' + (i === houIdx ? 'on' : '') + '" style="' + (i === houIdx ? 'color:' + meta.accent : '') + '">' + meta.houIcons[i] + ' ' + PC.houStageLabel(i) + '・' + escHtml(meta.hous[i]) + '</span>'
        ).join('') + '</div>' +
        (proMode && info.termToday ? '<div class="pcal-tl-hours">' + info.hours.map((h) =>
          '<span class="pcal-tl-hr' + (h.hasSolarTerm ? ' on' : '') + '">' + (h.hasSolarTerm ? '✦' : '') + Z.ZHI[h.zhiIndex] + '</span>'
        ).join('') + '</div>' : '') +
        '</div></div>';
    };

    function render() {
      readyAlmanac(() => !!$('pcalRoot'), render);
      const grid = PC.monthGrid(displayYear, displayMonth);
      const selected = grid.find((x) => x && x.d === selectedDay) || PC.dayInfo(displayYear, displayMonth, selectedDay);
      const marks = PC.monthPersonalMarkers(
        displayYear,
        displayMonth,
        showBirthdays ? history() : [],
        showEvents ? readEvents() : []
      );
      const tabs = proMode ? ['月曆', '24 節氣', '黃曆找吉日', '命理工具'] : ['月曆', '24 節氣', '常用工具'];
      if (!proMode && tab > 2) tab = 2;

      let html = '<div id="pcalRoot"><div class="pcal-top">' +
        '<h2 style="margin:0">📆 萬年曆</h2>' +
        '<div style="display:flex;gap:6px;align-items:center;flex-wrap:wrap">' +
        '  <select id="pcalBannerMode" aria-label="節氣背景顯示" style="font-size:12px;padding:3px 6px">' +
        '    <option value="full"' + (solarBanner === 'full' ? ' selected' : '') + '>風景橫幅</option>' +
        '    <option value="minimal"' + (solarBanner === 'minimal' ? ' selected' : '') + '>僅時間軸</option>' +
        '    <option value="off"' + (solarBanner === 'off' ? ' selected' : '') + '>關閉橫幅</option>' +
        '  </select>' +
        '  <div class="pcal-seg">' +
        '    <button type="button" id="pcalModeGen" class="' + (!proMode ? 'on' : '') + '">一般</button>' +
        '    <button type="button" id="pcalModePro" class="' + (proMode ? 'on' : '') + '">命理師</button>' +
        '  </div>' +
        '  <button type="button" class="mini" id="pcalTodayBtn">今天</button>' +
        '</div></div>';

      html += '<div class="dsrow" style="margin-bottom:8px">' +
        tabs.map((t, i) => '<button type="button" class="pchip' + (tab === i ? ' on' : '') + '" data-pcal-tab="' + i + '">' + t + '</button>').join('') +
        '</div>';

      if (tab === 0) {
        const firstDay = grid.find(Boolean);
        let left = '<div class="cal-header">' +
          '<button type="button" class="mini" id="pcalPrevM">◀ 上月</button>' +
          '<div style="text-align:center"><b id="pcalTitle">' + displayYear + ' 年 ' + displayMonth + ' 月（' + PC.minguoYearLabel(displayYear) + '）</b>' +
          '<div class="meta">' + escHtml(firstDay.baziYearGz + '年・屬' + firstDay.zodiac) + '</div></div>' +
          '<button type="button" class="mini" id="pcalNextM">下月 ▶</button>' +
          '</div>';
        left += '<div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:6px;align-items:center">' +
          '<input id="pcalJumpY" type="number" min="1600" max="2600" value="' + displayYear + '" style="width:78px">' +
          '<select id="pcalJumpM">' + Array.from({ length: 12 }, (_, i) => '<option value="' + (i + 1) + '"' + (displayMonth === i + 1 ? ' selected' : '') + '>' + (i + 1) + '月</option>').join('') + '</select>' +
          '<button type="button" class="mini" id="pcalJumpGo">跳轉</button>' +
          '<label style="font-size:11px"><input type="checkbox" id="pcalShowBd"' + (showBirthdays ? ' checked' : '') + '> 親友生日</label>' +
          '<label style="font-size:11px"><input type="checkbox" id="pcalShowEv"' + (showEvents ? ' checked' : '') + '> 事件日誌</label>' +
          '</div>';
        if (proMode) {
          left += '<div class="dsrow" style="margin-bottom:6px">' +
            [['tianshe', '天赦日'], ['huangdao', '黃道日'], ['term', '節氣日'], ['gz', '指定日干支']].map(([k, lbl]) =>
              '<button type="button" class="pchip' + (monthFilter === k ? ' on' : '') + '" data-pcal-flt="' + k + '">' + lbl + '</button>'
            ).join('') +
            (monthFilter === 'gz' ? '<input id="pcalGzQ" placeholder="例：甲子" value="' + escHtml(monthGzQuery) + '" style="width:76px">' : '') +
            '</div>';
        }
        left += '<div class="cal-weekdays"><span style="color:#c62828">日</span><span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span style="color:#c62828">六</span></div>';
        left += '<div class="cal-grid">';
        grid.forEach((it) => {
          if (!it) { left += '<div></div>'; return; }
          const isSel = it.d === selectedDay;
          const isToday = it.y === now.getFullYear() && it.m === (now.getMonth() + 1) && it.d === now.getDate();
          const hit = proMode && matchesFilter(it);
          const dm = marks[it.d] || [];
          const sub = it.termToday ? it.termToday.name : (it.festivals[0] || it.lunarShort);
          const cls = ['pcal-cell', isSel ? 'sel' : '', hit ? 'hit' : '', isToday ? 'today' : ''].filter(Boolean).join(' ');
          left += '<div class="' + cls + '" data-pcal-day="' + it.d + '">' +
            '<div><b style="color:' + (it.isWeekend ? '#c62828' : 'inherit') + '">' + it.d + '</b>' +
            (it.isTianShe ? '<span style="color:#2e7d32;font-size:9px">★</span>' : '') +
            (dm.length ? '<span style="color:#1565c0;font-size:9px">●</span>' : '') +
            '</div>' +
            '<div class="pcal-sub" style="color:' + (it.termToday ? (it.termToday.isJie ? '#c62828' : '#1565c0') : 'var(--muted)') + '">' + escHtml(sub) + '</div>' +
            (proMode ? '<div class="pcal-gz">' + escHtml(it.dayGz + (it.tabooTags[0] ? ' ' + it.tabooTags[0] : (it.almanac ? ' ' + it.almanac.zhiXing : ''))) + '</div>' : '') +
            '</div>';
        });
        left += '</div>';

        const a = selected.almanac;
        const dm = marks[selected.d] || [];
        const tags = [
          ...selected.festivals.map((x) => '<span class="pill">' + escHtml(x) + '</span>'),
          ...(proMode ? selected.baiBaiTags.map((x) => '<span class="pill">' + escHtml(x) + '</span>') : []),
          ...(selected.seasonTag ? ['<span class="pill">' + escHtml(selected.seasonTag) + '</span>'] : []),
          ...selected.auspiciousTags.map((x) => '<span class="pill" style="color:#2e7d32">' + escHtml(x) + '</span>'),
          ...(proMode ? selected.tabooTags.map((x) => '<span class="pill" style="color:#c62828">' + escHtml(x) + '</span>') : []),
        ].join(' ');
        let right = '<div class="cal-detail-card">' +
          '<div style="display:flex;justify-content:space-between;align-items:center"><b>' +
          selected.y + '年' + selected.m + '月' + selected.d + '日 星期' + selected.weekdayName + '</b>' +
          '<span>' + escHtml(selected.moonPhase) + '</span></div>' +
          '<p class="meta">' + escHtml(selected.minguoText + ' · 第' + selected.weekOfYear + '週（全年第' + selected.dayOfYear + '天）· ' + selected.constellation) + '</p>' +
          '<p><b>農曆 ' + escHtml(selected.lunarFull) + '</b>（屬' + escHtml(selected.zodiac) + '・' + (selected.lunarMonthDays === 30 ? '大月' : '小月') + '）</p>' +
          '<p style="background:rgba(138,109,59,0.08);padding:6px 8px;border-radius:6px;font-size:12px"><b>節氣：</b>' + escHtml(selected.termProgressText) + '</p>' +
          (tags ? '<p>' + tags + '</p>' : '') +
          (dm.length ? '<p style="font-size:12px;color:#1565c0">' + dm.map((x) => (x.isBirthday ? '🎂 ' : '📌 ') + escHtml(x.label)).join('<br>') + '</p>' : '');
        if (!proMode) {
          right += '<p><b>干支：</b>' + escHtml(selected.baziYearGz + '年 ' + selected.baziMonthGz + '月 ' + selected.dayGz + '日') + '</p>';
          if (a) {
            right += '<p><b>黃曆：</b>' + escHtml(a.zhiXing + '日 · ' + a.tianShen + (a.huangDao ? '黃道' : '黑道') + ' · ' + a.chong + ' ' + a.sha) + '</p>' +
              '<p class="alm-yi"><b>宜：</b>' + escHtml(a.yi.join('、')) + '</p>' +
              '<p class="alm-ji"><b>忌：</b>' + escHtml(a.ji.join('、')) + '</p>';
          }
          right += '<p><b>吉神方位：</b>財神' + escHtml(selected.caiDir) + ' · 喜神' + escHtml(selected.xiDir) + ' · 福神' + escHtml(selected.fuDir) + '</p>';
        } else {
          right += '<p><b>八字軌：</b>' + escHtml(selected.baziYearGz + '年 ' + selected.baziMonthGz + '月 ' + selected.dayGz + '日') + '（立春／交節換）<br>' +
            '<b>農曆軌：</b>' + escHtml(selected.lunarYearGz + '年 ' + selected.lunarMonthGz + '月 ' + selected.dayGz + '日') + '（正月初一換）<br>' +
            '<b>納音・旬空：</b>' + escHtml(selected.dayNayin + ' · 空亡 ' + selected.xunKong) + '<br>' +
            '<b>二十八宿：</b>' + escHtml(selected.mansionName + '（' + selected.mansionGroup + '・' + (selected.mansionLucky ? '吉' : '凶') + '）') + '</p>';
          if (a) {
            right += '<p><b>黃曆：</b>' + escHtml(a.zhiXing + '日 · ' + a.tianShen + (a.huangDao ? '黃道' : '黑道') + ' · ' + a.chong + ' ' + a.sha) + '</p>' +
              '<p class="alm-yi"><b>宜：</b>' + escHtml(a.yi.join('、')) + '</p>' +
              '<p class="alm-ji"><b>忌：</b>' + escHtml(a.ji.join('、')) + '</p>';
          }
          right += '<p><b>吉神方位：</b>財' + escHtml(selected.caiDir) + ' · 喜' + escHtml(selected.xiDir) + ' · 福' + escHtml(selected.fuDir) +
            ' · 陽貴' + escHtml(selected.yangGui) + ' · 陰貴' + escHtml(selected.yinGui) + ' · 太歲' + escHtml(selected.taisuiDir) + '（歲破' + escHtml(selected.suipoDir) + '）<br>' +
            '<b>胎神：</b>' + escHtml(selected.taishen) + '<br>' +
            '<b>彭祖百忌：</b>' + escHtml(selected.pengzu) + '</p>';
          right += '<b>五鼠遁十二時辰</b><div class="pcal-hours">' + selected.hours.map((h) =>
            '<div class="pcal-hr ' + (h.hasSolarTerm ? 'tm' : (h.isHuangDao ? 'hd' : '')) + '"><b>' + Z.ZHI[h.zhiIndex] + '時 ' + escHtml(h.ganZhi) + '</b><br>' +
            '<span class="meta">' + escHtml(h.range + '・' + h.tianShen) + (h.hasSolarTerm ? ('<br>★' + escHtml(h.solarTermText)) : '') + '</span></div>'
          ).join('') + '</div>';
        }
        right += '<div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:10px">' +
          '<button type="button" class="go" id="pcalCreateChart">以此日排新盤</button>' +
          (state.chart ? '<button type="button" class="mini" id="pcalGoDaily">看此日流日</button>' : '') +
          '<button type="button" class="mini" id="pcalGoDivine">紫微占卦</button>' +
          (state.chart ? '<button type="button" class="mini" id="pcalGoZeri">開擇日</button>' : '') +
          '</div></div>';

        if (solarBanner !== 'off') html += renderSolarHero(selected);
        html += '<div class="pcal-split"><div>' + left + '</div><div>' + right + '</div></div>';
      } else if (tab === 1) {
        const rows = PC.yearSolarTerms(displayYear);
        const fIdx = focusedTermIndex != null ? focusedTermIndex : selected.prevTerm.index;
        const focusedRow = rows.find((r) => r.index === fIdx) || rows[0];
        const fMeta = PC.solarTermMeta(focusedRow.index);
        html += '<div class="cal-header"><button type="button" class="mini" id="pcalPrevY">◀ 前一年</button>' +
          '<b>' + displayYear + ' 年（' + PC.minguoYearLabel(displayYear) + '）二十四節氣</b>' +
          '<button type="button" class="mini" id="pcalNextY">下一年 ▶</button>' +
          (proMode ? '<button type="button" class="mini" id="pcalExportIcs">匯出 .ics</button>' : '') +
          '</div><p class="meta">東八區（UTC+8）交節時刻；點選四季時間軸預覽風景與三候，點擊列表或「跳至該日」切至該月月曆。</p>';
        html += '<div id="pcalYearTl" class="pcal-ytl">' + rows.map((r) => {
          const m = PC.solarTermMeta(r.index);
          const on = r.index === focusedRow.index;
          const mk = m.milestone === '立'
            ? '<span class="pcal-ytl-mark seal" style="' + (on ? 'background:' + m.accent + ';color:#fff' : 'color:' + m.accent) + '">立</span>'
            : ((m.milestone === '分' || m.milestone === '至')
              ? '<span class="pcal-ytl-mark celestial" style="color:' + m.accent + '">' + m.icon + '</span>'
              : (r.isJie
                ? '<span class="pcal-ytl-mark jie" style="background:' + m.accent + '"></span>'
                : '<span class="pcal-ytl-mark qi" style="color:' + m.accent + '"></span>'));
          return '<div class="pcal-ytl-node' + (on ? ' on' : '') + '" style="color:' + m.accent + ';--st-accent:' + m.accent + '" data-pcal-term-idx="' + r.index + '">' +
            '<div class="pcal-ytl-track">' + mk + '</div>' +
            '<div style="font-size:12px;font-weight:' + (on ? '800' : '600') + ';color:var(--ink)">' + escHtml(r.name) + '</div>' +
            '<div style="font-size:10px;color:var(--muted)">' + fmtMdMs(r.at) + '</div>' +
            '</div>';
        }).join('') + '</div>';
        if (solarBanner !== 'off') {
          html += '<div id="pcalTermPreview" class="pcal-hero' + (solarBanner === 'minimal' ? ' minimal' : '') + '" style="--st-accent:' + fMeta.accent + '">' +
            (solarBanner === 'full' ? '<div class="pcal-hero-bg" style="background-image:url(\'' + escHtml(fMeta.assetPath) + '\')"></div>' : '') +
            '<div class="pcal-hero-fade"></div>' +
            '<div class="pcal-hero-body">' +
            '  <div class="pcal-hero-head">' +
            '    <span class="pcal-hero-season" style="color:' + fMeta.accent + '">' + escHtml(fMeta.season) + '季</span>' +
            '    <span class="pcal-hero-title">' + fMeta.icon + ' ' + escHtml(focusedRow.name) + '</span>' +
            '    <span class="pcal-hero-jie" style="background:' + (focusedRow.isJie ? '#b3121b' : '#14508c') + '">' + (focusedRow.isJie ? '節' : '氣') + '</span>' +
            '  </div>' +
            '  <div class="pcal-hero-meta">' + focusedRow.dateText + ' ' + focusedRow.timeText + ' · 農曆 ' + escHtml(focusedRow.lunarText) + ' · 黃經 ' + focusedRow.longitude + '°</div>' +
            '  <div class="pcal-hero-hous">' + [0, 1, 2].map((hi) =>
              '<span class="pcal-hero-hou" style="color:' + fMeta.accent + '">' + fMeta.houIcons[hi] + ' ' + PC.houStageLabel(hi) + '・' + escHtml(fMeta.hous[hi]) + '</span>'
            ).join('') + '</div>' +
            '  <div style="margin-top:8px"><button type="button" class="mini" data-pcal-jump="' + focusedRow.dateText + '">跳至該日</button></div>' +
            '</div></div>';
        }
        html += rows.map((r) => {
          const m = PC.solarTermMeta(r.index);
          const lead = solarBanner === 'full'
            ? '<div class="pcal-thumb-wrap"><img class="pcal-thumb" loading="lazy" src="' + escHtml(m.assetPath) + '" alt="' + escHtml(r.name) + '"><span class="pcal-thumb-tag" style="background:' + (r.isJie ? '#b3121b' : '#14508c') + '">' + (r.isJie ? '節' : '氣') + '</span></div>'
            : '<span>' + (r.isJie ? '🔴 ' : '🔵 ') + '</span>';
          return '<div class="tool pcal-trow" data-pcal-jump="' + r.dateText + '">' + lead +
            '<div><b>' + escHtml(r.name) + '　' + r.dateText + ' ' + r.timeText + '</b>' +
            '<small>農曆 ' + escHtml(r.lunarText) + ' · ' + escHtml(m.hous.join('・')) + '</small></div></div>';
        }).join('');
      } else if (proMode && tab === 2) {
        const hits = PC.searchAuspiciousDays({
          startY: now.getFullYear(), startM: now.getMonth() + 1, startD: now.getDate(),
          spanDays, yiKeyword, avoidZodiac, avoidTaboo, huangDaoOnly, weekendOnly,
        });
        html += '<h3>純黃曆條件找吉日（不綁命盤）</h3>' +
          '<div class="dsrow" style="margin-bottom:8px">' +
          ['', '嫁娶', '入宅', '開市', '交易', '簽約', '出行', '動土', '求醫', '天赦日'].map((k) =>
            '<button type="button" class="pchip' + (yiKeyword === k ? ' on' : '') + '" data-pcal-yi="' + k + '">' + (k || '全部吉日') + '</button>'
          ).join('') + '</div>' +
          '<div style="display:flex;gap:8px;flex-wrap:wrap;margin-bottom:8px;align-items:center">' +
          '<label>避沖 <select id="pcalAvoidZ"><option value="">不限</option>' + PC.ZODIACS.map((z) => '<option value="' + z + '"' + (avoidZodiac === z ? ' selected' : '') + '>屬' + z + '</option>').join('') + '</select></label>' +
          '<label>範圍 <select id="pcalSpan">' + [30, 90, 180].map((s) => '<option value="' + s + '"' + (spanDays === s ? ' selected' : '') + '>未來 ' + s + ' 天</option>').join('') + '</select></label>' +
          '<label><input type="checkbox" id="pcalAvoidTaboo"' + (avoidTaboo ? ' checked' : '') + '> 避忌日</label>' +
          '<label><input type="checkbox" id="pcalHdOnly"' + (huangDaoOnly ? ' checked' : '') + '> 僅黃道</label>' +
          '<label><input type="checkbox" id="pcalWkOnly"' + (weekendOnly ? ' checked' : '') + '> 僅週末</label>' +
          '</div><p class="meta">找到 ' + hits.length + ' 天：</p>' +
          hits.map((h) => '<div class="tool" data-pcal-jump="' + h.dateText + '"><b>' + h.dateText + '（週' + h.weekdayName + '）· ' + escHtml(h.lunarFull) + ' · ' + escHtml(h.dayGz) + '日' + (h.isTianShe ? ' ★天赦' : '') + '</b>' +
            '<small>' + escHtml(h.almanac ? (h.almanac.summary + '｜宜：' + h.almanac.yi.slice(0, 8).join('、')) : '') + '</small></div>').join('');
      } else {
        const diff = (() => {
          const a = /^(\d{4})-(\d{2})-(\d{2})$/.exec(diffA);
          const b = /^(\d{4})-(\d{2})-(\d{2})$/.exec(diffB);
          return a && b ? PC.daysBetween(+a[1], +a[2], +a[3], +b[1], +b[2], +b[3]) : 0;
        })();
        const aM = /^(\d{4})-(\d{2})-(\d{2})$/.exec(diffA);
        const sh = aM ? PC.offsetDate(+aM[1], +aM[2], +aM[3], offsetDays) : { y: displayYear, m: displayMonth, d: selectedDay };
        const shInfo = PC.dayInfo(sh.y, sh.m, sh.d);
        const ages = PC.zodiacAgeTable(displayYear, 90).filter((r) => !ageZodiacFilter || r.zodiac === ageZodiacFilter);

        html += '<div class="cal-detail-card"><b>國曆 ⇄ 農曆雙向換算</b>' +
          '<div style="display:flex;gap:4px;flex-wrap:wrap;margin:6px 0">' +
          '<input id="pcalCSY" type="number" value="' + convSY + '" style="width:70px">' +
          '<input id="pcalCSM" type="number" value="' + convSM + '" style="width:46px">' +
          '<input id="pcalCSD" type="number" value="' + convSD + '" style="width:46px">' +
          '<button type="button" class="mini" id="pcalToLunar">轉農曆</button></div>' +
          '<div style="display:flex;gap:4px;flex-wrap:wrap;margin:6px 0;align-items:center">' +
          '<input id="pcalCLY" type="number" value="' + convLY + '" style="width:70px">' +
          '<input id="pcalCLM" type="number" value="' + convLM + '" style="width:46px">' +
          '<input id="pcalCLD" type="number" value="' + convLD + '" style="width:46px">' +
          '<label><input type="checkbox" id="pcalCLeap"' + (convLLeap ? ' checked' : '') + '> 閏月</label>' +
          '<button type="button" class="mini" id="pcalToSolar">轉國曆</button></div>' +
          (convMsg ? '<p><b>' + escHtml(convMsg) + '</b> <button type="button" class="mini" data-pcal-jump="' + convSY + '-' + String(convSM).padStart(2, '0') + '-' + String(convSD).padStart(2, '0') + '">看該日</button></p>' : '') +
          '</div>';

        html += '<div class="cal-detail-card"><b>日期間隔與天數推算</b>' +
          '<div style="display:flex;gap:6px;flex-wrap:wrap;margin:6px 0;align-items:center">' +
          '<input id="pcalDiffA" type="date" value="' + diffA + '">' +
          '<input id="pcalDiffB" type="date" value="' + diffB + '">' +
          '<b>相差 ' + diff + ' 天</b></div>' +
          '<div style="display:flex;gap:6px;flex-wrap:wrap;align-items:center">' +
          '前後推算 <input id="pcalOff" type="number" value="' + offsetDays + '" style="width:74px"> 天 → ' +
          escHtml(shInfo.dateText + '（週' + shInfo.weekdayName + '）· ' + shInfo.lunarFull + ' · ' + shInfo.dayGz + '日') +
          ' <button type="button" class="mini" data-pcal-jump="' + shInfo.dateText + '">前往</button></div></div>';

        if (proMode) {
          html += '<div class="cal-detail-card"><b>干支反查日期（1600–2600）</b>' +
            '<div style="display:flex;gap:4px;flex-wrap:wrap;margin:6px 0">' +
            '<input id="pcalGzY" placeholder="年柱" value="' + escHtml(gzYear) + '" style="width:64px">' +
            '<input id="pcalGzM" placeholder="月柱" value="' + escHtml(gzMonth) + '" style="width:64px">' +
            '<input id="pcalGzD" placeholder="日柱(甲子)" value="' + escHtml(gzDay) + '" style="width:74px">' +
            '<input id="pcalGzS" type="number" value="' + gzStart + '" style="width:66px">' +
            '<input id="pcalGzE" type="number" value="' + gzEnd + '" style="width:66px">' +
            '<button type="button" class="mini" id="pcalGzGo">反查</button></div>' +
            (gzHits.length ? gzHits.slice(0, 20).map((h) =>
              '<div class="tool" data-pcal-jump="' + h.dateText + '"><b>' + h.dateText + '（' + escHtml(h.lunarFull) + '）</b><small>' + escHtml(h.baziYearGz + '年 ' + h.baziMonthGz + '月 ' + h.dayGz + '日') + '</small></div>'
            ).join('') : '') + '</div>';
        }

        html += '<div class="cal-detail-card"><div style="display:flex;justify-content:space-between;align-items:center">' +
          '<b>生肖／虛歲／實歲／民國速查（基準 ' + displayYear + ' 年）</b>' +
          '<select id="pcalAgeZ"><option value="">全部</option>' + PC.ZODIACS.map((z) => '<option value="' + z + '"' + (ageZodiacFilter === z ? ' selected' : '') + '>屬' + z + '</option>').join('') + '</select></div>' +
          ages.slice(0, 36).map((r) => '<div style="font-size:12px;padding:2px 0">虛歲 ' + r.xuAge + '（實歲 ' + r.realAge + '）｜' + r.year + ' 年・' + r.minguo + '・' + r.ganZhi + '年・屬' + r.zodiac + '</div>').join('') +
          '</div>';
      }

      html += '</div>';
      showSheet(html);

      const bindClick = (id, fn) => { const el = $(id); if (el) el.onclick = fn; };
      if ($('pcalBannerMode')) $('pcalBannerMode').onchange = () => {
        solarBanner = PC.normalizeSolarBannerMode($('pcalBannerMode').value);
        setPrefs({ calendarSolarBanner: solarBanner });
        render();
      };
      bindClick('pcalModeGen', () => { proMode = false; setPrefs({ calendarProMode: false }); render(); });
      bindClick('pcalModePro', () => { proMode = true; setPrefs({ calendarProMode: true }); render(); });
      bindClick('pcalTodayBtn', () => {
        displayYear = now.getFullYear(); displayMonth = now.getMonth() + 1; selectedDay = now.getDate(); tab = 0; render();
      });
      bindClick('pcalPrevM', () => { if (displayMonth === 1) { if (displayYear > 1600) { displayYear--; displayMonth = 12; } } else displayMonth--; selectedDay = 1; render(); });
      bindClick('pcalNextM', () => { if (displayMonth === 12) { if (displayYear < 2600) { displayYear++; displayMonth = 1; } } else displayMonth++; selectedDay = 1; render(); });
      bindClick('pcalPrevY', () => { if (displayYear > 1600) { displayYear--; render(); } });
      bindClick('pcalNextY', () => { if (displayYear < 2600) { displayYear++; render(); } });
      bindClick('pcalJumpGo', () => {
        const yy = Math.max(1600, Math.min(2600, +($('pcalJumpY').value || displayYear)));
        const mm = Math.max(1, Math.min(12, +($('pcalJumpM').value || displayMonth)));
        displayYear = yy; displayMonth = mm; selectedDay = 1; render();
      });
      if ($('pcalShowBd')) $('pcalShowBd').onchange = () => { showBirthdays = $('pcalShowBd').checked; render(); };
      if ($('pcalShowEv')) $('pcalShowEv').onchange = () => { showEvents = $('pcalShowEv').checked; render(); };
      if ($('pcalGzQ')) $('pcalGzQ').oninput = () => { monthGzQuery = $('pcalGzQ').value; render(); };
      $('sheetContent').querySelectorAll('[data-pcal-tab]').forEach((b) => { b.onclick = () => { tab = +b.dataset.pcalTab; render(); }; });
      $('sheetContent').querySelectorAll('[data-pcal-term-idx]').forEach((el) => { el.onclick = () => { focusedTermIndex = +el.dataset.pcalTermIdx; render(); }; });
      $('sheetContent').querySelectorAll('[data-pcal-day]').forEach((c) => { c.onclick = () => { selectedDay = +c.dataset.pcalDay; render(); }; });
      $('sheetContent').querySelectorAll('[data-pcal-flt]').forEach((b) => { b.onclick = () => { const k = b.dataset.pcalFlt; monthFilter = monthFilter === k ? 'none' : k; render(); }; });
      $('sheetContent').querySelectorAll('[data-pcal-yi]').forEach((b) => { b.onclick = () => { yiKeyword = b.dataset.pcalYi; render(); }; });
      $('sheetContent').querySelectorAll('[data-pcal-jump]').forEach((el) => {
        el.onclick = () => {
          const mt = /^(\d{4})-(\d{2})-(\d{2})/.exec(el.dataset.pcalJump);
          if (mt) { displayYear = +mt[1]; displayMonth = +mt[2]; selectedDay = +mt[3]; tab = 0; render(); }
        };
      });

      bindClick('pcalCreateChart', () => {
        const ymdText = selected.dateText;
        $('date').value = ymdText;
        closeSheet();
        submit();
      });
      bindClick('pcalGoDaily', () => {
        if (!state.chart) return;
        openFlow({ month: selected.lunar.month, leap: selected.lunar.isLeap, day: selected.lunar.day, hour: state.chart.hourZhi });
      });
      bindClick('pcalGoDivine', () => openDivinationModal());
      bindClick('pcalGoZeri', () => { if (state.chart) openZeri(); });
      bindClick('pcalExportIcs', () => {
        saveBlob(new Blob([PC.buildTermsIcs(displayYear)], { type: 'text/calendar;charset=utf-8' }), 'ziwei-terms-' + displayYear + '.ics');
      });

      if ($('pcalAvoidZ')) $('pcalAvoidZ').onchange = () => { avoidZodiac = $('pcalAvoidZ').value; render(); };
      if ($('pcalSpan')) $('pcalSpan').onchange = () => { spanDays = +$('pcalSpan').value; render(); };
      if ($('pcalAvoidTaboo')) $('pcalAvoidTaboo').onchange = () => { avoidTaboo = $('pcalAvoidTaboo').checked; render(); };
      if ($('pcalHdOnly')) $('pcalHdOnly').onchange = () => { huangDaoOnly = $('pcalHdOnly').checked; render(); };
      if ($('pcalWkOnly')) $('pcalWkOnly').onchange = () => { weekendOnly = $('pcalWkOnly').checked; render(); };

      bindClick('pcalToLunar', () => {
        convSY = +$('pcalCSY').value; convSM = +$('pcalCSM').value; convSD = +$('pcalCSD').value;
        try {
          const l = Z.toLunar({ y: convSY, m: convSM, d: convSD });
          convLY = l.year; convLM = l.month; convLD = l.day; convLLeap = l.isLeap;
          convMsg = '國曆 ' + convSY + '-' + String(convSM).padStart(2, '0') + '-' + String(convSD).padStart(2, '0') + ' ＝ 農曆 ' + l.year + '年' + PC.lunarMonthText(l.month, l.isLeap) + PC.lunarDayText(l.day);
        } catch (e) { convMsg = '國曆日期無效'; }
        render();
      });
      bindClick('pcalToSolar', () => {
        convLY = +$('pcalCLY').value; convLM = +$('pcalCLM').value; convLD = +$('pcalCLD').value; convLLeap = $('pcalCLeap').checked;
        try {
          const s = Z.solarFromLunar(convLY, convLM, convLD, convLLeap);
          convSY = s.y; convSM = s.m; convSD = s.d;
          convMsg = '農曆 ' + convLY + '年' + PC.lunarMonthText(convLM, convLLeap) + PC.lunarDayText(convLD) + ' ＝ 國曆 ' + s.y + '-' + String(s.m).padStart(2, '0') + '-' + String(s.d).padStart(2, '0');
        } catch (e) { convMsg = '此農曆日期不存在'; }
        render();
      });
      if ($('pcalDiffA')) $('pcalDiffA').onchange = () => { diffA = $('pcalDiffA').value; render(); };
      if ($('pcalDiffB')) $('pcalDiffB').onchange = () => { diffB = $('pcalDiffB').value; render(); };
      if ($('pcalOff')) $('pcalOff').onchange = () => { offsetDays = +$('pcalOff').value || 0; render(); };
      if ($('pcalAgeZ')) $('pcalAgeZ').onchange = () => { ageZodiacFilter = $('pcalAgeZ').value; render(); };
      bindClick('pcalGzGo', () => {
        gzYear = $('pcalGzY').value; gzMonth = $('pcalGzM').value; gzDay = $('pcalGzD').value;
        gzStart = +$('pcalGzS').value || 1950; gzEnd = +$('pcalGzE').value || 2050;
        gzHits = PC.searchByGanzhi({ startYear: gzStart, endYear: gzEnd, dayGz: gzDay, monthGz: gzMonth, yearGz: gzYear });
        render();
      });
    }

    render();
  }

  // ---------------------------------------------------------- 簡少年全息身心健康對照
  function openHealthModal() {
    if (!state.chart || !window.HealthMap) return;
    const H = window.HealthMap;
    const res = H.analyzeHealth(state.chart);
    if (!res) return;

    let html = '<h2>🩺 簡少年全息身心健康對照</h2>' +
      '<div class="health-disclaimer">' + escHtml(res.disclaimer) + '</div>';

    // 核心生年忌卡片
    if (res.jiPalaceIdx >= 0) {
      const jiInfo = res.bodyList[res.jiPalaceIdx];
      html += '<div class="health-focus-card">' +
        '<div style="display:flex;align-items:center;gap:6px;margin-bottom:6px;">' +
        '  <span style="background:#c62828;color:#fff;padding:2px 6px;border-radius:4px;font-size:calc(11px * var(--fs, 1));font-weight:700;">生年化忌重點臟腑</span>' +
        '  <b style="color:#b71c1c;font-size:calc(13px * var(--fs, 1));">落【' + jiInfo.zhiChar + '宮・' + jiInfo.displayPalaceName + '】</b>' +
        '</div>' +
        '<div style="font-size:calc(13px * var(--fs, 1));font-weight:700;color:#880e4f;margin-bottom:4px;">對應身體部位：' + escHtml(jiInfo.part) + '（' + escHtml(jiInfo.organs) + '）</div>' +
        '<div style="font-size:calc(12px * var(--fs, 1));color:#4a148c;line-height:1.4;">化忌星曜：【' + escHtml(res.jiStar) + ' 化忌】<br><b>養生心法：</b>' + escHtml(jiInfo.advice) + '</div>' +
        '</div>';
    }

    // 本命疾厄宮卡片
    const hp = res.healthPalace;
    const hpMains = hp.stars.filter((s) => MAIN.has(s));
    const hpOthers = hp.stars.filter((s) => !MAIN.has(s));
    const hpHasBloodRisk = hp.stars.includes('擎羊') || hp.stars.includes('天刑');

    html += '<div class="health-palace-card">' +
      '<div style="display:flex;align-items:center;gap:6px;margin-bottom:4px;">' +
      '  <span style="color:#2e7d32;font-size:calc(13px * var(--fs, 1));">💚</span>' +
      '  <b style="color:#1b5e20;font-size:calc(13px * var(--fs, 1));">本命疾厄宮（' + Z.ZHI[res.healthPalaceIdx] + '宮）狀態</b>' +
      '</div>' +
      '<div style="font-size:calc(12px * var(--fs, 1));font-weight:600;margin-bottom:2px;">主星：' + (hpMains.length ? hpMains.join('、') : '空宮（借對宮父母宮星曜）') + '</div>' +
      '<div style="font-size:calc(11px * var(--fs, 1));color:var(--muted);margin-bottom:4px;">其他星曜：' + (hpOthers.join('、') || '無') + '</div>' +
      '<div style="font-size:calc(11.5px * var(--fs, 1));color:#2e7d32;line-height:1.4;">' +
      (hpHasBloodRisk ? '⚠️ 疾厄宮見擎羊或天刑：肢體容易有劃傷或手術之象，平時建議定期洗牙或規律捐血以善應血光。' : '疾厄宮氣場平穩，順應四時節氣調養即可。') +
      '</div></div>';

    // 十二宮全息部位完整對照表
    html += '<div style="font-size:calc(13px * var(--fs, 1));font-weight:700;margin:12px 0 6px;">【十二宮全息部位完整對照表】</div>';
    res.bodyList.forEach((b) => {
      const cls = b.isJi ? 'is-ji' : (b.isHealth ? 'is-health' : '');
      html += '<div class="health-item ' + cls + '">' +
        '<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:4px;">' +
        '  <div><b style="font-size:calc(13px * var(--fs, 1));">【' + b.zhiChar + '宮・' + b.displayPalaceName + '】</b> ' +
        '  <span style="font-size:calc(13px * var(--fs, 1));font-weight:700;color:#1565c0;">' + escHtml(b.part) + '</span></div>' +
        (b.isJi ? '<span style="background:#c62828;color:#fff;font-size:calc(10px * var(--fs, 1));padding:1px 5px;border-radius:4px;font-weight:700;">生年化忌</span>' : '') +
        '</div>' +
        '<div style="font-size:calc(11.5px * var(--fs, 1));color:var(--muted);margin-bottom:2px;">臟腑經絡：' + escHtml(b.organs) + '（' + b.element + '）</div>' +
        (b.shaStars.length ? '<div style="font-size:calc(11px * var(--fs, 1));color:#c2185b;font-weight:600;margin-bottom:2px;">煞星落入：' + b.shaStars.join('、') + '（注意發炎或外傷）</div>' : '') +
        '<div style="font-size:calc(11px * var(--fs, 1));color:var(--muted);line-height:1.4;">保養指引：' + escHtml(b.advice) + '</div>' +
        '</div>';
    });

    showSheet(html);
  }

  // ---------------------------------------------------------- 大耕老師超準紫微牌卡
  // ---------------------------------------------------------- 紫微牌卡：洗牌、牌背攤開點選、翻牌、解讀（App 對應 lib/cards_ui.dart、card_face.dart）
  /** 插畫載入失敗過的檔名（不再重試，直接用程式繪製牌面） */
  const CARD_ART_MISSING = new Set();
  /** 一張牌的正面：程式繪製的 SVG 墊底，有插畫（cards/<檔名>.webp）就蓋上插畫與名牌；倒位整張轉 180 度 */
  function cardFaceHtml(C, card, upright, cls) {
    const s = C.faceSpec(card), [d, , ink, acc] = s.palette;
    const art = CARD_ART_MISSING.has(s.art) ? '' : '<div class="zc-artwrap"><img data-zc-art="' + s.art + '" src="cards/' + s.art + '.webp" alt="">' +
      '<div class="zc-plate" style="background:linear-gradient(transparent,' + d + 'ee);color:' + ink + '"><b>' + escHtml(s.title.join('')) + '</b>' +
      '<small style="color:' + acc + '">' + escHtml(s.seal + '・' + s.category + (s.number != null ? '・' + s.number : '')) + '</small></div></div>';
    return '<div class="zc-face' + (upright ? '' : ' rev') + (cls ? ' ' + cls : '') + '" data-zc-card="' + escHtml(card.id) + '" aria-label="' +
      escHtml(card.name + (upright ? '正位' : '倒位')) + '">' + C.faceSvg(card) + art + '</div>';
  }
  function cardBackHtml(C) {
    const art = CARD_ART_MISSING.has(C.BACK_ART) ? '' : '<div class="zc-artwrap"><img data-zc-art="' + C.BACK_ART + '" src="cards/' + C.BACK_ART + '.webp" alt=""></div>';
    return '<div class="zc-back">' + C.backSvg() + art + '</div>';
  }
  /** 插畫載入失敗：記下並移除，露出程式繪製的牌面 */
  function bindCardArt(root) {
    root.querySelectorAll('img[data-zc-art]').forEach((img) => {
      const fail = () => { CARD_ART_MISSING.add(img.dataset.zcArt); const w = img.closest('.zc-artwrap'); if (w) w.remove(); };
      img.onerror = fail;
      if (img.complete && img.naturalWidth === 0 && img.src) fail();
    });
  }

  function openCardsModal() {
    if (!window.ZiweiCards) return;
    const C = window.ZiweiCards;

    let selectedTopic = '工作事業';
    let selectedMode = 'classic'; // 'single', 'classic', 'timeFlow', 'innerOuter'
    let questionText = '';
    let timesText = '', shuffledTimes = 1; // 心裡想的數字＝洗牌次數（《超準紫微牌 1》p014、p016；可留空）
    let drawnResult = null;
    // 圖卡抽牌：洗好的各組牌（牌背朝上攤開）、已抽的位置與牌
    let decks = null, taken = {}, picked = [], shuffling = false, zoom = null;
    const plan = () => C.spreadPlan(selectedMode);
    const resetDraw = () => { decks = null; taken = {}; picked = []; drawnResult = null; zoom = null; };
    const keepQuestion = () => { const q = $('cardQuestion'); if (q) questionText = q.value; const t = $('cardTimes'); if (t) timesText = t.value; };

    function shuffle(then) {
      resetDraw();
      shuffling = true;
      renderCards();
      setTimeout(() => {
        const seed = (Date.now() * 1000 + Math.floor(Math.random() * 1000)) >>> 0;
        const times = C.shuffleTimes(parseInt(String(timesText).trim(), 10));
        shuffledTimes = times;
        decks = {};
        [...new Set(plan().map((p) => p.deck))].forEach((d, k) => { decks[d] = C.shuffleDeck(d, (seed + k * 7919) >>> 0, times); taken[d] = new Set(); });
        shuffling = false;
        if (then) then();
        renderCards();
      }, 700);
    }
    function pick(i) {
      const pos = plan()[picked.length];
      if (!pos || !decks || taken[pos.deck].has(i)) return;
      const c = decks[pos.deck][i], card = C.cardById(c.id);
      taken[pos.deck].add(i);
      picked.push({ card, isUpright: c.upright, positionName: pos.position, orientationLabel: c.upright ? '正位' : '倒位',
        activeReading: c.upright ? card.uprightReading : card.reversedReading, fresh: true });
      if (picked.length === plan().length) {
        const done = picked;
        setTimeout(() => { if (picked === done && picked.length === plan().length) { drawnResult = picked; renderCards(); } }, 650);
      }
    }
    function quickDraw() {
      shuffle(() => {
        plan().forEach((pos) => { const deck = decks[pos.deck]; pick(deck.findIndex((_, i) => !taken[pos.deck].has(i))); });
      });
    }

    function slotsHtml() {
      return '<div class="zc-slots">' + plan().map((pos, i) => {
        const p = picked[i];
        return '<div class="zc-slot"><div class="zc-pos">' + escHtml(pos.position.split('（')[0]) + '</div>' +
          (p ? '<button type="button" class="zc-cardbtn' + (p.fresh ? ' zc-flipin' : '') + '" data-zc-slot="' + i + '">' + cardFaceHtml(C, p.card, p.isUpright) + '</button>' +
            '<div class="zc-ori ' + (p.isUpright ? 'up' : 'down') + '">' + p.orientationLabel + '</div>'
            : '<div class="zc-empty" data-zc-empty="' + i + '">' + (i === picked.length ? '請抽牌' : '') + '</div>') + '</div>';
      }).join('') + '</div>';
    }
    function spreadHtml() {
      const pos = plan()[picked.length];
      if (!pos) return '';
      const deck = decks[pos.deck], name = { main: '主星牌', aux: '輔星牌', life: '長生牌' }[pos.deck];
      return '<div class="zc-prompt" data-zc-prompt><b>請抽第 ' + (picked.length + 1) + ' 張（共 ' + plan().length + ' 張）：' + escHtml(pos.position) + '</b>' +
        '<div class="meta">' + name + ' ' + deck.length + ' 張已洗好、牌背朝上。默念問題，憑直覺點一張。</div></div>' +
        '<div class="zc-spread">' + deck.map((_, i) => '<button type="button" class="zc-pick' + (taken[pos.deck].has(i) ? ' gone' : '') + '" data-zc-pick="' + i + '"' +
          (taken[pos.deck].has(i) ? ' disabled' : '') + ' aria-label="第 ' + (i + 1) + ' 張">' + cardBackHtml(C) + '</button>').join('') + '</div>';
    }

    function renderCards() {
      let html = '<h2>🎴 大耕老師超準紫微牌卡</h2>' +
        '<div class="card-intro-card">' +
        '  <div class="card-intro-title">✦ 紫微牌卡占卦心法</div>' +
        '  <p class="card-intro-desc">大耕老師：「萬物皆有感應，以隨機取數尋求對生命事件的觸動。以主星定心性局勢、以輔星論外力變化、以長生定應期數字。不嬉鬧、已知不問、一事不二問。」</p>' +
        '</div>' +
        '<div style="font-size:calc(12px * var(--fs, 1));font-weight:600;margin-bottom:6px;">① 選擇問事主題：</div>' +
        '<div class="div-topic-grid">';

      C.TOPICS.forEach((t) => {
        const isSel = t === selectedTopic;
        html += '<div class="div-topic-btn card-topic-btn ' + (isSel ? 'active' : '') + '" data-t="' + t + '"><b>' + t + '</b></div>';
      });
      html += '</div>';

      html += '<div style="font-size:calc(12px * var(--fs, 1));font-weight:600;margin-bottom:6px;">② 選擇牌陣模式：</div>' +
        '<div class="card-spread-tabs">';
      C.SPREAD_MODES.forEach((m) => {
        const isSel = m.id === selectedMode;
        html += '<div class="card-spread-tab ' + (isSel ? 'active' : '') + '" data-m="' + m.id + '">' +
          '<b>' + m.name + '</b><div style="font-size:calc(10px * var(--fs, 1));opacity:0.8;">' + C.spreadPlan(m.id).length + '張</div></div>';
      });
      html += '</div>';
      if (selectedMode === 'innerOuter') {
        const io = C.innerOuterPalaces(selectedTopic);
        html += '<p class="meta" data-zc-inner-outer>內外雙主星：同一件事用一外一內兩個宮位看。' + escHtml(selectedTopic) + '的外顯看' + io.outer + '宮、內心看' + io.inner + '宮（' +
          escHtml(io.source) + '）。依序抽外顯主星、外顯輔星、內心主星、內心輔星，最後抽長生牌看狀況與數字。</p>';
      }

      html += '<div style="font-size:calc(12px * var(--fs, 1));font-weight:600;margin-bottom:6px;">③ 具體占問問題（可留空）：</div>' +
        '<div style="margin-bottom:12px;"><input id="cardQuestion" type="text" placeholder="例如：這份新工作的發展前景如何？" value="' + escHtml(questionText) + '" style="width:100%;padding:8px 10px;border-radius:8px;border:1px solid var(--line);box-sizing:border-box;"></div>' +
        '<div style="margin-bottom:12px;"><input id="cardTimes" type="number" inputmode="numeric" min="1" max="99" placeholder="心裡想一個數字（就洗幾次牌，1–99，可留空）" value="' + escHtml(timesText) + '" style="width:100%;padding:8px 10px;border-radius:8px;border:1px solid var(--line);box-sizing:border-box;"></div>';

      html += '<div style="display:flex;gap:8px;">' +
        '<button type="button" id="cardDrawBtn" class="go" style="flex:1;padding:10px;font-size:calc(14px * var(--fs, 1));font-weight:700;"' + (shuffling ? ' disabled' : '') + '>' +
        (shuffling ? '✨ 誠心感應洗牌中...' : decks ? '🎴 重新洗牌' : '🎴 靜心默念三次・洗牌') + '</button>' +
        '</div><div style="text-align:right"><button type="button" id="cardQuickBtn" class="mini"' + (shuffling ? ' disabled' : '') + '>不挑牌，直接抽</button></div>';

      if (shuffling) html += '<div class="zc-shuffling" data-zc-shuffling>' + [0, 1, 2].map((k) => '<div class="zc-sh zc-sh' + k + '">' + cardBackHtml(C) + '</div>').join('') + '</div>';
      if (decks && !shuffling) {
        if (shuffledTimes > 1) html += '<p class="meta" style="text-align:center" data-zc-times>依您想的數字洗了 ' + shuffledTimes + ' 次</p>';
        html += slotsHtml();
        if (!drawnResult && picked.length < plan().length) html += spreadHtml();
      }

      if (drawnResult) {
        html += '<div class="card-grid">';
        drawnResult.forEach((d, di) => {
          const link = (state.chart && C.linkCardToChart)
            ? C.linkCardToChart(d.card, state.chart, state.ov, window.Shensha)
            : { matches: [], summary: '' };
          html += '<div class="card-item">' +
            '<button type="button" class="zc-thumb" data-zc-thumb="' + di + '">' + cardFaceHtml(C, d.card, d.isUpright) + '</button>' +
            '<div class="card-pos-banner">✦ ' + escHtml(d.positionName) + '</div>' +
            '<div class="card-header">' +
            '  <span class="card-name">' + escHtml(d.card.name) + '</span>' +
            '  <span class="card-badge ' + (d.isUpright ? 'upright' : 'reversed') + '">' + d.orientationLabel + '</span>' +
            '</div>' +
            '<div class="card-kw">象徵關鍵字：' + escHtml(d.card.keywords) + '</div>' +
            '<div class="card-reading"><b>牌義指引：</b>' + escHtml(d.activeReading) + '</div>' +
            '<div class="card-advice-box"><b>💡 大耕老師行動建議：</b>' + escHtml(d.card.advice) + '</div>' +
            (d.card.number ? '<div class="card-timing-box"><b>⏳ 應期參考：</b>數值為 ' + d.card.number + '（約 ' + d.card.number + ' 天或 ' + d.card.number + ' 個月內有所應動）</div>' : '') +
            (state.chart && link.matches.length ? '<div class="card-timing-box" style="background:#f3e5f5;border-left-color:#7b1fa2;"><b>📍 命盤連動落點：</b>' +
              link.matches.map((m) => escHtml(m.title) + (m.tags.length ? ' 〔' + m.tags.map(escHtml).join('・') + '〕' : '') +
                ' <button type="button" class="mini card-loc-btn" data-p="' + m.palaceIndex + '">定位此宮</button>').join('<br>') +
              '</div>' : '') +
            '</div>';
        });
        html += '</div>';
        if (selectedMode === 'innerOuter' && drawnResult.length === 5) {
          const lines = C.innerOuterSummary(selectedTopic, drawnResult.map((d) => ({ name: d.card.name, upright: d.isUpright, number: d.card.number == null ? null : d.card.number, keywords: d.card.keywords })));
          html += '<div class="card-advice-box" data-zc-inner-outer-summary><b>內外雙主星合論：</b><br>' + lines.map((l) => '・' + escHtml(l)).join('<br>') + '</div>';
        }
      }
      if (zoom) {
        html += '<div class="zc-zoom" data-zc-zoom>' + cardFaceHtml(C, zoom.card, zoom.isUpright) +
          '<div class="zc-zoom-cap">' + escHtml(zoom.positionName + '・' + zoom.card.name + '（' + zoom.orientationLabel + '）') + '</div></div>';
      }

      showSheet(html);
      picked.forEach((p) => { p.fresh = false; });
      const root = $('sheetContent');
      bindCardArt(root);

      // 事件綁定
      root.querySelectorAll('.card-loc-btn').forEach((btn) => {
        btn.onclick = () => {
          const pIdx = Number(btn.dataset.p);
          closeSheet();
          select(pIdx);
        };
      });
      root.querySelectorAll('.card-topic-btn').forEach((btn) => {
        btn.onclick = () => {
          keepQuestion();
          selectedTopic = btn.dataset.t;
          renderCards();
        };
      });

      root.querySelectorAll('.card-spread-tab').forEach((btn) => {
        btn.onclick = () => {
          keepQuestion();
          selectedMode = btn.dataset.m;
          resetDraw();
          renderCards();
        };
      });
      root.querySelectorAll('[data-zc-pick]').forEach((btn) => {
        btn.onclick = () => { keepQuestion(); pick(Number(btn.dataset.zcPick)); renderCards(); };
      });
      root.querySelectorAll('[data-zc-slot]').forEach((btn) => {
        btn.onclick = () => { keepQuestion(); zoom = picked[Number(btn.dataset.zcSlot)]; renderCards(); };
      });
      root.querySelectorAll('[data-zc-thumb]').forEach((btn) => {
        btn.onclick = () => { keepQuestion(); zoom = drawnResult[Number(btn.dataset.zcThumb)]; renderCards(); };
      });
      const zEl = root.querySelector('[data-zc-zoom]');
      if (zEl) zEl.onclick = () => { zoom = null; renderCards(); };

      const qEl = $('cardQuestion');
      if (qEl) qEl.oninput = () => { questionText = qEl.value; };
      const tEl = $('cardTimes');
      if (tEl) tEl.oninput = () => { timesText = tEl.value; };

      const drawBtn = $('cardDrawBtn');
      if (drawBtn) drawBtn.onclick = () => { keepQuestion(); shuffle(); };
      const quickBtn = $('cardQuickBtn');
      if (quickBtn) quickBtn.onclick = () => { keepQuestion(); quickDraw(); };
    }

    renderCards();
  }

  // ---------------------------------------------------------- 紫微占卦（紫卦）：簡少年版／大耕版（引擎 zigua.js；App 對應 lib/divination_ui.dart）
  const ZG_TONE = { 吉: '#107c41', 凶: '#b3121b' };
  const ZG_ROLES = { jian: ['本宮', '對宮', '一起看', '三方', '暗合', '夾'], dageng: ['外顯', '內心', '結構', '潛在', '入卦', '檢查'] };
  const zgLabel = (s) => (s === 'dageng' ? '大耕版' : '簡少年版');
  const zgNum = (v) => String(Math.round(v * 100) / 100);
  const zgSchool = () => ((readAppExtra().settings || {}).divinationSchool === 'dageng' ? 'dageng' : 'jian');
  function setZgSchool(s) {
    const ex = readAppExtra();
    ex.settings = { ...(ex.settings || {}), divinationSchool: s };
    writeAppExtra(ex);
  }
  const zgData = () => ({ kb: byId, teachers: teachEntries(), patterns: effectivePatterns() || window.PATTERNS || { patterns: [] } });
  const zgStepsText = (cb) => cb.steps.join(' → ') + '，從子位數到' + Z.ZHI[cb.branch];
  const zgMethodText = (cast) => (cast.method === 'zodiac' ? '生肖起卦：' + cast.input
    : cast.method === 'number' ? '數字起卦：' + cast.input + '（' + zgStepsText(cast) + '）'
      : cast.method === 'natal' ? '命盤起卦：' + cast.input + '，卦盤命宮在' + Z.ZHI[cast.branch] + '（大耕進階班 p16）' : '時間起卦（非教材做法）');
  const zgResultContext = (cast, question) => ({ cast, question, compare: false, chart: null, readings: {},
    num: { palaces: window.ZiweiZigua.numberPalaces(cast.topic, cast.eventPalaces), unit: '', custom: '' } });

  /** 數字推算（大耕版；洛書九宮數，大耕進階班 p72）：取數宮位可改、單位可選，超出問題時間範圍時提示 */
  function zgNumbersHtml(ctx) {
    const G = window.ZiweiZigua, n = ctx.num, range = ctx.cast.range || '';
    const nums = G.numbers(ctx.chart, n.palaces, range, n.unit);
    const unitText = n.unit === '自訂' ? n.custom : n.unit;
    const chip = (act, v, label, on) => '<button type="button" class="chip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + escHtml(v) + '">' + escHtml(label) + '</button>';
    return '<div class="mean" data-zg="numbers"><h3>數字推算（洛書九宮數，大耕進階班 p72）</h3>' +
      '<p class="meta">取數宮位（點選增減）：</p><div class="synform">' + Z.PALACE_NAMES.map((p) => chip('zgNumPalace', p, pn(p), n.palaces.includes(p))).join('') + '</div>' +
      '<div>' + nums.palaces.map((r) => '<b>' + escHtml(pn(r.palace)) + '（' + r.zhi + '）＝' + r.n + '</b>').join('　') + '</div>' +
      '<p class="meta">單位：</p><div class="synform">' + [...G.UNITS, '自訂'].map((u) => chip('zgNumUnit', u, u, n.unit === u)).join('') + '</div>' +
      (n.unit === '自訂' ? '<div class="synform"><input id="zgNumCustom" aria-label="自訂單位" placeholder="例如：人、件、千元" value="' + escHtml(n.custom) + '">' +
        '<button type="button" data-act="zgNumUnit" data-v="自訂套用">套用</button></div>' : '') +
      (nums.combos.length ? nums.combos.map((x) => '<div data-zg-num="' + escHtml(x.kind + ' ' + x.expr) + '"><small class="meta">' + escHtml(x.kind) + '</small>　<b>' +
        escHtml(x.expr + ' = ' + x.value + unitText) + '</b>' + (x.over ? '<small style="color:' + ZG_TONE.凶 + '" data-zg="over">　超出「' + escHtml(range) + '」（約 ' +
        Math.floor(nums.limit) + escHtml(unitText) + ' 以內）</small>' : '') + '</div>').join('') : '<p class="meta">請至少選一個宮位。</p>') +
      nums.notes.map((x) => '<div class="meta">・' + escHtml(x) + '</div>').join('') + '</div>';
  }
  /** 問 AI 的卦盤文字（大耕版附預設宮位的數字推算） */
  function zgAiDoc(ctx, school) {
    const G = window.ZiweiZigua, cast = ctx.cast;
    const nums = school === 'dageng' ? G.numbers(ctx.chart, G.numberPalaces(cast.topic, cast.eventPalaces)) : null;
    const board = window.ZiweiChartText ? window.ZiweiChartText.chartText(ctx.chart, { footer: false }) : '';
    return ptext(G.aiDoc(cast, ctx.readings[school], ctx.question, board, nums));
  }

  function zgCastOfRecord(record) {
    const { school, method, input, steps, branch, seed, birth, topicId, eventPalaces, range, chartSchool, natal } = record;
    if (record.v !== 2 || !['zodiac', 'number', 'time', 'natal'].includes(method) || !Z.ZHI[branch] ||
        (method === 'natal' && !(natal && typeof natal === 'object')) ||
        !birth || !['y', 'm', 'd', 'h', 'mi'].every((k) => Number.isInteger(birth[k])) ||
        !Array.isArray(eventPalaces) || !Z.PALACE_NAMES.includes(eventPalaces[0])) return null;
    return { v: 2, school: school === 'dageng' ? 'dageng' : 'jian', method, input, steps: steps || [], branch, seed,
      birth, topic: topicId, eventPalaces, range, chartSchool, ...(method === 'natal' ? { natal } : {}) };
  }

  /** 一版解卦：吉凶並列、重點、依角色分段、其他老師參考、一般建議（收合） */
  function zgReadingHtml(r) {
    const roles = ZG_ROLES[r.school];
    let h = '<div class="mean" data-zg="reading-' + r.school + '"><h3>' + zgLabel(r.school) +
      '　<span style="color:' + ZG_TONE.吉 + '">吉 ' + zgNum(r.good) + '</span>／<span style="color:' + ZG_TONE.凶 + '">凶 ' + zgNum(r.bad) + '</span></h3>' +
      '<p class="meta">' + escHtml(r.note) + '</p>' + r.highlights.map((x) => '<div>・' + escHtml(x) + '</div>').join('');
    roles.forEach((role, k) => {
      const ss = r.signs.filter((s) => s.role === role);
      if (!ss.length) return;
      h += '<details' + (k === 0 ? ' open' : '') + '><summary><b>' + role + '（' + escHtml(uniq(ss.map((s) => s.palace)).join('、')) + '）</b></summary>' +
        ss.map((s) => '<div class="tch"><b style="color:' + (ZG_TONE[s.tone] || '#8a8378') + '">' + escHtml(s.tone) + '</b> <small class="meta">' + escHtml(s.part) + '</small>　' +
          escHtml(s.text) + (s.source ? '<small class="meta">　' + escHtml(s.source) + '</small>' : '') + '</div>').join('') + '</details>';
    });
    if (r.others.length) {
      h += '<details><summary><b>其他老師參考（' + r.others.length + '）</b></summary>' +
        r.others.map((q) => '<div class="tch">' + escHtml(q.teacher + '・' + q.title + '：' + q.text) + '<small class="meta">　' + escHtml(q.source) + '</small></div>').join('') + '</details>';
    }
    const A = window.ZiweiZigua.ADVICE;
    return h + '<details><summary class="meta">一般建議（程式整理，非老師原文）</summary><div class="meta">情勢順時：</div>' +
      A.good.map((a) => '<div>・' + escHtml(a) + '</div>').join('') + '<div class="meta">情勢不順時：</div>' +
      A.bad.map((a) => '<div>・' + escHtml(a) + '</div>').join('') + '</details></div>';
  }

  /** 卦盤＋解卦（起卦結果與紀錄重開共用）；ctx = { cast, question, compare, chart, readings } */
  function zgResultHtml(ctx) {
    const G = window.ZiweiZigua, cast = ctx.cast, b = cast.birth;
    if (!ctx.chart) ctx.chart = G.castChart(cast, readSchoolStore());
    if (!teachersReady()) return '<p class="mean">教材載入中…</p>';
    const read = (s) => ctx.readings[s] || (ctx.readings[s] = G.read(ctx.chart, cast, s, zgData()));
    const other = cast.school === 'dageng' ? 'jian' : 'dageng';
    const ev = ctx.chart.palaces.findIndex((p) => p.name === cast.eventPalaces[0]);
    return '<p><b>問題：' + escHtml(ctx.question) + '</b></p><div data-zg="method">' + escHtml(zgMethodText(cast)) + '</div>' +
      '<p class="meta">命宮：' + Z.ZHI[cast.branch] + '　事件宮：' + escHtml(cast.eventPalaces.join('、')) + (cast.range ? '　' + escHtml(cast.range) : '') +
      (cast.method === 'time' ? '' : '　亂序盤：' + b.y + '-' + b.m + '-' + b.d + ' ' + b.h + ':' + pad(b.mi) + ' ' + b.gender) + '</p>' +
      (cast.method === 'time' ? '' : '<p class="meta">命宮依起卦地支重新立極（星曜、宮干照原盤）。</p>') +
      (cast.school === 'dageng' ? '<p class="meta">大耕版的起卦方式取自簡少年 Ch24（大耕用命盤起卦的步驟在入門班課程影音，講義沒有）。</p>' : '') +
      '<div data-zg="board">' + boardGridHtml({ s: { chart: ctx.chart, name: '紫微占卦' }, year: null, side: 0, act: 'zg', sel: ev, noYear: true }) + '</div>' +
      zgReadingHtml(read(cast.school)) + (cast.school === 'dageng' ? zgNumbersHtml(ctx) : '') +
      '<div class="synform"><button type="button" class="chip' + (ctx.compare ? ' on' : '') + '" data-act="zgCompare">兩派對照（加看' + zgLabel(other) + '）</button>' +
      '<button type="button" data-act="zgCopy">📋 複製解卦文字</button>' +
      (state.chart ? '<button type="button" data-act="zgAskAi">🤖 問 AI 解卦</button>' : '') + '<span id="zgCopyStatus" role="status"></span></div>' +
      (ctx.compare ? zgReadingHtml(read(other)) + (other === 'dageng' ? zgNumbersHtml(ctx) : '') : '');
  }
  /** 結果區共用動作；回傳 true 表示已處理 */
  function zgResultAct(ctx, d, rerender) {
    const keep = () => { const y = $('sheetBody').scrollTop; rerender(); $('sheetBody').scrollTop = y; };
    if (d.act === 'zgNumPalace') {
      const n = ctx.num;
      n.palaces = n.palaces.includes(d.v) ? n.palaces.filter((p) => p !== d.v) : [...n.palaces, d.v];
      keep();
      return true;
    }
    if (d.act === 'zgNumUnit') {
      const n = ctx.num;
      if ($('zgNumCustom')) n.custom = String($('zgNumCustom').value || '').trim();
      if (d.v !== '自訂套用') n.unit = n.unit === d.v ? '' : d.v;
      keep();
      return true;
    }
    if (d.act === 'zgAskAi') {
      const school = ctx.cast.school;
      if (!ctx.readings[school]) return true;
      openAi('gemini', {
        title: 'AI 紫微占卦解卦',
        note: '提問會附上卦盤、問題、派別、事件宮與吉凶跡象（大耕版另附數字推算）；這是占卦用的卦盤，不是你的本命盤。',
        chartNote: '本次提問只附卦盤與解卦文字，預設不附本命盤的教材條目（支援多輪追問）。',
        chartDoc: zgAiDoc(ctx, school),
        noRefs: true,
        quickPrompts: window.ZiweiZigua.AI_PROMPTS,
      });
      return true;
    }
    if (d.act === 'zgCompare') {
      ctx.compare = !ctx.compare;
      const y = $('sheetBody').scrollTop;
      rerender();
      $('sheetBody').scrollTop = y;
      return true;
    }
    if (d.act === 'zgCopy') {
      const r = ctx.readings[ctx.cast.school];
      if (!r) return true;
      const text = ptext(window.ZiweiZigua.readingLines(ctx.cast, r, ctx.question).join('\n'));
      const feedback = $('zgCopyStatus');
      if (navigator.clipboard && navigator.clipboard.writeText) {
        Promise.resolve(navigator.clipboard.writeText(text)).then(
          () => { feedback.textContent = '已複製解卦文字'; },
          () => { feedback.textContent = '無法存取剪貼簿'; });
      } else feedback.textContent = '無法存取剪貼簿';
      return true;
    }
    return false;
  }

  function openDivinationModal() {
    const G = window.ZiweiZigua;
    if (!G) return;
    if (!teachersReady()) loadTeachers();
    const nowD = new Date();
    const thisLunarYear = Z.toLunar({ y: nowD.getFullYear(), m: nowD.getMonth() + 1, d: nowD.getDate() }).year;
    const f = { school: zgSchool(), question: '', topic: 'love', custom: '命宮', range: '三個月內', method: 'zodiac', zodiac: '', number: '', error: '', repeat: null,
      // 大耕命盤起卦（進階班 p16）：太歲入卦（對方生肖、生年天干）或運限官祿宮起卦（運限層、時間點）
      natalMode: 'taisui', otherZodiac: '', otherGan: null, layer: '流年', year: thisLunarYear, month: 1, leap: false };
    let res = null, saved = null;
    const sync = () => {
      const question = String($('zgQ').value || '');
      if (question.trim() !== f.question.trim()) f.repeat = null;
      f.question = question;
      if (f.method === 'number') f.number = String($('zgNum').value || '').trim();
      if ($('zgNatalYear')) { const y = parseInt($('zgNatalYear').value, 10); if (Number.isInteger(y)) f.year = y; }
      if ($('zgNatalMonth')) f.month = parseInt($('zgNatalMonth').value, 10) || 1;
      if ($('zgNatalLeap')) f.leap = !!$('zgNatalLeap').checked;
    };
    const chip = (act, v, label, on) => '<button type="button" class="chip' + (on ? ' on' : '') + '" data-act="' + act + '" data-v="' + escHtml(v) + '">' + escHtml(label) + '</button>';

    function render() {
      const n = G.NOTICES[f.school], t = G.TOPICS.find((x) => x.id === f.topic);
      const cb = f.method === 'number' ? G.castBranch('number', f.number) : null;
      let html = '<h2>🔮 紫微占卦</h2>' +
        '<div class="synform"><button type="button" data-act="zgRecords">📚 占卦紀錄庫（' + divRecords().length + '）</button></div>' +
        '<div class="synform">' + chip('zgSchool', 'jian', '簡少年版（紫卦）', f.school === 'jian') + chip('zgSchool', 'dageng', '大耕版', f.school === 'dageng') + '</div>' +
        '<details open data-zg="notice-' + f.school + '"><summary><b>' + escHtml(n.title) + '</b></summary>' + (n.lead ? '<div>' + escHtml(n.lead) + '</div>' : '') +
        n.items.map((x, i) => '<div>' + (i + 1) + '. ' + escHtml(x) + '</div>').join('') + '</details>' +
        '<h3>定義問題（必填）</h3><div class="synform"><input id="zgQ" aria-label="問事" maxlength="80" placeholder="例如：下個月的業績如何？" value="' + escHtml(f.question) + '"></div>' +
        '<h3>問題類型（決定事件宮）</h3><div class="synform">' + G.TOPICS.map((x) => chip('zgTopic', x.id, x.label, f.topic === x.id)).join('') + '</div>' +
        (f.topic === 'other'
          ? '<div class="synform">事件宮 ' + Z.PALACE_NAMES.map((p) => chip('zgPalace', p, p, f.custom === p)).join('') + '<small class="meta">（一起看對宮）</small></div>'
          : '<p class="meta">事件宮：' + escHtml(t.palace) + (t.with.length ? '；一起看：' + escHtml(t.with.join('、')) : '') + '（' + escHtml(t.source) + '）</p>');
      if (f.school === 'dageng') {
        html += '<h3>問題的時間範圍</h3><div class="synform">' + G.RANGES.map((r) => chip('zgRange', r, r, f.range === r)).join('') + '</div>' +
          (f.range === '半年內' || f.range === '一年以上' ? '<p data-zg="range-warn" style="color:' + ZG_TONE.凶 + '">大耕：盡可能問三個月內的事，唯有能力優異的占卦者才能推算到更長的時間。</p>' : '');
      }
      html += '<h3>起卦方式</h3><div class="synform">' + chip('zgMethod', 'zodiac', '生肖', f.method === 'zodiac') + chip('zgMethod', 'number', '數字', f.method === 'number') +
        (f.school === 'dageng' ? chip('zgMethod', 'natal', '命盤', f.method === 'natal') : '') +
        chip('zgMethod', 'time', '時間（非教材）', f.method === 'time') + '</div>';
      if (f.method === 'zodiac') {
        html += '<p class="meta">針對這件事，直覺說出一個生肖（簡少年 Ch24 p122）：</p><div class="synform">' + G.ZODIAC.map((z) => chip('zgZodiac', z, z, f.zodiac === z)).join('') + '</div>';
      } else if (f.method === 'number') {
        html += '<p class="meta">直覺說出 3 位數，加總到 12 以內，從子位順數（簡少年 Ch24 p124）：</p>' +
          '<div class="synform"><input id="zgNum" aria-label="三位數" inputmode="numeric" maxlength="3" placeholder="例如 789" value="' + escHtml(f.number) + '"></div>' +
          '<p id="zgSteps">' + (cb ? escHtml(zgStepsText(cb)) : '') + '</p>';
      } else if (f.method === 'natal') {
        html += '<p class="meta" data-zg="natal-note">' + (state.chart
          ? '用你自己的本命盤立極（大耕進階班 p16）；卦盤命宮代表對方，外顯看命宮、內心看遷移。'
          : '命盤起卦用你自己的本命盤立極（大耕進階班 p16）。目前沒有命盤，請先在盤面排好自己的命盤。') + '</p>' +
          '<div class="synform">' + chip('zgNatalMode', 'taisui', '太歲入卦', f.natalMode === 'taisui') + chip('zgNatalMode', 'career', '運限官祿宮起卦', f.natalMode === 'career') + '</div>';
        if (f.natalMode === 'taisui') {
          html += '<p class="meta">對方的生肖（對方生肖的地支在你盤上當卦的命宮）：</p><div class="synform">' +
            G.ZODIAC.map((z) => chip('zgNatalZodiac', z, z, f.otherZodiac === z)).join('') + '</div>' +
            '<p class="meta">對方生年天干（知道的話，把對方生年四化入卦；不知道可不選）：</p><div class="synform">' + chip('zgNatalGan', '', '不知道', f.otherGan == null) +
            [...Z.GAN].map((g, k) => chip('zgNatalGan', String(k), g, f.otherGan === k)).join('') + '</div>';
        } else {
          html += '<p class="meta">時間點：認識對方的時候看「對方是什麼樣的人」，現在看「對方當前的狀態」（進階班 p16）。取該運限的官祿宮當卦的命宮，該運限四化入卦。</p>' +
            '<div class="synform">' + G.NATAL_LAYERS.map((l) => chip('zgNatalLayer', l, l, f.layer === l)).join('') + '</div>' +
            '<div class="synform">農曆年 <input id="zgNatalYear" aria-label="農曆年" type="number" inputmode="numeric" min="1600" max="2600" style="width:6em" value="' + f.year + '">' +
            (f.layer === '流月' ? ' 月 <select id="zgNatalMonth" aria-label="農曆月">' + Array.from({ length: 12 }, (_, k) => '<option value="' + (k + 1) + '"' + (f.month === k + 1 ? ' selected' : '') + '>' + (k + 1) + ' 月</option>').join('') + '</select>' +
              ' <label><input id="zgNatalLeap" type="checkbox"' + (f.leap ? ' checked' : '') + '> 閏月</label>' : '') + '</div>';
        }
      } else html += '<p class="meta">用占卜當下的時間排盤（舊版做法，非教材做法），命宮照該盤。</p>';
      if (f.error) html += '<p data-zg="error" style="color:' + ZG_TONE.凶 + '">' + escHtml(f.error) + '</p>';
      if (f.repeat) {
        html += '<div class="mean" data-zg="repeat"><b>一事不二問</b><div>' + (f.school === 'dageng'
          ? '大耕：同樣的事短期（一個月）內不二問；「某人是否愛我」與「我們是否會結婚」算同一個問題。一個月內已經問過同一類問題：'
          : '簡少年：一事不二問。已經有類似的問題還沒回饋：') + '</div>' +
          f.repeat.slice(0, 5).map((h) => '<button type="button" class="cand" data-act="zgRepeatRecord" data-v="' + escHtml(h.id) + '">' +
            escHtml(String(h.time).split('T')[0] + '　' + h.question) + '</button>').join('') +
          '<div class="synform"><button type="button" data-act="zgRepeatCancel">不問了</button><button type="button" class="go" data-act="zgRepeatGo">仍要起卦</button></div></div>';
      } else html += '<button type="button" class="go" data-act="zgCast">✨ 起卦</button>';
      if (res) {
        html += '<hr><section id="zgResult">' + zgResultHtml(res) +
          '<button type="button" class="go" data-act="zgSave" style="width:100%;margin-top:10px;">' +
          (saved ? '★ 已存入占卦紀錄（點此修改）' : '📥 存入占卦紀錄（分類、組別、標籤）') + '</button></section>';
        if (!teachersReady()) loadTeachers().then(() => {
          if (state.sheetAct === onAct) { sync(); render(); $('zgResult').scrollIntoView?.(); }
        });
      }
      showSheet(html);
      $('zgQ').value = f.question;
      if ($('zgNum') && f.method === 'number') {
        $('zgNum').value = f.number;
        $('zgNum').oninput = () => {
          const c = G.castBranch('number', String($('zgNum').value || '').trim());
          $('zgSteps').textContent = c ? zgStepsText(c) : '';
        };
      }
      state.sheetAct = onAct;
    }
    function cast(force) {
      const q = f.question.trim();
      if (!q) { f.error = '請先寫下要問的問題（兩位老師都要求問題要清楚）。'; render(); return; }
      const input = f.method === 'zodiac' ? f.zodiac : f.method === 'number' ? f.number : '';
      const natalOpts = f.method !== 'natal' ? null : f.natalMode === 'taisui'
        ? { mode: 'taisui', zodiac: f.otherZodiac, gan: f.otherGan }
        : { mode: 'career', layer: f.layer, year: f.year, ...(f.layer === '流月' ? { month: f.month, leap: f.leap } : {}) };
      const natalBirth = f.method === 'natal' && state.chart ? { ...state.chart.birthSolar, mi: state.chart.birthSolar.mi || 0, gender: state.chart.gender } : null;
      if (f.method === 'natal') {
        const err = !state.chart ? '命盤起卦要用你自己的命盤：請先在盤面排好自己的命盤再來。'
          : f.natalMode === 'taisui' && !f.otherZodiac ? '請點對方的生肖。'
            : !G.natalCastOf(state.chart, natalOpts) ? '這個時間點不在命盤的運限範圍內（例如出生之前），請換一個年份。' : '';
        if (err) { f.error = err; render(); return; }
      } else if (f.method !== 'time' && !G.castBranch(f.method, input)) {
        f.error = f.method === 'zodiac' ? '請點一個生肖。' : '請輸入 3 位數（000 不行）。';
        render();
        return;
      }
      const now = new Date();
      if (!force) {
        const hits = G.repeatCheck(f.school, q, f.topic, divRecords(), now.toISOString());
        if (hits.length) { f.repeat = hits; f.error = ''; render(); return; }
      }
      const ci = Z.PALACE_NAMES.indexOf(f.custom);
      const c = G.makeCast({ method: f.method, input, seed: G.seedOf(now.getTime()), topic: f.topic, school: f.school,
        now: { y: now.getFullYear(), m: now.getMonth() + 1, d: now.getDate(), h: now.getHours(), mi: now.getMinutes() }, range: f.range,
        palaces: f.topic === 'other' ? [f.custom, Z.PALACE_NAMES[(ci + 6) % 12]] : null, chartSchool: readSchoolStore(), natalBirth, natal: natalOpts });
      f.error = ''; f.repeat = null;
      res = zgResultContext(c, q);
      saved = null;
      render();
      $('zgResult').scrollIntoView?.();
    }
    function onAct(d) {
      sync();
      if (res && zgResultAct(res, d, render)) return;
      if (d.act === 'zgSchool') {
        f.school = d.v === 'dageng' ? 'dageng' : 'jian'; setZgSchool(f.school); f.repeat = null;
        if (f.school !== 'dageng' && f.method === 'natal') f.method = 'zodiac'; // 命盤起卦只在大耕版
        render();
      }
      else if (d.act === 'zgTopic') { f.topic = d.v; f.repeat = null; render(); }
      else if (d.act === 'zgPalace') { f.custom = d.v; render(); }
      else if (d.act === 'zgRange') { f.range = d.v; render(); }
      else if (d.act === 'zgMethod') { f.method = d.v; f.error = ''; render(); }
      else if (d.act === 'zgZodiac') { f.zodiac = d.v; render(); }
      else if (d.act === 'zgNatalMode') { f.natalMode = d.v === 'career' ? 'career' : 'taisui'; f.error = ''; render(); }
      else if (d.act === 'zgNatalZodiac') { f.otherZodiac = d.v; render(); }
      else if (d.act === 'zgNatalGan') { f.otherGan = d.v === '' ? null : Number(d.v); render(); }
      else if (d.act === 'zgNatalLayer') { f.layer = d.v; render(); }
      else if (d.act === 'zgCast') cast(false);
      else if (d.act === 'zgRepeatGo') cast(!!f.repeat);
      else if (d.act === 'zgRepeatCancel') { f.repeat = null; render(); }
      else if (d.act === 'zgRepeatRecord' && f.repeat?.some((h) => h.id === d.v)) {
        state.divView = null;
        openDivRecords(render, d.v);
      }
      else if (d.act === 'zgRecords') { state.divView = null; openDivRecords(render); }
      else if (d.act === 'zgSave' && res && res.readings[res.cast.school]) {
        const now = new Date();
        const base = saved || G.recordOf(res.cast, res.readings[res.cast.school], res.question, now.toISOString(), 'div-' + now.getTime() + '-' + Math.floor(Math.random() * 1e6));
        openDivSave(base, (r) => { saved = r; render(); });
      }
    }
    render();
  }

  // ---------------------------------------------------------- 神煞雜曜速查與設定
  function openShenshaModal() {
    const { chart } = state;
    if (!chart || !window.Shensha) return;
    const isShowing = state.showShensha !== false;
    const extStars = !!prefs().showExtendedStars;
    const byPalace = window.Shensha.shenshaByPalace(chart, extStars);
    const gods = window.Shensha.twelveGodsOf(chart);
    const G = window.Shensha.TWELVE_GOD_GROUPS;

    let html = '<h2>✨ 神煞雜曜與十二神速查</h2>' +
      '<p class="meta">依《紫微斗數全書》中州派安星法與簡少年講義整理。命主 ' + window.Shensha.mingZhu(chart) +
      '、身主 ' + window.Shensha.shenZhu(chart) + '。</p>' +
      '<div style="display:flex;align-items:center;justify-content:space-between;padding:10px 12px;background:#f3efe7;border-radius:8px;margin-bottom:12px;">' +
      '<span style="font-size:calc(13px * var(--fs, 1));font-weight:600;">在命盤各宮顯示神煞雜曜</span>' +
      '<input type="checkbox" id="toggleShenshaCb" ' + (isShowing ? 'checked' : '') + ' style="width:20px;height:20px;cursor:pointer;">' +
      '</div>' +
      '<div style="display:flex;align-items:center;justify-content:space-between;padding:10px 12px;background:#f3efe7;border-radius:8px;margin-bottom:12px;">' +
      '<span style="font-size:calc(13px * var(--fs, 1));font-weight:600;">顯示延伸古法小星（月馬、副截空、副旬空、月破、天赦、劫煞）</span>' +
      '<input type="checkbox" id="toggleExtendedStarsCb" ' + (extStars ? 'checked' : '') + ' style="width:20px;height:20px;cursor:pointer;">' +
      '</div>' +
      '<div style="display:flex;align-items:center;justify-content:space-between;padding:10px 12px;background:#f3efe7;border-radius:8px;margin-bottom:12px;">' +
      '<span style="font-size:calc(13px * var(--fs, 1));font-weight:600;">在命盤各宮底部顯示十二神</span>' +
      '<input type="checkbox" id="toggleGodsCb" ' + (state.showGods ? 'checked' : '') + ' style="width:20px;height:20px;cursor:pointer;">' +
      '</div>' +
      '<div style="display:flex;align-items:center;justify-content:space-between;padding:10px 12px;background:#f3efe7;border-radius:8px;margin-bottom:12px;">' +
      '<span style="font-size:calc(13px * var(--fs, 1));font-weight:600;">在宮格標示向心／離心自化（↻離心、向＝向心）</span>' +
      '<input type="checkbox" id="toggleSelfHuaCb" ' + (state.showSelfHua ? 'checked' : '') + ' style="width:20px;height:20px;cursor:pointer;">' +
      '</div>' +
      '<p class="meta">' + G.map((g) => '<b>' + g.label + '</b>：' + g.rule).join('<br>') + '</p>' +
      '<div style="display:flex;flex-direction:column;gap:8px;">';

    chart.palaces.forEach((p, idx) => {
      const stars = byPalace[idx] || [];
      html += '<div style="background:#fff;border:1px solid var(--line);border-radius:8px;padding:8px 10px;">' +
        '<div style="font-size:calc(13px * var(--fs, 1));font-weight:600;margin-bottom:4px;color:#14508c;">' + pn(p.name) + '宮（' + Z.ZHI[idx] + '）</div>' +
        '<div class="gd" style="font-size:calc(12px * var(--fs, 1));margin-bottom:3px;">十二神：' + G.map((g) => escHtml(PR.annotatedName(g.key, gods[g.key][idx]))).join('、') + '</div>' +
        '<div style="display:flex;flex-direction:column;gap:3px;">' +
        stars.map(s => {
          const info = window.Shensha.byName[s] || {};
          const cls = info.kind === '吉' ? 'ss-good' : (info.kind === '凶' ? 'ss-bad' : 'ss-mid');
          const br = Z.starBrightness ? Z.starBrightness(s, idx, (chart.school && chart.school.brightnessSchool) || '全書') : '';
          const tag = br ? `${info.kind || '中'}・${br}` : (info.kind || '中');
          return '<div style="font-size:calc(12px * var(--fs, 1));line-height:1.5;">' +
            '<span class="' + cls + '" style="font-weight:600;padding:1px 4px;border-radius:3px;margin-right:4px;">[' + tag + '] ' + s + '</span>' +
            '<span style="color:#7a746c;font-size:calc(11px * var(--fs, 1));">(' + (info.basis || '') + ')</span> ' +
            (info.meaning || '') + '</div>';
        }).join('') +
        '</div></div>';
    });
    html += '</div>';

    $('sheetBody').scrollTop = 0;
    $('sheetContent').innerHTML = ptext(html);
    $('sheet').classList.add('open');

    const cb = $('toggleShenshaCb');
    if (cb) {
      cb.onchange = () => {
        state.showShensha = cb.checked;
        store('ziwei.showShensha', String(cb.checked));
        draw();
      };
    }
    const extCb = $('toggleExtendedStarsCb');
    if (extCb) {
      extCb.onchange = () => {
        setPrefs({ showExtendedStars: extCb.checked });
        draw();
        openShenshaModal();
      };
    }
    const hcb = $('toggleSelfHuaCb');
    if (hcb) {
      hcb.onchange = () => {
        state.showSelfHua = hcb.checked;
        store('ziwei.showSelfHua', String(hcb.checked));
        draw();
      };
    }
    const gcb = $('toggleGodsCb');
    if (gcb) {
      gcb.onchange = () => {
        state.showGods = gcb.checked;
        store('ziwei.showGods', String(gcb.checked));
        draw();
      };
    }
  }

  // ---------------------------------------------------------- 簡少年 ch11-26 實戰提示（teachers 的 practice 條目）
  /** 依主題 id 列出看盤步驟與實戰題目；教材還沒載入就不顯示 */
  function practiceList(topic) {
    return teachEntries().filter((e) => e.type === 'practice' && (e.topics || []).includes(topic))
      .map((e) => '<details class="notes"><summary>' + escHtml(e.code + '　' + e.title) + '</summary>' +
        '<p class="mean">' + e.text.map(escHtml).join('<br>') + '</p>' + srcHtml(e.source, e.teacher) + '</details>').join('');
  }

  // ---------------------------------------------------------- 吳明光課程大綱（第 12–28 節）
  /** topic 給主題 id 只列相關集數；不給列全部 */
  function lectureList(topic) {
    const eps = ((window.LECTURES && window.LECTURES.episodes) || []).filter((e) => !topic || e.topics.includes(topic));
    const esc = window.ZiweiEscape.html;
    return eps.map((e) => '<details class="notes"><summary>第 ' + e.lesson + ' 節　' + esc(e.title) + '（影片 ' + e.video + '）</summary>' +
      (e.summary ? '<p class="mean">' + esc(e.summary) + '</p>' : '') +
      e.sections.map((s) => '<p><a class="lec" data-vid="' + e.video + '|' + esc(s.time) + '">▶ ' + esc(s.time) + '</a>　<b>' + esc(s.title) + '</b>' + (s.points.length ? '<br>' + s.points.map(esc).join('<br>') : '') + '</p>').join('') +
      '</details>').join('');
  }
  function closeSheet() { if (aiUi) aiUi.cancel(); state.searchJob = null; state.sheetAct = null; $('sheet').classList.remove('open'); highlight(null); }

  const pad = (n) => String(n).padStart(2, '0');
  const hm = (c) => pad(c.h) + ':' + pad(c.mi);
  const NO_FIX = '';   // 出生地選單第一項：不校正（直接用鐘錶時間）

  /** 鐘錶時間 -> 排盤用時間（真太陽時）與提示文字 */
  const CT = () => window.ZiweiCities;
  function customBirthPlace(id) {
    return (readAppExtra().places || []).find(p => p.id === id) || null;
  }
  function csvPlace(name) {
    if (Object.hasOwn(X.PLACES, name)) return { id: name, name };
    const custom = (readAppExtra().places || []).filter(p => p.id === name || p.name === name);
    if (custom.length) return custom.length === 1 ? { id: custom[0].id, name: custom[0].name } : null;
    const city = CT()?.byKey(name);
    if (city) return { id: city.key, name: city.label };
    const key = CT()?.cityKey(name);
    const matches = CT()?.search(name, { limit: 200 }).filter(c => [c.name,c.en,c.label].some(s => CT().cityKey(s) === key)) || [];
    return matches.length === 1 ? { id: matches[0].key, name: matches[0].label } : null;
  }
  /** 離線城市（city:… 鍵）：依 IANA 時區算出生當日 UTC 時差，再校正真太陽時 */
  function cityBirthTime(clock, place, dstOverride) {
    const c = CT() && CT().byKey(place);
    if (!c) return null;
    const region = X.dstRegionForZone ? X.dstRegionForZone(c.zone) : '';
    const useDst = dstOverride != null && region && X.dstStatus && X.dstStatus(clock, region) !== 'utc9';
    const offMin = useDst ? (dstOverride ? 540 : 480) : CT().zoneOffset(c.zone, clock);
    const r = X.trueSolar(clock, c.longitude, '', null, offMin / 60);
    const f = (v) => (v >= 0 ? '+' : '−') + Math.abs(v).toFixed(1);
    const parts = ['經度 ' + f(r.lonMin), '均時差 ' + f(r.eotMin)];
    if (r.dstMin) parts.unshift('時區校正 ' + f(r.dstMin));
    const dayShift = r.true.d !== clock.d ? '（' + r.true.m + '/' + r.true.d + '）' : '';
    let note = '真太陽時 ' + hm(r.true) + dayShift + '　' + parts.join('、') + ' 分（' + c.label + '，UTC' + (offMin >= 0 ? '+' : '−') +
      Math.floor(Math.abs(offMin) / 60) + (Math.abs(offMin) % 60 ? ':' + pad(Math.abs(offMin) % 60) : '') + '）';
    const dstInfo = region && X.dstPrompt ? X.dstPrompt(clock, region, dstOverride) : null;
    if (dstInfo) note += '　' + dstInfo.extraHint;
    if (X.nearHourBoundary(r.true.h, r.true.mi)) note += '　⚠ 時辰交界附近，可用「定盤」比對';
    return { birth: r.true, note, steps: X.trueSolarSteps(clock, c.longitude, r, c.label), dstInfo };
  }

  function birthTime(clock, place, dstOverride) {
    const dstOpt = typeof dstOverride === 'boolean' ? dstOverride : null;
    const custom = place && customBirthPlace(place);
    if (custom) {
      const region = !Number.isInteger(custom.offsetMinutes) && X.dstRegionForZone ? X.dstRegionForZone(custom.zone) : '';
      const useDst = dstOpt != null && region && X.dstStatus && X.dstStatus(clock, region) !== 'utc9';
      const offset = useDst ? (dstOpt ? 540 : 480)
        : (Number.isInteger(custom.offsetMinutes) ? custom.offsetMinutes : CT()?.zoneOffset(custom.zone, clock));
      if (!Number.isFinite(offset)) throw new Error('找不到出生地的時區');
      const r = X.trueSolar(clock, custom.longitude, '', null, offset / 60);
      const dstInfo = region && X.dstPrompt ? X.dstPrompt(clock, region, dstOpt) : null;
      return { birth: r.true, note: '真太陽時 ' + hm(r.true) + '・' + custom.name + (dstInfo ? '　' + dstInfo.extraHint : ''), steps: X.trueSolarSteps(clock, custom.longitude, r, custom.name), dstInfo };
    }
    if (place && String(place).startsWith('city:')) {
      const r = cityBirthTime(clock, place, dstOpt);
      if (r) return r;
    }
    if (!place || !X || !X.PLACES[place]) {
      return { birth: clock, note: X && X.nearHourBoundary(clock.h, clock.mi) ? '時辰交界附近，建議選出生地校正真太陽時，或用「定盤」比對' : '', dstInfo: null };
    }
    const [lon, region] = X.PLACES[place];
    const useDst = dstOpt != null && region && X.dstStatus && X.dstStatus(clock, region) !== 'utc9';
    const r = X.trueSolar(clock, lon, region, useDst ? dstOpt : null);
    const steps = X.trueSolarSteps(clock, lon, r, place);
    const f = (v) => (v >= 0 ? '+' : '−') + Math.abs(v).toFixed(1);
    const parts = ['經度 ' + f(r.lonMin), '均時差 ' + f(r.eotMin)];
    if (r.dstMin) parts.unshift((region === '台灣' && clock.y < 1946 ? 'UTC+9 ' : '日光節約 ') + f(r.dstMin));
    const dayShift = r.true.d !== clock.d ? '（' + r.true.m + '/' + r.true.d + '）' : '';
    let note = '真太陽時 ' + hm(r.true) + dayShift + '　' + parts.join('、') + ' 分';
    const dstInfo = region && X.dstPrompt ? X.dstPrompt(clock, region, dstOpt) : null;
    if (dstInfo) note += '　' + dstInfo.extraHint;
    if (X.nearHourBoundary(r.true.h, r.true.mi)) note += '　⚠ 時辰交界附近，可用「定盤」比對';
    return { birth: r.true, note, steps, dstInfo };
  }

  const SCHOOL_STORE_KEYS = {
    geng: 'ziwei.geng', wu: 'ziwei.wu', ren: 'ziwei.ren', gui: 'ziwei.gui',
    yearSwitch: 'ziwei.yearSwitch', lateZi: 'ziwei.lateZi', leap: 'ziwei.leap',
    huoLing: 'ziwei.huoLing', kuiyue: 'ziwei.kuiyue', tianma: 'ziwei.tianma',
    xiaoxian: 'ziwei.xiaoxian', shenshaRule: 'ziwei.shenshaRule',
    flowStarLevel: 'ziwei.flowStarLevel', brightnessSchool: 'ziwei.brightnessSchool', chartMode: 'ziwei.chartMode',
    childhood: 'ziwei.childhood', multipleBirthPalace: 'ziwei.multipleBirthPalace', customSihua: 'ziwei.customSihua',
  };
  function readSchoolStore() {
    const raw = { geng: $('geng').value };
    Object.keys(SCHOOL_STORE_KEYS).forEach((k) => {
      if (k !== 'geng') raw[k] = store(SCHOOL_STORE_KEYS[k]);
    });
    return Z.schoolFrom(raw);
  }
  function writeSchoolStore(sch) {
    const norm = Z.schoolFrom(sch);
    disk.batch(Object.fromEntries(Object.keys(SCHOOL_STORE_KEYS).map((k) => [SCHOOL_STORE_KEYS[k], norm[k]])));
  }

  /** 門派設定（四化／晚子時／閏月／安星）＋雙胞胎；與 Flutter 版相同，預設值＝大耕講義 */
  function schoolOpts(twin) {
    return { ...readSchoolStore(), twinOrder: twin === undefined ? (state.twin || 1) : twin };
  }

  /** 他家命盤匯入：核對後的生辰是他家盤的時辰，出生地改為不校正，以免真太陽時讓時辰跳格 */
  function openChartOcr() {
    if (!window.ChartOcr) return;
    window.ChartOcr.openModal({
      school: readSchoolStore(),
      ai: aiFeature().currentSettings(),
      onApply: (r) => {
        const hadPlace = !!$('place').value;
        $('date').value = r.date;
        $('time').value = r.time;
        $('gender').value = r.gender;
        $('place').value = NO_FIX;
        state.dstOverride = null; store('ziwei.dstOverride', '');
        state.twin = 1;
        submit({ preventDefault() {} });
        $('hint').textContent = '已帶入' + (r.name ? '「' + r.name + '」' : '他家命盤') + '的生辰' + (r.verified ? '，盤面驗證一致' : '') +
          (hadPlace ? '；已取消出生地真太陽時校正，與他家盤時辰一致' : '');
      },
    });
  }
  function submit(ev) {
    if (ev) ev.preventDefault();
    const dateStr = $('date').value;
    const timeStr = $('time').value || '12:00';
    const gender = $('gender').value;
    let yearVal = $('year').value;
    if (!dateStr) return;
    const [y, m, d] = dateStr.split('-').map(Number);
    const [h, mi] = timeStr.split(':').map(Number);
    try {
      const bt = birthTime({ y, m, d, h, mi }, $('place').value, state.dstOverride);
      const chart = Z.chartFromSolar(bt.birth, gender, schoolOpts());
      if (yearVal) {
        const age = Number(yearVal) - chart.lunar.year + 1;
        const maxAge = Math.max(...chart.palaces.filter((p) => p.decade).map((p) => p.decade[1]));
        if (age < 1 || age > maxAge) {
          yearVal = String(chart.lunar.year);
          $('year').value = yearVal;
        }
      }
      state.chart = chart;
      state.birth = bt.birth;
      state.ov = yearVal ? Z.overlay(chart, Number(yearVal)) : null;
      if (state.recActive) {
        const yr = state.ov ? state.ov.year : null;
        const mo = state.ov && state.flow ? state.flow.month : null;
        const lp = !!(state.ov && state.flow && state.flow.leap);
        const pk = yr + '|' + mo + '|' + lp;
        if (pk !== state.recActive.lastPeriodKey) {
          state.recActive.lastPeriodKey = pk;
          recordEvent('period_change', { year: yr, month: mo, monthLeap: lp });
        }
      }
      state.title = '紫微斗數命盤';
      draw();
      $('hint').textContent = bt.note + (y < 1900 || y > 2100 ? '　曆法：前推格里曆、UTC+8 現代農曆回推，可能與歷代官曆不同；遠期近午夜可能差一天。' : '');
      $('hint').className = bt.note.includes('⚠') || bt.note.startsWith('時辰交界') ? 'warn' : '';
      // 真太陽時校正步驟（N8；同 App _showSolarSteps）與夏令時切換
      state.solarSteps = bt.steps || null;
      if ($('solarSteps')) {
        const dAct = bt.dstInfo;
        $('solarSteps').innerHTML = (state.solarSteps ? '<button type="button" class="mini" data-solar="1">真太陽時怎麼算？</button>' : '') +
          (dAct ? ' <button type="button" class="mini" id="dstToggleBtn" data-dst="' + (dAct.nextDst == null ? 'auto' : String(dAct.nextDst)) + '">' + escHtml(dAct.buttonLabel) + '</button>' : '');
        $('solarSteps').onclick = (e) => {
          const db = e && e.target && e.target.closest ? e.target.closest('[data-dst]') : null;
          if (db) {
            const v = db.dataset.dst;
            state.dstOverride = v === 'true' ? true : v === 'false' ? false : null;
            store('ziwei.dstOverride', state.dstOverride == null ? '' : String(state.dstOverride));
            submit();
            return;
          }
          if (!state.solarSteps) return;
          showSheet('<h2>真太陽時怎麼算</h2>' + state.solarSteps.map((t, i) => '<p class="solar-step">' + (i + 1) + '. ' + escHtml(t) + '</p>').join('') +
            '<p class="meta">紫微斗數以出生地的太陽位置定時辰，所以用真太陽時排盤；台灣 1946–1979 與中國 1986–1991 曾實行夏令時（部分資料 1988 年自 4/10 起算），若長輩口述未撥鐘可直接切換，或用「定盤」比對。</p>');
        };
      }
      const boundaryQuick = $('boundaryQuick');
      if (boundaryQuick) { boundaryQuick.style.display = bt.note.includes('交界') ? '' : 'none'; boundaryQuick.onclick = () => personal().boundary(); }
      if (ev) { remember(currentInput()); state.formOpen = false; renderSummary(); }
    } catch (e) {
      $('hint').textContent = e instanceof LS.StorageError ? e.message : '排盤失敗：' + e.message;
    }
  }

  // ---------------------------------------------------------- 紀錄（本機，最多 100 筆；可加標籤）
  function history() {
    try { const v = JSON.parse(store('ziwei.history') || '[]'); return Array.isArray(v) ? v : []; } catch (e) { return []; }
  }
  const histKey = LIB.identity;
  function remembered(inp) {
    const old = history();
    const prev = old.find(i => LIB.matches(i, inp));
    const tags = T ? T.normalizeTags(T.tagsOf(prev).concat(T.tagsOf(inp))) : [];
    return LIB.remember(old, inp, tags);
  }
  function remember(inp) { store('ziwei.history', JSON.stringify(remembered(inp))); }
  function applyInput(i) {
    state.loadedRecord = i.id ? i : null;
    state.eventOwnerOverride = null;
    state.eventSnapshotOverride = null; state.eventChartOverride = null;
    if (i.date) $('date').value = i.date;
    if (i.time) $('time').value = i.time;
    if (i.gender) $('gender').value = i.gender;
    $('year').value = i.year || '';
    $('place').value = i.place && (X.PLACES[i.place] || ensureCityOption(i.place)) ? i.place : NO_FIX;
    state.dstOverride = typeof i.dstOverride === 'boolean' ? i.dstOverride : null;
    store('ziwei.dstOverride', state.dstOverride == null ? '' : String(state.dstOverride));
    if (i.geng && Z.GENG_VARIANTS[i.geng]) $('geng').value = i.geng;
    writeSchoolStore({ ...readSchoolStore(), ...i, geng: $('geng').value });
    state.twin = (i.twin || 1);
    submit();
  }
  // 深色模式換色（工具頁寫死的淺色 inline 顏色）在 dark_flip.js（同 App dark_adapt.dart）
  const { watch: dkWatch } = window.ZiweiDarkFlip || require('./dark_flip.js');

  function showSheet(html) {
    if (aiUi) aiUi.cancel();
    $('sheetBody').scrollTop = 0;
    $('sheetContent').innerHTML = ptext(html);
    $('sheet').classList.add('open');
  }
  /** 命盤紀錄的閏月規則（同 App lib/leap_rule.dart）：規則、閏月生、與目前設定不同、改了命盤會不會變 */
  function leapStatusOf(i, current) {
    const rule = i.leap || current;
    let chart = null;
    let other = null;
    try { chart = chartOfInput({ ...i, leap: rule }); } catch (e) { chart = null; }
    const leapBorn = !!(chart && chart.lunar.isLeap);
    const differs = rule !== current;
    let changes = false;
    if (leapBorn && differs) {
      try { other = chartOfInput({ ...i, leap: current }); } catch (e) { other = null; }
      changes = !!other && (other.mingIndex !== chart.mingIndex || other.shenIndex !== chart.shenIndex ||
        other.bureau !== chart.bureau || other.month !== chart.month);
    }
    const label = leapBorn ? '閏月生・閏月規則 ' + rule + (changes ? '（改用目前設定命盤會不同）' : '') : '閏月規則 ' + rule;
    return { rule, leapBorn, differs, changes, label };
  }

  function openHistory(confirmLeap) {
    const allHist = history();
    const hc = state.histCat || '';
    const curLeap = readSchoolStore().leap;
    const leapOf = allHist.map((i) => leapStatusOf(i, curLeap));
    const leapDiff = leapOf.filter((s) => s.differs).length;
    const leapChg = allHist.filter((i, k) => leapOf[k].changes);
    const cats = uniq(allHist.filter((i) => i.saved).map((i) => i.category || '未分類'));
    // 共盤：已儲存命盤依盤型分組（盤型 key → 紀錄），及每筆所屬組
    const CTm = CTY();
    const shared = CTm ? CTm.sharedTypeGroups(allHist.filter((i) => i.saved), recordType) : new Map();
    const groupOf = new Map();
    shared.forEach((v, k) => v.forEach((i) => groupOf.set(i, k)));
    if (state.histType && !shared.has(state.histType)) state.histType = '';
    const list = allHist.filter((i) => (!hc || (hc === '*saved' ? i.saved : i.saved && (i.category || '未分類') === hc)) &&
      (!state.histType || groupOf.get(i) === state.histType) && (!state.histShared || groupOf.has(i)));
    if (state.histShared && !state.histType) {
      const order = new Map();
      list.forEach((i) => { if (!order.has(groupOf.get(i))) order.set(groupOf.get(i), order.size); });
      const pos = new Map(list.map((i, k) => [i, k]));
      list.sort((a, b) => order.get(groupOf.get(a)) - order.get(groupOf.get(b)) || pos.get(a) - pos.get(b));
    }
    let html = '<h2>命盤紀錄</h2><button data-act="libraryBackupStatus">備份狀態</button><button data-act="libraryBatch">批次分類／標籤與匯出</button><p class="meta">按「排盤」時自動存在本機（未儲存的最多 100 筆）；按摘要列的「☆ 儲存」可取名、分類，已儲存的不會被擠掉。點一筆即重新排盤。</p>';
    if (cats.length) {
      const c = (v, label) => '<button type="button" class="chip' + (hc === v ? ' on' : '') + '" data-act="hcat" data-v="' + escHtml(v) + '">' + escHtml(label) + '</button>';
      html += '<div class="synform">' + c('', '全部') + c('*saved', '★ 已儲存') + cats.map((x) => c(x, x)).join('') + '</div>';
    }
    if (shared.size || state.histType) {
      html += '<div class="synform"><button type="button" class="chip' + (state.histShared ? ' on' : '') + '" data-act="hshared" title="命盤庫裡排出同一張盤（年干支、性別、月、時、紫微位置全同）的人">👥 只看共盤（' + shared.size + ' 組）</button>' +
        (state.histType ? '<button type="button" class="chip on" data-act="htypeClear">盤型：' + escHtml(CTm.label(recordType(shared.get(state.histType)[0]))) + ' ✕</button>' : '') + '</div>';
    }
    if (leapDiff) {
      html += confirmLeap
        ? '<div class="pnote edit"><b>閏月規則統一為「' + escHtml(curLeap) + '」</b><span>共 ' + leapDiff + ' 筆與目前設定不同。' +
          (leapChg.length ? '其中 ' + leapChg.length + ' 筆是閏月生，改了之後命宮、身宮或五行局會變：' + escHtml(leapChg.map((i) => i.name || i.date).join('、')) + '。'
            : '這些都不是閏月生，改了命盤不會變。') + '其他門派設定不動。</span>' +
          '<div class="row"><button type="button" class="go" data-act="leapDo">全部改</button><button type="button" data-act="leapCancel">取消</button></div></div>'
        : '<button type="button" class="tool" data-act="leapAsk"><b>閏月規則統一為「' + escHtml(curLeap) + '」</b><small>' + leapDiff + ' 筆不同' +
          (leapChg.length ? '，' + leapChg.length + ' 筆閏月生命盤會變' : '') + '</small></button>';
    }
    if (!list.length) html += '<p class="mean">還沒有紀錄。</p>';
    html += list.map((i, k) => {
      const ls = leapOf[allHist.indexOf(i)];
      return '<button class="cand" data-h="' + k + '">' +
        (i.saved ? '★ <b>' + escHtml(i.name || '未命名') + '</b>　<small>' + escHtml(i.category || '未分類') + '</small>' +
          (groupOf.has(i) ? ' <span class="shared-tag" data-act="htype" data-v="' + escHtml(groupOf.get(i)) + '" title="點選只看這個盤型">共盤 ' + shared.get(groupOf.get(i)).length + '</span>' : '') + '<br>' : '') +
        '<b>' + escHtml(i.date + ' ' + (i.hourUnknown ? '時辰不詳' : i.time) + ' ' + i.gender) + '</b>' +
        (i.place ? '　' + escHtml(i.place) : '') + (i.year ? '　流年 ' + escHtml(i.year) : '') +
        (T && T.tagsOf(i).length ? '<br>🏷 ' + escHtml(T.tagsOf(i).join('、')) : '') +
        (ls ? '<br><small class="leaprule' + (ls.changes ? ' warn' : '') + '">' + escHtml(ls.label) + (ls.differs ? '　≠ 目前「' + escHtml(curLeap) + '」' : '') + '</small>' : '') +
        '</button>';
    }).join('');
    if (list.length) html += '<button class="cand" data-clear="1">清除未儲存的紀錄</button>';
    showSheet(html);
    state.sheetAct = (d) => {
      if (d.act === 'hcat') { state.histCat = d.v; openHistory(); }
      else if (d.act === 'hshared') { state.histShared = !state.histShared; openHistory(); }
      else if (d.act === 'htype') { state.histType = state.histType === d.v ? '' : d.v; openHistory(); }
      else if (d.act === 'htypeClear') { state.histType = ''; openHistory(); }
      else if (d.act === 'libraryBackupStatus') personal().backup();
      else if (d.act === 'libraryBatch') personal().batch();
      else if (d.act === 'leapAsk') openHistory(true);
      else if (d.act === 'leapCancel') openHistory();
      else if (d.act === 'leapDo') {
        store('ziwei.history', JSON.stringify(history().map((i) => (leapStatusOf(i, curLeap).differs ? { ...i, leap: curLeap } : i))));
        $('hint').textContent = '已將 ' + leapDiff + ' 筆命盤的閏月規則改為「' + curLeap + '」';
        openHistory();
      }
    };
    $('sheetContent').querySelectorAll('[data-h]').forEach((b) => { b.onclick = (e) => {
      if (e && e.target && e.target.closest && e.target.closest('[data-act]')) return; // 點到「共盤 N」標籤
      const rec = list[+b.dataset.h];
      closeSheet();
      applyInput(rec);
      if (rec.hourUnknown) { openUnknownHour(); $('hint').textContent = '已載入命盤' + (rec.name ? '「' + rec.name + '」' : '') + '（時辰不詳，盤面時間為暫填）'; }
    }; });
    const c = $('sheetContent').querySelector('[data-clear]');
    if (c) c.onclick = () => { store('ziwei.history', JSON.stringify(history().filter((i) => i.saved))); openHistory(); };
  }

  // ---------------------------------------------------------- 0.21.0：四化追蹤鏈、反查尋盤、標籤統計
  const T = window.ZiweiTools;
  const escHtml = window.ZiweiEscape.html;
  const opt = (v, t, sel) => '<option value="' + escHtml(v) + '"' + (sel ? ' selected' : '') + '>' + escHtml(t) + '</option>';

  /** 四化追蹤鏈：起點宮 × 祿權科忌，含白話因果、化解錦囊、祿隨忌走 */
  function openTrace(start, hua) {
    const { chart } = state;
    if (!chart || !T) return;
    start = start == null || isNaN(start) ? chart.mingIndex : start;
    hua = T.HUAS.includes(hua) ? hua : '忌';
    const r = T.trace(chart, start, hua);
    const P = chart.palaces;
    let html = '<h2>🔁 四化追蹤鏈（' + r.mode + '）</h2><p class="meta">大耕進階班：由一宮的宮干飛出化祿／權／科／忌，' +
      '落點宮再以它的宮干飛出同一化，一路追到同宮自化、繞回走過的宮位或第 8 步為止。</p>' +
      '<div class="synform"><select id="trStart">' + P.map((p) => opt(p.index, '起點 ' + pn(p.name) + '（' + p.gan + p.zhi + '）', p.index === start)).join('') +
      '</select><select id="trHua">' + T.HUAS.map((h) => opt(h, h + '轉' + h, h === hua)).join('') + '</select></div>' +
      '<div class="synform">' + Object.keys(T.TRACE_TOPICS).map((k) => '<button type="button" id="trTopic_' + k + '">' + T.TRACE_TOPICS[k][0] + '</button>').join('') + '</div>' +
      '<p class="mean">' + escHtml(r.storySummary) + '</p>';
    html += r.steps.map((s) => '<div class="trstep' + (s.isSelf ? ' self' : '') + '"><b>第 ' + s.stepIndex + ' 步</b>　' +
      s.sourceName + '（' + s.sourceGanZhi + '）' + s.star + '化' + s.hua + ' → ' + s.targetName + '（' + s.targetGanZhi + '）' +
      (s.isSelf ? '　<i>同宮自化</i>' : (s.hua === '忌' ? '　沖' + s.clashName : '')) + '</div>').join('');
    html += '<h3>白話因果</h3><p class="mean" style="white-space:pre-line">' + escHtml(T.narrative(r)) + '</p>';
    if (r.hasClashWarning) {
      html += '<h3>化解錦囊（受沖：' + r.finalClashPalaceName + '）</h3>' +
        T.remedyTips(r.finalClashPalaceName).map((t) => '<p class="mean">' + escHtml(t) + '</p>').join('');
    }
    html += '<h3>祿隨忌走（' + pn(P[start].name) + '）</h3><p class="mean">' + escHtml(T.compareLuJi(chart, start)) + '</p>';
    showSheet(html);
    const again = () => openTrace(Number($('trStart').value), $('trHua').value);
    $('trStart').onchange = again;
    $('trHua').onchange = again;
    Object.keys(T.TRACE_TOPICS).forEach((k) => {
      $('trTopic_' + k).onclick = () => { const t = T.traceTopic(chart, k); openTrace(t.initialPalace, t.hua); };
    });
  }

  /** 反查尋盤：條件全部成立才算命中；分段掃描，畫面不會卡住 */
  function searchFields(type) {
    const stars = (any) => '<select id="srchStar">' + (any ? opt('', '任一星') : '') + T.SEARCH_STARS.map((s) => opt(s, s)).join('') + '</select>';
    const palaces = (any) => '<select id="srchPalace">' + (any ? opt('', '不限宮位') : '') + Z.PALACE_NAMES.map((n) => opt(n, pn(n))).join('') + '</select>';
    switch (type) {
      case 'starPalace': return stars(false) + palaces(false);
      case 'starZhi': return stars(false) + '<select id="srchZhi">' + Z.ZHI.split('').map((z, i) => opt(i, z + '宮')).join('') + '</select>';
      case 'hua': return stars(true) + '<select id="srchHua">' + T.HUAS.map((h) => opt(h, '化' + h)).join('') + '</select>' + palaces(true);
      case 'pattern': return '<select id="srchPat">' + ((effectivePatterns() && effectivePatterns().patterns) || []).map((p) => opt(p.id, p.name + '（' + p.kind + '）')).join('') + '</select>' + palaces(true);
      case 'bureau': return '<select id="srchBureau">' + T.BUREAUS.map((b) => opt(b, b)).join('') + '</select>';
      default: return palaces(false);   // shen、empty
    }
  }
  function readCriterion(type) {
    const v = (id) => ($(id) && $(id).value !== '' ? $(id).value : null);
    switch (type) {
      case 'starPalace': return v('srchStar') && v('srchPalace') ? { type, star: v('srchStar'), palace: v('srchPalace') } : null;
      case 'starZhi': return v('srchStar') && v('srchZhi') != null ? { type, star: v('srchStar'), zhi: Number(v('srchZhi')) } : null;
      case 'hua': return v('srchHua') ? { type, star: v('srchStar'), hua: v('srchHua'), palace: v('srchPalace') } : null;
      case 'pattern': return v('srchPat') ? { type, patternId: v('srchPat'), palace: v('srchPalace') } : null;
      case 'bureau': return v('srchBureau') ? { type, value: v('srchBureau') } : null;
      default: return v('srchPalace') ? { type, palace: v('srchPalace') } : null;
    }
  }
  function openSearch() {
    if (!T) return;
    const s = state.search || (state.search = { criteria: [], type: 'starPalace', from: 1920, to: 2040, gender: $('gender').value });
    const names = {};
    ((effectivePatterns() && effectivePatterns().patterns) || []).forEach((p) => { names[p.id] = p.name; });
    let html = '<h2>🔍 反查尋盤</h2><p class="meta">指定星曜落宮、生年四化、格局等條件（全部同時成立），反向找出符合的出生日期與時辰。' +
      '門派（庚干、閏月）沿用目前設定；時刻取時辰中間，子時以 00:30 計。最多列 500 筆。</p>';
    html += s.criteria.length
      ? s.criteria.map((c, i) => '<div class="trstep">' + (i + 1) + '. ' + escHtml(T.criterionLabel(c, names)) +
          ' <button type="button" class="mini" id="srchDel' + i + '">移除</button></div>').join('')
      : '<p class="mean">還沒有條件，先在下面加入。</p>';
    html += '<div class="synform"><select id="srchType">' + Object.keys(T.SEARCH_TYPES).map((k) => opt(k, T.SEARCH_TYPES[k], k === s.type)).join('') +
      '</select><span id="srchFields" class="synform">' + searchFields(s.type) + '</span><button type="button" id="srchAdd">加入條件</button></div>';
    html += '<div class="synform"><input id="srchFrom" type="number" min="1600" max="2600" value="' + s.from + '">' +
      '<input id="srchTo" type="number" min="1600" max="2600" value="' + s.to + '">' +
      '<select id="srchGender">' + opt('男', '男', s.gender === '男') + opt('女', '女', s.gender === '女') + '</select>' +
      '<button type="button" class="go" id="srchGo">開始搜尋</button></div><p class="meta" id="srchStatus"></p><div id="srchOut"></div>';
    showSheet(html);
    $('srchType').onchange = () => { s.type = $('srchType').value; $('srchFields').innerHTML = searchFields(s.type); };
    $('srchAdd').onclick = () => {
      const c = readCriterion(s.type);
      if (!c) return;
      Object.keys(c).forEach((k) => { if (c[k] == null) delete c[k]; });
      s.criteria.push(c);
      openSearch();
    };
    s.criteria.forEach((_, i) => { $('srchDel' + i).onclick = () => { s.criteria.splice(i, 1); openSearch(); }; });
    $('srchGo').onclick = () => runSearchJob(s, names);
  }
  function runSearchJob(s, names) {
    s.from = Number($('srchFrom').value) || 1920;
    s.to = Number($('srchTo').value) || 2040;
    s.gender = $('srchGender').value || '男';
    if (!s.criteria.length) { $('srchStatus').textContent = '請先加入至少一個條件'; return; }
    if (s.from < 1600 || s.to > 2600 || s.from > s.to) { $('srchStatus').textContent = '年份範圍需在 1600–2600 之間，且起年不大於迄年'; return; }
    const job = T.makeSearch({ criteria: s.criteria, fromYear: s.from, toYear: s.to, gender: s.gender, limit: 500,
                               school: schoolOpts(1), patterns: effectivePatterns() });
    state.searchJob = job;
    $('srchOut').innerHTML = '';
    const tick = () => {
      if (state.searchJob !== job) return;   // 已關閉或重新搜尋
      const done = job.step(150);
      const r = job.result();
      if (!done) {
        $('srchStatus').textContent = '搜尋中… ' + r.year + ' 年，已找到 ' + r.hits.length + ' 筆';
        setTimeout(tick, 0);
        return;
      }
      state.searchJob = null;
      $('srchStatus').textContent = '完成：' + s.criteria.map((c) => T.criterionLabel(c, names)).join('＋') + '，共 ' + r.hits.length + ' 筆' +
        (r.truncated ? '（已達上限 500，可加條件或縮小年份）' : '') + '，掃描 ' + r.scannedDays + ' 天';
      $('srchOut').innerHTML = r.hits.map((h, k) => '<button class="cand" type="button" id="srchHit' + k + '"><b>' + h.dateText + '　' + h.hourText + '</b>　' +
        s.gender + '　農曆 ' + h.lunar.year + '年' + (h.lunar.isLeap ? '閏' : '') + h.lunar.month + '月' + h.lunar.day + '日</button>').join('');
      r.hits.forEach((h, k) => {
        $('srchHit' + k).onclick = () => {
          $('date').value = h.dateText;
          $('time').value = pad(h.hour) + ':' + pad(h.minute);
          $('gender').value = s.gender;
          $('place').value = NO_FIX;
          state.twin = 1;
          closeSheet();
          submit({ preventDefault() {} });
          $('hint').textContent = '反查結果：' + h.dateText + ' ' + h.hourText;
        };
      });
    };
    tick();
  }

  /** 紀錄裡的一筆 → 命盤（含出生地校正與門派） */
  function chartOfInput(i) {
    const [y, m, d] = i.date.split('-').map(Number);
    const [h, mi] = (i.time || '12:00').split(':').map(Number);
    const bt = birthTime({ y, m, d, h, mi }, i.place || NO_FIX, i.dstOverride);
    return Z.chartFromSolar(bt.birth, i.gender, { ...Z.schoolFrom(i), twinOrder: (i.twin || 1) });
  }

  /** 命盤標籤與同類盤統計 */
  // ---------------------------------------------------------- 擇日
  function openZeri() {
    const R = window.Zeri;
    const { chart } = state;
    if (!chart || !R) return;
    const sel = state.zeri || (state.zeri = { event: 'contract', span: 30, skipJi: false, advanced: true });
    if (sel.advanced === undefined) sel.advanced = true;
    const now = new Date();
    const days = R.range(chart, sel.event, now.getFullYear(), now.getMonth() + 1, now.getDate(), sel.span, { advanced: sel.advanced });
    const ev = R.EVENT_BY_KEY[sel.event];
    const alm = readyAlmanac(() => !!$('zeriEvent'), openZeri);
    const almCache = new Map();
    const almOf = (d) => {
      if (!alm) return null;
      if (!almCache.has(d.dateText)) almCache.set(d.dateText, alm.day(d.y, d.m, d.d));
      return almCache.get(d.dateText);
    };
    const all = sel.skipJi && alm ? days.filter((d) => alm.fit(almOf(d), sel.event) !== '忌') : days;
    const opt = (v, label, on) => '<option value="' + v + '"' + (on ? ' selected' : '') + '>' + label + '</option>';
    const card = (d, k) => {
      const a = almOf(d);
      const fit = a ? alm.fit(a, sel.event) : '';
      return '<div class="zeri ' + (d.score < 0 ? 'bad' : '') + '"><div class="zh"><b>' + d.dateText + '</b>　<span class="g g' +
        d.grade + '">' + d.grade + ' ' + (d.score > 0 ? '+' : '') + d.score + '</span>' +
        (fit ? '　<span class="alm-fit ' + (fit === '宜' ? 'alm-yi' : 'alm-ji') + '">黃曆' + fit + '</span>' : '') + '</div>' +
        '<div class="meta">農曆' + (d.lunar.isLeap ? '閏' : '') + d.lunar.month + '月' + d.lunar.day + '日 ' + d.period.gz + '日' +
        (d.bestHours.length ? '　宜 ' + d.bestHours.map((h) => h.hourText).join('、') : '') +
        (a ? '<br>黃曆 ' + escHtml(a.zhiXing + '日 ' + a.tianShen + (a.huangDao ? '黃道' : '黑道') + ' ' + a.chong + ' ' + a.sha) : '') + '</div>' +
        (a ? '<div class="r alm-yi">農民曆宜：' + escHtml(a.yi.join('、')) + '</div><div class="r alm-ji">農民曆忌：' + escHtml(a.ji.join('、')) + '</div>' : '') +
        (d.reasons.length ? d.reasons.map((r) => '<div class="r">・' + escHtml(r) + '</div>').join('') : '<div class="r">流日四化沒有進入相關宮位（平日）。</div>') +
        d.bestHours.map((h) => '<div class="r"><b>' + h.hourText + ' +' + h.score + '</b>：' + h.reasons.map(escHtml).join('；') + '</div>').join('') +
        '<button type="button" class="mini" id="zeriGo' + k + '">看這天的流日盤</button></div>';
    };
    const best = R.best(all, 10), worst = R.worst(all, 5);
    const almHelp = alm ? '<p class="meta">黃曆：每一天旁邊列出農民曆的值日（建除）、黃道黑道、沖煞與宜忌；' +
      '「黃曆宜／忌」表示農民曆當天宜或忌「' + escHtml(ev.label) + '」相關的項目（' + escHtml(alm.TERMS[sel.event].join('、')) + '）。</p>' +
      '<label class="row"><input type="checkbox" id="zeriSkipJi"' + (sel.skipJi ? ' checked' : '') + '> 避開黃曆忌的日子</label>' : '';
    const html = '<h2>📅 擇日</h2>' +
      '<div class="synform"><select id="zeriEvent">' + R.EVENTS.map((e) => opt(e.key, e.label, e.key === sel.event)).join('') + '</select>' +
      '<select id="zeriSpan">' + [30, 60, 90].map((n) => opt(n, n + ' 天', n === sel.span)).join('') + '</select></div>' +
      '<p class="meta">' + ev.note + '相關宮位：' + ev.palaces.join('、') + '（' + ev.palaces[0] + '為主宮，分數加倍）。</p>' +
      '<p class="meta">評分：流日（流時）化祿入 +3、化權／化科入 +2、化忌入 −4、化忌沖 −3、日祿 +1、羊陀 −1。子時依門派設定：晚子時算隔日者，' +
      '前一晚 23 點起即屬當日子時。僅供參考，重大決定請配合本命、大限、流年整體判斷。</p>' +
      '<label class="row"><input type="checkbox" id="zeriAdv"' + (sel.advanced ? ' checked' : '') + '> 納入生肖／日柱避沖與大限流年連動</label>' + almHelp +
      '<h3>最適合的日子（' + (now.getMonth() + 1) + '/' + now.getDate() + ' 起 ' + sel.span + ' 天）</h3>' +
      best.map((d, k) => card(d, k)).join('') +
      (worst.length ? '<h3 class="bad">盡量避開</h3>' + worst.map((d, k) => card(d, 100 + k)).join('') : '');
    showSheet(html);
    $('zeriEvent').addEventListener('change', () => { sel.event = $('zeriEvent').value; openZeri(); });
    $('zeriSpan').addEventListener('change', () => { sel.span = +$('zeriSpan').value; openZeri(); });
    $('zeriAdv').addEventListener('change', () => { sel.advanced = !!$('zeriAdv').checked; openZeri(); });
    if ($('zeriSkipJi')) $('zeriSkipJi').addEventListener('change', () => { sel.skipJi = !!$('zeriSkipJi').checked; openZeri(); });
    const go = (d) => () => {
      // 流月流日面板以流年（農曆年）為準：先切到該農曆年，再開流日、流時
      $('year').value = String(d.lunar.year);
      submit();
      openFlow({ month: d.lunar.month, leap: d.lunar.isLeap, day: d.lunar.day, hour: d.bestHours.length ? d.bestHours[0].hourZhi : 0 });
    };
    best.forEach((d, k) => { $('zeriGo' + k).onclick = go(d); });
    worst.forEach((d, k) => { $('zeriGo' + (100 + k)).onclick = go(d); });
  }

  function openStats() {
    if (!T || !state.chart) return;
    const sel = state.statSel || (state.statSel = { tags: [], dim: '命宮主星' });
    const list = history();
    const cur = list.find((i) => histKey(i) === histKey(currentInput()));
    const curTags = T.tagsOf(cur);
    const sugg = T.suggestTags(state.chart).filter((t) => !curTags.includes(t));
    const counts = new Map();
    list.forEach((i) => T.tagsOf(i).forEach((t) => counts.set(t, (counts.get(t) || 0) + 1)));
    sel.tags = sel.tags.filter((t) => counts.has(t));
    const allTags = [...counts.keys()];
    const picked = list.filter((i) => sel.tags.every((t) => T.tagsOf(i).includes(t)));
    const charts = [];
    picked.forEach((i) => { try { charts.push(chartOfInput(i)); } catch (e) { /* 舊資料格式不符時略過 */ } });
    const rows = T.distribution(charts, sel.dim);

    let html = '<h2>🏷 命盤標籤與統計</h2><p class="meta">標籤存在本機紀錄（按「排盤」時自動存，最多 100 筆）。' +
      '可依標籤篩選，統計同類盤中某星、某化落在哪一宮的案例數。</p>';
    html += '<h3>目前命盤的標籤</h3><div class="synform"><input id="tagInput" placeholder="以逗號、頓號或空白分隔，例如：客戶 同事" value="' +
      escHtml(curTags.join('、')) + '"><button type="button" id="tagSave">儲存</button></div>';
    if (sugg.length) html += '<div class="synform">' + sugg.map((t, k) => '<button type="button" class="chip" id="tagSug' + k + '">＋' + escHtml(t) + '</button>').join('') + '</div>';
    html += '<h3>依標籤篩選</h3>' + (allTags.length
      ? '<div class="synform">' + allTags.map((t, k) => '<button type="button" class="chip' + (sel.tags.includes(t) ? ' on' : '') + '" id="tagF' + k + '">' +
          escHtml(t) + ' ' + counts.get(t) + '</button>').join('') + '</div>'
      : '<p class="mean">紀錄裡還沒有標籤。</p>');
    html += '<h3>統計</h3><div class="synform"><select id="statDim">' + Object.keys(T.STAT_DIMENSIONS).map((d) => opt(d, d, d === sel.dim)).join('') +
      '</select></div><p class="meta">' + (sel.tags.length ? '標籤「' + escHtml(sel.tags.join('＋')) + '」' : '全部紀錄') + '共 ' + charts.length + ' 張盤</p>';
    html += rows.map((r) => '<div class="statrow"><span>' + escHtml(r.value) + '</span><span class="bar"><i style="width:' + Math.round(r.ratio * 100) + '%"></i></span>' +
      '<span>' + r.count + '／' + r.total + '</span></div>').join('');
    html += '<h3>符合的命盤（' + picked.length + '）</h3>' + picked.map((i, k) => '<button class="cand" type="button" id="statRec' + k + '"><b>' +
      escHtml(i.date + ' ' + i.time + ' ' + i.gender) + '</b>' + (i.place ? '　' + escHtml(i.place) : '') +
      (T.tagsOf(i).length ? '<br>🏷 ' + escHtml(T.tagsOf(i).join('、')) : '') + '</button>').join('');
    showSheet(html);

    const saveTags = (tags) => {
      const inp = currentInput();
      if (!cur) remember(inp);
      const all = history().map((i) => (histKey(i) === histKey(inp) ? { ...i, tags: T.normalizeTags(tags) } : i));
      store('ziwei.history', JSON.stringify(all));
      openStats();
    };
    $('tagSave').onclick = () => saveTags(String($('tagInput').value).split(/[,，、;；\s]+/));
    sugg.forEach((t, k) => { $('tagSug' + k).onclick = () => saveTags(curTags.concat([t])); });
    allTags.forEach((t, k) => {
      $('tagF' + k).onclick = () => {
        sel.tags = sel.tags.includes(t) ? sel.tags.filter((x) => x !== t) : sel.tags.concat([t]);
        openStats();
      };
    });
    $('statDim').onchange = () => { sel.dim = $('statDim').value; openStats(); };
    picked.forEach((i, k) => { $('statRec' + k).onclick = () => { closeSheet(); applyInput(i); }; });
  }

  // ---------------------------------------------------------- 轉宮查詢
  function openRelativePalace(initialBase) {
    if (!state.chart) return;
    const chart = state.chart;
    let base = initialBase || '父母';
    let target = '疾厄';

    function render() {
      const result = Z.relativePalace(chart, base, target);
      const mains = result.stars.filter((s) => MAIN.has(s));
      const aux = result.stars.filter((s) => !MAIN.has(s));

      const baseOpts = Z.PALACE_NAMES.map((p) =>
        '<option value="' + p + '"' + (p === base ? ' selected' : '') + '>基準：' + pn(p) + '</option>'
      ).join('');
      const targetOpts = Z.PALACE_NAMES.map((p) =>
        '<option value="' + p + '"' + (p === target ? ' selected' : '') + '>相對：' + pn(p) + '</option>'
      ).join('');

      const html = '<h2>🔄 轉宮查詢</h2>' +
        '<p class="meta">把基準宮當作命宮，反查其相對宮位（例如看母親健康查「父母之疾厄」、看配偶事業查「夫妻之官祿」）。</p>' +
        '<div style="display:flex;gap:8px;margin-bottom:12px;">' +
        '  <select id="relBase" style="flex:1;padding:8px;border-radius:6px;border:1px solid var(--line);font-size:calc(13px * var(--fs, 1));">' + baseOpts + '</select>' +
        '  <select id="relTarget" style="flex:1;padding:8px;border-radius:6px;border:1px solid var(--line);font-size:calc(13px * var(--fs, 1));">' + targetOpts + '</select>' +
        '</div>' +
        '<div style="background:var(--card-bg, #f5f5f5);border:1px solid var(--line);border-radius:8px;padding:12px;margin-bottom:14px;">' +
        '  <div style="font-size:calc(14px * var(--fs, 1));font-weight:700;color:var(--text);margin-bottom:6px;">' +
        '    【' + pn(base) + '】之【' + pn(target) + '】 → 本命【' + pn(result.name) + '宮】（' + result.gan + result.zhi + '）' +
        '  </div>' +
        '  <div style="font-size:calc(12.5px * var(--fs, 1));color:#c0392b;font-weight:600;margin-bottom:4px;">' +
        '    主星：' + (mains.length ? mains.join('、') : '空宮借對宮') +
        '  </div>' +
        '  <div style="font-size:calc(11.5px * var(--fs, 1));color:var(--muted);">' +
        '    吉煞星曜：' + (aux.join('、') || '無') +
        '  </div>' +
        '</div>' +
        '<div style="display:flex;gap:8px;flex-direction:column;">' +
        '  <button type="button" id="relMarkBtn" class="go" style="width:100%;padding:10px;font-size:calc(13px * var(--fs, 1));font-weight:700;">在盤面標示位置</button>' +
        '  <button type="button" id="relClearBtn" class="cand" style="width:100%;padding:9px;font-size:calc(12px * var(--fs, 1));">清除轉宮標示</button>' +
        '</div>';

      showSheet(html);

      const bSel = $('relBase'), tSel = $('relTarget');
      if (bSel) bSel.onchange = () => { base = bSel.value; render(); };
      if (tSel) tSel.onchange = () => { target = tSel.value; render(); };

      const markBtn = $('relMarkBtn');
      if (markBtn) {
        markBtn.onclick = () => {
          state.relativeTarget = result.index;
          draw();
          closeSheet();
          $('hint').textContent = '已在盤面標示【' + pn(base) + '之' + pn(target) + '】（本命' + pn(result.name) + '）';
        };
      }
      const clearBtn = $('relClearBtn');
      if (clearBtn) {
        clearBtn.onclick = () => {
          state.relativeTarget = null;
          draw();
          closeSheet();
          $('hint').textContent = '已清除轉宮標示';
        };
      }
    }

    render();
  }

  // ---------------------------------------------------------- 運限吉煞碰撞雷達
  function openCollisionRadarModal() {
    if (!state.chart) return;
    const chart = state.chart, ov = state.ov;
    const decade = ov ? ov.decade : null;
    const annual = ov ? ov.annual : null;
    const monthly = (ov && ov.flow && ov.flow.month) ? ov.flow.month : null;
    const T = window.ZiweiTools;
    if (!T || typeof T.scanCollisionRadar !== 'function') return;

    const r = T.scanCollisionRadar(chart, decade, annual, monthly);
    const layersTxt = '本命' + (decade ? '＋' + decade.label : '') + (annual ? '＋' + annual.label : '') + (monthly ? '＋' + monthly.label : '');

    let body = '<h2>⚡ 三代吉煞重疊雷達</h2>' +
      '<p class="meta">掃描運限多層立體碰撞（' + layersTxt + '）：三忌會沖、祿星疊聚、流煞重逢、羊陀夾忌與歲前凶煞引動。</p>' +
      '<div style="display:flex;gap:8px;margin-bottom:12px;">' +
      '  <div style="flex:1;background:#fff5f5;border:1px solid rgba(179,18,27,0.3);border-radius:8px;padding:8px 12px;color:#b3121b;font-weight:700;font-size:calc(13px * var(--fs, 1));">高危變故警訊：' + r.dangerCount + ' 項</div>' +
      '  <div style="flex:1;background:#f4faf6;border:1px solid rgba(16,124,65,0.3);border-radius:8px;padding:8px 12px;color:#107c41;font-weight:700;font-size:calc(13px * var(--fs, 1));">吉會機遇疊聚：' + r.auspiciousCount + ' 項</div>' +
      '</div>';

    if (!r.items.length) {
      body += '<div style="text-align:center;padding:32px 0;color:var(--muted);">目前層級無多重忌沖或重煞碰撞，運局相對平穩。</div>';
    } else {
      body += '<div style="display:flex;flex-direction:column;gap:8px;max-height:60vh;overflow-y:auto;">';
      for (const item of r.items) {
        const bg = item.isDanger ? '#fff5f5' : '#f4faf6';
        const color = item.isDanger ? '#b3121b' : '#107c41';
        const pNames = item.palaceNames.map((n) => '【' + pn(n) + '】').join(' ↔ ');
        body += '<div style="background:' + bg + ';border:1px solid ' + color + '33;border-radius:8px;padding:10px 12px;cursor:pointer;" data-radar-target="' + item.palaces[0] + '">' +
          '  <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:4px;">' +
          '    <span style="font-weight:700;color:' + color + ';font-size:calc(13.5px * var(--fs, 1));">' + (item.isDanger ? '⚠️ ' : '🌟 ') + item.kind + ' ' + pNames + '</span>' +
          '    <span style="font-size:calc(11px * var(--fs, 1));color:var(--muted);">' + item.layers.join('・') + '</span>' +
          '  </div>' +
          '  <div style="font-size:calc(12.5px * var(--fs, 1));line-height:1.5;margin-bottom:4px;color:var(--text);">' + escHtml(item.summary) + '</div>' +
          '  <div style="font-size:calc(11px * var(--fs, 1));color:var(--muted);">引動星曜：' + item.stars.join('、') + '（點擊在盤面標示）</div>' +
          '</div>';
      }
      body += '</div>';
    }

    showModal(body);

    const m = $('modal');
    if (m) {
      m.onclick = (e) => {
        const row = e.target && e.target.closest ? e.target.closest('[data-radar-target]') : null;
        if (row) {
          state.relativeTarget = Number(row.dataset.radarTarget);
          draw();
          closeModal();
          $('hint').textContent = '已在盤面標示碰撞宮位【' + pn(chart.palaces[state.relativeTarget].name) + '】';
        }
      };
    }
  }

  // ---------------------------------------------------------- 六親借宮立極（太極翻轉）
  function openTaijiModal(initialBase) {
    if (!state.chart) return;
    const chart = state.chart;
    const T = window.ZiweiTools;
    if (!T || typeof T.rotateTaiji !== 'function') return;

    let base = initialBase != null ? initialBase : ((chart.mingIndex - 1 + 12) % 12);

    function renderTaiji() {
      const t = T.rotateTaiji(chart, base);
      const opts = [];
      for (let i = 0; i < 12; i++) {
        const roleDef = T.rotateTaiji(chart, i);
        opts.push('<option value="' + i + '"' + (i === base ? ' selected' : '') + '>【' + pn(chart.palaces[i].name) + '】立極（' + chart.palaces[i].gan + chart.palaces[i].zhi + '）- ' + roleDef.roleLabel + '</option>');
      }

      let body = '<h2>🔄 六親借宮立極（太極翻轉）</h2>' +
        '<p class="meta">以任一宮為太極命宮重排全盤十二宮，深入觀照六親之一生格局與吉凶造化。</p>' +
        '<div style="margin-bottom:10px;">' +
        '  <select id="taijiBaseSel" style="width:100%;padding:8px 10px;border-radius:6px;border:1px solid var(--line);font-size:calc(13px * var(--fs, 1));font-weight:600;">' + opts.join('') + '</select>' +
        '</div>' +
        '<div style="background:var(--card-bg, #f5f5f5);border:1px solid var(--line);border-radius:8px;padding:10px 12px;margin-bottom:12px;">' +
        '  <div style="font-weight:700;color:#14508c;font-size:calc(13.5px * var(--fs, 1));margin-bottom:3px;">立極視角：' + t.roleLabel + '</div>' +
        '  <div style="font-size:calc(12px * var(--fs, 1));color:var(--muted);line-height:1.4;">' + escHtml(t.roleDescription) + '</div>' +
        '</div>' +
        '<div style="display:flex;gap:8px;margin-bottom:12px;">' +
        '  <button type="button" id="taijiMarkBtn" class="go" style="flex:1;padding:8px;font-size:calc(12.5px * var(--fs, 1));font-weight:700;">在盤面標示此立極命宮</button>' +
        '  <button type="button" id="taijiClearBtn" class="cand" style="padding:8px 12px;font-size:calc(12px * var(--fs, 1));">清除標示</button>' +
        '</div>' +
        '<h3 style="font-size:calc(13px * var(--fs, 1));margin:0 0 6px;">全盤十二宮太極映射一覽：</h3>' +
        '<div style="max-height:50vh;overflow-y:auto;border:1px solid var(--line);border-radius:8px;background:var(--card-bg, #fff);">' +
        '  <table style="width:100%;border-collapse:collapse;font-size:calc(12px * var(--fs, 1));">' +
        '    <thead><tr style="background:var(--bg);border-bottom:1px solid var(--line);"><th style="padding:6px;text-align:left;">太極宮名</th><th style="padding:6px;text-align:left;">原宮位</th><th style="padding:6px;text-align:left;">坐守主星</th><th style="padding:6px;text-align:left;">立極角色意涵</th></tr></thead>' +
        '    <tbody>' +
        t.palaces.map((p) => {
          const isBase = p.index === base;
          const bg = isBase ? 'rgba(20,80,140,0.08)' : '';
          const fw = isBase ? 'font-weight:700;color:#14508c;' : '';
          return '<tr style="border-bottom:1px solid var(--line);' + (bg ? 'background:' + bg + ';' : '') + '">' +
            '<td style="padding:7px 6px;' + fw + '">【' + pn(p.taijiName) + '】' + (isBase ? ' 🎯' : '') + '</td>' +
            '<td style="padding:7px 6px;">' + pn(p.originalName) + '（' + p.gan + p.zhi + '）</td>' +
            '<td style="padding:7px 6px;color:#c0392b;">' + (p.mainStars.length ? p.mainStars.join('、') : '空宮') + '</td>' +
            '<td style="padding:7px 6px;color:var(--muted);">' + escHtml(p.relativeMeaning) + '</td>' +
            '</tr>';
        }).join('') +
        '    </tbody>' +
        '  </table>' +
        '</div>';

      showModal(body);

      const sel = $('taijiBaseSel');
      if (sel) sel.onchange = () => { base = Number(sel.value); renderTaiji(); };

      const markBtn = $('taijiMarkBtn');
      if (markBtn) {
        markBtn.onclick = () => {
          state.relativeTarget = base;
          draw();
          closeModal();
          $('hint').textContent = '已在盤面標示【' + t.roleLabel + '】立極命宮（本命' + pn(chart.palaces[base].name) + '）';
        };
      }
      const clearBtn = $('taijiClearBtn');
      if (clearBtn) {
        clearBtn.onclick = () => {
          state.relativeTarget = null;
          draw();
          closeModal();
          $('hint').textContent = '已清除借宮立極標示';
        };
      }
    }

    renderTaiji();
  }

  // ---------------------------------------------------------- 中州派星系與格局深化彈窗
  function openStarSystemModal(initialPalace) {
    if (!state.chart) return;
    const chart = state.chart;
    const SS = window.StarSystem;
    if (!SS || typeof SS.identifyStarSystem !== 'function') return;

    let palaceIdx = initialPalace != null ? initialPalace : chart.mingIndex;

    function renderStarSystem() {
      const sys = SS.identifyStarSystem(chart, palaceIdx);
      const ev = SS.evaluateSanfangWeights(chart, palaceIdx);
      const patterns = SS.scanZhongzhouPatterns(chart);

      const opts = [];
      for (let i = 0; i < 12; i++) {
        const pSys = SS.identifyStarSystem(chart, i);
        opts.push('<option value="' + i + '"' + (i === palaceIdx ? ' selected' : '') + '>【' +
          pn(chart.palaces[i].name) + '】（' + chart.palaces[i].gan + chart.palaces[i].zhi + '）- ' +
          escHtml(pSys.systemName) + '</option>');
      }

      // 等級顏色
      let levelColor = '#14508c';
      let levelBg = '#e8f0fe';
      if (ev.level === '強吉格') { levelColor = '#137333'; levelBg = '#e6f4ea'; }
      else if (ev.level === '吉大於凶') { levelColor = '#1a73e8'; levelBg = '#e8f0fe'; }
      else if (ev.level === '吉凶均勢') { levelColor = '#5f6368'; levelBg = '#f1f3f4'; }
      else if (ev.level === '破耗偏重') { levelColor = '#d93025'; levelBg = '#fce8e6'; }
      else if (ev.level === '嚴破格') { levelColor = '#a50e0e'; levelBg = '#fce8e6'; }

      let body = '<h2>🪐 中州派星系與格局深化</h2>' +
        '<p class="meta">中州派 60 星系雙星互涉原型解構、三方四正星曜力量幾何加權量化、百官朝拱度與特殊主煞互涉格局。</p>' +
        '<div style="margin-bottom:10px;">' +
        '  <select id="starSysPalaceSel" style="width:100%;padding:8px 10px;border-radius:6px;border:1px solid var(--line);font-size:calc(13px * var(--fs, 1));font-weight:600;">' + opts.join('') + '</select>' +
        '</div>' +
        '<div style="background:var(--card-bg, #f0f4f8);border:1px solid var(--line);border-radius:8px;padding:12px;margin-bottom:12px;">' +
        '  <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">' +
        '    <span style="font-weight:700;color:#14508c;font-size:calc(14px * var(--fs, 1));">星系原型：' + escHtml(sys.systemName) + '</span>' +
        '    <span style="font-size:calc(11.5px * var(--fs, 1));color:var(--muted);">本宮：' + (sys.palaceStars.join('、') || '無主星') + ' ｜ 對宮：' + (sys.oppositeStars.join('、') || '無主星') + '</span>' +
        '  </div>' +
        '  <div style="font-size:calc(12px * var(--fs, 1));line-height:1.5;margin-bottom:6px;"><b>本質特徵：</b>' + escHtml(sys.essence) + '</div>' +
        '  <div style="font-size:calc(11.5px * var(--fs, 1));line-height:1.4;color:#137333;margin-bottom:4px;"><b>✨ 見吉昇華：</b>' + escHtml(sys.auspicious) + '</div>' +
        '  <div style="font-size:calc(11.5px * var(--fs, 1));line-height:1.4;color:#c5221f;"><b>⚠️ 見煞破格：</b>' + escHtml(sys.inauspicious) + '</div>' +
        '</div>' +
        '<div style="background:var(--card-bg, #fff);border:1px solid var(--line);border-radius:8px;padding:12px;margin-bottom:12px;">' +
        '  <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">' +
        '    <span style="font-weight:700;font-size:calc(13.5px * var(--fs, 1));">三方四正星曜力量量化評估</span>' +
        '    <span style="padding:2px 8px;border-radius:12px;font-size:calc(11.5px * var(--fs, 1));font-weight:700;color:' + levelColor + ';background:' + levelBg + ';">' + ev.level + '（淨分 ' + (ev.netScore > 0 ? '+' : '') + ev.netScore.toFixed(1) + '）</span>' +
        '  </div>' +
        '  <div style="font-size:calc(12px * var(--fs, 1));display:flex;gap:16px;margin-bottom:8px;">' +
        '    <span style="color:#137333;">吉曜朝拱分：<b>+' + ev.auspiciousScore.toFixed(1) + '</b></span>' +
        '    <span style="color:#c5221f;">煞忌破耗分：<b>-' + ev.inauspiciousScore.toFixed(1) + '</b></span>' +
        '    <span>百官朝拱度：<b>' + ev.baiguanRatio.toFixed(0) + '%</b></span>' +
        '  </div>' +
        '  <div style="font-size:calc(11.5px * var(--fs, 1));line-height:1.5;">' +
        '    <div style="margin-bottom:4px;"><b>朝拱吉曜：</b>' + (ev.baiguanStars.length ? ev.baiguanStars.join('、') : '三方四正無見八大吉曜') + '</div>' +
        '    <div><b>逢遇煞忌：</b>' + (ev.inauspiciousStars.length ? ev.inauspiciousStars.join('、') : '三方四正未見主要六煞化忌') + '</div>' +
        '  </div>' +
        '</div>' +
        '<div style="background:var(--card-bg, #fff);border:1px solid var(--line);border-radius:8px;padding:12px;margin-bottom:12px;">' +
        '  <div style="font-weight:700;font-size:calc(13.5px * var(--fs, 1));margin-bottom:6px;">全盤中州派特殊互涉格局（' + patterns.length + '）</div>' +
        '  <div style="font-size:calc(11.5px * var(--fs, 1));color:var(--muted);margin-bottom:8px;">涵蓋天相生死夾（刑忌夾印 vs 財蔭夾印）、火貪鈴貪、火羊鈴陀鑄劍格、祿馬交馳格：</div>' +
        (patterns.length === 0 ? '<div style="font-size:calc(12px * var(--fs, 1));color:var(--muted);padding:8px 0;">全盤未見上述特定特殊互涉格局</div>' :
          '<div style="display:flex;flex-direction:column;gap:8px;">' +
          patterns.map((p, idx) => {
            const isCur = p.palaceIndex === palaceIdx;
            const pBadgeColor = p.kind === '吉' ? '#137333' : (p.kind === '凶' ? '#c5221f' : '#14508c');
            const pBadgeBg = p.kind === '吉' ? '#e6f4ea' : (p.kind === '凶' ? '#fce8e6' : '#e8f0fe');
            return '<div style="border:1px solid ' + (isCur ? '#14508c' : 'var(--line)') + ';border-radius:6px;padding:8px 10px;background:' + (isCur ? 'rgba(20,80,140,0.04)' : 'transparent') + ';">' +
              '<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:4px;">' +
              '  <span style="font-weight:700;font-size:calc(12.5px * var(--fs, 1));">【' + pn(chart.palaces[p.palaceIndex].name) + '】' + escHtml(p.name) + '</span>' +
              '  <span style="font-size:calc(11px * var(--fs, 1));font-weight:600;padding:1px 6px;border-radius:8px;color:' + pBadgeColor + ';background:' + pBadgeBg + ';">' + p.kind + '格</span>' +
              '</div>' +
              '<div style="font-size:calc(12px * var(--fs, 1));font-weight:600;color:var(--ink);margin-bottom:2px;">' + escHtml(p.summary) + '</div>' +
              '<div style="font-size:calc(11.5px * var(--fs, 1));color:var(--muted);line-height:1.4;margin-bottom:4px;">' + escHtml(p.detail) + '</div>' +
              '<div style="display:flex;justify-content:space-between;align-items:center;font-size:calc(11px * var(--fs, 1));">' +
              '  <span style="color:var(--muted);">涉入星曜：' + p.stars.join('、') + '</span>' +
              (isCur ? '<span style="color:#14508c;font-weight:600;">（目前檢視中）</span>' :
                '<button type="button" class="pat-jump-btn" data-p="' + p.palaceIndex + '" style="padding:2px 8px;font-size:calc(11px * var(--fs, 1));border:1px solid var(--line);border-radius:4px;background:var(--bg);cursor:pointer;">查看此宮</button>') +
              '</div>' +
            '</div>';
          }).join('') + '</div>') +
        '</div>' +
        '<div style="display:flex;gap:8px;">' +
        '  <button type="button" id="starSysSelectPalaceBtn" class="go" style="flex:1;padding:8px;font-size:calc(12.5px * var(--fs, 1));font-weight:700;">在盤面選取此宮位</button>' +
        '  <button type="button" id="starSysTaijiBtn" class="cand" style="padding:8px 12px;font-size:calc(12px * var(--fs, 1));">以此宮立極</button>' +
        '</div>';

      showModal(body);

      const sel = $('starSysPalaceSel');
      if (sel) {
        sel.onchange = () => {
          palaceIdx = Number(sel.value);
          renderStarSystem();
        };
      }

      const modalEl = $('modalBody');
      if (modalEl) {
        modalEl.querySelectorAll('.pat-jump-btn').forEach((btn) => {
          btn.onclick = () => {
            palaceIdx = Number(btn.dataset.p);
            renderStarSystem();
          };
        });
      }

      const selBtn = $('starSysSelectPalaceBtn');
      if (selBtn) {
        selBtn.onclick = () => {
          closeModal();
          select(palaceIdx);
        };
      }

      const tjBtn = $('starSysTaijiBtn');
      if (tjBtn) {
        tjBtn.onclick = () => {
          closeModal();
          openTaijiModal(palaceIdx);
        };
      }
    }

    renderStarSystem();
  }

  // ---------------------------------------------------------- 定盤助手（進階事件驗證＋十二時辰比對）
  function openRectify(initialMode) {
    if (!state.chart) return;
    const b = state.birth;
    const gender = $('gender').value;
    let mode = initialMode || 'list';
    if (!(state.rectifyDisabledIds instanceof Set)) state.rectifyDisabledIds = new Set();
    if (!(state.rectifyTraits instanceof Set)) state.rectifyTraits = new Set();
    let showAddForm = false;

    const topicsMap = {
      '感情': '夫妻', '工作': '官祿', '財務': '財帛', '不動產': '田宅',
      '健康': '疾厄', '遷移': '遷移', '父母': '父母', '子女': '子女',
      '手足': '兄弟', '人際': '交友', '心靈': '福德', '本命': '命宮'
    };
    const isRectifiableEvent = (ev) => {
      const y = Number(ev && ev.year);
      return ev && Number.isInteger(y) && y >= b.y && y <= 2600 && (ev.direction === '吉' || ev.direction === '凶') && ev.palace;
    };
    const evKeyOf = (ev, i) => String((ev && ev.id) || (ev.title + '|' + ev.year + '|' + i));
    const readAllEvents = () => {
      const ex = readAppExtra();
      return Array.isArray(ex.events) ? ex.events.slice() : [];
    };
    const saveAllEvents = (next) => {
      const ex = readAppExtra();
      ex.events = next;
      writeAppExtra(ex);
    };
    const applyTime = (h, saveToRecord) => {
      const oldSaved = saveToRecord ? savedEntry() : null;
      const oldKey = oldSaved ? histKey(oldSaved) : null;
      const oldTimeKey = oldSaved ? (oldSaved.date + '|' + oldSaved.time + '|' + oldSaved.gender) : '';
      const oldAltKey = oldSaved ? (oldSaved.date + '|' + oldSaved.gender + '|' + (oldSaved.place || '')) : '';
      $('date').value = b.y + '-' + pad(b.m) + '-' + pad(b.d);
      $('time').value = pad(h) + ':30';
      $('place').value = NO_FIX;
      if (oldSaved) {
        const newInp = currentInput();
        const newKey = histKey(newInp);
        const updated = { ...oldSaved, date: newInp.date, time: newInp.time, place: newInp.place };
        delete updated.placeName;
        delete updated.hourUnknown;
        saveList('ziwei.history', [updated, ...history().filter((i) => histKey(i) !== oldKey && histKey(i) !== newKey)]);
        const newTimeKey = newInp.date + '|' + newInp.time + '|' + newInp.gender;
        if (!oldSaved.id && oldTimeKey !== newTimeKey) {
          const allEv = readAllEvents().map((e) => (e && (e.profile === oldTimeKey || e.profile === oldAltKey) ? { ...e, profile: newTimeKey } : e));
          saveAllEvents(allEv);
        }
      }
      closeSheet();
      submit({ preventDefault() {} });
      $('hint').textContent = oldSaved
        ? ('已套用定盤時辰並更新已存命盤（' + pad(h) + ':30，存為排盤時間，已清除出生地校正）')
        : ('已根據事件與特徵定盤，改用 ' + pad(h) + ':30 排盤');
    };

    function render() {
      if (mode === 'list') {
        const list = X.rectify(b.y, b.m, b.d, gender, schoolOpts());
        const names = (a) => (a.length ? a.join('') : '空宮');
        let html = '<h2>定盤助手：十二時辰速查</h2>' +
          '<div style="display:flex;gap:6px;margin-bottom:10px;">' +
          '  <button type="button" class="pchip" id="recGoEvents" style="flex:1;text-align:center;">🎯 重大事件反推（推薦）</button>' +
          '  <button type="button" class="pchip on" style="flex:1;text-align:center;">📋 十二時辰速查</button>' +
          '</div>' +
          '<p class="meta">對照自己的個性（命宮）、父母、兄弟狀況，挑最像的一個時辰。點選即改用該時辰。</p>';
        html += list.map((c, z) => {
          const cc = Z.chartFromSolar({ y: b.y, m: b.m, d: b.d, h: z * 2, mi: 0 }, gender, schoolOpts());
          const prof = X.inspectCandidateProfile(cc);
          return '<button class="cand' + (z === state.chart.hourZhi ? ' cur' : '') + '" data-z="' + z + '"><b>' + c.zhi + '時</b>' +
            '（' + pad(z === 0 ? 23 : z * 2 - 1) + ':00–' + pad(z * 2 + 1) + ':00）　命宮' + c.ming + '：' + names(c.ming_stars) +
            '<br>身宮 ' + c.shen + '　' + c.bureau + '　父母 ' + names(c.parents) + '　兄弟 ' + names(c.siblings) +
            '<br><small style="color:var(--muted)">外貌：' + escHtml(prof.appearance.summary) + '<br>' +
            escHtml(prof.siblingsNote + '｜' + prof.marriageNote + '｜' + prof.careerNote) + '</small></button>';
        }).join('');
        showSheet(html);

        $('recGoEvents').onclick = () => { mode = 'events'; render(); };
        $('sheetContent').querySelectorAll('[data-z]').forEach((btn) => {
          btn.onclick = () => {
            const z = +btn.dataset.z;
            $('date').value = b.y + '-' + pad(b.m) + '-' + pad(b.d);
            $('time').value = pad(z * 2) + ':' + (z === 0 ? '30' : '00');
            $('place').value = NO_FIX;
            closeSheet();
            submit({ preventDefault() {} });
            $('hint').textContent = '已改用' + Z.ZHI[z] + '時（定盤）';
          };
        });
        return;
      }

      const ownerInfo = currentEventOwner();
      const allEvents = readAllEvents();
      const mine = allEvents.filter((e) => ownerInfo.matches(e));
      const activeEvents = mine.filter((ev, i) => isRectifiableEvent(ev) && !state.rectifyDisabledIds.has(evKeyOf(ev, i)));
      const selectedTraits = Array.from(state.rectifyTraits);
      const nearbyOnly = !!state.rectifyNearbyOnly;
      const curZhi = state.chart.hourZhi;

      let hours = [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 23];
      if (nearbyOnly) {
        hours = hours.filter((h) => [0, 1, 11].includes((Z.hourZhi(h) - curZhi + 12) % 12));
      }
      const candidates = [];

      hours.forEach((h) => {
        const c = Z.chartFromSolar({ y: b.y, m: b.m, d: b.d, h, mi: 30 }, gender, schoolOpts());
        const evidences = [];
        let eventScore = 0;
        let eventTotal = 0;

        activeEvents.forEach((ev) => {
          try {
            const tc = Z.topicCheck(c, Number(ev.year), ev.palace, ev.direction);
            evidences.push({ ev, tc });
            eventScore += tc.score;
            eventTotal += tc.rules.length;
          } catch (_) {}
        });

        const traitEvidence = X.evaluateTraits ? X.evaluateTraits(c, selectedTraits) : [];
        const traitScore = traitEvidence.filter((r) => r.ok).length;
        const traitTotal = traitEvidence.length;
        const score = eventScore + traitScore;
        const total = eventTotal + traitTotal;

        const label = h === 0 ? '子時（早子 00:30）' : (h === 23 ? '子時（晚子 23:30）' : (Z.ZHI[Z.hourZhi(h)] + '時（' + pad(h) + ':30）'));
        const mingPalace = c.palaces[c.mingIndex];
        const mingMains = mingPalace.stars.filter((s) => MAIN.has(s));

        candidates.push({
          hour: h, label, chart: c, score, total, eventScore, eventTotal, traitScore, traitTotal,
          ratio: total > 0 ? Math.round((score / total) * 100) : 0,
          evidences, traitEvidence,
          mingInfo: '命宮在' + Z.ZHI[c.mingIndex] + '（' + (mingMains.join('、') || '空宮') + '）',
        });
      });

      candidates.sort((a, b) => b.score - a.score || a.hour - b.hour);
      const maxScore = candidates.length ? candidates[0].score : 0;
      const traitOpts = Array.isArray(X.RECTIFY_TRAIT_OPTIONS) ? X.RECTIFY_TRAIT_OPTIONS : [];
      const traitCats = [...new Set(traitOpts.map((o) => o.category))];
      const hasSaved = !!ownerInfo.saved;
      const hasUnknownHour = !!(ownerInfo.saved && ownerInfo.saved.hourUnknown);

      let html = '<h2>🎯 進階定盤助手：人生事件反推</h2>' +
        '<div style="display:flex;gap:6px;margin-bottom:10px;">' +
        '  <button type="button" class="pchip on" style="flex:1;text-align:center;">🎯 重大事件反推（推薦）</button>' +
        '  <button type="button" class="pchip" id="recGoList" style="flex:1;text-align:center;">📋 十二時辰速查</button>' +
        '  <button type="button" class="pchip" id="recToEventLogBtn" style="flex:1;text-align:center;">📅 事件日誌</button>' +
        '</div>' +
        '<p class="meta">與事件日誌共用同一組紀錄，並可搭配外貌／手足／婚姻／職業特徵做加權比對；符合項數用於輔助定盤，並非出生時辰機率。</p>' +
        '<div style="background:var(--card-bg, #f5f5f5);border:1px solid var(--line);border-radius:8px;padding:10px;margin-bottom:10px;">' +
        '  <div style="font-weight:700;font-size:calc(12.5px * var(--fs, 1));margin-bottom:6px;display:flex;justify-content:space-between;align-items:center;gap:6px;flex-wrap:wrap;">' +
        '    <span>一、驗證事件清單（與事件日誌共用，' + activeEvents.length + '/' + mine.length + ' 件啟用）：</span>' +
        '    <div style="display:flex;gap:6px;">' +
        (!mine.length ? '<button type="button" id="recSeedBtn" class="mini">✨ 帶入常見事件範例</button>' : '') +
        '      <button type="button" id="recAddEvBtn" class="mini">＋新增事件</button>' +
        '    </div>' +
        '  </div>';

      if (showAddForm) {
        html += '<div class="synform" style="margin-bottom:8px;padding:8px;background:var(--bg);border-radius:6px;border:1px dashed var(--accent);">' +
          '<input id="recEvTitle" placeholder="事件名稱（例：升職加薪、買房）">' +
          '<input id="recEvYear" type="number" min="' + b.y + '" max="2600" value="' + (state.ov ? state.ov.year : new Date().getFullYear()) + '" style="width:82px">' +
          '<select id="recEvTopic">' + Object.keys(topicsMap).map((tp) => '<option value="' + tp + '">' + tp + '</option>').join('') + '</select>' +
          '<select id="recEvDir"><option value="吉">吉</option><option value="凶">凶</option></select>' +
          '<button type="button" id="recEvSaveBtn" class="go">存入並納入</button>' +
          '</div>';
      }

      html += '<div style="display:flex;flex-direction:column;gap:6px;">';
      if (!mine.length) {
        html += '<p class="meta" style="margin:4px 0">尚無本盤事件紀錄。可點右上「＋新增事件」、「✨ 帶入常見事件範例」，或先勾選下方特徵核對。</p>';
      } else {
        mine.forEach((ev, idx) => {
          const k = evKeyOf(ev, idx);
          const valid = isRectifiableEvent(ev);
          const enabled = valid && !state.rectifyDisabledIds.has(k);
          html += '<div style="display:flex;align-items:center;gap:6px;background:var(--bg);padding:6px 8px;border-radius:6px;border:1px solid var(--line);font-size:calc(11.5px * var(--fs, 1));">' +
            '  <input type="checkbox" class="rec-ev-toggle" data-evkey="' + escHtml(k) + '"' + (enabled ? ' checked' : '') + (valid ? '' : ' disabled') + '>' +
            '  <span style="font-weight:600;min-width:56px;">' + escHtml(String(ev.year)) + '年</span>' +
            '  <span style="flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">' + escHtml(ev.title) + (valid ? '' : '（早於出生年）') + '</span>' +
            '  <span style="background:rgba(0,0,0,0.06);padding:1px 5px;border-radius:4px;font-size:calc(10.5px * var(--fs, 1));">' + escHtml(pn(ev.palace)) + '・' + escHtml(ev.direction) + '</span>' +
            '  <button type="button" class="rec-ev-del" data-evid="' + escHtml(ev.id || '') + '" data-idx="' + idx + '" style="border:none;background:none;color:var(--muted);cursor:pointer;font-size:calc(12px * var(--fs, 1));">✕</button>' +
            '</div>';
        });
      }
      html += '</div></div>';

      if (traitOpts.length) {
        html += '<div style="background:var(--card-bg, #f5f5f5);border:1px solid var(--line);border-radius:8px;padding:10px;margin-bottom:10px;">' +
          '<div style="font-weight:700;font-size:calc(12.5px * var(--fs, 1));margin-bottom:6px;">二、外貌、六親、婚姻與職業特徵（已選 ' + selectedTraits.length + ' 項，可獨立或搭配事件計分）：</div>' +
          traitCats.map((cat) => '<div style="margin-bottom:6px;"><div style="font-size:calc(11px * var(--fs, 1));color:var(--muted);margin-bottom:3px;">' + escHtml(cat) + '</div>' +
            '<div class="dsrow" style="gap:4px;">' + traitOpts.filter((o) => o.category === cat).map((o) => {
              const on = state.rectifyTraits.has(o.id);
              return '<button type="button" class="pchip rec-trait-btn' + (on ? ' on' : '') + '" data-tid="' + o.id + '" title="' + escHtml(o.hint) + '">' + escHtml(o.label) + '</button>';
            }).join('') + '</div></div>').join('') +
          '</div>';
      }

      html += '<label class="row" style="margin-bottom:10px;"><input type="checkbox" id="recNearbyOnly"' + (nearbyOnly ? ' checked' : '') + '> 僅比對目前時間前後時辰（' + Z.ZHI[curZhi] + '時 ±1 個時辰，適合釐清臨界／早晚子）</label>' +
        '<div style="font-weight:700;font-size:calc(13px * var(--fs, 1));margin-bottom:8px;">候選時辰吻合度排行（' + (activeEvents.length ? '事件 ' + activeEvents.length + ' 件' : '未啟用事件') + (selectedTraits.length ? ' ＋ 特徵 ' + selectedTraits.length + ' 項' : '') + '）：</div>' +
        '<div style="display:flex;flex-direction:column;gap:8px;">';

      candidates.forEach((cand, cIdx) => {
        const isBest = cand.score === maxScore && maxScore > 0;
        const breakStr = cand.eventTotal > 0 && cand.traitTotal > 0 ? ('｜事件 ' + cand.eventScore + '/' + cand.eventTotal + ' · 特徵 ' + cand.traitScore + '/' + cand.traitTotal) : '';
        html += '<div style="border:1px solid ' + (isBest ? 'var(--accent, #c0392b)' : 'var(--line)') + ';border-radius:8px;padding:10px;background:' + (isBest ? 'rgba(192,57,43,0.04)' : 'var(--bg)') + ';">' +
          '  <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:4px;">' +
          '    <div style="font-weight:700;font-size:calc(13px * var(--fs, 1));color:var(--text);">' +
          (isBest ? '<span style="color:#c0392b;margin-right:4px;">★ 推薦</span>' : '') + cand.label +
          '    </div>' +
          '    <div style="font-size:calc(12px * var(--fs, 1));font-weight:700;color:' + (isBest ? '#c0392b' : 'var(--accent)') + ';">' +
          cand.score + ' / ' + cand.total + ' 分（' + cand.ratio + '%）' +
          '    </div>' +
          '  </div>' +
          '  <div style="font-size:calc(11.5px * var(--fs, 1));color:var(--muted);margin-bottom:6px;">' + cand.mingInfo + breakStr + '</div>' +
          (() => {
            const prof = X.inspectCandidateProfile(cand.chart);
            return '<div style="font-size:calc(11px * var(--fs, 1));background:var(--card-bg,#f5f5f5);border-radius:6px;padding:6px 8px;margin-bottom:6px;line-height:1.5;">' +
              '<b>外貌與專項特徵核對：</b><br>' +
              '・外貌：' + escHtml(prof.appearance.summary) + (prof.appearance.traits.length ? '（' + escHtml(prof.appearance.traits.join('；')) + '）' : '') + '<br>' +
              '・' + escHtml(prof.siblingsNote) + '<br>' +
              '・' + escHtml(prof.marriageNote) + '<br>' +
              '・' + escHtml(prof.careerNote) + '</div>';
          })() +
          '  <div style="display:flex;gap:6px;flex-wrap:wrap;">' +
          '    <button type="button" class="go rec-apply-btn" data-hour="' + cand.hour + '" style="flex:1;padding:6px;font-size:calc(11.5px * var(--fs, 1));">採用此時辰排盤</button>' +
          (hasSaved ? '<button type="button" class="mini rec-apply-save-btn" data-hour="' + cand.hour + '" style="padding:6px 10px;font-size:calc(11px * var(--fs, 1));">' + (hasUnknownHour ? '採用並更新已存命盤（解除時辰不詳）' : '採用並更新已存命盤') + '</button>' : '') +
          '    <button type="button" class="cand rec-detail-btn" data-cidx="' + cIdx + '" style="padding:6px 10px;font-size:calc(11px * var(--fs, 1));">展開證據鏈</button>' +
          '  </div>' +
          '  <div id="recEvidenceBox_' + cIdx + '" style="display:none;margin-top:8px;padding-top:6px;border-top:1px dashed var(--line);font-size:calc(11px * var(--fs, 1));">' +
          (cand.traitEvidence.length ? '<div style="margin-bottom:6px;"><b>已選特徵核對（' + cand.traitScore + '/' + cand.traitTotal + '）：</b><br>' +
            cand.traitEvidence.map((r) => '・' + (r.ok ? '<span style="color:#2e7d32;">✓ ' : '<span style="color:#9e9e9e;">— ') + escHtml(r.rule) + '：' + escHtml(r.detail) + '</span>').join('<br>') + '</div>' : '') +
          cand.evidences.map((e) =>
            '<div style="margin-bottom:4px;"><b>' + e.ev.year + '年【' + escHtml(e.ev.title) + '】(' + escHtml(e.ev.direction) + ')：</b><br>' +
            e.tc.rules.map((r) => '・' + (r.ok ? '<span style="color:#2e7d32;">✓ ' : '<span style="color:#9e9e9e;">— ') + escHtml(r.rule) + '：' + escHtml(r.detail) + '</span>').join('<br>') +
            '</div>'
          ).join('') +
          '  </div>' +
          '</div>';
      });

      html += '</div>';

      showSheet(html);

      $('recGoList').onclick = () => { mode = 'list'; render(); };
      if ($('recToEventLogBtn')) $('recToEventLogBtn').onclick = () => openEventLogModal('log');

      if ($('recSeedBtn')) {
        $('recSeedBtn').onclick = () => {
          const all = readAllEvents();
          const now = Date.now();
          const samples = [
            { id: 'ev-seed-' + now + '-1', profile: ownerInfo.key, title: '初入職場／畢業工作', year: Math.min(2600, b.y + 22), palace: '官祿', direction: '吉', outcome: '待驗證' },
            { id: 'ev-seed-' + now + '-2', profile: ownerInfo.key, title: '重要升遷／第一桶金', year: Math.min(2600, b.y + 26), palace: '財帛', direction: '吉', outcome: '待驗證' },
            { id: 'ev-seed-' + now + '-3', profile: ownerInfo.key, title: '結婚成家／重大戀情', year: Math.min(2600, b.y + 28), palace: '夫妻', direction: '吉', outcome: '待驗證' },
            { id: 'ev-seed-' + now + '-4', profile: ownerInfo.key, title: '生病住院／血光意外', year: Math.min(2600, b.y + 18), palace: '疾厄', direction: '凶', outcome: '待驗證' },
          ];
          saveAllEvents([...all, ...samples]);
          render();
        };
      }

      $('recAddEvBtn').onclick = () => { showAddForm = !showAddForm; render(); };
      if ($('recEvSaveBtn')) {
        $('recEvSaveBtn').onclick = () => {
          const title = String(($('recEvTitle') && $('recEvTitle').value) || '').trim();
          const year = Number($('recEvYear') && $('recEvYear').value);
          const tp = ($('recEvTopic') && $('recEvTopic').value) || '工作';
          const dir = ($('recEvDir') && $('recEvDir').value) === '凶' ? '凶' : '吉';
          if (!title || !Number.isInteger(year) || year < b.y || year > 2600) return;
          const all = readAllEvents();
          all.push({ id: 'ev-' + Date.now(), profile: ownerInfo.key, title, year, palace: topicsMap[tp] || '官祿', direction: dir, outcome: '待驗證' });
          saveAllEvents(all);
          showAddForm = false;
          render();
        };
      }

      $('sheetContent').querySelectorAll('.rec-ev-toggle').forEach((cb) => {
        cb.onchange = () => {
          const k = cb.dataset.evkey;
          if (cb.checked) state.rectifyDisabledIds.delete(k);
          else state.rectifyDisabledIds.add(k);
          render();
        };
      });

      $('sheetContent').querySelectorAll('.rec-ev-del').forEach((btn) => {
        btn.onclick = () => {
          const evid = btn.dataset.evid;
          const curAll = readAllEvents();
          const curMine = curAll.filter((e) => ownerInfo.matches(e));
          const target = evid ? curAll.find((x) => x.id === evid) : curMine[+btn.dataset.idx];
          if (target) {
            saveAllEvents(curAll.filter((x) => x !== target));
            render();
          }
        };
      });

      $('sheetContent').querySelectorAll('.rec-trait-btn').forEach((btn) => {
        btn.onclick = () => {
          const tid = btn.dataset.tid;
          if (state.rectifyTraits.has(tid)) state.rectifyTraits.delete(tid);
          else state.rectifyTraits.add(tid);
          render();
        };
      });

      if ($('recNearbyOnly')) {
        $('recNearbyOnly').onchange = () => {
          state.rectifyNearbyOnly = !!$('recNearbyOnly').checked;
          render();
        };
      }

      $('sheetContent').querySelectorAll('.rec-apply-btn').forEach((btn) => {
        btn.onclick = () => applyTime(+btn.dataset.hour, false);
      });

      $('sheetContent').querySelectorAll('.rec-apply-save-btn').forEach((btn) => {
        btn.onclick = () => applyTime(+btn.dataset.hour, true);
      });

      $('sheetContent').querySelectorAll('.rec-detail-btn').forEach((btn) => {
        btn.onclick = () => {
          const box = $('recEvidenceBox_' + btn.dataset.cidx);
          if (box) {
            const isHidden = box.style.display === 'none';
            box.style.display = isHidden ? 'block' : 'none';
            btn.textContent = isHidden ? '收起證據鏈' : '展開證據鏈';
          }
        };
      });
    }

    render();
  }

  // ---------------------------------------------------------- 合盤
  function openSynastry() {
    if (!state.chart) return;
    let saved = null;
    try { saved = JSON.parse(store('ziwei.partner') || 'null'); } catch (e) { saved = null; }
    const p0 = saved || { date: '1990-01-01', time: '12:00', gender: $('gender').value === '男' ? '女' : '男', place: NO_FIX };
    const opts = Object.keys(X.PLACES).map((k) => '<option' + (k === p0.place ? ' selected' : '') + '>' + k + '</option>').join('');
    const html = '<h2>合盤（太歲入卦＋交叉飛星）</h2><p class="meta">簡少年 Ch21：合盤順序 年→月→日→時（同年就合月，以此類推）；' +
      '先帶生肖再帶天干；並附主星五行配對、宮干交叉飛星＋忌沖與大限同步對照。</p>' +
      '<div class="synform"><input id="synDate" type="date" value="' + p0.date + '"><input id="synTime" type="time" value="' + p0.time + '">' +
      '<select id="synGender"><option' + (p0.gender === '男' ? ' selected' : '') + '>男</option><option' + (p0.gender === '女' ? ' selected' : '') + '>女</option></select>' +
      '<select id="synPlace"><option value="">不校正</option>' + opts + '</select>' +
      '<input id="synYear" type="number" min="1600" max="2600" value="' + (Number($('year').value) || new Date().getFullYear()) + '" style="width:78px" title="大限對照年份">' +
      '<button class="go" id="synGo" type="button">帶入我的盤</button></div><div id="synOut"></div>';
    showSheet(html);
    $('synGo').onclick = () => withTeachers(() => {
      const p = { date: $('synDate').value || p0.date, time: $('synTime').value || p0.time || '12:00',
                  gender: $('synGender').value || p0.gender, place: $('synPlace').value ?? p0.place };
      store('ziwei.partner', JSON.stringify(p));
      const [y, m, d] = p.date.split('-').map(Number);
      const [h, mi] = p.time.split(':').map(Number);
      const ob = birthTime({ y, m, d, h, mi }, p.place).birth;
      const other = Z.chartFromSolar(ob, p.gender, schoolOpts(1));
      const sy = Number($('synYear').value) || new Date().getFullYear();
      const syn = X.synastry(state.chart, state.birth, other, ob);
      const deep = X.synastryDeep(state.chart, other, sy);
      const askBtn = window.ZiweiAiContext
        ? '<div style="margin:10px 0"><button type="button" class="go" id="synAskAi">🤖 問 AI 合盤（附雙方全盤＋太歲入卦＋交叉飛星）</button></div>'
        : '';
      $('synOut').innerHTML = '<div style="margin:6px 0"><button type="button" class="btn secondary" id="synDual">▥ 雙人看盤（兩張完整命盤並排、流運同步）</button></div>' +
        ptext(synastryHtml(syn, deep)) + askBtn + '<div id="synRel"></div>';
      state.synRelType = state.synRelType || 'general';
      mountRelationReport('synRel', 'syr', state.chart, other, '對方', state.synRelType, sy, (t) => { state.synRelType = t; });
      if ($('synDual')) $('synDual').onclick = () => { closeSheet(); openDual({ name: '對方（' + p.date + ' ' + p.gender + '）', chart: other }); };
      if ($('synAskAi')) {
        $('synAskAi').onclick = () => {
          const meName = (savedEntry() && savedEntry().name) ? savedEntry().name : '我方';
          const otherName = '對方（' + p.date + ' ' + p.gender + '）';
          const doc = window.ZiweiAiContext.buildSynastryDoc({
            me: state.chart, other, synastry: syn, deep, meName, otherName,
            relation: REL ? REL.relationReport(state.chart, other, state.synRelType || 'general', { year: sy }) : null,
          });
          openAi('gemini', {
            title: '合盤 AI 深度問答',
            note: '已自動帶入雙方完整命盤、太歲入卦、主星五行配對、大限同步與宮干交叉飛星重點。',
            chartDoc: doc,
            quickPrompts: [
              '請從雙方命盤、太歲入卦與宮干交叉飛星，分析我們的相處優勢與核心磨合點？',
              '我們在合作事業或金錢往來上有哪些地方互補、哪些地方要避開忌沖？',
              '以近期大限與流年對照來看，這段關係目前要注意什麼關鍵課題？',
              '如果要讓這段關係長久穩定，雙方各自應調整什麼相處模式？',
            ],
          });
        };
      }
    });
    if (saved) $('synGo').onclick();
  }

  function synastryHtml(r, deep) {
    const why = { '年': '兩人不同年，用對方的年柱', '月': '同年，改用對方的月柱', '日': '同年同月，改用對方的日柱', '時': '同年月日，用對方的時柱' }[r.level];
    let html = '<p class="verdict">對方' + r.level + '柱 ' + r.gan + r.zhi + '：生肖（' + r.zhi + '）落在你的' + pn(r.palace) + '宮' +
      (r.palace_stars.length ? '（' + r.palace_stars.join('') + '）' : '') + '</p><p class="meta">' + why + '。' +
      '對方在你生命中扮演「' + pn(r.palace) + '」的角色；下列是對方天干 ' + r.gan + ' 的四化飛入你盤的位置。</p>';
    r.sihua.forEach(([hua, star, palace]) => {
      html += '<div class="step"><span class="k">' + r.gan + '干化' + hua + '：' + star + (palace ? ' → 你的' + palace + '宮' : '（不在盤上）') + '</span>';
      if (palace) {
        teach('sihua_palace', ['化' + hua], palace).forEach((e) => {
          html += '<span class="v">' + e.teacher + '・化' + hua + '在' + palace + '：' + e.text.join('；') + '</span>';
        });
      }
      html += '</div>';
    });
    const pe = palaceEntry(r.palace);
    if (pe) html += '<p class="mean">' + full(r.palace) + '：' + pe.summary + '</p>';
    if (deep) {
      const sm = deep.starMatch;
      const ds = deep.decadeSync;
      html += '<div class="rec" style="flex-direction:column;align-items:flex-start;margin-top:8px">' +
        '<b>進階合盤（綜合 ' + deep.compositeScore + ' 分）</b>' +
        '<div style="font-size:12px;margin-top:4px">主星配對：我方 ' + (sm.meStars.join('、') || '空宮') + (sm.meBorrowed ? '(借)' : '') + ' [' + sm.meGroup + '] ↔ 對方 ' +
        (sm.otherStars.join('、') || '空宮') + (sm.otherBorrowed ? '(借)' : '') + ' [' + sm.otherGroup + ']<br>・' + escHtml(sm.summary) + '</div>' +
        '<div style="font-size:12px;margin-top:6px"><b>大限同步對照（' + ds.year + ' 年）：</b>' + escHtml(ds.note) +
        (ds.me.crossHits.length ? '<br>・我大限（' + ds.me.decadeLabel + ' ' + ds.me.ganZhi + '）：' + ds.me.crossHits.map(escHtml).join('、') : '') +
        (ds.other.crossHits.length ? '<br>・對方大限（' + ds.other.decadeLabel + ' ' + ds.other.ganZhi + '）：' + ds.other.crossHits.map(escHtml).join('、') : '') + '</div>';
      const cls = [...deep.aCrossHighlights.slice(0, 6), ...deep.bCrossHighlights.slice(0, 6)];
      if (cls.length) {
        html += '<div style="font-size:12px;margin-top:6px"><b>宮干交叉飛星重點（含忌沖）：</b><br>' + cls.map((h) => '・' + escHtml(h)).join('<br>') + '</div>';
      }
      html += '</div>';
    }
    return html;
  }

  // 讀取不可用時仍可排盤；寫入失敗則中止動作，不能繼續顯示成功。
  function store(key, value) {
    if (value === undefined) return disk.read(key);
    if (['ziwei.history','ziwei.appExtra','ziwei.divinations'].includes(key) && window.ZiweiBackup) {
      const B = window.ZiweiBackup, before = snapshot(), next = {...before};
      const parsed = JSON.parse(value);
      if(key==='ziwei.history') next.history=parsed;
      if(key==='ziwei.appExtra') next.extra=parsed;
      if(key==='ziwei.divinations') next.divinations=parsed;
      const captured=organizerCore().capture(B.toBackup(before).data,B.toBackup(next).data);
      const extra={...next.extra,...(captured.recovery?.length ? {recovery:captured.recovery}: {})};
      const values={[key]:value,'ziwei.appExtra':JSON.stringify(extra)};
      return disk.batch(values);
    }
    return disk.write(key,value);
  }

  function boot() {
    dkWatch();   // 深色模式：工具頁寫死的淺色 inline 顏色換成可讀的版本
    const now = new Date();
    $('date').value = '1990-07-12';
    $('time').value = '04:56';
    $('year').value = String(thisLunarYear()); // 流年以農曆年為準（春節前仍是前一年）
    // 庚干門派：預設依大耕講義（陽武同相），使用者的選擇存在本機
    $('geng').value = store('ziwei.geng') || Z.DEFAULT_GENG;
    $('geng').addEventListener('change', () => {
      store('ziwei.geng', $('geng').value);
      submit();
    });
    $('form').addEventListener('submit', submit);
    // 出生地選單：可用中文或英文篩選；只剩一個城市時直接選它
    const fillPlaces = (q) => {
      const cur = $('place').value;
      const hit = Object.keys(X.PLACES).filter((k) => k && X.placeMatches(k, q));
      const keep = hit.includes(cur) || !cur || !X.PLACES[cur] ? hit : [cur, ...hit];
      const en = (k) => (X.PLACE_ALIASES[k] ? '　' + X.PLACE_ALIASES[k][0] : '');
      // 全球城市（離線，約 2,000 個）：有輸入字才列
      const cities = q && CT() && CT().ready() ? CT().search(q, { exclude: new Set(Object.keys(X.PLACES)) }) : [];
      const curCity = cur && String(cur).startsWith('city:') && CT() ? CT().byKey(cur) : null;
      const cityList = curCity && !cities.includes(curCity) ? [curCity, ...cities] : cities;
      const custom = (readAppExtra().places || []).filter(p => p.id === cur || !q || p.name.toLowerCase().includes(q.toLowerCase()));
      $('place').innerHTML = '<option value="">出生地：不校正（鐘錶時間）</option>' +
        keep.map((k) => '<option value="' + k + '">' + k + en(k) + '</option>').join('') +
        (cityList.length ? '<optgroup label="全球城市（離線）">' + cityList.map((c) => '<option value="' + escHtml(c.key) + '">' +
          escHtml(c.label) + '　' + escHtml(c.en) + '</option>').join('') + '</optgroup>' : '') +
        custom.map(p => '<option value="' + escHtml(p.id) + '">' + escHtml(p.name) + '</option>').join('') +
        (q && !hit.length && !cities.length && !custom.length ? '<option disabled>（清單中沒有符合的城市）</option>' : '');
      $('place').value = cur;
      return hit.concat(cities.map((c) => c.key), custom.map(p => p.id));
    };
    state.fillPlaces = fillPlaces;
    fillPlaces('');
    $('place').value = store('ziwei.place') || NO_FIX;
    // 城市表第一次用到才下載；上次選的是城市就等它載入後重排
    if (CT()) {
      CT().fetchTable().then(() => {
        const saved = store('ziwei.place');
        if (saved && String(saved).startsWith('city:') && ensureCityOption(saved)) {
          $('place').value = saved;
          submit();
        }
        if ($('placeQ').value) fillPlaces($('placeQ').value.trim());
      }).catch(() => {});
    }
    $('place').addEventListener('change', () => { state.dstOverride = null; store('ziwei.dstOverride', ''); store('ziwei.place', $('place').value); submit(); });
    $('placeQ').addEventListener('input', () => {
      const hit = fillPlaces($('placeQ').value.trim());
      if (hit.length === 1 && $('place').value !== hit[0]) {
        $('place').value = hit[0];
        state.dstOverride = null; store('ziwei.dstOverride', '');
        store('ziwei.place', hit[0]);
        submit();
      }
    });
    $('rectifyBtn').onclick = openRectify;
    $('synBtn').onclick = openSynastry;
    if ($('healthBtn')) $('healthBtn').onclick = openHealthModal;
    $('histBtn').onclick = openHistory;
    $('lecBtn').onclick = () => openLectures();
    $('schoolBtn').onclick = openSchool;
    if ($('fortuneBtn')) $('fortuneBtn').onclick = openFortuneModal;
    if ($('divineBtn')) $('divineBtn').onclick = openDivinationModal;
    if ($('cardsBtn')) $('cardsBtn').onclick = openCardsModal;
    if ($('calBtn')) $('calBtn').onclick = openCalendarModal;
    if ($('perpetualCalBtn')) $('perpetualCalBtn').onclick = openPerpetualCalendarModal;
    if ($('shenshaBtn')) $('shenshaBtn').onclick = openShenshaModal;
    if ($('traceBtn')) $('traceBtn').onclick = () => openTrace();
    if ($('searchBtn')) $('searchBtn').onclick = openSearch;
    if ($('statsBtn')) $('statsBtn').onclick = openStats;
    if ($('zeriBtn')) $('zeriBtn').onclick = openZeri;
    if ($('turnBtn')) $('turnBtn').onclick = () => openRelativePalace();
    if ($('reportExportBtn')) $('reportExportBtn').onclick = openExportReportModal;
    state.showShensha = store('ziwei.showShensha') !== 'false';
    state.showGods = store('ziwei.showGods') === 'true';
    state.showSelfHua = store('ziwei.showSelfHua') === 'true';
    state.showXiaoxian = store('ziwei.showXiaoxian') === 'true';
    state.fullLayers = store('ziwei.fullLayers') === 'true';
    { const dv = store('ziwei.dstOverride'); state.dstOverride = dv === 'true' ? true : dv === 'false' ? false : null; }
    { const lv = store('ziwei.labelLayers'); state.labelLayers = (lv === '0' || lv === '2' || lv === '3') ? +lv : 1; }
    // 0.23.0：閏月預設由「本月」改「月中」，舊版留下的「本月」轉換一次
    try {
      if (store('ziwei.leapRuleVersion') !== '2') {
        const change = store('ziwei.leap') === '本月';
        disk.batch({ 'ziwei.leapRuleVersion': '2', ...(change ? { 'ziwei.leap': '月中' } : {}) });
        state.leapMigrated = change;
      }
    } catch (e) { if (!(e instanceof LS.StorageError)) throw e; }
    // 顯示設定先套用（字級、字型、深色、宮名），系統切換深淺色時跟著換
    applyPrefs();
    if (typeof window.matchMedia === 'function') {
      const mq = window.matchMedia('(prefers-color-scheme: dark)');
      if (mq && mq.addEventListener) mq.addEventListener('change', () => { applyPrefs(); if (state.chart) draw(); });
    }
    $('summary').onclick = () => { state.formOpen = !state.formOpen; renderSummary(); };
    $('flyBar').onclick = (e) => {
      const b = e && e.target && e.target.closest ? e.target.closest('[data-fly]') : null;
      if (b) clearFlying();
    };
    if (typeof window.addEventListener === 'function') window.addEventListener('resize', () => { drawFlying(); drawSelfHuaArrows(); drawAnno(); });
    if ($('drawBar')) $('drawBar').onclick = onDrawBarClick;
    $('saveBtn').onclick = openSave;
    if ($('voiceBirthBtn')) $('voiceBirthBtn').onclick = () => { if (window.VoiceBirth) window.VoiceBirth.openVoiceBirthModal(); };
    if ($('zoomBar')) {
      $('zoomBar').onclick = (e) => {
        const b = e && e.target && e.target.closest ? e.target.closest('[data-z]') : null;
        if (!b) return;
        const z = b.dataset.z;
        if (z === 'full') { setBoardFullscreen(true); return; }
        if (z === 'draw') { setAnnoEditing(!state.anno.editing); return; }
        if (z === 'annoReplay') { if (state.anno.replay) stopAnnoReplay(); else startAnnoReplay(); return; }
        if (z === 'annoVis') { state.anno.visible = !state.anno.visible; drawAnno(); setBoardZoom(state.zoom || 1); return; }
        setBoardZoom(z === '0' ? 1 : (state.zoom || 1) * (z === '+' ? 1.25 : 0.8));
      };
    }
    if (typeof document.addEventListener === 'function') {
      // 系統全螢幕被按返回或 Esc 結束時，一併離開全螢幕看盤
      document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement && state.boardFull) setBoardFullscreen(false); });
      document.addEventListener('keydown', (e) => {
        if (e && e.key === 'Escape' && state.dual) { closeDual(); return; }
        if (e && e.key === 'Escape' && state.boardFull) setBoardFullscreen(false);
        // 講解步驟優先，其次逐步揭露：全螢幕時 →／空白鍵／PageDown 下一步、←／PageUp 上一步（同 App 全螢幕鍵盤）
        if (e && state.boardFull && state.lessonAt != null) {
          if (e.key === 'ArrowRight' || e.key === ' ' || e.key === 'PageDown') { if (e.preventDefault) e.preventDefault(); stepLesson(1); }
          if (e.key === 'ArrowLeft' || e.key === 'PageUp') { if (e.preventDefault) e.preventDefault(); stepLesson(-1); }
        } else if (e && state.boardFull && state.reveal != null) {
          if (e.key === 'ArrowRight' || e.key === ' ' || e.key === 'PageDown') { if (e.preventDefault) e.preventDefault(); stepReveal(1); }
          if (e.key === 'ArrowLeft' || e.key === 'PageUp') { if (e.preventDefault) e.preventDefault(); stepReveal(-1); }
        }
      });
    }
    $('periodBar').onclick = onPeriodClick;
    $('year').addEventListener('change', () => submit());
    $('dock').innerHTML = TOOL_GROUPS.map(([name, icon], k) =>
      '<button type="button" data-g="' + k + '"><span>' + icon + '</span>' + name + '</button>').join('');
    $('dock').onclick = (e) => {
      const b = e && e.target && e.target.closest ? e.target.closest('[data-g]') : null;
      if (b) openGroup(+b.dataset.g);
    };
    $('close').onclick = closeSheet;
    // 手機點「劃線」鈕時選取可能先被取消：選取改變時先記下講義裡選到的那段
    if (typeof document.addEventListener === 'function') {
      document.addEventListener('selectionchange', () => { const s = lectureSelection(); if (s && s.quote.trim()) state.lecSel = s; });
    }
    $('modal').addEventListener('click', (e) => {
      if (e.target && e.target.id === 'modal') { closeModal(); return; }
      const m = e.target && e.target.closest ? e.target.closest('[data-lm]') : null;
      if (m) { if (m.dataset.lm.startsWith('vn')) videoNoteAct(m.dataset); else lectureMarkAct(m.dataset); return; }
      const b = e.target && e.target.closest ? e.target.closest('[data-lp]') : null;
      if (!b || b.disabled) return;
      if (b.dataset.lp === 'close') closeModal();
      else if (b.dataset.lp) openLecture(state.modalBook, b.dataset.lp);
    });
    $('sheet').addEventListener('click', (e) => {
      if (e.target.id === 'sheet') { closeSheet(); return; }
      const lk = e.target.closest ? e.target.closest('[data-lec],[data-vid]') : null;
      if (lk) {
        const [a, b] = String(lk.dataset.lec || lk.dataset.vid).split('|');
        if (lk.dataset.lec) openLecture(a, b); else playVideo(+a, b);
        return;
      }
      const tb = e.target.closest ? e.target.closest('[data-tool]') : null;
      if (tb) { closeSheet(); noteToolUse(tb.dataset.tool); runTool(tb.dataset.tool); return; }
      const ab = e.target.closest ? e.target.closest('[data-act]') : null;
      if (ab && state.sheetAct) state.sheetAct(ab.dataset);
    });
    $('share').onclick = openShareModal;
    $('exportBtn').onclick = exportBackup;
    $('importBtn').onclick = () => $('importFile').click();
    $('importFile').addEventListener('change', (e) => {
      const f = e.target.files && e.target.files[0];
      if (f) importJson(f);
      e.target.value = '';
    });
    submit();
    // 命盤連結：網址帶 #chart=… 時先確認再排盤，之後把網址還原（避免重新整理又跳出來）
    const loc = globalThis.location;
    if (loc && loc.hash && loc.hash.includes('chart=')) {
      const h = loc.hash;
      if (window.history && typeof window.history.replaceState === 'function') window.history.replaceState(null, '', loc.href.split('#')[0]);
      openChartLink(h);
    }
    renderToday();
    setBoardZoom(1);
    if (state.leapMigrated) $('hint').textContent = '閏月規則已改為「月中」（閏月 16 日起算下個月，與多數排盤程式相同）；可在門派設定改回。';
    if ('serviceWorker' in navigator) registerServiceWorker();
    // 首頁畫好後背景載入三師教材（teachers.js），點宮位時多半已經好了
    setTimeout(() => { loadTeachers(); }, 800);
    setTimeout(() => {
      try {
        const AB = window.ZiweiAutoBackup || (typeof require === 'function' ? require('./auto_backup.js') : null);
        if (AB && window.ZiweiBackup) AB.maybeRun(store, window.ZiweiBackup.toBackup(snapshot()));
      } catch (_) {}
    }, 1200);
    // 新手村互動導覽（若尚未完成則自動引導）
    setTimeout(() => {
      if (window.ZiweiCompanion && typeof window.ZiweiCompanion.startOnboardingTour === 'function') {
        window.ZiweiCompanion.startOnboardingTour();
      }
    }, 600);
  }

  // ---------------------------------------------------------- 離線快取與新版提示
  // sw.js 安裝新版後會立刻接手（skipWaiting＋clients.claim），但這一頁還是舊程式；
  // 偵測到換手就在畫面底部提示「重新整理」。第一次安裝（原本沒有 controller）不提示。
  function registerServiceWorker() {
    const sw = navigator.serviceWorker;
    let hadController = !!sw.controller;
    sw.addEventListener('controllerchange', () => {
      if (hadController) showUpdateBar();
      hadController = true;
    });
    sw.register('sw.js').then((reg) => {
      // 從背景切回來時順便檢查新版（瀏覽器預設只在開頁時檢查）
      document.addEventListener('visibilitychange', () => {
        if (document.visibilityState === 'visible') reg.update().catch(() => {});
      });
    }).catch(() => {});
  }

  function showUpdateBar() {
    if ($('updateBar')) return;
    const bar = document.createElement('div');
    bar.id = 'updateBar';
    bar.setAttribute('role', 'status');
    bar.style.cssText = 'position:fixed;left:12px;right:12px;bottom:calc(76px + env(safe-area-inset-bottom));z-index:60;' +
      'display:flex;gap:10px;align-items:center;justify-content:space-between;padding:10px 14px;border-radius:10px;' +
      'background:var(--accent);color:#fff;box-shadow:0 4px 16px rgba(0,0,0,.25);font-size:15px';
    bar.innerHTML = '<span>有新版本，重新整理即可使用</span>' +
      '<span style="display:flex;gap:6px"><button type="button" id="updateReload" style="border:0;border-radius:8px;padding:6px 12px;font-weight:600">重新整理</button>' +
      '<button type="button" id="updateLater" aria-label="稍後" style="border:0;background:transparent;color:#fff;font-size:18px">✕</button></span>';
    document.body.appendChild(bar);
    $('updateReload').onclick = () => window.location.reload();
    $('updateLater').onclick = () => bar.remove();
  }

  // ---------------------------------------------------------- 分享圖／匯出
  function currentInput() {
    const input = { date: $('date').value, time: $('time').value,
             gender: $('gender').value, year: $('year').value, place: $('place').value,
             ...(state.dstOverride != null && $('place').value ? { dstOverride: state.dstOverride } : {}),
             ...readSchoolStore(), twin: state.twin || 1 };
    if (state.loadedRecord?.id && histKey(input) === histKey(state.loadedRecord)) input.id = state.loadedRecord.id;
    return input;
  }

  /** 列印視窗：新視窗繼承本頁 CSP（不允許內嵌 script），所以由這裡等圖片載完再呼叫列印 */
  function printWhenReady(w) {
    const go = () => { try { w.focus(); w.print(); } catch (_) {} };
    const imgs = Array.from((w.document && w.document.images) || []);
    const pending = imgs.filter((im) => !im.complete);
    if (!pending.length) { setTimeout(go, 50); return; }
    let left = pending.length;
    const done = () => { if (--left === 0) setTimeout(go, 50); };
    pending.forEach((im) => { im.addEventListener('load', done, { once: true }); im.addEventListener('error', done, { once: true }); });
  }

  function printResearchText(text, title) {
    const printWindow = window.open('', '_blank');
    if (!printWindow) throw new Error('請允許開啟彈跳視窗以進行列印');
    printWindow.opener = null;
    const htmlBody = String(text || '').split('\n').map((line, i) => {
      const t = line.trim();
      if (i === 0 && t) return '<h1>' + escHtml(t) + '</h1>';
      if (/^【[^】]+】/.test(t) || /^===/.test(t)) return '<h2>' + escHtml(t) + '</h2>';
      if (/^[─━\-=]{4,}$/.test(t)) return '<hr>';
      if (!t) return '<div class="gap"></div>';
      return '<p>' + escHtml(line) + '</p>';
    }).join('');
    printWindow.document.write('<!doctype html><meta charset="utf-8"><title>' + escHtml(title) + '</title>' +
      '<style>@page{margin:16mm}body{font-family:"Noto Sans TC","PingFang TC","Microsoft JhengHei",system-ui,sans-serif;margin:24px;color:#1f1a17;line-height:1.65;font-size:13px}' +
      'h1{font-size:20px;border-bottom:2px solid #8a6d3b;padding-bottom:6px;margin:0 0 12px}' +
      'h2{font-size:15px;color:#6b4e2e;border-bottom:1px solid #d9cbb6;padding-bottom:3px;margin:18px 0 8px;page-break-after:avoid;break-after:avoid}' +
      'p{margin:3px 0;white-space:pre-wrap;overflow-wrap:anywhere}hr{border:none;border-top:1px solid #ccc;margin:10px 0}.gap{height:8px}</style>' +
      htmlBody);
    printWindow.document.close();
    printWhenReady(printWindow);
  }

  function saveBlob(blob, name) {
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = name;
    document.body.appendChild(a);
    a.click();
    setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 2000);
  }

  /** 經典分享圖配色：跟著目前的盤面主題、深淺色、星曜色與四化配色（看到什麼就分享什麼） */
  function sharePalette() {
    const p = prefs();
    const dark = prefersDark(p);
    const m = dark ? 'dark' : 'light';
    const c = (BT.THEME_COLORS[boardThemeOf(p)] || {})[m];
    const h = (BT.HUA_COLORS[huaSchemeOf(p)] || {})[m];
    if (!c || !h) return null;
    const st = starColorsFor(p, dark);
    return {
      bg: c.tile, grid: c.border, title: c.text, sub: c.muted, key: c.muted, val: c.text, name: c.palaceName,
      faint: c.muted, main: st.major || c.main, bright: c.muted, minor: st.auxiliary || c.minor,
      annual: h['label.流年'] || h['layer.流年'], decade: h['label.大限'] || h['layer.大限'],
      gz: c.ganZhi, foot: c.muted, onBadge: h.onBadge, xiaoxian: h['label.小限'],
      layer: { '本命': h['layer.本命'], '大限': h['layer.大限'], '流年': h['layer.流年'] },
    };
  }

  /** 經典分享圖跟著顯示設定補畫：每宮歲數、外圍方位、自化邊緣箭頭（App 分享圖是擷取盤面，本來就有） */
  function shareBoardExtras() {
    const p = prefs(), chart = state.chart;
    const st = boardArrowStyle();
    const out = {};
    if (p.showPalaceAges) out.ages = [Z.annualAgesByPalace(chart), Z.xiaoxianAgesByPalace(chart)];
    if (p.showDirections) out.directions = PALACE_DIRECTIONS.slice();
    if (PR.selfHuaDisplayOf(p) === 'arrow' && window.ZiweiTools) {
      out.selfHua = window.ZiweiTools.selfHuaOf(chart);
      out.huaColors = {};
      PR.HUA_ORDER.forEach((h) => { out.huaColors[h] = PR.cssColor(st.colors[h]); });
    }
    return out;
  }

  /** 高解析長圖浮水印：姓名（有存檔且有名字時）與公曆生辰 */
  function shareWatermark() {
    const c = state.chart, s = savedEntry(), b = c.birthSolar;
    const p2 = (n) => String(n).padStart(2, '0');
    const name = s && String(s.name || '').trim();
    return (name ? name + '　' : '') + b.y + '-' + p2(b.m) + '-' + p2(b.d) + ' ' + p2(b.h) + ':' + p2(b.mi) + ' ' + c.gender;
  }

  function makeShareCanvas(template, privacy) {
    const tpl = template || 'classic';
    const W = tpl === 'classic' ? 1080 : 600;
    const cv = document.createElement('canvas');
    const built = window.ShareImage.buildOps(state.chart, state.ov, W, Z.ZHI, Object.assign({ template: tpl, privacy: !!privacy, notes: palaceNotes(), palette: sharePalette() }, tpl === 'classic' ? shareBoardExtras() : {}));
    cv.width = built.size.width;
    cv.height = built.size.height;
    const ctx = cv.getContext('2d');
    window.ShareImage.drawTo(ctx, built.ops);
    return cv;
  }

  function shareImage() {
    openShareModal();
  }

  function openShareModal() {
    if (!state.chart) return;
    let template = 'classic';
    let privacy = false;
    // 隱藏的圖層不進分享圖
    const shareStrokes = () => (state.anno && AN ? AN.visibleStrokes(state.anno.strokes, state.anno.layers) : []);
    let withAnno = !!(state.anno && state.anno.visible && shareStrokes().length);
    let withMark = false;
    const boardTpl = (t) => t === 'classic' || t === 'hires';

    function renderModal() {
      const annoCount = shareStrokes().length;
      const html = '<h2>📸 分享命盤圖片</h2>' +
        '<p class="meta">支援 6 款專屬海報版型（古典水墨、現代高雅、科技星空、紫微帝闕、青竹幽蘭、硃砂曜石）、經典全盤、四宮長圖與高解析長圖（全盤加整盤文字），支援隱私遮罩。</p>' +
        '<div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:10px;">' +
        '  <button type="button" class="cand' + (template === 'classic' ? ' cur' : '') + '" id="tplClassic" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">經典全盤</button>' +
        '  <button type="button" class="cand' + (template === 'ink' ? ' cur' : '') + '" id="tplInk" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">古典水墨</button>' +
        '  <button type="button" class="cand' + (template === 'modern' ? ' cur' : '') + '" id="tplModern" title="社群卡片" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">現代高雅</button>' +
        '  <button type="button" class="cand' + (template === 'starry' ? ' cur' : '') + '" id="tplStarry" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">科技星空</button>' +
        '  <button type="button" class="cand' + (template === 'royal' ? ' cur' : '') + '" id="tplRoyal" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">紫微帝闕</button>' +
        '  <button type="button" class="cand' + (template === 'bamboo' ? ' cur' : '') + '" id="tplBamboo" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">青竹幽蘭</button>' +
        '  <button type="button" class="cand' + (template === 'obsidian' ? ' cur' : '') + '" id="tplObsidian" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">硃砂曜石</button>' +
        '  <button type="button" class="cand' + (template === 'four' ? ' cur' : '') + '" id="tplFour" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">四宮長圖</button>' +
        '  <button type="button" class="cand' + (template === 'hires' ? ' cur' : '') + '" id="tplHires" title="高解析全盤＋整盤文字" style="flex:1 1 22%;padding:6px;font-size:calc(11px * var(--fs, 1));">高解析長圖</button>' +
        '</div>' +
        '<label style="display:flex;align-items:center;gap:6px;font-size:calc(12px * var(--fs, 1));cursor:pointer;margin-bottom:10px;">' +
        '  <input type="checkbox" id="sharePrivacyCheck"' + (privacy ? ' checked' : '') + '> <b>隱私遮罩</b>（姓名遮蔽為某君、生日去日月）' +
        '</label>' +
        (template === 'hires' ? '<label style="display:flex;align-items:center;gap:6px;font-size:calc(12px * var(--fs, 1));cursor:pointer;margin-bottom:10px;' + (privacy ? 'opacity:.5;' : '') + '">' +
          '  <input type="checkbox" id="shareMarkCheck"' + (withMark && !privacy ? ' checked' : '') + (privacy ? ' disabled' : '') + '> <b>加上姓名與生辰浮水印</b>' +
          (privacy ? '（隱私遮罩時不加）' : '（斜放淡字鋪滿全圖，看得出是誰的盤）') + '</label>' : '') +
        (boardTpl(template) && annoCount ? '<label style="display:flex;align-items:center;gap:6px;font-size:calc(12px * var(--fs, 1));cursor:pointer;margin-bottom:10px;">' +
          '  <input type="checkbox" id="shareAnnoCheck"' + (withAnno ? ' checked' : '') + '> <b>附上畫筆標註</b>（共 ' + annoCount + ' 筆）' +
          '</label>' : '') +
        // 隱私遮罩只處理姓名與生日，手寫筆跡原樣帶出去（同 App share-anno-privacy-hint）
        (boardTpl(template) && annoCount && privacy && withAnno ? '<p class="meta" id="shareAnnoPrivacyHint" style="color:#b35900;margin:-4px 0 10px;">' +
          '⚠ 隱私遮罩不會遮住手寫筆跡。筆跡裡如果寫了姓名、生日或其他私人資訊，請關掉「附上畫筆標註」。</p>' : '') +
        '<div style="max-height:48vh;overflow:auto;display:flex;justify-content:center;background:#1e1e24;padding:8px;border-radius:8px;margin-bottom:12px;">' +
        '  <canvas id="shareCanvas" style="max-width:100%;height:auto;box-shadow:0 4px 12px rgba(0,0,0,0.4);border-radius:4px;"></canvas>' +
        '</div>' +
        '<div style="display:flex;gap:8px;">' +
        '  <button type="button" class="go" id="shareExecuteBtn" style="flex:1;padding:10px;font-size:calc(13px * var(--fs, 1));font-weight:700;">📸 儲存／分享圖片</button>' +
        '  <button type="button" class="cand" id="shareDismissBtn" style="width:80px;padding:10px;font-size:calc(12px * var(--fs, 1));">關閉</button>' +
        '</div>';

      showSheet(html);

      const cv = $('shareCanvas');
      if (cv && window.ShareImage) {
        const W = template === 'hires' ? 1800 : (template === 'classic' ? 1080 : 600);
        const built = window.ShareImage.buildOps(state.chart, state.ov, W, Z.ZHI, {
          template,
          privacy,
          notes: palaceNotes(),
          palette: sharePalette(),
          annotations: (boardTpl(template) && withAnno) ? shareStrokes() : [],
          ...(boardTpl(template) ? shareBoardExtras() : {}),
          ...(template === 'hires' ? {
            lines: window.ZiweiChartText ? window.ZiweiChartText.longImageLines(currentChartText(false), privacy) : [],
            watermark: withMark && !privacy ? shareWatermark() : null,
          } : {}),
        });
        cv.width = built.size.width;
        cv.height = built.size.height;
        const ctx = cv.getContext('2d');
        window.ShareImage.drawTo(ctx, built.ops);
      }

      $('tplClassic').onclick = () => { template = 'classic'; renderModal(); };
      $('tplInk').onclick = () => { template = 'ink'; renderModal(); };
      $('tplModern').onclick = () => { template = 'modern'; renderModal(); };
      $('tplStarry').onclick = () => { template = 'starry'; renderModal(); };
      $('tplRoyal').onclick = () => { template = 'royal'; renderModal(); };
      $('tplBamboo').onclick = () => { template = 'bamboo'; renderModal(); };
      $('tplObsidian').onclick = () => { template = 'obsidian'; renderModal(); };
      $('tplFour').onclick = () => { template = 'four'; renderModal(); };
      $('tplHires').onclick = () => { template = 'hires'; renderModal(); };
      const mc = $('shareMarkCheck');
      if (mc) mc.onchange = () => { withMark = mc.checked; renderModal(); };

      const pc = $('sharePrivacyCheck');
      if (pc) {
        pc.onchange = () => {
          privacy = pc.checked;
          renderModal();
        };
      }
      const ac = $('shareAnnoCheck');
      if (ac) {
        ac.checked = withAnno;
        ac.onchange = () => {
          withAnno = ac.checked;
          renderModal();
        };
      }

      const ex = $('shareExecuteBtn');
      if (ex && cv) {
        ex.onclick = () => {
          const name = 'ziwei-' + template + '-' + (privacy ? 'anon' : $('date').value) + '.png';
          cv.toBlob(async (blob) => {
            if (!blob) return;
            const file = new File([blob], name, { type: 'image/png' });
            if (navigator.canShare && navigator.canShare({ files: [file] })) {
              try { await navigator.share({ files: [file], title: '紫微斗數命盤' }); return; } catch (_) {}
            }
            saveBlob(blob, name);
          }, 'image/png');
        };
      }

      const dm = $('shareDismissBtn');
      if (dm) dm.onclick = closeSheet;
    }

    renderModal();
  }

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

  // ---------------------------------------------------------- 完整備份：與 App 互通（tw.dageng.ziwei.backup）
  /** 本機所有使用者資料（Gemini 金鑰不在內） */

  // ---------------------------------------------------------- 每日運勢提醒（PWA：今日卡片＋.ics 行事曆）
  const DLY = window.ZiweiDaily;
  function dailyConf() {
    try { const v = JSON.parse(store('ziwei.daily') || '{}'); return v && typeof v === 'object' ? v : {}; } catch (e) { return {}; }
  }
  function setDailyConf(next) { store('ziwei.daily', JSON.stringify(next)); renderToday(); }
  const inputName = (i) => (i && i.name ? i.name : (i ? i.date + ' ' + i.gender : ''));

  /** 首頁「今日流日」卡片：選過提醒對象、且沒關掉才顯示 */
  function renderToday() {
    const box = $('today');
    if (!box || !DLY) return;
    const conf = dailyConf();
    if (!conf.input || conf.banner === false) { box.innerHTML = ''; return; }
    try {
      const c = chartOfInput(conf.input);
      const now = new Date();
      const b = DLY.brief(c, now.getFullYear(), now.getMonth() + 1, now.getDate());
      box.innerHTML = '<div class="todaycard" data-today="open"><b>' + escHtml(b.title) + '</b>' +
        '<small>' + escHtml(inputName(conf.input)) + '</small><div>' + escHtml(b.body).replace(/\n/g, '<br>') + '</div></div>';
      box.onclick = () => openDaily();
    } catch (e) { box.innerHTML = ''; }
  }

  function openDaily() {
    const conf = dailyConf();
    const two = (v) => String(v).padStart(2, '0');
    let hour = Number.isInteger(conf.hour) ? conf.hour : 7;
    let minute = Number.isInteger(conf.minute) ? conf.minute : 30;
    const render = () => {
      const c = dailyConf();
      const input = c.input || null;
      const cur = currentInput();
      const now = new Date();
      let list = [];
      try { if (input) list = DLY.briefs(chartOfInput(input), now.getFullYear(), now.getMonth() + 1, now.getDate(), 7); } catch (e) { list = []; }
      let html = '<h2>🔔 每日運勢提醒</h2>' +
        '<p class="meta">今日流日命宮、四化落宮與宜忌（與擇日同一套評分，僅供參考）。網頁版不能在背景定時通知，' +
        '可以匯出 .ics 行事曆檔，匯入手機行事曆後每天提醒；Android App 則有通知與桌面小工具。</p>' +
        '<p>提醒對象：<b>' + (input ? escHtml(inputName(input)) + '（' + escHtml(input.date + ' ' + input.time + ' ' + input.gender) + '）' : '尚未選擇') + '</b></p>' +
        '<div class="row"><button type="button" id="dlyUse">改用畫面上這張盤（' + escHtml(cur.date + ' ' + cur.time) + '）</button></div>' +
        '<label class="row"><input type="checkbox" id="dlyBanner"' + (c.banner === false ? '' : ' checked') + '> 首頁顯示今日卡片</label>' +
        '<div class="row">提醒時間 <input type="time" id="dlyTime" value="' + two(hour) + ':' + two(minute) + '"> ' +
        '<button type="button" id="dlyIcs"' + (input ? '' : ' disabled') + '>📅 匯出 30 天行事曆（.ics）</button></div>';
      if (list.length) {
        html += '<h3>未來 7 天</h3>' + list.map((b) => '<div class="rec dly-day" data-y="' + b.lunar.year + '" data-m="' + b.lunar.month + '" data-d="' + b.lunar.day +
          '" data-leap="' + (b.lunar.isLeap ? 1 : 0) + '" style="flex-direction:column;align-items:flex-start;cursor:pointer"><b>' + escHtml(b.title) + '</b>' +
          '<div style="font-size:12.5px">' + escHtml(b.body).replace(/\n/g, '<br>') + '</div></div>').join('') +
          '<p class="meta">點任一天可切到那天的流日盤（會換成提醒對象這張盤）。</p>';
      }
      showSheet(html);
      $('dlyUse').onclick = () => {
        const i = { ...currentInput() };
        const rec = history().find((h) => histKey(h) === histKey(i));
        if (rec && rec.name) i.name = rec.name;
        setDailyConf({ ...dailyConf(), input: i, hour, minute });
        render();
      };
      $('dlyBanner').onchange = () => { setDailyConf({ ...dailyConf(), banner: $('dlyBanner').checked }); };
      $('dlyTime').onchange = () => {
        const [h, mi] = ($('dlyTime').value || '07:30').split(':').map(Number);
        hour = h; minute = mi;
        setDailyConf({ ...dailyConf(), hour, minute });
      };
      $('dlyIcs').onclick = () => {
        const inp = dailyConf().input;
        if (!inp) return;
        const days = DLY.briefs(chartOfInput(inp), now.getFullYear(), now.getMonth() + 1, now.getDate(), 30);
        const uid = (inp.date + '-' + inp.time + '-' + inp.gender).replace(/[^0-9A-Za-z男女-]/g, '');
        const text = DLY.ics(days, { hour, minute, uidPrefix: uid, name: inputName(inp) });
        saveBlob(new Blob([text], { type: 'text/calendar' }), 'ziwei-daily-' + now.getFullYear() + two(now.getMonth() + 1) + two(now.getDate()) + '.ics');
      };
      document.querySelectorAll('.dly-day').forEach((el) => {
        el.onclick = () => {
          applyInput(dailyConf().input);
          $('year').value = el.dataset.y;
          submit();
          closeSheet();
          openFlow({ month: +el.dataset.m, leap: el.dataset.leap === '1', day: +el.dataset.d });
        };
      });
    };
    render();
  }

  // ---------------------------------------------------------- 命盤連結／QR code
  const LNK = window.ZiweiLink;
  function linkOfCurrent(withName) {
    const i = currentInput();
    const rec = history().find((h) => histKey(h) === histKey(i));
    const cp = window.ZiweiCities && i.place ? window.ZiweiCities.linkPlaceOf(i.place) : null;
    return {
      date: i.date, time: i.time, gender: i.gender,
      place: cp ? '' : (i.place || ''), customPlace: cp,
      ...(i.dstOverride != null && i.place ? { dstOverride: i.dstOverride } : {}),
      twinOrder: (i.twin || 1),
      school: LNK.schoolDiff(readSchoolStore()),
      name: withName && rec && rec.name ? rec.name : '',
      year: i.year ? Number(i.year) : null,
    };
  }
  function qrSvg(text) {
    if (typeof window.qrcode !== 'function') return '';
    const q = window.qrcode(0, 'M');
    q.addData(text);
    q.make();
    return q.createSvgTag({ cellSize: 4, margin: 4, scalable: true });
  }
  function openLink() {
    let withName = false;
    let forApp = false;
    const cur = currentInput();
    const rec = history().find((h) => histKey(h) === histKey(cur));
    const hasName = !!(rec && rec.name);
    const render = () => {
      const l = linkOfCurrent(withName);
      const loc = globalThis.location;
      const base = forApp || !loc ? LNK.APP_BASE : loc.href.split('#')[0];
      const url = LNK.link(l, base);
      showSheet('<h2>🔗 命盤連結／QR code</h2>' +
        '<p class="meta">連結裡有出生年月日時、性別、出生地與門派設定；對方用網頁版或 App 打開就會排出同一張盤。</p>' +
        '<div class="qrbox">' + qrSvg(url) + '</div>' +
        '<p style="word-break:break-all;font-size:11px"><code id="lnkUrl">' + escHtml(url) + '</code></p>' +
        (hasName ? '<label class="row"><input type="checkbox" id="lnkName"' + (withName ? ' checked' : '') + '> 附上姓名（預設不附）</label>' : '') +
        '<label class="row"><input type="checkbox" id="lnkApp"' + (forApp ? ' checked' : '') + '> 給 App 開啟（ziwei:// 連結，對方要裝 Android／iOS App）</label>' +
        '<div class="row"><button type="button" id="lnkCopy">複製連結</button>' +
        (navigator.share ? '<button type="button" id="lnkShare">分享</button>' : '') + '</div>' +
        '<h3>打開別人給的命盤連結</h3><textarea id="lnkPaste" rows="2" style="width:100%" placeholder="貼上連結或命盤代碼"></textarea>' +
        '<div class="row"><button type="button" id="lnkOpen">開啟</button></div>');
      if ($('lnkName')) $('lnkName').onchange = () => { withName = $('lnkName').checked; render(); };
      $('lnkApp').onchange = () => { forApp = $('lnkApp').checked; render(); };
      $('lnkCopy').onclick = () => {
        const done = () => { $('lnkCopy').textContent = '已複製'; };
        if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(url).then(done, () => {});
      };
      if ($('lnkShare')) $('lnkShare').onclick = () => navigator.share({ title: '紫微命盤', text: '紫微命盤', url }).catch(() => {});
      $('lnkOpen').onclick = () => { const t = $('lnkPaste').value; closeSheet(); openChartLink(t); };
    };
    render();
  }

  /** 收到命盤連結：顯示內容確認後排盤 */
  function openChartLink(text) {
    let l;
    try { l = LNK.parse(text); } catch (e) { $('hint').textContent = e.message; return false; }
    const placeOk = !!(l.place && X.PLACES[l.place]);
    const zonePlace = l.customPlace && window.ZiweiCities ? window.ZiweiCities.placeKeyFor(l.customPlace) : '';
    const placeText = l.customPlace ? l.customPlace.name + (zonePlace ? '' : '（網頁版沒有這個地點，改為不校正）')
      : (l.place ? (placeOk ? l.place : l.place + '（清單中沒有這個地點，改為不校正）') : '不校正');
    const sch = Object.values(l.school);
    showSheet('<h2>收到命盤連結</h2>' +
      (l.name ? '<p>姓名：' + escHtml(l.name) + '</p>' : '') +
      '<p>生日：' + escHtml(l.date + ' ' + l.time + ' ' + l.gender) + (l.twinOrder === 2 ? '（次胎）' : l.twinOrder >= 3 ? '（第 ' + l.twinOrder + ' 胎・原盤' + LNK.fullSchool(l).multipleBirthPalace + '立極）' : '') + '</p>' +
      '<p>出生地：' + escHtml(placeText) + '</p><p>門派：' + escHtml(sch.length ? sch.join('、') : '預設') + '</p>' +
      (l.year ? '<p>流年：' + l.year + '</p>' : '') +
      '<div class="row"><button type="button" id="lnkGo" class="go">排盤</button><button type="button" id="lnkGoSave">排盤並儲存</button></div>');
    const go = (save) => {
      const full = LNK.fullSchool(l);
      const i = { date: l.date, time: l.time, gender: l.gender, year: l.year || $('year').value,
        place: placeOk ? l.place : (zonePlace || ''),
        ...(l.dstOverride != null ? { dstOverride: l.dstOverride } : {}),
        ...full, twin: l.twinOrder };
      closeSheet();
      $('geng').value = full.geng;
      applyInput(i);
      if (save) {
        remember({ ...currentInput(), ...(l.name ? { name: l.name } : {}) });
        openSave();
      }
    };
    $('lnkGo').onclick = () => go(false);
    $('lnkGoSave').onclick = () => go(true);
    return true;
  }

  function snapshot() {
    const extra = readAppExtra();
    extra.settings = {
      ...(extra.settings || {}),
      showXiaoxian: !!state.showXiaoxian,
      fullLayers: !!state.fullLayers,
    };
    return {
      history: history(),
      categories: jsonList('ziwei.categories'),
      divinations: jsonList('ziwei.divinations'),
      divCats: jsonList('ziwei.divCats'),
      divGroups: jsonList('ziwei.divGroups'),
      learning: learning(),
      prefs: prefs(),
      school: readSchoolStore(),
      labelLayers: labelLayers(),
      showShensha: state.showShensha !== false,
      showGods: !!state.showGods,
      extra,
    };
  }

  function applySnapshot(s) {
    const nextSchool = Z.schoolFrom(s.school);
    const values = {};
    for (const k of ['history', 'categories', 'divinations', 'divCats', 'divGroups']) values['ziwei.' + k] = JSON.stringify(s[k]);
    for (const k of ['learning', 'prefs']) values['ziwei.' + k] = JSON.stringify(s[k] || {});
    values['ziwei.appExtra'] = JSON.stringify(s.extra || {});
    Object.keys(SCHOOL_STORE_KEYS).forEach((k) => { values[SCHOOL_STORE_KEYS[k]] = String(nextSchool[k]); });
    values['ziwei.labelLayers'] = String(s.labelLayers);
    values['ziwei.showShensha'] = String(s.showShensha);
    values['ziwei.showGods'] = String(s.showGods);
    const extraSt = (s.extra && s.extra.settings) || {};
    if (typeof extraSt.showXiaoxian === 'boolean') {
      state.showXiaoxian = extraSt.showXiaoxian;
      values['ziwei.showXiaoxian'] = String(state.showXiaoxian);
    }
    if (typeof extraSt.fullLayers === 'boolean') {
      state.fullLayers = extraSt.fullLayers;
      values['ziwei.fullLayers'] = String(state.fullLayers);
    }
    disk.batch(values);
    $('geng').value = nextSchool.geng;
    state.labelLayers = s.labelLayers;
    state.showShensha = s.showShensha;
    state.showGods = s.showGods;
    applyPrefs();
    submit();
  }

  function exportBackup() {
    const data = window.ZiweiBackup.toBackup(snapshot());
    const d = new Date();
    saveBlob(new Blob([JSON.stringify(data, null, 1)], { type: 'application/json' }),
      'ziwei-backup-' + d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + '.json');
    const P = window.ZiweiPersonal || require('./personal_data.js');
    let meta = {}; try { meta = JSON.parse(store('ziwei.backupState') || '{}'); } catch (_) {}
    store('ziwei.backupState', JSON.stringify(P.mark(data.data, meta, 'exported')));
    personal().reminder();
    $('hint').textContent = '已匯出完整備份：命盤 ' + data.data.records.length + ' 張、占卦 ' + data.data.divinations.length +
      ' 筆（不含 AI 服務金鑰）。可在 App 或 PWA 還原。';
  }

  /** 還原預覽：筆數與兩個選項，確認後才合併 */
  function openRestore(inc) {
    const B2 = window.ZiweiBackup;
    const opts = state.restoreOpts || (state.restoreOpts = { overwrite: false, restoreSettings: true });
    const s = B2.summary(snapshot(), inc);
    const chk = (k, label) => '<button type="button" class="pchip' + (opts[k] ? ' on' : '') + '" data-act="rsOpt" data-v="' + k + '">' +
      (opts[k] ? '☑ ' : '☐ ') + label + '</button>';
    showSheet('<h2>還原預覽</h2>' + (inc.createdAt ? '<p class="meta">備份時間 ' + escHtml(fmtTime(inc.createdAt)) + '</p>' : '') +
      '<p class="mean">命盤 ' + s.records + ' 張，其中與本機同一張盤 ' + s.duplicates + ' 張；占卦紀錄 ' + s.divinations + ' 筆、學習紀錄 ' + s.learning + ' 筆' +
      '；事件 ' + inc.events.length + ' 筆、AI 快照 ' + inc.snapshots.length + ' 筆、回收與復原紀錄 ' + inc.recovery.length + ' 筆、回驗待辦 ' + inc.followups.length + ' 筆' +
      '；合盤對象 ' + inc.partners.length + ' 筆、自訂出生地 ' + inc.places.length + ' 筆、定盤評估 ' + inc.assessments.length + ' 筆' +
      '。現有資料會保留並合併。</p><div class="dsrow">' + chk('overwrite', '以備份更新同一張盤的資料') + chk('restoreSettings', '還原設定（門派、顯示設定、宮名、中宮）') + '</div>' +
      '<button type="button" class="go" data-act="rsGo">確認合併還原</button>');
    state.sheetAct = (d) => {
      if (d.act === 'rsOpt') { opts[d.v] = !opts[d.v]; openRestore(inc); return; }
      if (d.act !== 'rsGo') return;
      const next = B2.merge(snapshot(), inc, opts);
      applySnapshot(next);
      state.sheetAct = null;
      closeSheet();
      $('hint').textContent = '還原完成，目前共有 ' + next.history.filter((i) => i.saved).length + ' 張已存命盤';
    };
  }

  function openEncryptedBackupSheet() {
    const C0 = window.ZiweiBackupCrypto || (typeof require === 'function' ? require('./backup_crypto.js') : null);
    const minLen = (C0 && C0.MIN_PASSWORD_LENGTH) || 8;
    showSheet('<h2>密碼加密備份</h2>' +
      '<p class="meta">以 AES-256-GCM + PBKDF2-SHA256 加密完整備份，App 與 PWA 皆可解密還原。忘記密碼將無法還原，系統不會保存備份密碼。</p>' +
      '<div class="synform"><input id="encPass" type="password" placeholder="設定備份密碼（至少 ' + minLen + ' 字元）"><input id="encPass2" type="password" placeholder="再次輸入密碼"></div>' +
      '<p id="encErr" class="warn"></p>' +
      '<button type="button" class="go" data-act="encExportGo">確認加密並匯出</button>');
    state.sheetAct = async (d) => {
      if (d.act !== 'encExportGo') return;
      const C = window.ZiweiBackupCrypto || (typeof require === 'function' ? require('./backup_crypto.js') : null);
      const minP = (C && C.MIN_PASSWORD_LENGTH) || 8;
      const errEl = $('encErr');
      const pass = ($('encPass') && $('encPass').value) || '';
      const pass2 = ($('encPass2') && $('encPass2').value) || '';
      if (pass.length < minP) { if (errEl) errEl.textContent = '請輸入至少 ' + minP + ' 個字元的備份密碼'; return; }
      if (pass !== pass2) { if (errEl) errEl.textContent = '兩次輸入的密碼不一致'; return; }
      if (!C) { if (errEl) errEl.textContent = '加密模組尚未載入'; return; }
      try {
        if (errEl) errEl.textContent = '正在加密備份…';
        const data = window.ZiweiBackup.toBackup(snapshot());
        const encrypted = await C.encryptBackup(JSON.stringify(data, null, 1), pass);
        const now = new Date();
        saveBlob(new Blob([encrypted], { type: 'application/json' }),
          'ziwei-backup-' + now.getFullYear() + '-' + pad(now.getMonth() + 1) + '-' + pad(now.getDate()) + '-encrypted.json');
        const P = window.ZiweiPersonal || require('./personal_data.js');
        let meta = {}; try { meta = JSON.parse(store('ziwei.backupState') || '{}'); } catch (_) {}
        store('ziwei.backupState', JSON.stringify(P.mark(data.data, meta, 'exported')));
        personal().reminder();
        state.sheetAct = null;
        closeSheet();
        $('hint').textContent = '已匯出密碼加密備份（AES-256）：命盤 ' + data.data.records.length + ' 張、占卦 ' + data.data.divinations.length + ' 筆（不含 AI 服務金鑰）。可在 App 或 PWA 解密還原。';
      } catch (e) {
        if (errEl) errEl.textContent = '無法加密備份：' + (e && e.message ? e.message : e);
      }
    };
  }

  function openDecryptSheet(encryptedText, errorMsg) {
    showSheet('<h2>輸入加密備份密碼</h2>' +
      '<p class="meta">偵測到密碼加密備份，請輸入匯出時設定的密碼以解密並預覽還原。</p>' +
      '<div class="synform"><input id="decPass" type="password" placeholder="輸入備份密碼"></div>' +
      '<p id="decErr" class="warn">' + escHtml(errorMsg || '') + '</p>' +
      '<button type="button" class="go" data-act="decImportGo">解密並預覽</button>');
    state.sheetAct = async (d) => {
      if (d.act !== 'decImportGo') return;
      const C = window.ZiweiBackupCrypto || (typeof require === 'function' ? require('./backup_crypto.js') : null);
      const errEl = $('decErr');
      const pass = ($('decPass') && $('decPass').value) || '';
      if (!pass) { if (errEl) errEl.textContent = '請輸入備份密碼'; return; }
      if (!C) { if (errEl) errEl.textContent = '加密模組尚未載入'; return; }
      try {
        if (errEl) errEl.textContent = '正在解密…';
        const plain = await C.decryptBackup(encryptedText, pass);
        const r = window.ZiweiBackup.parseBackup(plain);
        if (r.kind === 'single') { state.sheetAct = null; closeSheet(); applyInput(r.input); }
        else openRestore(r);
      } catch (e) {
        const msg = e && e.message ? e.message : String(e);
        if (e && (e.kind === 'wrongPassword' || e.kind === 'invalidPassword')) {
          if (errEl) errEl.textContent = msg + '，請再試一次';
        } else {
          state.sheetAct = null;
          closeSheet();
          $('hint').textContent = '備份無法還原，原有資料保留：' + msg;
        }
      }
    };
  }

  /** 匯入：完整備份（App 或 PWA，含密碼加密備份）先預覽；舊版單張命盤 JSON 直接排盤 */
  function importText(text) {
    try {
      const C = window.ZiweiBackupCrypto || (typeof require === 'function' ? require('./backup_crypto.js') : null);
      if (C && C.isEncrypted(text)) {
        openDecryptSheet(text);
        return;
      }
      const r = window.ZiweiBackup.parseBackup(text);
      if (r.kind === 'single') applyInput(r.input);
      else openRestore(r);
    } catch (e) {
      $('hint').textContent = '備份無法還原，原有資料保留：' + (e && e.message ? e.message : e);
    }
  }

  function importJson(file) {
    const reader = new FileReader();
    reader.onload = () => importText(String(reader.result));
    reader.readAsText(file);
  }

  if (typeof document !== 'undefined') {
    // 先從 IndexedDB 還原（純 IDB 模式時 localStorage 是空的），再開始讀取與排盤。
    // 沒有 IndexedDB 的環境直接同步啟動，Node 測試與舊瀏覽器行為不變。
    const start = () => {
      if (typeof globalThis.indexedDB === 'undefined') { boot(); return; }
      disk.hydrate().catch(() => {}).then(boot);
    };
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
    else start();
  }

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { reading, combosFor, makeShareCanvas, currentInput };
  }
}());
