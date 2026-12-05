/// 事件回驗閉環（F7）：拿事件日誌裡真實發生過的事，反查「事件那一年」各條規則有沒有在事件宮位成立，
/// 累積成每條規則、每位老師的命中率；並和同一宮位在前後 10 年的成立比例（基準率）比較，
/// 避免「規則本來就幾乎年年成立」被誤當成說中。
///
/// 規則：
/// - 大耕三代論的四條判斷式（yindong.dart topicCheck；徵兆的量化是本專案規則）與「四項中至少兩項」
/// - 流月祿忌／流月命宮引動（event_log.dart 年度回顧同一套；只算有填月份的事件，基準為同年其他 11 個月）
/// - 流年新成立的格局（yearOverview.newPatterns）：格局所在宮落在事件宮的三方四正、吉凶與事件同向才算；
///   老師依 patterns.json 的出處（簡少年、吳明光、傳統古籍）
///
/// 與 mobile/rule_hits.js 逐條對應，由 app/fixtures/rule_hits.json 對跑（tool/export_rule_hits.dart 產生）。
library;

import 'event_log.dart' as el;
import 'patterns.dart';
import 'yindong.dart' as yd;
import 'ziwei.dart' as zw;

/// 前後各看幾年當基準
const int ruleBaseWindow = 10;

/// 樣本少於這個數只列筆數、不列比例（和占卦應驗統計一致）
const int ruleMinSample = 5;

const List<String> ruleTeacherOrder = ['大耕', '簡少年', '吳明光', '傳統古籍', '本專案'];

const Map<String, String> _topicRuleIds = {
  '0': 'sandai',
  '1': 'ming_step',
  '2': 'annual_hua',
  '3': 'zai',
};

const Map<String, String> ruleLabels = {
  'sandai': '三代論：本命、大限、流年的事件宮都見跡象',
  'ming_step': '流年命宮踩到大限的事件宮',
  'annual_hua': '流年四化引動事件宮線',
  'zai': '引動災宮（凶）／祿宮（吉）',
  'topic2': '判斷式四項中至少兩項成立',
  'month': '流月祿忌或流月命宮引動事件宮（有填月份的事件）',
};

/// 一筆可回驗的事件：年份、事件宮（本命宮名）、吉凶
class RuleEvent {
  RuleEvent(this.id, this.profile, this.year, this.month, this.palace, this.direction, this.title);
  final String id, profile, palace, direction, title;
  final int year;
  final int? month;
}

class _RuleDef {
  _RuleDef(this.id, this.label, this.teacher, this.group, this.kind);
  final String id, label, teacher, group;
  final String? kind; // 格局規則：只對同吉凶的事件適用
}

double _r4(double x) => (x * 10000).round() / 10000;

String _palaceOrEmpty(String raw) {
  try {
    return zw.palaceName(raw);
  } on ArgumentError {
    return '';
  }
}

/// 事件日誌（Map）→ 可回驗事件；缺年份、事件宮或吉凶不明的略過，原因放 skipped
(List<RuleEvent>, List<Map<String, String>>) ruleEventsOf(List<Map<String, dynamic>> raw) {
  final out = <RuleEvent>[];
  final skipped = <Map<String, String>>[];
  for (final e in raw) {
    final id = (e['id'] ?? '').toString();
    final year = e['year'];
    final palace = _palaceOrEmpty((e['palace'] ?? '').toString());
    final dir = (e['direction'] ?? '吉').toString();
    final m = e['month'];
    if (year is! int) {
      skipped.add({'id': id, 'reason': '沒有年份'});
    } else if (!zw.palaceNames.contains(palace)) {
      skipped.add({'id': id, 'reason': '沒有事件宮'});
    } else if (dir != '吉' && dir != '凶') {
      skipped.add({'id': id, 'reason': '吉凶未標'});
    } else {
      out.add(RuleEvent(id, (e['profile'] ?? '').toString(), year, m is int && m >= 1 && m <= 12 ? m : null,
          palace, dir, (e['title'] ?? '').toString()));
    }
  }
  return (out, skipped);
}

/// 一張盤的規則計算（逐年快取）
class _ChartRules {
  _ChartRules(this.chart, this.patData);
  final zw.Chart chart;
  final Map<String, dynamic>? patData;
  final _topic = <String, yd.TopicCheck>{};
  final _patterns = <int, List<PatternHit>>{};
  final _months = <int, List<el.MonthTrigger>>{};

  bool yearOk(int y) => y >= chart.birthY && y >= 1600 && y <= 2600;

  int indexOf(String palace) => chart.palaces.firstWhere((p) => p.name == palace).index;

  yd.TopicCheck topic(int year, String palace, String dir) =>
      _topic.putIfAbsent('$year|$palace|$dir', () => yd.topicCheck(chart, year, palace, dir));

  List<PatternHit> patterns(int year) => _patterns.putIfAbsent(
      year, () => patData == null ? const [] : yd.yearOverview(chart, year, patData).newPatterns);

  List<el.MonthTrigger> months(int year) => _months.putIfAbsent(
      year, () => [for (final r in el.buildAnnualReview(chart, year, const []).months) r.trigger]);

  /// 事件宮的三方四正（本宮、對宮、三合兩宮）
  Set<int> szz(int i) => {i, zw.opposite(i), ...zw.sanhe(i)};

  /// 這一年（流月規則給月份）在事件宮、事件方向下成立的規則 id
  Set<String> fired(int year, int? month, String palace, String dir) {
    final out = <String>{};
    final tc = topic(year, palace, dir);
    for (var k = 0; k < tc.rules.length && k < 4; k++) {
      if (tc.rules[k].ok) out.add(_topicRuleIds['$k']!);
    }
    if (tc.score >= 2) out.add('topic2');
    if (month != null) {
      final mt = months(year)[month - 1];
      if ((dir == '吉' && mt.luTriggered.contains(palace)) ||
          (dir == '凶' && mt.jiTriggered.contains(palace)) ||
          mt.mingPalaceName == palace) {
        out.add('month');
      }
    }
    final around = szz(indexOf(palace));
    for (final h in patterns(year)) {
      if (h.kind == dir && around.contains(h.index)) out.add('pattern:${h.id}');
    }
    return out;
  }
}

String _patternTeacher(Map<String, dynamic>? source) {
  final t = (source?['teacher'] ?? '').toString();
  return ruleTeacherOrder.contains(t) ? t : '傳統古籍';
}

/// 規則命中率報告。chartOf：事件的 profile → 命盤（沒有就略過該筆）；patData：assets/patterns.json
Map<String, dynamic> ruleHitsReport(
  List<Map<String, dynamic>> rawEvents,
  zw.Chart? Function(String profile) chartOf, {
  Map<String, dynamic>? patData,
  int window = ruleBaseWindow,
}) {
  final (events, skipped) = ruleEventsOf(rawEvents);
  final engines = <String, _ChartRules?>{};
  final defs = <String, _RuleDef>{
    for (final id in ['sandai', 'ming_step', 'annual_hua', 'zai', 'topic2'])
      id: _RuleDef(id, ruleLabels[id]!, '大耕', '三代論', null),
    'month': _RuleDef('month', ruleLabels['month']!, '本專案', '流月', null),
  };
  final patternById = <String, Map<String, dynamic>>{
    for (final p in ((patData?['patterns'] as List?) ?? const []))
      (p as Map)['id'] as String: Map<String, dynamic>.from(p),
  };

  // 每筆事件：當年成立的規則、基準年逐年成立的規則
  final rows = <Map<String, dynamic>>[];
  final perEvent = <(RuleEvent, Set<String>, List<Set<String>>)>[];
  for (final ev in events) {
    final eng = engines.putIfAbsent(ev.profile, () {
      final c = chartOf(ev.profile);
      return c == null ? null : _ChartRules(c, patData);
    });
    if (eng == null) {
      skipped.add({'id': ev.id, 'reason': '找不到命盤'});
      continue;
    }
    if (!eng.yearOk(ev.year)) {
      skipped.add({'id': ev.id, 'reason': '年份早於出生或超出 1600–2600'});
      continue;
    }
    final hit = eng.fired(ev.year, ev.month, ev.palace, ev.direction);
    final base = <Set<String>>[];
    if (ev.month != null) {
      // 流月基準：同年其他月份（只看流月規則）
      for (var m = 1; m <= 12; m++) {
        if (m != ev.month) base.add(eng.fired(ev.year, m, ev.palace, ev.direction).intersection({'month'}));
      }
    }
    final yearBase = <Set<String>>[
      for (var y = ev.year - window; y <= ev.year + window; y++)
        if (y != ev.year && eng.yearOk(y)) eng.fired(y, null, ev.palace, ev.direction),
    ];
    for (final id in [...hit, for (final s in yearBase) ...s]) {
      if (id.startsWith('pattern:') && !defs.containsKey(id)) {
        final p = patternById[id.substring(8)];
        defs[id] = _RuleDef(id, '流年新成立「${p?['name'] ?? id.substring(8)}」（落在事件宮三方四正）',
            _patternTeacher(p?['source'] as Map<String, dynamic>?), '格局', p?['kind'] as String?);
      }
    }
    perEvent.add((ev, hit, [...yearBase, ...base]));
    rows.add({
      'id': ev.id,
      'profile': ev.profile,
      'title': ev.title,
      'year': ev.year,
      'month': ev.month,
      'palace': ev.palace,
      'direction': ev.direction,
      'fired': hit.toList()..sort(),
    });
  }

  bool applies(_RuleDef d, RuleEvent ev) =>
      (d.id != 'month' || ev.month != null) && (d.kind == null || d.kind == ev.direction);

  /// 基準：該規則在基準期間成立的比例（流月看同年其他月份，其餘看前後年份）
  double? baseOf(_RuleDef d, (RuleEvent, Set<String>, List<Set<String>>) pe) {
    final (ev, _, all) = pe;
    final yearsN = all.length - (ev.month != null ? 11 : 0);
    final pool = d.id == 'month' ? all.sublist(yearsN) : all.sublist(0, yearsN);
    if (pool.isEmpty) return null;
    return pool.where((s) => s.contains(d.id)).length / pool.length;
  }

  Map<String, dynamic> stat(int applicable, int fired, double baseSum, int baseN) {
    final rate = applicable == 0 ? null : fired / applicable;
    final base = baseN == 0 ? null : baseSum / baseN;
    return {
      'applicable': applicable,
      'fired': fired,
      'hitRate': rate == null ? null : _r4(rate),
      'baseRate': base == null ? null : _r4(base),
      'lift': rate == null || base == null || base == 0 ? null : _r4(rate / base),
      'enough': applicable >= ruleMinSample,
    };
  }

  int teacherRank(String t) => ruleTeacherOrder.indexOf(t);
  const groupOrder = ['三代論', '流月', '格局'];
  final ordered = defs.values.toList()
    ..sort((a, b) {
      final t = teacherRank(a.teacher).compareTo(teacherRank(b.teacher));
      if (t != 0) return t;
      final g = groupOrder.indexOf(a.group).compareTo(groupOrder.indexOf(b.group));
      return g != 0 ? g : a.id.compareTo(b.id);
    });

  final rules = <Map<String, dynamic>>[];
  for (final d in ordered) {
    var applicable = 0, fired = 0, baseN = 0;
    var baseSum = 0.0;
    final ids = <String>[];
    for (final pe in perEvent) {
      if (!applies(d, pe.$1)) continue;
      applicable++;
      if (pe.$2.contains(d.id)) {
        fired++;
        ids.add(pe.$1.id);
      }
      final b = baseOf(d, pe);
      if (b != null) {
        baseSum += b;
        baseN++;
      }
    }
    rules.add({
      'id': d.id,
      'label': d.label,
      'teacher': d.teacher,
      'group': d.group,
      if (d.kind != null) 'kind': d.kind,
      ...stat(applicable, fired, baseSum, baseN),
      'eventIds': ids,
    });
  }

  // 老師：該老師任一條適用規則成立就算說中；基準同理（基準期間任一條成立）
  final teachers = <Map<String, dynamic>>[];
  for (final t in ruleTeacherOrder) {
    final mine = ordered.where((d) => d.teacher == t).toList();
    if (mine.isEmpty) continue;
    var applicable = 0, fired = 0, baseN = 0;
    var baseSum = 0.0;
    for (final pe in perEvent) {
      final (ev, hit, all) = pe;
      final ok = mine.where((d) => applies(d, ev)).toList();
      if (ok.isEmpty) continue;
      applicable++;
      if (ok.any((d) => hit.contains(d.id))) fired++;
      final yearsN = all.length - (ev.month != null ? 11 : 0);
      final yearOnly = ok.where((d) => d.id != 'month').toList();
      final pool = yearOnly.isEmpty ? all.sublist(yearsN) : all.sublist(0, yearsN);
      final use = yearOnly.isEmpty ? ok : yearOnly;
      if (pool.isNotEmpty) {
        baseSum += pool.where((s) => use.any((d) => s.contains(d.id))).length / pool.length;
        baseN++;
      }
    }
    teachers.add({'teacher': t, 'rules': mine.length, ...stat(applicable, fired, baseSum, baseN)});
  }

  return {
    'window': window,
    'minSample': ruleMinSample,
    'events': rows,
    'rules': rules,
    'teachers': teachers,
    'skipped': skipped,
  };
}
