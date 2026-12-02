/* 合盤與關係擴充（規劃：docs/新功能規劃_合盤與關係_2026-11-27.md；與 App flutter_app/lib/relation.dart 逐欄相同）
   宮位飛入：任一人的任一宮（本命／大限／流年）或生年（太歲入卦），先看地支落對方哪一宮，再看宮干四化飛入對方盤（含忌沖）。
   依據：簡少年 Ch21（合盤順序年→月→日→時、先帶生肖再帶天干）、大耕進階班 p16（對方本命／運限命宮、夫妻宮與命主的連結）。
   第二批（0.58.0）：互動判斷（四化、宮干祿存羊陀、魁鉞貴人與目標宮的入沖照暗合三合夾，加目標宮底子）、官非與小人提醒、
   緣分判斷（吳明光第 21、25 節）、關係類型細節檢查（大耕進階班）、命宮三方星系格與性格五軸。
   瀏覽器：window.ZiweiRelation（需在 extra.js、shensha.js、tools.js、relations.js 之後載入）；
   node：module.exports(Z, X[, deps])（deps 可給 { T: tools, Rl: relations }，沒給就 require）。 */
(function (root) {
  'use strict';

  const HUA = ['祿', '權', '科', '忌'];
  const LAYERS = ['本命', '大限', '流年'];

  /** 關係類型：看重的宮位與「期待宮」（星系對照用）；順序即畫面上的順序 */
  const RELATION_TYPES = [
    { id: 'general', label: '一般', palaces: ['命宮', '夫妻', '財帛', '官祿'], expect: '', source: '現行合盤看重宮位', sources: ['生年', '命宮'] },
    { id: 'partner', label: '伴侶', palaces: ['命宮', '夫妻', '子女'], expect: '夫妻', source: '吳明光第 21 節；大耕進階班 p16', sources: ['生年', '命宮', '夫妻'] },
    { id: 'business', label: '合夥／金錢往來', palaces: ['命宮', '財帛', '官祿', '田宅', '福德'], expect: '交友', source: '吳明光第 25 節；大耕進階班 p28、p41、p42', sources: ['生年', '命宮', '財帛', '官祿'] },
    { id: 'boss', label: '上司', palaces: ['官祿', '父母'], expect: '父母', source: '大耕進階班 p29', sources: ['生年', '命宮', '官祿'] },
    { id: 'colleague', label: '同事／下屬／客戶', palaces: ['交友', '官祿'], expect: '交友', source: '大耕進階班 p29–30、p57', sources: ['生年', '命宮', '官祿', '交友'] },
    { id: 'friend', label: '朋友', palaces: ['交友', '遷移'], expect: '交友', source: '大耕進階班 p57', sources: ['生年', '命宮', '交友'] },
    { id: 'sibling', label: '手足', palaces: ['兄弟', '田宅'], expect: '兄弟', source: '大耕進階班 p59', sources: ['生年', '命宮', '兄弟'] },
    { id: 'child', label: '子女', palaces: ['子女', '田宅'], expect: '子女', source: '大耕進階班 p50（子田線、親子關係與孩子性格）、p54–55（小孩命盤、本命子女宮、太歲入卦）', sources: ['生年', '命宮'] },
    { id: 'parent', label: '父母', palaces: ['父母', '兄弟', '田宅'], expect: '父母', source: '大耕入門班 p16（父母宮＝父親與上位者、兄弟宮＝母親、田宅宮＝家人關係）、進階班 p58–59', sources: ['生年', '命宮'] },
  ];
  /** 方向不對稱的類型反過來看：對方是我的上司＝我是對方的下屬；子女↔父母 */
  const INVERSE_TYPE = { boss: 'colleague', child: 'parent', parent: 'child' };
  const inverseType = (id) => INVERSE_TYPE[id] || id;

  // ---- 性格五軸（大耕入門班 p38–55 星性關鍵詞；程式整理，非老師定義）
  const TRAIT_AXES = [
    { id: 'pace', label: '行動節奏', neg: '慢', pos: '快' },
    { id: 'lead', label: '主導性', neg: '配合', pos: '主導' },
    { id: 'mind', label: '決策方式', neg: '重感受', pos: '重分析' },
    { id: 'change', label: '變動', neg: '求穩', pos: '求變' },
    { id: 'express', label: '表達', neg: '內斂', pos: '外放' },
  ];
  const STAR_TRAITS = {
    紫微: [0, 2, 0, 0, 1], 天機: [1, 0, 2, 1, 0], 太陽: [1, 2, 0, 0, 2], 武曲: [1, 1, 1, -1, -1],
    天同: [-2, -1, -1, -1, 1], 廉貞: [1, 1, 1, 0, 1], 天府: [-1, 1, 1, -2, 0], 太陰: [-1, -1, -2, -1, -1],
    貪狼: [1, 0, -1, 1, 2], 巨門: [0, 0, 2, 0, 1], 天相: [0, -2, 0, -1, 0], 天梁: [-1, 1, 1, -1, 1],
    七殺: [2, 1, 0, 1, -1], 破軍: [2, 1, -1, 2, 1],
  };
  const TRAIT_TIPS = {
    pace: '一方想馬上動、一方要想清楚再動。重要決定先約好「最晚哪天決定」。',
    lead: '一主一從時，主導的一方記得先問意見。',
    leadBoth: '兩人都很強，先分好各自負責的範圍，避免爭主控權。',
    mind: '一方講道理、一方講感受。起爭執時先處理情緒，再談對錯。',
    change: '一方想換想試、一方想守。換工作、搬家、投資這類大事，先約好試行期和停損點。',
    express: '一方說得多、一方放心裡。外放的一方多問，內斂的一方可以用文字，或約固定的時間說。',
  };
  const PREMISE = '合盤前提：彼此有密切互動才成立（簡少年 Ch21、吳明光第 21 與 25 節）。關係類型照實際的互動來選，不照名義上的稱呼（大耕進階班 p13、p57）。';
  /** 四捨五入到 0.1／0.01（正負對稱，兩端一致；不出現 -0） */
  const r1 = (x) => { const v = (x < 0 ? -1 : 1) * Math.round(Math.abs(x) * 10) / 10; return v === 0 ? 0 : v; };
  const r2 = (x) => { const v = (x < 0 ? -1 : 1) * Math.round(Math.abs(x) * 100) / 100; return v === 0 ? 0 : v; };

  // ---- 互動判斷
  // 權重以祿、忌為主（程式整理）：化忌比化祿重，讓正負項目大致平衡（正 4.0：祿1 權0.5 科0.5 祿存1 魁0.5 鉞0.5；負 3.5：忌1.5 羊0.5 陀0.5）
  const POLAR = { 祿: 1, 權: 0.5, 科: 0.5, 忌: -1.5 };
  const FLOW_ITEMS = [['祿存', '祿', 1], ['擎羊', '羊', -0.5], ['陀羅', '陀', -0.5], ['天魁', '魁', 0.5], ['天鉞', '鉞', 0.5]];
  // 小人提醒只用在工作與一般人際（大耕進階班 p28：先假設父母、孩子不是工作上的小人）
  const XIAOREN_TYPES = ['general', 'business', 'boss', 'colleague', 'friend'];
  const LINES = [['命遷', '命宮', '遷移'], ['兄僕', '兄弟', '交友'], ['夫官', '夫妻', '官祿'], ['財福', '財帛', '福德'], ['子田', '子女', '田宅']];
  const BAD = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
  // 官非（規劃文件 6.2.2）：大耕初階班 p90「廉貞、天相、破軍三顆星曜都有官非屬性」；簡少年天刑；吳明光第 19 節官非四化
  const GUANFEI_JI = { 廉貞: '外來', 巨門: '自己引起', 天相: '組合', 文昌: '組合' };
  const GUANFEI_STARS = ['廉貞', '天相', '破軍', '天刑'];
  // 小人（大耕進階班 p28；吳明光第 4、8、18、19 節；簡少年 ch1-6、ch7-8）
  const XIAOREN_JI = {
    太陽: '人際出錯、被騙，男性較容易是小人（吳明光第 19 節）',
    文曲: '被騙、身邊多小人、口頭跳票（吳明光第 19 節）',
    巨門: '背面衝擊、人事問題（簡少年 ch7-8 p115）',
  };
  const XIAOREN_STAR_LINES = [
    ['交友', '陀羅', '遇到有問題的朋友、被朋友背叛（簡少年 ch1-6 p725）'],
    ['交友', '鈴星', '朋友心機重、記仇，小人落交友（吳明光第 4 節）'],
    ['交友', '地空', '朋友下屬無助力，注意暗中的小人（吳明光第 4 節）'],
    ['交友', '巨門', '小人多、嚼舌根（吳明光第 8 節）'],
    ['遷移', '巨門', '出外易遇小人、口舌是非（吳明光第 8 節）'],
  ];
  const YINSHA_NOTE = '陰煞：傳統為小人暗害；偏向靈性、業力上的欠債關係所引發（使用者補充）';
  const PEACH_ACTIVE = ['貪狼', '破軍', '廉貞'], PEACH_PASSIVE = ['太陰', '天相', '天同'];
  const GUKE = ['紫微', '破軍', '七殺', '武曲', '天機', '巨門'];
  const WEALTH = ['武曲', '太陰', '天府'];
  const ZODIAC = '鼠牛虎兔龍蛇馬羊猴雞狗豬';
  const WEALTH_PALACES = ['命宮', '財帛', '福德', '田宅'];

  /** 紀錄「關係」欄位的關鍵字 → 類型（依序比對，先比對到的為準） */
  const TYPE_KEYWORDS = [
    ['partner', ['配偶', '老公', '老婆', '先生', '太太', '男友', '女友', '男朋友', '女朋友', '伴侶', '對象', '另一半', '丈夫', '妻子']],
    ['business', ['合夥', '股東', '投資']],
    ['boss', ['主管', '老闆', '上司', '長官']],
    ['colleague', ['同事', '下屬', '部屬', '客戶', '員工']],
    ['child', ['兒子', '女兒', '孩子', '小孩', '子女']],
    ['parent', ['爸', '媽', '父', '母']],
    ['sibling', ['哥', '弟', '姊', '姐', '妹', '兄', '手足']],
    ['friend', ['朋友', '同學', '好友']],
  ];

  /** 跨端一致的成員鍵：紀錄有 id 用 id，否則用生日｜時間｜性別 */
  function memberKey(rec) {
    if (!rec) return '';
    return rec.id ? String(rec.id) : [rec.date || '', rec.time || '', rec.gender || ''].join('|');
  }

  function typeOf(id) {
    return RELATION_TYPES.find((t) => t.id === id) || RELATION_TYPES[0];
  }

  /** 依紀錄的關係文字（或紀錄物件）猜類型；猜不到回 general */
  function relationTypeOf(rec) {
    const text = typeof rec === 'string' ? rec : String((rec && rec.relationship) || '');
    if (!text.trim()) return 'general';
    for (const [id, words] of TYPE_KEYWORDS) if (words.some((w) => text.includes(w))) return id;
    return 'general';
  }

  function make(Z, X, deps) {
    const dp = deps || {};
    const req = (name) => (typeof require === 'function' ? require(name) : null);
    const T = dp.T || root.ZiweiTools || req('./tools.js');
    const Rl = dp.Rl || root.ZiweiRelations || req('./relations.js');
    const MAIN = new Set(Z.MAIN_STARS);
    const mainsAt = (c, i) => c.palaces[i].stars.filter((s) => MAIN.has(s));
    const starIndex = (c, star) => c.palaces.findIndex((p) => p.stars.includes(star));

    /** 一顆化星落在 dst 盤的哪裡；key：命中看重宮位（忌另看沖的宮） */
    function hitOf(dst, hua, star, keySet) {
      const to = starIndex(dst, star);
      const toPalace = to >= 0 ? dst.palaces[to].name : '';
      const clash = hua === '忌' && to >= 0 ? Z.opposite(to) : -1;
      const clashPalace = clash >= 0 ? dst.palaces[clash].name : '';
      const key = !!toPalace && (keySet.has(toPalace) || (!!clashPalace && keySet.has(clashPalace)));
      return { hua, star, to, toPalace, clash, clashPalace, key };
    }
    const hitsOf = (dst, stars, keySet) => HUA.map((h, i) => hitOf(dst, h, stars[i], keySet));

    function resultOf(source, dst, keySet, stars, periodSihua) {
      const land = source.index;
      return {
        source,
        land,
        landPalace: dst.palaces[land].name,
        landStars: mainsAt(dst, land),
        landKey: keySet.has(dst.palaces[land].name),
        hits: hitsOf(dst, stars, keySet),
        periodHits: periodSihua ? HUA.map((h) => hitOf(dst, h, periodSihua[h], keySet)) : [],
      };
    }

    function safeOverlay(c, year) {
      if (year == null || year < c.lunar.year) return null;
      try { return Z.overlay(c, year); } catch (e) { return null; }
    }

    /** src 的某宮（某層）飛入 dst。opts：{ palace='命宮', layer='本命', year, type='general' }；運限層該年不存在回傳 null */
    function crossFrom(src, dst, opts) {
      const o = opts || {};
      const palace = o.palace || '命宮';
      const layer = o.layer || '本命';
      const keySet = new Set(typeOf(o.type).palaces);
      let index = -1, period = null;
      if (layer === '本命') {
        index = src.palaces.findIndex((p) => p.name === palace);
      } else {
        const ov = safeOverlay(src, o.year);
        if (!ov) return null;
        period = layer === '大限' ? ov.decade : ov.annual;
        for (let i = 0; i < 12; i++) if (period.names[i] === palace) index = i;
      }
      if (index < 0) return null;
      const p = src.palaces[index];
      const gan = Z.GAN.indexOf(p.gan);
      const stars = Z.sihuaQuad(gan, src.school || src.geng);
      const source = { kind: 'palace', layer, palace, natalPalace: p.name, index, level: '', gan: p.gan, zhi: p.zhi, year: layer === '本命' ? null : o.year };
      // 流年另列流年干四化（大限四化即大限命宮宮干，與宮干四化重複，不另列）
      return resultOf(source, dst, keySet, stars, layer === '流年' ? period.sihua : null);
    }

    /** src 的生年（太歲入卦，年→月→日→時取第一個不同的柱）飛入 dst */
    function taisuiInto(src, dst, opts) {
      const o = opts || {};
      const keySet = new Set(typeOf(o.type).palaces);
      const s = X.synastry(dst, dst.birthSolar, src, src.birthSolar);
      const index = Z.ZHI.indexOf(s.zhi);
      const stars = s.sihua.map((x) => x[1]);
      const source = { kind: 'taisui', layer: '本命', palace: '', natalPalace: '', index, level: s.level, gan: s.gan, zhi: s.zhi, year: null };
      return resultOf(source, dst, keySet, stars, null);
    }

    /** 來源：'生年' 為太歲入卦，其餘為宮名 */
    function crossAny(src, dst, opts) {
      const o = opts || {};
      return o.palace === '生年' ? taisuiInto(src, dst, o) : crossFrom(src, dst, o);
    }

    /** 一對多：targets [{ id, label, chart, type? }]；每位對象依自己的關係類型（沒給就用 opts.type）判斷看重宮位 */
    function crossTable(src, targets, opts) {
      const o = opts || {};
      return (targets || []).map((t) => {
        const type = t.type || o.type || 'general';
        return { id: t.id, label: t.label, type, result: crossAny(src, t.chart, Object.assign({}, o, { type })) };
      });
    }

    /** 反查：members [{ id, label, chart }] 中，誰的生年或哪一宮的化星進入（或忌沖）target 的某宮。
        opts：{ huas=['祿','忌'], layer='本命', year }；結果依成員順序、來源（生年、命宮…父母）、祿權科忌排序 */
    function incoming(members, targetId, palace, opts) {
      const o = opts || {};
      const huas = new Set(o.huas || ['祿', '忌']);
      const layer = o.layer || '本命';
      const target = (members || []).find((m) => m.id === targetId);
      if (!target) return [];
      const out = [];
      const take = (m, r) => {
        if (!r) return;
        r.hits.forEach((h) => {
          if (!huas.has(h.hua)) return;
          const via = h.toPalace === palace ? 'in' : (h.hua === '忌' && h.clashPalace === palace ? 'clash' : '');
          if (via) out.push({ id: m.id, label: m.label, source: r.source, hit: h, via });
        });
      };
      members.forEach((m) => {
        if (m.id === targetId) return;
        take(m, taisuiInto(m.chart, target.chart));
        Z.PALACE_NAMES.forEach((pName) => take(m, crossFrom(m.chart, target.chart, { palace: pName, layer, year: o.year })));
      });
      return out;
    }

    /** 人物入盤：others [{ id, label, chart }] 依太歲入卦落在 center 盤 */
    function peopleOnBoard(center, others, opts) {
      const o = opts || {};
      return (others || []).map((m) => ({ id: m.id, label: m.label, result: taisuiInto(m.chart, center, { type: m.type || o.type }) }));
    }

    /** CrossResult → 盤面標記（畫在 dst 盤上）：地支落點、四化落點、忌沖 */
    function marksOf(result, who) {
      if (!result) return [];
      const w = who || '';
      const out = [{ index: result.land, kind: 'land', text: w, hua: '', who: w }];
      result.hits.forEach((h) => {
        if (h.to < 0) return;
        out.push({ index: h.to, kind: 'hua', text: h.hua, hua: h.hua, who: w });
        if (h.clash >= 0) out.push({ index: h.clash, kind: 'clash', text: '沖', hua: '忌', who: w });
      });
      return out;
    }

    /** 人物入盤的標記：每人一個 person 標記（依成員順序） */
    function personMarks(people) {
      return (people || []).map((p) => ({ index: p.result.land, kind: 'person', text: p.label, hua: '', who: p.id }));
    }


    // ================================================================ 第二批
    const idxOf = (c, name) => c.palaces.findIndex((p) => p.name === name);
    const mainsOrBorrow = (c, i) => {
      const own = mainsAt(c, i);
      return own.length ? [own, false] : [mainsAt(c, Z.opposite(i)), true];
    };
    const natalQuad = (c) => Z.sihuaQuad(c.yearGan, c.school || c.geng);
    /** 陰煞位置（同 shensha.js：依生月） */
    const yinShaOf = (c) => [2, 0, 10, 8, 6, 4][(c.month - 1) % 6];
    /** 來源說明（不套宮名稱呼；畫面上的版本見 app.js flySourceText） */
    function sourceLabel(s) {
      if (s.kind === 'taisui') return '生年（' + s.level + '柱 ' + s.gan + s.zhi + '）';
      if (s.layer === '本命') return '本命' + s.palace + '（' + s.gan + s.zhi + '）';
      return (s.year || '') + s.layer + s.palace + '（' + s.gan + s.zhi + '）';
    }

    // ---- 星系格與性格五軸
    const mingSystem = (c) => X.mingSystem(c);
    function traitProfile(c) {
      const parts = [['命宮', c.mingIndex, 2], ['福德', idxOf(c, '福德'), 1]];
      if (c.shenIndex !== c.mingIndex) parts.push(['身宮', c.shenIndex, 1]);
      const sum = [0, 0, 0, 0, 0];
      let w = 0;
      const basis = [];
      parts.forEach(([label, i, wt]) => {
        const [stars, borrowed] = mainsOrBorrow(c, i);
        if (!stars.length) return;
        const v = [0, 0, 0, 0, 0];
        stars.forEach((st) => STAR_TRAITS[st].forEach((x, k) => { v[k] += x / stars.length; }));
        v.forEach((x, k) => { sum[k] += x * wt; });
        w += wt;
        basis.push(label + ' ' + (borrowed ? '借 ' : '') + stars.join('') + '（×' + wt + '）');
      });
      const values = {};
      TRAIT_AXES.forEach((a, k) => { values[a.id] = w ? r1(sum[k] / w) : 0; });
      return { values, basis, system: mingSystem(c).name };
    }
    function traitCompare(a, b) {
      const pa = traitProfile(a), pb = traitProfile(b);
      const diffs = TRAIT_AXES.map((ax) => {
        const va = pa.values[ax.id], vb = pb.values[ax.id];
        const gap = r1(Math.abs(va - vb));
        let level, tip = '';
        if (ax.id === 'lead' && va >= 1.5 && vb >= 1.5) { level = '都很強'; tip = TRAIT_TIPS.leadBoth; }
        else if (gap < 1) level = '接近';
        else if (gap < 2) level = '有差';
        else { level = '差距大'; tip = TRAIT_TIPS[ax.id]; }
        return { axis: ax.id, a: va, b: vb, gap, level, tip };
      });
      return { a: pa, b: pb, diffs };
    }

    // ---- 目標宮位底子（宮位四面＋自化＋陰煞）；同一張盤同一宮只算一次（命盤排好後不會再變）
    const baseMemo = new WeakMap();
    function palaceBase(c, t) {
      let m = baseMemo.get(c);
      if (!m) { m = {}; baseMemo.set(c, m); }
      if (!m[t]) m[t] = palaceBaseRaw(c, t);
      return m[t];
    }
    function palaceBaseRaw(c, t) {
      const pr = Rl.palaceRelations(c, t);
      const self = pr.szz[0], opp = pr.szz[1];
      const info = [], good = [], bad = [];
      const br = c.palaces[t].brightness || {};
      info.push(self.main.length ? '主星 ' + self.main.map((x) => x + (br[x] ? '（' + br[x] + '）' : '')).join('、')
        : '空宮（借對宮 ' + (opp.main.join('') || '—') + '）');
      if (self.good.length) good.push('吉星 ' + self.good.join('、'));
      if (self.bad.length) bad.push('煞星 ' + self.bad.join('、'));
      self.hua.forEach((h) => (h[2] === '忌' ? bad : good).push('本命' + h[1] + '化' + h[2]));
      T.selfHuaOf(c).filter((x) => x.palace === t).forEach((x) => {
        const txt = x.kind + '自化' + x.hua + '（' + x.star + '）';
        if (x.hua === '忌' || !x.centripetal) bad.push(txt + (x.centripetal ? '' : '：力量外洩')); else good.push(txt);
      });
      opp.hua.filter((h) => h[2] === '忌').forEach((h) => bad.push('對宮本命' + h[1] + '化忌沖'));
      pr.flank.pairs.filter((f) => f[3]).forEach((f) => (f[1] === '凶' ? bad : f[1] === '吉' ? good : info).push(f[0]));
      pr.gong.forEach((g) => (g[1] === '凶' ? bad : g[1] === '吉' ? good : info).push(g[0]));
      pr.anhe.hua.forEach((h) => (h[2] === '忌' ? bad : good).push('暗合宮 ' + h[1] + '化' + h[2]));
      if (yinShaOf(c) === t) bad.push(YINSHA_NOTE);
      const level = good.length > bad.length ? '穩' : bad.length > good.length ? '弱' : '普通';
      return { info, good, bad, level };
    }

    // ---- 互動判斷
    function broughtOf(cross, dst, kuiyueRule) {
      const gan = Z.GAN.indexOf(cross.source.gan), zhi = Z.ZHI.indexOf(cross.source.zhi);
      const flow = Z.flowStars(gan, zhi, '', kuiyueRule);
      const items = cross.hits.filter((h) => h.to >= 0).map((h) => ({ what: '化' + h.hua, star: h.star, at: h.to, polar: POLAR[h.hua] }));
      FLOW_ITEMS
        .forEach(([what, k, polar]) => items.push({ what, star: '', at: flow[k], polar }));
      items.forEach((it) => { it.palace = dst.palaces[it.at].name; });
      return { items, flow };
    }
    function relOf(pos, t) {
      if (pos === t) return ['入', 1];
      if (pos === Z.opposite(t)) return ['對', 0.6];
      if (pos === Z.anhe(t)) return ['暗合', 0.6];
      if (Z.sanhe(t).includes(pos)) return ['三合', 0.5];
      return null;
    }
    function verdictOf(plus, minus) {
      const net = r2(plus - minus);
      if (net >= 1) return '良好互動';
      if (net <= -1) return '負面互動';
      if (plus >= 0.5 && minus >= 0.5) return '吉凶並見';
      return '無明顯互動';
    }
    function evalTarget(dst, t, items, flow) {
      const list = [];
      items.forEach((it) => {
        const r = relOf(it.at, t);
        if (!r) return;
        let rel = r[0], w = r[1];
        if (rel === '對') { if (it.what === '化忌') { rel = '沖'; w = 1; } else rel = '照'; }
        list.push({ what: it.what, star: it.star, at: it.at, rel, weight: r2(it.polar * w) });
      });
      const [l, r] = Z.flanking(t);
      const pairAt = (a, b) => (flow[a] === l && flow[b] === r) || (flow[a] === r && flow[b] === l);
      if (pairAt('魁', '鉞')) list.push({ what: '魁鉞夾', star: '', at: t, rel: '夾', weight: 0.5 });
      if (pairAt('羊', '陀')) list.push({ what: '羊陀夾', star: '', at: t, rel: '夾', weight: -0.5 });
      let plus = 0, minus = 0;
      list.forEach((x) => { if (x.weight > 0) plus += x.weight; else minus -= x.weight; });
      plus = r2(plus); minus = r2(minus);
      return { target: dst.palaces[t].name, index: t, items: list, base: palaceBase(dst, t), plus, minus, verdict: verdictOf(plus, minus) };
    }
    /** src 的某個來源（opts.palace：'生年' 或宮名）對 dst 的看重宮位（opts.targets 或關係類型）做互動判斷 */
    function interaction(src, dst, opts) {
      const o = opts || {};
      const cross = crossAny(src, dst, o);
      if (!cross) return null;
      const { items, flow } = broughtOf(cross, dst, src.school && src.school.kuiyue);
      const names = o.targets || typeOf(o.type).palaces;
      const targets = names.map((n) => idxOf(dst, n)).filter((t) => t >= 0).map((t) => evalTarget(dst, t, items, flow));
      return { source: cross.source, label: sourceLabel(cross.source), cross, brought: items.map(({ what, star, at, palace, polar }) => ({ what, star, at, palace, polar })), targets };
    }

    // ---- 官非與小人提醒（規劃文件 6.2.2；合盤規則為程式整理）
    /** 一個來源造成的原始提醒項目：{ kind, at, item, reasons, cause } */
    function alertItems(inter, dst, typeId, recv) {
      const out = [];
      const gfScope = new Set([...typeOf(typeId).palaces, '父母', '疾厄', '官祿']);
      const xrOn = XIAOREN_TYPES.includes(typeId);
      const quad = natalQuad(dst);
      const natalJiAt = starIndex(dst, quad[3]);
      const negs = [];
      inter.cross.hits.forEach((h) => {
        if (h.hua !== '忌' || h.to < 0) return;
        negs.push({ what: '化忌', star: h.star, at: h.to, how: '入' });
        negs.push({ what: '化忌', star: h.star, at: h.clash, how: '沖' });
      });
      inter.brought.filter((b) => b.what === '擎羊' || b.what === '陀羅').forEach((b) => negs.push({ what: b.what, star: '', at: b.at, how: '入' }));
      negs.forEach((n) => {
        const P = dst.palaces[n.at];
        const item = inter.label + '的' + n.star + n.what + n.how;
        if (gfScope.has(P.name)) {
          const reasons = [];
          let cause = '組合';
          if (n.what === '化忌' && GUANFEI_JI[n.star]) { reasons.push(n.star + '化忌本身帶官非性質'); cause = GUANFEI_JI[n.star]; }
          const gs = GUANFEI_STARS.filter((x) => P.stars.includes(x));
          // 羊陀進入有官非星的宮：要同時有化忌（本命化忌在這一宮，或對方化忌入／沖這一宮）才算（大耕：遇煞、忌；同時存在）
          const jiHere = natalJiAt === n.at || inter.cross.hits.some((h) => h.hua === '忌' && (h.to === n.at || h.clash === n.at));
          if (gs.length && ((n.what === '化忌' && n.how === '入') || (n.what !== '化忌' && jiHere))) {
            reasons.push(recv + P.name + '有' + gs.join('、'));
            if (n.what !== '化忌') reasons.push(n.what + '與化忌同時在這一宮');
          }
          if (n.what === '擎羊' && (P.stars.includes('武曲') || P.stars.includes('七殺'))) reasons.push('擎羊入武曲／七殺：因財持刀');
          if (reasons.length) out.push({ kind: '官非', at: n.at, item, reasons, cause, src: inter.label, ji: n.what === '化忌' });
        }
        if (xrOn && (P.name === '交友' || P.name === '官祿' || P.name === '遷移') && (n.what === '化忌' || n.how === '入')) {
          const own = BAD.some((x) => P.stars.includes(x)) || natalJiAt === n.at;
          const reasons = [own ? '這一宮本身就有煞忌' : '這一宮本身沒有煞忌'];
          const strong = n.what === '化忌' && n.how === '入' && !!XIAOREN_JI[n.star];
          if (strong) reasons.push(n.star + '化忌：' + XIAOREN_JI[n.star]);
          out.push({ kind: '小人', at: n.at, item, reasons, cause: own ? '自己也有份' : '環境造成', strong, src: inter.label, ji: n.what === '化忌' });
        }
      });
      if (!xrOn) return out;
      // 天相被夾：刑忌夾印、羊陀夾（至少一邊由對方引動）
      dst.palaces.forEach((p, h) => {
        if (!p.stars.includes('天相')) return;
        const [l, r] = Z.flanking(h);
        const side = (i) => {
          const mine = dst.palaces[i].stars;
          const theirs = [];
          inter.cross.hits.forEach((x) => { if (x.hua === '忌' && x.to === i) theirs.push('化忌'); });
          inter.brought.forEach((b) => { if ((b.what === '擎羊' || b.what === '陀羅') && b.at === i) theirs.push(b.what); });
          return { xing: mine.includes('天梁') || mine.includes('天刑'), ji: natalJiAt === i || mine.includes('陀羅'),
            jiT: theirs.includes('化忌') || theirs.includes('陀羅'), yang: mine.includes('擎羊'), yangT: theirs.includes('擎羊'),
            tuo: mine.includes('陀羅'), tuoT: theirs.includes('陀羅') };
        };
        const L = side(l), R = side(r);
        const xj = (a, b) => a.xing && b.jiT;
        if (xj(L, R) || xj(R, L)) out.push({ kind: '小人', at: h, item: inter.label + '引動', reasons: [recv + p.name + '的天相形成刑忌夾印：被人連累、小人多；常見於合作夥伴（帶災小人；簡少年 ch11-26 p25、吳明光第 25 節）'], cause: '組合', strong: true });
        const yt = (a, b) => (a.yang || a.yangT) && (b.tuo || b.tuoT) && (a.yangT || b.tuoT);
        if (yt(L, R) || yt(R, L)) out.push({ kind: '小人', at: h, item: inter.label + '引動', reasons: [recv + p.name + '的天相被羊陀夾：身邊有人算計使絆（吳明光第 18 節）'], cause: '組合', strong: true });
      });
      return out;
    }
    const CAUSE_RANK = { 外來: 3, 自己引起: 2, 自己也有份: 2, 組合: 1, 環境造成: 1 };
    /** 一個方向所有來源的提醒，依（種類、宮位）合併成一句 */
    function alertsOf(sources, dst, typeId, actor, recv, dir) {
      const groups = [];
      sources.forEach((inter) => alertItems(inter, dst, typeId, recv).forEach((a) => {
        let g = groups.find((x) => x.kind === a.kind && x.at === a.at);
        if (!g) { g = { dir, kind: a.kind, at: a.at, palace: dst.palaces[a.at].name, items: [], reasons: [], cause: a.cause, strong: false, srcs: [], ji: false }; groups.push(g); }
        if (a.strong) g.strong = true;
        if (a.ji) g.ji = true;
        if (a.src && !g.srcs.includes(a.src)) g.srcs.push(a.src);
        if (!g.items.includes(a.item)) g.items.push(a.item);
        a.reasons.forEach((r) => { if (!g.reasons.includes(r)) g.reasons.push(r); });
        if ((CAUSE_RANK[a.cause] || 0) > (CAUSE_RANK[g.cause] || 0)) g.cause = a.cause;
      }));
      // 小人：同一宮至少兩個跡象疊加，或有小人四化、天相被夾才提醒（大耕進階班 p13：現象要好幾個跡象同時堆疊）
      // 官非：至少兩個跡象（官非四化＋官非星、多個來源疊加），或因財持刀
      const kept = groups.filter((g) => (g.kind === '小人'
        ? g.strong || (g.srcs.length >= 2 && g.ji)
        : g.reasons.length >= 2 || g.srcs.length >= 2 || g.reasons.some((r) => r.includes('因財持刀'))));
      kept.forEach((g) => {
        delete g.strong; delete g.srcs; delete g.ji;
        const tail = g.kind === '官非' ? '，組合起來的官非風險' : '，可能成為阻力';
        g.text = actor + g.items.join('、') + recv + g.palace + '：' + g.reasons.join('；') + tail;
        g.source = g.kind === '官非' ? '大耕進階班 p41；大耕初階班 p33、p90；吳明光第 19 節；簡少年 ch1-6 天刑' : '大耕進階班 p28；吳明光第 4、18、19 節';
      });
      return kept;
    }

    // ---- 緣分判斷（吳明光第 21、25 節；大耕進階班 p16）
    function affinity(me, other, typeId, opts) {
      const o = opts || {};
      const t = typeOf(typeId);
      const checks = [];
      const dirs = [[other, me, 'other→me', '對方', '你'], [me, other, 'me→other', '你', '對方']];
      dirs.forEach(([a, b, dir, A, B]) => {
        // 1. 星系合婚
        if (t.expect) {
          const ei = idxOf(a, t.expect);
          const szz = [];
          Z.influence(ei).forEach(([j, role]) => {
            if (role === '本宮' || role === '對宮' || role === '三方') mainsAt(a, j).forEach((x) => { if (!szz.includes(x)) szz.push(x); });
          });
          const [bm] = mainsOrBorrow(b, b.mingIndex);
          const hitStars = bm.filter((x) => szz.includes(x));
          checks.push({ method: '星系合婚', dir, hit: hitStars.length > 0,
            label: hitStars.length ? B + '是' + A + t.expect + '宮喜歡的類型' : '',
            detail: A + '的' + t.expect + '宮三方四正主星：' + (szz.join('、') || '無') + '；' + B + '的命宮主星：' + (bm.join('、') || '無'),
            source: '吳明光第 21 節', extended: t.id !== 'partner' });
        }
        const q = natalQuad(a);
        const luAt = starIndex(a, q[0]), jiAt = starIndex(a, q[3]), lcAt = starIndex(a, '祿存');
        // 2. 生肖正緣／孽緣（伴侶）
        if (t.id === 'partner') {
          const good = [luAt, lcAt].filter((x) => x >= 0);
          const goodZ = [];
          good.forEach((x) => { if (!goodZ.includes(x)) goodZ.push(x); });
          checks.push({ method: '生肖正緣', dir, hit: goodZ.includes(b.yearZhi),
            label: goodZ.includes(b.yearZhi) ? B + '屬' + ZODIAC[b.yearZhi] + '，是' + A + '的正緣生肖' : '',
            detail: A + '的生年化祿（' + q[0] + '）在' + (luAt >= 0 ? Z.ZHI[luAt] : '—') + '、祿存在' + (lcAt >= 0 ? Z.ZHI[lcAt] : '—') + ' → 正緣生肖：' + goodZ.map((x) => ZODIAC[x]).join('、'),
            source: '吳明光第 21 節', extended: false });
          const badZ = jiAt >= 0 ? [jiAt] : [];
          let decNote = '';
          if (o.year != null) {
            try {
              const dec = Z.decadeOf(a, o.year - a.lunar.year + 1);
              const dj = dec.sihua && dec.sihua['忌'] ? starIndex(a, dec.sihua['忌']) : -1;
              if (dj >= 0 && !badZ.includes(dj)) { badZ.push(dj); decNote = '、' + o.year + ' 年大限化忌（' + dec.sihua['忌'] + '）在' + Z.ZHI[dj]; }
            } catch (e) { /* 超出大限範圍 */ }
          }
          checks.push({ method: '生肖孽緣', dir, hit: badZ.includes(b.yearZhi),
            label: badZ.includes(b.yearZhi) ? B + '屬' + ZODIAC[b.yearZhi] + '，是' + A + '的孽緣生肖' : '',
            detail: A + '的生年化忌（' + q[3] + '）在' + (jiAt >= 0 ? Z.ZHI[jiAt] : '—') + decNote + ' → 孽緣生肖：' + badZ.map((x) => ZODIAC[x]).join('、'),
            source: '吳明光第 21 節', extended: false });
        }
        // 3. 地支疊盤旺剋：b 看重的宮位依 b 的角度（b 是我＝t；b 是對方＝反向類型）；伴侶照吳明光看命、夫
        const keys = t.id === 'partner' ? ['命宮', '夫妻'] : typeOf(b === me ? t.id : inverseType(t.id)).palaces;
        const luHits = [[luAt, '生年化祿（' + q[0] + '）'], [lcAt, '祿存']].filter(([x]) => x >= 0 && keys.includes(b.palaces[x].name));
        checks.push({ method: '地支疊盤', dir, hit: luHits.length > 0, label: luHits.length ? A + '旺' + B : '',
          detail: luHits.length ? luHits.map(([x, w]) => A + '的' + w + '在' + Z.ZHI[x] + '，' + Z.ZHI[x] + '在' + B + '盤是' + b.palaces[x].name).join('；')
            : A + '的生年化祿、祿存所在地支，在' + B + '盤不是' + keys.join('、'),
          source: '吳明光第 21 節', extended: t.id !== 'partner', polar: 1 });
        const jiHit = jiAt >= 0 && keys.includes(b.palaces[jiAt].name);
        checks.push({ method: '地支疊盤', dir, hit: jiHit, label: jiHit ? (t.id === 'partner' ? '有緣無分（孽緣局）：' + A + '剋' + B : A + '剋' + B) : '',
          detail: jiAt >= 0 ? A + '的生年化忌（' + q[3] + '）在' + Z.ZHI[jiAt] + '，' + Z.ZHI[jiAt] + '在' + B + '盤是' + b.palaces[jiAt].name : '',
          source: '吳明光第 21 節', extended: t.id !== 'partner', polar: -1 });
        // 4. 帶財／帶災（合夥）：a 的生年天干四化落 b 的命財福田
        if (t.id === 'business') {
          const tz = taisuiInto(a, b);
          const lu = tz.hits[0], ji = tz.hits[3];
          const luOk = WEALTH_PALACES.includes(lu.toPalace), jiOk = WEALTH_PALACES.includes(ji.toPalace);
          checks.push({ method: '帶財帶災', dir, hit: luOk, label: luOk ? A + '帶財給' + B : '',
            detail: A + '的' + tz.source.gan + '干化祿（' + lu.star + '）落' + B + (lu.toPalace || '—'), source: '吳明光第 25 節', extended: false, polar: 1 });
          checks.push({ method: '帶財帶災', dir, hit: jiOk, label: jiOk ? A + '帶災給' + B : '',
            detail: A + '的' + tz.source.gan + '干化忌（' + ji.star + '）落' + B + (ji.toPalace || '—'), source: '吳明光第 25 節', extended: false, polar: -1 });
        }
      });
      // 5. 對方命夫與我的連結（大耕進階班 p16）
      const links = [];
      if (t.id === 'partner') {
        ['命宮', '夫妻'].forEach((palace) => links.push(crossFrom(other, me, { palace, type: t.id })));
        if (o.year != null) ['命宮', '夫妻'].forEach((palace) => { const r = crossFrom(other, me, { palace, layer: '大限', year: o.year, type: t.id }); if (r) links.push(r); });
      }
      // 結構標籤
      const has = (dir, polar) => checks.some((c) => c.dir === dir && c.hit && c.polar === polar);
      const gO = has('other→me', 1), gM = has('me→other', 1), bO = has('other→me', -1), bM = has('me→other', -1);
      let pattern;
      if ((gO || gM) && (bO || bM)) pattern = '旺中帶剋';
      else if (gO && gM) pattern = '互旺';
      else if (gO) pattern = '單向旺（他旺你）';
      else if (gM) pattern = '單向旺（你旺他）';
      else if (bO && bM) pattern = '互剋';
      else if (bO || bM) pattern = t.id === 'partner' ? '有緣無分（孽緣局）' : (bO ? '單向剋（他剋你）' : '單向剋（你剋他）');
      else pattern = '無明顯連結';
      return { type: t.id, checks, links, pattern,
        note: '前提：彼此熟識、有密切互動才成立；帶財、帶災講的是合作結果，不代表對方的人品（吳明光第 25 節）。' };
    }

    // ---- 關係類型的細節檢查（規劃文件 6.2.1）
    function lineCheck(c) {
      const q = natalQuad(c);
      return LINES.map(([name, p1, p2]) => {
        const lu = [], sha = [], ji = [];
        [p1, p2].forEach((pn) => {
          const p = c.palaces[idxOf(c, pn)];
          if (p.stars.includes('祿存')) lu.push('祿存（' + pn + '）');
          if (p.stars.includes(q[0])) lu.push(q[0] + '化祿（' + pn + '）');
          BAD.filter((x) => p.stars.includes(x)).forEach((x) => sha.push(x + '（' + pn + '）'));
          if (p.stars.includes(q[3])) ji.push(q[3] + '化忌（' + pn + '）');
        });
        const parts = [];
        if (lu.length) parts.push('祿 ' + lu.join('、'));
        if (sha.length) parts.push('煞 ' + sha.join('、'));
        if (ji.length) parts.push('忌 ' + ji.join('、'));
        return name + '線：' + (parts.length ? parts.join('；') : '無祿、無煞忌');
      });
    }
    function wealthStars(c) {
      const q = natalQuad(c);
      const out = [];
      [['命宮', c.mingIndex], ['身宮', c.shenIndex], ['財帛', idxOf(c, '財帛')]].forEach(([label, i]) => {
        const st = c.palaces[i].stars;
        const hits = WEALTH.filter((x) => st.includes(x));
        if (st.includes(q[0])) hits.push(q[0] + '化祿');
        if (st.includes('祿存')) hits.push('祿存');
        if (hits.length) out.push(label + ' ' + hits.join('、'));
      });
      return out.length ? '財星：' + out.join('；') + '（與財有緣）' : '命、身、財沒有財星';
    }
    function peachLine(c, who) {
      return ['命宮', '交友'].map((pn) => {
        const st = c.palaces[idxOf(c, pn)].stars;
        const a = PEACH_ACTIVE.filter((x) => st.includes(x)), p = PEACH_PASSIVE.filter((x) => st.includes(x)), g = GUKE.filter((x) => st.includes(x));
        const parts = [];
        if (a.length) parts.push('主動桃花 ' + a.join('、'));
        if (p.length) parts.push('被動桃花 ' + p.join('、'));
        if (g.length) parts.push('孤剋 ' + g.join('、'));
        return who + pn + '：' + (parts.length ? parts.join('；') : '沒有桃花星或孤剋星');
      });
    }
    function xiaorenLines(c) {
      const q = natalQuad(c);
      const out = [];
      ['交友', '官祿', '遷移'].forEach((pn) => {
        const i = idxOf(c, pn), st = c.palaces[i].stars;
        const sj = BAD.filter((x) => st.includes(x));
        if (st.includes(q[3])) sj.push(q[3] + '化忌');
        const xr = [];
        if (st.includes('巨門')) xr.push('巨門');
        if (yinShaOf(c) === i) xr.push('陰煞');
        if (sj.length) out.push('你的' + pn + '有' + sj.join('、') + '：屬自己造成');
        else if (xr.length) out.push('你的' + pn + '沒有煞忌，但有' + xr.join('、') + '：屬環境造成');
        XIAOREN_STAR_LINES.filter(([p, s]) => p === pn && st.includes(s)).forEach(([, s, text]) => out.push(s + '在' + pn + '：' + text));
        if (yinShaOf(c) === i) out.push(YINSHA_NOTE + '（在' + pn + '）');
      });
      return out.length ? out : ['你的交友、官祿、遷移沒有煞忌或小人星曜'];
    }
    function detailsOf(me, other, typeId, toMe) {
      const t = typeOf(typeId);
      const out = [];
      if (t.id === 'business') {
        out.push({ title: '五條線（你的財務體質）', lines: lineCheck(me), source: '大耕進階班 p31、p41' });
        out.push({ title: '五條線（對方的財務體質）', lines: lineCheck(other), source: '大耕進階班 p31、p41' });
        out.push({ title: '財星', lines: ['你：' + wealthStars(me), '對方：' + wealthStars(other)], source: '吳明光第 8 節' });
        const yin = [];
        ['命宮', '財帛', '官祿', '田宅'].forEach((pn) => ['太陽', '太陰'].forEach((x) => { if (me.palaces[idxOf(me, pn)].stars.includes(x)) yin.push(x + '在' + pn); }));
        out.push({ title: '蔭星', lines: [yin.length ? '你的' + yin.join('、') : '你的命、財、官、田沒有太陽、太陰'], source: '大耕進階班 p42' });
      }
      if (t.id === 'boss' || t.id === 'colleague') {
        const lines = [];
        toMe.sources.forEach((x) => x.brought.forEach((b) => {
          if ((b.what === '化忌' || b.what === '擎羊') && (b.palace === '交友' || b.palace === '官祿')) lines.push('對方' + x.label + '的' + (b.star || '') + b.what + '入你' + b.palace);
        }));
        out.push({ title: t.id === 'boss' ? '權力被架空' : '工作上的壓力', lines: lines.length ? lines : ['對方的化忌、擎羊沒有進入你的交友、官祿'], source: '大耕進階班 p30' });
      }
      if (t.id === 'colleague' || t.id === 'friend' || t.id === 'boss') {
        out.push({ title: '人緣溫度', lines: [...peachLine(me, '你的'), ...peachLine(other, '對方的')], source: '吳明光第 8 節' });
        const jy = palaceBase(me, idxOf(me, '交友')).level, qy = palaceBase(me, idxOf(me, '遷移')).level;
        const guke = [me.mingIndex, idxOf(me, '遷移')].some((i) => mainsAt(me, i).some((x) => GUKE.includes(x)));
        const lines = [];
        if (qy === '穩' && jy === '弱') lines.push('你的遷移好、交友差：注意酒肉朋友');
        if (guke && jy === '穩') lines.push('你的命遷有孤剋星，但交友好：朋友是助力');
        if (!lines.length) lines.push('你的交友（' + jy + '）與遷移（' + qy + '）沒有明顯落差');
        out.push({ title: '交友與遷移連動', lines, source: '大耕進階班 p57' });
        out.push({ title: '小人（你的交友、官祿、遷移）', lines: xiaorenLines(me), source: '大耕進階班 p28；吳明光第 4、8 節；簡少年 ch1-6 p725' });
      }
      return out;
    }

    // ---- 整合報告
    function directionOf(src, dst, typeId, opts) {
      const t = typeOf(typeId);
      const sources = t.sources.map((palace) => interaction(src, dst, { palace, type: t.id, layer: '本命', year: opts && opts.year })).filter(Boolean);
      let good = 0, bad = 0, total = 0;
      sources.forEach((x) => x.targets.forEach((g) => {
        total++;
        if (g.verdict === '良好互動') good++;
        if (g.verdict === '負面互動') bad++;
      }));
      const need = Math.max(1, Math.ceil(total / 4));
      const verdict = good - bad >= need ? '良好互動' : bad - good >= need ? '負面互動' : (good && bad ? '吉凶並見' : (good || bad ? (good > bad ? '略偏良好' : '略偏負面') : '無明顯互動'));
      return { type: t.id, sources, good, bad, total, verdict };
    }
    function balanceOf(toMe, toOther) {
      const g = (v) => v === '良好互動', b = (v) => v === '負面互動';
      if (g(toMe) && g(toOther)) return '互相成就';
      if (b(toMe) && b(toOther)) return '互相消耗';
      if ((g(toMe) && b(toOther)) || (b(toMe) && g(toOther))) return '不對等';
      if (g(toMe)) return '對方助你較多';
      if (g(toOther)) return '你助對方較多';
      if (b(toMe)) return '對方給你的壓力較多';
      if (b(toOther)) return '你給對方的壓力較多';
      return '有好有壞或不明顯';
    }
    /** 兩人的關係判讀：typeId 是「對方是我的什麼人」 */
    function relationReport(me, other, typeId, opts) {
      const o = opts || {};
      const t = typeOf(typeId), inv = inverseType(t.id);
      const toMe = directionOf(other, me, t.id, o), toOther = directionOf(me, other, inv, o);
      const alerts = [...alertsOf(toMe.sources, me, t.id, '對方', '你', 'other→me'), ...alertsOf(toOther.sources, other, inv, '你', '對方', 'me→other')];
      const sm = mingSystem(me), so = mingSystem(other);
      return {
        type: t.id, inverse: inv,
        systems: { me: sm, other: so, note: X.systemMatch(sm, so) },
        toMe, toOther, balance: balanceOf(toMe.verdict, toOther.verdict),
        affinity: affinity(me, other, t.id, o), alerts, details: detailsOf(me, other, t.id, toMe),
        traits: traitCompare(me, other), premise: PREMISE,
      };
    }


    /** 判讀摘要文字（AI 提問、複製用；宮名用內部名稱，呼叫端再套使用者的宮名稱呼） */
    function reportLines(r) {
      const t = typeOf(r.type);
      const ax = (id) => TRAIT_AXES.find((a) => a.id === id).label;
      const s = r.systems;
      const lines = ['【關係判讀（對方是你的' + t.label + '）】',
        '- 星系格：你 ' + s.me.name + '（' + s.me.family + '）↔ 對方 ' + s.other.name + '（' + s.other.family + '）：' + s.note,
        '- 互動判斷：對方→你 ' + r.toMe.verdict + '（良好 ' + r.toMe.good + '、負面 ' + r.toMe.bad + '／共 ' + r.toMe.total + ' 宮）；你→對方 ' + r.toOther.verdict +
          '（良好 ' + r.toOther.good + '、負面 ' + r.toOther.bad + '／共 ' + r.toOther.total + ' 宮）；整體：' + r.balance,
        '- 緣分結構：' + r.affinity.pattern];
      r.affinity.checks.filter((c) => c.hit).forEach((c) => lines.push('  ・' + c.label + '（' + c.detail + '；' + c.source + (c.extended ? '，延伸' : '') + '）'));
      if (r.alerts.length) {
        lines.push('- 官非與小人提醒（程式整理，僅供參考）：');
        r.alerts.forEach((a) => lines.push('  ・[' + a.kind + '｜' + a.cause + '] ' + a.text));
      }
      const gaps = r.traits.diffs.filter((d) => d.level === '差距大' || d.level === '都很強');
      if (gaps.length) {
        lines.push('- 性格五軸差距（程式依大耕入門班星性整理）：');
        gaps.forEach((d) => lines.push('  ・' + ax(d.axis) + '：你 ' + d.a + '／對方 ' + d.b + '（' + d.level + '）' + d.tip));
      }
      r.details.forEach((d) => { lines.push('- ' + d.title + '：'); d.lines.forEach((x) => lines.push('  ・' + x)); });
      lines.push('- ' + r.premise);
      return lines;
    }

    // ================================================================ 第三批（0.59.0）：多人祿忌流向圖與雙人時間軸
    /** 多人祿忌流向圖＋團隊組成（預設生年／太歲入卦；可指定宮位與層，依 type 的看重宮位） */
    function groupNetwork(members, opts) {
      const o = opts || {};
      const t = typeOf(o.type || 'general');
      const palace = o.palace || '生年';
      const layer = o.layer || '本命';
      const year = o.year != null ? o.year : null;
      const keySet = new Set(t.palaces);
      const edges = [];
      const n = members.length;
      const luOut = Array(n).fill(0), luIn = Array(n).fill(0), jiOut = Array(n).fill(0), jiIn = Array(n).fill(0);

      for (let i = 0; i < n; i++) {
        for (let j = 0; j < n; j++) {
          if (i === j) continue;
          const res = crossAny(members[i].chart, members[j].chart, { palace, layer, year, type: t.id });
          if (!res) continue;
          res.hits.forEach((h) => {
            if (h.hua === '祿' && h.toPalace && keySet.has(h.toPalace)) {
              edges.push({ from: i, to: j, hua: '祿', star: h.star, toPalace: h.toPalace, clash: false });
              luOut[i]++; luIn[j]++;
            } else if (h.hua === '忌') {
              if (h.toPalace && keySet.has(h.toPalace)) {
                edges.push({ from: i, to: j, hua: '忌', star: h.star, toPalace: h.toPalace, clash: false });
                jiOut[i]++; jiIn[j]++;
              }
              if (h.clashPalace && keySet.has(h.clashPalace)) {
                edges.push({ from: i, to: j, hua: '忌', star: h.star, toPalace: h.clashPalace, clash: true });
                jiOut[i]++; jiIn[j]++;
              }
            }
          });
        }
      }

      const stats = members.map((m, i) => ({
        id: m.id, label: m.label, luOut: luOut[i], luIn: luIn[i], jiOut: jiOut[i], jiIn: jiIn[i],
      }));

      const notes = [];
      const topNames = (score) => {
        let best = 0;
        for (let i = 0; i < n; i++) { const s = score(i); if (s > best) best = s; }
        if (best <= 0) return [];
        const out = [];
        for (let i = 0; i < n; i++) if (score(i) === best) out.push(members[i].label);
        return out;
      };
      const topJi = topNames((i) => jiIn[i]);
      if (topJi.length) {
        const maxV = jiIn[members.findIndex((m) => m.label === topJi[0])];
        notes.push('收到最多忌：' + topJi.join('、') + '（' + maxV + ' 筆）— 承受較多壓力');
      }
      const topLu = topNames((i) => luOut[i]);
      if (topLu.length) {
        const maxV = luOut[members.findIndex((m) => m.label === topLu[0])];
        notes.push('給出最多祿：' + topLu.join('、') + '（' + maxV + ' 筆）— 團隊支撐者');
      }
      const topBoth = topNames((i) => (luOut[i] + luIn[i] > 0 && jiOut[i] + jiIn[i] > 0) ? luOut[i] + luIn[i] + jiOut[i] + jiIn[i] : 0);
      if (topBoth.length) {
        const idx = members.findIndex((m) => m.label === topBoth[0]);
        const total = luOut[idx] + luIn[idx] + jiOut[idx] + jiIn[idx];
        notes.push('祿忌都多：' + topBoth.join('、') + '（共 ' + total + ' 筆）— 關係中心');
      }

      const counts = { 開創型: 0, 經營型: 0, 穩定型: 0, 混合型: 0 };
      const teamMembers = members.map((m) => {
        const sm = mingSystem(m.chart);
        counts[sm.family] = (counts[sm.family] || 0) + 1;
        return { id: m.id, label: m.label, system: sm.name, family: sm.family, traits: traitProfile(m.chart).values };
      });
      const missing = ['開創型', '經營型', '穩定型'].filter((f) => !counts[f]);
      const teamSummary = !missing.length
        ? '開創型、經營型、穩定型三類皆有成員（僅供分工參考，程式整理）'
        : '團隊缺少：' + missing.map((f) => '沒有' + f).join('、') + '（僅供分工參考，程式整理）';

      return {
        type: t.id, palace, layer, year, edges, stats, notes,
        team: { members: teamMembers, counts, missing, summary: teamSummary },
        premise: PREMISE,
      };
    }

    /** 單人流年分數（與 FortuneCurve 流年走勢同一套規則，僅供趨勢參考） */
    function annualScore(c, yr) {
      const gzIdx = ((yr - 4) % 10 + 10) % 10;
      const zhiIdx = ((yr - 4) % 12 + 12) % 12;
      const aSihua = Z.sihuaQuad(gzIdx, c.school || c.geng);
      const aLu = aSihua[0], aJi = aSihua[3];
      const p = c.palaces[zhiIdx];
      let score = 58.0;
      score += Z.palaceStrengthSummary(c, zhiIdx).score * 0.9;
      if (p.stars.includes(aLu)) {
        score += 12;
        const b = (p.brightness && p.brightness[aLu]) || '';
        if (b === '廟' || b === '旺') score += 2;
      }
      if (p.stars.includes(aJi)) {
        score -= 14;
        const b = (p.brightness && p.brightness[aJi]) || '';
        if (b === '陷' || b === '不' || b === '閒') score -= 2;
      }
      const sm = Object.values(p.sihua || {});
      if (sm.includes('祿')) score += 8;
      if (sm.includes('忌')) score -= 10;
      return r1(Math.max(35.0, Math.min(92.0, score)));
    }

    /** 雙人時間軸：逐年列出兩人的流年走勢分數、流年命宮落點與客觀標記 */
    function pairTimeline(a, b, from, to, opts) {
      const t = typeOf((opts && opts.type) || 'general');
      const keySet = new Set(t.palaces);
      const lo = from <= to ? from : to, hi = from <= to ? to : from;
      const years = [];

      for (let yr = lo; yr <= hi; yr++) {
        const ovA = safeOverlay(a, yr), ovB = safeOverlay(b, yr);
        const scoreA = ovA ? annualScore(a, yr) : null;
        const scoreB = ovB ? annualScore(b, yr) : null;
        const annualA = ovA ? a.palaces[ovA.annual.mingIndex].name : '';
        const annualB = ovB ? b.palaces[ovB.annual.mingIndex].name : '';
        const marks = [];

        if (ovA && ovB) {
          const aFu = annualA === '夫妻' || ovA.decade.names[ovA.annual.mingIndex] === '夫妻';
          const bFu = annualB === '夫妻' || ovB.decade.names[ovB.annual.mingIndex] === '夫妻';
          if (aFu && bFu) marks.push('雙方流年命宮走到夫妻宮（吳明光第 21 節結婚判斷條件之一）');
          const aLuIdx = starIndex(a, ovA.annual.sihua['祿']), bLuIdx = starIndex(b, ovB.annual.sihua['祿']);
          const aLuP = aLuIdx >= 0 ? a.palaces[aLuIdx].name : '', bLuP = bLuIdx >= 0 ? b.palaces[bLuIdx].name : '';
          if (keySet.has(aLuP) && keySet.has(bLuP)) marks.push('流年化祿同時落看重宮位（你' + aLuP + '・對方' + bLuP + '）：共同好年候選');
          const aJiIdx = starIndex(a, ovA.annual.sihua['忌']), bJiIdx = starIndex(b, ovB.annual.sihua['忌']);
          const aJiP = aJiIdx >= 0 ? a.palaces[aJiIdx].name : '', bJiP = bJiIdx >= 0 ? b.palaces[bJiIdx].name : '';
          if (keySet.has(aJiP) && keySet.has(bJiP)) marks.push('流年化忌同時落看重宮位（你' + aJiP + '・對方' + bJiP + '）：互相留意的一年');

          const aDecJi = ovA.decade.sihua['忌'], aIntoB = starIndex(b, aDecJi);
          if (aIntoB >= 0) {
            const pName = b.palaces[aIntoB].name, cName = b.palaces[Z.opposite(aIntoB)].name;
            if (keySet.has(pName)) marks.push('你的大限化忌（' + aDecJi + '）飛入對方' + pName);
            else if (keySet.has(cName)) marks.push('你的大限化忌（' + aDecJi + '）飛入對方' + pName + '沖' + cName);
          }
          const bDecJi = ovB.decade.sihua['忌'], bIntoA = starIndex(a, bDecJi);
          if (bIntoA >= 0) {
            const pName = a.palaces[bIntoA].name, cName = a.palaces[Z.opposite(bIntoA)].name;
            if (keySet.has(pName)) marks.push('對方大限化忌（' + bDecJi + '）飛入你的' + pName);
            else if (keySet.has(cName)) marks.push('對方大限化忌（' + bDecJi + '）飛入你的' + pName + '沖' + cName);
          }
          if (scoreA != null && scoreB != null && ((scoreA >= 65 && scoreB <= 52) || (scoreB >= 65 && scoreA <= 52))) {
            marks.push('一高一低（你 ' + scoreA + '／對方 ' + scoreB + '）：互相扶持的年份');
          }
        }
        years.push({ year: yr, scoreA, scoreB, annualA, annualB, marks });
      }
      return {
        from: lo, to: hi, type: t.id, years,
        note: '年分數沿用「一生大運走勢」的流年加權計算，僅供趨勢參考；年份標記為客觀排盤條件。',
      };
    }

    return {
      HUA, LAYERS, RELATION_TYPES, TYPE_KEYWORDS, typeOf, relationTypeOf, memberKey, inverseType,
      crossFrom, taisuiInto, crossAny, crossTable, incoming, peopleOnBoard, marksOf, personMarks,
      TRAIT_AXES, STAR_TRAITS, PREMISE, mingSystem, traitProfile, traitCompare, palaceBase, interaction, alertItems, alertsOf,
      affinity, detailsOf, relationReport, sourceLabel, reportLines, groupNetwork, pairTimeline,
    };
  }

  if (typeof module !== 'undefined' && module.exports) module.exports = make;
  else root.ZiweiRelation = make(root.Ziwei, root.ZiweiExtra);
})(typeof window !== 'undefined' ? window : globalThis);
