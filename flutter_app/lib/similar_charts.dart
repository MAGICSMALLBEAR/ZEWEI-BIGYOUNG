/// 相似命盤比對：從命盤庫搜尋相同命宮主星、同格局或同大限走向的命盤，並交叉對照經歷／事件日誌。
library;

import 'patterns.dart' as pt;
import 'ziwei.dart' as zw;

/// 安全解析一筆命盤紀錄並排出 [zw.Chart]；格式不完整時回傳 null。
zw.Chart? chartFromRecord(
  Map<String, dynamic> rec, {
  zw.School fallbackSchool = const zw.School(),
}) {
  final dateStr = (rec['date'] ?? '').toString().trim();
  final timeStr = (rec['time'] ?? '').toString().trim();
  final gender = (rec['gender'] ?? '').toString().trim();
  if (dateStr.isEmpty || timeStr.isEmpty || gender.isEmpty) return null;

  DateTime? d;
  try {
    d = DateTime.parse(dateStr);
  } catch (_) {
    return null;
  }
  final tParts = timeStr.split(':');
  if (tParts.length < 2) return null;
  final h = int.tryParse(tParts[0]);
  final mi = int.tryParse(tParts[1]);
  if (h == null || mi == null) return null;

  final twin = rec['twinOrder'] is int
      ? rec['twinOrder'] as int
      : (rec['twin'] is int ? rec['twin'] as int : 1);
  final school = rec['school'] is Map
      ? zw.School.fromJson(Map<String, dynamic>.from(rec['school'] as Map))
      : fallbackSchool;
  try {
    return zw.chartFromSolar(
      d.year,
      d.month,
      d.day,
      h,
      mi,
      gender,
      school: school,
      twinOrder: twin,
    );
  } catch (_) {
    return null;
  }
}

List<String> _mingMainStars(zw.Chart chart) {
  final own = chart.palaces[chart.mingIndex].stars
      .where(zw.mainStars.contains)
      .toList();
  if (own.isNotEmpty) return own;
  return zw.borrowedStars(chart, chart.mingIndex)
      .where(zw.mainStars.contains)
      .toList();
}

String _recordLabel(Map<String, dynamic> rec) {
  final name = (rec['name'] ?? '').toString().trim();
  final cat = (rec['category'] ?? '').toString().trim();
  final date = (rec['date'] ?? '').toString().trim();
  final gender = (rec['gender'] ?? '').toString().trim();
  final head = name.isNotEmpty ? name : '$date（$gender）';
  return cat.isNotEmpty ? '$head · $cat' : head;
}

bool _sameSet(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  final sa = a.toSet();
  return b.every(sa.contains);
}

List<Map<String, dynamic>> _eventsForRecord(
  Map<String, dynamic> rec,
  List<Map<String, dynamic>> allEvents,
) {
  final keys = <String>{
    if ((rec['id'] ?? '').toString().isNotEmpty) rec['id'].toString(),
    '${rec['date'] ?? ''}|${rec['time'] ?? ''}|${rec['gender'] ?? ''}',
    '${rec['date'] ?? ''}|${rec['time'] ?? ''}|${rec['gender'] ?? ''}|${rec['place'] ?? ''}',
  }..removeWhere((k) => k == '||' || k == '|||');
  final out = [
    for (final e in allEvents)
      if (keys.contains((e['profile'] ?? '').toString()))
        Map<String, dynamic>.from(e),
  ];
  out.sort((a, b) {
    final ya = (a['year'] as num?)?.toInt() ?? 0;
    final yb = (b['year'] as num?)?.toInt() ?? 0;
    if (yb != ya) return yb.compareTo(ya);
    final ma = (a['month'] as num?)?.toInt() ?? 0;
    final mb = (b['month'] as num?)?.toInt() ?? 0;
    return mb.compareTo(ma);
  });
  return out;
}

class SimilarChartMatch {
  const SimilarChartMatch({
    required this.record,
    required this.label,
    required this.chart,
    required this.score,
    required this.mingStars,
    required this.sharedMingStars,
    required this.exactMingStars,
    required this.sameMingZhi,
    required this.sharedPatterns,
    required this.sameDayunDir,
    required this.sameDayunFlow,
    required this.sameBureau,
    required this.sameShen,
    required this.reasons,
    required this.events,
  });

  final Map<String, dynamic> record;
  final String label;
  final zw.Chart chart;
  final int score;
  final List<String> mingStars;
  final List<String> sharedMingStars;
  final bool exactMingStars;
  final bool sameMingZhi;
  final List<String> sharedPatterns;
  final bool sameDayunDir;
  final bool sameDayunFlow;
  final bool sameBureau;
  final bool sameShen;
  final List<String> reasons;
  final List<Map<String, dynamic>> events;

  bool get hasMainStarMatch => sharedMingStars.isNotEmpty;
  bool get hasPatternMatch => sharedPatterns.isNotEmpty;
}

/// 以 [base] 為主盤，比對 [records] 裡的其他命盤，依命宮主星、格局、大限走向等計算相似度。
List<SimilarChartMatch> compareSimilarCharts(
  zw.Chart base,
  List<Map<String, dynamic>> records, {
  Map<String, dynamic>? patterns,
  List<Map<String, dynamic>> events = const [],
  String? excludeIdentity,
  zw.School? fallbackSchool,
  bool requireMatch = true,
}) {
  final baseMingStars = _mingMainStars(base);
  final baseMingSet = baseMingStars.toSet();
  final basePatterns = patterns == null
      ? const <String>{}
      : pt.findPatterns(base, patterns).map((h) => h.name).toSet();
  final baseShen = base.palaces[base.shenIndex].name;
  final school = fallbackSchool ?? base.school;

  final seenKeys = <String>{};
  final matches = <SimilarChartMatch>[];

  for (final rec in records) {
    final coreKey =
        '${rec['date'] ?? ''}|${rec['time'] ?? ''}|${rec['gender'] ?? ''}';
    final recId = (rec['id'] ?? coreKey).toString();
    if (excludeIdentity != null &&
        (recId == excludeIdentity || coreKey == excludeIdentity)) {
      continue;
    }
    if (!seenKeys.add('$coreKey|${rec['twinOrder'] ?? rec['twin'] ?? 1}')) {
      continue;
    }

    final other = chartFromRecord(rec, fallbackSchool: school);
    if (other == null) continue;

    final otherMingStars = _mingMainStars(other);
    final sharedMing =
        otherMingStars.where(baseMingSet.contains).toSet().toList();
    final exactMing = _sameSet(baseMingStars, otherMingStars);
    final sameMingZhi = other.mingIndex == base.mingIndex;
    final sameDayunDir = other.dayunDirection == base.dayunDirection;
    final sameDayunFlow = sameDayunDir && sameMingZhi;
    final sameBureau = other.bureau == base.bureau;
    final sameShen = other.palaces[other.shenIndex].name == baseShen;

    final otherPatterns = patterns == null
        ? const <String>{}
        : pt.findPatterns(other, patterns).map((h) => h.name).toSet();
    final sharedPat =
        otherPatterns.where(basePatterns.contains).toList()..sort();

    if (requireMatch &&
        sharedMing.isEmpty &&
        sharedPat.isEmpty &&
        !sameDayunFlow &&
        !sameMingZhi) {
      continue;
    }

    var score = 0;
    final reasons = <String>[];

    if (exactMing && baseMingStars.isNotEmpty) {
      score += 40;
      reasons.add('同命宮主星：${otherMingStars.join('、')}');
    } else if (sharedMing.isNotEmpty) {
      final pts = (sharedMing.length * 20).clamp(0, 32);
      score += pts;
      reasons.add('共見命宮主星：${sharedMing.join('、')}');
    }

    if (sameMingZhi) {
      score += 12;
      reasons.add('同立命${zw.zhiChars[other.mingIndex]}宮');
    }

    if (sameDayunFlow) {
      score += 16;
      reasons.add(
          '大限宮序同向（${other.dayunDirection == 1 ? '順行' : '逆行'}自${zw.zhiChars[other.mingIndex]}起）');
    } else if (sameDayunDir) {
      score += 6;
      reasons.add('大限同為${other.dayunDirection == 1 ? '順行' : '逆行'}');
    }

    if (sharedPat.isNotEmpty) {
      final denom = basePatterns.length > otherPatterns.length
          ? basePatterns.length
          : otherPatterns.length;
      final ratioPts = denom > 0
          ? ((sharedPat.length / denom) * 20).round()
          : 0;
      final rawPts =
          ratioPts > sharedPat.length * 6 ? ratioPts : sharedPat.length * 6;
      final pts = rawPts.clamp(0, 22);
      score += pts;
      reasons.add(
          '同格局 ${sharedPat.length} 條（${sharedPat.take(3).join('、')}${sharedPat.length > 3 ? '…' : ''}）');
    }

    if (sameBureau) {
      score += 5;
      reasons.add('同為${other.bureau}');
    }
    if (sameShen) {
      score += 5;
      reasons.add('同身宮在${zw.pn(baseShen)}');
    }

    final finalScore = score.clamp(0, 100);
    if (finalScore == 0) continue;

    matches.add(SimilarChartMatch(
      record: rec,
      label: _recordLabel(rec),
      chart: other,
      score: finalScore,
      mingStars: otherMingStars,
      sharedMingStars: sharedMing,
      exactMingStars: exactMing,
      sameMingZhi: sameMingZhi,
      sharedPatterns: sharedPat,
      sameDayunDir: sameDayunDir,
      sameDayunFlow: sameDayunFlow,
      sameBureau: sameBureau,
      sameShen: sameShen,
      reasons: reasons,
      events: _eventsForRecord(rec, events),
    ));
  }

  matches.sort((a, b) => b.score.compareTo(a.score));
  return matches;
}
