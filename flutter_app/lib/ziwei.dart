/// 紫微斗數引擎（Dart）
///
/// 與 app/ziwei.py、app/lunar.py、app/periods.py、mobile/ziwei.js 逐條對應。
/// 純 Dart（只依賴 dart:math），可獨立用 `dart run tool/parity.dart` 驗證。
library ziwei;

import 'dart:math' as math;

const String ganChars = '甲乙丙丁戊己庚辛壬癸';
const String zhiChars = '子丑寅卯辰巳午未申酉戌亥';

const int zi = 0, chou = 1, yin = 2, mao = 3, chen = 4, si = 5;
const int wu = 6, wei = 7, shen = 8, you = 9, xu = 10, hai = 11;

const List<String> palaceNames = [
  '命宮',
  '兄弟',
  '夫妻',
  '子女',
  '財帛',
  '疾厄',
  '遷移',
  '交友',
  '官祿',
  '田宅',
  '福德',
  '父母',
];

/// 顯示用宮名（設定可選「交友／僕役」「官祿／事業」）。
///
/// 內部一律用 [palaceNames]：知識庫、教材索引、格局、門派計算都以內部名稱為鍵，不受影響。
/// 只有給人看的文字要經過 [pn]（單一宮名）或 [text]（程式組出的句子）。
/// 講義逐頁原文與影片逐字稿是引用，保留原樣、不要套用。
class PalaceNaming {
  static const friendOptions = ['交友', '僕役'];
  static const careerOptions = ['官祿', '事業'];
  static String friend = '交友';
  static String career = '官祿';

  static void apply(Map<String, dynamic> settings) {
    final f = settings['palaceFriend'], c = settings['palaceCareer'];
    friend = friendOptions.contains(f) ? f as String : '交友';
    career = careerOptions.contains(c) ? c as String : '官祿';
  }

  static String of(String internal) => switch (internal) {
        '交友' || '僕役' || '奴僕' => friend,
        '官祿' || '事業' => career,
        _ => internal,
      };

  static final _friendPalace = RegExp('(?:交友|僕役|奴僕)宮');
  static final _careerPalace = RegExp('(?:官祿|事業)宮');
  static final _guanlu = RegExp('官祿(?!主)');

  /// 句子裡的宮名換成顯示名稱：
  /// - 帶「宮」字的一律換（交友宮、僕役宮、官祿宮、事業宮）。
  /// - 選「事業」時，不帶「宮」的「官祿」也換；只有「官祿主」（星的別稱）不動。
  /// - 不帶「宮」的「交友」常是一般用語（交友廣闊），不動；要換的宮名在產生的地方用 [pn]。
  static String text(String s) {
    s = s.replaceAll(_friendPalace, '$friend宮').replaceAll(_careerPalace, '$career宮');
    return career == '官祿' ? s : s.replaceAll(_guanlu, career);
  }
}

/// 單一宮名的顯示名稱
String pn(String internal) => PalaceNaming.of(internal);

const List<String> mainStars = [
  '紫微',
  '天機',
  '太陽',
  '武曲',
  '天同',
  '廉貞',
  '天府',
  '太陰',
  '貪狼',
  '巨門',
  '天相',
  '天梁',
  '七殺',
  '破軍',
];

const List<String> nayin = [
  '金',
  '火',
  '木',
  '土',
  '金',
  '火',
  '水',
  '土',
  '金',
  '木',
  '水',
  '土',
  '火',
  '木',
  '水',
  '金',
  '火',
  '木',
  '土',
  '金',
  '火',
  '水',
  '土',
  '金',
  '木',
  '水',
  '土',
  '火',
  '木',
  '水',
];

const Map<String, int> bureauNum = {
  '水二局': 2,
  '木三局': 3,
  '金四局': 4,
  '土五局': 5,
  '火六局': 6,
};

const Map<int, int> wuhu = {
  0: 2,
  5: 2,
  1: 4,
  6: 4,
  2: 6,
  7: 6,
  3: 8,
  8: 8,
  4: 0,
  9: 0
};

const Map<int, List<String>> sihua = {
  0: ['廉貞', '破軍', '武曲', '太陽'],
  1: ['天機', '天梁', '紫微', '太陰'],
  2: ['天同', '天機', '文昌', '廉貞'],
  3: ['太陰', '天同', '天機', '巨門'],
  4: ['貪狼', '太陰', '右弼', '天機'],
  5: ['武曲', '貪狼', '天梁', '文曲'],
  6: ['太陽', '武曲', '天同', '天相'],
  7: ['巨門', '太陽', '文曲', '文昌'],
  8: ['天梁', '紫微', '左輔', '武曲'],
  9: ['破軍', '巨門', '太陰', '貪狼'],
};

/// 庚干四化兩派（見 app/ziwei.py GENG_VARIANTS）；預設依大耕講義用陽武同相
const Map<String, List<String>> gengVariants = {
  '陽武同相': ['太陽', '武曲', '天同', '天相'],
  '陽武陰同': ['太陽', '武曲', '太陰', '天同'],
};
const String defaultGeng = '陽武同相';

/// 戊干四化兩派；預設通行「貪陰右機」，部分派別用「貪陰陽機」
const Map<String, List<String>> wuVariants = {
  '貪陰右機': ['貪狼', '太陰', '右弼', '天機'],
  '貪陰陽機': ['貪狼', '太陰', '太陽', '天機'],
};
const String defaultWu = '貪陰右機';

/// 壬干四化兩派；預設「梁紫左武」，部分派別用「梁紫府武」
const Map<String, List<String>> renVariants = {
  '梁紫左武': ['天梁', '紫微', '左輔', '武曲'],
  '梁紫府武': ['天梁', '紫微', '天府', '武曲'],
};
const String defaultRen = '梁紫左武';

/// 癸干四化兩派；預設「破巨陰貪」，部分派別用「破巨陽貪」
const Map<String, List<String>> guiVariants = {
  '破巨陰貪': ['破軍', '巨門', '太陰', '貪狼'],
  '破巨陽貪': ['破軍', '巨門', '太陽', '貪狼'],
};
const String defaultGui = '破巨陰貪';

// ── 自訂十干四化（門派設定 customSihua；同 mobile/ziwei.js、app/ziwei.py）────────
/// 可以化祿權科忌的星：十四主星＋左輔右弼、文昌文曲
const List<String> sihuaStarChoices = [
  '紫微', '天機', '太陽', '武曲', '天同', '廉貞', '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍',
  '左輔', '右弼', '文昌', '文曲',
];

/// 正規化自訂四化字串：「干:祿,權,科,忌」以分號分隔，依甲到癸排序；
/// 星名不在 [sihuaStarChoices]、不足 4 顆或重複的那一干略過；同一干寫兩次以後者為準。空字串＝不自訂
String normalizeCustomSihua(String? raw) {
  final out = <int, List<String>>{};
  for (final part in (raw ?? '').split(';')) {
    final kv = part.split(':');
    if (kv.length != 2) continue;
    final g = kv[0].trim();
    final gan = g.length == 1 ? ganChars.indexOf(g) : -1;
    final stars = kv[1].split(',').map((s) => s.trim()).toList();
    if (gan < 0 || stars.length != 4 || stars.toSet().length != 4 || !stars.every(sihuaStarChoices.contains)) continue;
    out[gan] = stars;
  }
  final keys = out.keys.toList()..sort();
  return [for (final g in keys) '${ganChars[g]}:${out[g]!.join(',')}'].join(';');
}

final Map<String, Map<int, List<String>>> _customSihuaCache = {};

/// 自訂四化：天干索引 → [祿, 權, 科, 忌]（只含有自訂的干）
Map<int, List<String>> parseCustomSihua(String raw) => _customSihuaCache.putIfAbsent(raw, () {
      final out = <int, List<String>>{};
      final norm = normalizeCustomSihua(raw);
      if (norm.isEmpty) return out;
      for (final part in norm.split(';')) {
        final kv = part.split(':');
        out[ganChars.indexOf(kv[0])] = List.unmodifiable(kv[1].split(','));
      }
      return out;
    });

List<String> sihuaQuad(int gan, [String geng = defaultGeng, School? school]) {
  if (school != null && school.customSihua.isNotEmpty) {
    final c = parseCustomSihua(school.customSihua)[gan];
    if (c != null) return c;
  }
  if (gan == 6) return gengVariants[school?.geng ?? geng]!;
  if (gan == 4 && school != null) return wuVariants[school.wu]!;
  if (gan == 8 && school != null) return renVariants[school.ren]!;
  if (gan == 9 && school != null) return guiVariants[school.gui]!;
  return sihua[gan]!;
}

const Map<int, List<int>> kuiyue = {
  0: [chou, wei],
  4: [chou, wei],
  6: [chou, wei],
  1: [zi, shen],
  5: [zi, shen],
  2: [hai, you],
  3: [hai, you],
  7: [wu, yin],
  8: [mao, si],
  9: [mao, si],
};

List<int> kuiyueOf(int gan, [String kuiyueRule = '通行午寅']) =>
    (gan == 7 && kuiyueRule == '文墨寅午') ? const [yin, wu] : kuiyue[gan]!;

const Map<int, int> lucun = {
  0: yin,
  1: mao,
  2: si,
  4: si,
  3: wu,
  5: wu,
  6: shen,
  7: you,
  8: hai,
  9: zi,
};

const Map<int, int> tianma = {
  2: shen,
  6: shen,
  10: shen,
  8: yin,
  0: yin,
  4: yin,
  5: hai,
  9: hai,
  1: hai,
  11: si,
  3: si,
  7: si,
};

const Map<int, int> huoxing = {
  2: chou,
  6: chou,
  10: chou,
  8: yin,
  0: yin,
  4: yin,
  5: mao,
  9: mao,
  1: mao,
  11: you,
  3: you,
  7: you,
};

const Map<int, int> lingxing = {
  2: mao,
  6: mao,
  10: mao,
  8: xu,
  0: xu,
  4: xu,
  5: xu,
  9: xu,
  1: xu,
  11: xu,
  3: xu,
  7: xu,
};

const Map<int, int> xiaoxianStart = {
  2: chen,
  6: chen,
  10: chen,
  8: xu,
  0: xu,
  4: xu,
  5: wei,
  9: wei,
  1: wei,
  11: chou,
  3: chou,
  7: chou,
};

const Map<int, int> liuhe = {
  0: 1,
  1: 0,
  2: 11,
  11: 2,
  3: 10,
  10: 3,
  4: 9,
  9: 4,
  5: 8,
  8: 5,
  6: 7,
  7: 6,
};

// 雜曜與星曜屬性：與 app/ziwei.py 的 MINOR_STARS / XIANCHI / BRIGHTNESS / STAR_WUXING 相同
const List<String> minorStars = ['地空', '地劫', '天刑', '天姚', '咸池'];

const Map<int, int> xianchi = {
  yin: mao,
  wu: mao,
  xu: mao,
  shen: you,
  zi: you,
  chen: you,
  si: wu,
  you: wu,
  chou: wu,
  hai: zi,
  mao: zi,
  wei: zi,
};

/// 第 i 個字＝該星在地支 i（子起）的亮度；'-' 表示不會落在該宮
const Map<String, String> brightnessTable = {
  '紫微': '平廟旺旺得旺廟廟旺旺得旺',
  '天機': '廟陷得旺利平廟陷得旺利平',
  '太陽': '陷不旺廟旺旺旺得得平不陷',
  '武曲': '旺廟得利廟平旺廟得利廟平',
  '天同': '旺不利平平廟陷不旺平平廟',
  '廉貞': '平利廟平利陷平利廟平利陷',
  '天府': '廟廟廟得廟得旺廟得旺廟得',
  '太陰': '廟廟旺陷陷陷不不利旺旺廟',
  '貪狼': '旺廟平利廟陷旺廟平利廟陷',
  '巨門': '旺不廟廟陷旺旺不廟廟陷旺',
  '天相': '廟廟廟陷得得廟得廟陷得得',
  '天梁': '廟旺廟廟廟陷廟旺陷得廟陷',
  '七殺': '旺廟廟旺廟平旺廟廟旺廟平',
  '破軍': '廟旺得陷旺平廟旺得陷旺平',
  '文昌': '得廟陷利得廟陷利得廟陷利',
  '文曲': '得廟平旺得廟陷旺得廟陷旺',
  '火星': '陷得廟利陷得廟利陷得廟利',
  // 鈴星亮度已逐宮核對簡少年講義 12 張文墨天機截圖（子陷丑得寅廟卯利辰陷巳得午廟未利申陷酉得戌廟亥利），與主流全書口徑一致
  '鈴星': '陷得廟利陷得廟利陷得廟利',
  '擎羊': '陷廟-陷廟-陷廟-陷廟-',
  '陀羅': '-廟陷-廟陷-廟陷-廟陷',
  // 13 顆核心輔煞與乙級星
  '左輔': '旺廟廟陷廟平旺廟平陷廟不',
  '右弼': '廟廟旺陷廟平旺廟不陷廟平',
  '天魁': '旺旺-廟--廟----旺',
  '天鉞': '--旺--旺-旺廟廟--',
  '祿存': '廟-廟廟-廟廟-廟廟-廟',
  '天馬': '--旺--平--旺--平',
  '地空': '平陷陷平陷廟廟平廟廟陷陷',
  '地劫': '陷陷平平陷不廟平廟平平陷',
  '紅鸞': '廟陷旺廟廟旺旺陷廟旺陷廟',
  '天喜': '旺陷廟旺陷廟廟陷旺廟陷旺',
  '天刑': '平陷廟廟平陷平陷陷廟廟陷',
  '天姚': '陷平旺廟陷平平旺陷廟廟陷',
  '咸池': '陷--平--陷--平--',
  // 27 顆重要雜曜（供 starBrightness 查詢與神煞詳情顯示）
  '大耗': '旺平陷不平陷旺平陷不平陷',
  '解神': '廟平廟廟廟旺廟平不旺廟平',
  '截空': '陷不陷平陷廟廟廟廟廟--',
  '副截空': '陷不陷平陷廟廟廟廟廟--',
  '旬空': '陷平陷平陷廟廟陷廟廟陷平',
  '副旬空': '陷平陷平陷廟廟陷廟廟陷平',
  '天官': '--平旺旺旺廟廟-平平旺',
  '天福': '平-旺平-旺平-廟廟-廟',
  '三台': '平廟平陷廟平旺廟旺廟旺平',
  '八座': '陷廟廟平旺廟旺平廟廟平廟',
  '恩光': '平廟平廟廟平廟旺平陷廟不',
  '天貴': '廟旺平旺旺平廟旺陷廟旺平',
  '天才': '旺平廟旺陷廟旺平廟旺陷廟',
  '天壽': '平廟旺陷廟平平旺旺平廟旺',
  '龍池': '旺平平廟廟陷不廟平廟陷旺',
  '鳳閣': '廟平廟旺陷廟平陷不廟廟旺',
  '天空': '陷平陷平廟廟廟陷旺旺陷平',
  '天哭': '平廟平廟平不陷平廟不平平',
  '天虛': '陷廟旺廟陷旺平陷廟旺陷平',
  '孤辰': '--平--陷--平--陷',
  '寡宿': '-平--陷--不--陷-',
  '破碎': '-陷---陷---平--',
  '華蓋': '-陷--廟--陷--平-',
  '天德': '廟廟平平廟旺旺廟平不廟平',
  '年解': '廟得廟廟廟旺廟得利旺廟得',
  '天傷': '陷平平陷平平陷陷平平平旺',
  '天使': '陷陷平平陷平平平平陷陷旺',
};

/// 中州派五檔制（廟旺平閒陷）：14 主星＋六吉六煞＋祿存天馬共 28 顆核心星（子丑寅卯辰巳午未申酉戌亥）
const Map<String, String> zhongzhouBrightnessTable = {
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

Map<String, String> brightnessTableFor([String brightnessSchool = '全書']) =>
    brightnessSchool == '中州' ? zhongzhouBrightnessTable : brightnessTable;

/// 查詢任意星曜（含雜曜）在指定地支宮位的亮度；無定義或 '-' 回傳空字串
String starBrightness(String star, int zhiIndex,
    [String brightnessSchool = '全書']) {
  final t = brightnessTableFor(brightnessSchool)[star];
  if (t == null) return '';
  final ch = t[((zhiIndex % 12) + 12) % 12];
  return ch == '-' ? '' : ch;
}

const Map<String, String> starWuxing = {
  '紫微': '陰土',
  '天機': '陰木',
  '太陽': '陽火',
  '武曲': '陰金',
  '天同': '陽水',
  '廉貞': '陰火',
  '天府': '陽土',
  '太陰': '陰水',
  '貪狼': '陽木',
  '巨門': '陰水',
  '天相': '陽水',
  '天梁': '陽土',
  '七殺': '陽金',
  '破軍': '陰水',
  '文昌': '陰金',
  '文曲': '陰水',
  '左輔': '陽土',
  '右弼': '陰水',
  '天魁': '陽火',
  '天鉞': '陰火',
  '祿存': '陰土',
  '天馬': '陽火',
  '擎羊': '陽金',
  '陀羅': '陰金',
  '火星': '陽火',
  '鈴星': '陰火',
  '地空': '陰火',
  '地劫': '陽火',
  '紅鸞': '陰水',
  '天喜': '陽水',
  '天姚': '陰水',
  '天刑': '陽火',
  '咸池': '陰水',
};

// 流曜：流昌流曲依天干；祿羊陀魁鉞依天干；馬鸞喜依地支
const Map<int, int> liuChang = {
  0: si,
  1: wu,
  2: shen,
  3: you,
  4: shen,
  5: you,
  6: hai,
  7: zi,
  8: yin,
  9: mao,
};
const Map<int, int> liuQu = {
  0: you,
  1: shen,
  2: wu,
  3: si,
  4: wu,
  5: si,
  6: mao,
  7: yin,
  8: zi,
  9: hai,
};
const List<String> flowStarKeys = [
  '祿',
  '羊',
  '陀',
  '魁',
  '鉞',
  '昌',
  '曲',
  '馬',
  '鸞',
  '喜'
];

Map<String, int> flowStars(int gan, int zhi, String prefix,
    [String kuiyueRule = '通行午寅']) {
  final lu = lucun[gan]!;
  final luan = (mao - zhi) % 12;
  final ky = kuiyueOf(gan, kuiyueRule);
  final pos = {
    '祿': lu,
    '羊': (lu + 1) % 12,
    '陀': (lu - 1) % 12,
    '魁': ky[0],
    '鉞': ky[1],
    '昌': liuChang[gan]!,
    '曲': liuQu[gan]!,
    '馬': tianma[zhi]!,
    '鸞': luan,
    '喜': (luan + 6) % 12,
  };
  return {for (final k in flowStarKeys) '$prefix$k': pos[k]!};
}

const String zhiWuxing = '水土木木土火火土金金土水';

const Map<String, double> brightnessWeights = {
  '廟': 2.0,
  '旺': 1.5,
  '得': 1.0,
  '利': 0.5,
  '平': 0.0,
  '不': -1.0,
  '閒': -1.0,
  '陷': -2.0,
};

double brightnessScore(String? b) => brightnessWeights[b ?? ''] ?? 0.0;

const String _wuxingCycle = '木火土金水';

String starElement(String star) {
  final wx = starWuxing[star];
  return (wx != null && wx.length >= 2) ? wx.substring(1, 2) : '';
}

/// 星曜五行與宮位地支五行的生剋關係：(標籤, 權重)
(String label, double weight) wuxingRelation(String star, int palaceIndex) {
  final se = starElement(star);
  final pe = zhiWuxing[palaceIndex % 12];
  final si = _wuxingCycle.indexOf(se);
  final pi = _wuxingCycle.indexOf(pe);
  if (si < 0 || pi < 0) return ('', 0.0);
  if (si == pi) return ('比旺', 0.5);
  if ((pi + 1) % 5 == si) return ('宮生星', 1.0);
  if ((si + 1) % 5 == pi) return ('星生宮', 0.5);
  if ((si + 2) % 5 == pi) return ('星剋宮', -0.5);
  return ('宮剋星', -1.0);
}

/// 評估宮位主星（若為空宮則借對宮主星）之廟旺利陷與五行生剋：(分數, 摘要文字)
(double score, String note) palaceStrengthSummary(Chart chart, int palaceIndex,
    [String title = '']) {
  final p = chart.palaces[palaceIndex];
  var mains = p.stars.where(mainStars.contains).toList();
  var borrowed = false;
  if (mains.isEmpty) {
    borrowed = true;
    mains = chart.palaces[opposite(palaceIndex)].stars.where(mainStars.contains).toList();
  }
  if (mains.isEmpty) return (0.0, '');
  var total = 0.0;
  final parts = <String>[];
  for (final s in mains) {
    var b = p.brightness[s] ?? '';
    if (b.isEmpty) {
      final t = brightnessTableFor(chart.school.brightnessSchool)[s] ?? '';
      if (palaceIndex < t.length && t[palaceIndex] != '-') b = t[palaceIndex];
    }
    final (rel, w) = wuxingRelation(s, palaceIndex);
    total += (brightnessScore(b) + w) * (borrowed ? 0.7 : 1.0);
    parts.add('$s$b(${rel.isEmpty ? '平' : rel})');
  }
  final tier = total >= 2.5
      ? '得地助旺'
      : (total >= 0.5 ? '平穩順氣' : (total > -1.5 ? '中性微耗' : '落陷受剋'));
  final label = title.isNotEmpty ? title : p.name;
  final note =
      '【廟旺五行】$label（${zhiChars[palaceIndex]}${zhiWuxing[palaceIndex]}）：${borrowed ? '借 ' : ''}${parts.join('、')} → $tier';
  return (total, note);
}

const double tzOffset = 8 / 24;

// ------------------------------------------------------------------ 曆法
double jdFromYmd(int y, int m, int d, double hours) {
  var yy = y, mm = m;
  if (mm <= 2) {
    yy -= 1;
    mm += 12;
  }
  final a = (yy / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (yy + 4716)).floor() +
      (30.6001 * (mm + 1)).floor() +
      d +
      hours / 24 +
      b -
      1524.5;
}

Map<String, num> dateFromJd(double jd) {
  final z = (jd + 0.5).floor();
  final f = jd + 0.5 - z;
  final alpha = ((z - 1867216.25) / 36524.25).floor();
  final a = z + 1 + alpha - (alpha / 4).floor();
  final b = a + 1524;
  final c = ((b - 122.1) / 365.25).floor();
  final d = (365.25 * c).floor();
  final e = ((b - d) / 30.6001).floor();
  final day = b - d - (30.6001 * e).floor() + f;
  final month = e < 14 ? e - 1 : e - 13;
  final year = month > 2 ? c - 4716 : c - 4715;
  final di = day.floor();
  return {'y': year, 'm': month, 'd': di, 'hours': (day - di) * 24};
}

double _sin(double deg) => math.sin(deg * math.pi / 180);

double deltaT(double year) {
  double t;
  if (year < 1700) { t = year - 1600; return 120 - 0.9808*t - 0.01532*t*t + math.pow(t,3)/7129; }
  if (year < 1800) { t = year - 1700; return 8.83 + 0.1603*t - 0.0059285*t*t + 0.00013336*math.pow(t,3) - math.pow(t,4)/1174000; }
  if (year < 1860) { t = year - 1800; return 13.72 - 0.332447*t + 0.0068612*t*t + 0.0041116*math.pow(t,3) - 0.00037436*math.pow(t,4) + 0.0000121272*math.pow(t,5) - 0.0000001699*math.pow(t,6) + 0.000000000875*math.pow(t,7); }
  if (year < 1900) { t = year - 1860; return 7.62 + 0.5737*t - 0.251754*t*t + 0.01680668*math.pow(t,3) - 0.0004473624*math.pow(t,4) + math.pow(t,5)/233174; }
  if (year < 1920) {
    t = year - 1900;
    return -2.79 +
        1.494119 * t -
        0.0598939 * t * t +
        0.0061966 * math.pow(t, 3) -
        0.000197 * math.pow(t, 4);
  }
  if (year < 1941) {
    t = year - 1920;
    return 21.20 + 0.84493 * t - 0.076100 * t * t + 0.0020936 * math.pow(t, 3);
  }
  if (year < 1961) {
    t = year - 1950;
    return 29.07 + 0.407 * t - t * t / 233 + math.pow(t, 3) / 2547;
  }
  if (year < 1986) {
    t = year - 1975;
    return 45.45 + 1.067 * t - t * t / 260 - math.pow(t, 3) / 718;
  }
  if (year < 2005) {
    t = year - 2000;
    return 63.86 +
        0.3345 * t -
        0.060374 * t * t +
        0.0017275 * math.pow(t, 3) +
        0.000651814 * math.pow(t, 4) +
        0.00002373599 * math.pow(t, 5);
  }
  if (year < 2050) {
    t = year - 2000;
    return 62.92 + 0.32217 * t + 0.005589 * t * t;
  }
  final u = (year - 1820) / 100;
  return -20 + 32 * u * u - (year < 2150 ? 0.5628 * (2150 - year) : 0);
}

double newMoonJde(int k) {
  final t = k / 1236.85;
  final jde = 2451550.09766 +
      29.530588861 * k +
      0.00015437 * t * t -
      0.000000150 * math.pow(t, 3) +
      0.00000000073 * math.pow(t, 4);
  final e = 1 - 0.002516 * t - 0.0000074 * t * t;
  final m = 2.5534 +
      29.10535670 * k -
      0.0000014 * t * t -
      0.00000011 * math.pow(t, 3);
  final mp = 201.5643 +
      385.81693528 * k +
      0.0107582 * t * t +
      0.00001238 * math.pow(t, 3) -
      0.000000058 * math.pow(t, 4);
  final f = 160.7108 +
      390.67050284 * k -
      0.0016118 * t * t -
      0.00000227 * math.pow(t, 3) +
      0.000000011 * math.pow(t, 4);
  final om = 124.7746 -
      1.56375588 * k +
      0.0020672 * t * t +
      0.00000215 * math.pow(t, 3);

  final corr = -0.40720 * _sin(mp) +
      0.17241 * e * _sin(m) +
      0.01608 * _sin(2 * mp) +
      0.01039 * _sin(2 * f) +
      0.00739 * e * _sin(mp - m) -
      0.00514 * e * _sin(mp + m) +
      0.00208 * e * e * _sin(2 * m) -
      0.00111 * _sin(mp - 2 * f) -
      0.00057 * _sin(mp + 2 * f) +
      0.00056 * e * _sin(2 * mp + m) -
      0.00042 * _sin(3 * mp) +
      0.00042 * e * _sin(m + 2 * f) +
      0.00038 * e * _sin(m - 2 * f) -
      0.00024 * e * _sin(2 * mp - m) -
      0.00017 * _sin(om) -
      0.00007 * _sin(mp + 2 * m) +
      0.00004 * _sin(2 * mp - 2 * f) +
      0.00004 * _sin(3 * m) +
      0.00003 * _sin(mp + m - 2 * f) +
      0.00003 * _sin(2 * mp + 2 * f) -
      0.00003 * _sin(mp + m + 2 * f) +
      0.00003 * _sin(mp - m + 2 * f) -
      0.00002 * _sin(mp - m - 2 * f) -
      0.00002 * _sin(3 * mp + m) +
      0.00002 * _sin(4 * mp);
  return jde + corr;
}

const List<(double, double, double)> _vsopL0 = [
  (175347046, 0, 0), (3341656, 4.6692568, 6283.0758500), (34894, 4.62610, 12566.15170),
  (3497, 2.7441, 5753.3849), (3418, 2.8289, 3.5231), (3136, 3.6277, 77713.7715),
  (2676, 4.4181, 7860.4194), (2343, 6.1352, 3930.2097), (1324, 0.7425, 11506.7698),
  (1273, 2.0371, 529.6910), (1199, 1.1096, 1577.3435), (990, 5.233, 5884.927),
  (902, 2.045, 26.298), (857, 3.508, 398.149), (780, 1.179, 5223.694),
  (753, 2.533, 5507.553), (505, 4.583, 18849.228), (492, 4.205, 775.523),
  (357, 2.920, 0.067), (317, 5.849, 11790.629), (284, 1.899, 796.298),
  (271, 0.315, 10977.079), (243, 0.345, 5486.778), (206, 4.806, 2544.314),
  (205, 1.869, 5573.143), (202, 2.458, 6069.777), (156, 0.833, 213.299),
  (132, 3.411, 2942.463), (126, 1.083, 20.775), (115, 0.645, 0.980),
  (103, 0.636, 4694.003), (102, 0.976, 15720.839), (102, 4.267, 7.114),
  (99, 6.21, 2146.17), (98, 0.68, 155.42), (86, 5.98, 161000.69),
  (85, 1.30, 6275.96), (85, 3.67, 71430.70), (80, 1.81, 17260.15),
  (79, 3.04, 12036.46),
];
const List<(double, double, double)> _vsopL1 = [
  (628331966747, 0, 0), (206059, 2.678235, 6283.075850), (4303, 2.6351, 12566.1517),
  (425, 1.590, 3.523), (119, 5.796, 26.298), (109, 2.966, 1577.344),
  (93, 2.59, 18849.23), (72, 1.14, 529.69), (68, 1.87, 398.15),
  (67, 4.41, 5507.55), (59, 2.89, 5223.69), (56, 2.17, 155.42),
  (45, 0.40, 796.30), (36, 0.47, 775.52),
];
const List<(double, double, double)> _vsopL2 = [
  (52919, 0, 0), (8720, 1.0721, 6283.0758), (309, 0.867, 12566.152),
  (27, 0.05, 3.52), (16, 5.19, 26.30), (16, 3.68, 155.42),
];
const List<(double, double, double)> _vsopL3 = [
  (289, 5.844, 6283.076), (35, 0, 0), (17, 5.49, 12566.15),
];
const List<(double, double, double)> _vsopL4 = [
  (114, 3.142, 0), (8, 4.13, 6283.08),
];
const List<(double, double, double)> _vsopL5 = [(1, 3.14, 0)];

double _vsopSum(List<(double, double, double)> terms, double tau) {
  var s = 0.0;
  for (final term in terms) {
    s += term.$1 * math.cos(term.$2 + term.$3 * tau);
  }
  return s;
}

double sunLongitude(double jde) {
  final tau = (jde - 2451545.0) / 365250.0;
  final t2 = tau * tau, t3 = t2 * tau, t4 = t3 * tau, t5 = t4 * tau;
  final lRad = (_vsopSum(_vsopL0, tau) +
          _vsopSum(_vsopL1, tau) * tau +
          _vsopSum(_vsopL2, tau) * t2 +
          _vsopSum(_vsopL3, tau) * t3 +
          _vsopSum(_vsopL4, tau) * t4 +
          _vsopSum(_vsopL5, tau) * t5) /
      1e8;
  final sunLon = (lRad * 180 / math.pi) + 180.0 - 0.09033 / 3600.0;
  final t = tau * 10.0;
  final om = 125.04452 - 1934.136261 * t + 0.0020708 * t * t;
  final lMean = 280.4665 + 36000.7698 * t;
  final lpMean = 218.3165 + 481267.8813 * t;
  final dPsi = (-17.20 * _sin(om) -
          1.32 * _sin(2 * lMean) -
          0.23 * _sin(2 * lpMean) +
          0.21 * _sin(2 * om)) /
      3600.0;
  final m = 357.52911 + 35999.05029 * t;
  final e = 0.016708634 - 0.000042037 * t;
  final r = 1.000001018 * (1 - e * e) / (1 + e * math.cos(m * math.pi / 180));
  final ab = -20.4898 / (3600.0 * r);
  return ((sunLon + dPsi + ab) % 360 + 360) % 360;
}

double toLocal(double jde) {
  final dt = dateFromJd(jde);
  final dtSec = deltaT(dt['y']! + (dt['m']! - 0.5) / 12);
  return jde - dtSec / 86400 + tzOffset;
}

double newMoonLocal(int k) => toLocal(newMoonJde(k));

double solarTermLocal(double guess, double lon) {
  var jde = guess;
  for (var i = 0; i < 12; i++) {
    final diff = ((lon - sunLongitude(jde) + 180) % 360 + 360) % 360 - 180;
    jde += diff / 0.98564736;
    if (diff.abs() < 1e-6) break;
  }
  return toLocal(jde);
}

double midnight(double jd) => (jd - 0.5).floor() + 0.5;

double winterSolstice(int year) {
  final guess = jdFromYmd(year, 12, 21, 12);
  return midnight(solarTermLocal(guess, 270));
}

int newMoonNear(double jd) => ((jd - 2451550.09766) / 29.530588861).floor();

List<List<double>> suiMonths(int year) {
  final wsPrev = winterSolstice(year - 1);
  final wsNext = winterSolstice(year);
  final k = newMoonNear(wsPrev);
  final starts = <double>[];
  var i = k - 2;
  while (true) {
    final nm = midnight(newMoonLocal(i));
    if (nm > wsNext + 40) break;
    if (nm > wsPrev - 40) starts.add(nm);
    i += 1;
  }
  var idx = -1;
  for (var j = 0; j < starts.length - 1; j++) {
    if (starts[j] <= wsPrev && wsPrev < starts[j + 1]) {
      idx = j;
      break;
    }
  }
  final months = <List<double>>[];
  if (idx >= 0) {
    for (var j = idx; j < starts.length - 1 && starts[j + 1] <= wsNext; j++) {
      months.add([starts[j], starts[j + 1]]);
    }
  }
  return months;
}

List<double> zhongqiDates(int year) {
  final start = winterSolstice(year - 1);
  final end = winterSolstice(year);
  final out = <double>[];
  var jd = start;
  var lon = 270.0;
  while (jd < end) {
    final z = midnight(solarTermLocal(jd + 15, lon % 360));
    out.add(z);
    lon += 30;
    jd = z;
  }
  return out;
}

class LunarMonth {
  LunarMonth(this.start, this.end, this.month, this.leap, this.year);
  final double start;
  final double end;
  final int month;
  final bool leap;
  final int year;
}

List<LunarMonth> labeledMonths(int year) {
  final months = suiMonths(year);
  if (months.isEmpty) return [];
  final zq = zhongqiDates(year);
  final hasQi =
      months.map((m) => zq.any((z) => m[0] <= z && z < m[1])).toList();
  int? leapIdx;
  if (months.length == 13) {
    for (var i = 1; i < months.length; i++) {
      if (!hasQi[i]) {
        leapIdx = i;
        break;
      }
    }
  }
  final out = <LunarMonth>[];
  var n = 11;
  var lunarYear = year - 1;
  for (var i = 0; i < months.length; i++) {
    if (i > 0 && i != leapIdx) {
      n += 1;
      if (n == 13) {
        n = 1;
        lunarYear = year;
      }
    }
    out.add(LunarMonth(months[i][0], months[i][1], n, i == leapIdx, lunarYear));
  }
  return out;
}

class LunarDate {
  LunarDate(this.year, this.month, this.day, this.isLeap);
  final int year;
  final int month;
  final int day;
  final bool isLeap;

  @override
  String toString() => '$year年${isLeap ? '閏' : ''}$month月$day日';
}

bool isValidSolarDate(int y, int m, int d, {int minYear = 1600, int maxYear = 2600}) {
  if (y < minYear || y > maxYear || m < 1 || m > 12 || d < 1 || d > 31) {
    return false;
  }
  final dt = DateTime.utc(y, m, d);
  return dt.year == y && dt.month == m && dt.day == d;
}

LunarDate toLunar(int y, int m, int d) {
  if (!isValidSolarDate(y, m, d, minYear: 1599, maxYear: 2601)) {
    throw ArgumentError('無效日期或超出範圍：$y-$m-$d');
  }
  final jd = jdFromYmd(y, m, d, 12) - 0.5;
  for (final year in [y, y + 1, y - 1]) {
    for (final mo in labeledMonths(year)) {
      if (mo.start <= jd && jd < mo.end) {
        return LunarDate(
            mo.year, mo.month, (jd - mo.start).round() + 1, mo.leap);
      }
    }
  }
  throw StateError('無法轉換日期 $y-$m-$d');
}

/// 某天所在的農曆年（流年以農曆年為準：元旦到春節前仍算前一年）
int lunarYearOf(DateTime d) => toLunar(d.year, d.month, d.day).year;

// ------------------------------------------------------------------ 安星
int sexagenary(int g, int z) {
  for (var i = 0; i < 60; i++) {
    if (i % 10 == g && i % 12 == z) return i;
  }
  throw StateError('干支不匹配');
}

String nayinOf(int g, int z) => nayin[sexagenary(g, z) ~/ 2];

int hourZhi(int hour) {
  if (hour < 0 || hour > 23) throw ArgumentError('小時須在 0–23：$hour');
  if (hour == 23 || hour == 0) return zi;
  return ((hour + 1) ~/ 2) % 12;
}

int ziweiPosition(int bureau, int day) {
  final q = (day + bureau - 1) ~/ bureau;
  final r = q * bureau - day;
  return r % 2 == 0 ? (yin + (q - 1) + r) % 12 : (yin + (q - 1) - r) % 12;
}

Map<String, int> starPositions(int ziweiIdx) {
  final tf = (2 * yin - ziweiIdx) % 12;
  return {
    '紫微': ziweiIdx,
    '天機': (ziweiIdx - 1) % 12,
    '太陽': (ziweiIdx - 3) % 12,
    '武曲': (ziweiIdx - 4) % 12,
    '天同': (ziweiIdx - 5) % 12,
    '廉貞': (ziweiIdx - 8) % 12,
    '天府': tf,
    '太陰': (tf + 1) % 12,
    '貪狼': (tf + 2) % 12,
    '巨門': (tf + 3) % 12,
    '天相': (tf + 4) % 12,
    '天梁': (tf + 5) % 12,
    '七殺': (tf + 6) % 12,
    '破軍': (tf + 10) % 12,
  };
}

class Palace {
  Palace(this.index, this.zhi, this.gan, this.name);
  final int index;
  final String zhi;
  final String gan;
  String name;
  List<String> stars = [];
  Map<String, String> sihuaMarks = {};
  List<int>? decade;
  Map<String, String> brightness = {};

  bool get isEmptyOfMain => !stars.any(mainStars.contains);
}

/// 門派設定。預設值即大耕講義算法，舊命盤與基準盤完全不變。
/// 晚子時預設＝大耕講義（入門班 p013 晚子視為隔日）；
/// 閏月預設「月中」（0.23.0 起，與 iztro 等多數排盤程式相同；教材未規定）。
class School {
  const School({
    this.geng = defaultGeng,
    this.wu = defaultWu,
    this.ren = defaultRen,
    this.gui = defaultGui,
    this.lateZi = '隔日',
    this.leap = '月中',
    this.huoLing = '全書順行',
    this.kuiyue = '通行午寅',
    this.tianma = '年馬',
    this.xiaoxian = '男順女逆',
    this.shenshaRule = '通行順數',
    this.yearSwitch = '正月初一',
    this.flowStarLevel = '精簡祿羊陀',
    this.brightnessSchool = '全書',
    this.chartMode = '天盤',
    this.childhood = '全書童限',
    this.multipleBirthPalace = '命宮',
    this.customSihua = '',
  });
  final String geng; // 庚干四化，見 gengVariants
  /// 自訂十干四化（見 [normalizeCustomSihua]）；有自訂的干優先於庚／戊／壬／癸派別選項
  final String customSihua;
  final String wu; // 戊干四化，見 wuVariants
  final String ren; // 壬干四化，見 renVariants
  final String gui; // 癸干四化，見 guiVariants
  final String lateZi; // 晚子時 23:00–24:00：隔日／當日
  final String leap; // 閏月：本月／下月／月中
  final String huoLing; // 火鈴起法：全書順行／火順鈴逆／陰男陽女逆
  final String kuiyue; // 魁鉞起法：通行午寅／文墨寅午（辛年差異）
  final String tianma; // 天馬起法：年馬／月馬
  final String xiaoxian; // 小限順逆：男順女逆／皆順
  final String shenshaRule; // 雜曜順逆（天才天壽、三台八座）：通行順數／陰陽順逆
  final String yearSwitch; // 換年分界：正月初一／立春
  final String flowStarLevel; // 流月／流日／流時流曜：精簡祿羊陀／完整十流曜
  final String brightnessSchool; // 星曜亮度流派：全書／中州
  final String childhood;
  final String multipleBirthPalace;
  static const childhoodOptions = {
    '全書童限': '起運前依《全書》安童限訣',
    '小限': '起運前看小限，沿用小限順逆，不另起大限四化與流曜',
  };
  static final multipleBirthPalaceOptions = {for (final n in palaceNames) n: '以原盤$n立命（第三胎起手動指定）'};
  final String chartMode; // 中州天地人三盤立極：天盤／地盤／人盤

  static const lateZiOptions = {
    '隔日': '晚子時（23:00 後）日期算隔天（大耕講義）',
    '當日': '晚子時仍用當天日期，時辰同為子時',
  };
  static const leapOptions = {
    '本月': '閏月視同本月（例：閏四月＝四月）',
    '下月': '閏月整個月視為下個月',
    '月中': '閏月 1–15 日算本月，16 日起算下個月',
  };
  static const huoLingOptions = {
    '全書順行': '火星、鈴星皆自起點宮順數至生時（大耕／全書通行）',
    '火順鈴逆': '火星順數至生時，鈴星逆數至生時',
    '陰男陽女逆': '陽男陰女火鈴順數，陰男陽女火鈴皆逆數（部分古法）',
  };
  static const kuiyueOptions = {
    '通行午寅': '辛年天魁在午、天鉞在寅（大耕／iztro／全書通行；預設）',
    '文墨寅午': '辛年天魁在寅、天鉞在午（文墨天機／簡少年講義）',
  };
  static const tianmaOptions = {
    '年馬': '依生年地支三合起天馬（通行）',
    '月馬': '依生月地支三合起天馬（寅月申、卯月巳…）',
  };
  static const xiaoxianOptions = {
    '男順女逆': '男命順行、女命逆行（通行）',
    '皆順': '男女小限皆順行',
  };
  static const shenshaRuleOptions = {
    '通行順數': '天才天壽順數年支；三台順數、八座逆數生日（全書／中州）',
    '陰陽順逆': '天才天壽及三台八座皆依陽男陰女順、陰男陽女逆',
  };
  static const yearSwitchOptions = {
    '正月初一': '年干支與安星以農曆正月初一為界（傳統紫微通行）',
    '立春': '依太陽到達黃經 315° 立春時刻換年干支（部分派別／與八字同步）',
  };
  static const flowStarLevelOptions = {
    '精簡祿羊陀': '流月／流日／流時只排祿存、擎羊、陀羅（大耕入門班／預設）',
    '完整十流曜': '流月／流日／流時排齊祿羊陀魁鉞昌曲馬鸞喜十流曜',
  };
  static const brightnessSchoolOptions = {
    '全書': '依《紫微斗數全書》傳統廟旺利陷表（含 14 主星＋核心輔煞＋重要雜曜共 60 星，預設）',
    '中州': '依中州派五檔制（廟旺平閒陷）調整後亮度表（含 14 主星＋六吉六煞＋祿馬）',
  };
  static const chartModeOptions = {
    '天盤': '以本命命宮立極排十二宮（標準本命盤）',
    '地盤': '中州地盤（後天盤）：以身宮作命宮立極重排十二宮職稱',
    '人盤': '中州人盤（精神盤）：以原命福德宮作命宮立極重排十二宮職稱',
  };

  School copyWith({
    String? geng,
    String? wu,
    String? ren,
    String? gui,
    String? lateZi,
    String? leap,
    String? huoLing,
    String? kuiyue,
    String? tianma,
    String? xiaoxian,
    String? shenshaRule,
    String? yearSwitch,
    String? flowStarLevel,
    String? brightnessSchool,
    String? chartMode,
    String? childhood,
    String? multipleBirthPalace,
    String? customSihua,
  }) =>
      School(
        geng: geng ?? this.geng,
        wu: wu ?? this.wu,
        ren: ren ?? this.ren,
        gui: gui ?? this.gui,
        lateZi: lateZi ?? this.lateZi,
        leap: leap ?? this.leap,
        huoLing: huoLing ?? this.huoLing,
        kuiyue: kuiyue ?? this.kuiyue,
        tianma: tianma ?? this.tianma,
        xiaoxian: xiaoxian ?? this.xiaoxian,
        shenshaRule: shenshaRule ?? this.shenshaRule,
        yearSwitch: yearSwitch ?? this.yearSwitch,
        flowStarLevel: flowStarLevel ?? this.flowStarLevel,
        brightnessSchool: brightnessSchool ?? this.brightnessSchool,
        chartMode: chartMode ?? this.chartMode,
        childhood: childhood ?? this.childhood,
        multipleBirthPalace: multipleBirthPalace ?? this.multipleBirthPalace,
        customSihua: customSihua ?? this.customSihua,
      );

  Map<String, String> toJson() => {
        'geng': geng,
        'wu': wu,
        'ren': ren,
        'gui': gui,
        'lateZi': lateZi,
        'leap': leap,
        'huoLing': huoLing,
        'kuiyue': kuiyue,
        'tianma': tianma,
        'xiaoxian': xiaoxian,
        'shenshaRule': shenshaRule,
        'yearSwitch': yearSwitch,
        'flowStarLevel': flowStarLevel,
        'brightnessSchool': brightnessSchool,
        'chartMode': chartMode,
        'childhood': childhood,
        'multipleBirthPalace': multipleBirthPalace,
        'customSihua': customSihua,
      };

  /// 讀設定檔；不認得的值退回預設
  factory School.fromJson(Map<String, dynamic> j) {
    String pick(String key, Iterable<String> ok, String dflt) {
      final v = j[key];
      return v is String && ok.contains(v) ? v : dflt;
    }

    return School(
      geng: pick('geng', gengVariants.keys, defaultGeng),
      wu: pick('wu', wuVariants.keys, defaultWu),
      ren: pick('ren', renVariants.keys, defaultRen),
      gui: pick('gui', guiVariants.keys, defaultGui),
      lateZi: pick('lateZi', lateZiOptions.keys, '隔日'),
      leap: pick('leap', leapOptions.keys, '月中'),
      huoLing: pick('huoLing', huoLingOptions.keys, '全書順行'),
      kuiyue: pick('kuiyue', kuiyueOptions.keys, '通行午寅'),
      tianma: pick('tianma', tianmaOptions.keys, '年馬'),
      xiaoxian: pick('xiaoxian', xiaoxianOptions.keys, '男順女逆'),
      shenshaRule: pick('shenshaRule', shenshaRuleOptions.keys, '通行順數'),
      yearSwitch: pick('yearSwitch', yearSwitchOptions.keys, '正月初一'),
      flowStarLevel: pick('flowStarLevel', flowStarLevelOptions.keys, '精簡祿羊陀'),
      brightnessSchool: pick('brightnessSchool', brightnessSchoolOptions.keys, '全書'),
      chartMode: pick('chartMode', chartModeOptions.keys, '天盤'),
      childhood: pick('childhood', childhoodOptions.keys, '全書童限'),
      multipleBirthPalace: pick('multipleBirthPalace', palaceNames, '命宮'),
      customSihua: normalizeCustomSihua(j['customSihua'] is String ? j['customSihua'] as String : ''),
    );
  }

  bool get isDefault =>
      geng == defaultGeng &&
      wu == defaultWu &&
      ren == defaultRen &&
      gui == defaultGui &&
      lateZi == '隔日' &&
      leap == '月中' &&
      huoLing == '全書順行' &&
      kuiyue == '通行午寅' &&
      tianma == '年馬' &&
      xiaoxian == '男順女逆' &&
      shenshaRule == '通行順數' &&
      yearSwitch == '正月初一' &&
      flowStarLevel == '精簡祿羊陀' &&
      brightnessSchool == '全書' &&
      chartMode == '天盤' && childhood == '全書童限' && multipleBirthPalace == '命宮' && customSihua.isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is School &&
          geng == other.geng &&
          wu == other.wu &&
          ren == other.ren &&
          gui == other.gui &&
          lateZi == other.lateZi &&
          leap == other.leap &&
          huoLing == other.huoLing &&
          kuiyue == other.kuiyue &&
          tianma == other.tianma &&
          xiaoxian == other.xiaoxian &&
          shenshaRule == other.shenshaRule &&
          yearSwitch == other.yearSwitch &&
          flowStarLevel == other.flowStarLevel &&
          brightnessSchool == other.brightnessSchool &&
          chartMode == other.chartMode && childhood == other.childhood && multipleBirthPalace == other.multipleBirthPalace &&
          customSihua == other.customSihua;

  @override
  int get hashCode => Object.hash(
        geng,
        wu,
        ren,
        gui,
        lateZi,
        leap,
        huoLing,
        kuiyue,
        tianma,
        xiaoxian,
        shenshaRule,
        yearSwitch,
        flowStarLevel,
        brightnessSchool,
        chartMode,
        childhood,
        multipleBirthPalace,
        customSihua,
      );
}

/// 依閏月設定取「排盤用的月份」
int effectiveMonth(int month, bool isLeap, int day, String rule) {
  if (!isLeap) return month;
  final next = month % 12 + 1;
  return switch (rule) {
    '下月' => next,
    '月中' => day >= 16 ? next : month,
    _ => month
  };
}

class Chart {
  Chart({
    required this.birthY,
    required this.birthM,
    required this.birthD,
    required this.hour,
    required this.minute,
    required this.gender,
    required this.lunar,
    required this.yearGan,
    required this.yearZhi,
    required this.hourZhiIndex,
    required this.mingIndex,
    required this.shenIndex,
    required this.bureau,
    required this.ziweiIndex,
    required this.palaces,
    required this.dayunDirection,
    this.geng = defaultGeng,
    this.school = const School(),
    this.twinOrder = 1,
    int? month,
    int? origMingIndex,
  })  : month = month ?? lunar.month,
        origMingIndex = origMingIndex ?? mingIndex;

  final School school;
  final int month; // 排盤用月份（閏月依門派設定換算後）
  final int origMingIndex; // 天盤／立極前的本命命宮索引
  final int twinOrder; // 1 = 長胎（或正常盤），2 = 同性別次胎（弟妹以遷移立極）
  bool get isTwinSecond => twinOrder == 2;

  final int birthY, birthM, birthD, hour, minute;
  final String gender;
  final LunarDate lunar;
  final int yearGan, yearZhi, hourZhiIndex;
  final int mingIndex, shenIndex;
  final String bureau;
  final int ziweiIndex;
  final List<Palace> palaces;
  final int dayunDirection;
  final String geng; // 庚干四化門派

  int get bureauNumber => bureauNum[bureau]!;
  String get yearGz => '${ganChars[yearGan]}${zhiChars[yearZhi]}';
  String get birthTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Palace get ming => palaces[mingIndex];
  Palace get shen => palaces[shenIndex];
  List<String> sihuaQuadFor(int gan) => sihuaQuad(gan, geng, school);
  Map<String, String> get sihuaMap => sihuaOf(yearGan, geng, school);
}

Chart chartFromSolar(int y, int m, int d, int hour, int minute, String gender,
    {String? geng, School school = const School(), int twinOrder = 1}) {
  final input = DateTime.utc(y, m, d, hour, minute);
  if (y < 1600 || y > 2600 || input.year != y || input.month != m || input.day != d || hour < 0 || hour > 23 || minute < 0 || minute > 59) {
    throw ArgumentError('生日需為 1600–2600 年內有效日期與時間');
  }
  final gengV = geng ?? school.geng;
  var dy = y, dm = m, dd = d;
  if (hour == 23 && school.lateZi == '隔日') {
    final next = DateTime.utc(dy, dm, dd).add(const Duration(days: 1));
    dy = next.year;
    dm = next.month;
    dd = next.day;
  }
  return chartFromLunar(y, m, d, hour, minute, gender, toLunar(dy, dm, dd),
      geng: gengV, school: school, twinOrder: twinOrder);
}

/// 某西曆年份立春（太陽黃經 315°）當地 JD（UTC+8），快取避免重複計算
final Map<int, double> _lichunJdCache = {};
double lichunJd(int year) => _lichunJdCache.putIfAbsent(
    year,
    () => solarTermLocal(
        jdFromYmd(year - 1, 3, 20, 12) + 21 * 365.2422 / 24, 315.0));

/// 依換年規則計算排盤年（正月初一＝農曆年；立春＝太陽過黃經 315° 後才換年）
int effectiveStemBranchYear(
    int y, int m, int d, int hour, int minute, int lunarYear, String yearSwitch) {
  if (yearSwitch != '立春') return lunarYear;
  final birthJd = jdFromYmd(y, m, d, hour + minute / 60.0);
  return birthJd < lichunJd(y) ? y - 1 : y;
}

/// 已知農曆日期時直接排盤（反查尋盤器逐日掃描用，避免重複換算農曆）。
/// [lunar] 必須是「排盤日」的農曆：晚子時依門派已換成隔日者，傳隔日的農曆。
Chart chartFromLunar(int y, int m, int d, int hour, int minute, String gender,
    LunarDate lunar,
    {String? geng, School school = const School(), int twinOrder = 1}) {
  final gengV = geng ?? school.geng;
  final hz = hourZhi(hour);
  final effYear = effectiveStemBranchYear(
      y, m, d, hour, minute, lunar.year, school.yearSwitch);
  final yearGan = ((effYear - 4) % 10 + 10) % 10;
  final yearZhi = ((effYear - 4) % 12 + 12) % 12;
  final month =
      effectiveMonth(lunar.month, lunar.isLeap, lunar.day, school.leap);

  final origMing = (yin + (month - 1) - hz) % 12;
  final shen = (yin + (month - 1) + hz) % 12;

  final yinGan = wuhu[yearGan]!;
  final gans =
      List<int>.generate(12, (i) => (yinGan + (i - yin) % 12) % 10); // 子丑接在亥之後

  final origWuxing = nayinOf(gans[origMing], origMing);
  final origBureau =
      {'水': '水二局', '木': '木三局', '金': '金四局', '土': '土五局', '火': '火六局'}[origWuxing]!;
  final origBn = bureauNum[origBureau]!;
  final zw = ziweiPosition(origBn, lunar.day);
  final pos = starPositions(zw);

  // 雙胞胎（同性別次胎/弟妹）：以遷移宮立極當命宮；中州地盤（身宮立極）／人盤（福德宮立極）再旋轉宮職
  if (twinOrder < 1 || twinOrder > 12) throw ArgumentError('胎次需為 1–12');
  final offset = twinOrder == 2 ? 6 : twinOrder >= 3 ? -palaceNames.indexOf(school.multipleBirthPalace) : 0;
  final baseMing = (origMing + offset) % 12;
  final ming = switch (school.chartMode) {
    '地盤' => shen,
    '人盤' => (baseMing + 2) % 12,
    _ => baseMing,
  };
  final wuxing = nayinOf(gans[ming], ming);
  final bureau =
      {'水': '水二局', '木': '木三局', '金': '金四局', '土': '土五局', '火': '火六局'}[wuxing]!;
  final bn = bureauNum[bureau]!;

  final effectiveSchool = school.copyWith(geng: gengV);
  final ky = kuiyueOf(yearGan, effectiveSchool.kuiyue);
  pos['左輔'] = (chen + (month - 1)) % 12;
  pos['右弼'] = (xu - (month - 1)) % 12;
  pos['文昌'] = (xu - hz) % 12;
  pos['文曲'] = (chen + hz) % 12;
  pos['天魁'] = ky[0];
  pos['天鉞'] = ky[1];
  pos['祿存'] = lucun[yearGan]!;
  pos['擎羊'] = (lucun[yearGan]! + 1) % 12;
  pos['陀羅'] = (lucun[yearGan]! - 1) % 12;
  final yang = const [0, 2, 4, 6, 8].contains(yearGan);
  final male = gender == '男';
  final dir = (yang == male) ? 1 : -1;
  final huoDir = effectiveSchool.huoLing == '陰男陽女逆' ? dir : 1;
  final lingDir = switch (effectiveSchool.huoLing) {
    '火順鈴逆' => -1,
    '陰男陽女逆' => dir,
    _ => 1,
  };
  pos['火星'] = (huoxing[yearZhi]! + huoDir * hz) % 12;
  pos['鈴星'] = (lingxing[yearZhi]! + lingDir * hz) % 12;
  pos['天馬'] = effectiveSchool.tianma == '月馬'
      ? tianma[(yin + month - 1) % 12]!
      : tianma[yearZhi]!;
  pos['紅鸞'] = (mao - yearZhi) % 12; // 卯宮起子年，逆數至生年支
  pos['天喜'] = (pos['紅鸞']! + 6) % 12;
  pos['地空'] = (hai - hz) % 12; // 亥宮起子時，逆數為地空、順數為地劫
  pos['地劫'] = (hai + hz) % 12;
  pos['天刑'] = (you + (month - 1)) % 12;
  pos['天姚'] = (chou + (month - 1)) % 12;
  pos['咸池'] = xianchi[yearZhi]!;

  final quad = sihuaQuad(yearGan, gengV, effectiveSchool);
  final marks = {'祿': quad[0], '權': quad[1], '科': quad[2], '忌': quad[3]};

  final palaces = List<Palace>.generate(12, (i) {
    final p =
        Palace(i, zhiChars[i], ganChars[gans[i]], palaceNames[(ming - i) % 12]);
    p.stars = [
      for (final s in pos.keys)
        if (pos[s] == i) s
    ];
    p.sihuaMarks = {
      for (final mk in marks.keys)
        if (pos[marks[mk]] == i) marks[mk]!: mk,
    };
    final bTable = brightnessTableFor(effectiveSchool.brightnessSchool);
    for (final s in p.stars) {
      final t = bTable[s];
      if (t != null && t[i] != '-') p.brightness[s] = t[i];
    }
    return p;
  });

  for (var k = 0; k < 12; k++) {
    final idx = (ming + dir * k) % 12;
    final start = bn + 10 * k;
    palaces[idx].decade = [start, start + 9];
  }

  return Chart(
    birthY: y,
    birthM: m,
    birthD: d,
    hour: hour,
    minute: minute,
    gender: gender,
    lunar: lunar,
    yearGan: yearGan,
    yearZhi: yearZhi,
    hourZhiIndex: hz,
    mingIndex: ming,
    shenIndex: shen,
    bureau: bureau,
    ziweiIndex: zw,
    palaces: palaces,
    dayunDirection: dir,
    geng: gengV,
    school: effectiveSchool,
    twinOrder: twinOrder,
    month: month,
    origMingIndex: baseMing,
  );
}

// ------------------------------------------------------------------ 運限
class Period {
  Period(
      {required this.kind,
      required this.label,
      required this.gan,
      required this.zhi,
      required this.mingIndex,
      required this.names,
      required this.sihuaMap,
      this.stars = const {}});
  final String kind;
  final String label;
  final int gan;
  final int zhi;
  final int mingIndex;
  final Map<int, String> names;
  final Map<String, String> sihuaMap;
  final Map<String, int> stars; // 流曜 -> 宮位（大祿、年羊…）

  String get gz => '${ganChars[gan]}${zhiChars[zhi]}';
  String nameAt(int i) => names[i]!;
}

Map<int, String> rotate(int ming) =>
    {for (var i = 0; i < 12; i++) i: palaceNames[(ming - i) % 12]};

Map<String, String> sihuaOf(int gan,
    [String geng = defaultGeng, School? school]) {
  final q = sihuaQuad(gan, geng, school);
  return {'祿': q[0], '權': q[1], '科': q[2], '忌': q[3]};
}

/// 童限（《紫微斗數全書》卷二「安童限訣」）：一命二財三疾厄，四妻五福六官祿。
/// 起大限前（虛歲小於五行局數）依虛歲取本命宮位，當作這一年的「大限」層。
const List<String> tongxianPalaces = ['命宮', '財帛', '疾厄', '夫妻', '福德', '官祿'];

/// 起運前的童限盤；虛歲已入大限或小於 1 時回傳 null
Period? tongxianOf(Chart chart, int age) {
  final start = chart.palaces
      .where((p) => p.decade != null)
      .map((p) => p.decade![0])
      .reduce((a, b) => a < b ? a : b);
  if (age < 1 || age >= start) return null;
  if (chart.school.childhood == '小限') {
    final p = xiaoxian(chart, age);
    return Period(kind: '童限', label: '起運前小限 虛歲$age', gan: p.gan, zhi: p.zhi, mingIndex: p.mingIndex, names: p.names, sihuaMap: {}, stars: {});
  }
  final p = chart.palaces.firstWhere((x) => x.name == tongxianPalaces[age - 1]);
  final g = ganChars.indexOf(p.gan);
  return Period(
    kind: '童限',
    label: '童限 虛歲$age',
    gan: g,
    zhi: p.index,
    mingIndex: p.index,
    names: rotate(p.index),
    sihuaMap: sihuaOf(g, chart.geng, chart.school),
    stars: flowStars(g, p.index, '大', chart.school.kuiyue),
  );
}

/// 依虛歲取大限盤；起運前回傳童限盤
Period decadeOf(Chart chart, int age) {
  final tx = tongxianOf(chart, age);
  if (tx != null) return tx;
  for (final p in chart.palaces) {
    final dec = p.decade;
    if (dec != null && age >= dec[0] && age <= dec[1]) {
      final g = ganChars.indexOf(p.gan);
      return Period(
        kind: '大限',
        label: '${dec[0]}-${dec[1]}歲',
        gan: g,
        zhi: p.index,
        mingIndex: p.index,
        names: rotate(p.index),
        sihuaMap: sihuaOf(g, chart.geng, chart.school),
        stars: flowStars(g, p.index, '大', chart.school.kuiyue),
      );
    }
  }
  throw StateError('虛歲 $age 不在大限範圍');
}

Period yearPeriod(int year, {String geng = defaultGeng, School? school}) {
  final g = (year - 4) % 10;
  final z = (year - 4) % 12;
  return Period(
    kind: '流年',
    label: '$year ${ganChars[g]}${zhiChars[z]}年',
    gan: g,
    zhi: z,
    mingIndex: z,
    names: rotate(z),
    sihuaMap: sihuaOf(g, geng, school),
    stars: flowStars(g, z, '年', school?.kuiyue ?? '通行午寅'),
  );
}

Period xiaoxian(Chart chart, int age) {
  final start = xiaoxianStart[chart.yearZhi]!;
  var step = age - 1;
  if (chart.school.xiaoxian == '男順女逆' && chart.gender != '男') step = -step;
  final idx = (start + step) % 12;
  return Period(
    kind: '小限',
    label: '虛歲 $age',
    gan: chart.yearGan,
    zhi: idx,
    mingIndex: idx,
    names: rotate(idx),
    sihuaMap: {},
  );
}

/// 宮格列出的歲數上限（每宮 6 個：1–72 虛歲）
const int palaceAgeLimit = 72;

/// 每宮的流年虛歲：虛歲 a 的流年地支為生年支＋(a−1)，落在同地支的宮
List<List<int>> annualAgesByPalace(Chart chart, {int maxAge = palaceAgeLimit}) {
  final out = List.generate(12, (_) => <int>[]);
  for (var a = 1; a <= maxAge; a++) {
    out[(chart.yearZhi + a - 1) % 12].add(a);
  }
  return out;
}

/// 每宮的小限虛歲（依門派設定的小限順逆）
List<List<int>> xiaoxianAgesByPalace(Chart chart, {int maxAge = palaceAgeLimit}) {
  final out = List.generate(12, (_) => <int>[]);
  for (var a = 1; a <= maxAge; a++) {
    out[xiaoxian(chart, a).mingIndex].add(a);
  }
  return out;
}

int doujun(Chart chart, int year) {
  // 講義法（本命寅宮宮名 → 流年盤同名宮）與古法（流年命宮逆數至生月、再順數至生時）代數上相同：
  // 本命寅宮的宮名序 = 生月−1−生時，故不另設門派選項。
  final yinName = chart.palaces[yin].name;
  final target = palaceNames.indexOf(yinName);
  return (yearPeriod(year).mingIndex - target) % 12;
}

Map<int, int> monthsOf(Chart chart, int year) {
  final dj = doujun(chart, year);
  return {for (var m = 1; m <= 12; m++) m: (dj + m - 1) % 12};
}

// ------------------------------------------------------------------ 流月／流日／流時
// 大耕入門班 p021–022：流年斗君起正月順行；流日自該流月宮位起初一、流時自該流日宮位起子時，皆順行。
// 四化查農民曆天干（月干五虎遁、日干支、時干五鼠遁），並落祿羊陀。

/// 流月、流日、流時只落祿存、擎羊、陀羅
Map<String, int> luYangTuo(int gan, String prefix) {
  final lu = lucun[gan]!;
  return {'$prefix祿': lu, '$prefix羊': (lu + 1) % 12, '$prefix陀': (lu - 1) % 12};
}

/// 農曆某年某月（含閏月）；十二月在下一個歲實表裡，所以兩年都找
LunarMonth? lunarMonthOf(int lunarYear, int month, {bool leap = false}) {
  for (final y in [lunarYear, lunarYear + 1]) {
    for (final mo in labeledMonths(y)) {
      if (mo.year == lunarYear && mo.month == month && mo.leap == leap) {
        return mo;
      }
    }
  }
  return null;
}

/// 該農曆年的閏月月份（沒有回傳 null）
int? leapMonthOf(int lunarYear) {
  for (final y in [lunarYear, lunarYear + 1]) {
    for (final mo in labeledMonths(y)) {
      if (mo.year == lunarYear && mo.leap) return mo.month;
    }
  }
  return null;
}

/// 農曆月的天數（29 或 30）
int daysInLunarMonth(int lunarYear, int month, {bool leap = false}) {
  final mo = lunarMonthOf(lunarYear, month, leap: leap);
  return mo == null ? 30 : (mo.end - mo.start).round();
}

/// 農曆生日轉國曆；不存在的閏月與初三十會明確拒絕，不自動滾到下個月。
DateTime solarFromLunar(int year, int month, int day, {bool leap = false}) {
  final mo = lunarMonthOf(year, month, leap: leap);
  if (mo == null || day < 1 || day > (mo.end - mo.start).round()) {
    throw ArgumentError('不存在的農曆日期');
  }
  final s = dateFromJd(mo.start + day - 1 + 0.5);
  return DateTime(s['y']!.toInt(), s['m']!.toInt(), s['d']!.toInt());
}

/// 日干支（0＝甲子）：JDN + 49 對 60 取餘
int dayGanzhiIndex(double civilMidnightJd) =>
    ((civilMidnightJd + 0.5).round() + 49) % 60;

Map<String, int> _flowStarsFor(School school, int g, int z, String prefix) =>
    school.flowStarLevel == '完整十流曜'
        ? flowStars(g, z, prefix, school.kuiyue)
        : luYangTuo(g, prefix);

Period monthPeriod(Chart chart, int year, int month, {bool leap = false}) {
  final m = leap ? effectiveMonth(month, true, 1, chart.school.leap) : month;
  final idx = (doujun(chart, year) + m - 1) % 12;
  final g = (wuhu[(year - 4) % 10]! + m - 1) % 10;
  final z = (yin + m - 1) % 12;
  return Period(
    kind: '流月',
    label: '${leap ? '閏' : ''}$month月 ${ganChars[g]}${zhiChars[z]}',
    gan: g,
    zhi: z,
    mingIndex: idx,
    names: rotate(idx),
    sihuaMap: sihuaOf(g, chart.geng, chart.school),
    stars: _flowStarsFor(chart.school, g, z, '月'),
  );
}

/// 流日：回傳 (流日盤, 國曆 y-m-d)
(Period, String) dayPeriod(Chart chart, int year, int month, int day,
    {bool leap = false}) {
  final mp = monthPeriod(chart, year, month, leap: leap);
  final idx = (mp.mingIndex + day - 1) % 12;
  final mo = lunarMonthOf(year, month, leap: leap);
  if (mo == null) throw StateError('找不到農曆 $year 年 ${leap ? '閏' : ''}$month 月');
  final jd = mo.start + day - 1;
  final gz = dayGanzhiIndex(jd);
  final g = gz % 10, z = gz % 12;
  final s = dateFromJd(jd + 0.5);
  String two(num v) => v.toInt().toString().padLeft(2, '0');
  return (
    Period(
      kind: '流日',
      label: '${leap ? '閏' : ''}$month月$day日 ${ganChars[g]}${zhiChars[z]}',
      gan: g,
      zhi: z,
      mingIndex: idx,
      names: rotate(idx),
      sihuaMap: sihuaOf(g, chart.geng, chart.school),
      stars: _flowStarsFor(chart.school, g, z, '日'),
    ),
    '${s['y']!.toInt()}-${two(s['m']!)}-${two(s['d']!)}'
  );
}

/// 流時：自流日宮位起子時順行；時干五鼠遁（甲己日起甲子時）
Period hourPeriod(Chart chart, Period dayP, int hz) {
  final idx = (dayP.mingIndex + hz) % 12;
  final g = (dayP.gan * 2 + hz) % 10;
  return Period(
    kind: '流時',
    label: '${zhiChars[hz]}時 ${ganChars[g]}${zhiChars[hz]}',
    gan: g,
    zhi: hz,
    mingIndex: idx,
    names: rotate(idx),
    sihuaMap: sihuaOf(g, chart.geng, chart.school),
    stars: _flowStarsFor(chart.school, g, hz, '時'),
  );
}

class Overlay {
  Overlay(
      {required this.year,
      required this.chart,
      required this.age,
      required this.decade,
      required this.annual,
      required this.small,
      required this.doujunIndex,
      required this.months});
  final int year;
  final Chart chart;
  final int age;
  final Period decade;
  final Period annual;
  final Period small;
  final int doujunIndex;
  final Map<int, int> months;
}

Overlay overlay(Chart chart, int year) {
  final age = year - chart.lunar.year + 1;
  return Overlay(
    year: year,
    chart: chart,
    age: age,
    decade: decadeOf(chart, age),
    annual: yearPeriod(year, geng: chart.geng, school: chart.school),
    small: xiaoxian(chart, age),
    doujunIndex: doujun(chart, year),
    months: monthsOf(chart, year),
  );
}

List<List<int>> anhePairs(Chart chart) {
  final out = <List<int>>[];
  for (var i = 0; i < 12; i++) {
    final j = liuhe[i]!;
    if (i < j) out.add([i, j]);
  }
  return out;
}

// ── 宮位關係（簡少年 Ch11-1、Ch10-1）────────────────────────────

int opposite(int i) => (i + 6) % 12;
List<int> sanhe(int i) => [(i + 4) % 12, (i + 8) % 12];
List<int> sanfangSizheng(int i) => [i, opposite(i), ...sanhe(i)];
List<int> flanking(int i) => [(i - 1) % 12, (i + 1) % 12];
int anhe(int i) => liuhe[i]!;

/// 影響權重（簡少年 ch11 p14、ch10 p130）
const Map<String, double> influenceWeights = {
  '本宮': 1.0,
  '對宮': 1.0,
  '三方': 0.5,
  '夾宮': 1.0,
  '暗合': 1.0,
};

/// 看一個宮位要一起考慮的宮位：(地支索引, 角色, 權重)
List<(int, String, double)> influence(int i) {
  const w = influenceWeights;
  return [
    (i, '本宮', w['本宮']!),
    (opposite(i), '對宮', w['對宮']!),
    for (final j in sanhe(i)) (j, '三方', w['三方']!),
    for (final j in flanking(i)) (j, '夾宮', w['夾宮']!),
    (anhe(i), '暗合', w['暗合']!),
  ];
}

/// 宮位無主星時借對宮所有星曜；有主星回傳空串列
List<String> borrowedStars(Chart chart, int i) {
  if (chart.palaces[i].stars.any(mainStars.contains)) return [];
  return [...chart.palaces[opposite(i)].stars];
}

const Map<String, String> _alias = {
  '僕役': '交友',
  '奴僕': '交友',
  '事業': '官祿',
  '身體': '疾厄',
  '相貌': '父母',
};
const String _short = '命兄夫子財疾遷友官田福父';

String palaceName(String name) {
  var n = name.trim();
  if (palaceNames.contains(n)) return n;
  if (n.endsWith('宮') && n != '命宮') n = n.substring(0, n.length - 1);
  n = _alias[n] ?? n;
  if (palaceNames.contains(n)) return n;
  if (n == '命') return '命宮';
  final k = _short.indexOf(n);
  if (n.length == 1 && k >= 0) return palaceNames[k];
  throw ArgumentError('未知宮名: $name');
}

/// 宮位轉換：relativePalace(c, '父母', '疾厄') 或 relativePalace(c, '父之疾')
Palace relativePalace(Chart chart, String base, [String? target]) {
  if (target == null) {
    final k = base.indexOf('之');
    if (k < 0) throw ArgumentError('需要「父之疾」格式: $base');
    target = base.substring(k + 1);
    base = base.substring(0, k);
  }
  final b = chart.palaces.firstWhere((p) => p.name == palaceName(base)).index;
  final k = palaceNames.indexOf(palaceName(target));
  return chart.palaces[(b - k) % 12];
}

// ── 盤面顯示用（對應 mobile/ziwei.js huaOf）────────────────────────

/// 四化標籤顏色：本命紅、大限綠、流年藍（吳明光盤面的配色）
const Map<String, int> layerColor = {
  '本命': 0xFFC0392B,
  '大限': 0xFF1E8449,
  '流年': 0xFF1F5FA8,
  '流月': 0xFF7D3C98,
  '流日': 0xFFB9670E,
  '流時': 0xFF117A65,
};

/// 某星在指定各層的四化：[(層, 標記)]。layers 依序為要顯示的盤（'本命' 用生年四化）。
List<(String, String)> huaInLayers(
    Chart chart, List<(String, Period?)> layers, String star) {
  final out = <(String, String)>[];
  for (final (layer, per) in layers) {
    if (per == null) {
      for (final p in chart.palaces) {
        final mk = p.sihuaMarks[star];
        if (mk != null) out.add((layer, mk));
      }
    } else {
      for (final mk in const ['祿', '權', '科', '忌']) {
        if (per.sihuaMap[mk] == star) out.add((layer, mk));
      }
    }
  }
  return out;
}

/// 某星在三層的四化：[(層, 標記)]；ov 為 null 時只看本命
List<(String, String)> huaOf(Chart chart, Overlay? ov, String star) {
  final out = <(String, String)>[];
  for (final p in chart.palaces) {
    final mk = p.sihuaMarks[star];
    if (mk != null) out.add(('本命', mk));
  }
  if (ov != null) {
    for (final (layer, per) in [('大限', ov.decade), ('流年', ov.annual)]) {
      for (final mk in const ['祿', '權', '科', '忌']) {
        if (per.sihuaMap[mk] == star) out.add((layer, mk));
      }
    }
  }
  return out;
}
