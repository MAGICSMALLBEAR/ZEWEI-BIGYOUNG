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

final Map<String, ShenshaInfo> shenshaByName = {
  for (final s in shenshaList) s.name: s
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

/// 旬空：生年所在旬的兩個空亡地支，陽年取陽支、陰年取陰支
int xunkong(int yearGan, int yearZhi) {
  final start = _m(yearZhi - yearGan);
  final a = _m(start + 10), b = _m(start + 11);
  return a.isEven == yearGan.isEven ? a : b;
}

/// 原始輸入算雜曜位置（地支序，子＝0）。month 為排盤用農曆月（1–12），day 為農曆日。
Map<String, int> shenshaPositions({
  required int yearGan,
  required int yearZhi,
  required int month,
  required int day,
  required int hourZhi,
  required int mingIndex,
  required int shenIndex,
}) {
  final yz = yearZhi, yg = yearGan, m = month - 1, hz = hourZhi;
  final zuofu = _m(zw.chen + m), youbi = _m(zw.xu - m);
  final chang = _m(zw.xu - hz), qu = _m(zw.chen + hz);
  // 交友宮、疾厄宮：命宮逆數第 7、第 5 宮
  final jiaoyou = _m(mingIndex - 7), jie = _m(mingIndex - 5);
  return {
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
    '三台': _m(zuofu + day - 1),
    '八座': _m(youbi - (day - 1)),
    '恩光': _m(chang + day - 2),
    '天貴': _m(qu + day - 2),
    '台輔': _m(zw.wu + hz),
    '封誥': _m(zw.yin + hz),
    '天才': _m(mingIndex + yz),
    '天壽': _m(shenIndex + yz),
    '天傷': jiaoyou,
    '天使': jie,
  };
}

/// 命盤上的雜曜位置
Map<String, int> shenshaOf(zw.Chart c) => shenshaPositions(
      yearGan: c.yearGan,
      yearZhi: c.yearZhi,
      month: c.month,
      day: c.lunar.day,
      hourZhi: c.hourZhiIndex,
      mingIndex: c.mingIndex,
      shenIndex: c.shenIndex,
    );

/// 每宮雜曜清單（依 shenshaList 順序）
List<List<String>> shenshaByPalace(zw.Chart c) {
  final pos = shenshaOf(c);
  final out = List.generate(12, (_) => <String>[]);
  for (final s in shenshaList) {
    out[pos[s.name]!].add(s.name);
  }
  return out;
}
