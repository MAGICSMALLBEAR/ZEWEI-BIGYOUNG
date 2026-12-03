/**
 * 紫微斗數引擎（JavaScript 版）
 * 與 app/ziwei.py、app/lunar.py、app/periods.py 逐條對應，可用 parity test 對跑。
 * 純計算、無外部依賴，瀏覽器與 Node 都可執行。
 */
(function (root) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };

  const GAN = '甲乙丙丁戊己庚辛壬癸';
  const ZHI = '子丑寅卯辰巳午未申酉戌亥';
  const ZI = 0, CHOU = 1, YIN = 2, MAO = 3, CHEN = 4, SI = 5, WU = 6,
        WEI = 7, SHEN = 8, YOU = 9, XU = 10, HAI = 11;

  const PALACE_NAMES = ['命宮', '兄弟', '夫妻', '子女', '財帛', '疾厄',
                        '遷移', '交友', '官祿', '田宅', '福德', '父母'];
  const MAIN_ZIWEI = ['紫微', '天機', '太陽', '武曲', '天同', '廉貞'];
  const MAIN_TIANFU = ['天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍'];
  const MAIN_STARS = MAIN_ZIWEI.concat(MAIN_TIANFU);

  const NAYIN = ['金', '火', '木', '土', '金', '火', '水', '土', '金', '木',
                 '水', '土', '火', '木', '水', '金', '火', '木', '土', '金',
                 '火', '水', '土', '金', '木', '水', '土', '火', '木', '水'];
  const BUREAU = { '水二局': 2, '木三局': 3, '金四局': 4, '土五局': 5, '火六局': 6 };
  const WUHU = { 0: 2, 5: 2, 1: 4, 6: 4, 2: 6, 7: 6, 3: 8, 8: 8, 4: 0, 9: 0 };
  const SIHUA = {
    0: ['廉貞', '破軍', '武曲', '太陽'], 1: ['天機', '天梁', '紫微', '太陰'],
    2: ['天同', '天機', '文昌', '廉貞'], 3: ['太陰', '天同', '天機', '巨門'],
    4: ['貪狼', '太陰', '右弼', '天機'], 5: ['武曲', '貪狼', '天梁', '文曲'],
    6: ['太陽', '武曲', '天同', '天相'], 7: ['巨門', '太陽', '文曲', '文昌'],
    8: ['天梁', '紫微', '左輔', '武曲'], 9: ['破軍', '巨門', '太陰', '貪狼'],
  };
  const KUIYUE = { 0: [CHOU, WEI], 4: [CHOU, WEI], 6: [CHOU, WEI], 1: [ZI, SHEN],
                   5: [ZI, SHEN], 2: [HAI, YOU], 3: [HAI, YOU], 7: [WU, YIN],
                   8: [MAO, SI], 9: [MAO, SI] };
  const LUCUN = { 0: YIN, 1: MAO, 2: SI, 4: SI, 3: WU, 5: WU, 6: SHEN, 7: YOU, 8: HAI, 9: ZI };
  const TIANMA = { 2: SHEN, 6: SHEN, 10: SHEN, 8: YIN, 0: YIN, 4: YIN,
                   5: HAI, 9: HAI, 1: HAI, 11: SI, 3: SI, 7: SI };
  const HUOXING = { 2: CHOU, 6: CHOU, 10: CHOU, 8: YIN, 0: YIN, 4: YIN,
                    5: MAO, 9: MAO, 1: MAO, 11: YOU, 3: YOU, 7: YOU };
  const LINGXING = { 2: MAO, 6: MAO, 10: MAO, 8: XU, 0: XU, 4: XU,
                     5: XU, 9: XU, 1: XU, 11: XU, 3: XU, 7: XU };
  const XIAOXIAN_START = { 2: CHEN, 6: CHEN, 10: CHEN, 8: XU, 0: XU, 4: XU,
                           5: WEI, 9: WEI, 1: WEI, 11: CHOU, 3: CHOU, 7: CHOU };
  const KUIYUE_OPTIONS = {
    '通行午寅': '辛年天魁在午、天鉞在寅（大耕／iztro／全書通行；預設）',
    '文墨寅午': '辛年天魁在寅、天鉞在午（文墨天機／簡少年講義）',
  };
  function kuiyueOf(gan, kuiyueRule) {
    return (gan === 7 && kuiyueRule === '文墨寅午') ? [YIN, WU] : KUIYUE[gan];
  }
  // 庚／戊／壬干四化派別（預設值＝大耕講義）
  const GENG_VARIANTS = {
    '陽武同相': ['太陽', '武曲', '天同', '天相'],
    '陽武陰同': ['太陽', '武曲', '太陰', '天同'],
  };
  const DEFAULT_GENG = '陽武同相';
  const WU_VARIANTS = {
    '貪陰右機': ['貪狼', '太陰', '右弼', '天機'],
    '貪陰陽機': ['貪狼', '太陰', '太陽', '天機'],
  };
  const DEFAULT_WU = '貪陰右機';
  const REN_VARIANTS = {
    '梁紫左武': ['天梁', '紫微', '左輔', '武曲'],
    '梁紫府武': ['天梁', '紫微', '天府', '武曲'],
  };
  const DEFAULT_REN = '梁紫左武';
  const GUI_VARIANTS = {
    '破巨陰貪': ['破軍', '巨門', '太陰', '貪狼'],
    '破巨陽貪': ['破軍', '巨門', '太陽', '貪狼'],
  };
  const DEFAULT_GUI = '破巨陰貪';

  // 自訂十干四化（門派設定 customSihua；同 ziwei.dart normalizeCustomSihua）
  const SIHUA_STAR_CHOICES = ['紫微', '天機', '太陽', '武曲', '天同', '廉貞', '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍',
    '左輔', '右弼', '文昌', '文曲'];
  /** 「干:祿,權,科,忌」以分號分隔、依甲到癸排序；不合規的干略過，同干以後者為準；空字串＝不自訂 */
  function normalizeCustomSihua(raw) {
    const out = {};
    String(raw == null ? '' : raw).split(';').forEach((part) => {
      const kv = part.split(':');
      if (kv.length !== 2) return;
      const g = kv[0].trim();
      const gan = g.length === 1 ? GAN.indexOf(g) : -1;
      const stars = kv[1].split(',').map((s) => s.trim());
      if (gan < 0 || stars.length !== 4 || new Set(stars).size !== 4 || !stars.every((s) => SIHUA_STAR_CHOICES.includes(s))) return;
      out[gan] = stars;
    });
    return Object.keys(out).map(Number).sort((a, b) => a - b).map((g) => GAN[g] + ':' + out[g].join(',')).join(';');
  }
  const customSihuaCache = {};
  /** 自訂四化：{ 天干索引: [祿, 權, 科, 忌] }（只含有自訂的干） */
  function parseCustomSihua(raw) {
    const key = String(raw == null ? '' : raw);
    if (customSihuaCache[key]) return customSihuaCache[key];
    const out = {};
    const norm = normalizeCustomSihua(key);
    if (norm) norm.split(';').forEach((part) => { const kv = part.split(':'); out[GAN.indexOf(kv[0])] = kv[1].split(','); });
    customSihuaCache[key] = out;
    return out;
  }

  function sihuaQuad(gan, gengOrSchool, school) {
    const sch = school || (gengOrSchool && typeof gengOrSchool === 'object' ? gengOrSchool : null);
    if (sch && sch.customSihua) {
      const c = parseCustomSihua(sch.customSihua)[gan];
      if (c) return c;
    }
    const geng = sch ? sch.geng : gengOrSchool;
    if (gan === 6) return GENG_VARIANTS[geng || DEFAULT_GENG];
    if (gan === 4 && sch && WU_VARIANTS[sch.wu]) return WU_VARIANTS[sch.wu];
    if (gan === 8 && sch && REN_VARIANTS[sch.ren]) return REN_VARIANTS[sch.ren];
    if (gan === 9 && sch && GUI_VARIANTS[sch.gui]) return GUI_VARIANTS[sch.gui];
    return SIHUA[gan];
  }

  // 門派設定（與 Flutter 版 School 相同；預設值＝大耕講義，排出的盤與舊版完全相同）
  const LATE_ZI_OPTIONS = {
    '隔日': '晚子時（23:00 後）日期算隔天（大耕講義）',
    '當日': '晚子時仍用當天日期，時辰同為子時',
  };
  const LEAP_OPTIONS = {
    '本月': '閏月視同本月（例：閏四月＝四月）',
    '下月': '閏月整個月視為下個月',
    '月中': '閏月 1–15 日算本月，16 日起算下個月',
  };
  const HUOLING_OPTIONS = {
    '全書順行': '火星、鈴星皆自起點宮順數至生時（大耕／全書通行）',
    '火順鈴逆': '火星順數至生時，鈴星逆數至生時',
    '陰男陽女逆': '陽男陰女火鈴順數，陰男陽女火鈴皆逆數（部分古法）',
  };
  const TIANMA_OPTIONS = {
    '年馬': '依生年地支三合起天馬（通行）',
    '月馬': '依生月地支三合起天馬（寅月申、卯月巳…）',
  };
  const XIAOXIAN_OPTIONS = {
    '男順女逆': '男命順行、女命逆行（通行）',
    '皆順': '男女小限皆順行',
  };
  const SHENSHA_RULE_OPTIONS = {
    '通行順數': '天才天壽順數年支；三台順數、八座逆數生日（全書／中州）',
    '陰陽順逆': '天才天壽及三台八座皆依陽男陰女順、陰男陽女逆',
  };
  const YEAR_SWITCH_OPTIONS = {
    '正月初一': '年干支與安星以農曆正月初一為界（傳統紫微通行）',
    '立春': '依太陽到達黃經 315° 立春時刻換年干支（部分派別／與八字同步）',
  };
  const FLOW_STAR_LEVEL_OPTIONS = {
    '精簡祿羊陀': '流月／流日／流時只排祿存、擎羊、陀羅（大耕入門班／預設）',
    '完整十流曜': '流月／流日／流時排齊祿羊陀魁鉞昌曲馬鸞喜十流曜',
  };
  const BRIGHTNESS_SCHOOL_OPTIONS = {
    '全書': '依《紫微斗數全書》傳統廟旺利陷表（含 14 主星＋核心輔煞＋重要雜曜共 60 星，預設）',
    '中州': '依中州派五檔制（廟旺平閒陷）調整後亮度表（含 14 主星＋六吉六煞＋祿馬）',
  };
  const CHART_MODE_OPTIONS = {
    '天盤': '以本命命宮立極排十二宮（標準本命盤）',
    '地盤': '中州地盤（後天盤）：以身宮作命宮立極重排十二宮職稱',
    '人盤': '中州人盤（精神盤）：以原命福德宮作命宮立極重排十二宮職稱',
  };
  // 閏月預設「月中」（0.23.0 起，與 iztro 等多數排盤程式相同；教材未規定）
  const CHILDHOOD_OPTIONS = { '全書童限': '起運前依《全書》安童限訣', '小限': '起運前看小限，不另起大限四化與流曜' };
  const MULTIPLE_BIRTH_PALACE_OPTIONS = Object.fromEntries(PALACE_NAMES.map((n) => [n, '以原盤' + n + '立命（第三胎起手動指定）']));
  const DEFAULT_SCHOOL = {
    geng: DEFAULT_GENG,
    wu: DEFAULT_WU,
    ren: DEFAULT_REN,
    gui: DEFAULT_GUI,
    lateZi: '隔日',
    leap: '月中',
    huoLing: '全書順行',
    kuiyue: '通行午寅',
    tianma: '年馬',
    xiaoxian: '男順女逆',
    shenshaRule: '通行順數',
    yearSwitch: '正月初一',
    flowStarLevel: '精簡祿羊陀',
    brightnessSchool: '全書',
    chartMode: '天盤',
    childhood: '全書童限',
    multipleBirthPalace: '命宮',
    customSihua: '',
  };

  /** 讀設定；不認得的值退回預設 */
  function schoolFrom(opts) {
    const o = opts || {};
    const pick = (key, map, dflt) => (map[o[key]] ? o[key] : dflt);
    return {
      geng: pick('geng', GENG_VARIANTS, DEFAULT_GENG),
      wu: pick('wu', WU_VARIANTS, DEFAULT_WU),
      ren: pick('ren', REN_VARIANTS, DEFAULT_REN),
      gui: pick('gui', GUI_VARIANTS, DEFAULT_GUI),
      lateZi: pick('lateZi', LATE_ZI_OPTIONS, '隔日'),
      leap: pick('leap', LEAP_OPTIONS, '月中'),
      huoLing: pick('huoLing', HUOLING_OPTIONS, '全書順行'),
      kuiyue: pick('kuiyue', KUIYUE_OPTIONS, '通行午寅'),
      tianma: pick('tianma', TIANMA_OPTIONS, '年馬'),
      xiaoxian: pick('xiaoxian', XIAOXIAN_OPTIONS, '男順女逆'),
      shenshaRule: pick('shenshaRule', SHENSHA_RULE_OPTIONS, '通行順數'),
      yearSwitch: pick('yearSwitch', YEAR_SWITCH_OPTIONS, '正月初一'),
      flowStarLevel: pick('flowStarLevel', FLOW_STAR_LEVEL_OPTIONS, '精簡祿羊陀'),
      brightnessSchool: pick('brightnessSchool', BRIGHTNESS_SCHOOL_OPTIONS, '全書'),
      chartMode: pick('chartMode', CHART_MODE_OPTIONS, '天盤'),
      childhood: pick('childhood', CHILDHOOD_OPTIONS, '全書童限'),
      multipleBirthPalace: pick('multipleBirthPalace', MULTIPLE_BIRTH_PALACE_OPTIONS, '命宮'),
      customSihua: normalizeCustomSihua(typeof o.customSihua === 'string' ? o.customSihua : ''),
    };
  }

  /** 依閏月設定取「排盤用的月份」 */
  function effectiveMonth(month, isLeap, day, rule) {
    if (!isLeap) return month;
    const next = month % 12 + 1;
    if (rule === '下月') return next;
    if (rule === '月中') return day >= 16 ? next : month;
    return month;
  }

  // 流曜：流昌流曲依天干；祿羊陀魁鉞依天干；馬鸞喜依地支
  const LIU_CHANG = { 0: SI, 1: WU, 2: SHEN, 3: YOU, 4: SHEN, 5: YOU, 6: HAI, 7: ZI, 8: YIN, 9: MAO };
  const LIU_QU = { 0: YOU, 1: SHEN, 2: WU, 3: SI, 4: WU, 5: SI, 6: MAO, 7: YIN, 8: ZI, 9: HAI };
  const FLOW_STARS = ['祿', '羊', '陀', '魁', '鉞', '昌', '曲', '馬', '鸞', '喜'];

  function flowStars(gan, zhi, prefix, kuiyueRule) {
    const lu = LUCUN[gan];
    const luan = (MAO - zhi + 12) % 12;
    const ky = kuiyueOf(gan, kuiyueRule);
    const pos = { '祿': lu, '羊': (lu + 1) % 12, '陀': (lu + 11) % 12,
                  '魁': ky[0], '鉞': ky[1],
                  '昌': LIU_CHANG[gan], '曲': LIU_QU[gan],
                  '馬': TIANMA[zhi], '鸞': luan, '喜': (luan + 6) % 12 };
    const out = {};
    FLOW_STARS.forEach((k) => { out[prefix + k] = pos[k]; });
    return out;
  }

  const LIUHE = { 0: 1, 1: 0, 2: 11, 11: 2, 3: 10, 10: 3, 4: 9, 9: 4, 5: 8, 8: 5, 6: 7, 7: 6 };

  // 雜曜與星曜屬性：與 app/ziwei.py 的 MINOR_STARS / XIANCHI / BRIGHTNESS / STAR_WUXING 相同
  const MINOR_STARS = ['地空', '地劫', '天刑', '天姚', '咸池'];
  const XIANCHI = { 2: MAO, 6: MAO, 10: MAO, 8: YOU, 0: YOU, 4: YOU,
                    5: WU, 9: WU, 1: WU, 11: ZI, 3: ZI, 7: ZI };
  // 第 i 個字＝該星在地支 i（子起）的亮度；'-' 表示不會落在該宮
  const BRIGHTNESS = {
    '紫微': '平廟旺旺得旺廟廟旺旺得旺', '天機': '廟陷得旺利平廟陷得旺利平',
    '太陽': '陷不旺廟旺旺旺得得平不陷', '武曲': '旺廟得利廟平旺廟得利廟平',
    '天同': '旺不利平平廟陷不旺平平廟', '廉貞': '平利廟平利陷平利廟平利陷',
    '天府': '廟廟廟得廟得旺廟得旺廟得', '太陰': '廟廟旺陷陷陷不不利旺旺廟',
    '貪狼': '旺廟平利廟陷旺廟平利廟陷', '巨門': '旺不廟廟陷旺旺不廟廟陷旺',
    '天相': '廟廟廟陷得得廟得廟陷得得', '天梁': '廟旺廟廟廟陷廟旺陷得廟陷',
    '七殺': '旺廟廟旺廟平旺廟廟旺廟平', '破軍': '廟旺得陷旺平廟旺得陷旺平',
    '文昌': '得廟陷利得廟陷利得廟陷利', '文曲': '得廟平旺得廟陷旺得廟陷旺',
    // 鈴星亮度已逐宮核對簡少年講義 12 張文墨天機截圖（子陷丑得寅廟卯利辰陷巳得午廟未利申陷酉得戌廟亥利），與主流全書口徑一致
    '火星': '陷得廟利陷得廟利陷得廟利', '鈴星': '陷得廟利陷得廟利陷得廟利',
    '擎羊': '陷廟-陷廟-陷廟-陷廟-', '陀羅': '-廟陷-廟陷-廟陷-廟陷',
    // 13 顆核心輔煞與乙級星
    '左輔': '旺廟廟陷廟平旺廟平陷廟不', '右弼': '廟廟旺陷廟平旺廟不陷廟平',
    '天魁': '旺旺-廟--廟----旺', '天鉞': '--旺--旺-旺廟廟--',
    '祿存': '廟-廟廟-廟廟-廟廟-廟', '天馬': '--旺--平--旺--平',
    '地空': '平陷陷平陷廟廟平廟廟陷陷', '地劫': '陷陷平平陷不廟平廟平平陷',
    '紅鸞': '廟陷旺廟廟旺旺陷廟旺陷廟', '天喜': '旺陷廟旺陷廟廟陷旺廟陷旺',
    '天刑': '平陷廟廟平陷平陷陷廟廟陷', '天姚': '陷平旺廟陷平平旺陷廟廟陷',
    '咸池': '陷--平--陷--平--',
    // 27 顆重要雜曜（供 starBrightness 查詢與神煞詳情顯示）
    '大耗': '旺平陷不平陷旺平陷不平陷', '解神': '廟平廟廟廟旺廟平不旺廟平',
    '截空': '陷不陷平陷廟廟廟廟廟--', '副截空': '陷不陷平陷廟廟廟廟廟--',
    '旬空': '陷平陷平陷廟廟陷廟廟陷平', '副旬空': '陷平陷平陷廟廟陷廟廟陷平',
    '天官': '--平旺旺旺廟廟-平平旺', '天福': '平-旺平-旺平-廟廟-廟',
    '三台': '平廟平陷廟平旺廟旺廟旺平', '八座': '陷廟廟平旺廟旺平廟廟平廟',
    '恩光': '平廟平廟廟平廟旺平陷廟不', '天貴': '廟旺平旺旺平廟旺陷廟旺平',
    '天才': '旺平廟旺陷廟旺平廟旺陷廟', '天壽': '平廟旺陷廟平平旺旺平廟旺',
    '龍池': '旺平平廟廟陷不廟平廟陷旺', '鳳閣': '廟平廟旺陷廟平陷不廟廟旺',
    '天空': '陷平陷平廟廟廟陷旺旺陷平', '天哭': '平廟平廟平不陷平廟不平平',
    '天虛': '陷廟旺廟陷旺平陷廟旺陷平', '孤辰': '--平--陷--平--陷',
    '寡宿': '-平--陷--不--陷-', '破碎': '-陷---陷---平--',
    '華蓋': '-陷--廟--陷--平-', '天德': '廟廟平平廟旺旺廟平不廟平',
    '年解': '廟得廟廟廟旺廟得利旺廟得', '天傷': '陷平平陷平平陷陷平平平旺',
    '天使': '陷陷平平陷平平平平陷陷旺',
  };
  // 中州派五檔制（廟旺平閒陷）：14 主星＋六吉六煞＋祿存天馬共 28 顆核心星
  const ZHONGZHOU_BRIGHTNESS = {
    '紫微': '平廟廟旺陷旺廟廟旺平閒旺',
    '天機': '廟陷旺旺廟平廟陷平旺廟平',
    '太陽': '陷陷旺廟旺旺廟平閒閒陷陷',
    '武曲': '旺廟閒陷廟平旺廟平旺廟平',
    '天同': '旺陷閒廟平廟陷陷旺平平廟',
    '廉貞': '平旺廟閒旺陷平廟廟平旺陷',
    '天府': '廟廟廟平廟平旺廟平陷廟旺',
    '太陰': '廟廟閒陷閒陷陷平平旺旺廟',
    '貪狼': '旺廟平閒廟陷旺廟平平廟陷',
    '巨門': '旺旺廟廟平平旺陷廟廟旺旺',
    '天相': '廟廟廟陷旺平旺閒廟陷閒平',
    '天梁': '廟旺廟廟旺陷廟旺陷閒旺陷',
    '七殺': '旺廟廟陷旺平旺旺廟閒廟平',
    '破軍': '廟旺陷旺旺閒廟廟陷陷旺平',
    '左輔': '旺廟廟陷廟平旺廟平陷廟閒',
    '右弼': '廟廟旺陷廟平旺廟閒陷廟平',
    '文昌': '旺廟陷平旺廟陷平旺廟陷旺',
    '文曲': '廟廟平旺廟廟陷旺平廟陷旺',
    '天魁': '旺旺-廟--廟----旺',
    '天鉞': '--旺--旺-旺廟廟--',
    '祿存': '旺-廟旺-廟旺-廟旺-廟',
    '天馬': '--旺--平--旺--平',
    '火星': '平旺廟平閒旺廟閒陷陷廟平',
    '鈴星': '陷陷廟廟旺旺廟旺旺陷廟廟',
    '擎羊': '陷廟-陷廟-平廟-陷廟-',
    '陀羅': '-廟陷-廟陷-廟陷-廟陷',
    '地空': '平陷陷平陷廟廟平廟廟陷陷',
    '地劫': '陷陷平平陷閒廟平廟平平旺',
  };
  const brightnessTableFor = (brightnessSchool) => (brightnessSchool === '中州' ? ZHONGZHOU_BRIGHTNESS : BRIGHTNESS);
  const starBrightness = (star, zhiIndex, brightnessSchool = '全書') => {
    const t = brightnessTableFor(brightnessSchool)[star] || '';
    const ch = t.charAt(((zhiIndex % 12) + 12) % 12);
    return ch && ch !== '-' ? ch : '';
  };
  const STAR_WUXING = {
    '紫微': '陰土', '天機': '陰木', '太陽': '陽火', '武曲': '陰金',
    '天同': '陽水', '廉貞': '陰火', '天府': '陽土', '太陰': '陰水',
    '貪狼': '陽木', '巨門': '陰水', '天相': '陽水', '天梁': '陽土',
    '七殺': '陽金', '破軍': '陰水',
    '文昌': '陰金', '文曲': '陰水', '左輔': '陽土', '右弼': '陰水',
    '天魁': '陽火', '天鉞': '陰火', '祿存': '陰土', '天馬': '陽火',
    '擎羊': '陽金', '陀羅': '陰金', '火星': '陽火', '鈴星': '陰火',
    '地空': '陰火', '地劫': '陽火',
    '紅鸞': '陰水', '天喜': '陽水', '天姚': '陰水', '天刑': '陽火', '咸池': '陰水',
  };
  const ZHI_WUXING = '水土木木土火火土金金土水';

  const BRIGHTNESS_WEIGHTS = {
    '廟': 2.0, '旺': 1.5, '得': 1.0, '利': 0.5, '平': 0.0, '不': -1.0, '閒': -1.0, '陷': -2.0,
  };
  const brightnessScore = (b) => (b && BRIGHTNESS_WEIGHTS[b] != null ? BRIGHTNESS_WEIGHTS[b] : 0.0);
  const WUXING_CYCLE = '木火土金水';
  const starElement = (star) => {
    const wx = STAR_WUXING[star];
    return wx && wx.length >= 2 ? wx.charAt(1) : '';
  };
  function wuxingRelation(star, palaceIndex) {
    const se = starElement(star);
    const pe = ZHI_WUXING.charAt(palaceIndex % 12);
    const si = se ? WUXING_CYCLE.indexOf(se) : -1;
    const pi = pe ? WUXING_CYCLE.indexOf(pe) : -1;
    if (si < 0 || pi < 0) return { label: '', weight: 0.0 };
    if (si === pi) return { label: '比旺', weight: 0.5 };
    if ((pi + 1) % 5 === si) return { label: '宮生星', weight: 1.0 };
    if ((si + 1) % 5 === pi) return { label: '星生宮', weight: 0.5 };
    if ((si + 2) % 5 === pi) return { label: '星剋宮', weight: -0.5 };
    return { label: '宮剋星', weight: -1.0 };
  }
  function palaceStrengthSummary(chart, palaceIndex, title) {
    const p = chart.palaces[palaceIndex];
    let mains = p.stars.filter((s) => MAIN_STARS.includes(s));
    let borrowed = false;
    if (!mains.length) {
      borrowed = true;
      mains = chart.palaces[opposite(palaceIndex)].stars.filter((s) => MAIN_STARS.includes(s));
    }
    if (!mains.length) return { score: 0.0, note: '' };
    let total = 0.0;
    const parts = [];
    mains.forEach((s) => {
      let b = (p.brightness && p.brightness[s]) || '';
      if (!b) {
        const bTable = brightnessTableFor(chart.school && chart.school.brightnessSchool);
        const t = bTable[s] || '';
        const ch = t.charAt(palaceIndex);
        if (ch && ch !== '-') b = ch;
      }
      const rel = wuxingRelation(s, palaceIndex);
      total += (brightnessScore(b) + rel.weight) * (borrowed ? 0.7 : 1.0);
      parts.push(s + b + '(' + (rel.label || '平') + ')');
    });
    const tier = total >= 2.5 ? '得地助旺' : total >= 0.5 ? '平穩順氣' : total > -1.5 ? '中性微耗' : '落陷受剋';
    const label = title || p.name;
    const note = '【廟旺五行】' + label + '（' + ZHI[palaceIndex] + ZHI_WUXING.charAt(palaceIndex) + '）：' + (borrowed ? '借 ' : '') + parts.join('、') + ' → ' + tier;
    return { score: total, note };
  }

  // ------------------------------------------------------------ JD / 曆法
  const TZ = 8 / 24;

  function jdFromYmd(y, m, d, hours) {
    let yy = y, mm = m;
    if (mm <= 2) { yy -= 1; mm += 12; }
    const a = Math.floor(yy / 100);
    const b = 2 - a + Math.floor(a / 4);
    return Math.floor(365.25 * (yy + 4716)) + Math.floor(30.6001 * (mm + 1))
      + d + (hours || 0) / 24 + b - 1524.5;
  }

  function dateFromJd(jd) {
    const z = Math.floor(jd + 0.5);
    const f = jd + 0.5 - z;
    const alpha = Math.floor((z - 1867216.25) / 36524.25);
    const a = z + 1 + alpha - Math.floor(alpha / 4);
    const b = a + 1524;
    const c = Math.floor((b - 122.1) / 365.25);
    const d = Math.floor(365.25 * c);
    const e = Math.floor((b - d) / 30.6001);
    const day = b - d - Math.floor(30.6001 * e) + f;
    const month = e < 14 ? e - 1 : e - 13;
    const year = month > 2 ? c - 4716 : c - 4715;
    const di = Math.floor(day);
    const frac = day - di;
    return { y: year, m: month, d: di, hours: frac * 24 };
  }

  const rad = (x) => x * Math.PI / 180;
  const sin = (x) => Math.sin(rad(x));

  function deltaT(year) {
    let t;
    if (year < 1700) { t = year - 1600; return 120 - 0.9808*t - 0.01532*t**2 + t**3/7129; }
    if (year < 1800) { t = year - 1700; return 8.83 + 0.1603*t - 0.0059285*t**2 + 0.00013336*t**3 - t**4/1174000; }
    if (year < 1860) { t = year - 1800; return 13.72 - 0.332447*t + 0.0068612*t**2 + 0.0041116*t**3 - 0.00037436*t**4 + 0.0000121272*t**5 - 0.0000001699*t**6 + 0.000000000875*t**7; }
    if (year < 1900) { t = year - 1860; return 7.62 + 0.5737*t - 0.251754*t**2 + 0.01680668*t**3 - 0.0004473624*t**4 + t**5/233174; }
    if (year < 1920) { t = year - 1900; return -2.79 + 1.494119 * t - 0.0598939 * t * t + 0.0061966 * t ** 3 - 0.000197 * t ** 4; }
    if (year < 1941) { t = year - 1920; return 21.20 + 0.84493 * t - 0.076100 * t * t + 0.0020936 * t ** 3; }
    if (year < 1961) { t = year - 1950; return 29.07 + 0.407 * t - t * t / 233 + t ** 3 / 2547; }
    if (year < 1986) { t = year - 1975; return 45.45 + 1.067 * t - t * t / 260 - t ** 3 / 718; }
    if (year < 2005) {
      t = year - 2000;
      return 63.86 + 0.3345 * t - 0.060374 * t * t + 0.0017275 * t ** 3
        + 0.000651814 * t ** 4 + 0.00002373599 * t ** 5;
    }
    if (year < 2050) { t = year - 2000; return 62.92 + 0.32217 * t + 0.005589 * t * t; }
    const u = (year - 1820) / 100;
    return -20 + 32 * u * u - (year < 2150 ? 0.5628 * (2150 - year) : 0);
  }

  function newMoonJde(k) {
    const t = k / 1236.85;
    let jde = 2451550.09766 + 29.530588861 * k + 0.00015437 * t * t
      - 0.000000150 * t ** 3 + 0.00000000073 * t ** 4;
    const e = 1 - 0.002516 * t - 0.0000074 * t * t;
    const m = 2.5534 + 29.10535670 * k - 0.0000014 * t * t - 0.00000011 * t ** 3;
    const mp = 201.5643 + 385.81693528 * k + 0.0107582 * t * t
      + 0.00001238 * t ** 3 - 0.000000058 * t ** 4;
    const f = 160.7108 + 390.67050284 * k - 0.0016118 * t * t
      - 0.00000227 * t ** 3 + 0.000000011 * t ** 4;
    const om = 124.7746 - 1.56375588 * k + 0.0020672 * t * t + 0.00000215 * t ** 3;

    const corr = -0.40720 * sin(mp) + 0.17241 * e * sin(m)
      + 0.01608 * sin(2 * mp) + 0.01039 * sin(2 * f)
      + 0.00739 * e * sin(mp - m) - 0.00514 * e * sin(mp + m)
      + 0.00208 * e * e * sin(2 * m) - 0.00111 * sin(mp - 2 * f)
      - 0.00057 * sin(mp + 2 * f) + 0.00056 * e * sin(2 * mp + m)
      - 0.00042 * sin(3 * mp) + 0.00042 * e * sin(m + 2 * f)
      + 0.00038 * e * sin(m - 2 * f) - 0.00024 * e * sin(2 * mp - m)
      - 0.00017 * sin(om) - 0.00007 * sin(mp + 2 * m)
      + 0.00004 * sin(2 * mp - 2 * f) + 0.00004 * sin(3 * m)
      + 0.00003 * sin(mp + m - 2 * f) + 0.00003 * sin(2 * mp + 2 * f)
      - 0.00003 * sin(mp + m + 2 * f) + 0.00003 * sin(mp - m + 2 * f)
      - 0.00002 * sin(mp - m - 2 * f) - 0.00002 * sin(3 * mp + m)
      + 0.00002 * sin(4 * mp);
    return jde + corr;
  }

  const VSOP_L0 = [
    [175347046, 0, 0], [3341656, 4.6692568, 6283.0758500], [34894, 4.62610, 12566.15170],
    [3497, 2.7441, 5753.3849], [3418, 2.8289, 3.5231], [3136, 3.6277, 77713.7715],
    [2676, 4.4181, 7860.4194], [2343, 6.1352, 3930.2097], [1324, 0.7425, 11506.7698],
    [1273, 2.0371, 529.6910], [1199, 1.1096, 1577.3435], [990, 5.233, 5884.927],
    [902, 2.045, 26.298], [857, 3.508, 398.149], [780, 1.179, 5223.694],
    [753, 2.533, 5507.553], [505, 4.583, 18849.228], [492, 4.205, 775.523],
    [357, 2.920, 0.067], [317, 5.849, 11790.629], [284, 1.899, 796.298],
    [271, 0.315, 10977.079], [243, 0.345, 5486.778], [206, 4.806, 2544.314],
    [205, 1.869, 5573.143], [202, 2.458, 6069.777], [156, 0.833, 213.299],
    [132, 3.411, 2942.463], [126, 1.083, 20.775], [115, 0.645, 0.980],
    [103, 0.636, 4694.003], [102, 0.976, 15720.839], [102, 4.267, 7.114],
    [99, 6.21, 2146.17], [98, 0.68, 155.42], [86, 5.98, 161000.69],
    [85, 1.30, 6275.96], [85, 3.67, 71430.70], [80, 1.81, 17260.15],
    [79, 3.04, 12036.46],
  ];
  const VSOP_L1 = [
    [628331966747, 0, 0], [206059, 2.678235, 6283.075850], [4303, 2.6351, 12566.1517],
    [425, 1.590, 3.523], [119, 5.796, 26.298], [109, 2.966, 1577.344],
    [93, 2.59, 18849.23], [72, 1.14, 529.69], [68, 1.87, 398.15],
    [67, 4.41, 5507.55], [59, 2.89, 5223.69], [56, 2.17, 155.42],
    [45, 0.40, 796.30], [36, 0.47, 775.52],
  ];
  const VSOP_L2 = [
    [52919, 0, 0], [8720, 1.0721, 6283.0758], [309, 0.867, 12566.152],
    [27, 0.05, 3.52], [16, 5.19, 26.30], [16, 3.68, 155.42],
  ];
  const VSOP_L3 = [[289, 5.844, 6283.076], [35, 0, 0], [17, 5.49, 12566.15]];
  const VSOP_L4 = [[114, 3.142, 0], [8, 4.13, 6283.08]];
  const VSOP_L5 = [[1, 3.14, 0]];
  function vsopSum(terms, tau) {
    let s = 0;
    for (let i = 0; i < terms.length; i++) s += terms[i][0] * Math.cos(terms[i][1] + terms[i][2] * tau);
    return s;
  }

  function sunLongitude(jde) {
    const tau = (jde - 2451545.0) / 365250.0;
    const t2 = tau * tau, t3 = t2 * tau, t4 = t3 * tau, t5 = t4 * tau;
    const lRad = (vsopSum(VSOP_L0, tau) + vsopSum(VSOP_L1, tau) * tau + vsopSum(VSOP_L2, tau) * t2
      + vsopSum(VSOP_L3, tau) * t3 + vsopSum(VSOP_L4, tau) * t4 + vsopSum(VSOP_L5, tau) * t5) / 1e8;
    const sunLon = ((lRad * 180 / Math.PI) + 180 - 0.09033 / 3600);
    const t = tau * 10;
    const om = 125.04452 - 1934.136261 * t + 0.0020708 * t * t;
    const lMean = 280.4665 + 36000.7698 * t;
    const lpMean = 218.3165 + 481267.8813 * t;
    const dPsi = (-17.20 * sin(om) - 1.32 * sin(2 * lMean) - 0.23 * sin(2 * lpMean) + 0.21 * sin(2 * om)) / 3600;
    const m = 357.52911 + 35999.05029 * t;
    const e = 0.016708634 - 0.000042037 * t;
    const r = 1.000001018 * (1 - e * e) / (1 + e * Math.cos(m * Math.PI / 180));
    const ab = -20.4898 / (3600 * r);
    return ((sunLon + dPsi + ab) % 360 + 360) % 360;
  }

  function toLocal(jde) {
    const dt = dateFromJd(jde);
    const dtSec = deltaT(dt.y + (dt.m - 0.5) / 12);
    return jde - dtSec / 86400 + TZ;
  }

  const newMoonLocal = (k) => toLocal(newMoonJde(k));

  function solarTermLocal(guess, lon) {
    let jde = guess;
    for (let i = 0; i < 12; i++) {
      const diff = ((lon - sunLongitude(jde) + 180) % 360 + 360) % 360 - 180;
      jde += diff / 0.98564736;
      if (Math.abs(diff) < 1e-6) break;
    }
    return toLocal(jde);
  }

  const midnight = (jd) => Math.floor(jd - 0.5) + 0.5;

  function winterSolstice(year) {
    const guess = jdFromYmd(year, 12, 21, 12);
    return midnight(solarTermLocal(guess, 270));
  }

  const newMoonNear = (jd) => Math.floor((jd - 2451550.09766) / 29.530588861);

  function suiMonths(year) {
    const wsPrev = winterSolstice(year - 1);
    const wsNext = winterSolstice(year);
    const k = newMoonNear(wsPrev);
    const starts = [];
    let i = k - 2;
    for (;;) {
      const nm = midnight(newMoonLocal(i));
      if (nm > wsNext + 40) break;
      if (nm > wsPrev - 40) starts.push(nm);
      i += 1;
    }
    let idx = -1;
    for (let j = 0; j < starts.length - 1; j++) {
      if (starts[j] <= wsPrev && wsPrev < starts[j + 1]) { idx = j; break; }
    }
    const months = [];
    if (idx >= 0) {
      for (let j = idx; j < starts.length - 1 && starts[j + 1] <= wsNext; j++) {
        months.push([starts[j], starts[j + 1]]);
      }
    }
    return months;
  }

  function zhongqiDates(year) {
    const start = winterSolstice(year - 1);
    const end = winterSolstice(year);
    const out = [];
    let jd = start, lon = 270;
    while (jd < end) {
      const z = midnight(solarTermLocal(jd + 15, ((lon % 360) + 360) % 360));
      out.push(z);
      lon += 30;
      jd = z;
    }
    return out;
  }

  function labeledMonths(year) {
    const months = suiMonths(year);
    if (!months.length) return [];
    const zq = zhongqiDates(year);
    const hasQi = months.map(([s, e]) => zq.some((z) => s <= z && z < e));
    let leapIdx = null;
    if (months.length === 13) {
      for (let i = 1; i < months.length; i++) {
        if (!hasQi[i]) { leapIdx = i; break; }
      }
    }
    const out = [];
    let n = 11, lunarYear = year - 1;
    months.forEach(([s, e], i) => {
      if (i > 0 && i !== leapIdx) {
        n += 1;
        if (n === 13) { n = 1; lunarYear = year; }
      }
      out.push({ s, e, month: n, leap: i === leapIdx, year: lunarYear });
    });
    return out;
  }

  function isValidSolarDate(y, m, d, minYear = 1600, maxYear = 2600) {
    if (!Number.isInteger(y) || !Number.isInteger(m) || !Number.isInteger(d)) return false;
    if (y < minYear || y > maxYear || m < 1 || m > 12 || d < 1 || d > 31) return false;
    const check = new Date(Date.UTC(y, m - 1, d));
    return check.getUTCFullYear() === y && check.getUTCMonth() === m - 1 && check.getUTCDate() === d;
  }

  function toLunar(d) {
    if (!d || !isValidSolarDate(d.y, d.m, d.d, 1599, 2601)) {
      throw new Error('無效日期 ' + JSON.stringify(d));
    }
    const jd = jdFromYmd(d.y, d.m, d.d, 12) - 0.5;
    for (const year of [d.y, d.y + 1, d.y - 1]) {
      for (const mo of labeledMonths(year)) {
        if (mo.s <= jd && jd < mo.e) {
          return { year: mo.year, month: mo.month, day: Math.round(jd - mo.s) + 1, isLeap: mo.leap };
        }
      }
    }
    throw new Error('無法轉換日期 ' + JSON.stringify(d));
  }

  // ------------------------------------------------------------ 安星
  const sexagenary = (gan, zhi) => {
    for (let i = 0; i < 60; i++) if (i % 10 === gan && i % 12 === zhi) return i;
    throw new Error('干支不匹配');
  };
  const nayin = (gan, zhi) => NAYIN[Math.floor(sexagenary(gan, zhi) / 2)];

  function hourZhi(hour) {
    if (!Number.isInteger(hour) || hour < 0 || hour > 23) throw new Error('小時須在 0–23：' + hour);
    if (hour === 23 || hour === 0) return ZI;
    return Math.floor((hour + 1) / 2) % 12;
  }

  function ziweiPosition(bureauNum, day) {
    const q = Math.ceil(day / bureauNum);
    const r = q * bureauNum - day;
    return r % 2 === 0 ? (YIN + (q - 1) + r) % 12 : (YIN + (q - 1) - r + 24) % 12;
  }

  function starPositions(ziwei) {
    const tf = (2 * YIN - ziwei + 24) % 12;
    const pos = {
      '紫微': ziwei, '天機': (ziwei - 1 + 12) % 12, '太陽': (ziwei - 3 + 12) % 12,
      '武曲': (ziwei - 4 + 12) % 12, '天同': (ziwei - 5 + 12) % 12,
      '廉貞': (ziwei - 8 + 12) % 12,
      '天府': tf, '太陰': (tf + 1) % 12, '貪狼': (tf + 2) % 12,
      '巨門': (tf + 3) % 12, '天相': (tf + 4) % 12, '天梁': (tf + 5) % 12,
      '七殺': (tf + 6) % 12, '破軍': (tf + 10) % 12,
    };
    return pos;
  }

  /**
   * opts：{ geng, lateZi: '隔日'|'當日', leap: '月中'（預設）|'本月'|'下月', twinOrder: 1|2 }
   * twinOrder 2＝同性別雙胞胎次胎，以遷移宮立極當命宮，身宮與紫微位置不變（簡少年 Ch19）。
   */
  function chartFromSolar(dt, gender, opts) {
    const check = new Date(Date.UTC(dt.y, dt.m - 1, dt.d));
    if (![dt.y, dt.m, dt.d, dt.h, dt.mi || 0].every(Number.isInteger) || dt.y < 1600 || dt.y > 2600 || check.getUTCMonth() !== dt.m - 1 || check.getUTCDate() !== dt.d || dt.h < 0 || dt.h > 23 || (dt.mi || 0) < 0 || (dt.mi || 0) > 59) throw new Error('生日需為 1600–2600 年內有效日期與時間');
    const school = schoolFrom(opts);
    let d = { y: dt.y, m: dt.m, d: dt.d };
    if (dt.h === 23 && school.lateZi === '隔日') {   // 晚子時視為隔日
      const next = new Date(Date.UTC(d.y, d.m - 1, d.d));
      next.setUTCDate(next.getUTCDate() + 1);
      d = { y: next.getUTCFullYear(), m: next.getUTCMonth() + 1, d: next.getUTCDate() };
    }
    return chartFromLunar(dt, gender, toLunar(d), opts);
  }

  /**
   * 已知農曆日期時直接排盤（反查尋盤逐日掃描用，避免重複換算農曆）。
   * lun 必須是「排盤日」的農曆：晚子時依門派已換成隔日者，傳隔日的農曆。
   */
  const _lichunCache = {};
  function lichunJd(year) {
    if (_lichunCache[year] == null) {
      const guess = jdFromYmd(year - 1, 3, 20, 12) + 21 * 365.2422 / 24;
      _lichunCache[year] = solarTermLocal(guess, 315.0);
    }
    return _lichunCache[year];
  }
  function effectiveStemBranchYear(dt, lunarYear, yearSwitch) {
    if (yearSwitch !== '立春') return lunarYear;
    const birthJd = jdFromYmd(dt.y, dt.m, dt.d, (dt.h || 0) + (dt.mi || 0) / 60.0);
    return birthJd < lichunJd(dt.y) ? dt.y - 1 : dt.y;
  }

  function chartFromLunar(dt, gender, lun, opts) {
    const school = schoolFrom(opts);
    const geng = school.geng;
    const twinOrder = opts && opts.twinOrder != null ? opts.twinOrder : 1;
    if (!Number.isInteger(twinOrder) || twinOrder < 1 || twinOrder > 12) throw new Error('胎次需為 1–12');
    const hour = dt.h, minute = dt.mi || 0;
    const hz = hourZhi(hour);
    const effYear = effectiveStemBranchYear(dt, lun.year, school.yearSwitch);
    const yearGan = ((effYear - 4) % 10 + 10) % 10;
    const yearZhi = ((effYear - 4) % 12 + 12) % 12;
    const month = effectiveMonth(lun.month, lun.isLeap, lun.day, school.leap);

    const origMing = (YIN + (month - 1) - hz + 24) % 12;
    const shen = (YIN + (month - 1) + hz) % 12;

    const yinGan = WUHU[yearGan];
    const gans = [];
    for (let i = 0; i < 12; i++) gans.push((yinGan + ((i - YIN + 12) % 12)) % 10);  // 子丑接在亥之後
    const toBureau = { '水': '水二局', '木': '木三局', '金': '金四局', '土': '土五局', '火': '火六局' };

    // 紫微依原命宮的五行局起；雙胞胎次胎／中州地盤／人盤調整立極命宮
    const zw = ziweiPosition(BUREAU[toBureau[nayin(gans[origMing], origMing)]], lun.day);
    const pos = starPositions(zw);
    const offset = twinOrder === 2 ? 6 : twinOrder >= 3 ? -PALACE_NAMES.indexOf(school.multipleBirthPalace) : 0;
    const baseMing = (origMing + offset + 12) % 12;
    const ming = school.chartMode === '地盤' ? shen : (school.chartMode === '人盤' ? (baseMing + 2) % 12 : baseMing);
    const bureau = toBureau[nayin(gans[ming], ming)];
    const bureauNum = BUREAU[bureau];

    const yang = [0, 2, 4, 6, 8].includes(yearGan);
    const male = gender === '男';
    const dir = (yang === male) ? 1 : -1;
    const huoDir = school.huoLing === '陰男陽女逆' ? dir : 1;
    const lingDir = school.huoLing === '火順鈴逆' ? -1 : (school.huoLing === '陰男陽女逆' ? dir : 1);

    const ky = kuiyueOf(yearGan, school.kuiyue);
    pos['左輔'] = (CHEN + (month - 1)) % 12;
    pos['右弼'] = (XU - (month - 1) + 24) % 12;
    pos['文昌'] = (XU - hz + 24) % 12;
    pos['文曲'] = (CHEN + hz) % 12;
    pos['天魁'] = ky[0];
    pos['天鉞'] = ky[1];
    pos['祿存'] = LUCUN[yearGan];
    pos['擎羊'] = (LUCUN[yearGan] + 1) % 12;
    pos['陀羅'] = (LUCUN[yearGan] - 1 + 12) % 12;
    pos['火星'] = (HUOXING[yearZhi] + huoDir * hz + 24) % 12;
    pos['鈴星'] = (LINGXING[yearZhi] + lingDir * hz + 24) % 12;
    pos['天馬'] = school.tianma === '月馬' ? TIANMA[(YIN + month - 1) % 12] : TIANMA[yearZhi];
    pos['紅鸞'] = (MAO - yearZhi + 12) % 12;  // 卯宮起子年，逆數至生年支
    pos['天喜'] = (pos['紅鸞'] + 6) % 12;
    pos['地空'] = (HAI - hz + 12) % 12;   // 亥宮起子時，逆數為地空、順數為地劫
    pos['地劫'] = (HAI + hz) % 12;
    pos['天刑'] = (YOU + (month - 1)) % 12;
    pos['天姚'] = (CHOU + (month - 1)) % 12;
    pos['咸池'] = XIANCHI[yearZhi];

    const quad = sihuaQuad(yearGan, school);
    const sihuaMap = { '祿': quad[0], '權': quad[1], '科': quad[2], '忌': quad[3] };

    const bTable = brightnessTableFor(school.brightnessSchool);
    const palaces = [];
    for (let i = 0; i < 12; i++) {
      const p = {
        index: i, zhi: ZHI[i], gan: GAN[gans[i]],
        name: PALACE_NAMES[(ming - i + 12) % 12], stars: [], sihua: {}, brightness: {},
      };
      Object.keys(pos).forEach((s) => { if (pos[s] === i) p.stars.push(s); });
      p.stars.forEach((s) => {
        const b = (bTable[s] || '').charAt(i);
        if (b && b !== '-') p.brightness[s] = b;
      });
      Object.keys(sihuaMap).forEach((mark) => {
        if (pos[sihuaMap[mark]] === i) p.sihua[sihuaMap[mark]] = mark;
      });
      palaces.push(p);
    }

    for (let k = 0; k < 12; k++) {
      const idx = (ming + dir * k + 24) % 12;
      const start = bureauNum + 10 * k;
      palaces[idx].decade = [start, start + 9];
    }

    return {
      birthSolar: dt, birthTime: hour + ':' + minute,
      gender, lunar: lun, yearGan, yearZhi, hourZhi: hz,
      mingIndex: ming, origMingIndex: baseMing, shenIndex: shen, bureau, ziweiIndex: zw,
      palaces, dayunDirection: dir, geng, school, twinOrder, month,
    };
  }

  // ------------------------------------------------------------ 運限
  function rotate(ming) {
    const out = {};
    for (let i = 0; i < 12; i++) out[i] = PALACE_NAMES[(ming - i + 12) % 12];
    return out;
  }

  function periodOf(gan, gengOrSchool) {
    const q = sihuaQuad(gan, gengOrSchool);
    return { '祿': q[0], '權': q[1], '科': q[2], '忌': q[3] };
  }

  /** 童限（《紫微斗數全書》卷二「安童限訣」）：一命二財三疾厄，四妻五福六官祿。
   *  起大限前（虛歲小於五行局數）依虛歲取本命宮位，當作這一年的「大限」層。 */
  const TONGXIAN_PALACES = ['命宮', '財帛', '疾厄', '夫妻', '福德', '官祿'];

  /** 起運前的童限盤；虛歲已入大限或小於 1 時回傳 null */
  function tongxianOf(chart, age) {
    const start = Math.min(...chart.palaces.filter((x) => x.decade).map((x) => x.decade[0]));
    if (age < 1 || age >= start) return null;
    if (chart.school.childhood === '小限') {
      const p = xiaoxian(chart, age);
      return { ...p, kind: '童限', label: '起運前小限 虛歲' + age, gz: GAN[p.gan] + ZHI[p.zhi], stars: {} };
    }
    const p = chart.palaces.find((x) => x.name === TONGXIAN_PALACES[age - 1]);
    const gan = GAN.indexOf(p.gan);
    return { kind: '童限', label: '童限 虛歲' + age,
             gan, zhi: p.index, mingIndex: p.index, names: rotate(p.index),
             sihua: periodOf(gan, chart.school || chart.geng), gz: GAN[gan] + ZHI[p.index],
             stars: flowStars(gan, p.index, '大', chart.school && chart.school.kuiyue) };
  }

  /** 依虛歲取大限盤；起運前回傳童限盤 */
  function decadeOf(chart, age) {
    const tx = tongxianOf(chart, age);
    if (tx) return tx;
    const p = chart.palaces.find((x) => x.decade && age >= x.decade[0] && age <= x.decade[1]);
    if (!p) throw new Error('虛歲超出大限範圍');
    const gan = GAN.indexOf(p.gan);
    return { kind: '大限', label: p.decade[0] + '-' + p.decade[1] + '歲',
             gan, zhi: p.index, mingIndex: p.index, names: rotate(p.index),
             sihua: periodOf(gan, chart.school || chart.geng), gz: GAN[gan] + ZHI[p.index],
             stars: flowStars(gan, p.index, '大', chart.school && chart.school.kuiyue) };
  }

  function yearPeriod(chart, year) {
    const gan = (year - 4 + 10) % 10;
    const zhi = (year - 4 + 12) % 12;
    return { kind: '流年', label: year + ' ' + GAN[gan] + ZHI[zhi] + '年',
             gan, zhi, mingIndex: zhi, names: rotate(zhi),
             sihua: periodOf(gan, chart.school || chart.geng), gz: GAN[gan] + ZHI[zhi],
             stars: flowStars(gan, zhi, '年', chart.school && chart.school.kuiyue) };
  }

  function xiaoxian(chart, age) {
    const start = XIAOXIAN_START[chart.yearZhi];
    let step = age - 1;
    const xxRule = (chart.school && chart.school.xiaoxian) || '男順女逆';
    if (xxRule === '男順女逆' && chart.gender !== '男') step = -step;
    const idx = ((start + step) % 12 + 12) % 12;
    return { kind: '小限', label: '虛歲 ' + age, gan: chart.yearGan, zhi: idx,
             mingIndex: idx, names: rotate(idx), sihua: {}, gz: '' };
  }

  /** 宮格列出的歲數上限（每宮 6 個：1–72 虛歲；同 ziwei.dart palaceAgeLimit） */
  const PALACE_AGE_LIMIT = 72;

  /** 每宮的流年虛歲：虛歲 a 的流年地支為生年支＋(a−1) */
  function annualAgesByPalace(chart, maxAge) {
    const out = Array.from({ length: 12 }, () => []);
    for (let a = 1; a <= (maxAge || PALACE_AGE_LIMIT); a++) out[(chart.yearZhi + a - 1) % 12].push(a);
    return out;
  }

  /** 每宮的小限虛歲（依門派設定的小限順逆） */
  function xiaoxianAgesByPalace(chart, maxAge) {
    const out = Array.from({ length: 12 }, () => []);
    for (let a = 1; a <= (maxAge || PALACE_AGE_LIMIT); a++) out[xiaoxian(chart, a).mingIndex].push(a);
    return out;
  }

  function doujun(chart, year) {
    const yinName = chart.palaces[YIN].name;
    const target = PALACE_NAMES.indexOf(yinName);
    const annual = yearPeriod(chart, year);
    return ((annual.mingIndex - target) % 12 + 12) % 12;
  }

  function overlay(chart, year) {
    const age = year - chart.lunar.year + 1;
    const dj = doujun(chart, year);
    const months = {};
    for (let m = 1; m <= 12; m++) months[m] = (dj + m - 1) % 12;
    return {
      year, age, natal: chart,
      decade: decadeOf(chart, age),
      annual: yearPeriod(chart, year),
      small: xiaoxian(chart, age),
      doujunIndex: dj, months,
      anhe: Object.keys(LIUHE).map(Number).filter((i) => i < LIUHE[i]).map((i) => [i, LIUHE[i]]),
    };
  }

  // ------------------------------------------------------------ 流月／流日／流時
  // 大耕入門班 p021–022：流年斗君起正月順行；流日自該流月宮位起初一、流時自該流日宮位起子時，皆順行。
  // 四化查農民曆天干（月干五虎遁、日干支、時干五鼠遁），並落祿羊陀。與 Flutter 版逐條對應。
  const mod12 = (x) => ((x % 12) + 12) % 12;

  /** 流月、流日、流時只落祿存、擎羊、陀羅 */
  function luYangTuo(gan, prefix) {
    const lu = LUCUN[gan];
    const out = {};
    out[prefix + '祿'] = lu; out[prefix + '羊'] = (lu + 1) % 12; out[prefix + '陀'] = (lu + 11) % 12;
    return out;
  }

  /** 農曆某年某月（含閏月）；十二月在下一個歲實表裡，所以兩年都找 */
  function lunarMonthOf(lunarYear, month, leap) {
    for (const y of [lunarYear, lunarYear + 1]) {
      for (const mo of labeledMonths(y)) {
        if (mo.year === lunarYear && mo.month === month && mo.leap === !!leap) return mo;
      }
    }
    return null;
  }

  /** 該農曆年的閏月月份（沒有回傳 null） */
  function leapMonthOf(lunarYear) {
    for (const y of [lunarYear, lunarYear + 1]) {
      for (const mo of labeledMonths(y)) if (mo.year === lunarYear && mo.leap) return mo.month;
    }
    return null;
  }

  function daysInLunarMonth(lunarYear, month, leap) {
    const mo = lunarMonthOf(lunarYear, month, leap);
    return mo ? Math.round(mo.e - mo.s) : 30;
  }

  /** 農曆生日轉國曆 {y,m,d}；不存在的閏月與初三十會丟出錯誤，不自動滾到下個月 */
  function solarFromLunar(year, month, day, leap) {
    const mo = lunarMonthOf(year, month, leap);
    if (!mo || day < 1 || day > Math.round(mo.e - mo.s)) throw new RangeError('不存在的農曆日期');
    const s = dateFromJd(mo.s + day - 1 + 0.5);
    return { y: s.y, m: s.m, d: s.d };
  }

  /** 日干支（0＝甲子）：JDN + 49 對 60 取餘 */
  const dayGanzhiIndex = (civilMidnightJd) => (Math.round(civilMidnightJd + 0.5) + 49) % 60;

  function flowStarsFor(chart, g, z, prefix) {
    return (chart.school && chart.school.flowStarLevel === '完整十流曜') ? flowStars(g, z, prefix, chart.school.kuiyue) : luYangTuo(g, prefix);
  }
  function flowPeriod(kind, label, chart, g, z, idx, prefix) {
    return { kind, label, gan: g, zhi: z, mingIndex: idx, names: rotate(idx),
             sihua: periodOf(g, chart.school || chart.geng), gz: GAN[g] + ZHI[z], stars: flowStarsFor(chart, g, z, prefix) };
  }

  function monthPeriod(chart, year, month, leap) {
    const rule = (chart.school && chart.school.leap) || '月中';
    const m = leap ? effectiveMonth(month, true, 1, rule) : month;
    const idx = (doujun(chart, year) + m - 1) % 12;
    const g = (WUHU[((year - 4) % 10 + 10) % 10] + m - 1) % 10;
    const z = (YIN + m - 1) % 12;
    return flowPeriod('流月', (leap ? '閏' : '') + month + '月 ' + GAN[g] + ZHI[z], chart, g, z, idx, '月');
  }

  /** 流日：回傳 { period, solar: {y,m,d} } */
  function dayPeriod(chart, year, month, day, leap) {
    const mp = monthPeriod(chart, year, month, leap);
    const idx = (mp.mingIndex + day - 1) % 12;
    const mo = lunarMonthOf(year, month, leap);
    if (!mo) throw new RangeError('找不到農曆 ' + year + ' 年 ' + (leap ? '閏' : '') + month + ' 月');
    const jd = mo.s + day - 1;
    const gz = dayGanzhiIndex(jd);
    const g = gz % 10, z = gz % 12;
    const s = dateFromJd(jd + 0.5);
    return {
      period: flowPeriod('流日', (leap ? '閏' : '') + month + '月' + day + '日 ' + GAN[g] + ZHI[z], chart, g, z, idx, '日'),
      solar: { y: s.y, m: s.m, d: s.d },
    };
  }

  /** 流時：自流日宮位起子時順行；時干五鼠遁（甲己日起甲子時） */
  function hourPeriod(chart, dayP, hz) {
    const idx = mod12(dayP.mingIndex + hz);
    const g = (dayP.gan * 2 + hz) % 10;
    return flowPeriod('流時', ZHI[hz] + '時 ' + GAN[g] + ZHI[hz], chart, g, hz, idx, '時');
  }

  // ------------------------------------------------------------ 宮位關係
  const opposite = (i) => (i + 6) % 12;
  const sanhe = (i) => [(i + 4) % 12, (i + 8) % 12];
  const sanfangSizheng = (i) => [i, opposite(i)].concat(sanhe(i));
  const flanking = (i) => [(i + 11) % 12, (i + 1) % 12];
  const anhe = (i) => LIUHE[i];
  const INFLUENCE_WEIGHTS = { '本宮': 1, '對宮': 1, '三方': 0.5, '夾宮': 1, '暗合': 1 };

  function influence(i) {
    const w = INFLUENCE_WEIGHTS;
    const out = [[i, '本宮', w['本宮']], [opposite(i), '對宮', w['對宮']]];
    sanhe(i).forEach((j) => out.push([j, '三方', w['三方']]));
    flanking(i).forEach((j) => out.push([j, '夾宮', w['夾宮']]));
    out.push([anhe(i), '暗合', w['暗合']]);
    return out;
  }

  function borrowedStars(chart, i) {
    if (chart.palaces[i].stars.some((s) => MAIN_STARS.includes(s))) return [];
    return chart.palaces[opposite(i)].stars.slice();
  }

  const SHORT = {};
  '命兄夫子財疾遷友官田福父'.split('').forEach((c, k) => { SHORT[c] = PALACE_NAMES[k]; });
  const ALIAS = { '僕役': '交友', '奴僕': '交友', '事業': '官祿', '身體': '疾厄', '相貌': '父母' };

  function palaceName(name) {
    let n = name.trim();
    if (PALACE_NAMES.includes(n)) return n;
    if (n.endsWith('宮') && n !== '命宮') n = n.slice(0, -1);
    n = ALIAS[n] || n;
    if (PALACE_NAMES.includes(n)) return n;
    if (n === '命') return '命宮';
    if (n.length === 1 && SHORT[n]) return SHORT[n];
    throw new Error('未知宮名: ' + name);
  }

  /** 宮位轉換：relativePalace(c, '父母', '疾厄') 或 relativePalace(c, '父之疾') */
  function relativePalace(chart, base, target) {
    if (target === undefined) {
      const k = base.indexOf('之');
      if (k < 0) throw new Error('需要「父之疾」格式: ' + base);
      target = base.slice(k + 1); base = base.slice(0, k);
    }
    const b = chart.palaces.find((p) => p.name === palaceName(base)).index;
    const k = PALACE_NAMES.indexOf(palaceName(target));
    return chart.palaces[((b - k) % 12 + 12) % 12];
  }

  // ------------------------------------------------------------ 格局判斷式（對應 app/patterns.py）
  /** 空宮借入對宮主星及其四化記號 */
  function withBorrowedMainStars(chart, baseBoard) {
    const out = baseBoard.map((row) => row.slice());
    for (let i = 0; i < 12; i++) {
      if (chart.palaces[i].stars.some((s) => MAIN_STARS.includes(s))) continue;
      const opp = opposite(i);
      const borrowedMains = chart.palaces[opp].stars.filter((s) => MAIN_STARS.includes(s));
      if (!borrowedMains.length) continue;
      borrowedMains.forEach((s) => { if (!out[i].includes(s)) out[i].push(s); });
      baseBoard[opp].forEach((tok) => {
        borrowedMains.forEach((s) => {
          if (tok.startsWith(s + '化')) {
            const markTok = '化' + tok.slice(s.length + 1);
            if (!out[i].includes(tok)) out[i].push(tok);
            if (!out[i].includes(markTok)) out[i].push(markTok);
          }
        });
      });
    }
    return out;
  }

  /** 本命盤面：每宮一串記號（星名、化X、星化X） */
  function boardOf(chart, includeBorrowed) {
    const base = chart.palaces.map((p) => {
      const tokens = p.stars.slice();
      Object.keys(p.sihua).forEach((star) => {
        tokens.push('化' + p.sihua[star], star + '化' + p.sihua[star]);
      });
      return tokens;
    });
    return includeBorrowed ? withBorrowedMainStars(chart, base) : base;
  }

  function palacesOf(where, i) {
    switch (where) {
      case 'self': return [i];
      case 'opp': return [opposite(i)];
      case 'self_opp': return [i, opposite(i)];
      case 'sanfang': return sanhe(i);
      case 'szz': return sanfangSizheng(i);
      case 'anhe': return [anhe(i)];
      case 'flank': return flanking(i);
      default: throw new Error('未知的位置: ' + where);
    }
  }

  function makeMatcher(data) {
    const groups = data.groups || {};
    const expand = (item) => (item.charAt(0) === '@' ? groups[item.slice(1)] : [item]);
    const has = (tokens, item) => expand(item).some((t) => tokens.includes(t));

    function cond(c, board, i) {
      if (c.not) return !cond(c.not, board, i);
      if (c.or) return c.or.some((s) => cond(s, board, i));
      if (c.and) return c.and.every((s) => cond(s, board, i));
      if (c.zhi) return c.zhi.includes(ZHI[i]);
      if (c.pair) {
        const [x, y] = c.pair === 'flank' ? flanking(i) : [i, opposite(i)];
        const hx = (items, k) => items.some((it) => has(board[k], it));
        return (hx(c.a, x) && hx(c.b, y)) || (hx(c.b, x) && hx(c.a, y));
      }
      const tokens = [].concat(...palacesOf(c.in, i).map((k) => board[k]));
      if (c.any) return c.any.some((it) => has(tokens, it));
      if (c.all) return c.all.every((it) => has(tokens, it));
      if (c.count) {
        const wanted = new Set([].concat(...c.count.map(expand)));
        return tokens.filter((t) => wanted.has(t)).length >= (c.min || 1);
      }
      throw new Error('未知的條件: ' + JSON.stringify(c));
    }

    function match(pat, board, names) {
      const out = [];
      for (let i = 0; i < 12; i++) {
        if (pat.anchor !== '*' && !has(board[i], pat.anchor)) continue;
        if (pat.anchor_zhi && !pat.anchor_zhi.includes(ZHI[i])) continue;
        if (pat.anchor_palace && !pat.anchor_palace.includes(names[i])) continue;
        if (pat.cond.every((c) => cond(c, board, i))) out.push(i);
      }
      return out;
    }
    return { match, cond };
  }

  // 格局成立條件文字（N8；同 patterns.dart patternConditionLines）
  const PATTERN_PLACE_NAMES = { self: '本宮', opp: '對宮', self_opp: '本宮或對宮', sanfang: '三合兩宮', szz: '三方四正', anhe: '暗合宮', flank: '左右夾宮' };
  function condItem(item, groups) {
    if (String(item).charAt(0) !== '@') return String(item);
    const g = String(item).slice(1);
    if (!groups || !groups[g]) return g;
    return groups[g].length === 1 ? g + '（' + groups[g][0] + '）' : g + '（' + groups[g].join('、') + '任一）';
  }
  /** 一個條件的白話文字；negate 為外層有 not */
  function patternCondText(c, groups, negate) {
    const items = (l, sep) => l.map((it) => condItem(it, groups)).join(sep);
    if (c.not && typeof c.not === 'object') return patternCondText(c.not, groups, !negate);
    if (Array.isArray(c.or)) { const s = c.or.map((x) => patternCondText(x, groups)).join('，或'); return negate ? '以下都不成立：' + s : s; }
    if (Array.isArray(c.and)) { const s = c.and.map((x) => patternCondText(x, groups)).join('，且'); return negate ? '以下不同時成立：' + s : s; }
    if (Array.isArray(c.zhi)) return '所在宮地支' + (negate ? '不是' : '是') + c.zhi.join('、');
    if (c.pair != null) {
      const s = (c.pair === 'flank' ? '左右夾宮' : '本宮與對宮') + '一邊有' + items(c.a, '或') + '、另一邊有' + items(c.b, '或');
      return negate ? '不是「' + s + '」' : s;
    }
    const place = PATTERN_PLACE_NAMES[c.in] || String(c.in);
    if (Array.isArray(c.any)) {
      if (negate) return place + '沒有' + items(c.any, '、');
      return c.any.length === 1 ? place + '有' + items(c.any, '') : place + '有' + items(c.any, '、') + '其中之一';
    }
    if (Array.isArray(c.all)) {
      const s = items(c.all, '、');
      if (negate) return c.all.length === 1 ? place + '沒有' + s : place + '不同時有' + s;
      return c.all.length === 1 ? place + '有' + s : place + '同時有' + s;
    }
    if (Array.isArray(c.count)) return place + '的' + items(c.count, '、') + (negate ? '少於' : '至少') + ' ' + (Number.isInteger(c.min) ? c.min : 1) + ' 顆';
    return (negate ? '不符合：' : '') + JSON.stringify(c);
  }
  /** 一條格局的成立條件（第一行是所在宮，其後每個條件一行，全部成立才算） */
  function patternConditionLines(pat, groups) {
    const anchor = String(pat.anchor);
    const zhis = Array.isArray(pat.anchor_zhi) ? pat.anchor_zhi.join('、') : '';
    const pals = Array.isArray(pat.anchor_palace) ? pat.anchor_palace.join('、') : '';
    return ['所在宮：' + (anchor === '*' ? '任一宮' : condItem(anchor, groups) + '所在的宮') + (zhis ? '（限地支 ' + zhis + '）' : '') + (pals ? '（限 ' + pals + '）' : '')]
      .concat((pat.cond || []).map((c) => patternCondText(c, groups)));
  }

  /** 命中的格局：[{id, name, kind, index, palace, reading, source, (borrowed)}]，依宮位、定義順序 */
  function findPatterns(chart, data, board, includeBorrowed) {
    const m = makeMatcher(data);
    const directBoard = board || boardOf(chart);
    const names = chart.palaces.map((p) => p.name);
    const seen = new Set();
    const hits = [];
    data.patterns.forEach((pat, order) => {
      if (pat.enabled === false) return;
      m.match(pat, directBoard, names).forEach((i) => {
        seen.add(pat.id + '@' + i);
        const entry = {
          id: pat.id, name: pat.name, kind: pat.kind, index: i, palace: names[i],
          reading: pat.reading, source: pat.source || { teacher: '自訂規則' }, order,
        };
        if (includeBorrowed) entry.borrowed = false;
        hits.push(entry);
      });
    });
    if (includeBorrowed) {
      const borrowedBoard = withBorrowedMainStars(chart, directBoard);
      data.patterns.forEach((pat, order) => {
        if (pat.enabled === false) return;
        m.match(pat, borrowedBoard, names).forEach((i) => {
          const key = pat.id + '@' + i;
          if (seen.has(key)) return;
          seen.add(key);
          hits.push({
            id: pat.id, name: pat.name, kind: pat.kind, index: i, palace: names[i],
            reading: pat.reading, source: pat.source || { teacher: '自訂規則' },
            borrowed: true, order,
          });
        });
      });
    }
    hits.sort((p, q) => p.index - q.index || p.order - q.order);
    hits.forEach((h) => { delete h.order; });
    return hits;
  }

  function normalizeCustomPattern(raw) {
    if (!raw || typeof raw !== 'object') return null;
    const id = String(raw.id || '').trim();
    const name = String(raw.name || '').trim();
    const kind = String(raw.kind || '中').trim();
    const anchor = String(raw.anchor || '*').trim();
    const reading = String(raw.reading || '').trim();
    if (!id || !name || !['吉', '凶', '中'].includes(kind) || !anchor || !Array.isArray(raw.cond)) return null;
    const out = {
      id, name, kind, anchor,
      cond: raw.cond.filter((c) => c && typeof c === 'object'),
      reading: reading || name,
      source: raw.source && typeof raw.source === 'object' ? raw.source : { teacher: '自訂規則' },
      custom: true,
    };
    if (Array.isArray(raw.anchor_zhi) && raw.anchor_zhi.length) out.anchor_zhi = raw.anchor_zhi.map(String);
    if (Array.isArray(raw.anchor_palace) && raw.anchor_palace.length) out.anchor_palace = raw.anchor_palace.map(String);
    if (raw.enabled === false) out.enabled = false;
    return out;
  }

  // 本盤格局總覽（與 flutter_app/lib/pattern_overview.dart 同規則）：
  // all 有、natal 沒有的標 flow（疊入運限才成立）；排序 吉→凶→中，同類依宮位順序，同宮依格局定義順序
  const PATTERN_KIND_ORDER = ['吉', '凶', '中'];
  function patternOverview(natal, all) {
    const natalKeys = new Set(natal.map((h) => h.id + '@' + h.index));
    const src = all || natal;
    const kindRank = (k) => { const r = PATTERN_KIND_ORDER.indexOf(k); return r < 0 ? PATTERN_KIND_ORDER.length : r; };
    const palRank = (p) => { const r = PALACE_NAMES.indexOf(p); return r < 0 ? 99 : r; };
    const items = src.map((hit, i) => ({ hit, i }))
      .sort((a, b) => (kindRank(a.hit.kind) - kindRank(b.hit.kind)) || (palRank(a.hit.palace) - palRank(b.hit.palace)) || (a.i - b.i))
      .map(({ hit }) => ({ hit, flow: !natalKeys.has(hit.id + '@' + hit.index) }));
    const count = (kind) => items.filter((e) => e.hit.kind === kind).length;
    const perPalace = [];
    items.forEach((e) => {
      const row = perPalace.find((r) => r.index === e.hit.index);
      if (row) row.count++; else perPalace.push({ index: e.hit.index, palace: e.hit.palace, count: 1 });
    });
    perPalace.sort((a, b) => palRank(a.palace) - palRank(b.palace));
    return {
      items, total: items.length, count,
      flowCount: items.filter((e) => e.flow).length,
      borrowedCount: items.filter((e) => e.hit.borrowed).length,
      perPalace,
      filter: (kind, palace) => items.filter((e) => (kind == null || e.hit.kind === kind) && (palace == null || e.hit.index === palace)),
    };
  }

  function mergePatternsData(base, custom, disabled) {
    const dis = new Set(disabled || []);
    const byId = new Map();
    const order = [];
    ((base && base.patterns) || []).forEach((p) => {
      if (dis.has(p.id)) return;
      byId.set(p.id, p);
      order.push(p.id);
    });
    (custom || []).forEach((p) => {
      const norm = normalizeCustomPattern(p);
      if (!norm || norm.enabled === false) return;
      if (!byId.has(norm.id)) order.push(norm.id);
      byId.set(norm.id, norm);
    });
    return { ...(base || {}), patterns: order.map((id) => byId.get(id)) };
  }

  // ------------------------------------------------------------ 三代論與引動（對應 app/yindong.py）
  const LAYERS = ['本命', '大限', '流年'];
  const SHA_SET = new Set(['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '大羊', '大陀', '年羊', '年陀', '月羊', '月陀']);
  const LU_SET = new Set(['祿存', '大祿', '年祿', '月祿']);
  /** 主題報告的時間層（0.29.0）：流年＝本命→大限→流年；大限＝本命→大限（兩代）；流月＝大限→流年→流月 */
  const SCOPES = ['流年', '大限', '流月'];
  const PERIOD_WORD = { '流年': '這一年', '大限': '這十年', '流月': '這個月' };
  const palaceOf = (chart, star) => chart.palaces.find((p) => p.stars.includes(star));

  /** 疊盤：本命再疊上 chain 的前 n 層（chain 為 [[層名, period]…]，由大到小） */
  function chainItems(natal, chain, n) {
    const out = Array.from({ length: 12 }, () => []);
    natal.palaces.forEach((p) => {
      p.stars.forEach((s) => out[p.index].push(['本命', s, s]));
      Object.keys(p.sihua).forEach((s) => {
        const mk = p.sihua[s];
        out[p.index].push(['本命', '化' + mk, s + '化' + mk], ['本命', s + '化' + mk, s + '化' + mk]);
      });
    });
    chain.slice(0, n == null ? chain.length : n).forEach(([layer, per]) => {
      ['祿', '權', '科', '忌'].forEach((mk) => {      // per.sihua 為 標記->星
        const s = per.sihua[mk];
        const p = palaceOf(natal, s);
        if (p) {
          const d = layer + s + '化' + mk;
          out[p.index].push([layer, '化' + mk, d], [layer, s + '化' + mk, d]);
        }
      });
      Object.keys(per.stars).forEach((name) => out[per.stars[name]].push([layer, name, name]));
    });
    return out;
  }

  /** 疊盤：每宮 [層, 記號, 說明]；upto 決定疊到哪一層 */
  function layerItems(ov, upto) {
    return chainItems(ov.natal, [['大限', ov.decade], ['流年', ov.annual]], LAYERS.indexOf(upto || '流年'));
  }

  /** 時間層：{ ov, chain } */
  function scopeChain(chart, year, scope, month, leap) {
    const ov = overlay(chart, year);
    if (scope === '大限') return { ov, chain: [['大限', ov.decade]] };
    if (scope === '流月') return { ov, chain: [['大限', ov.decade], ['流年', ov.annual], ['流月', monthPeriod(chart, year, month || 1, !!leap)]] };
    return { ov, chain: [['大限', ov.decade], ['流年', ov.annual]] };
  }

  const boardTokens = (items) => items.map((cell) => cell.map((x) => x[1]));

  function signs(items, i) {
    const here = items[i], both = here.concat(items[opposite(i)]);
    const bad = both.filter((x) => x[1] === '化忌').map((x) => x[2])
      .concat(here.filter((x) => SHA_SET.has(x[1])).map((x) => x[2]));
    const good = both.filter((x) => ['化祿', '化權', '化科'].includes(x[1]) || LU_SET.has(x[1])).map((x) => x[2]);
    return { '凶': bad, '吉': good };
  }

  function stacks(items) {
    const kinds = [
      ['疊忌', (t) => t === '化忌'],
      ['疊祿', (t) => t === '化祿' || LU_SET.has(t)],
      ['煞疊煞', (t) => SHA_SET.has(t)],
    ];
    const out = [];
    items.forEach((cell, i) => {
      kinds.forEach(([kind, f]) => {
        const hit = cell.filter((x) => f(x[1]));
        if (new Set(hit.map((x) => x[0])).size >= 2) out.push({ index: i, kind, items: hit.map((x) => x[2]) });
      });
      const hua = cell.filter((x) => x[1].charAt(0) === '化');
      if (new Set(hua.map((x) => x[0])).size >= 2) {
        out.push({ index: i, kind: '四化疊四化', items: hua.map((x) => x[2]) });
      }
    });
    return out;
  }

  function disasterPalaces(items, kind) {
    const want = (kind || '凶') === '凶' ? (t) => t === '化忌' : (t) => t === '化祿' || LU_SET.has(t);
    const out = [];
    items.forEach((cell, i) => { if (cell.filter((x) => want(x[1])).length >= 2) out.push(i); });
    return out;
  }

  function yuji(items) {
    const ji = [];
    items.forEach((cell, i) => cell.forEach((x) => { if (x[1] === '化忌') ji.push([i, x[2]]); }));
    const zs = [...new Set(ji.map((x) => x[0]))].filter((i) => ji.filter((x) => x[0] === i).length >= 2);
    return zs.sort((a, b) => a - b)
      .map((z) => ({ index: z, rest: ji.filter((x) => x[0] !== z) }))
      .filter((y) => y.rest.length);
  }

  /** 一年的引動總覽 */
  function yearOverview(chart, year, patData) {
    const ov = overlay(chart, year);
    const items = layerItems(ov);
    const natalNames = chart.palaces.map((p) => p.name);
    let newPatterns = [];
    if (patData) {
      const natal = new Set(findPatterns(chart, patData).map((h) => h.id + '@' + h.index));
      newPatterns = findPatterns(chart, patData, boardTokens(items))
        .filter((h) => !natal.has(h.id + '@' + h.index));
    }
    return {
      year, age: ov.age,
      mingMing: ov.decade.mingIndex === ov.annual.mingIndex,
      annualMingOn: { '本命': natalNames[ov.annual.mingIndex], '大限': ov.decade.names[ov.annual.mingIndex] },
      decadeMingOn: natalNames[ov.decade.mingIndex],
      stacks: stacks(items), yuji: yuji(items), newPatterns,
    };
  }

  const indexOfName = (names, name) => Number(Object.keys(names).find((k) => names[k] === name));

  /** 主題判斷式：topic 宮名、direction 凶／吉；scope 見 SCOPES（流月要給 month） */
  function topicCheck(chart, year, topic, direction, scope, month, leap) {
    direction = direction || '凶';
    scope = scope || '流年';
    topic = palaceName(topic);
    const { chain } = scopeChain(chart, year, scope, month, leap);
    const natalNames = {};
    chart.palaces.forEach((p) => { natalNames[p.index] = p.name; });
    const names = { '本命': natalNames };
    chain.forEach(([layer, per]) => { names[layer] = per.names; });
    const order = ['本命'].concat(chain.map((x) => x[0]));
    const gen = order.slice(-3);                  // 三代（大限版只有兩代）
    const full = chainItems(chart, chain);
    const layers = gen.map((layer) => {
      const i = indexOfName(names[layer], topic);
      const sg = signs(chainItems(chart, chain, order.indexOf(layer)), i);
      return { layer, index: i, signs: sg, ok: sg[direction].length > 0 };
    });
    const [top, topPer] = chain[chain.length - 1];
    const mid = gen[gen.length - 2];
    const grand = gen.length === 3 ? gen[0] : null;
    const mIdx = indexOfName(names[mid], topic);
    const tIdx = indexOfName(names[top], topic);
    const line = new Set([mIdx, opposite(mIdx)]);
    if (grand) { const gIdx = indexOfName(names[grand], topic); line.add(gIdx); line.add(opposite(gIdx)); }
    const topHua = [];
    ['祿', '權', '科', '忌'].forEach((mk) => {
      const s = topPer.sihua[mk];
      const p = palaceOf(chart, s);
      if (p) topHua.push([p.index, top + s + '化' + mk]);
    });
    const huaIn = topHua.filter((x) => line.has(x[0])).map((x) => x[1]);
    const zaiHit = [];
    disasterPalaces(full, direction).forEach((z) => {
      const zl = [z, opposite(z)];
      const why = [];
      if (zl.includes(topPer.mingIndex)) why.push(top + '命宮');
      topHua.filter((x) => x[0] === z).forEach((x) => why.push(x[1]));
      if (zl.includes(tIdx) || zl.includes(opposite(tIdx))) why.push(top + pn(topic) + '線');
      if (why.length) zaiHit.push({ index: z, by: why });
    });
    const rules = [
      { rule: gen.length === 3 ? '三代論' : '兩代論', ok: layers.every((x) => x.ok),
        detail: layers.map((x) => x.layer + pn(topic) + (x.ok ? '✓' : '✗')).join('、') },
      { rule: '命踩關鍵宮位', ok: topPer.mingIndex === mIdx,
        detail: top + '命宮在' + ZHI[topPer.mingIndex] + '，' + mid + pn(topic) + '在' + ZHI[mIdx] },
      { rule: top + '四化引動', ok: huaIn.length > 0,
        detail: huaIn.join('、') || (grand ? top + '四化未入' + mid + '或' + grand + pn(topic) + '線' : top + '四化未入' + mid + pn(topic) + '線') },
      { rule: direction === '凶' ? '引動災宮' : '引動祿宮', ok: zaiHit.length > 0,
        detail: zaiHit.map((z) => ZHI[z.index] + '宮由' + z.by.join('、') + '引動').join('；') ||
          ('無' + (direction === '凶' ? '災宮' : '祿宮') + '或未被引動') },
    ];
    return { year, topic, direction, layers, rules, score: rules.filter((r) => r.ok).length, scope };
  }

  // ------------------------------------------------------------ 主題報告（對應 app/topics.py）
  const STEPS = ['流年', '大限', '本命'];
  const SHAPOLANG = ['七殺', '破軍', '貪狼'];

  function verdict(good, bad, data) {
    const v = {};
    data.verdicts.forEach((x) => { v[x.when] = x.text; });
    if (bad >= 3 && bad > good) return v['凶≥3且凶>吉'];
    if (good >= 3 && good > bad) return v['吉≥3且吉>凶'];
    if (good >= 3 && bad >= 3) return v['吉≥3且凶≥3'];
    return v['其他'];
  }

  function foundIn(items, indices, wanted) {
    const out = [];
    indices.forEach((i) => items[i].forEach((x) => {
      if (wanted.has(x[1]) && !out.includes(x[2])) out.push(x[2]);
    }));
    return out;
  }

  /** 結論句的「這一年」依時間層換掉；大限版只有兩代 */
  function scopeVerdict(text, scope) {
    const t = text.replace('這一年', PERIOD_WORD[scope]);
    return scope === '大限' ? t.split('三代').join('兩代') : t;
  }

  /** 主題報告核心：data 為 topics.json，patData 為 patterns.json；scope 見 SCOPES（流月要給 month） */
  function topicReport(chart, year, topicId, data, patData, scope, month, leap) {
    scope = scope || '流年';
    const t = data.topics.find((x) => x.id === topicId);
    const { ov, chain } = scopeChain(chart, year, scope, month, leap);
    const order = ['本命'].concat(chain.map((x) => x[0]));
    const stepsOrder = order.slice().reverse();
    const names = { '本命': {} };
    chart.palaces.forEach((p) => { names['本命'][p.index] = p.name; });
    chain.forEach(([layer, per]) => { names[layer] = per.names; });
    const [top, topPer] = chain[chain.length - 1];
    const full = chainItems(chart, chain);
    const upto = {};
    order.forEach((layer) => { upto[layer] = chainItems(chart, chain, order.indexOf(layer)); });
    const hits = {};
    order.forEach((layer) => { hits[layer] = findPatterns(chart, patData, boardTokens(upto[layer])); });
    const rulesOf = (tc) => tc.rules.map((r) => [r.rule, r.ok, r.detail]);

    const palaces = t.palaces.map((name) => {
      const bad = topicCheck(chart, year, name, '凶', scope, month, leap);
      const good = topicCheck(chart, year, name, '吉', scope, month, leap);
      const steps = stepsOrder.map((layer) => {
        const i = indexOfName(names[layer], name);
        const sg = signs(upto[layer], i);
        const mains = chart.palaces[i].stars.filter((s) => MAIN_STARS.includes(s));
        const borrowed = mains.length ? [] :
          chart.palaces[opposite(i)].stars.filter((s) => MAIN_STARS.includes(s));
        const brightness = {};
        mains.forEach((s) => { brightness[s] = chart.palaces[i].brightness[s] || ''; });
        return {
          layer, index: i, zhi: ZHI[i], main_stars: mains, borrowed, brightness,
          hua: upto[layer][i].filter((x) => x[1].charAt(0) === '化').map((x) => x[2]),
          bad: sg['凶'], good: sg['吉'],
          patterns: hits[layer].filter((h) => h.index === i).map((h) => [h.name, h.kind]),
        };
      });
      const szz = sanfangSizheng(indexOfName(names[top], name));
      const factors = t.factors.map((f) => ({ label: f.label, kind: f.kind,
        found: foundIn(full, szz, new Set(f.items)) }));
      const remedies = [];
      const natal = {};
      chart.palaces.forEach((p) => Object.keys(p.sihua).forEach((s) => { natal[s] = p.sihua[s]; }));
      const inv = (m) => { const o = {}; ['祿', '權', '科', '忌'].forEach((mk) => { o[m[mk]] = mk; }); return o; };
      [['本命', natal]].concat(chain.map(([layer, per]) => [layer, inv(per.sihua)])).forEach(([layer, sh]) => {
        Object.keys(sh).forEach((s) => {
          const p = palaceOf(chart, s);
          if (sh[s] === '忌' && p && szz.includes(p.index) && data.remedies[s]) {
            remedies.push({ layer, star: s, index: p.index, entries: data.remedies[s] });
          }
        });
      });
      return { name, steps, bad: { score: bad.score, rules: rulesOf(bad) },
               good: { score: good.score, rules: rulesOf(good) }, factors, remedies };
    });

    const main = palaces[0];
    const directions = t.directions || ['凶', '吉'];
    const goodScore = directions.includes('吉') ? main.good.score : 0;
    const rf = t.factors.find((f) => f.label === t.related_factor);
    const related = (t.related || []).map((rname) => {
      const i = indexOfName(names[top], rname);
      const e = { name: rname, index: i, bad: topicCheck(chart, year, rname, '凶', scope, month, leap).score,
                  good: topicCheck(chart, year, rname, '吉', scope, month, leap).score };
      if (rf) e.found = foundIn(full, [i], new Set(rf.items));
      return e;
    });
    const notes = [];
    if (t.decade_ming_shapolang) {
      const dm = chart.palaces[ov.decade.mingIndex].stars.filter((s) => SHAPOLANG.includes(s));
      if (dm.length) notes.push('大限命宮有' + dm.join('、') + '（殺破狼），這十年工作波動加劇。');
    }
    const primaryTopIdx = indexOfName(names[top], main.name);
    const strengthNote = palaceStrengthSummary(chart, primaryTopIdx, top + main.name).note;
    if (strengthNote) notes.push(strengthNote);
    return { id: t.id, title: t.title, question: t.question, year, age: ov.age,
             scope, label: scope === '流年' ? String(year) : topPer.label, directions,
             verdict: scopeVerdict(verdict(goodScore, main.bad.score, data), scope), palaces, related, notes,
             teaching: t.note, source: t.source };
  }

  /** 年度回顧：計算 12 流月引動宮位，並與實際事件比對統計應驗率 */
  function annualReview(chart, year, events) {
    const ov = overlay(chart, year);
    const starPal = (st) => {
      const q = chart.palaces.find((p) => p.stars.includes(st));
      return q ? q.name : '';
    };
    const starIdx = (st) => chart.palaces.findIndex((p) => p.stars.includes(st));
    const months = [];
    const byMonth = {};
    for (let m = 1; m <= 12; m++) {
      const mp = monthPeriod(chart, year, m);
      const luStar = mp.sihua['祿'] || '';
      const jiStar = mp.sihua['忌'] || '';
      const li = starIdx(luStar);
      const ji = starIdx(jiStar);
      const luTrig = li < 0 ? [] : Array.from(new Set([chart.palaces[li].name, chart.palaces[opposite(li)].name, ...sanhe(li).map((k) => chart.palaces[k].name)]));
      const jiTrig = ji < 0 ? [] : Array.from(new Set([chart.palaces[ji].name, chart.palaces[opposite(ji)].name]));
      const row = {
        month: m, label: mp.label, mingPalace: chart.palaces[mp.mingIndex].name,
        luStar, luPalace: starPal(luStar), jiStar, jiPalace: starPal(jiStar),
        luTriggered: luTrig, jiTriggered: jiTrig, events: [],
      };
      months.push(row);
      byMonth[m] = row;
    }
    let verifiedCount = 0; let hitCount = 0; let alignedCount = 0;
    const unscheduled = [];
    (events || []).filter((e) => e.year === year).forEach((e) => {
      const reasons = [];
      const row = e.month >= 1 && e.month <= 12 ? byMonth[e.month] : null;
      if (row) {
        if (e.direction === '吉' && row.luTriggered.includes(e.palace)) reasons.push('農曆' + e.month + '月流月化祿（' + row.luStar + '）引動' + e.palace);
        if (e.direction === '凶' && row.jiTriggered.includes(e.palace)) reasons.push('農曆' + e.month + '月流月化忌（' + row.jiStar + '）沖引' + e.palace);
        if (row.mingPalace === e.palace) reasons.push('流月命宮踏入' + e.palace);
      }
      const tc = topicCheck(chart, year, e.palace, e.direction || '吉');
      if (tc.score >= 2) reasons.push('流年三代判斷式 ' + tc.score + '/4 符合');
      if (reasons.length) alignedCount++;
      if (['應驗', '部分應驗', '未應驗'].includes(e.outcome)) {
        verifiedCount++;
        if (e.outcome === '應驗' || e.outcome === '部分應驗') hitCount++;
      }
      const item = { event: e, matched: reasons.length > 0, reasons };
      if (row) row.events.push(item); else unscheduled.push(item);
    });
    return {
      year, age: ov.age,
      annualMing: chart.palaces[ov.annual.mingIndex].name,
      annualLu: starPal(ov.annual.sihua['祿']) + '（' + (ov.annual.sihua['祿'] || '') + '）',
      annualJi: starPal(ov.annual.sihua['忌']) + '（' + (ov.annual.sihua['忌'] || '') + '）',
      months, unscheduled, verifiedCount, hitCount, alignedCount,
      hitRate: verifiedCount ? hitCount / verifiedCount : null,
    };
  }

  // ------------------------------------------------------------ 盤面顯示用
  /** 某星在三層的四化：[['本命','祿'], ['大限','忌'], ...]；ov 為 null 時只看本命 */
  function huaOf(chart, ov, star) {
    const out = [];
    const p = chart.palaces.find((q) => q.stars.includes(star));
    if (p && p.sihua[star]) out.push(['本命', p.sihua[star]]);
    if (ov) {
      [['大限', ov.decade], ['流年', ov.annual]].forEach(([layer, per]) => {
        ['祿', '權', '科', '忌'].forEach((mk) => { if (per.sihua[mk] === star) out.push([layer, mk]); });
      });
    }
    return out;
  }

  /** 應期查詢：預設目標清單與未來 10 年（120 個流月）掃描 */
  const DEFAULT_YINGQI_TARGETS = [
    { id: 'marriage', label: '結婚／脫單感情', primaryPalace: '夫妻', relatedPalaces: ['福德', '命宮', '紅鸞'], direction: '吉', description: '聚焦夫妻宮與福德宮，尋找流年判斷式成立且流月祿權科、紅鸞天喜引動之年月' },
    { id: 'buy_house', label: '買房／置產搬遷', primaryPalace: '田宅', relatedPalaces: ['財帛', '遷移'], direction: '吉', description: '聚焦田宅宮與財帛宮，尋找庫位進祿與流月化祿引動置產之時機' },
    { id: 'promotion', label: '升職／跳槽求職', primaryPalace: '官祿', relatedPalaces: ['命宮', '遷移'], direction: '吉', description: '聚焦官祿宮與遷移／命宮，篩選權祿聚會與三代判斷式共振之強力年月' },
    { id: 'wealth', label: '正偏財／投資進財', primaryPalace: '財帛', relatedPalaces: ['田宅', '官祿'], direction: '吉', description: '聚焦財帛宮與田宅宮，標記疊祿、雙祿與流月進財引動之時期' },
    { id: 'exam', label: '考試／考證進修', primaryPalace: '官祿', relatedPalaces: ['父母', '命宮'], direction: '吉', description: '聚焦官祿與父母（文書）宮，尋找化科、化祿與昌曲會照之考運高峰' },
    { id: 'relocate', label: '遠行／外派遷移', primaryPalace: '遷移', relatedPalaces: ['命宮', '官祿'], direction: '吉', description: '聚焦遷移宮，查找流月引動驛動與出外見貴人之強月分' },
    { id: 'health_warn', label: '健康／破耗避險（忌引）', primaryPalace: '疾厄', relatedPalaces: ['命宮', '財帛'], direction: '凶', description: '反查忌星／雙忌引動疾厄或財帛最強之年月，提前作為保守避險與健檢提醒' },
  ];

  function scanYingqi(chart, opts) {
    opts = opts || {};
    const birthY = (chart.birthSolar && chart.birthSolar.y) || chart.lunar.year;
    const startYear = Math.max(birthY, opts.startYear || new Date().getFullYear());
    const yearsCount = opts.yearsCount || 10;
    const target = opts.target || DEFAULT_YINGQI_TARGETS[0];
    const primary = opts.customPalace || target.primaryPalace || '夫妻';
    const related = opts.customPalace ? [] : (target.relatedPalaces || []);
    const dir = opts.customDirection || target.direction || '吉';
    const label = opts.customPalace ? (pn(primary) + '（' + dir + '引動）') : target.label;
    const limit = opts.limit || 24;

    const indexOfPalace = (name) => {
      const idx = chart.palaces.findIndex((p) => p.name === name);
      return idx >= 0 ? idx : 0;
    };
    const indexOfStar = (star) => (star ? chart.palaces.findIndex((p) => p.stars.includes(star)) : -1);

    const targetIdx = indexOfPalace(primary);
    const oppIdx = opposite(targetIdx);
    const szzSet = new Set(sanfangSizheng(targetIdx));
    const relSet = new Set(related.filter((rp) => PALACE_NAMES.includes(rp)).map(indexOfPalace));

    const allHits = [];
    const yearlyBest = [];

    for (let dy = 0; dy < yearsCount; dy++) {
      const y = startYear + dy;
      if (y < birthY || y > 2600) continue;
      const ov = overlay(chart, y);
      const tc = topicCheck(chart, y, primary, dir);
      const annOverview = yearOverview(chart, y);

      const annEv = [];
      const okRules = tc.rules.filter((r) => r.ok);
      if (okRules.length) {
        annEv.push(y + ' 流年三代判斷式 ' + tc.score + '/4（' + okRules.map((r) => r.rule).join('、') + '）');
      }
      annOverview.stacks.forEach((st) => {
        if (st.index === targetIdx || st.index === oppIdx) {
          if ((dir === '吉' && st.kind.includes('祿')) || (dir === '凶' && st.kind.includes('忌'))) {
            annEv.push('本年 ' + st.kind + ' 落' + (st.index === targetIdx ? pn(primary) : '對宮') + '（' + st.items.join('、') + '）');
          }
        }
      });

      const layerLu = [];
      const layerJi = [];
      Object.entries(chart.sihua || {}).forEach(([star, mk]) => {
        const idx = indexOfStar(star);
        if (idx >= 0) {
          if (mk === '祿') layerLu.push(['生年', idx, star]);
          if (mk === '忌') layerJi.push(['生年', idx, star]);
        }
      });
      [['大限', ov.decade], ['流年', ov.annual]].forEach(([lbl, per]) => {
        if (per.sihua['祿']) {
          const idx = indexOfStar(per.sihua['祿']);
          if (idx >= 0) layerLu.push([lbl, idx, per.sihua['祿']]);
        }
        if (per.sihua['忌']) {
          const idx = indexOfStar(per.sihua['忌']);
          if (idx >= 0) layerJi.push([lbl, idx, per.sihua['忌']]);
        }
      });

      let bestOfYear = null;
      for (let m = 1; m <= 12; m++) {
        const mp = monthPeriod(chart, y, m);
        let score = tc.score * 2;
        const ev = [...annEv];
        let caution = null;

        if (mp.mingIndex === targetIdx) {
          score += 3;
          ev.push('流月命宮踏入' + pn(primary));
        } else if (mp.mingIndex === oppIdx) {
          score += 2;
          ev.push('流月命宮對拱' + pn(primary));
        } else if (szzSet.has(mp.mingIndex)) {
          score += 1;
        }

        const mLu = mp.sihua['祿'] || '';
        const mQuan = mp.sihua['權'] || '';
        const mKe = mp.sihua['科'] || '';
        const mJi = mp.sihua['忌'] || '';
        const mLuIdx = indexOfStar(mLu);
        const mQuanIdx = indexOfStar(mQuan);
        const mKeIdx = indexOfStar(mKe);
        const mJiIdx = indexOfStar(mJi);

        if (dir === '吉') {
          if (mLuIdx === targetIdx) { score += 5; ev.push('流月化祿（' + mLu + '）直入' + pn(primary)); }
          else if (mLuIdx === oppIdx) { score += 4; ev.push('流月化祿（' + mLu + '）照入' + pn(primary)); }
          else if (szzSet.has(mLuIdx)) { score += 2; ev.push('流月化祿（' + mLu + '）入三方'); }
          else if (relSet.has(mLuIdx)) { score += 2; ev.push('流月化祿（' + mLu + '）引動相關宮位（' + pn(chart.palaces[mLuIdx].name) + '）'); }

          if (mQuanIdx === targetIdx || mQuanIdx === oppIdx) { score += 2; ev.push('流月化權（' + mQuan + '）加會' + pn(primary)); }
          if (mKeIdx === targetIdx || mKeIdx === oppIdx) { score += 2; ev.push('流月化科（' + mKe + '）照拂' + pn(primary)); }

          const luLayers = layerLu.filter((x) => x[1] === targetIdx || x[1] === oppIdx).map((x) => x[0] + '祿(' + x[2] + ')');
          if (mLuIdx === targetIdx || mLuIdx === oppIdx) luLayers.push('流月祿(' + mLu + ')');
          if (luLayers.length >= 2) { score += luLayers.length + 1; ev.push('多層疊祿共振：' + luLayers.join('＋')); }

          if ((!opts.customPalace && target.id === 'marriage') || related.includes('紅鸞')) {
            const luanIdx = indexOfStar('紅鸞');
            if (luanIdx >= 0 && (mLuIdx === luanIdx || mp.mingIndex === luanIdx)) {
              score += 2;
              ev.push('流月觸動紅鸞星動');
            }
          }
          if (mJiIdx === targetIdx || mJiIdx === oppIdx) {
            score -= 2;
            caution = '同時見流月化忌（' + mJi + '）入本對宮，防事成前後生變數或口舌';
          }
        } else {
          if (mJiIdx === targetIdx) { score += 5; ev.push('流月化忌（' + mJi + '）直入' + pn(primary)); }
          else if (mJiIdx === oppIdx) { score += 4; ev.push('流月化忌（' + mJi + '）對沖' + pn(primary)); }
          else if (szzSet.has(mJiIdx)) { score += 2; ev.push('流月化忌（' + mJi + '）入三方'); }
          else if (relSet.has(mJiIdx)) { score += 2; ev.push('流月化忌（' + mJi + '）引動相關宮位（' + pn(chart.palaces[mJiIdx].name) + '）'); }

          const jiLayers = layerJi.filter((x) => x[1] === targetIdx || x[1] === oppIdx).map((x) => x[0] + '忌(' + x[2] + ')');
          if (mJiIdx === targetIdx || mJiIdx === oppIdx) jiLayers.push('流月忌(' + mJi + ')');
          if (jiLayers.length >= 2) { score += jiLayers.length + 2; ev.push('多層疊忌警示：' + jiLayers.join('＋')); }
          if (mLuIdx === targetIdx || mLuIdx === oppIdx) {
            score -= 1;
            caution = '同時有流月化祿（' + mLu + '）調候緩衝';
          }
        }

        if (!ev.length) continue;
        const hit = { year: y, age: ov.age, month: m, monthLabel: mp.label, score, annualRuleScore: tc.score, direction: dir, targetPalace: primary, evidence: ev, caution };
        allHits.push(hit);
        if (!bestOfYear || hit.score > bestOfYear.score) bestOfYear = hit;
      }
      if (bestOfYear) yearlyBest.push(bestOfYear);
    }

    allHits.sort((a, b) => (b.score - a.score) || (a.year - b.year) || (a.month - b.month));
    return { targetLabel: label, primaryPalace: primary, direction: dir, startYear, yearsCount, topMonths: allHits.slice(0, limit), yearlyBest };
  }

  /** 相似命盤比對：比較命宮主星、同格局、大限走向並附帶該盤事件日誌 */
  function compareSimilarCharts(base, records, opts) {
    opts = opts || {};
    const patData = opts.patterns || null;
    const allEvents = Array.isArray(opts.events) ? opts.events : [];
    const excludeKey = opts.excludeKey || null;
    const requireMatch = opts.requireMatch !== false;
    const fallbackSchool = opts.school || base.school;

    const mingMains = (c) => {
      const own = c.palaces[c.mingIndex].stars.filter((s) => MAIN_STARS.includes(s));
      return own.length ? own : borrowedStars(c, c.mingIndex).filter((s) => MAIN_STARS.includes(s));
    };
    const baseMingStars = mingMains(base);
    const baseMingSet = new Set(baseMingStars);
    const basePatterns = patData ? new Set(findPatterns(base, patData).map((h) => h.name)) : new Set();
    const baseShen = base.palaces[base.shenIndex].name;
    const sameSet = (a, b) => a.length === b.length && b.every((x) => a.includes(x));

    const seen = new Set();
    const out = [];
    (records || []).forEach((rec) => {
      if (!rec || !rec.date || !rec.time || !rec.gender) return;
      const coreKey = rec.date + '|' + rec.time + '|' + rec.gender;
      if (excludeKey && (rec.id === excludeKey || coreKey === excludeKey)) return;
      const dupKey = coreKey + '|' + (rec.twinOrder || rec.twin || 1);
      if (seen.has(dupKey)) return;
      seen.add(dupKey);

      const dParts = String(rec.date).split('-').map(Number);
      const tParts = String(rec.time).split(':').map(Number);
      if (dParts.length !== 3 || tParts.length < 2 || dParts.some(Number.isNaN) || tParts.some(Number.isNaN)) return;
      let other;
      try {
        const recSchool = Object.assign({}, rec.school || fallbackSchool || {});
        recSchool.twinOrder = rec.twinOrder || (rec.twin || 1);
        other = chartFromSolar(
          { y: dParts[0], m: dParts[1], d: dParts[2], h: tParts[0], mi: tParts[1] },
          rec.gender,
          recSchool
        );
      } catch (_) { return; }

      const otherMing = mingMains(other);
      const sharedMing = [...new Set(otherMing.filter((s) => baseMingSet.has(s)))];
      const exactMingStars = baseMingStars.length > 0 && sameSet(baseMingStars, otherMing);
      const sameMingZhi = other.mingIndex === base.mingIndex;
      const sameDayunDir = other.dayunDirection === base.dayunDirection;
      const sameDayunFlow = sameDayunDir && sameMingZhi;
      const sameBureau = other.bureau === base.bureau;
      const sameShen = other.palaces[other.shenIndex].name === baseShen;

      const otherPatterns = patData ? new Set(findPatterns(other, patData).map((h) => h.name)) : new Set();
      const sharedPatterns = [...otherPatterns].filter((n) => basePatterns.has(n)).sort();

      if (requireMatch && !sharedMing.length && !sharedPatterns.length && !sameDayunFlow && !sameMingZhi) return;

      let score = 0;
      const reasons = [];
      if (exactMingStars) { score += 40; reasons.push('同命宮主星：' + otherMing.join('、')); }
      else if (sharedMing.length) { score += Math.min(32, sharedMing.length * 20); reasons.push('共見命宮主星：' + sharedMing.join('、')); }
      if (sameMingZhi) { score += 12; reasons.push('同立命' + ZHI[other.mingIndex] + '宮'); }
      if (sameDayunFlow) { score += 16; reasons.push('大限宮序同向（' + (other.dayunDirection === 1 ? '順行' : '逆行') + '自' + ZHI[other.mingIndex] + '起）'); }
      else if (sameDayunDir) { score += 6; reasons.push('大限同為' + (other.dayunDirection === 1 ? '順行' : '逆行')); }
      if (sharedPatterns.length) {
        const denom = Math.max(basePatterns.size, otherPatterns.size, 1);
        const pts = Math.min(22, Math.max(sharedPatterns.length * 6, Math.round((sharedPatterns.length / denom) * 20)));
        score += pts;
        reasons.push('同格局 ' + sharedPatterns.length + ' 條（' + sharedPatterns.slice(0, 3).join('、') + (sharedPatterns.length > 3 ? '…' : '') + '）');
      }
      if (sameBureau) { score += 5; reasons.push('同為' + other.bureau); }
      if (sameShen) { score += 5; reasons.push('同身宮在' + pn(baseShen)); }

      const finalScore = Math.max(0, Math.min(100, score));
      if (!finalScore) return;

      const keys = new Set([rec.id, coreKey, coreKey + '|' + (rec.place || '')].filter(Boolean));
      const events = allEvents.filter((e) => e && keys.has(e.profile)).sort((a, b) => ((b.year || 0) - (a.year || 0)) || ((b.month || 0) - (a.month || 0)));
      const head = (rec.name && String(rec.name).trim()) || (rec.date + '（' + rec.gender + '）');
      const label = rec.category ? (head + ' · ' + rec.category) : head;
      out.push({
        record: rec, label, chart: other, score: finalScore, mingStars: otherMing,
        sharedMingStars: sharedMing, exactMingStars, sameMingZhi, sharedPatterns,
        sameDayunDir, sameDayunFlow, sameBureau, sameShen, reasons, events,
      });
    });

    return out.sort((a, b) => b.score - a.score);
  }

  // ---------------------------------------------------------- 疊宮規則（大耕進階班，knowledge/overlay_rules.json）
  // 與 app/overlay_rules.py、flutter_app/lib/overlay_rules.dart 對跑（app/fixtures/expected.json 的 overlay_rules）
  /** 同一格的三層宮名：natal 本命、decade 大限、annual 流年、small 小限 */
  function overlayCell(chart, ov, i) {
    return { natal: chart.palaces[i].name, decade: ov.decade.names[i], annual: ov.annual.names[i], small: ov.small.names[i] };
  }
  /** 疊宮規則命中：[{ index, rule }]；rule.stars 為選填條件（該格本命主星需有交集） */
  function overlayRuleHits(chart, ov, rules) {
    const out = [];
    for (let i = 0; i < 12; i++) {
      const cell = overlayCell(chart, ov, i);
      const mains = chart.palaces[i].stars.filter((s) => MAIN_STARS.includes(s));
      for (const r of (rules && rules.stack) || []) {
        if (Object.keys(r.when).some((k) => cell[k] !== r.when[k])) continue;
        if (r.stars && r.stars.length && !r.stars.some((s) => mains.includes(s))) continue;
        out.push({ index: i, rule: r });
      }
    }
    return out;
  }
  const anheName = (n) => (n === '交友' ? '僕役宮' : n.endsWith('宮') ? n : n + '宮');
  /** 12 宮各自對應的暗合示例序號（rules.anhe 的索引；講義沒舉例的組合為 -1） */
  function anheRuleIndex(chart, rules) {
    const out = new Array(12).fill(-1);
    for (let i = 0; i < 12; i++) {
      const pair = [anheName(chart.palaces[i].name), anheName(chart.palaces[LIUHE[i]].name)];
      out[i] = ((rules && rules.anhe) || []).findIndex((r) => r.pair.length === 2 && pair.every((n) => r.pair.includes(n)));
    }
    return out;
  }

  const api = {
    overlayCell, overlayRuleHits, anheRuleIndex,
    huaOf, LAYER_COLOR: { '本命': '#c0392b', '大限': '#1e8449', '流年': '#1f5fa8' },
    topicReport, verdict, annualReview, DEFAULT_YINGQI_TARGETS, scanYingqi, compareSimilarCharts,
    layerItems, boardTokens, yearOverview, topicCheck, disasterPalaces, yuji,
    boardOf, withBorrowedMainStars, makeMatcher, findPatterns, patternConditionLines, PATTERN_PLACE_NAMES, normalizeCustomPattern, mergePatternsData, patternOverview, PATTERN_KIND_ORDER,
    GAN, ZHI, PALACE_NAMES, MAIN_STARS, BUREAU, SIHUA,
    GENG_VARIANTS, DEFAULT_GENG, WU_VARIANTS, DEFAULT_WU, REN_VARIANTS, DEFAULT_REN, GUI_VARIANTS, DEFAULT_GUI,
    sihuaQuad, kuiyueOf, flowStars, FLOW_STARS,
    LATE_ZI_OPTIONS, LEAP_OPTIONS, HUOLING_OPTIONS, KUIYUE_OPTIONS, TIANMA_OPTIONS, XIAOXIAN_OPTIONS, SHENSHA_RULE_OPTIONS,
    YEAR_SWITCH_OPTIONS, FLOW_STAR_LEVEL_OPTIONS, BRIGHTNESS_SCHOOL_OPTIONS, CHART_MODE_OPTIONS,
    DEFAULT_SCHOOL, schoolFrom, SIHUA_STAR_CHOICES, normalizeCustomSihua, parseCustomSihua, effectiveMonth, lichunJd, effectiveStemBranchYear,
    luYangTuo, lunarMonthOf, leapMonthOf, daysInLunarMonth, solarFromLunar, dayGanzhiIndex,
    monthPeriod, dayPeriod, hourPeriod,
    MINOR_STARS, BRIGHTNESS, ZHONGZHOU_BRIGHTNESS, brightnessTableFor, starBrightness, STAR_WUXING, ZHI_WUXING, INFLUENCE_WEIGHTS,
    BRIGHTNESS_WEIGHTS, brightnessScore, starElement, wuxingRelation, palaceStrengthSummary,
    opposite, sanhe, sanfangSizheng, flanking, anhe, influence,
    borrowedStars, palaceName, relativePalace,
    toLunar, isValidSolarDate, chartFromSolar, chartFromLunar, labeledMonths, jdFromYmd, dateFromJd, solarTermLocal, starPositions, ziweiPosition, hourZhi,
    CHILDHOOD_OPTIONS, MULTIPLE_BIRTH_PALACE_OPTIONS,
    TONGXIAN_PALACES, tongxianOf, decadeOf, yearPeriod, xiaoxian, doujun, overlay,
    PALACE_AGE_LIMIT, annualAgesByPalace, xiaoxianAgesByPalace,
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.Ziwei = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
