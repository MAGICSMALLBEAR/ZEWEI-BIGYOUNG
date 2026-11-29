/// 撥盤與找同盤型：不輸入生日，直接以「盤型」組出一張盤，並反查哪些生辰排出同一盤型。
///
/// 盤型＝年干、年支、性別、排盤月、時辰、紫微位置六項；命宮、身宮與五行局由此推得
///（命宮＝寅起正月順數至生月、逆數時辰；五行局＝年干五虎遁命宮干支的納音；紫微＝局數與生日）。
/// 同盤型的人，十四主星、六吉六煞、祿存天馬、生年四化、宮干與大限全同；
/// 只有依「日」安的雜曜（三台、八座、恩光、天貴）可能不同。
///
/// 純 Dart（不依賴 Flutter）。PWA mobile/chart_type.js 逐項對應，
/// 以 tool/export_chart_type.dart 產生的 app/fixtures/chart_type.json 對跑。
library;

import 'chart_search.dart' show SearchHit;
import 'ziwei.dart' as zw;

const Map<String, String> _bureauOfWuxing = {
  '水': '水二局', '木': '木三局', '金': '金四局', '土': '土五局', '火': '火六局',
};

const List<String> monthNames = ['正', '二', '三', '四', '五', '六', '七', '八', '九', '十', '冬', '臘'];

class ChartType {
  const ChartType({
    required this.yearGan,
    required this.yearZhi,
    required this.gender,
    required this.month,
    required this.hourZhi,
    required this.ziweiIndex,
  });

  /// 由已排好的盤取盤型（以原始生月、時辰與紫微位置為準，不受雙胞胎與天地人盤立極影響）
  factory ChartType.of(zw.Chart c) => ChartType(
        yearGan: c.yearGan,
        yearZhi: c.yearZhi,
        gender: c.gender,
        month: c.month,
        hourZhi: c.hourZhiIndex,
        ziweiIndex: c.ziweiIndex,
      );

  factory ChartType.fromJson(Map<String, dynamic> j) => ChartType(
        yearGan: j['yearGan'] as int,
        yearZhi: j['yearZhi'] as int,
        gender: j['gender'] as String,
        month: j['month'] as int,
        hourZhi: j['hourZhi'] as int,
        ziweiIndex: j['ziweiIndex'] as int,
      );

  final int yearGan, yearZhi; // 0＝甲／子
  final String gender; // 男／女
  final int month; // 排盤月 1–12（閏月依門派換算後）
  final int hourZhi; // 時辰地支 0＝子
  final int ziweiIndex; // 紫微所在地支

  Map<String, dynamic> toJson() => {
        'yearGan': yearGan,
        'yearZhi': yearZhi,
        'gender': gender,
        'month': month,
        'hourZhi': hourZhi,
        'ziweiIndex': ziweiIndex,
      };

  /// 共盤比對用的鍵
  String get key => '$yearGan,$yearZhi,$gender,$month,$hourZhi,$ziweiIndex';

  @override
  bool operator ==(Object other) => other is ChartType && other.key == key;

  @override
  int get hashCode => key.hashCode;

  int get mingIndex => (zw.yin + month - 1 - hourZhi) % 12;
  int get shenIndex => (zw.yin + month - 1 + hourZhi) % 12;
  String get bureau => bureauFor(yearGan, mingIndex);

  /// 年支與年干同陰陽、紫微位置在這個局排得到
  bool get valid =>
      yearGan % 2 == yearZhi % 2 && ziweiDays(bureau).containsKey(ziweiIndex);

  String get label => '${zw.ganChars[yearGan]}${zw.zhiChars[yearZhi]}年・$gender・'
      '${monthNames[month - 1]}月${zw.zhiChars[hourZhi]}時・命宮${zw.zhiChars[mingIndex]}・'
      '$bureau・紫微${zw.zhiChars[ziweiIndex]}';

  ChartType copyWith({
    int? yearGan,
    int? yearZhi,
    String? gender,
    int? month,
    int? hourZhi,
    int? ziweiIndex,
  }) =>
      ChartType(
        yearGan: yearGan ?? this.yearGan,
        yearZhi: yearZhi ?? this.yearZhi,
        gender: gender ?? this.gender,
        month: month ?? this.month,
        hourZhi: hourZhi ?? this.hourZhi,
        ziweiIndex: ziweiIndex ?? this.ziweiIndex,
      );

  /// 命宮固定、換生月：時辰跟著換
  static int hourFor(int ming, int month) => (zw.yin + month - 1 - ming) % 12;

  /// 命宮固定、換時辰：生月跟著換
  static int monthFor(int ming, int hourZhi) => (ming - zw.yin + hourZhi) % 12 + 1;

  /// 年干五虎遁出命宮天干，取納音五行局
  static String bureauFor(int yearGan, int ming) {
    final gan = (zw.wuhu[yearGan]! + (ming - zw.yin) % 12) % 10;
    return _bureauOfWuxing[zw.nayinOf(gan, ming)]!;
  }

  /// 這個局在農曆初一到三十安紫微的位置：地支 → 生日
  static Map<int, List<int>> ziweiDays(String bureau) {
    final n = zw.bureauNum[bureau]!;
    final out = <int, List<int>>{};
    for (var d = 1; d <= 30; d++) {
      out.putIfAbsent(zw.ziweiPosition(n, d), () => []).add(d);
    }
    return out;
  }

  /// 與年干同陰陽的年支
  static List<int> yearZhiOptions(int yearGan) => [for (var z = yearGan % 2; z < 12; z += 2) z];

  /// 撥盤時改一項後修正其他項：年支換成同陰陽、紫微位置換成這個局排得到的（就近）
  ChartType normalized() {
    var t = this;
    if (t.yearZhi % 2 != t.yearGan % 2) t = t.copyWith(yearZhi: (t.yearZhi + 1) % 12);
    final days = ziweiDays(t.bureau);
    if (!days.containsKey(t.ziweiIndex)) {
      for (var k = 1; k < 12; k++) {
        for (final z in [(t.ziweiIndex + k) % 12, (t.ziweiIndex - k) % 12]) {
          if (days.containsKey(z)) return t.copyWith(ziweiIndex: z);
        }
      }
    }
    return t;
  }
}

/// 子時以 00:30 代表（早子），其餘取時辰起點後 30 分
int _hourOf(int hz) => hz == 0 ? 0 : hz * 2 - 1;

/// 找同盤型：fromYear–toYear（國曆年）內所有排出同一盤型的出生日與時辰，依日期排序。
/// 換年（立春）、閏月與晚子時規則依 [school]；逐筆排盤複核，不靠推算。
List<SearchHit> findSameType(ChartType t,
    {int fromYear = 1900, int toYear = 2100, zw.School school = const zw.School(), int limit = 500}) {
  if (!t.valid) return const [];
  final days = ChartType.ziweiDays(t.bureau)[t.ziweiIndex]!;
  final hits = <SearchHit>[];
  final seen = <int>{};
  final lichun = school.yearSwitch == '立春';
  for (var y = fromYear - 1; y <= toYear + 1; y++) {
    for (final mo in zw.labeledMonths(y)) {
      if (!seen.add((mo.start * 10).round())) continue;
      // 農曆年干支要相符；立春換年時前後一年都可能
      final off = ((mo.year - 4) % 60 - zw.sexagenary(t.yearGan, t.yearZhi)) % 60;
      if (!(off == 0 || (lichun && (off == 1 || off == 59)))) continue;
      final len = (mo.end - mo.start).round();
      for (final d in days) {
        if (d > len) continue;
        if (zw.effectiveMonth(mo.month, mo.leap, d, school.leap) != t.month) continue;
        final s = zw.dateFromJd(mo.start + d - 1 + 0.5);
        final sy = s['y']!.toInt(), sm = s['m']!.toInt(), sd = s['d']!.toInt();
        if (sy < fromYear || sy > toYear) continue;
        final lunar = zw.LunarDate(mo.year, mo.month, d, mo.leap);
        final c = zw.chartFromLunar(sy, sm, sd, _hourOf(t.hourZhi), 30, t.gender, lunar, school: school);
        if (ChartType.of(c) == t) hits.add(SearchHit(sy, sm, sd, t.hourZhi, lunar));
      }
    }
  }
  hits.sort((a, b) => (a.y * 10000 + a.m * 100 + a.d).compareTo(b.y * 10000 + b.m * 100 + b.d));
  return hits.length > limit ? hits.sublist(0, limit) : hits;
}

/// 撥盤用的代表生辰：最接近 [aroundYear] 的一筆同盤型生辰；排不出時回傳 null
SearchHit? representativeOf(ChartType t, {int aroundYear = 1990, zw.School school = const zw.School()}) {
  final from = (aroundYear - 31).clamp(1600, 2540);
  final hits = findSameType(t, fromYear: from, toYear: from + 62, school: school);
  if (hits.isEmpty) return null;
  SearchHit best = hits.first;
  for (final h in hits) {
    if ((h.y - aroundYear).abs() < (best.y - aroundYear).abs()) best = h;
  }
  return best;
}

/// 共盤：依盤型把命盤分組，回傳盤型 key → 成員（照原順序），只留 2 人以上的組。
/// [typeOf] 回傳 null（例如時辰不詳、排不出盤）的不列入。
Map<String, List<T>> sharedTypeGroups<T>(Iterable<T> items, ChartType? Function(T) typeOf) {
  final all = <String, List<T>>{};
  for (final it in items) {
    final t = typeOf(it);
    if (t == null) continue;
    (all[t.key] ??= <T>[]).add(it);
  }
  all.removeWhere((_, v) => v.length < 2);
  return all;
}

/// 同盤型的兩人，依日安的三台、八座、恩光、天貴是否也全同：
/// 四星都由農曆生日順逆數，日數相差 12 的倍數時落宮相同。
bool sameDayStars(int lunarDayA, int lunarDayB) => (lunarDayA - lunarDayB) % 12 == 0;
