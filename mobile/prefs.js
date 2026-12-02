/* 顯示設定：宮名切換、中宮顯示內容、字級與字型（對應 flutter_app/lib/ziwei.dart PalaceNaming、
   center_panel.dart、display_prefs.dart；與 app/fixtures/prefs.json 對跑）
   瀏覽器：window.ZiweiPrefs；node：module.exports（需傳入 { Z, B, Shensha, Tools }）。 */
(function (root) {
  'use strict';

  // ---------------------------------------------------------------- 宮名切換（只換顯示，內部名稱不變）
  const FRIEND_OPTIONS = ['交友', '僕役'];
  const CAREER_OPTIONS = ['官祿', '事業'];
  const naming = { friend: '交友', career: '官祿' };

  function applyNaming(s) {
    naming.friend = FRIEND_OPTIONS.includes(s && s.palaceFriend) ? s.palaceFriend : '交友';
    naming.career = CAREER_OPTIONS.includes(s && s.palaceCareer) ? s.palaceCareer : '官祿';
  }

  /** 單一宮名的顯示名稱 */
  function pn(name) {
    if (name === '交友' || name === '僕役' || name === '奴僕') return naming.friend;
    if (name === '官祿' || name === '事業') return naming.career;
    return name;
  }

  /** 句子：帶「宮」的一律換；選「事業」時不帶宮的「官祿」也換（「官祿主」不動）；不帶宮的「交友」不動 */
  function palaceText(s) {
    s = String(s).replace(/(?:交友|僕役|奴僕)宮/g, naming.friend + '宮').replace(/(?:官祿|事業)宮/g, naming.career + '宮');
    return naming.career === '官祿' ? s : s.replace(/官祿(?!主)/g, naming.career);
  }

  // ---------------------------------------------------------------- 中宮顯示
  const CENTER_ITEMS = {
    title: '標題「紫微斗數命盤」', summary: '年干支・性別・五行局', solar: '西曆生日', lunar: '農曆生日',
    pillars: '四柱', nayin: '納音', jieqi: '出生節氣', baziTable: '八字四柱與十神（含藏干）', qiyun: '八字起運', strength: '日主強弱', ming: '命宮・身宮', mingzhu: '命主・身主', laiyin: '來因宮',
    annual: '流年（虛歲）', decade: '大限', small: '小限', doujun: '斗君', flow: '流月・流日・流時（有選才顯示）',
    custom: '自訂文字', layers: '運限層標籤', hint: '「點此看…」提示',
  };
  const CENTER_DEFAULT_ON = ['title', 'summary', 'solar', 'lunar', 'pillars', 'ming', 'annual', 'decade', 'custom', 'layers', 'hint', 'qiyun', 'strength'];

  /** 讀 centerLayout：未知與重複的丟掉，缺的依預設補在最後 */
  function centerLayoutOf(raw) {
    const out = [], seen = new Set();
    if (Array.isArray(raw)) {
      raw.forEach((e) => {
        if (e && CENTER_ITEMS[e.id] && !seen.has(e.id)) { seen.add(e.id); out.push({ id: e.id, on: e.on === true }); }
      });
    }
    Object.keys(CENTER_ITEMS).forEach((id) => { if (!seen.has(id)) out.push({ id, on: CENTER_DEFAULT_ON.includes(id) }); });
    return out;
  }

  const PLACEHOLDERS = {
    '姓名': '命盤姓名', '關係': '命盤關係', '分類': '命盤分類', '性別': '男／女', '年干支': '生年干支', '局數': '五行局',
    '命宮': '命宮地支', '身宮': '身宮所在宮名', '流年': '流年西元年', '流年干支': '流年干支', '虛歲': '流年虛歲',
    '大限': '目前大限歲數', '今天': '今天日期',
  };

  const expandText = (tpl, vars) => String(tpl).replace(/\{([^{}]{1,8})\}/g, (m, k) => (k in vars ? vars[k] : m));

  function make(deps) {
    const { Z, B, Shensha, Tools } = deps;
    const two = (n) => String(n).padStart(2, '0');

    function vars(x) {
      const c = x.chart, ov = x.ov, r = x.record || {};
      const t = x.today || new Date();
      const name = String(r.name || '').trim();
      return {
        '姓名': (x.privacy || x.ageOnly) && name ? '某君' : name,
        '關係': r.relationship || '', '分類': r.category || '', '性別': c.gender,
        '年干支': Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi], '局數': c.bureau,
        '命宮': Z.ZHI[c.mingIndex] + '宮', '身宮': pn(c.palaces[c.shenIndex].name),
        '流年': ov ? String(ov.year) : '', '流年干支': ov ? ov.annual.gz : '', '虛歲': ov ? String(ov.age) : '',
        '大限': ov ? ov.decade.label : '',
        '今天': t.getFullYear() + '-' + two(t.getMonth() + 1) + '-' + two(t.getDate()),
      };
    }

    /** 中宮各行：[kind, value, label]；kind = title | summary | row | text | layers | hint */
    function centerLines(x0, layout) {
      // ageOnly：投影／上課模式「只顯示歲數」，西曆一行改成虛歲、不列農曆（隱含隱私遮罩；同 App CenterContext.ageOnly）
      const x = x0.ageOnly ? { ...x0, privacy: true } : x0;
      const c = x.chart, ov = x.ov, out = [];
      const row = (label, value) => out.push({ kind: 'row', label, value });
      layout.filter((i) => i.on).forEach(({ id }) => {
        switch (id) {
          case 'title': out.push({ kind: 'title', label: '', value: '紫微斗數命盤' }); break;
          case 'summary':
            out.push({ kind: 'summary', label: '', value: Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi] + '年　' + c.gender + '命　' + c.bureau +
              (c.twinOrder === 2 ? '（次胎・遷移立極）' : c.twinOrder >= 3 ? '（第 ' + c.twinOrder + ' 胎・原盤' + c.school.multipleBirthPalace + '立極）' : '') });
            break;
          case 'solar': {
            if (x.ageOnly) { if (ov) row('年齡', '虛歲 ' + ov.age); break; }
            // chart.birthTime 沒補零（4:56），自己用時、分組
            const hm = two(c.birthSolar.h) + ':' + two(c.birthSolar.mi || 0);
            row('西曆', x.privacy ? '****-**-**  ' + hm : c.birthSolar.y + '-' + two(c.birthSolar.m) + '-' + two(c.birthSolar.d) + '  ' + hm);
            break;
          }
          case 'lunar':
            if (x.ageOnly) break;
            row('農曆', x.privacy ? Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi] + '年〔生辰隱匿〕'
              : c.lunar.year + '年' + (c.lunar.isLeap ? '閏' : '') + c.lunar.month + '月' + c.lunar.day + '日');
            break;
          case 'pillars': if (!x.privacy) row('四柱', B.pillarsText(B.ziweiPillars(c))); break;
          case 'nayin': if (!x.privacy) row('納音', B.nayinText(B.ziweiPillars(c))); break;
          case 'jieqi':
            if (!x.privacy) {
              const t = B.birthTerm(c);
              row('節氣', t.previous.name + '後' + Math.trunc(t.sinceMinutes / 1440) + '天');
            }
            break;
          case 'baziTable':
            if (!x.privacy) {
              const p = B.baziPillars(c);
              out.push({ kind: 'bazi', label: '八字', value: B.stemTenGods(p).join(' ') + '／' + B.pillarsText(p) + '／' + B.hiddenTenGods(p).map((e) => e.join('')).join(' ') });
            }
            break;
          case 'qiyun': if (!x.privacy) row('起運', B.baziLuckText(c)); break;
          case 'strength': if (!x.privacy) row('日主', B.dayStrengthText(c)); break;
          case 'ming': row('命宮', Z.ZHI[c.mingIndex] + '　身宮 ' + Z.ZHI[c.shenIndex]); break;
          case 'mingzhu': if (Shensha) row('命主', Shensha.mingZhu(c) + '　身主 ' + Shensha.shenZhu(c)); break;
          case 'laiyin':
            if (Tools) { const p = c.palaces[Tools.laiyinIndex(c)]; row('來因', pn(p.name) + ' ' + p.gan + p.zhi); }
            break;
          case 'annual': if (ov) row('流年', ov.year + '　' + ov.annual.gz + '年　虛歲 ' + ov.age); break;
          case 'decade': if (ov) row('大限', ov.decade.label + '　' + ov.decade.gz); break;
          case 'small':
            if (ov) { const i = ov.small.mingIndex; row('小限', Z.ZHI[i] + '宮・本命' + pn(c.palaces[i].name)); }
            break;
          case 'doujun': if (ov) row('斗君', Z.ZHI[ov.doujunIndex] + '宮'); break;
          case 'flow':
            if (x.monthLabel) row('流月', x.monthLabel);
            if (x.dayLabel) row('流日', x.dayLabel);
            if (x.hourLabel) row('流時', x.hourLabel);
            break;
          case 'custom': {
            const v = vars(x);
            [(x.record && x.record.centerNote) || '', x.sharedText || ''].forEach((t) => {
              const s = expandText(t, v).trim();
              if (s) out.push({ kind: 'text', label: '', value: s });
            });
            break;
          }
          case 'layers': out.push({ kind: 'layers', label: '', value: '' }); break;
          case 'hint': out.push({ kind: 'hint', label: '', value: '點此看節氣、命主身主、來因、斗君' }); break;
          default: break;
        }
      });
      return out;
    }

    return { centerLines, vars };
  }

  // ---------------------------------------------------------------- 字級與字型（PWA 用網頁字型，不打包）
  const TEXT_SCALES = [['極小', 0.85], ['小', 0.9], ['中', 1.0], ['中大', 1.1], ['大', 1.15], ['特大', 1.3]];
  const FONTS = [
    ['system', '系統預設', null, '手機內建字型'],
    ['huninn', '粉圓體', 'Huninn', '圓體，柔和好讀'],
    ['notosans', '思源黑體', 'Noto Sans TC', '標準黑體，清楚'],
    ['iansui', '芫荽', 'Iansui', '手寫楷風'],
    ['notoserif', '思源宋體', 'Noto Serif TC', '標準明體（宋體）'],
    ['wenkai', '霞鶩文楷', 'LXGW WenKai TC', '楷書，適合長文'],
    ['wenkaimono', '霞鶩文楷等寬', 'LXGW WenKai Mono TC', '楷書等寬版'],
    ['chocolate', '朱古力黑體', 'Chocolate Classical Sans', '傳統字形黑體'],
    ['cactus', '仙人掌明體', 'Cactus Classical Serif', '傳統字形明體'],
    ['chironhei', '昭源黑體', 'Chiron Hei HK', '香港字形黑體'],
    ['chironsung', '昭源宋體', 'Chiron Sung HK', '香港字形宋體'],
  ].map(([key, label, family, note]) => ({ key, label, family, note }));

  const fontByKey = (k) => FONTS.find((f) => f.key === k) || FONTS[0];
  const scaleOf = (v) => (TEXT_SCALES.some(([, x]) => x === +v) ? +v : 1);
  /** Google Fonts CSS 網址（瀏覽器第一次載入後會快取） */
  const fontCssUrl = (f) => (f.family ? 'https://fonts.googleapis.com/css2?family=' + f.family.replace(/ /g, '+') + '&display=swap' : null);

  // ---------------------------------------------------------------- 飛星箭頭樣式（對應 arrow_style.dart；顏色存 ARGB 整數，與 App 相同）
  const ARROW_HEADS = { swallow: '燕尾', triangle: '三角', open: '線條', dot: '圓點' };
  const LINE_WIDTHS = [['細', 1.4], ['中', 2.2], ['粗', 3.4]];
  const HUA_PALETTE = [0xFF107C41, 0xFF7A209E, 0xFF0078D4, 0xFFD83B01, 0xFFB3121B, 0xFFE91E63,
    0xFFF59E0B, 0xFF8D6E63, 0xFF0F766E, 0xFF3F51B5, 0xFF00ACC1, 0xFF37474F];
  const DEFAULT_HUA_COLORS = { '祿': 0xFF107C41, '權': 0xFF7A209E, '科': 0xFF0078D4, '忌': 0xFFD83B01 };
  const ARROW_DEFAULT = { width: 2.2, head: 'swallow', curved: true, halo: true, colors: DEFAULT_HUA_COLORS };
  const ARROW_PRESETS = {
    '經典': { width: 2.2, head: 'swallow', curved: true, halo: true },
    '簡約': { width: 1.4, head: 'open', curved: false, halo: false },
    '醒目': { width: 3.4, head: 'triangle', curved: true, halo: true },
  };

  /** 設定值 → 正規化樣式（壞值退回預設，規則同 ArrowStyle.fromJson） */
  function arrowStyleOf(raw) {
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return { ...ARROW_DEFAULT, colors: { ...DEFAULT_HUA_COLORS } };
    const c = raw.colors && typeof raw.colors === 'object' ? raw.colors : {};
    const colors = {};
    Object.keys(DEFAULT_HUA_COLORS).forEach((h) => { colors[h] = Number.isInteger(c[h]) ? c[h] : DEFAULT_HUA_COLORS[h]; });
    return {
      width: LINE_WIDTHS.some(([, w]) => w === raw.width) ? raw.width : 2.2,
      head: Object.prototype.hasOwnProperty.call(ARROW_HEADS, raw.head) ? raw.head : 'swallow',
      curved: typeof raw.curved === 'boolean' ? raw.curved : true,
      halo: typeof raw.halo === 'boolean' ? raw.halo : true,
      colors,
    };
  }
  const arrowPresetName = (s) => Object.keys(ARROW_PRESETS).find((k) => {
    const p = ARROW_PRESETS[k];
    return p.width === s.width && p.head === s.head && p.curved === s.curved && p.halo === s.halo;
  }) || null;
  const withPreset = (s, name) => ({ ...ARROW_PRESETS[name], colors: { ...s.colors } });
  const isDefaultArrow = (s) => arrowPresetName(s) === '經典' && Object.keys(DEFAULT_HUA_COLORS).every((h) => s.colors[h] === DEFAULT_HUA_COLORS[h]);
  /** ARGB 整數 → CSS 色碼 */
  const cssColor = (argb) => '#' + (argb & 0xFFFFFF).toString(16).padStart(6, '0');

  // ---------------------------------------------------------------- 十二宮飛化總表（對應 palace_tools.dart FlyingTable）
  const HUA_ORDER = ['祿', '權', '科', '忌'];
  function flyingTable(chart, flyingFrom) {
    const out = Array.from({ length: 12 }, (_, i) => flyingFrom(chart, i));
    const order = Array.from({ length: 12 }, (_, k) => ((chart.mingIndex - k) % 12 + 12) % 12);
    const into = (target, hua) => out.flat().filter((m) => m.target === target && (hua == null || m.hua === hua));
    const count = (target, hua) => into(target, hua).length;
    const birthHua = (i) => { const marks = new Set(Object.values(chart.palaces[i].sihua)); return HUA_ORDER.filter((h) => marks.has(h)); };
    const mostHit = (hua) => {
      const n = Array.from({ length: 12 }, (_, i) => count(i, hua));
      const top = Math.max(...n);
      return top === 0 ? [] : order.filter((i) => n[i] === top);
    };
    const clashInto = (target) => {
      const opp = (target + 6) % 12;
      return out.flat().filter((m) => m.hua === '忌' && m.target === opp);
    };
    const clashCount = (target) => clashInto(target).length;
    const mostClashed = () => {
      const n = Array.from({ length: 12 }, (_, i) => clashCount(i));
      const top = Math.max(...n);
      return top === 0 ? [] : order.filter((i) => n[i] === top);
    };
    return { out, order, into, count, birthHua, mostHit, clashInto, clashCount, mostClashed };
  }

  // 自訂顯示名稱（同 Flutter 版 lib/display_names.dart）：鍵為「組別:原名」，只改顯示，不進排盤、格局或教材查表
  const DISPLAY_NAME_GROUPS = {
    boshi: ['博士', '力士', '青龍', '小耗', '將軍', '奏書', '飛廉', '喜神', '病符', '大耗', '伏兵', '官府'],
    suiqian: ['歲建', '晦氣', '喪門', '貫索', '官符', '小耗', '大耗', '龍德', '白虎', '天德', '弔客', '病符'],
    jiangqian: ['將星', '攀鞍', '歲驛', '息神', '華蓋', '劫煞', '災煞', '天煞', '指背', '咸池', '月煞', '亡神'],
    brightness: ['廟', '旺', '得', '利', '平', '不', '閒', '陷'],
  };
  const DISPLAY_NAME_LABELS = { boshi: '博士十二神', suiqian: '歲前十二星', jiangqian: '將前十二星', brightness: '亮度分級' };
  let displayNames = {};
  function normalizeDisplayNames(raw) {
    const out = {};
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return out;
    Object.entries(DISPLAY_NAME_GROUPS).forEach(([g, ns]) => ns.forEach((n) => {
      const key = g + ':' + n, v = raw[key];
      if (typeof v !== 'string' || /[\x00-\x1f\x7f<>]/.test(v)) return;
      const value = v.trim();
      if (value && Array.from(value).length <= 8 && value !== n) out[key] = value;
    }));
    return out;
  }
  function applyDisplayNames(s) { displayNames = normalizeDisplayNames(s && s.displayNames); }
  function displayName(g, n) { return displayNames[g + ':' + n] || n; }
  function annotatedName(g, n) { const v = displayName(g, n); return v === n ? n : v + '〔' + n + '〕'; }

  // ---------------------------------------------------------------- 宮位邊框風格與星曜自訂色彩
  const BOARD_BORDER_STYLES = {
    classic: '經典實線',
    rounded: '圓角卡片',
    traditional: '古典雙線',
    minimal: '簡約無框',
  };
  function borderStyleOf(s) {
    const v = s && s.boardBorderStyle;
    return BOARD_BORDER_STYLES[v] ? v : 'classic';
  }

  const STAR_CATEGORIES = {
    major: '14 主星',
    auspicious: '六吉星',
    inauspicious: '六煞星',
    auxiliary: '雜曜神煞',
  };

  const STAR_COLOR_PRESETS = {
    classic: { name: '經典雅致', major: '#212121', auspicious: '#1976d2', inauspicious: '#c62828', auxiliary: '#616161' },
    imperial: { name: '皇家紫金', major: '#6a1b9a', auspicious: '#d48806', inauspicious: '#cf1322', auxiliary: '#595959' },
    vibrant: { name: '活力鮮明', major: '#0958d9', auspicious: '#389e0d', inauspicious: '#d4380d', auxiliary: '#722ed1' },
    darkGold: { name: '黑金曜石', major: '#ffd700', auspicious: '#e6a23c', inauspicious: '#f56c6c', auxiliary: '#909399' },
  };

  const DEFAULT_STAR_COLORS = { ...STAR_COLOR_PRESETS.classic };

  function starColorsOf(s) {
    const raw = (s && s.starColors) || {};
    const preset = (s && s.starPreset && STAR_COLOR_PRESETS[s.starPreset]) ? STAR_COLOR_PRESETS[s.starPreset] : null;
    const base = preset ? { ...preset } : { ...DEFAULT_STAR_COLORS };
    return {
      major: (typeof raw.major === 'string' && /^#[0-9a-fA-F]{6}$/.test(raw.major)) ? raw.major : base.major,
      auspicious: (typeof raw.auspicious === 'string' && /^#[0-9a-fA-F]{6}$/.test(raw.auspicious)) ? raw.auspicious : base.auspicious,
      inauspicious: (typeof raw.inauspicious === 'string' && /^#[0-9a-fA-F]{6}$/.test(raw.inauspicious)) ? raw.inauspicious : base.inauspicious,
      auxiliary: (typeof raw.auxiliary === 'string' && /^#[0-9a-fA-F]{6}$/.test(raw.auxiliary)) ? raw.auxiliary : base.auxiliary,
    };
  }

  // 自化微徽章風格與自化標記符號
  const SELF_HUA_BADGE_STYLES = {
    classic: '經典符號（向／↻）',
    circle: '微光環（⇥／↺）',
    arrow: '動態箭頭（➔／⟳）',
    badge: '精緻徽章（向心／離心）',
  };
  function selfHuaBadgeStyleOf(s) {
    const v = s && s.selfHuaBadgeStyle;
    return SELF_HUA_BADGE_STYLES[v] ? v : 'classic';
  }
  function selfHuaSymbol(centripetal, style) {
    const st = style || 'classic';
    if (st === 'circle') return centripetal ? '⇥' : '↺';
    if (st === 'arrow') return centripetal ? '➔' : '⟳';
    if (st === 'badge') return centripetal ? '向' : '離';
    return centripetal ? '向' : '↻';
  }

  // ---------------------------------------------------------------- 盤面字級分項、雜曜分組、盤面模式、自化顯示（同 board_style.dart）
  const BOARD_FONT_PARTS = { main: '主星', aux: '輔星與雜曜', name: '宮名與干支', period: '大限、運限與歲數', gods: '十二神與神煞' };
  const BOARD_FONT_STEPS = [['小', 0.85], ['標準', 1.0], ['大', 1.15], ['特大', 1.3]];
  function boardFontOf(s) {
    const raw = (s && s.boardFont && typeof s.boardFont === 'object') ? s.boardFont : {};
    const out = {};
    Object.keys(BOARD_FONT_PARTS).forEach((k) => {
      const v = raw[k];
      out[k] = typeof v === 'number' && BOARD_FONT_STEPS.some(([, x]) => Math.abs(x - v) < 0.001) ? v : 1;
    });
    return out;
  }
  const STAR_GROUP_LABELS = {
    jiangqian: '華蓋、劫煞、咸池', tiande: '天德、月德、龍德',
    misc: '其他乙級雜曜（紅鸞、天喜、天姚、天刑等）', periodHua: '運限四化與流曜',
    birthHua: '生年四化標記', zuoyou: '左輔、右弼', changqu: '文昌、文曲',
  };
  const STAR_GROUP_NOTES = {
    jiangqian: '與將前十二神同名同宮，開十二神時可隱藏避免重複',
    tiande: '與歲前十二神的天德、龍德同類，開十二神時可隱藏',
    misc: '六吉六煞、祿存天馬以外的宮格輔星',
    periodHua: '關閉後只標本命四化，不標大限、流年等運限四化與流月以下的流曜',
    birthHua: '關閉後不標本命（生年）祿權科忌，只看運限四化與自化（盤旁圖層「生年」）',
    zuoyou: '依生月安星；生月不確定時可先隱藏（盤旁圖層「左右」）',
    changqu: '依生時安星；時辰不確定時可先隱藏（盤旁圖層「昌曲」）',
  };
  const STAR_GROUP_NAMES = { jiangqian: ['華蓋', '劫煞', '咸池'], tiande: ['天德', '月德', '龍德'], zuoyou: ['左輔', '右弼'], changqu: ['文昌', '文曲'] };
  const COMPACT_AUX_STARS = ['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '祿存', '天馬'];
  function hiddenStarGroupsOf(s) {
    const raw = s && Array.isArray(s.hiddenStarGroups) ? s.hiddenStarGroups : [];
    return new Set(raw.filter((v) => STAR_GROUP_LABELS[v]));
  }
  /** 星名是否因分組開關而隱藏；auxStar 為宮格輔星（「其他乙級雜曜」只管這一類） */
  function starHidden(name, hidden, auxStar) {
    for (const k of Object.keys(STAR_GROUP_NAMES)) {
      if (STAR_GROUP_NAMES[k].includes(name)) return hidden.has(k);
    }
    return !!auxStar && hidden.has('misc') && !COMPACT_AUX_STARS.includes(name);
  }
  const BOARD_MODES = { sanhe: '三合', zihua: '自化', teach: '教學' };
  const BOARD_MODE_DESC = {
    sanhe: '三方四正與雜曜：完整盤（神煞雜曜、十二神、兩層運限宮名、每宮歲數與方位）',
    zihua: '看宮干自化：宮格邊緣畫自化箭頭（往外離心、往內向心），淡化雜曜與十二神',
    teach: '上課講解：主星與宮名放大，只留六吉六煞與四化，不列雜曜、歲數與方位',
  };
  const boardModeOf = (s) => (s && BOARD_MODES[s.boardMode] ? s.boardMode : null);
  /** 精簡度一起寫入的設定（鍵名同 App；PWA 的神煞、十二神、宮名層數另存，由 app.js 對應） */
  function densityPreset(k) {
    return { boardDensity: k, showShensha: k === 'full', showTwelveGods: k === 'full', palaceLabelLayers: k === 'full' ? 2 : 1,
      showPalaceAges: k === 'full', showDirections: k === 'full' };
  }
  function boardModePreset(mode) {
    if (mode === 'zihua') return { ...densityPreset('standard'), boardMode: 'zihua', selfHuaDisplay: 'arrow', hiddenStarGroups: ['misc'], boardFont: {} };
    if (mode === 'teach') return { ...densityPreset('compact'), boardMode: 'teach', selfHuaDisplay: 'badge', hiddenStarGroups: ['misc'], boardFont: { main: 1.3, name: 1.15 } };
    return { ...densityPreset('full'), boardMode: 'sanhe', selfHuaDisplay: 'badge', hiddenStarGroups: [], boardFont: {} };
  }
  const SELF_HUA_DISPLAYS = { badge: '宮名旁徽章', arrow: '宮格邊緣箭頭' };
  const selfHuaDisplayOf = (s) => (s && s.selfHuaDisplay === 'arrow' ? 'arrow' : 'badge');
  /** 盤面隱藏的四化（星曜四化小標籤、自化箭頭與徽章、飛星連線）；同 App self_hua_geometry.dart hiddenHuaOf */
  const hiddenHuaOf = (s) => (s && Array.isArray(s.hiddenHua) ? ['祿', '權', '科', '忌'].filter((h) => s.hiddenHua.includes(h)) : []);
  /** 向心自化畫成由對宮穿過中宮的長線 */
  const selfHuaLongOf = (s) => !!(s && s.selfHuaLong === true);
  /** 逐步揭露盤面：宮名 → 主星 → 四化 → 輔星煞星 → 運限（同 App board_style.dart revealSteps） */
  const REVEAL_STEPS = ['宮名', '主星', '四化', '輔煞', '運限'];
  const REVEAL_STEP_DESC = ['只留宮名與宮干支，讓學員先猜', '加上十四主星（空宮標借對宮）', '加上生年、運限四化與自化、飛星',
    '加上六吉六煞、雜曜、神煞與十二神', '加上大限歲數、運限宮名與流曜（完整盤）'];
  /** 投影時盤面字級：主星、宮名放大 1.2 倍，其餘 1.1 倍（同 App board_style.dart projectorFont） */
  const projectorFont = (f) => { const out = {}; Object.keys(f).forEach((k) => { out[k] = f[k] * (k === 'main' || k === 'name' ? 1.2 : 1.1); }); return out; };
  /** 投影時中宮只顯示虛歲（設定 projectorAgeOnly，隨備份） */
  const projectorAgeOnlyOf = (s) => !!(s && s.projectorAgeOnly === true);
  /** 聚焦遮罩：選了宮位時，本宮、三方四正、夾宮、暗合以外的宮調暗（同 App board_style.dart focusMaskOf） */
  const focusMaskOf = (s) => !!(s && s.focusMask === true);
  const BOARD_LAYOUTS = { classic: '現代卡片', traditional: '傳統直書' };
  const BOARD_LAYOUT_DESC = {
    classic: '現代卡片：橫排星曜、圓角標籤與自動收合（+N），手機單手好讀',
    traditional: '傳統直書：星曜由上而下直排配正下方亮度與實底四化、居中歲數列、底邊宮名干支分置及中宮四柱直書',
  };
  const boardLayoutOf = (s) => (s && BOARD_LAYOUTS[s.boardLayout] ? s.boardLayout : 'classic');

  const api = {
    BOARD_FONT_PARTS, BOARD_FONT_STEPS, boardFontOf, STAR_GROUP_LABELS, STAR_GROUP_NOTES, STAR_GROUP_NAMES, COMPACT_AUX_STARS,
    hiddenStarGroupsOf, starHidden, BOARD_MODES, BOARD_MODE_DESC, boardModeOf, densityPreset, boardModePreset,
    SELF_HUA_DISPLAYS, selfHuaDisplayOf, hiddenHuaOf, selfHuaLongOf, focusMaskOf, projectorFont, projectorAgeOnlyOf, REVEAL_STEPS, REVEAL_STEP_DESC, BOARD_LAYOUTS, BOARD_LAYOUT_DESC, boardLayoutOf,
    SELF_HUA_BADGE_STYLES, selfHuaBadgeStyleOf, selfHuaSymbol,
    BOARD_BORDER_STYLES, borderStyleOf, STAR_CATEGORIES, STAR_COLOR_PRESETS, DEFAULT_STAR_COLORS, starColorsOf,
    DISPLAY_NAME_GROUPS, DISPLAY_NAME_LABELS, normalizeDisplayNames, applyDisplayNames, displayName, annotatedName,
    FRIEND_OPTIONS, CAREER_OPTIONS, naming, applyNaming, pn, palaceText,
    CENTER_ITEMS, CENTER_DEFAULT_ON, centerLayoutOf, PLACEHOLDERS, expandText,
    TEXT_SCALES, FONTS, fontByKey, scaleOf, fontCssUrl, make,
    ARROW_HEADS, LINE_WIDTHS, HUA_PALETTE, DEFAULT_HUA_COLORS, ARROW_DEFAULT, ARROW_PRESETS, arrowStyleOf, arrowPresetName,
    withPreset, isDefaultArrow, cssColor, HUA_ORDER, flyingTable,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else {
    root.ZiweiPrefs = api;
    root.ZiweiPrefs.center = make({ Z: root.Ziwei, B: root.Bazi, Shensha: root.Shensha, Tools: root.ZiweiTools });
  }
}(typeof globalThis !== 'undefined' ? globalThis : this));
