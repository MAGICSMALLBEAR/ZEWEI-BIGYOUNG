/// 命盤庫的閏月規則標示。
///
/// 0.23.0 起閏月預設由「本月」改「月中」，改版前存的盤各自帶著當時的規則（命盤紀錄 school.leap），
/// 同一個人改版前後存的兩筆，若是閏月生，命宮、身宮或五行局可能不同。
/// 這裡算出每筆用哪種規則、是不是閏月生、改成目前設定後命盤會不會變，供命盤庫標示與一鍵統一。
/// PWA 的 mobile/app.js（leapStatusOf）規則相同。
library;

import 'ziwei.dart' as zw;

class LeapStatus {
  const LeapStatus(this.rule, this.leapBorn, this.differs, this.changes);

  /// 這筆用的閏月規則（本月／下月／月中）
  final String rule;

  /// 農曆閏月出生（只有閏月生，規則才會影響排盤）
  final bool leapBorn;

  /// 規則與目前設定不同
  final bool differs;

  /// 改用目前設定後命宮、身宮、五行局或排盤月份會變
  final bool changes;

  String get label => leapBorn
      ? '閏月生・閏月規則 $rule${changes ? '（改用目前設定命盤會不同）' : ''}'
      : '閏月規則 $rule';
}

/// [chartOf] 依命盤紀錄排盤（含出生地真太陽時）；[current] 為目前門派設定的閏月規則
LeapStatus leapStatus(
    Map<String, dynamic> record, String current, zw.Chart? Function(Map<String, dynamic>) chartOf) {
  final school = record['school'] is Map ? Map<String, dynamic>.from(record['school'] as Map) : null;
  final rule = (school?['leap'] as String?) ?? current;
  final chart = chartOf(record);
  final leapBorn = chart?.lunar.isLeap ?? false;
  final differs = rule != current;
  var changes = false;
  if (leapBorn && differs && chart != null) {
    final other = chartOf({
      ...record,
      'school': {...?school, 'leap': current},
    });
    changes = other != null &&
        (other.mingIndex != chart.mingIndex ||
            other.shenIndex != chart.shenIndex ||
            other.bureau != chart.bureau ||
            other.month != chart.month);
  }
  return LeapStatus(rule, leapBorn, differs, changes);
}

/// 把紀錄的閏月規則改成 [current]（其他門派設定不動）
Map<String, dynamic> withLeapRule(Map<String, dynamic> record, String current) => {
      ...record,
      'school': {
        ...(record['school'] is Map ? Map<String, dynamic>.from(record['school'] as Map) : const zw.School().toJson()),
        'leap': current,
      },
    };
