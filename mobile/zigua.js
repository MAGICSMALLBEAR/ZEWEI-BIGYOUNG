/* 紫微占卦（紫卦）引擎：起卦、亂序盤立極、事件宮、簡少年版／大耕版解卦、一事不二問。
   規劃：docs/新功能規劃_紫微占卦_2026-11-27.md；與 App flutter_app/lib/zigua.dart 逐欄相同（app/fixtures/zigua.json 對跑）。
   起卦依簡少年 ch11-26 Ch24（p121–126）；大耕版的原則依《超準紫微牌 1》p012–016 與大耕進階班 p5–6、p72。
   教材原句直接讀 kb.json（大耕）、teachers.json（簡少年、吳明光）、patterns.json 的原始條目，不另外編寫。
   瀏覽器：window.ZiweiZigua（需在 ziwei.js、tools.js、relations.js 之後載入）；node：require('./zigua.js')。 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const T = () => (isNode ? require('./tools.js') : root.ZiweiTools);
  const RL = () => (isNode ? require('./relations.js') : root.ZiweiRelations);

  const ZODIAC = ['鼠', '牛', '虎', '兔', '龍', '蛇', '馬', '羊', '猴', '雞', '狗', '豬'];
  /** 洛書九宮數（大耕進階班 p72 圖；辰未戌丑依後天八卦方位補齊），依地支序 子…亥 */
  const LUOSHU = [1, 8, 8, 3, 4, 4, 9, 2, 2, 7, 6, 6];
  const HUA = ['祿', '權', '科', '忌'];
  const GOOD = ['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬'];
  const BAD = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];

  /** 問題類型 → 事件宮與一起看的宮（規劃文件 5.1） */
  const TOPICS = [
    { id: 'love', label: '感情、對象、婚姻', palace: '夫妻', with: ['官祿'], source: '簡少年夫妻宮規則；超準紫微牌 p016（論感情連帶看官祿）' },
    { id: 'work', label: '工作、職位、案子', palace: '官祿', with: ['夫妻'], source: '簡少年官祿宮規則' },
    { id: 'boss', label: '主管、長官', palace: '父母', with: ['官祿'], source: '簡少年官祿宮規則（看父母宮、官之父、官祿宮）' },
    { id: 'exam', label: '考試、放榜、文書、政府機關', palace: '父母', with: ['疾厄'], source: '簡少年父母宮規則（考試放榜看父母宮吉凶）' },
    { id: 'income', label: '進財、收入', palace: '財帛', with: ['福德'], source: '簡少年財帛、福德宮規則；大耕進階班 p72（進財看財福）' },
    { id: 'saving', label: '存錢、資產、留得住多少', palace: '田宅', with: ['子女'], source: '簡少年田宅宮規則；大耕進階班 p72（留財看子田）' },
    { id: 'partner', label: '投資朋友、合夥', palace: '交友', with: ['兄弟'], source: '簡少年交友宮規則（合夥靠朋友、投資朋友）' },
    { id: 'startup', label: '創業夥伴', palace: '兄弟', with: ['交友'], source: '簡少年兄弟宮規則（與創業夥伴關係）' },
    { id: 'home', label: '房子、搬家、家裡', palace: '田宅', with: ['子女'], source: '簡少年田宅宮規則' },
    { id: 'health', label: '健康、身體', palace: '疾厄', with: ['福德'], source: '簡少年疾厄、福德宮規則' },
    { id: 'travel', label: '出門、出國、交通', palace: '遷移', with: ['疾厄'], source: '簡少年遷移、子女宮規則' },
    { id: 'mood', label: '心情、壓力', palace: '福德', with: ['財帛'], source: '簡少年福德宮規則' },
    { id: 'child', label: '子女、晚輩', palace: '子女', with: ['田宅'], source: '簡少年子女宮規則' },
    { id: 'sibling', label: '母親、手足', palace: '兄弟', with: ['交友'], source: '簡少年兄弟宮規則' },
    { id: 'friend', label: '朋友、同事', palace: '交友', with: ['遷移'], source: '大耕進階班 p57（僕役與遷移連動）' },
    { id: 'lawsuit', label: '官司、糾紛', palace: '官祿', with: ['父母', '疾厄'], source: '大耕初階班 p93（父疾線與官非相關）' },
    { id: 'self', label: '自己、整體', palace: '命宮', with: ['遷移'], source: '對宮' },
    { id: 'other', label: '其他（自選宮位）', palace: '命宮', with: [], source: '自選' },
  ];

  /** 起卦前注意事項（依版本） */
  const NOTICES = {
    jian: {
      title: '起卦注意事項（簡少年 ch11-26 p126）',
      items: ['不在混亂的地方起卦。', '不在很陰的地方起卦。', '感到疲倦，請休息。', '一事不二問。', '專注、穩定且相信卦象。'],
    },
    dageng: {
      title: '占卦禁忌（大耕《超準紫微牌 1》p015）',
      lead: '開始前先靜心：在心裡想好問題，默念三遍，專注在想問的事情上。',
      items: ['不可嬉鬧。', '避開吵雜的環境。', '已知的事不可問。',
        '一事不二問：同樣的事短期（一個月）內不二問。例如「某人是否愛我」與「我們是否會結婚」算同一個問題。',
        '作惡之事不能問。', '問題越清楚明確越好。例如「下個月業績如何」比「是否會有錢」更能得到精確的答案。',
        '盡可能問三個月內的事。唯有能力優異的占卦者，才能推算到更長的時間。'],
    },
  };
  const RANGES = ['一個月內', '三個月內', '半年內', '一年以上'];

  /** 一般建議（舊版保留；程式整理，非老師原文） */
  const ADVICE = {
    good: ['主動把握時機，按部就班推進。', '尋求身邊可信任、有經驗的人協助。', '順利時保持謙虛，穩紮穩打。'],
    bad: ['急事慢做，重要決定先擱置幾天再看。', '多聽客觀第三者的意見，避免一意孤行。', '重要約定留下書面紀錄，不輕信口頭承諾。'],
  };

  // ---------------------------------------------------------------- 起卦
  /** 生肖或數字 → 命宮地支；數字：各位數加總，大於 12 再加一次，直到 1～12；從子位順數。不合法回傳 null */
  function castBranch(method, input) {
    if (method === 'zodiac') {
      const i = ZODIAC.indexOf(String(input || ''));
      return i < 0 ? null : { branch: i, steps: [] };
    }
    if (method === 'number') {
      const s = String(input == null ? '' : input).trim();
      if (!/^\d{3}$/.test(s)) return null;
      const steps = [Number(s)];
      let n = Number(s);
      do {
        n = String(n).split('').reduce((a, d) => a + Number(d), 0);
        steps.push(n);
      } while (n > 12);
      if (n === 0) return null;
      return { branch: n - 1, steps };
    }
    return null;
  }

  /** mulberry32（同題庫 quiz.js） */
  function rng(seed) {
    let a = seed >>> 0;
    return function () {
      a = (a + 0x6D2B79F5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  const pick = (r, n) => Math.floor(r() * n);
  /** 亂序盤生辰與性別（年 1700–2500，避開排盤範圍邊界） */
  function randomBirth(seed) {
    const r = rng(seed);
    return { y: 1700 + pick(r, 801), m: 1 + pick(r, 12), d: 1 + pick(r, 28), h: pick(r, 24), mi: pick(r, 60), gender: r() < 0.5 ? '男' : '女' };
  }
  /** 種子轉成 32 位元（毫秒值太大時取低位） */
  const seedOf = (ms) => Math.floor(ms) % 4294967296;

  /** 卦盤：亂序盤（生肖、數字）或當下時間盤（時間）；生肖、數字以選定地支重新立極 */
  function castChart(cast, school) {
    const b = cast.birth;
    const chart = Z.chartFromSolar({ y: b.y, m: b.m, d: b.d, h: b.h, mi: b.mi }, b.gender, cast.chartSchool || school);
    if (cast.method !== 'time') {
      for (let i = 0; i < 12; i++) chart.palaces[i].name = Z.PALACE_NAMES[((cast.branch - i) % 12 + 12) % 12];
    }
    return chart;
  }

  /** 建立起卦紀錄的核心欄位；time 起卦時 birth 取 now、性別依種子隨機 */
  function makeCast(o) {
    const method = o.method;
    const seed = o.seed >>> 0;
    let branch = -1, steps = [], birth, natalInfo = null, input = o.input;
    if (method === 'natal') {
      // 大耕命盤起卦只在大耕版；要有命主自己的生辰
      if (o.school !== 'dageng' || !o.natalBirth || !o.natal) return null;
      const nb = o.natalBirth;
      birth = { y: nb.y, m: nb.m, d: nb.d, h: nb.h, mi: nb.mi, gender: nb.gender };
      const nc = natalCastOf(castChart({ birth, method: 'time', chartSchool: o.chartSchool ? Z.schoolFrom(o.chartSchool) : undefined }), o.natal);
      if (!nc) return null;
      branch = nc.branch; natalInfo = nc.natal; input = natalInfo.label;
    } else if (method === 'time') {
      const t = o.now;
      birth = { y: t.y, m: t.m, d: t.d, h: t.h, mi: t.mi, gender: rng(seed)() < 0.5 ? '男' : '女' };
    } else {
      const cb = castBranch(method, o.input);
      if (!cb) return null;
      branch = cb.branch; steps = cb.steps;
      birth = randomBirth(seed);
    }
    const topic = TOPICS.find((t) => t.id === o.topic) || TOPICS[TOPICS.length - 1];
    // 命盤起卦：卦盤命宮代表對方（外顯）、遷移看另一面（內心）（大耕進階班 p16；內外雙宮：超準紫微牌 1 p016）
    const palaces = o.palaces && o.palaces.length ? o.palaces.slice() : method === 'natal' ? ['命宮', '遷移'] : [topic.palace, ...topic.with];
    const c = { v: 2, school: o.school === 'dageng' ? 'dageng' : 'jian', method, input: method === 'time' ? '' : String(input), steps,
      branch, seed, birth, topic: topic.id, eventPalaces: palaces, range: o.school === 'dageng' ? (o.range || '') : '' };
    if (o.chartSchool) c.chartSchool = Z.schoolFrom(o.chartSchool);
    if (natalInfo) c.natal = natalInfo;
    if (method === 'time') c.branch = castChart(c, o.chartSchool).mingIndex;
    return c;
  }

  // ---------------------------------------------------------------- 大耕命盤起卦（大耕進階班 p16；同 App natalCastOf）
  const NATAL_LAYERS = ['大限', '流年', '流月'];
  /**
   * 命盤起卦：在命主自己的本命盤上立極（大耕進階班 p16）。
   * taisui（太歲入卦）：對方生肖的地支當卦的命宮；知道對方生年天干時，把對方生年四化入卦。
   * career（運限官祿宮起卦）：選定時間點的運限（大限／流年／流月）官祿宮當卦的命宮，該運限四化入卦。
   * 回傳 { branch, natal }；不合法時回傳 null
   */
  function natalCastOf(chart, o) {
    if (o.mode === 'taisui') {
      const z = ZODIAC.indexOf(String(o.zodiac || ''));
      if (z < 0) return null;
      const gan = Number.isInteger(o.gan) && o.gan >= 0 && o.gan < 10 ? o.gan : null;
      return { branch: z, natal: { mode: 'taisui', zodiac: ZODIAC[z], gan, overlayGan: gan,
        overlayLabel: gan == null ? '' : '對方生年四化（' + Z.GAN[gan] + '干）',
        label: '太歲入卦：對方屬' + ZODIAC[z] + (gan == null ? '' : '、' + Z.GAN[gan] + '年生') } };
    }
    if (o.mode === 'career') {
      const layer = o.layer, year = o.year, month = o.month, leap = o.leap === true;
      if (!NATAL_LAYERS.includes(layer) || !Number.isInteger(year)) return null;
      if (layer === '流月' && !(Number.isInteger(month) && month >= 1 && month <= 12)) return null;
      let p;
      try {
        p = layer === '大限' ? Z.decadeOf(chart, year - chart.lunar.year + 1)
          : layer === '流年' ? Z.yearPeriod(chart, year) : Z.monthPeriod(chart, year, month, leap);
      } catch (e) {
        return null;
      }
      const guan = (p.mingIndex + 4) % 12; // 該運限的官祿宮
      const when = layer === '流月' ? year + '年' + (leap ? '閏' : '') + month + '月' : year + '年';
      return { branch: guan, natal: { mode: 'career', layer, year, month: layer === '流月' ? month : null, leap: layer === '流月' && leap,
        overlayGan: p.gan, overlayLabel: layer + '四化（' + Z.GAN[p.gan] + '干）',
        label: '運限官祿宮起卦：' + when + '的' + layer + '官祿宮（' + Z.ZHI[guan] + '）' } };
    }
    return null;
  }

  // ---------------------------------------------------------------- 解卦共用
  const idxOf = (c, name) => c.palaces.findIndex((p) => p.name === name);
  const mainsAt = (c, i) => c.palaces[i].stars.filter((s) => Z.MAIN_STARS.includes(s));
  const natalQuad = (c) => Z.sihuaQuad(c.yearGan, c.school || c.geng);
  const starIndex = (c, s) => c.palaces.findIndex((p) => p.stars.includes(s));
  /** 這一宮的生年四化：[化, 星] */
  function natalHuaAt(c, i) {
    const q = natalQuad(c);
    return HUA.map((h, k) => [h, q[k]]).filter(([, s]) => c.palaces[i].stars.includes(s));
  }
  const fullPalace = (p) => (p === '交友' ? '僕役宮' : (p.endsWith('宮') ? p : p + '宮'));
  const joinText = (e) => (Array.isArray(e.text) ? e.text.join('；') : (e.summary || ''));
  const srcText = (src) => {
    if (!src) return '';
    const pages = src.pages ? src.pages.join('、') : (src.page != null ? String(src.page) : '');
    if (src.book) return (src.teacher || '') + (src.teacher ? ' ' : '') + src.book + (pages ? ' p' + pages : '');
    if (src.video != null) return (src.teacher || '吳明光') + ' 影片 ' + src.video + (src.time ? ' ' + src.time : '');
    return src.teacher || '';
  };
  const HUA_TONE = { 祿: '吉', 權: '中', 科: '吉', 忌: '凶' };

  /** 原句：簡少年、吳明光星曜入宮（teachers.json），單星或雙星組合 */
  function teacherStarQuotes(teachers, teacher, mains, palace) {
    const out = [];
    const sorted = mains.slice().sort().join();
    teachers.forEach((e) => {
      if (e.teacher !== teacher || e.type !== 'star_palace' || e.palace !== palace) return;
      const st = Array.isArray(e.stars) ? e.stars : [e.star];
      const hit = st.length > 1 ? st.slice().sort().join() === sorted : mains.includes(e.star);
      if (hit) out.push({ teacher, title: (st.join('') || e.star) + '在' + fullPalace(palace), text: joinText(e), source: srcText(e.source || { teacher }) });
    });
    return out;
  }
  /** 原句：大耕主星入宮、星性與雙星組合（kb.json） */
  function dagengStarQuotes(kb, mains, palace) {
    const out = [];
    if (mains.length >= 2) {
      const want = mains.slice().sort().join();
      const combo = Object.values(kb).find((e) => e.type === 'combo' && e.kind === 'same_palace' && e.stars && e.stars.slice().sort().join() === want);
      if (combo) out.push({ teacher: '大耕', title: combo.title, text: combo.summary, source: '大耕' + (combo.source ? combo.source.book + ' p' + combo.source.page : '') });
    }
    mains.forEach((s) => {
      const e = kb['star.' + s + '.' + fullPalace(palace)];
      if (e) out.push({ teacher: '大耕', title: s + '在' + fullPalace(palace), text: e.summary, source: '大耕' + (e.source ? e.source.book + ' p' + e.source.page : '') });
    });
    return out;
  }
  function sihuaQuotes(teachers, kb, teacher, hua, palace) {
    if (teacher === '大耕') {
      const e = kb['sihua.化' + hua];
      return e ? [{ teacher: '大耕', title: '化' + hua, text: e.summary, source: '大耕' + (e.source ? e.source.book + ' p' + e.source.page : '') }] : [];
    }
    return teachers.filter((e) => e.teacher === teacher && e.type === 'sihua_palace' && e.star === '化' + hua && e.palace === palace)
      .map((e) => ({ teacher, title: '化' + hua + '在' + fullPalace(palace), text: joinText(e), source: srcText(e.source || { teacher }) }));
  }

  // ---- 簡少年宮位規則的條件比對（只比對單純條件；運限條件不比對）
  const NEG = ['不', '是非', '破', '問題', '差', '傷', '病', '劫', '拖', '損', '衝動', '壓力', '痛苦', '困擾', '意外', '麻煩', '爆', '刑', '官司', '背叛', '負面', '鑽牛角尖', '倒楣', '淡薄', '疏遠', '弱勢', '流產', '火災', '嫌惡', '消失', '花光'];
  const POS = ['好', '旺', '出名', '幫', '快樂', '吉利', '賺', '加薪', '貴人', '順', '享受', '有錢', '權力', '爽', '多條財路', '兩條財路', '額外', '富有', '賞識', '強'];
  /** 關鍵字判斷不準的幾條，直接指定（宮名|條件）；程式整理 */
  const TONE_OVERRIDE = {
    '田宅|有祿存': '吉', '田宅|有化祿': '吉', '財帛|空劫': '中', '財帛|火鈴': '凶', '福德|祿存': '吉',
    '福德|貪狼祿': '吉', '福德|武曲祿': '吉', '父母|祿存': '中', '子女|煞星多、星星多': '中', '官祿|文昌文曲': '吉',
  };
  function toneOfText(t) {
    if (NEG.some((w) => t.includes(w))) return '凶';
    if (POS.some((w) => t.includes(w))) return '吉';
    return '中';
  }
  const ALL_NAMED = [...Z.MAIN_STARS, ...GOOD, ...BAD, '天刑', '天姚', '紅鸞', '天喜', '咸池', '陰煞', '天哭', '天虛', '截空', '旬空', '大耗'];
  /** 條件字串 → 這一宮是否符合；無法判斷回傳 null */
  function condHolds(c, i, cond) {
    const raw = cond.replace(/^有/, '').trim();
    if (/流年|大限|流月|兩個大限|限/.test(raw)) return null;
    const stars = c.palaces[i].stars;
    const hua = natalHuaAt(c, i).map(([h]) => '化' + h);
    const one = (tok) => {
      const t = tok.trim();
      if (!t) return null;
      if (HUA.map((h) => '化' + h).includes(t)) return hua.includes(t);
      if (t === '空劫') return stars.includes('地空') || stars.includes('地劫');
      if (t === '火鈴') return stars.includes('火星') || stars.includes('鈴星');
      if (t === '羊陀') return stars.includes('擎羊') || stars.includes('陀羅');
      if (t === '煞星多') return BAD.filter((s) => stars.includes(s)).length >= 2;
      if (t === '煞忌多') return BAD.filter((s) => stars.includes(s)).length + (hua.includes('化忌') ? 1 : 0) >= 2;
      if (t === '吉祿多') return GOOD.filter((s) => stars.includes(s)).length + (hua.includes('化祿') ? 1 : 0) >= 2;
      if (ALL_NAMED.includes(t)) return stars.includes(t);
      const m = t.match(/^(.+?)(祿|權|科|忌)$/);
      if (m && Z.MAIN_STARS.concat(GOOD).includes(m[1])) return stars.includes(m[1]) && hua.includes('化' + m[2]) && natalQuad(c)[HUA.indexOf(m[2])] === m[1];
      return null;
    };
    if (raw.includes('+')) {
      const r = raw.split('+').map(one);
      if (r.some((x) => x === null)) return null;
      return r.every(Boolean);
    }
    if (raw.includes('、')) {
      const r = raw.split('、').map(one);
      if (r.some((x) => x === null)) return null;
      return r.some(Boolean);
    }
    const m2 = raw.match(/^化(祿|權|科|忌)(空劫|火鈴|羊陀)$/);
    if (m2) { const a = one('化' + m2[1]), b = one(m2[2]); return a && b; }
    return one(raw);
  }
  /** 簡少年宮位規則中，條件符合這一宮的原句 */
  function ruleMatches(c, i, teachers) {
    const name = c.palaces[i].name;
    const out = [];
    teachers.forEach((e) => {
      if (e.teacher !== '簡少年' || e.type !== 'palace_rule' || e.palace !== name) return;
      const lines = e.text || [];
      for (let k = 0; k < lines.length; k++) {
        const m = lines[k].match(/^[（(]([^）)]+)[）)](.*)$/);
        if (!m) continue;
        let result = m[2].trim();
        let j = k + 1;
        while (!result && j < lines.length && !/^[（(]/.test(lines[j])) { result = lines[j].trim(); j++; }
        if (!result) continue;
        const ok = condHolds(c, i, m[1]);
        if (ok) out.push({ rule: e.title, cond: m[1], text: result, tone: TONE_OVERRIDE[name + '|' + m[1]] || toneOfText(result), source: srcText(e.source) });
      }
    });
    return out;
  }

  // ---------------------------------------------------------------- 跡象
  function sign(palace, role, part, text, tone, weight, source) {
    return { palace, role, part, text, tone, weight, source };
  }
  /** 一宮的星曜跡象（主星、輔星、煞星、生年四化） */
  function starSigns(c, i, role, w, school, data, withQuotes) {
    const out = [];
    const name = c.palaces[i].name;
    const mains = mainsAt(c, i);
    const br = c.palaces[i].brightness || {};
    const opp = Z.opposite(i);
    if (mains.length) {
      out.push(sign(name, role, '主星', mains.map((s) => s + (br[s] ? '（' + br[s] + '）' : '')).join('、') + (school === 'dageng' && Object.keys(br).length ? '；旺陷不代表好壞（超準紫微牌 p015）' : ''), '中', w, ''));
    } else {
      out.push(sign(name, role, '主星', '空宮，借對宮 ' + (mainsAt(c, opp).join('、') || '—'), '中', w, ''));
    }
    const qMains = mains.length ? mains : mainsAt(c, opp);
    if (withQuotes) {
      const quotes = school === 'dageng' ? dagengStarQuotes(data.kb, qMains, name) : teacherStarQuotes(data.teachers, '簡少年', qMains, name);
      quotes.forEach((q) => out.push(sign(name, role, '原句', q.title + '：' + q.text, '中', w, q.source)));
    }
    GOOD.filter((s) => c.palaces[i].stars.includes(s)).forEach((s) => out.push(sign(name, role, '輔星', s, '吉', w, '')));
    BAD.filter((s) => c.palaces[i].stars.includes(s)).forEach((s) => out.push(sign(name, role, '煞星', s, '凶', w, '')));
    natalHuaAt(c, i).forEach(([h, s]) => {
      out.push(sign(name, role, '生年四化', s + '化' + h, HUA_TONE[h], w, ''));
      if (withQuotes) {
        sihuaQuotes(data.teachers, data.kb, school === 'dageng' ? '大耕' : '簡少年', h, name)
          .forEach((q) => out.push(sign(name, role, '原句', q.title + '：' + q.text, '中', w, q.source)));
      }
    });
    return out;
  }
  /** 宮干飛出與自化（只看事件宮與一起看的宮） */
  function flySigns(c, i, role, w, focus) {
    const out = [];
    const name = c.palaces[i].name;
    T().flyingFrom(c, i).forEach((m) => {
      if (m.self) return;
      const to = c.palaces[m.target].name;
      const clash = Z.opposite(m.target);
      let tone = '中';
      if (m.hua === '祿' && focus.includes(m.target)) tone = '吉';
      if (m.hua === '忌' && (focus.includes(m.target) || focus.includes(clash))) tone = '凶';
      out.push(sign(name, role, '宮干飛出', c.palaces[i].gan + '干' + m.star + '化' + m.hua + '入' + to + (m.hua === '忌' ? '（沖' + c.palaces[clash].name + '）' : ''), tone, w, ''));
    });
    T().selfHuaOf(c).filter((x) => x.palace === i).forEach((x) => {
      const bad = x.hua === '忌' || !x.centripetal;
      out.push(sign(name, role, '自化', x.kind + '自化' + x.hua + '（' + x.star + '）' + (x.centripetal ? '' : '：力量外洩'), bad ? '凶' : '吉', w, ''));
    });
    return out;
  }
  function patternSigns(c, i, role, w, patterns) {
    if (!patterns) return [];
    return Z.findPatterns(c, patterns).filter((h) => h.index === i)
      .map((h) => sign(c.palaces[i].name, role, '格局', h.name + '：' + h.reading, h.kind === '吉' ? '吉' : h.kind === '凶' ? '凶' : '中', w, srcText(h.source)));
  }
  const ANHE_TEXT = { 祿: '暗祿：不為人知的錢', 權: '暗權：實際上權力很大但沒人知道', 科: '暗科：專業圈、小圈子出名', 忌: '暗忌：不為人知的痛苦' };

  // ---------------------------------------------------------------- 簡少年版
  function readJian(c, palaces, data) {
    const E = idxOf(c, palaces[0]);
    const focus = palaces.map((p) => idxOf(c, p)).filter((i) => i >= 0);
    const signs = [];
    const roles = [['本宮', E, 1], ['對宮', Z.opposite(E), 1], ['三方', Z.sanhe(E)[0], 0.5], ['三方', Z.sanhe(E)[1], 0.5], ['暗合', Z.anhe(E), 1]];
    palaces.slice(1).forEach((p) => {
      const i = idxOf(c, p);
      if (i >= 0 && !roles.some((r) => r[1] === i)) roles.push(['一起看', i, 1]);
    });
    roles.forEach(([role, i, w]) => {
      const full = focus.includes(i);   // 事件宮與一起看的宮：完整列出原句、飛化、宮位規則、格局
      signs.push(...starSigns(c, i, role, w, 'jian', data, full));
      if (full) signs.push(...flySigns(c, i, role, w, focus));
      if (role === '暗合') natalHuaAt(c, i).forEach(([h]) => signs.push(sign(c.palaces[i].name, role, '暗合四化', ANHE_TEXT[h], HUA_TONE[h], w, '簡少年 ch11-26 p131')));
      if (full) {
        ruleMatches(c, i, data.teachers).forEach((r) => signs.push(sign(c.palaces[i].name, role, '宮位規則', '(' + r.cond + ')' + r.text + '（' + r.rule + '）', r.tone, w, r.source)));
        signs.push(...patternSigns(c, i, role, w, data.patterns));
      }
    });
    const pr = RL().palaceRelations(c, E);
    // 夾宮：格局已列出的同名夾不重複
    const named = new Set(signs.filter((x) => x.part === '格局').map((x) => x.text.split('：')[0]));
    pr.flank.pairs.filter((f) => f[3] && !named.has(f[0])).forEach((f) => signs.push(sign(c.palaces[E].name, '夾', '夾宮', f[0], f[1] === '吉' ? '吉' : f[1] === '凶' ? '凶' : '中', 1, '')));
    const r2 = (x) => Math.round(x * 100) / 100;
    const good = r2(signs.filter((s) => s.tone === '吉').reduce((a, s) => a + s.weight, 0));
    const bad = r2(signs.filter((s) => s.tone === '凶').reduce((a, s) => a + s.weight, 0));
    const others = [];
    focus.forEach((i) => {
      const qm = mainsAt(c, i).length ? mainsAt(c, i) : mainsAt(c, Z.opposite(i));
      others.push(...dagengStarQuotes(data.kb, qm, c.palaces[i].name), ...teacherStarQuotes(data.teachers, '吳明光', qm, c.palaces[i].name));
    });
    return { school: 'jian', signs, good, bad, weighted: true,
      note: '吉、凶依簡少年能量影響比例加權：本宮、對宮、暗合宮各 100%，三方各 50%（簡少年 ch11-26 p130）。',
      highlights: highlightsOf(c, E, signs), others };
  }

  // ---------------------------------------------------------------- 大耕版
  function readDageng(c, palaces, data, topicId, natal) {
    const E = idxOf(c, palaces[0]);
    const inner = palaces.length > 1 ? idxOf(c, palaces[1]) : Z.opposite(E);
    const focus = palaces.map((p) => idxOf(c, p)).filter((i) => i >= 0);
    const topic = TOPICS.find((t) => t.id === topicId);
    const signs = [];
    const step = (i, role) => {
      const name = c.palaces[i].name;
      if (natal) signs.push(sign(name, role, '宮位', '命盤起卦（' + natal.label + '）：看卦盤' + fullPalace(name), '中', 1, '大耕進階班 p16'));
      else if (topic) signs.push(sign(name, role, '宮位', '問「' + topic.label + '」看' + fullPalace(name) + '（' + topic.source + '）', '中', 1, ''));
      signs.push(...starSigns(c, i, role, 1, 'dageng', data, true));
      const o = Z.opposite(i);
      if (!focus.includes(o)) {
        const om = mainsAt(c, o);
        signs.push(sign(name, role, '對宮', c.palaces[o].name + '：' + (om.join('、') || '空宮'), '中', 1, ''));
        natalHuaAt(c, o).filter(([h]) => h === '忌').forEach(([, s]) => signs.push(sign(name, role, '對宮', '對宮' + s + '化忌沖本宮', '凶', 1, '')));
      }
      signs.push(...flySigns(c, i, role, 1, focus));
      signs.push(...patternSigns(c, i, role, 1, data.patterns));
    };
    step(E, '外顯');
    if (inner >= 0 && inner !== E) step(inner, '內心');
    // 三方四正（基本局勢結構）、暗合宮（潛在因素）：超準紫微牌 p016
    Z.sanhe(E).forEach((i) => {
      const name = c.palaces[i].name;
      signs.push(sign(name, '結構', '三方', name + '：' + (mainsAt(c, i).join('、') || '空宮'), '中', 1, ''));
      BAD.filter((s) => c.palaces[i].stars.includes(s)).forEach((s) => signs.push(sign(name, '結構', '煞星', s, '凶', 1, '')));
      GOOD.filter((s) => c.palaces[i].stars.includes(s)).forEach((s) => signs.push(sign(name, '結構', '輔星', s, '吉', 1, '')));
      natalHuaAt(c, i).forEach(([h, s]) => signs.push(sign(name, '結構', '生年四化', s + '化' + h, HUA_TONE[h], 1, '')));
    });
    const ah = Z.anhe(E);
    signs.push(sign(c.palaces[ah].name, '潛在', '暗合', c.palaces[ah].name + '：' + (mainsAt(c, ah).join('、') || '空宮'), '中', 1, ''));
    natalHuaAt(c, ah).forEach(([h, s]) => signs.push(sign(c.palaces[ah].name, '潛在', '暗合四化', s + '化' + h, HUA_TONE[h], 1, '')));
    const overlay = natal ? overlayHua(c, natal) : [];
    if (natal) signs.push(...natalSigns(c, E, inner, natal, overlay));
    const good = signs.filter((s) => s.tone === '吉').length;
    const bad = signs.filter((s) => s.tone === '凶').length;
    const others = [];
    focus.forEach((i) => {
      const qm = mainsAt(c, i).length ? mainsAt(c, i) : mainsAt(c, Z.opposite(i));
      others.push(...teacherStarQuotes(data.teachers, '簡少年', qm, c.palaces[i].name), ...teacherStarQuotes(data.teachers, '吳明光', qm, c.palaces[i].name));
    });
    return { school: 'dageng', signs, good, bad, weighted: false,
      note: natal
        ? '命盤起卦：在命主本命盤上立極（大耕進階班 p16），論卦要參詳「時」「空」環境因子。跡象同時存在，無所謂抵銷（大耕進階班 p6）；只列項數，不加權、不互相比較。'
        : '跡象同時存在，無所謂抵銷（大耕進階班 p6）；只列項數，不加權、不互相比較。疊宮（前因後果）要用運限盤，占卦盤只有一張，這次不看。',
      highlights: [...overlayHighlights(c, E, natal, overlay), ...highlightsOf(c, E, signs)], others };
  }

  // ---- 命盤起卦的入卦四化與 p16 檢查項（同 App）
  const PEACH_STARS = ['貪狼', '廉貞', '紅鸞', '天喜', '天姚', '咸池'];
  // 官非星與帶官非性質的化忌：同合盤關係判讀（大耕初階班 p90；簡少年天刑；吳明光第 19 節）
  const GUANFEI_STARS = ['廉貞', '天相', '破軍', '天刑'];
  const GUANFEI_JI = ['廉貞', '巨門', '天相', '文昌'];
  /** 入卦四化：[化, 星, 所在宮]（對方生年干或運限干；星不在盤上的略過） */
  function overlayHua(c, natal) {
    const g = natal.overlayGan;
    if (!Number.isInteger(g)) return [];
    const q = Z.sihuaQuad(g, c.school || c.geng);
    const out = [];
    HUA.forEach((h, k) => { const i = c.palaces.findIndex((p) => p.stars.includes(q[k])); if (i >= 0) out.push([h, q[k], i]); });
    return out;
  }
  const roleOf = (i, E, inner) => (i === E ? '外顯' : i === inner ? '內心' : Z.sanhe(E).includes(i) ? '結構' : i === Z.anhe(E) ? '潛在' : '入卦');
  function natalSigns(c, E, inner, natal, overlay) {
    const src = '大耕進階班 p16';
    const out = [];
    const label = String(natal.overlayLabel);
    overlay.forEach(([h, s, i]) => {
      const name = c.palaces[i].name;
      out.push(sign(name, roleOf(i, E, inner), '入卦四化', label + '：' + s + '化' + h + '入' + name + (h === '忌' ? '（沖' + c.palaces[Z.opposite(i)].name + '）' : ''), HUA_TONE[h], 1, src));
    });
    // p16 論卦檢查：桃花星、吉星的風險、化祿／祿存、官非星曜的組成（範圍：卦命宮的三方四正）
    const eName = c.palaces[E].name;
    const quad = [E, Z.opposite(E), ...Z.sanhe(E)];
    const at = (xs) => xs.map(([s, i]) => s + '（' + c.palaces[i].name + '）').join('、');
    const peach = [];
    quad.forEach((i) => PEACH_STARS.forEach((s) => { if (c.palaces[i].stars.includes(s)) peach.push([s, i]); }));
    out.push(sign(eName, '檢查', '桃花星', peach.length ? '桃花星：' + at(peach) : '三方四正沒有桃花星', '中', 1, src));
    const good = [];
    [E, Z.opposite(E)].forEach((i) => GOOD.forEach((s) => { if (c.palaces[i].stars.includes(s)) good.push([s, i]); }));
    if (good.length) out.push(sign(eName, '檢查', '吉星的風險', '吉星：' + at(good) + '——吉星也有風險，別只看好的一面', '中', 1, src));
    const lu = [];
    quad.forEach((i) => {
      natalHuaAt(c, i).forEach(([h, s]) => { if (h === '祿') lu.push(['生年' + s + '化祿', i]); });
      overlay.forEach(([h, s, j]) => { if (h === '祿' && j === i) lu.push(['入卦' + s + '化祿', i]); });
      if (c.palaces[i].stars.includes('祿存')) lu.push(['祿存', i]);
    });
    out.push(sign(eName, '檢查', '化祿祿存', lu.length ? at(lu) : '三方四正沒有化祿、祿存', lu.length ? '吉' : '中', 1, src));
    quad.forEach((i) => {
      const stars = c.palaces[i].stars;
      const gf = GUANFEI_STARS.filter((s) => stars.includes(s));
      const ji = [...natalHuaAt(c, i).filter(([h]) => h === '忌').map(([, s]) => s),
        ...overlay.filter(([h, , j]) => h === '忌' && j === i).map(([, s]) => s)];
      const jiGf = ji.filter((s) => GUANFEI_JI.includes(s));
      if (!gf.length && !jiGf.length) return;
      const ys = ['擎羊', '陀羅'].filter((s) => stars.includes(s));
      const heavy = ji.length > 0 || ys.length > 0;
      const parts = [];
      if (gf.length) parts.push('官非星：' + gf.join('、'));
      if (jiGf.length) parts.push(jiGf.join('、') + '化忌');
      if (heavy) parts.push('同宮有' + [...new Set([...ji.map((s) => s + '化忌'), ...ys])].join('、') + '，組合起來有官非風險（程式整理）');
      out.push(sign(c.palaces[i].name, '檢查', '官非星', parts.join('；'), heavy ? '凶' : '中', 1, src));
    });
    return out;
  }
  function overlayHighlights(c, E, natal, overlay) {
    if (!natal) return [];
    const ol = natal.overlayLabel;
    const out = [natal.label + '（大耕進階班 p16）：卦盤' + c.palaces[E].name + '代表所問的對象或事。'];
    overlay.forEach(([h, s, i]) => {
      if (i === E && h === '祿') out.push(ol + '的' + s + '化祿入' + c.palaces[E].name + '：對方帶來資源、好處。');
      if (i === E && h === '忌') out.push(ol + '的' + s + '化忌入' + c.palaces[E].name + '：在意、卡住的點在這裡。');
      if (i === Z.opposite(E) && h === '忌') out.push(ol + '的' + s + '化忌入' + c.palaces[i].name + '，沖' + c.palaces[E].name + '。');
    });
    return out;
  }

  function highlightsOf(c, E, signs) {
    const out = [];
    natalHuaAt(c, E).forEach(([h, s]) => {
      if (h === '忌') out.push('化忌（' + s + '）在事件宮' + c.palaces[E].name + '：這件事的卡點與在意之處在這裡。');
      if (h === '祿') out.push('化祿（' + s + '）在事件宮' + c.palaces[E].name + '：這件事有資源、有機會。');
    });
    natalHuaAt(c, Z.opposite(E)).filter(([h]) => h === '忌').forEach(([, s]) => out.push('對宮' + c.palaces[Z.opposite(E)].name + '的化忌（' + s + '）沖事件宮。'));
    if (!out.length) out.push('事件宮沒有生年祿、忌，看下方的星曜與宮干飛化。');
    return out;
  }

  /** 解卦：school 'jian' | 'dageng'；data = { kb: {id: entry}, teachers: [entries], patterns } */
  function read(chart, cast, school, data) {
    const palaces = cast.eventPalaces;
    return school === 'dageng' ? readDageng(chart, palaces, data, cast.topic, cast.natal || null) : readJian(chart, palaces, data);
  }

  // ---------------------------------------------------------------- 一事不二問
  const normQ = (q) => String(q || '').replace(/[\s，。、？！?!,.；;：:「」『』（）()]/g, '');
  /** Dice 係數（以字元多重集合計算） */
  function similarity(a, b) {
    const x = normQ(a), y = normQ(b);
    if (!x.length || !y.length) return 0;
    const cnt = {};
    for (const ch of x) cnt[ch] = (cnt[ch] || 0) + 1;
    let common = 0;
    for (const ch of y) if (cnt[ch] > 0) { cnt[ch]--; common++; }
    return 2 * common / (x.length + y.length);
  }
  /** 依版本找出重複的舊卦：簡少年版比對問題文字（未回饋、相似度 ≥ 0.8）；大耕版一個月內同一問題類型 */
  function repeatCheck(school, question, topic, records, nowIso) {
    const now = Date.parse(nowIso);
    return (records || []).filter((r) => {
      if (school === 'dageng') {
        const t = Date.parse(r.time);
        return r.topicId === topic && !isNaN(t) && now - t >= 0 && now - t <= 30 * 86400000;
      }
      return (r.outcome || '未回饋') === '未回饋' && similarity(question, r.question) >= 0.8;
    }).map((r) => ({ id: r.id, time: r.time, question: r.question }));
  }

  /** 判讀摘要文字（複製、AI 用；宮名用內部名稱） */
  function readingLines(cast, reading, question) {
    const lines = ['【紫微占卦（' + (reading.school === 'dageng' ? '大耕版' : '簡少年版') + '）】', '問題：' + question,
      '起卦：' + ({ zodiac: '生肖起卦 ' + cast.input, number: '數字起卦 ' + cast.input + '（' + cast.steps.join(' → ') + '）', natal: '命盤起卦 ' + cast.input + '（大耕進階班 p16）', time: '時間起卦（非教材做法）' }[cast.method]),
      '命宮：' + Z.ZHI[cast.branch] + '；事件宮：' + cast.eventPalaces.join('、'),
      '吉 ' + reading.good + '／凶 ' + reading.bad + '（' + reading.note + '）'];
    reading.highlights.forEach((h) => lines.push('・' + h));
    reading.signs.forEach((s) => lines.push('- [' + s.role + '｜' + s.part + '｜' + s.tone + '] ' + s.palace + '：' + s.text + (s.source ? '（' + s.source + '）' : '')));
    return lines;
  }

  const fmtN = (v) => String(v);
  /** 起卦結果 → 占卦紀錄（v2；舊欄位 verdict 留空、verdictTitle 放版本與吉凶數，讓舊的紀錄庫畫面照常列出） */
  function recordOf(cast, reading, question, timeIso, id) {
    const topic = TOPICS.find((t) => t.id === cast.topic) || TOPICS[TOPICS.length - 1];
    return {
      id, time: timeIso, topic: topic.label, topicId: topic.id, question,
      v: 2, school: reading.school, method: cast.method, input: cast.input, steps: cast.steps, branch: cast.branch,
      seed: cast.seed, birth: cast.birth, eventPalaces: cast.eventPalaces, range: cast.range,
      ...(cast.chartSchool ? { chartSchool: cast.chartSchool } : {}),
      ...(cast.natal ? { natal: cast.natal } : {}),
      tone: { good: reading.good, bad: reading.bad },
      verdict: '', verdictTitle: (reading.school === 'dageng' ? '大耕版' : '簡少年版') + '　吉 ' + fmtN(reading.good) + '／凶 ' + fmtN(reading.bad),
      palace: cast.eventPalaces[0], explanation: reading.highlights.join('\n'),
      signs: reading.signs.map((s) => '[' + s.role + '｜' + s.part + '｜' + s.tone + '] ' + s.palace + '：' + s.text),
      advice: [], category: topic.label, group: '', tags: [], notes: '', outcome: '未回饋',
    };
  }

  // ---------------------------------------------------------------- 數字推算（大耕進階班 p72；規劃文件第七節）
  /** 數字推算的單位（「自訂」由畫面另填）；時間單位換算成天數，用來比對問題的時間範圍 */
  const UNITS = ['天', '週', '月', '年', '萬元', '%'];
  const UNIT_DAYS = { 天: 1, 週: 7, 月: 30, 年: 365 };
  const RANGE_DAYS = { 一個月內: 30, 三個月內: 90, 半年內: 180 };
  /** 預設取數宮位：進財看財帛、福德；留財看子女、田宅；其他看事件宮與一起看的宮 */
  const numberPalaces = (topicId, eventPalaces) => (topicId === 'income' ? ['財帛', '福德']
    : topicId === 'saving' ? ['子女', '田宅'] : [...new Set(eventPalaces)]);
  /** 時間範圍在該單位下的上限；不是時間單位或「一年以上」回傳 null */
  function rangeLimit(range, unit) {
    const r = RANGE_DAYS[range], u = UNIT_DAYS[unit];
    return r == null || u == null ? null : r / u;
  }
  /** 取數宮位的地支與洛書數，及相加、相乘、相減（大減小）；range、unit 標出超出問題時間範圍的結果 */
  function numbers(c, palaces, range = '', unit = '') {
    const rows = [];
    for (const p of palaces) {
      const i = idxOf(c, p);
      if (i < 0 || rows.some((r) => r.palace === p)) continue;
      rows.push({ palace: p, zhi: Z.ZHI[i], n: LUOSHU[i] });
    }
    const ns = rows.map((r) => r.n), limit = rangeLimit(range, unit), combos = [];
    const add = (kind, expr, value) => combos.push({ kind, expr, value, over: limit != null && value > limit });
    if (ns.length === 1) add('本數', String(ns[0]), ns[0]);
    if (ns.length >= 2) {
      add('相加', ns.join(' + '), ns.reduce((a, b) => a + b, 0));
      add('相乘', ns.join(' × '), ns.reduce((a, b) => a * b, 1));
      for (let a = 0; a < ns.length; a++) {
        for (let b = a + 1; b < ns.length; b++) {
          const hi = Math.max(ns[a], ns[b]), lo = Math.min(ns[a], ns[b]);
          if (hi > lo) add('相減', hi + ' − ' + lo, hi - lo);
        }
      }
    }
    return {
      palaces: rows, combos, limit,
      notes: ['依事件大小判斷用哪一張盤、依客觀事實調整，不可一概而論（大耕進階班 p72）。',
        '洛書數：子1、丑8、寅8、卯3、辰4、巳4、午9、未2、申2、酉7、戌6、亥6；辰、未、戌、丑依後天八卦方位補齊。'],
    };
  }

  // ---------------------------------------------------------------- 回饋提醒與應驗統計（規劃文件 8.2）
  /** 回饋提醒預設天數：依問題時間範圍（一個月內 30、三個月內 90、半年內 180、一年以上 365；沒選範圍 30） */
  const remindDays = (range) => ({ 三個月內: 90, 半年內: 180, 一年以上: 365 }[range] || 30);
  const OUTCOME_KEYS = ['應驗', '部分應驗', '不準'];
  /** 應驗統計：只算新版（v2）已回饋的紀錄，依版本、起卦方式、問題類型分組；少於 5 筆不算比例（pct 為 null） */
  function outcomeStats(records) {
    const v2 = records.filter((r) => r.v === 2), judged = v2.filter((r) => OUTCOME_KEYS.includes(r.outcome));
    const row = (key, label, rs) => {
      const n = rs.length, counts = {};
      OUTCOME_KEYS.forEach((o) => { counts[o] = rs.filter((r) => r.outcome === o).length; });
      let pct = null;
      if (n >= 5) { pct = {}; OUTCOME_KEYS.forEach((o) => { pct[o] = Math.round(counts[o] * 100 / n); }); }
      return { key, label, n, counts, pct };
    };
    const group = (field, keys) => keys.filter(([k]) => judged.some((r) => r[field] === k))
      .map(([k, label]) => row(k, label, judged.filter((r) => r[field] === k)));
    return {
      judged: judged.length, pending: v2.length - judged.length, legacy: records.length - v2.length,
      total: row('all', '全部', judged),
      groups: [
        { by: 'school', label: '版本', rows: group('school', [['jian', '簡少年版'], ['dageng', '大耕版']]) },
        { by: 'method', label: '起卦方式', rows: group('method', [['zodiac', '生肖'], ['number', '數字'], ['time', '時間'], ['natal', '命盤']]) },
        { by: 'topicId', label: '問題類型', rows: group('topicId', TOPICS.map((t) => [t.id, t.label])) },
      ],
    };
  }

  // ---------------------------------------------------------------- 問 AI（規劃文件 6.4）
  const AI_PROMPTS = [
    '請依這張卦盤與事件宮，綜合解讀這件事的走向與關鍵卡點。',
    '吉象與凶象同時出現時，這件事該怎麼取捨與因應？',
    '依卦盤，這件事要注意哪些時機與人事？應期大約落在什麼時候？',
  ];
  /** 帶給 AI 助教的卦盤文字：問題、派別、事件宮、吉凶跡象、數字推算（大耕版）與卦盤本身（chartText 由畫面以 chart_text 產生） */
  function aiDoc(cast, reading, question, chartText, nums) {
    const lines = [cast.method === 'natal'
      ? '以下是一次紫微占卦的卦盤：用命主自己的本命盤依起卦地支重新立極（大耕進階班 p16，' + cast.input + '），卦盤命宮代表所問的對象或事；請只就這個問題解卦，不要當成命主本人的本命盤論個性或一生。'
      : '以下是一次紫微占卦的卦盤，不是任何人的本命盤：' + (cast.method === 'time' ? '以起卦當下時間排盤' : '亂序盤依起卦地支重新立極') +
      '，請只就這個問題解卦，不要當成本命盤論個性或一生。', '', ...readingLines(cast, reading, question)];
    if (nums && nums.combos.length) {
      lines.push('', '【數字推算（洛書九宮數，大耕進階班 p72）】',
        ...nums.palaces.map((p) => p.palace + '（' + p.zhi + '）＝' + p.n),
        ...nums.combos.map((x) => x.kind + '：' + x.expr + ' = ' + x.value));
    }
    // 亂序盤的命盤文字「命宮」一行是原盤命宮，改成起卦立極後的命宮
    lines.push('', '【卦盤】', cast.method === 'time' ? chartText
      : String(chartText).split('\n').map((l) => (l.startsWith('命宮：') ? '命宮（依起卦地支立極）：' + Z.ZHI[cast.branch] : l)).join('\n'));
    return lines.join('\n');
  }

  const api = { recordOf, ZODIAC, LUOSHU, TOPICS, NOTICES, RANGES, ADVICE, castBranch, rng, randomBirth, seedOf, makeCast, castChart,
    NATAL_LAYERS, natalCastOf,
    ruleMatches, condHolds, toneOfText, read, readJian, readDageng, similarity, repeatCheck, readingLines,
    UNITS, numberPalaces, rangeLimit, numbers, remindDays, outcomeStats, AI_PROMPTS, aiDoc };
  if (isNode) module.exports = api;
  else root.ZiweiZigua = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
