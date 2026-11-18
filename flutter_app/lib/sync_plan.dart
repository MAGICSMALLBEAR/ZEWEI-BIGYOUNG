import 'dart:convert';
import 'library_data.dart';

String canonical(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:${canonical(value[k])}').join(',')}}';
  }
  if (value is List) return '[${value.map(canonical).join(',')}]';
  return jsonEncode(value);
}

class SyncDifference {
  const SyncDifference(
      this.key, this.section, this.local, this.remote, this.conflict);
  final String key, section;
  final Object? local, remote;
  final bool conflict;
  String get sectionTitle =>
      const {
        'records': '命盤',
        'events': '事件',
        'partners': '合盤對象',
        'places': '自訂出生地',
        'assessments': '定盤評估',
        'divinations': '占卦',
        'snapshots': 'AI 快照',
        'recovery': '回收與復原',
        'followups': '回驗待辦',
        'learning': '學習紀錄',
      }[section] ??
      section;
  String get label {
    final row = (local ?? remote);
    if (row is Map) {
      return (row['name'] ??
              row['title'] ??
              (row['before'] is Map
                  ? row['before']['name'] ??
                      row['before']['title'] ??
                      row['before']['question']
                  : null) ??
              row['date'] ??
              key)
          .toString();
    }
    return key;
  }
}

/// 三方比對：已成功同步的基準、本機、遠端。刪除亦為一種修改，不自動復活。
class SyncPlan {
  SyncPlan(this.local, this.remote, {this.base}) {
    for (final section in _lists) {
      final l = _rows((local.toJson()[section] as List? ?? []), section);
      final r = _rows((remote.toJson()[section] as List? ?? []), section);
      final b = _rows(base?.toJson()[section] as List? ?? [], section);
      _merge(section, l, r, b);
    }
    _merge('learning', local.learning, remote.learning, base?.learning ?? {});
  }
  final LibraryData local, remote;
  final LibraryData? base;
  static const _lists = [
    'records',
    'events',
    'partners',
    'places',
    'assessments',
    'divinations',
    'snapshots',
    'recovery',
    'followups'
  ];
  final differences = <SyncDifference>[];
  final _merged = <String, Map<String, dynamic>>{};
  List<SyncDifference> get conflicts =>
      differences.where((d) => d.conflict).toList();
  Map<String, dynamic> _rows(List rows, String section) => {
        for (final raw in rows)
          (section == 'records' || section == 'partners')
              ? LibraryData.identity(Map<String, dynamic>.from(raw as Map))
              : (raw['id'] ??
                      (section == 'places' ? raw['name'] : null) ??
                      canonical(raw))
                  .toString(): raw,
      };
  void _merge(String section, Map<String, dynamic> l, Map<String, dynamic> r,
      Map<String, dynamic> b) {
    final result = <String, dynamic>{};
    for (final id in {...l.keys, ...r.keys, ...b.keys}) {
      final left = l[id], right = r[id], prior = b[id];
      Object? chosen;
      if (canonical(left) == canonical(right)) {
        chosen = left;
      } else if (base != null && canonical(left) == canonical(prior)) {
        chosen = right;
      } else if (base != null && canonical(right) == canonical(prior)) {
        chosen = left;
      } else if (base == null && (left == null || right == null)) {
        chosen = left ?? right;
      } else {
        chosen = left;
      }
      final conflict = canonical(left) != canonical(right) &&
          (base == null
              ? left != null && right != null
              : canonical(left) != canonical(prior) &&
                  canonical(right) != canonical(prior));
      if (canonical(left) != canonical(right)) {
        differences.add(
            SyncDifference('$section/$id', section, left, right, conflict));
      }
      if (chosen != null) result[id] = chosen;
    }
    _merged[section] = result;
  }

  LibraryData resolve(Set<String> preferRemote) {
    final merged = {
      for (final e in _merged.entries) e.key: Map<String, dynamic>.from(e.value)
    };
    for (final d in conflicts) {
      if (!preferRemote.contains(d.key)) continue;
      final id = d.key.substring(d.section.length + 1);
      if (d.remote == null) {
        merged[d.section]!.remove(id);
      } else {
        merged[d.section]![id] = d.remote;
      }
    }
    // 明確選擇保留修改過的資料時，也解除該列的刪除標記。
    // 首次同步單邊缺項不會走此分支，舊備份仍不能自動復活刪除項目。
    for (final d in conflicts.where(
        (d) => ['records', 'events', 'divinations'].contains(d.section))) {
      final chosen = preferRemote.contains(d.key) ? d.remote : d.local;
      if (chosen != null && (d.local == null || d.remote == null)) {
        final tombstone = merged['recovery']?[d.key];
        if (tombstone is Map && tombstone['type'] == 'delete') {
          merged['recovery']![d.key] = {
            ...tombstone,
            'state': 'restored',
            'at': DateTime.now().toUtc().toIso8601String()
          }..remove('before');
        }
      }
    }
    return LibraryData.fromJson({
      ...local.toJson(),
      for (final section in _lists) section: merged[section]!.values.toList(),
      'learning': merged['learning'],
    });
  }
}
