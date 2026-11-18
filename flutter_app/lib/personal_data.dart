import 'dart:convert';
import 'library_data.dart';
import 'sync_plan.dart' show canonical;

class BackupStatus {
  const BackupStatus(
      this.changed, this.exported, this.uploaded, this.enabled, this.overdue);
  final int changed;
  final String? exported, uploaded;
  final bool enabled, overdue;
}

class PersonalData {
  static LibraryData copy(LibraryData data) =>
      LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
  static Map<String, String> manifest(LibraryData data) {
    final json = {
      ...data.toJson(),
      'settings': LibraryData.shareableSettings(data.settings)
    };
    final out = <String, String>{};
    for (final section in [
      'records',
      'events',
      'partners',
      'places',
      'assessments',
      'divinations',
      'snapshots',
    'recovery',
    'followups'
    ]) {
      for (final row in (json[section] as List? ?? [])) {
        final key = section == 'records' || section == 'partners'
            ? LibraryData.identity(Map<String, dynamic>.from(row as Map))
            : '${row['id'] ?? canonical(row)}';
        final value = Map<String, dynamic>.from(row as Map)..remove('savedAt');
        out['$section/$key'] = canonical(value);
      }
    }
    for (final section in ['settings', 'learning']) {
      for (final e in (json[section] as Map).entries) {
        out['$section/${e.key}'] = canonical(e.value);
      }
    }
    return out;
  }

  static BackupStatus status(LibraryData data, {DateTime? now}) {
    final meta = data.settings['backupState'] as Map? ?? {};
    final previous = Map<String, dynamic>.from(meta['manifest'] as Map? ?? {});
    final current = manifest(data);
    final changed = {...current.keys, ...previous.keys}
        .where((k) => current[k] != previous[k])
        .length;
    final last = DateTime.tryParse('${meta['lastAt'] ?? ''}');
    return BackupStatus(
        changed,
        meta['exported'] as String?,
        meta['uploaded'] as String?,
        meta['enabled'] != false,
        changed > 0 &&
            (last == null ||
                (now ?? DateTime.now()).difference(last).inDays >= 7));
  }

  static LibraryData markBackup(
      LibraryData current, LibraryData covered, String channel,
      {DateTime? now}) {
    final next = copy(current);
    final at = (now ?? DateTime.now()).toUtc().toIso8601String();
    next.settings['backupState'] = {
      ...(current.settings['backupState'] as Map? ?? {}),
      channel: at,
      'lastAt': at,
      'manifest': manifest(covered)
    };
    return next;
  }

  static LibraryData batch(LibraryData data, Set<String> ids,
      {String? category,
      List<String> addTags = const [],
      List<String> removeTags = const []}) {
    final next = copy(data);
    next.records = next.records.map((r) {
      if (!ids.contains(LibraryData.identity(r))) return r;
      final tags = {...(r['tags'] as List? ?? []).cast<String>(), ...addTags}
        ..removeAll(removeTags);
      return LibraryData.record({
        ...r,
        if (category != null)
          'category': category.trim().isEmpty ? '未分類' : category.trim(),
        'tags': tags.toList()
      });
    }).toList();
    return next;
  }

  static Set<String> owners(Iterable<Map<String, dynamic>> records) {
    final out = <String>{};
    for (final r in records) {
      out.add(LibraryData.identity(r));
    }
    return out;
  }

  static LibraryData subset(LibraryData data, Set<String> ids,
      {bool includeNotes = true, bool includeEvents = true}) {
    final records = data.records
        .where((r) => ids.contains(LibraryData.identity(r)))
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
    final ownerIds = owners(records);
    for (final r in records) {
      final alias = '${r['date']}|${r['gender']}|${r['place'] ?? ''}';
      if (LibraryData.identity(r).startsWith('legacy:') &&
          data.records
                  .where((other) =>
                      '${other['date']}|${other['gender']}|${other['place'] ?? ''}' ==
                      alias)
                  .length ==
              1) {
        ownerIds.add(alias);
      }
    }
    for (final r in records) {
      if (!includeNotes) {
        for (final k in ['notes', 'centerNote', 'palaceNotes']) {
          r.remove(k);
        }
      }
    }
    return LibraryData(
        records: records,
        places: data.places
            .where((p) => records.any((r) => r['place'] == p['id']))
            .toList(),
        events: includeEvents
            ? data.events.where((e) => ownerIds.contains(e['profile'])).toList()
            : [],
        assessments: includeEvents
            ? data.assessments
                .where((e) => ownerIds.contains(e['profile']))
                .toList()
            : []);
  }
}
