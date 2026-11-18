import 'organizer.dart';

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

  static bool validCard(Object? value) {
    if (value is! Map) return false;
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
    const intervals = [1, 3, 7, 14, 30];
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

  static Map<String, dynamic> mergeLearning(
      Map local, Map incoming, bool overwrite) {
    final merged = Map<String, dynamic>.from(
        overwrite ? {...local, ...incoming} : {...incoming, ...local});
    for (final e in cards(incoming).entries) {
      final previous = local[e.key];
      if (!validCard(previous)) continue;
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
