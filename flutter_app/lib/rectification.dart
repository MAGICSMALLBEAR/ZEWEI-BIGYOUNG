import 'ziwei.dart' as zw;
import 'yindong.dart' as yd;
import 'dart:isolate';

// 在頂層建立工作函式，只傳 JSON 資料，避免閉包意外攜帶 Widget／Future 到 isolate。
Future<List<RectifyCandidate>> scheduleRectification(
        Map<String, dynamic> input) =>
    Isolate.run(() => compareBirthHours(
        input['year'] as int,
        input['month'] as int,
        input['day'] as int,
        input['gender'] as String,
        zw.School.fromJson(Map<String, dynamic>.from(input['school'] as Map)),
        (input['events'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()));

class RectifyEvidence {
  RectifyEvidence(this.event, this.rules);
  final Map<String, dynamic> event;
  final List<yd.Rule> rules;
  int get score => rules.where((r) => r.ok).length;
}

class RectifyCandidate {
  RectifyCandidate(this.hour, this.label, this.chart, this.evidence);
  final int hour;
  final String label;
  final zw.Chart chart;
  final List<RectifyEvidence> evidence;
  int get score => evidence.fold(0, (n, e) => n + e.score);
  int get total => evidence.fold(0, (n, e) => n + e.rules.length);
}

List<RectifyCandidate> compareBirthHours(int y, int m, int d, String gender,
    zw.School school, List<Map<String, dynamic>> events) {
  final result = <RectifyCandidate>[];
  for (final hour in [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 23]) {
    final chart = zw.chartFromSolar(y, m, d, hour, 30, gender, school: school);
    final evidence = <RectifyEvidence>[];
    for (final e in events) {
      final year = e['year'];
      if (year is! int || year < y || year > 2100) {
        throw ArgumentError('事件年份必須介於出生年與 2100');
      }
      final topic = zw.palaceName(e['palace'] as String);
      final direction = e['direction'];
      if (!['吉', '凶'].contains(direction)) throw ArgumentError('事件方向不正確');
      evidence.add(RectifyEvidence(
          e, yd.topicCheck(chart, year, topic, direction as String).rules));
    }
    result.add(RectifyCandidate(
        hour,
        hour == 0
            ? '子時（早子）'
            : hour == 23
                ? '子時（晚子）'
                : '${zw.zhiChars[zw.hourZhi(hour)]}時',
        chart,
        evidence));
  }
  result.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c == 0 ? a.hour.compareTo(b.hour) : c;
  });
  return result;
}
