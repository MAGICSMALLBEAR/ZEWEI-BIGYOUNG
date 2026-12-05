/// 本機功能使用統計（U2）：記錄每個功能開過幾次、第一次與最近一次的日期，只存在本機設定，不上傳。
/// 用途：「找功能」上方的常用功能、以及「使用統計」頁讓使用者自己看習慣。
/// 與 mobile/usage_stats.js 同規則（app/fixtures/usage_stats_cases.json 兩端共用）。
library;

class UsageStats {
  UsageStats._();

  /// 設定鍵：統計資料與停用開關
  static const key = 'usageStats';
  static const offKey = 'usageStatsOff';

  /// 功能名稱去掉尾端動態數字，例如「命盤庫（12）」→「命盤庫」
  static String baseLabel(String label) => label.replaceFirst(RegExp(r'（[^）]*）$'), '').trim();

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 讀出 {功能: {n, first, last}}；格式不對的項目略過
  static Map<String, Map<String, dynamic>> read(Object? raw) {
    if (raw is! Map) return {};
    final out = <String, Map<String, dynamic>>{};
    raw.forEach((k, v) {
      if (v is Map && v['n'] is num && (v['n'] as num) > 0) {
        out['$k'] = {'n': (v['n'] as num).toInt(), 'first': '${v['first'] ?? v['last'] ?? ''}', 'last': '${v['last'] ?? ''}'};
      }
    });
    return out;
  }

  /// 記一次使用，回傳新的統計（不改動傳入的）
  static Map<String, Map<String, dynamic>> record(Object? raw, String label, DateTime now) {
    final stats = read(raw);
    final name = baseLabel(label);
    if (name.isEmpty) return stats;
    final day = _ymd(now);
    final cur = stats[name];
    stats[name] = {'n': (cur?['n'] as int? ?? 0) + 1, 'first': cur?['first'] ?? day, 'last': day};
    return stats;
  }

  /// 依次數由多到少（同次數看最近使用、再看名稱）
  static List<MapEntry<String, Map<String, dynamic>>> ranked(Object? raw) {
    final list = read(raw).entries.toList()
      ..sort((a, b) {
        final n = (b.value['n'] as int).compareTo(a.value['n'] as int);
        if (n != 0) return n;
        final l = (b.value['last'] as String).compareTo(a.value['last'] as String);
        return l != 0 ? l : a.key.compareTo(b.key);
      });
    return list;
  }

  /// 常用功能：至少用過 [minUses] 次的前 [n] 名
  static List<String> top(Object? raw, {int n = 6, int minUses = 2}) =>
      [for (final e in ranked(raw)) if ((e.value['n'] as int) >= minUses) e.key].take(n).toList();
}
