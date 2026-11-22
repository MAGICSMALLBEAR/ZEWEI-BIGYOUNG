// mobile/shensha.js - 33 顆神煞雜曜計算與意涵
// 安星法依《紫微斗數全書》中州派通行表；與 flutter_app/lib/shensha.dart 完全一致

(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory();
  } else {
    root.Shensha = factory();
  }
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const SHENSHA_LIST = [
    // 年支系
    { name: '孤辰', basis: '年支', kind: '凶', meaning: '孤獨感、人緣疏離，男命較忌；落夫妻宮感情易聚少離多。' },
    { name: '寡宿', basis: '年支', kind: '凶', meaning: '寡言內向、易感孤單，女命較忌；落夫妻宮宜晚婚。' },
    { name: '破碎', basis: '年支', kind: '凶', meaning: '耗損、事情易破局或物品損壞，防虎頭蛇尾。' },
    { name: '華蓋', basis: '年支', kind: '中', meaning: '玄學、天上掉東西（簡少年）；宗教藝術天分，清高孤傲。' },
    { name: '天哭', basis: '年支', kind: '凶', meaning: '憂愁、悲傷、多淚；與天虛同見更重。' },
    { name: '天虛', basis: '年支', kind: '凶', meaning: '虛耗、空想、外強中乾。' },
    { name: '龍池', basis: '年支', kind: '吉', meaning: '才藝、文雅、工藝巧思；利考試。' },
    { name: '鳳閣', basis: '年支', kind: '吉', meaning: '才華、儀表、喜裝扮；與龍池同主科名。' },
    { name: '蜚廉', basis: '年支', kind: '凶', meaning: '蟲、八卦（簡少年）；口舌是非、小人。' },
    { name: '天空', basis: '年支', kind: '凶', meaning: '理想化、空想，易財物落空。' },
    { name: '大耗', basis: '年支', kind: '凶', meaning: '破耗、花費大；財帛宮見之宜控制開支。' },
    { name: '天德', basis: '年支', kind: '吉', meaning: '逢凶化吉，得貴人庇蔭。' },
    { name: '月德', basis: '年支', kind: '吉', meaning: '逢凶化吉，性情溫和。' },
    { name: '年解', basis: '年支', kind: '吉', meaning: '解除災厄，化解官非糾紛。' },
    // 年干系
    { name: '天官', basis: '年干', kind: '吉', meaning: '貴顯、名聲地位，易得長官提拔。' },
    { name: '天福', basis: '年干', kind: '吉', meaning: '福氣、享受、福壽。' },
    { name: '天廚', basis: '年干', kind: '吉', meaning: '口福、美食、烹飪天分。' },
    { name: '截空', basis: '年干', kind: '凶', meaning: '某段時間忽然停止再繼續（簡少年）；該宮事項易中斷。' },
    { name: '旬空', basis: '年干支', kind: '凶', meaning: '消失一段時間（簡少年）；吉星減力，凶星也減凶。' },
    // 月系
    { name: '天巫', basis: '生月', kind: '吉', meaning: '升遷、遺產、宗教靈感。' },
    { name: '天月', basis: '生月', kind: '凶', meaning: '主病，身體易有小恙。' },
    { name: '陰煞', basis: '生月', kind: '凶', meaning: '小人暗害、陰邪之事。' },
    { name: '解神', basis: '生月', kind: '吉', meaning: '解厄，化解糾紛與訴訟。' },
    // 日系
    { name: '三台', basis: '生日', kind: '吉', meaning: '地位、排場，利升遷；與八座成對更佳。' },
    { name: '八座', basis: '生日', kind: '吉', meaning: '地位、排場，利升遷；與三台成對更佳。' },
    { name: '恩光', basis: '生日', kind: '吉', meaning: '受恩寵、特殊榮譽與提拔。' },
    { name: '天貴', basis: '生日', kind: '吉', meaning: '貴人、貴氣、受敬重。' },
    // 時系
    { name: '台輔', basis: '生時', kind: '吉', meaning: '輔佐助力，地位提升。' },
    { name: '封誥', basis: '生時', kind: '吉', meaning: '受封賞、名譽、證照。' },
    // 命身系
    { name: '天才', basis: '命宮', kind: '吉', meaning: '聰明才智、反應快。' },
    { name: '天壽', basis: '身宮', kind: '吉', meaning: '長壽、穩重老成。' },
    { name: '天傷', basis: '交友宮', kind: '凶', meaning: '固定在交友宮，主虛耗損失；大限流年行經須防損。' },
    { name: '天使', basis: '疾厄宮', kind: '凶', meaning: '固定在疾厄宮，主災病；大限流年行經注意健康。' },
  ];

  const EXTENDED_SHENSHA_LIST = [
    { name: '月馬', basis: '生月', kind: '吉', meaning: '生月天馬，主近期差旅、走動、遷動、求財活躍；與生年天馬同宮時驛馬動能倍增。' },
    { name: '副截空', basis: '年干', kind: '凶', meaning: '截路空亡之副空（傍空），力量約為正空之半，主行事偶有阻延、稍受牽絆。' },
    { name: '副旬空', basis: '年干支', kind: '凶', meaning: '旬中空亡之副空（傍空），力量約為正空之半，主該宮事項略顯虛浮或進展遲滯。' },
    { name: '月破', basis: '生月', kind: '凶', meaning: '生月地支對沖之宮，古法用於月令相沖避忌，該宮主暗耗、謀事宜防波折。' },
    { name: '天赦', basis: '生季', kind: '吉', meaning: '天赦星，主天降恩澤、遇難呈祥、逢凶化吉，能化解刑煞災非與冤愆。' },
    { name: '劫煞', basis: '年支', kind: '凶', meaning: '年支劫煞，主突發波折、阻礙生變、財物受奪，喜見吉曜化解。' },
  ];

  const SHENSHA_BY_NAME = {};
  [...SHENSHA_LIST, ...EXTENDED_SHENSHA_LIST].forEach(s => { SHENSHA_BY_NAME[s.name] = s; });

  function _m(v) { return ((v % 12) + 12) % 12; }

  const TIANGUAN = [7, 4, 5, 2, 3, 9, 11, 9, 10, 6];
  const TIANFU = [9, 8, 0, 11, 3, 2, 6, 5, 6, 5];
  const TIANCHU = [5, 6, 0, 5, 6, 8, 2, 6, 9, 11];
  const FEILIAN = [8, 9, 10, 5, 6, 7, 2, 3, 4, 11, 0, 1];
  const DAHAO = [7, 6, 9, 8, 11, 10, 1, 0, 3, 2, 5, 4];
  const TIANYUE = [10, 5, 4, 2, 7, 3, 11, 7, 2, 6, 10, 2];

  // 地支常數：子=0, 丑=1, 寅=2, 卯=3, 辰=4, 巳=5, 午=6, 未=7, 申=8, 酉=9, 戌=10, 亥=11
  const YIN = 2, CHEN = 4, SI = 5, WU = 6, YOU = 9, XU = 10;

  function jiekong(yg) {
    const pair = [8, 6, 4, 2, 0][yg % 5];
    return pair + (yg % 2 === 1 ? 1 : 0);
  }

  function fujiekong(yg) {
    const pair = [8, 6, 4, 2, 0][yg % 5];
    return pair + (yg % 2 === 1 ? 0 : 1);
  }

  function xunkong(yg, yz) {
    const start = _m(yz - yg);
    const a = _m(start + 10);
    const b = _m(start + 11);
    return (a % 2 === 0) === (yg % 2 === 0) ? a : b;
  }

  function fuxunkong(yg, yz) {
    const start = _m(yz - yg);
    const a = _m(start + 10);
    const b = _m(start + 11);
    return (a % 2 === 0) === (yg % 2 === 0) ? b : a;
  }

  /**
   * 計算 33 顆神煞雜曜（及可選的延伸古法小星）在 12 地支宮位的位置（0=子, 1=丑, ..., 11=亥）
   */
  function shenshaPositions(params) {
    const yg = params.yearGan;
    const yz = params.yearZhi;
    const m = params.month - 1; // 0-based
    const day = params.day;
    const hz = params.hourZhi;
    const mingIndex = params.mingIndex;
    const shenIndex = params.shenIndex;
    const stepDir = params.shenshaRule === '陰陽順逆' ? (params.dayunDirection || 1) : 1;

    const zuofu = _m(CHEN + m);
    const youbi = _m(XU - m);
    const chang = _m(XU - hz);
    const qu = _m(CHEN + hz);
    const jiaoyou = _m(mingIndex - 7);
    const jie = _m(mingIndex - 5);

    const out = {
      '孤辰': [2, 5, 8, 11][Math.floor(((yz + 1) / 3)) % 4],
      '寡宿': [10, 1, 4, 7][Math.floor(((yz + 1) / 3)) % 4],
      '破碎': [5, 1, 9][yz % 3],
      '華蓋': [4, 1, 10, 7][yz % 4],
      '天哭': _m(WU - yz),
      '天虛': _m(WU + yz),
      '龍池': _m(CHEN + yz),
      '鳳閣': _m(XU - yz),
      '蜚廉': FEILIAN[yz],
      '天空': _m(yz + 1),
      '大耗': DAHAO[yz],
      '天德': _m(YOU + yz),
      '月德': _m(SI + yz),
      '年解': _m(XU - yz),
      '天官': TIANGUAN[yg],
      '天福': TIANFU[yg],
      '天廚': TIANCHU[yg],
      '截空': jiekong(yg),
      '旬空': xunkong(yg, yz),
      '天巫': [5, 8, 2, 11][m % 4],
      '天月': TIANYUE[m],
      '陰煞': [2, 0, 10, 8, 6, 4][m % 6],
      '解神': [8, 10, 0, 2, 4, 6][Math.floor(m / 2)],
      '三台': _m(zuofu + stepDir * (day - 1)),
      '八座': _m(youbi - stepDir * (day - 1)),
      '恩光': _m(chang + day - 2),
      '天貴': _m(qu + day - 2),
      '台輔': _m(WU + hz),
      '封誥': _m(YIN + hz),
      '天才': _m(mingIndex + stepDir * yz),
      '天壽': _m(shenIndex + stepDir * yz),
      '天傷': jiaoyou,
      '天使': jie,
    };
    if (params.includeExtended) {
      out['月馬'] = [8, 5, 2, 11][m % 4];
      out['副截空'] = fujiekong(yg);
      out['副旬空'] = fuxunkong(yg, yz);
      out['月破'] = _m(m + 8);
      out['天赦'] = [2, 6, 8, 0][Math.floor(m / 3)];
      out['劫煞'] = [5, 2, 11, 8][yz % 4];
    }
    return out;
  }

  /**
   * 計算命盤中各宮位包含的神煞雜曜清單
   * @param {Object} chart - 由 ziwei.js 生成的 Chart 物件
   * @param {boolean} [includeExtended=false] - 是否納入延伸古法小星
   * @returns {Array<Array<string>>} 長度 12 的陣列，索引 0~11 對應子~亥宮位中的神煞名稱清單
   */
  function shenshaByPalace(chart, includeExtended = false) {
    const pos = shenshaPositions({
      yearGan: chart.yearGan,
      yearZhi: chart.yearZhi,
      month: chart.month,
      day: chart.lunar.day,
      hourZhi: chart.hourZhiIndex !== undefined ? chart.hourZhiIndex : chart.hourZhi,
      mingIndex: chart.mingIndex,
      shenIndex: chart.shenIndex,
      shenshaRule: chart.school && chart.school.shenshaRule,
      dayunDirection: chart.dayunDirection,
      includeExtended: includeExtended,
    });

    const out = Array.from({ length: 12 }, () => []);
    const list = includeExtended ? [...SHENSHA_LIST, ...EXTENDED_SHENSHA_LIST] : SHENSHA_LIST;
    list.forEach(s => {
      const pIdx = pos[s.name];
      if (pIdx !== undefined && pIdx >= 0 && pIdx < 12) {
        out[pIdx].push(s.name);
      }
    });
    return out;
  }


  // ---------------------------------------------------------- 命主、身主、十二神
  // 與 Flutter 版 lib/shensha.dart 同一套表；與 iztro 300 張盤對照（gods_test.mjs）
  const MING_ZHU = ['貪狼', '巨門', '祿存', '文曲', '廉貞', '武曲', '破軍', '武曲', '廉貞', '文曲', '祿存', '巨門'];
  const SHEN_ZHU = ['火星', '天相', '天梁', '天同', '文昌', '天機', '火星', '天相', '天梁', '天同', '文昌', '天機'];
  const mingZhu = (c) => MING_ZHU[c.mingIndex];
  const shenZhu = (c) => SHEN_ZHU[c.yearZhi];

  const TWELVE_GOD_GROUPS = [
    { key: "changsheng", label: "長生十二神", rule: "依五行局起長生（水土申、木亥、金巳、火寅），陽男陰女順行、陰男陽女逆行",
      names: ["長生", "沐浴", "冠帶", "臨官", "帝旺", "衰", "病", "死", "墓", "絕", "胎", "養"],
      meanings: [
        "生機萌發，該宮事項有開始、有成長。",
        "如嬰孩洗浴，主桃花、喜打扮，也主不穩定。",
        "漸成形象，重儀表、名聲，事有雛形。",
        "自立當家，能力發揮，事業漸成。",
        "氣勢最盛，主強旺；過剛易折。",
        "盛極轉衰，力量減退，宜守成。",
        "氣弱，該宮事項力不從心，注意健康。",
        "氣盡，事情停滯，宜沉潛等待。",
        "收藏、儲蓄；財宮見之主守財。",
        "斷絕，人事緣分易斷，須另起爐灶。",
        "孕育新機，事在醞釀，未成形。",
        "休養生息，受照顧、培養。"
      ] },
    { key: "boshi", label: "博士十二神", rule: "由祿存起博士，陽男陰女順行、陰男陽女逆行",
      names: ["博士", "力士", "青龍", "小耗", "將軍", "奏書", "飛廉", "喜神", "病符", "大耗", "伏兵", "官府"],
      meanings: [
        "聰明、學識，利文書考試。",
        "權勢、有力量，主擔當。",
        "喜氣、進財，事有好消息。",
        "小破財、小耗損。",
        "威猛、衝勁，也主急躁。",
        "文書、奏章，利申請與發表。",
        "孤立、小人、是非。",
        "吉慶、喜事。",
        "小病、拖延不順。",
        "破財、耗損較大。",
        "暗中阻礙、被扯後腿。",
        "官非、口舌、文書糾紛。"
      ] },
    { key: "suiqian", label: "歲前十二星", rule: "由太歲地支起歲建，一律順行（本命看生年支，流年看流年支）",
      names: ["歲建", "晦氣", "喪門", "貫索", "官符", "小耗", "大耗", "龍德", "白虎", "天德", "弔客", "病符"],
      meanings: [
        "太歲所在，一年主事之宮，吉凶皆加重。",
        "晦暗不明，運勢阻滯、心情鬱悶。",
        "喪服、孝事，注意長輩健康。",
        "牽連、束縛、被綁住。",
        "官司、口舌、文書是非。",
        "小破財、小損失。",
        "破財、耗損較大。",
        "貴人、逢凶化吉。",
        "血光、意外、官災，宜謹慎。",
        "福德庇蔭，逢凶化吉。",
        "弔喪、悲傷、遠方消息。",
        "疾病、身體小恙。"
      ] },
    { key: "jiangqian", label: "將前十二星", rule: "依太歲三合局起將星（寅午戌午、申子辰子、巳酉丑酉、亥卯未卯），一律順行",
      names: ["將星", "攀鞍", "歲驛", "息神", "華蓋", "劫煞", "災煞", "天煞", "指背", "咸池", "月煞", "亡神"],
      meanings: [
        "權威、領導，有掌權之象。",
        "功名、升遷，得助力。",
        "遷移、出行、變動。",
        "消沉、意志不振，宜休養。",
        "孤高、玄學藝術天分。",
        "劫奪、破財、被侵佔。",
        "災禍、意外，宜防範。",
        "刑剋長上、壓力大。",
        "背後議論、被中傷。",
        "桃花、酒色。",
        "陰暗、小人、不順。",
        "失落、遺失、耗損。"
      ] }
  ];
  const GROUP_BY_KEY = Object.fromEntries(TWELVE_GOD_GROUPS.map((g) => [g.key, g]));
  // 長生起點：水二局、土五局申，木三局亥，金四局巳，火六局寅
  const CHANGSHENG_START = { '水二局': 8, '木三局': 11, '金四局': 5, '土五局': 8, '火六局': 2 };
  // 將星：寅午戌在午、申子辰在子、巳酉丑在酉、亥卯未在卯
  const jiangxingOf = (zhi) => [0, 9, 6, 3][zhi % 4];
  function ring(names, start, dir) {
    const out = new Array(12);
    for (let k = 0; k < 12; k++) out[_m(start + dir * k)] = names[k];
    return out;
  }
  const suiqianOf = (taisui) => ring(TWELVE_GOD_GROUPS[2].names, taisui, 1);
  const jiangqianOf = (taisui) => ring(TWELVE_GOD_GROUPS[3].names, jiangxingOf(taisui), 1);
  function twelveGodsOf(c) {
    const lucun = c.palaces.findIndex((p) => p.stars.includes('祿存'));
    return {
      changsheng: ring(TWELVE_GOD_GROUPS[0].names, CHANGSHENG_START[c.bureau], c.dayunDirection),
      boshi: ring(TWELVE_GOD_GROUPS[1].names, lucun, c.dayunDirection),
      suiqian: suiqianOf(c.yearZhi),
      jiangqian: jiangqianOf(c.yearZhi),
    };
  }
  function twelveGodMeaning(key, name) {
    const g = GROUP_BY_KEY[key];
    return g.meanings[g.names.indexOf(name)];
  }

  return {
    list: SHENSHA_LIST,
    extendedList: EXTENDED_SHENSHA_LIST,
    byName: SHENSHA_BY_NAME,
    jiekong: jiekong,
    fujiekong: fujiekong,
    xunkong: xunkong,
    fuxunkong: fuxunkong,
    shenshaPositions: shenshaPositions,
    shenshaByPalace: shenshaByPalace,
    MING_ZHU, SHEN_ZHU, mingZhu, shenZhu,
    TWELVE_GOD_GROUPS, twelveGodsOf, suiqianOf, jiangqianOf, twelveGodMeaning,
  };
});
