import 'dart:convert';
import 'dart:math';

import 'daily_brief.dart' show calendarIcs;
import 'study_marks.dart';

typedef OrganizerRow = Map<String, dynamic>;

class Organizer {
  static OrganizerRow copy(Map data) =>
      jsonDecode(jsonEncode(data)) as OrganizerRow;
  static List<OrganizerRow> rows(Map data, String key) =>
      (data[key] as List? ?? [])
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
  static String canonical(Object? v) {
    if (v is Map) {
      final keys = v.keys.cast<String>().toList()..sort();
      return '{${keys.map((k) => '${jsonEncode(k)}:${canonical(v[k])}').join(',')}}';
    }
    if (v is List) return '[${v.map(canonical).join(',')}]';
    return jsonEncode(v);
  }

  static bool same(Object? a, Object? b) => canonical(a) == canonical(b);
  static String keyOf(String section, Map r) => section == 'records'
      ? (r['id'] as String? ??
          'legacy:${r['date']}|${r['time']}|${r['gender']}|${r['place'] ?? ''}${(r['twinOrder'] ?? 1) > 1 ? '|birth:${r['twinOrder']}' : ''}')
      : (r['id'] is String && (r['id'] as String).isNotEmpty
          ? r['id'] as String
          : canonical(r));
  static String today([DateTime? now]) {
    final d = now ?? DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static bool dateOK(Object? s) =>
      s is String &&
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) &&
      DateTime.tryParse(s) != null &&
      DateTime.parse(s).year >= 1600 &&
      DateTime.parse(s).year <= 2600 &&
      today(DateTime.parse(s)) == s;
  static String _stamp() => DateTime.now().toUtc().toIso8601String();

  static List<OrganizerRow> calendarTasks(Map data) => rows(data, 'followups')
      .where((task) =>
          task['state'] == 'open' &&
          dateOK(task['due']) &&
          (data[task['section']] as List? ?? [])
              .any((record) => record['id'] == task['target']))
      .toList();

  static String followupIcs(List<OrganizerRow> tasks) =>
      calendarIcs(tasks.map((task) {
        var hash = 0x811c9dc5;
        for (final unit in (task['id'] as String).codeUnits) {
          hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
        }
        return (
          date: DateTime.parse('${task['due']}T00:00:00Z'),
          uid: 'review-${hash.toRadixString(16)}',
          title: '紫微回驗待辦',
          body: '在紫微斗數的待回驗清單查看原始紀錄。'
        );
      }), kind: 'review', name: '紫微回驗待辦', hour: 9, minute: 0);
  static OrganizerRow _fields(Map r) => {
        'category':
            (r['category'] as String? ?? '').isEmpty ? '未分類' : r['category'],
        'tags': r['tags'] ?? []
      };
  static const sections = ['records', 'events', 'divinations'];

  /// 可安排回驗的資料：事件、AI 快照、占卦紀錄（0.66.0 起）
  static const followupSections = ['events', 'snapshots', 'divinations'];
  static void validate(Map data) {
    for (final name in ['recovery', 'followups']) {
      final list = data[name] ?? [];
      if (list is! List ||
          list.length > 10000 ||
          list.any((r) =>
              r is! Map ||
              r['id'] is! String ||
              (r['id'] as String).isEmpty ||
              r['at'] is! String ||
              DateTime.tryParse(r['at']) == null)) {
        throw const FormatException('復原／回驗清單格式不正確');
      }
      if (list.map((r) => r['id']).toSet().length != list.length) {
        throw const FormatException('復原／回驗清單編號重複');
      }
    }
    for (final r in rows(data, 'recovery')) {
      if (r['type'] == 'delete') {
        if (!sections.contains(r['section']) ||
            r['key'] is! String ||
            r['id'] != '${r['section']}/${r['key']}' ||
            !['deleted', 'restored', 'purged'].contains(r['state']) ||
            (r['state'] == 'deleted' &&
                (r['before'] is! Map ||
                    keyOf(r['section'], r['before']) != r['key'])) ||
            (r['mergedInto'] != null &&
                (r['section'] != 'records' ||
                    r['mergedInto'] is! String ||
                    (r['mergedInto'] as String).isEmpty ||
                    r['mergedInto'] == r['key']))) {
          throw const FormatException('回收項目格式不正確');
        }
      } else if (r['type'] == 'batch') {
        final changes = r['changes'];
        if (!['active', 'undone'].contains(r['state']) ||
            changes is! List ||
            changes.length > 10000 ||
            changes.any((c) =>
                c is! Map ||
                c['key'] is! String ||
                c['before'] is! Map ||
                c['after'] is! Map ||
                c['before']['category'] is! String ||
                c['after']['category'] is! String ||
                c['before']['tags'] is! List ||
                c['after']['tags'] is! List ||
                [...c['before']['tags'], ...c['after']['tags']]
                    .any((t) => t is! String))) {
          throw const FormatException('操作復原格式不正確');
        }
      } else {
        throw const FormatException('無法辨識的復原項目');
      }
    }
    for (final f in rows(data, 'followups')) {
      if (!followupSections.contains(f['section']) ||
          f['target'] is! String ||
          f['id'] != '${f['section']}/${f['target']}' ||
          !dateOK(f['due']) ||
          !['open', 'done', 'dismissed'].contains(f['state']) ||
          f['title'] is! String ||
          (f['title'] as String).length > 2000 ||
          f['note'] is! String ||
          (f['note'] as String).length > 2000) {
        throw const FormatException('回驗待辦格式不正確');
      }
    }
  }

  static OrganizerRow normalize(Map input) {
    final d = copy(input);
    validate(d);
    if (d['events'] is List) {
      d['events'] = rows(d, 'events').map((e) {
        if (e['id'] == null || e['id'] == '') e['id'] = keyOf('events', e);
        return e;
      }).toList();
    }
    for (final r in rows(d, 'recovery')) {
      if (r['type'] == 'delete' && r['state'] != 'restored') {
        d[r['section']] = rows(d, r['section'])
            .where((row) => keyOf(r['section'], row) != r['key'])
            .toList();
      }
    }
    final redirects = {
      for (final r in rows(d, 'recovery'))
        if (r['state'] != 'restored' && r['mergedInto'] is String)
          r['key'] as String: r['mergedInto'] as String,
    };
    if (redirects.isNotEmpty) {
      for (final section in ['events', 'snapshots', 'assessments', 'divinations']) {
        if (d[section] is! List) continue;
        for (final Map row in d[section]) {
          final source = row['profile'];
          if (source is! String || !redirects.containsKey(source)) continue;
          var target = source;
          final visited = <String>{};
          while (redirects.containsKey(target) && visited.add(target)) {
            target = redirects[target]!;
          }
          if (!visited.contains(target)) row['profile'] = target;
        }
      }
    }
    return d;
  }

  static OrganizerRow capture(Map before, Map after, {String? at}) {
    at ??= _stamp();
    final d = copy(after),
        entries = {for (final r in rows(d, 'recovery')) r['id'] as String: r};
    for (final section in sections) {
      final alive = rows(d, section).map((r) => keyOf(section, r)).toSet();
      for (final row in rows(before, section)) {
        final key = keyOf(section, row), id = '$section/$key';
        if (!alive.contains(key) &&
            (!entries.containsKey(id) || entries[id]!['state'] == 'restored')) {
          entries[id] = {
            'id': id,
            'type': 'delete',
            'section': section,
            'key': key,
            'before': copy(row),
            'at': at,
            'state': 'deleted'
          };
        }
      }
    }
    final undoing = rows(d, 'recovery').any((r) =>
        r['type'] == 'batch' &&
        r['state'] == 'undone' &&
        rows(before, 'recovery')
            .any((b) => b['id'] == r['id'] && b['state'] == 'active'));
    if (!undoing) {
      final old = {
        for (final r in rows(before, 'records')) keyOf('records', r): r
      };
      final changes = <OrganizerRow>[];
      for (final r in rows(d, 'records')) {
        final key = keyOf('records', r);
        if (old.containsKey(key) && !same(_fields(old[key]!), _fields(r))) {
          changes.add(
              {'key': key, 'before': _fields(old[key]!), 'after': _fields(r)});
        }
      }
      if (changes.isNotEmpty) {
        final id = 'batch/$at/${Random.secure().nextInt(1 << 32)}';
        entries[id] = {
          'id': id,
          'type': 'batch',
          'at': at,
          'state': 'active',
          'changes': changes
        };
      }
    }
    if (entries.isNotEmpty) d['recovery'] = entries.values.toList();
    return normalize(d);
  }

  static OrganizerRow recover(Map input, String id,
      {bool purge = false, String? at}) {
    final d = copy(input), entries = rows(d, 'recovery');
    final r = entries.where((r) => r['id'] == id).firstOrNull;
    if (r == null || !['deleted', 'active'].contains(r['state'])) {
      throw StateError('此項目已處理，請重新整理');
    }
    if (r['type'] == 'delete') {
      if (purge) {
        r.remove('before');
        r['state'] = 'purged';
      } else {
        final list = rows(d, r['section']);
        if (list.any((row) => keyOf(r['section'], row) == r['key'])) {
          throw StateError('已有相同編號，未覆蓋現有資料');
        }
        d[r['section']] = [...list, copy(r['before'] as Map)];
        r['state'] = 'restored';
        r.remove('before');
      }
    } else {
      if (purge) throw StateError('操作紀錄只能復原');
      final list = rows(d, 'records'),
          changes = (r['changes'] as List).cast<Map>();
      for (final c in changes) {
        final row =
            list.where((row) => keyOf('records', row) == c['key']).firstOrNull;
        if (row == null || !same(_fields(row), c['after'])) {
          throw StateError('其中命盤已再次修改或刪除，未覆蓋較新的資料');
        }
      }
      for (final c in changes) {
        list
            .firstWhere((row) => keyOf('records', row) == c['key'])
            .addAll(copy(c['before'] as Map));
      }
      d['records'] = list;
      r['state'] = 'undone';
    }
    r['at'] = at ?? _stamp();
    d['recovery'] = entries;
    return normalize(d);
  }

  static List<OrganizerRow> mergeRows(
      List<OrganizerRow> a, List<OrganizerRow> b) {
    final out = {for (final r in a) r['id'] as String: r};
    for (final r in b) {
      final old = out[r['id']];
      if (old == null ||
          DateTime.parse(r['at']).isAfter(DateTime.parse(old['at'])) ||
          (DateTime.parse(r['at'])
                  .isAtSameMomentAs(DateTime.parse(old['at'])) &&
              canonical(r).compareTo(canonical(old)) > 0)) {
        out[r['id']] = r;
      }
    }
    return out.values.toList();
  }

  static OrganizerRow followup(
      Map input, String section, String target, Map values,
      {String? at}) {
    final d = copy(input),
        row = rows(d, section).where((r) => r['id'] == target).firstOrNull;
    if (row == null || !followupSections.contains(section)) {
      throw StateError('原始資料已不存在');
    }
    final id = '$section/$target',
        prior = rows(d, 'followups').where((f) => f['id'] == id).firstOrNull;
    final f = {
      'id': id,
      'section': section,
      'target': target,
      'title': row['question'] ?? row['title'] ?? '',
      'note': '',
      'state': 'open',
      'due': '',
      ...?prior,
      ...values,
      'at': at ?? _stamp()
    };
    d['followups'] = [...rows(d, 'followups').where((f) => f['id'] != id), f];
    validate(d);
    return d;
  }

  static List<OrganizerRow> pending(Map data, {String? day}) {
    final found = rows(data, 'followups')
        .where((f) =>
            f['state'] == 'open' &&
            (f['due'] as String).compareTo(day ?? today()) <= 0 &&
            rows(data, f['section']).any((r) => r['id'] == f['target']))
        .toList();
    found.sort((a, b) => (a['due'] as String).compareTo(b['due']));
    return found;
  }

  static List<OrganizerRow> index(Map input,
      {List<OrganizerRow> materials = const [],
      Map<String, String> labels = const {}}) {
    final d = normalize(input), out = <OrganizerRow>[];
    final people = {
      for (final r in rows(d, 'records'))
        keyOf('records', r): r['name'] ?? r['date']
    };
    final hidden = rows(d, 'recovery')
        .where((r) =>
            r['type'] == 'delete' &&
            r['section'] == 'records' &&
            r['state'] != 'restored')
        .map((r) => r['key'])
        .toSet();
    void add(String kind, String id, Object? title, String text,
        Object? profile, Map row) {
      if (!hidden.contains(profile)) {
        out.add({
          'kind': kind,
          'id': id,
          'title': '${title ?? ''}',
          'text': text,
          'profile': profile ?? '',
          'person': people[profile] ?? '',
          'row': row
        });
      }
    }

    for (final r in rows(d, 'records')) {
      final id = keyOf('records', r);
      add(
          '命盤',
          id,
          r['name'] ?? r['date'],
          [
            r['date'],
            r['time'],
            r['relationship'],
            r['category'],
            ...(r['tags'] as List? ?? []),
            r['notes'],
            r['centerNote']
          ].where((v) => v != null && '$v'.isNotEmpty).join('\n'),
          id,
          r);
      for (final e in (r['palaceNotes'] as Map? ?? {}).entries) {
        if ('${e.value}'.trim().isNotEmpty) {
          add('宮位筆記', '$id/${e.key}', '${r['name'] ?? r['date']}・${e.key}',
              '${e.value}', id, r);
        }
      }
    }
    for (final e in rows(d, 'events')) {
      add(
          '事件',
          '${e['id']}',
          e['title'],
          [
            e['year'],
            e['month'],
            e['palace'],
            e['notes'],
            e['note'],
            e['outcome']
          ].where((v) => v != null).join('\n'),
          e['profile'],
          e);
    }
    for (final s in rows(d, 'snapshots')) {
      add(
          'AI 快照',
          s['id'],
          s['question'],
          '${s['answer']}\n${(s['review'] as Map?)?['note'] ?? ''}',
          s['profile'],
          s);
    }
    for (final e in (d['learning'] as Map? ?? {}).entries) {
      if (StudyMarks.validEntry('${e.key}', e.value) != null) {
        final mark = StudyMarks.searchEntry('${e.key}', e.value);
        if (mark != null) {
          add('學習筆記', '${e.key}', mark.title, mark.text, '',
              {...(e.value as Map), 'source': mark.source});
        }
      } else if ('${e.value['note'] ?? ''}'.trim().isNotEmpty) {
        add('學習筆記', '${e.key}', labels[e.key] ?? e.key, '${e.value['note']}',
            '', e.value as Map);
      }
    }
    for (var i = 0; i < materials.length; i++) {
      final m = materials[i];
      add('教材', 'material/$i', m['title'], '${m['text']}\n${m['source'] ?? ''}',
          '', m);
    }
    return out;
  }

  static List<OrganizerRow> search(List<OrganizerRow> items, String query,
      {String kind = '全部', String profile = ''}) {
    final words = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (words.isEmpty) return [];
    return items
        .where((r) =>
            (kind == '全部' || r['kind'] == kind) &&
            (profile.isEmpty || r['profile'] == profile) &&
            words.every((w) => '${r['title']}\n${r['text']}\n${r['person']}'
                .toLowerCase()
                .contains(w)))
        .toList();
  }
}
