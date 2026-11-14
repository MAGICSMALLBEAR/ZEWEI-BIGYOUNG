import 'ziwei.dart' as zw;

class FlyingMark {
  FlyingMark(this.source, this.target, this.hua, this.star);
  final int source, target;
  final String hua, star;
  bool get self => source == target;
}

List<FlyingMark> flyingFrom(zw.Chart chart, int source) {
  if (source < 0 || source > 11) throw RangeError.range(source, 0, 11);
  final gan = zw.ganChars.indexOf(chart.palaces[source].gan);
  final stars = zw.sihuaQuad(gan, chart.geng, chart.school);
  return [
    for (var k = 0; k < 4; k++)
      FlyingMark(
          source,
          chart.palaces.firstWhere((p) => p.stars.contains(stars[k])).index,
          ['祿', '權', '科', '忌'][k],
          stars[k])
  ];
}

List<FlyingMark> flyingInto(zw.Chart chart, int target) => [
      for (var i = 0; i < 12; i++)
        ...flyingFrom(chart, i).where((m) => m.target == target),
    ];

// ------------------------------------------------------------ 十二宮飛化總表
const huaOrder = ['祿', '權', '科', '忌'];

/// 全盤 12 宮宮干四化：每宮飛出到哪裡、每宮被飛入幾次（含自化）。
class FlyingTable {
  FlyingTable(this.chart) : out = [for (var i = 0; i < 12; i++) flyingFrom(chart, i)];
  final zw.Chart chart;

  /// out[來源宮地支序] = 祿權科忌四筆
  final List<List<FlyingMark>> out;

  /// 命宮起逆排（命、兄、夫、子…）的地支序，表格列順序
  List<int> get order => [for (var k = 0; k < 12; k++) (chart.mingIndex - k) % 12];

  /// 飛入 target 的某化（hua 為 null 時四化都算）
  List<FlyingMark> into(int target, [String? hua]) => [
        for (final row in out)
          for (final m in row)
            if (m.target == target && (hua == null || m.hua == hua)) m
      ];

  int count(int target, String hua) => into(target, hua).length;

  /// 生年四化落在此宮的化（依祿權科忌排序）
  List<String> birthHua(int palace) {
    final marks = chart.palaces[palace].sihuaMarks.values.toSet();
    return [for (final h in huaOrder) if (marks.contains(h)) h];
  }

  /// 被某化飛入最多次的宮（可能並列）；最多 0 次時回空
  List<int> mostHit(String hua) {
    final n = [for (var i = 0; i < 12; i++) count(i, hua)];
    final top = n.reduce((a, b) => a > b ? a : b);
    return top == 0 ? [] : [for (final i in order) if (n[i] == top) i];
  }
}

// ------------------------------------------------------------ 來因宮
/// 來因宮：宮干與生年天干相同的宮位。子、丑兩宮不作來因宮
/// （壬年寅、子同為壬，取寅；辛年卯、丑同為辛，取卯）。
int laiyinIndex(zw.Chart chart) {
  final g = zw.ganChars[chart.yearGan];
  for (var i = 2; i < 12; i++) {
    if (chart.palaces[i].gan == g) return i;
  }
  throw StateError('找不到來因宮');
}

/// 來因宮落在各宮的白話（依宮名）
const Map<String, String> laiyinMeaning = {
  '命宮': '此生為自己而來：凡事靠自己，自我意識強，一生課題在修身立己。',
  '兄弟': '為兄弟、母親與合作夥伴而來：手足、母親緣深，也重視同儕與現金周轉。',
  '夫妻': '為感情與配偶而來：一生多為伴侶操心，婚姻是重要課題。',
  '子女': '為子女與晚輩而來：重視子女、學生，也與合夥、性生活、外出有關。',
  '財帛': '為錢財而來：一生重視賺錢與理財，以財為用。',
  '疾厄': '為身體與自身狀態而來：重視健康，也代表凡事親力親為。',
  '遷移': '為外出與人際舞台而來：適合往外發展，在外的表現決定成就。',
  '交友': '為朋友、眾生而來：一生人際往來多，受朋友影響大。',
  '官祿': '為事業而來：工作與成就是人生重心，以事業為用。',
  '田宅': '為家庭與家業而來：重視家、不動產與家族責任。',
  '福德': '為精神享受與福報而來：重視興趣、心靈與因果，有祖蔭。',
  '父母': '為父母長輩而來：與父母、長官、讀書、文書緣深。',
};

// ------------------------------------------------------------ 向心自化、離心自化
/// 自化標記：離心＝本宮宮干化本宮星（力量往外洩）；向心＝對宮宮干化本宮星（力量灌入本宮）
class SelfHua {
  const SelfHua(this.palace, this.hua, this.star, {required this.centripetal});
  final int palace; // 星曜所在宮
  final String hua, star;
  final bool centripetal; // true＝向心、false＝離心
  String get kind => centripetal ? '向心' : '離心';
}

/// 全盤自化，依宮位地支序、再依祿權科忌排序（離心在前）
List<SelfHua> selfHuaOf(zw.Chart chart) => [
      for (var i = 0; i < 12; i++) ...[
        for (final m in flyingFrom(chart, i).where((m) => m.self))
          SelfHua(i, m.hua, m.star, centripetal: false),
        for (final m in flyingFrom(chart, zw.opposite(i)).where((m) => m.target == i))
          SelfHua(i, m.hua, m.star, centripetal: true),
      ],
    ];
