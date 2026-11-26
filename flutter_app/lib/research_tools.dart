import 'organizer.dart';
import 'practice.dart';
import 'quiz.dart';
import 'study_marks.dart';

class ResearchTools {
  static const cardPrefix = 'study-card:';

  static List<String> legacyOwners(Map row) => [
        '${row['date']}|${row['time']}|${row['gender']}',
        '${row['date']}|${row['gender']}|${row['place'] ?? ''}',
      ];

  static Set<String> owners(Map record, Iterable<Map> records) {
    final id = Organizer.keyOf('records', record);
    return {
      id,
      for (final key in legacyOwners(record))
        if (!records.any((r) =>
            Organizer.keyOf('records', r) != id &&
            (Organizer.keyOf('records', r) == key ||
                legacyOwners(r).contains(key))))
          key,
    };
  }

  static String? snapshotDate(Map row) {
    final date = DateTime.tryParse('${row['createdAt'] ?? ''}');
    return date == null ? null : Organizer.today(date.toLocal());
  }

  static String eventDate(Map event) {
    final year = event['year'];
    final month = event['month'];
    if (month is! int || month < 1 || month > 12) return '$year';
    return '$year-${month.toString().padLeft(2, '0')}';
  }

  static String eventDateLabel(Map event) {
    final month = event['month'];
    return '${event['year']} 年${month is int && month >= 1 && month <= 12 ? '農曆 $month 月' : ''}';
  }

  static List<OrganizerRow> timeline(Map data, Map record,
      {String palace = ''}) {
    final ownerKeys = owners(record, Organizer.rows(data, 'records'));
    final events = Organizer.rows(data, 'events')
        .where((e) => ownerKeys.contains(e['profile']))
        .toList();
    final eventIds = {
      for (final e in events)
        if (palace.isEmpty || e['palace'] == palace) e['id']
    };
    final snapshots = Organizer.rows(data, 'snapshots').where((s) =>
        ownerKeys.contains(s['profile']) &&
        (palace.isEmpty ||
            ((s['review'] as Map?)?['eventIds'] as List? ?? [])
                .any(eventIds.contains)));
    final snapshotIds = snapshots.map((s) => s['id']).toSet();
    final rows = <OrganizerRow>[
      for (final e in events)
        if (eventIds.contains(e['id']))
          {
            'section': 'events',
            'id': e['id'],
            'date': eventDate(e),
            'dateLabel': eventDateLabel(e),
            'title': e['title'],
            'label': '事件・${e['palace']}・${e['outcome'] ?? '待驗證'}',
            'row': e
          },
      for (final s in snapshots)
        if (snapshotDate(s) case final date?)
          {
            'section': 'snapshots',
            'id': s['id'],
            'date': date,
            'title': s['question'],
            'label': 'AI 快照・${(s['review'] as Map?)?['status'] ?? '待驗證'}'
                '${s['overlayYear'] == null ? '' : '・分析 ${s['overlayYear']} 流年'}',
            'row': s
          },
      for (final f in Organizer.rows(data, 'followups'))
        if ((f['section'] == 'events' ? eventIds : snapshotIds)
            .contains(f['target']))
          {
            'section': f['section'],
            'id': f['target'],
            'date': f['due'],
            'title': f['title'],
            'label': '回驗待辦・${const {
              'open': '待回驗',
              'done': '已完成',
              'dismissed': '已取消'
            }[f['state']]}',
            'row': f
          },
    ];
    rows.sort((a, b) {
      final byDate = (b['date'] as String).compareTo(a['date'] as String);
      return byDate != 0
          ? byDate
          : '${a['label']}${a['id']}'.compareTo('${b['label']}${b['id']}');
    });
    return rows;
  }

  static const outcomes = ['待驗證', '應驗', '部分應驗', '未應驗'];

  static Map<String, Map<String, int>> reviewCounts(
      Iterable<Map> snapshots, String group) {
    final buckets = <String, Map<String, int>>{};
    for (final snapshot in snapshots) {
      final school = snapshot['school'] as Map? ?? {};
      final key = switch (group) {
        '門派設定' => school.isEmpty ? '未記錄門派' : Organizer.canonical(school),
        '問答類型' => '${snapshot['mode'] ?? '未記錄類型'}',
        _ => '${snapshot['model'] ?? '未記錄模型'}',
      };
      final count =
          buckets.putIfAbsent(key, () => {for (final s in outcomes) s: 0});
      final status = (snapshot['review'] as Map?)?['status'];
      final bucket =
          count.containsKey(status) ? status as String : outcomes.first;
      count[bucket] = count[bucket]! + 1;
    }
    return buckets;
  }

  static String report(Map record, int year, Iterable<String> chapters,
      {required bool maskIdentity}) {
    final place = record['placeName'] ?? record['place'];
    return [
      '紫微斗數整合報告',
      if (maskIdentity)
        '命盤：某君'
      else
        '命盤：${record['name'] ?? '未命名'}\n出生：${record['date']} '
            '${record['hourUnknown'] == true ? '時辰不詳' : record['time']}'
            '${place == null || place == '' ? '' : '・$place'}',
      '分析年度：$year',
      if (record['hourUnknown'] == true) '時辰尚待確認。',
      ...chapters.where((c) => c.trim().isNotEmpty),
    ].join('\n\n');
  }

  static const defaultIntervals = [1, 3, 7, 14, 30];

  static bool validReportTemplate(Object? value) {
    if (value is! Map) return false;
    final name = value['name'];
    if (name is! String || name.trim().isEmpty || name.trim().length > 40) {
      return false;
    }
    for (final k in ['mask', 'summary', 'sources', 'notes']) {
      if (value[k] is! bool) return false;
    }
    final topics = value['topics'];
    if (topics is! List ||
        topics.length > 40 ||
        topics.any((t) => t is! String || t.isEmpty || t.length > 40)) {
      return false;
    }
    return true;
  }

  static List<OrganizerRow> reportTemplates(Map settings) {
    final raw = settings['reportTemplates'];
    if (raw is! List) return [];
    return [
      for (final item in raw)
        if (validReportTemplate(item)) Map<String, dynamic>.from(item as Map),
    ];
  }

  static List<OrganizerRow> upsertReportTemplate(
      Map settings, OrganizerRow template) {
    if (!validReportTemplate(template)) {
      throw const FormatException('報告章節範本格式不正確（名稱須為 1–40 字）');
    }
    final cleanName = (template['name'] as String).trim();
    final normalized = <String, dynamic>{
      'name': cleanName,
      'mask': template['mask'] == true,
      'summary': template['summary'] == true,
      'sources': template['sources'] == true,
      'notes': template['notes'] == true,
      'topics': (template['topics'] as List).cast<String>().toSet().toList()
        ..sort(),
    };
    final existing = reportTemplates(settings)
        .where((t) => (t['name'] as String).trim() != cleanName)
        .toList();
    return [normalized, ...existing].take(30).toList();
  }

  static List<OrganizerRow> deleteReportTemplate(Map settings, String name) =>
      reportTemplates(settings)
          .where((t) => (t['name'] as String).trim() != name.trim())
          .toList();

  static List<int>? parseIntervals(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed
        .split(RegExp(r'[,，、\s]+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty || parts.length > 10) {
      throw const FormatException('自訂複習間隔請填 1–10 個天數（例如 1,3,7,14,30）');
    }
    final out = <int>[];
    for (final p in parts) {
      final n = int.tryParse(p);
      if (n == null || n < 1 || n > 365) {
        throw const FormatException('複習間隔天數須為 1–365 的整數');
      }
      out.add(n);
    }
    return out;
  }

  static bool validCard(Object? value) {
    if (value is! Map) return false;
    final archived = value['archived'];
    if (archived != null && archived is! bool) return false;
    final intervals = value['customIntervals'];
    if (intervals != null &&
        (intervals is! List ||
            intervals.isEmpty ||
            intervals.length > 10 ||
            intervals.any((d) => d is! int || d < 1 || d > 365))) {
      return false;
    }
    return value['question'] is String &&
        (value['question'] as String).trim().isNotEmpty &&
        (value['question'] as String).length <= 300 &&
        value['answer'] is String &&
        (value['answer'] as String).trim().isNotEmpty &&
        (value['answer'] as String).length <= 3000 &&
        value['source'] is String &&
        (value['source'] as String).trim().isNotEmpty &&
        (value['source'] as String).length <= 400 &&
        Organizer.dateOK(value['due']) &&
        ['streak', 'mistakes', 'attempts']
            .every((k) => value[k] is int && (value[k] as int) >= 0) &&
        ['new', 'correct', 'wrong'].contains(value['lastResult']) &&
        (value['updatedAt'] is String &&
            DateTime.tryParse(value['updatedAt']) != null);
  }

  static Map<String, OrganizerRow> cards(Map learning) => {
        for (final e in learning.entries)
          if (e.key is String &&
              (e.key as String).startsWith(cardPrefix) &&
              validCard(e.value))
            e.key: Map<String, dynamic>.from(e.value as Map)
      };

  static OrganizerRow reviewed(Map source, bool correct, {DateTime? now}) {
    final date = now ?? DateTime.now();
    final streak = correct ? (source['streak'] as int) + 1 : 0;
    final rawIntervals = source['customIntervals'];
    final intervals = (rawIntervals is List && rawIntervals.isNotEmpty)
        ? rawIntervals.cast<int>()
        : defaultIntervals;
    final days =
        correct ? intervals[(streak - 1).clamp(0, intervals.length - 1)] : 1;
    return {
      ...source,
      'streak': streak,
      'attempts': (source['attempts'] as int) + 1,
      'mistakes': (source['mistakes'] as int) + (correct ? 0 : 1),
      'lastResult': correct ? 'correct' : 'wrong',
      'due':
          Organizer.today(DateTime.utc(date.year, date.month, date.day + days)),
      'updatedAt': date.toUtc().toIso8601String(),
    };
  }

  static OrganizerRow updateCard(
    Map source, {
    String? question,
    String? answer,
    String? due,
    bool? archived,
    List<int>? customIntervals,
    bool clearCustomIntervals = false,
    DateTime? now,
  }) {
    final next = Map<String, dynamic>.from(source);
    if (question != null) next['question'] = question.trim();
    if (answer != null) next['answer'] = answer.trim();
    if (due != null) next['due'] = due.trim();
    if (archived != null) {
      if (archived) {
        next['archived'] = true;
      } else {
        next.remove('archived');
      }
    }
    if (clearCustomIntervals) {
      next.remove('customIntervals');
    } else if (customIntervals != null) {
      next['customIntervals'] = List<int>.from(customIntervals);
    }
    next['updatedAt'] = (now ?? DateTime.now()).toUtc().toIso8601String();
    if (!validCard(next)) {
      throw const FormatException('複習卡內容、日期或自訂間隔格式不正確');
    }
    return next;
  }

  /// 學習資料的單筆格式：複習卡、講義書籤劃線、影片筆記、題庫統計要檢查；其他鍵（課程已讀、收藏、分節筆記）回傳 null
  static bool? validLearningEntry(String key, Object? value) => key.startsWith(cardPrefix)
      ? validCard(value)
      : key.startsWith(Quiz.statPrefix)
          ? Quiz.validStat(value)
          : key.startsWith(Practice.prefix)
              ? Practice.validRecord(value)
              : StudyMarks.validEntry(key, value);

  /// 複習卡、書籤劃線、影片筆記兩邊都有時較新者勝（同時間比 canonical）；其他鍵依 overwrite 決定哪邊優先
  static Map<String, dynamic> mergeLearning(
      Map local, Map incoming, bool overwrite) {
    final merged = Map<String, dynamic>.from(
        overwrite ? {...local, ...incoming} : {...incoming, ...local});
    for (final e in incoming.entries) {
      if (e.key is! String) continue;
      final previous = local[e.key];
      if (validLearningEntry(e.key as String, e.value) != true ||
          validLearningEntry(e.key as String, previous) != true) {
        continue;
      }
      final before =
          DateTime.parse(previous['updatedAt']).millisecondsSinceEpoch;
      final after = DateTime.parse(e.value['updatedAt']).millisecondsSinceEpoch;
      merged[e.key] = after > before ||
              (after == before &&
                  Organizer.canonical(e.value)
                          .compareTo(Organizer.canonical(previous)) >
                      0)
          ? e.value
          : previous;
    }
    return merged;
  }
}
