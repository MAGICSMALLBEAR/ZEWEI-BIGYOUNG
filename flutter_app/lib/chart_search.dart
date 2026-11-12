/// 反查尋盤器：指定星曜落宮、生年四化、格局等條件，反向找出符合的出生日期與時辰。
///
/// 純 Dart（不依賴 Flutter），可在 Isolate 中執行。逐日掃描公曆，農曆由當年各月起訖
/// 直接查表（與 toLunar 同一算法），同一組「年干支＋排盤月＋農曆日＋時辰＋性別」只排一次盤。
library;

import 'patterns.dart' as pt;
import 'ziwei.dart' as zw;

/// 一個搜尋條件；全部條件同時成立才算命中
class SearchCriterion {
  const SearchCriterion({
    required this.type,
    this.star,
    this.palace,
    this.zhi,
    this.hua,
    this.patternId,
    this.value,
  });

  /// starPalace 星曜落某宮名／starZhi 星曜在某地支／hua 生年四化／
  /// pattern 格局／shen 身宮落某宮／bureau 五行局／empty 某宮為空宮
  final String type;
  final String? star;
  final String? palace; // 宮名，例：命宮、夫妻
  final int? zhi; // 地支序，子＝0
  final String? hua; // 祿權科忌
  final String? patternId;
  final String? value; // 五行局名

  static const types = {
    'starPalace': '星曜落宮',
    'starZhi': '星曜在地支',
    'hua': '生年四化',
    'pattern': '格局',
    'shen': '身宮落宮',
    'bureau': '五行局',
    'empty': '空宮',
  };

  /// 條件說明（顯示用，宮名依設定）
  String label([Map<String, String> patternNames = const {}]) {
    final palace = this.palace == null ? null : zw.pn(this.palace!);
    return switch (type) {
        'starPalace' => '$star 在$palace',
        'starZhi' => '$star 在${zw.zhiChars[zhi!]}宮',
        'hua' => '${star ?? '任一星'}化$hua${palace == null ? '' : '坐$palace'}',
        'pattern' =>
          '${patternNames[patternId] ?? patternId}${palace == null ? '' : '在$palace'}',
        'shen' => '身宮在$palace',
        'bureau' => '$value',
        'empty' => '$palace空宮',
        _ => type,
      };
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        if (star != null) 'star': star,
        if (palace != null) 'palace': palace,
        if (zhi != null) 'zhi': zhi,
        if (hua != null) 'hua': hua,
        if (patternId != null) 'patternId': patternId,
        if (value != null) 'value': value,
      };

  factory SearchCriterion.fromJson(Map<String, dynamic> j) => SearchCriterion(
        type: j['type'] as String,
        star: j['star'] as String?,
        palace: j['palace'] as String?,
        zhi: j['zhi'] as int?,
        hua: j['hua'] as String?,
        patternId: j['patternId'] as String?,
        value: j['value'] as String?,
      );
}

class SearchQuery {
  const SearchQuery({
    required this.criteria,
    this.fromYear = 1920,
    this.toYear = 2040,
    this.gender = '男',
    this.limit = 500,
    this.school = const zw.School(),
    this.patterns,
  });
  final List<SearchCriterion> criteria;
  final int fromYear, toYear;
  final String gender;
  final int limit;
  final zw.School school;
  final Map<String, dynamic>? patterns; // assets/patterns.json，格局條件需要
}

class SearchHit {
  const SearchHit(this.y, this.m, this.d, this.hourZhi, this.lunar);
  final int y, m, d, hourZhi;
  final zw.LunarDate lunar;

  /// 代表時刻（時辰中間）：子時取 00:30，其餘取起點後 30 分
  int get hour => hourZhi == 0 ? 0 : hourZhi * 2 - 1;
  int get minute => 30;

  String get dateText =>
      '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

  String get hourText {
    if (hourZhi == 0) return '子時（23–01）';
    final s = hourZhi * 2 - 1;
    return '${zw.zhiChars[hourZhi]}時（${s.toString().padLeft(2, '0')}–${(s + 2).toString().padLeft(2, '0')}）';
  }
}

class SearchResult {
  const SearchResult(this.hits, this.truncated, this.scannedDays);
  final List<SearchHit> hits;
  final bool truncated;
  final int scannedDays;
}

/// 單一條件判斷
bool matchCriterion(SearchCriterion c, zw.Chart chart, pt.PatternMatcher? matcher,
    pt.Board? board) {
  int? palaceIdx(String? name) {
    if (name == null) return null;
    for (final p in chart.palaces) {
      if (p.name == name) return p.index;
    }
    return null;
  }

  int? starIdx(String s) {
    for (final p in chart.palaces) {
      if (p.stars.contains(s)) return p.index;
    }
    return null;
  }

  switch (c.type) {
    case 'starPalace':
      final i = starIdx(c.star!);
      return i != null && chart.palaces[i].name == c.palace;
    case 'starZhi':
      return starIdx(c.star!) == c.zhi;
    case 'hua':
      final want = palaceIdx(c.palace);
      for (final p in chart.palaces) {
        if (want != null && p.index != want) continue;
        for (final e in p.sihuaMarks.entries) {
          if (e.value == c.hua && (c.star == null || e.key == c.star)) return true;
        }
      }
      return false;
    case 'pattern':
      if (matcher == null || board == null) return false;
      final pats = (matcher.data['patterns'] as List).cast<Map<String, dynamic>>();
      final pat = pats.firstWhere((p) => p['id'] == c.patternId, orElse: () => {});
      if (pat.isEmpty) return false;
      final names = [for (final p in chart.palaces) p.name];
      final hits = matcher.match(pat, board, names);
      final want = palaceIdx(c.palace);
      return want == null ? hits.isNotEmpty : hits.contains(want);
    case 'shen':
      return chart.shen.name == c.palace;
    case 'bureau':
      return chart.bureau == c.value;
    case 'empty':
      final i = palaceIdx(c.palace);
      return i != null && chart.palaces[i].isEmptyOfMain;
  }
  return false;
}

bool matchAll(List<SearchCriterion> cs, zw.Chart chart, pt.PatternMatcher? matcher) {
  final needBoard = cs.any((c) => c.type == 'pattern');
  final board = needBoard ? pt.boardOf(chart) : null;
  return cs.every((c) => matchCriterion(c, chart, matcher, board));
}

/// 各年農曆月份（起訖為當地午夜的儒略日），依起點排序、去重
List<zw.LunarMonth> _monthsCovering(int fromYear, int toYear) {
  final seen = <int>{};
  final out = <zw.LunarMonth>[];
  for (var y = fromYear - 1; y <= toYear + 1; y++) {
    for (final mo in zw.labeledMonths(y)) {
      if (seen.add((mo.start * 10).round())) out.add(mo);
    }
  }
  out.sort((a, b) => a.start.compareTo(b.start));
  return out;
}

/// 執行搜尋。onProgress 回報已掃描年份（可為 null）。
SearchResult runSearch(SearchQuery q, {void Function(int year)? onProgress}) {
  final matcher = q.patterns == null ? null : pt.PatternMatcher(q.patterns!);
  final months = _monthsCovering(q.fromYear, q.toYear);
  final cache = <int, List<bool>>{}; // key → 12 時辰是否命中
  final hits = <SearchHit>[];
  var mi = 0, scanned = 0, lastYear = -1;
  var day = DateTime.utc(q.fromYear, 1, 1);
  final end = DateTime.utc(q.toYear, 12, 31);
  while (!day.isAfter(end)) {
    if (day.year != lastYear) {
      lastYear = day.year;
      onProgress?.call(lastYear);
    }
    final jd = zw.jdFromYmd(day.year, day.month, day.day, 12) - 0.5;
    while (mi < months.length && months[mi].end <= jd) {
      mi++;
    }
    final mo = months[mi];
    final lunar = zw.LunarDate(mo.year, mo.month, (jd - mo.start).round() + 1, mo.leap);
    final effMonth = zw.effectiveMonth(lunar.month, lunar.isLeap, lunar.day, q.school.leap);
    final yearIdx = (lunar.year - 4) % 60;
    final key = (yearIdx * 13 + effMonth) * 31 + lunar.day;
    final flags = cache.putIfAbsent(key, () {
      return [
        for (var hz = 0; hz < 12; hz++)
          matchAll(
              q.criteria,
              zw.chartFromLunar(day.year, day.month, day.day, hz == 0 ? 0 : hz * 2 - 1,
                  30, q.gender, lunar,
                  school: q.school),
              matcher),
      ];
    });
    for (var hz = 0; hz < 12; hz++) {
      if (flags[hz]) {
        hits.add(SearchHit(day.year, day.month, day.day, hz, lunar));
        if (hits.length >= q.limit) {
          return SearchResult(hits, true, scanned + 1);
        }
      }
    }
    scanned++;
    day = day.add(const Duration(days: 1));
  }
  return SearchResult(hits, false, scanned);
}
