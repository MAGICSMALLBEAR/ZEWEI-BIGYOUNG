/// 神煞雜曜：不進主星／輔星清單（避免影響 105 張盤對照），另行計算、另行顯示。
///
/// 安星法依《紫微斗數全書》中州派通行表；簡少年講義 ch1-6 範例盤（丙申年七月十五午時）
/// 辰宮之華蓋、蜚廉、旬空、截空與本表一致。意涵中標「簡少年」者取自該講義 p48。
library;

import 'ziwei.dart' as zw;

enum ShenshaKind { good, bad, neutral }

class ShenshaInfo {
  const ShenshaInfo(this.name, this.basis, this.kind, this.meaning);
  final String name;
  final String basis; // 依據：年支／年干／月／日／時／命身
  final ShenshaKind kind;
  final String meaning;

  String get kindLabel => switch (kind) {
        ShenshaKind.good => '吉',
        ShenshaKind.bad => '凶',
        ShenshaKind.neutral => '中',
      };
}

/// 依顯示順序排列
const List<ShenshaInfo> shenshaList = [
  // 年支系
  ShenshaInfo('孤辰', '年支', ShenshaKind.bad, '孤獨感、人緣疏離，男命較忌；落夫妻宮感情易聚少離多。'),
  ShenshaInfo('寡宿', '年支', ShenshaKind.bad, '寡言內向、易感孤單，女命較忌；落夫妻宮宜晚婚。'),
  ShenshaInfo('破碎', '年支', ShenshaKind.bad, '耗損、事情易破局或物品損壞，防虎頭蛇尾。'),
  ShenshaInfo('華蓋', '年支', ShenshaKind.neutral, '玄學、天上掉東西（簡少年）；宗教藝術天分，清高孤傲。'),
  ShenshaInfo('天哭', '年支', ShenshaKind.bad, '憂愁、悲傷、多淚；與天虛同見更重。'),
  ShenshaInfo('天虛', '年支', ShenshaKind.bad, '虛耗、空想、外強中乾。'),
  ShenshaInfo('龍池', '年支', ShenshaKind.good, '才藝、文雅、工藝巧思；利考試。'),
  ShenshaInfo('鳳閣', '年支', ShenshaKind.good, '才華、儀表、喜裝扮；與龍池同主科名。'),
  ShenshaInfo('蜚廉', '年支', ShenshaKind.bad, '蟲、八卦（簡少年）；口舌是非、小人。'),
  ShenshaInfo('天空', '年支', ShenshaKind.bad, '理想化、空想，易財物落空。'),
  ShenshaInfo('大耗', '年支', ShenshaKind.bad, '破耗、花費大；財帛宮見之宜控制開支。'),
  ShenshaInfo('天德', '年支', ShenshaKind.good, '逢凶化吉，得貴人庇蔭。'),
  ShenshaInfo('月德', '年支', ShenshaKind.good, '逢凶化吉，性情溫和。'),
  ShenshaInfo('年解', '年支', ShenshaKind.good, '解除災厄，化解官非糾紛。'),
  // 年干系
  ShenshaInfo('天官', '年干', ShenshaKind.good, '貴顯、名聲地位，易得長官提拔。'),
  ShenshaInfo('天福', '年干', ShenshaKind.good, '福氣、享受、福壽。'),
  ShenshaInfo('天廚', '年干', ShenshaKind.good, '口福、美食、烹飪天分。'),
  ShenshaInfo('截空', '年干', ShenshaKind.bad, '某段時間忽然停止再繼續（簡少年）；該宮事項易中斷。'),
  ShenshaInfo('旬空', '年干支', ShenshaKind.bad, '消失一段時間（簡少年）；吉星減力，凶星也減凶。'),
  // 月系
  ShenshaInfo('天巫', '生月', ShenshaKind.good, '升遷、遺產、宗教靈感。'),
  ShenshaInfo('天月', '生月', ShenshaKind.bad, '主病，身體易有小恙。'),
  ShenshaInfo('陰煞', '生月', ShenshaKind.bad, '小人暗害、陰邪之事。'),
  ShenshaInfo('解神', '生月', ShenshaKind.good, '解厄，化解糾紛與訴訟。'),
  // 日系
  ShenshaInfo('三台', '生日', ShenshaKind.good, '地位、排場，利升遷；與八座成對更佳。'),
  ShenshaInfo('八座', '生日', ShenshaKind.good, '地位、排場，利升遷；與三台成對更佳。'),
  ShenshaInfo('恩光', '生日', ShenshaKind.good, '受恩寵、特殊榮譽與提拔。'),
  ShenshaInfo('天貴', '生日', ShenshaKind.good, '貴人、貴氣、受敬重。'),
  // 時系
  ShenshaInfo('台輔', '生時', ShenshaKind.good, '輔佐助力，地位提升。'),
  ShenshaInfo('封誥', '生時', ShenshaKind.good, '受封賞、名譽、證照。'),
  // 命身系
  ShenshaInfo('天才', '命宮', ShenshaKind.good, '聰明才智、反應快。'),
  ShenshaInfo('天壽', '身宮', ShenshaKind.good, '長壽、穩重老成。'),
  ShenshaInfo('天傷', '交友宮', ShenshaKind.bad, '固定在交友宮，主虛耗損失；大限流年行經須防損。'),
  ShenshaInfo('天使', '疾厄宮', ShenshaKind.bad, '固定在疾厄宮，主災病；大限流年行經注意健康。'),
];

/// 延伸古法小星（六顆冷門小星與副空，預設由設定開關啟用）
const List<ShenshaInfo> extendedShenshaList = [
  ShenshaInfo('月馬', '生月', ShenshaKind.good, '生月天馬，主近期差旅、走動、遷動、求財活躍；與生年天馬同宮時驛馬動能倍增。'),
  ShenshaInfo('副截空', '年干', ShenshaKind.bad, '截路空亡之副空（傍空），力量約為正空之半，主行事偶有阻延、稍受牽絆。'),
  ShenshaInfo('副旬空', '年干支', ShenshaKind.bad, '旬中空亡之副空（傍空），力量約為正空之半，主該宮事項略顯虛浮或進展遲滯。'),
  ShenshaInfo('月破', '生月', ShenshaKind.bad, '生月地支對沖之宮，古法用於月令相沖避忌，該宮主暗耗、謀事宜防波折。'),
  ShenshaInfo('天赦', '生季', ShenshaKind.good, '天赦星，主天降恩澤、遇難呈祥、逢凶化吉，能化解刑煞災非與冤愆。'),
  ShenshaInfo('劫煞', '年支', ShenshaKind.bad, '年支劫煞，主突發波折、阻礙生變、財物受奪，喜見吉曜化解。'),
];

final Map<String, ShenshaInfo> shenshaByName = {
  for (final s in [...shenshaList, ...extendedShenshaList]) s.name: s
};

int _m(int v) => v % 12;

const _tianguan = [7, 4, 5, 2, 3, 9, 11, 9, 10, 6];
const _tianfu = [9, 8, 0, 11, 3, 2, 6, 5, 6, 5];
const _tianchu = [5, 6, 0, 5, 6, 8, 2, 6, 9, 11];
const _feilian = [8, 9, 10, 5, 6, 7, 2, 3, 4, 11, 0, 1];
const _dahao = [7, 6, 9, 8, 11, 10, 1, 0, 3, 2, 5, 4];
const _tianyue = [10, 5, 4, 2, 7, 3, 11, 7, 2, 6, 10, 2];

/// 截空：甲己申酉、乙庚午未、丙辛辰巳、丁壬寅卯、戊癸子丑；陽干取陽支、陰干取陰支
int jiekong(int yearGan) {
  final pair = [8, 6, 4, 2, 0][yearGan % 5];
  return pair + (yearGan.isOdd ? 1 : 0);
}

/// 副截空：陽干取陰支、陰干取陽支
int fujiekong(int yearGan) {
  final pair = [8, 6, 4, 2, 0][yearGan % 5];
  return pair + (yearGan.isOdd ? 0 : 1);
}

/// 旬空：生年所在旬的兩個空亡地支，陽年取陽支、陰年取陰支
int xunkong(int yearGan, int yearZhi) {
  final start = _m(yearZhi - yearGan);
  final a = _m(start + 10), b = _m(start + 11);
  return a.isEven == yearGan.isEven ? a : b;
}

/// 副旬空：陽年取陰支、陰年取陽支
int fuxunkong(int yearGan, int yearZhi) {
  final start = _m(yearZhi - yearGan);
  final a = _m(start + 10), b = _m(start + 11);
  return a.isEven == yearGan.isEven ? b : a;
}

/// 原始輸入算雜曜位置（地支序，子＝0）。month 為排盤用農曆月（1–12），day 為農曆日。
/// [shenshaRule]：「通行順數」（預設）或「陰陽順逆」（天才天壽及三台八座依 [dayunDirection]）。
/// [includeExtended]：是否計算延伸古法小星（月馬、副截空、副旬空、月破、天赦、劫煞）。
Map<String, int> shenshaPositions({
  required int yearGan,
  required int yearZhi,
  required int month,
  required int day,
  required int hourZhi,
  required int mingIndex,
  required int shenIndex,
  String shenshaRule = '通行順數',
  int dayunDirection = 1,
  bool includeExtended = false,
}) {
  final yz = yearZhi, yg = yearGan, m = month - 1, hz = hourZhi;
  final zuofu = _m(zw.chen + m), youbi = _m(zw.xu - m);
  final chang = _m(zw.xu - hz), qu = _m(zw.chen + hz);
  // 交友宮、疾厄宮：命宮逆數第 7、第 5 宮
  final jiaoyou = _m(mingIndex - 7), jie = _m(mingIndex - 5);
  final stepDir = shenshaRule == '陰陽順逆' ? dayunDirection : 1;
  final out = <String, int>{
    '孤辰': const [2, 5, 8, 11][((yz + 1) ~/ 3) % 4],
    '寡宿': const [10, 1, 4, 7][((yz + 1) ~/ 3) % 4],
    '破碎': const [5, 1, 9][yz % 3],
    '華蓋': const [4, 1, 10, 7][yz % 4],
    '天哭': _m(zw.wu - yz),
    '天虛': _m(zw.wu + yz),
    '龍池': _m(zw.chen + yz),
    '鳳閣': _m(zw.xu - yz),
    '蜚廉': _feilian[yz],
    '天空': _m(yz + 1),
    '大耗': _dahao[yz],
    '天德': _m(zw.you + yz),
    '月德': _m(zw.si + yz),
    '年解': _m(zw.xu - yz),
    '天官': _tianguan[yg],
    '天福': _tianfu[yg],
    '天廚': _tianchu[yg],
    '截空': jiekong(yg),
    '旬空': xunkong(yg, yz),
    '天巫': const [5, 8, 2, 11][m % 4],
    '天月': _tianyue[m],
    '陰煞': const [2, 0, 10, 8, 6, 4][m % 6],
    '解神': const [8, 10, 0, 2, 4, 6][m ~/ 2],
    '三台': _m(zuofu + stepDir * (day - 1)),
    '八座': _m(youbi - stepDir * (day - 1)),
    '恩光': _m(chang + day - 2),
    '天貴': _m(qu + day - 2),
    '台輔': _m(zw.wu + hz),
    '封誥': _m(zw.yin + hz),
    '天才': _m(mingIndex + stepDir * yz),
    '天壽': _m(shenIndex + stepDir * yz),
    '天傷': jiaoyou,
    '天使': jie,
  };
  if (includeExtended) {
    out['月馬'] = const [8, 5, 2, 11][m % 4];
    out['副截空'] = fujiekong(yg);
    out['副旬空'] = fuxunkong(yg, yz);
    out['月破'] = _m(m + 8);
    out['天赦'] = const [2, 6, 8, 0][m ~/ 3];
    out['劫煞'] = const [5, 2, 11, 8][yz % 4];
  }
  return out;
}

/// 命盤上的雜曜位置
Map<String, int> shenshaOf(zw.Chart c, {bool includeExtended = false}) => shenshaPositions(
      yearGan: c.yearGan,
      yearZhi: c.yearZhi,
      month: c.month,
      day: c.lunar.day,
      hourZhi: c.hourZhiIndex,
      mingIndex: c.mingIndex,
      shenIndex: c.shenIndex,
      shenshaRule: c.school.shenshaRule,
      dayunDirection: c.dayunDirection,
      includeExtended: includeExtended,
    );

/// 每宮雜曜清單（依 shenshaList 或 allShenshaList 順序）
List<List<String>> shenshaByPalace(zw.Chart c, {bool includeExtended = false}) {
  final pos = shenshaOf(c, includeExtended: includeExtended);
  final out = List.generate(12, (_) => <String>[]);
  final list = includeExtended ? [...shenshaList, ...extendedShenshaList] : shenshaList;
  for (final s in list) {
    final idx = pos[s.name];
    if (idx != null && idx >= 0 && idx < 12) {
      out[idx].add(s.name);
    }
  }
  return out;
}

// ------------------------------------------------------------ 命主、身主、十二神
// 安星法依《紫微斗數全書》中州派通行表，與 iztro 對照一致（tool/test_shensha.dart）。

/// 命主：依命宮地支（子貪狼，丑亥巨門，寅戌祿存，卯酉文曲，辰申廉貞，巳未武曲，午破軍）
const List<String> mingZhuByZhi = [
  '貪狼', '巨門', '祿存', '文曲', '廉貞', '武曲', //
  '破軍', '武曲', '廉貞', '文曲', '祿存', '巨門',
];

/// 身主：依生年地支（子午火星，丑未天相，寅申天梁，卯酉天同，辰戌文昌，巳亥天機）
const List<String> shenZhuByZhi = [
  '火星', '天相', '天梁', '天同', '文昌', '天機', //
  '火星', '天相', '天梁', '天同', '文昌', '天機',
];

String mingZhu(zw.Chart c) => mingZhuByZhi[c.mingIndex];
String shenZhu(zw.Chart c) => shenZhuByZhi[c.yearZhi];

class TwelveGodGroup {
  const TwelveGodGroup(this.key, this.label, this.rule, this.names, this.meanings);
  final String key;
  final String label;
  final String rule;
  final List<String> names;
  final List<String> meanings;
}

const List<TwelveGodGroup> twelveGodGroups = [
  TwelveGodGroup('changsheng', '長生十二神', '依五行局起長生（水土申、木亥、金巳、火寅），陽男陰女順行、陰男陽女逆行', [
    '長生', '沐浴', '冠帶', '臨官', '帝旺', '衰', '病', '死', '墓', '絕', '胎', '養',
  ], [
    '生機萌發，該宮事項有開始、有成長。',
    '如嬰孩洗浴，主桃花、喜打扮，也主不穩定。',
    '漸成形象，重儀表、名聲，事有雛形。',
    '自立當家，能力發揮，事業漸成。',
    '氣勢最盛，主強旺；過剛易折。',
    '盛極轉衰，力量減退，宜守成。',
    '氣弱，該宮事項力不從心，注意健康。',
    '氣盡，事情停滯，宜沉潛等待。',
    '收藏、儲蓄；財宮見之主守財。',
    '斷絕，人事緣分易斷，須另起爐灶。',
    '孕育新機，事在醞釀，未成形。',
    '休養生息，受照顧、培養。',
  ]),
  TwelveGodGroup('boshi', '博士十二神', '由祿存起博士，陽男陰女順行、陰男陽女逆行', [
    '博士', '力士', '青龍', '小耗', '將軍', '奏書', '飛廉', '喜神', '病符', '大耗', '伏兵', '官府',
  ], [
    '聰明、學識，利文書考試。',
    '權勢、有力量，主擔當。',
    '喜氣、進財，事有好消息。',
    '小破財、小耗損。',
    '威猛、衝勁，也主急躁。',
    '文書、奏章，利申請與發表。',
    '孤立、小人、是非。',
    '吉慶、喜事。',
    '小病、拖延不順。',
    '破財、耗損較大。',
    '暗中阻礙、被扯後腿。',
    '官非、口舌、文書糾紛。',
  ]),
  TwelveGodGroup('suiqian', '歲前十二星', '由太歲地支起歲建，一律順行（本命看生年支，流年看流年支）', [
    '歲建', '晦氣', '喪門', '貫索', '官符', '小耗', '大耗', '龍德', '白虎', '天德', '弔客', '病符',
  ], [
    '太歲所在，一年主事之宮，吉凶皆加重。',
    '晦暗不明，運勢阻滯、心情鬱悶。',
    '喪服、孝事，注意長輩健康。',
    '牽連、束縛、被綁住。',
    '官司、口舌、文書是非。',
    '小破財、小損失。',
    '破財、耗損較大。',
    '貴人、逢凶化吉。',
    '血光、意外、官災，宜謹慎。',
    '福德庇蔭，逢凶化吉。',
    '弔喪、悲傷、遠方消息。',
    '疾病、身體小恙。',
  ]),
  TwelveGodGroup('jiangqian', '將前十二星', '依太歲三合局起將星（寅午戌午、申子辰子、巳酉丑酉、亥卯未卯），一律順行', [
    '將星', '攀鞍', '歲驛', '息神', '華蓋', '劫煞', '災煞', '天煞', '指背', '咸池', '月煞', '亡神',
  ], [
    '權威、領導，有掌權之象。',
    '功名、升遷，得助力。',
    '遷移、出行、變動。',
    '消沉、意志不振，宜休養。',
    '孤高、玄學藝術天分。',
    '劫奪、破財、被侵佔。',
    '災禍、意外，宜防範。',
    '刑剋長上、壓力大。',
    '背後議論、被中傷。',
    '桃花、酒色。',
    '陰暗、小人、不順。',
    '失落、遺失、耗損。',
  ]),
];

final Map<String, TwelveGodGroup> twelveGodGroupByKey = {
  for (final g in twelveGodGroups) g.key: g
};

/// 長生起點：水二局、土五局申，木三局亥，金四局巳，火六局寅
const Map<String, int> changshengStart = {
  '水二局': zw.shen, '木三局': zw.hai, '金四局': zw.si, '土五局': zw.shen, '火六局': zw.yin,
};

/// 將星：寅午戌在午、申子辰在子、巳酉丑在酉、亥卯未在卯
int jiangxingOf(int zhi) => const [zw.zi, zw.you, zw.wu, zw.mao][zhi % 4];

List<String> _ring(List<String> names, int start, int dir) {
  final out = List.filled(12, '');
  for (var k = 0; k < 12; k++) {
    out[_m(start + dir * k)] = names[k];
  }
  return out;
}

/// 歲前十二星（[taisui] 為太歲地支：本命用生年支，流年用流年支），回傳依地支序
List<String> suiqianOf(int taisui) =>
    _ring(twelveGodGroups[2].names, taisui, 1);

/// 將前十二星，回傳依地支序
List<String> jiangqianOf(int taisui) =>
    _ring(twelveGodGroups[3].names, jiangxingOf(taisui), 1);

/// 本命十二神：key → 依地支序的 12 個名稱
Map<String, List<String>> twelveGodsOf(zw.Chart c) => {
      'changsheng': _ring(
          twelveGodGroups[0].names, changshengStart[c.bureau]!, c.dayunDirection),
      'boshi': _ring(twelveGodGroups[1].names,
          c.palaces.indexWhere((p) => p.stars.contains('祿存')), c.dayunDirection),
      'suiqian': suiqianOf(c.yearZhi),
      'jiangqian': jiangqianOf(c.yearZhi),
    };

/// 某十二神的意涵
String twelveGodMeaning(String groupKey, String name) {
  final g = twelveGodGroupByKey[groupKey]!;
  return g.meanings[g.names.indexOf(name)];
}
