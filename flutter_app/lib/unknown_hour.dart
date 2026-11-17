/// 時辰不詳：只知道出生年月日時，把 12 個時辰的盤都排出來，整理「哪些不論哪個時辰都成立」與「各宮可能的樣子」。
/// - 固定星曜：12 盤都落在同一地支的星（年干、年支、月份系的星，不受時辰影響）。
/// - 生年四化：哪四顆星化祿權科忌固定；落在哪一宮依時辰而變，列出各宮出現幾個時辰。
/// - 十二宮主星：每個宮名在 12 個時辰下分別是哪些主星組合、各幾個時辰。
/// PWA 的 mobile/unknown_hour.js 逐項對應（flutter_app/tool/export_unknown_hour.dart → app/fixtures/unknown_hour.json 對跑）。
library;

import 'bazi.dart' as bz;
import 'ziwei.dart' as zw;

/// (名稱, 出現幾個時辰)
typedef Tally = List<(String, int)>;

class UnknownHour {
  UnknownHour(this.charts, this.fixedStars, this.sihua, this.palaces);

  /// 子時到亥時的 12 張盤（子時以 00:00 排，不分晚子）
  final List<zw.Chart> charts;

  /// 地支索引 → 這一支上 12 盤都相同的星
  final Map<int, List<String>> fixedStars;

  /// 生年四化：(祿／權／科／忌, 星, 落宮統計)
  final List<(String, String, Tally)> sihua;

  /// 宮名 → 主星組合統計（依時辰數由多到少）
  final List<(String, Tally)> palaces;
}

/// 依出現次數由多到少；同數時依第一次出現的時辰先後
Tally _tally(Iterable<String> items) {
  final count = <String, int>{};
  final first = <String, int>{};
  var i = 0;
  for (final s in items) {
    count[s] = (count[s] ?? 0) + 1;
    first.putIfAbsent(s, () => i);
    i++;
  }
  final keys = count.keys.toList()
    ..sort((a, b) => count[b] != count[a] ? count[b]! - count[a]! : first[a]! - first[b]!);
  return [for (final k in keys) (k, count[k]!)];
}

String _mains(zw.Palace p) {
  final m = p.stars.where(zw.mainStars.contains).toList();
  return m.isEmpty ? '空宮' : m.join('');
}

UnknownHour unknownHour(int y, int m, int d, String gender,
    {zw.School school = const zw.School(), int twinOrder = 1}) {
  final charts = [
    for (var z = 0; z < 12; z++)
      zw.chartFromSolar(y, m, d, z * 2, 0, gender, school: school, twinOrder: twinOrder)
  ];
  final first = charts.first;
  final fixed = <int, List<String>>{};
  for (var i = 0; i < 12; i++) {
    final same = [
      for (final s in first.palaces[i].stars)
        if (charts.every((c) => c.palaces[i].stars.contains(s))) s
    ];
    if (same.isNotEmpty) fixed[i] = same;
  }
  final sihua = [
    for (final h in const ['祿', '權', '科', '忌'])
      if (first.sihuaMap[h] != null)
        (
          h,
          first.sihuaMap[h]!,
          _tally([
            for (final c in charts)
              c.palaces.firstWhere((p) => p.stars.contains(first.sihuaMap[h])).name
          ])
        )
  ];
  final palaces = [
    for (final n in zw.palaceNames)
      (n, _tally([for (final c in charts) _mains(c.palaces.firstWhere((p) => p.name == n))]))
  ];
  return UnknownHour(charts, fixed, sihua, palaces);
}

/// 統計寫成一行：七殺（3）、紫微天府（2）…
String tallyText(Tally t) => t.map((e) => '${zw.pn(e.$1)}（${e.$2}）').join('、');

/// 給 AI 助教的「時辰不詳」文字：只寫 12 個時辰都成立的部分與各宮分布，不附任何單一時辰的命盤。
/// PWA 的 mobile/unknown_hour.js unknownHourText 逐行對應（app/fixtures/unknown_hour.json 對跑）。
String unknownHourText(UnknownHour u, String gender) {
  final c0 = u.charts.first;
  String two(int n) => n.toString().padLeft(2, '0');
  final lines = <String>[
    '【紫微斗數命盤：出生時辰不詳】',
    '性別：$gender',
    '公曆：${c0.birthY}-${two(c0.birthM)}-${two(c0.birthD)}（時辰不詳）',
    '農曆：${c0.lunar}，${c0.yearGz}年',
    '八字：${bz.pillarsText(bz.baziPillars(c0).take(3).toList())}（年月日三柱；時柱未知）',
    '生年四化：${[for (final s in u.sihua) '${s.$2}化${s.$1}'].join('、')}',
    '',
    '【不論哪個時辰都落在同一地支的星曜】（落在哪個宮名要看時辰）',
    for (final e in u.fixedStars.entries) '${zw.zhiChars[e.key]}宮：${e.value.join('、')}',
    '',
    '【生年四化落在哪一宮】（括號內為 12 個時辰中有幾個）',
    for (final s in u.sihua) '${s.$2}化${s.$1}：${tallyText(s.$3)}',
    '',
    '【各宮主星的可能】（括號內為 12 個時辰中有幾個）',
    for (final p in u.palaces) '${zw.pn(p.$1)}：${tallyText(p.$2)}',
    '',
    '（出生時辰不詳：以上是子時到亥時 12 張盤的比較，每個時辰機率相同。請只依不論時辰都成立的部分與各宮分布回答，'
        '不要假定特定時辰；需要確定時辰時，建議用人生事件定盤。）',
  ];
  return zw.PalaceNaming.text(lines.join('\n'));
}
