/// 個人事件日誌與年度回顧：彙整長期事件紀錄，並於年底將 12 流月四化／疊宮引動
/// 與實際發生事件並列對照，計算整體應驗率。
library;

import 'yindong.dart' as yd;
import 'ziwei.dart' as zw;

const Map<String, String> eventTopics = {
  '感情': '夫妻',
  '工作': '官祿',
  '財務': '財帛',
  '不動產': '田宅',
  '健康': '疾厄',
  '遷移': '遷移',
  '父母': '父母',
  '子女': '子女',
  '手足': '兄弟',
  '人際': '交友',
  '心靈': '福德',
  '本命': '命宮',
};

class MonthTrigger {
  const MonthTrigger({
    required this.month,
    required this.label,
    required this.mingPalaceName,
    required this.luStar,
    required this.luPalace,
    required this.jiStar,
    required this.jiPalace,
    required this.luTriggered,
    required this.jiTriggered,
  });

  final int month;
  final String label;
  final String mingPalaceName;
  final String luStar;
  final String luPalace;
  final String jiStar;
  final String jiPalace;
  final List<String> luTriggered; // 流月化祿直接落入或沖照的本命宮名
  final List<String> jiTriggered; // 流月化忌直接落入或沖照的本命宮名
}

class EventMatchResult {
  const EventMatchResult({
    required this.event,
    required this.matchedMonth,
    required this.matchedYear,
    required this.reasons,
  });

  final Map<String, dynamic> event;
  final bool matchedMonth;
  final bool matchedYear;
  final List<String> reasons;

  bool get isMatched => matchedMonth || matchedYear;
}

class MonthReviewRow {
  const MonthReviewRow({
    required this.trigger,
    required this.events,
  });

  final MonthTrigger trigger;
  final List<EventMatchResult> events;
}

class AnnualReviewSummary {
  const AnnualReviewSummary({
    required this.year,
    required this.age,
    required this.decadeName,
    required this.annualMingName,
    required this.annualLuPalace,
    required this.annualJiPalace,
    required this.months,
    required this.unscheduledEvents,
    required this.verifiedCount,
    required this.hitCount,
    required this.ruleAlignedCount,
  });

  final int year;
  final int age;
  final String decadeName;
  final String annualMingName;
  final String annualLuPalace;
  final String annualJiPalace;
  final List<MonthReviewRow> months;
  final List<EventMatchResult> unscheduledEvents;
  final int verifiedCount; // 人工標記「應驗／部分應驗／未應驗」的總數
  final int hitCount; // 其中「應驗／部分應驗」數
  final int ruleAlignedCount; // 事件與流月或流年判斷式吻合數

  double? get hitRate => verifiedCount == 0 ? null : hitCount / verifiedCount;
}

String _palaceOfStar(zw.Chart chart, String star) {
  for (final p in chart.palaces) {
    if (p.stars.contains(star)) return p.name;
  }
  return '';
}

int _indexOfStar(zw.Chart chart, String star) {
  for (final p in chart.palaces) {
    if (p.stars.contains(star)) return p.index;
  }
  return -1;
}

EventMatchResult evaluateEventMatch(
  zw.Chart chart,
  int year,
  Map<String, dynamic> event,
  Map<int, MonthTrigger> monthTriggers,
) {
  final palace = (event['palace'] ?? '').toString();
  final dir = (event['direction'] ?? '吉').toString();
  final m = event['month'];
  final reasons = <String>[];

  var matchedMonth = false;
  if (m is int && monthTriggers.containsKey(m)) {
    final mt = monthTriggers[m]!;
    if (dir == '吉' && mt.luTriggered.contains(palace)) {
      matchedMonth = true;
      reasons.add('農曆$m月流月化祿（${mt.luStar}）引動${zw.pn(palace)}');
    } else if (dir == '凶' && mt.jiTriggered.contains(palace)) {
      matchedMonth = true;
      reasons.add('農曆$m月流月化忌（${mt.jiStar}）沖引${zw.pn(palace)}');
    }
    if (mt.mingPalaceName == palace) {
      matchedMonth = true;
      reasons.add('流月命宮踏入${zw.pn(palace)}');
    }
  }

  final tc = yd.topicCheck(chart, year, palace, dir);
  final matchedYear = tc.score >= 2;
  if (matchedYear) {
    reasons.add('流年三代判斷式 ${tc.score}/4 項符合（${tc.rules.where((r) => r.ok).map((r) => r.rule).take(2).join('、')}）');
  }

  return EventMatchResult(
    event: event,
    matchedMonth: matchedMonth,
    matchedYear: matchedYear,
    reasons: reasons,
  );
}

AnnualReviewSummary buildAnnualReview(
  zw.Chart chart,
  int year,
  List<Map<String, dynamic>> allEvents,
) {
  final ov = zw.overlay(chart, year);
  final yearEvents = [
    for (final e in allEvents)
      if (e['year'] == year) e,
  ];

  final triggers = <int, MonthTrigger>{};
  for (var m = 1; m <= 12; m++) {
    final mp = zw.monthPeriod(chart, year, m);
    final luStar = mp.sihuaMap['祿'] ?? '';
    final jiStar = mp.sihuaMap['忌'] ?? '';
    final luIdx = _indexOfStar(chart, luStar);
    final jiIdx = _indexOfStar(chart, jiStar);
    // 流月化祿以本宮／對宮與三合觸動最直接；流月化忌以本宮與對宮（沖）為主
    final luTrig = luIdx < 0
        ? const <String>[]
        : [
            chart.palaces[luIdx].name,
            chart.palaces[zw.opposite(luIdx)].name,
            for (final k in zw.sanhe(luIdx)) chart.palaces[k].name,
          ];
    final jiTrig = jiIdx < 0
        ? const <String>[]
        : [chart.palaces[jiIdx].name, chart.palaces[zw.opposite(jiIdx)].name];

    triggers[m] = MonthTrigger(
      month: m,
      label: mp.label,
      mingPalaceName: chart.palaces[mp.mingIndex].name,
      luStar: luStar,
      luPalace: _palaceOfStar(chart, luStar),
      jiStar: jiStar,
      jiPalace: _palaceOfStar(chart, jiStar),
      luTriggered: luTrig.toSet().toList(),
      jiTriggered: jiTrig.toSet().toList(),
    );
  }

  final byMonth = <int, List<EventMatchResult>>{
    for (var m = 1; m <= 12; m++) m: [],
  };
  final unscheduled = <EventMatchResult>[];
  var verifiedCount = 0;
  var hitCount = 0;
  var ruleAlignedCount = 0;

  for (final e in yearEvents) {
    final res = evaluateEventMatch(chart, year, e, triggers);
    if (res.isMatched) ruleAlignedCount++;
    final out = (e['outcome'] ?? '').toString();
    if (out == '應驗' || out == '部分應驗' || out == '未應驗') {
      verifiedCount++;
      if (out == '應驗' || out == '部分應驗') hitCount++;
    }
    final m = e['month'];
    if (m is int && m >= 1 && m <= 12) {
      byMonth[m]!.add(res);
    } else {
      unscheduled.add(res);
    }
  }

  final annLuStar = ov.annual.sihuaMap['祿'] ?? '';
  final annJiStar = ov.annual.sihuaMap['忌'] ?? '';

  return AnnualReviewSummary(
    year: year,
    age: ov.age,
    decadeName: ov.decade.names[ov.decade.mingIndex] ??
        chart.palaces[ov.decade.mingIndex].name,
    annualMingName: chart.palaces[ov.annual.mingIndex].name,
    annualLuPalace: '${_palaceOfStar(chart, annLuStar)}（$annLuStar）',
    annualJiPalace: '${_palaceOfStar(chart, annJiStar)}（$annJiStar）',
    months: [
      for (var m = 1; m <= 12; m++)
        MonthReviewRow(trigger: triggers[m]!, events: byMonth[m]!),
    ],
    unscheduledEvents: unscheduled,
    verifiedCount: verifiedCount,
    hitCount: hitCount,
    ruleAlignedCount: ruleAlignedCount,
  );
}

/// 依事件年份與月份篩選命主或全部紀錄
List<Map<String, dynamic>> filterEvents(
  List<Map<String, dynamic>> events, {
  String? owner,
  int? year,
  String? direction,
  String? query,
}) {
  final q = (query ?? '').trim();
  return [
    for (final e in events)
      if ((owner == null || e['profile'] == owner) &&
          (year == null || e['year'] == year) &&
          (direction == null || e['direction'] == direction) &&
          (q.isEmpty ||
              (e['title'] ?? '').toString().contains(q) ||
              (e['notes'] ?? '').toString().contains(q) ||
              (e['palace'] ?? '').toString().contains(q)))
        e,
  ]..sort((a, b) {
      final yc = ((b['year'] as int?) ?? 0).compareTo((a['year'] as int?) ?? 0);
      if (yc != 0) return yc;
      return ((b['month'] as int?) ?? 0).compareTo((a['month'] as int?) ?? 0);
    });
}
