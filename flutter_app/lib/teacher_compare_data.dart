/// 三師說法對照（F8）的資料與選取規則（純 Dart，不依賴 Flutter；介面在 teacher_compare.dart）。
/// 資料：assets/teacher_compare.json（tools/build_teacher_compare.py 產生），與 mobile/teacher_compare.js 同規則，
/// 由 app/fixtures/teacher_compare_pick.json 對跑（tool/export_teacher_compare.dart）。
library;

import 'ziwei.dart' as zw;

const List<String> teacherCompareVerdicts = ['分歧', '各有側重', '一致'];

class TeacherCompare {
  TeacherCompare(this.data)
      : items = ((data['items'] as List?) ?? const []).cast<Map<String, dynamic>>(),
        _byKey = {
          for (final it in ((data['items'] as List?) ?? const []).cast<Map<String, dynamic>>())
            it['key'] as String: it,
        };

  final Map<String, dynamic> data;
  final List<Map<String, dynamic>> items;
  final Map<String, Map<String, dynamic>> _byKey;

  String get note => ((data['meta'] as Map?)?['note'] ?? '') as String;

  Map<String, dynamic>? item(String kind, String subject, String palace) => _byKey['$kind|$subject|$palace'];

  /// 這一宮的對照：先主星、再其他星（照宮內順序），最後本宮的生年四化
  List<Map<String, dynamic>> forPalace(String palace, List<String> stars, Map<String, String> sihuaMarks) {
    final out = <Map<String, dynamic>>[];
    final seen = <String>{};
    void add(Map<String, dynamic>? it) {
      if (it != null && seen.add(it['key'] as String)) out.add(it);
    }

    for (final s in stars.where(zw.mainStars.contains)) {
      add(item('star', s, palace));
    }
    for (final s in stars.where((s) => !zw.mainStars.contains(s))) {
      add(item('star', s, palace));
    }
    for (final h in sihuaMarks.values) {
      add(item('sihua', '化$h', palace));
    }
    return out;
  }

  /// 瀏覽頁篩選：verdict 為 null 不篩；query 比對星名／宮名／說法
  List<Map<String, dynamic>> filter({String? verdict, String query = ''}) {
    final q = query.trim();
    return [
      for (final it in items)
        if ((verdict == null || it['verdict'] == verdict) &&
            (q.isEmpty ||
                (it['subject'] as String).contains(q) ||
                (it['palace'] as String).contains(q) ||
                (it['views'] as List).any((v) => (v['text'] as String).contains(q))))
          it,
    ];
  }

}
