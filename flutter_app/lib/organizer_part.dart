part of 'main.dart';

extension _OrganizerFeatures on _ChartPageState {
  Future<bool> _changeOrganized(
      LibraryData Function(LibraryData) change) async {
    try {
      await _libraryController.update(change);
      if (mounted) _refresh(() {});
      await _pushFollowupNotifications();
      return true;
    } catch (e) {
      _message('資料未儲存：$e');
      return false;
    }
  }

  void _openRecovery() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          RecoveryPage(library: () => _library, change: _changeOrganized)));
  void _openFollowups({String? section, String? target}) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => FollowupsPage(
              library: () => _library,
              change: _changeOrganized,
              onOpen: _openOrganizerTarget,
              supportsNativePush: Platform.isAndroid || Platform.isIOS,
              onSyncNativePush: _pushFollowupNotifications,
              onExportIcs: (ics) async {
                try {
                  if (await DeviceServices.saveText('ziwei-review.ics', ics,
                      mime: 'text/calendar')) {
                    _message('回驗行事曆已儲存');
                  }
                  return;
                } on MissingPluginException {
                  if (!Platform.isWindows) rethrow;
                }
                final dir = await getDownloadsDirectory();
                if (dir == null) throw StateError('找不到下載資料夾');
                final stamp = DateTime.now().microsecondsSinceEpoch;
                final file = await File('${dir.path}/ziwei-review-$stamp.ics')
                    .writeAsString(ics);
                _message('回驗行事曆已儲存至 ${file.path}');
              },
              initialSection: section,
              initialTarget: target)));
  Future<void> _openUnifiedSearch() async {
    try {
      final materials = await buildSearchIndex();
      final labels = <String, String>{};
      for (final course in _lectures) {
        labels['course:${course['video']}'] =
            '第 ${course['lesson']} 節 ${course['title']}';
        for (final section in course['sections'] as List? ?? []) {
          labels['section:${course['video']}:${section['time']}'] =
              '${course['title']}・${section['title']}';
        }
      }
      if (!mounted) return;
      final items =
          Organizer.index(_library.toJson(), labels: labels, materials: [
        for (final m in materials)
          {
            'title': m.title,
            'text': m.text,
            'source': m.source,
            'video': m.video,
            'time': m.time,
            'book': m.book,
            'page': m.page,
          }
      ]);
      await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) =>
              UnifiedSearchPage(items: items, onOpen: _openUnifiedHit, people: {
                for (final r in _library.records)
                  LibraryData.identity(r): '${r['name'] ?? r['date']}'
              })));
    } catch (e) {
      _message('搜尋暫不可用：$e');
    }
  }

  Future<void> _openUnifiedHit(OrganizerRow hit) async {
    try {
      if (hit['kind'] == 'AI 快照') {
        await _openOrganizerTarget('snapshots', hit['id']);
        return;
      }
      if (hit['kind'] == '事件') {
        await _openOrganizerTarget('events', hit['id']);
        return;
      }
      if (hit['kind'] == '命盤' || hit['kind'] == '宮位筆記') {
        final r = _library.records
            .where((r) => LibraryData.identity(r) == hit['profile'])
            .firstOrNull;
        if (r == null) throw StateError('此命盤已不存在，請重新搜尋');
        await _showSearchDetail(hit, onOpen: () {
          Navigator.pop(context);
          _applyInput(r);
          Navigator.pop(context);
        }, openLabel: '載入此命盤');
      } else if (hit['kind'] == '學習筆記') {
        final key = hit['id'] as String;
        final parts = key.split(':');
        final video = parts.length > 1 ? int.tryParse(parts[1]) : null;
        final course = _lectures.where((c) => c['video'] == video).firstOrNull;
        await _showSearchDetail(hit,
            onOpen: course == null
                ? null
                : () {
                    Navigator.pop(context);
                    _openLesson(course,
                        focus: parts.length > 2
                            ? parts.sublist(2).join(':')
                            : null);
                  },
            openLabel: '開啟原課程');
      } else {
        final row = hit['row'] as Map;
        final course =
            _lectures.where((c) => c['video'] == row['video']).firstOrNull;
        final book = row['book'] as String?, page = row['page'] as int?;
        await _showSearchDetail(hit,
            onOpen: course != null
                ? () {
                    Navigator.pop(context);
                    _openLesson(course, focus: row['time'] as String?);
                  }
                : book != null && page != null
                    ? () {
                        Navigator.pop(context);
                        showLecturePage(context, book, page);
                      }
                    : null,
            openLabel: course != null ? '開啟原課程' : '開啟講義原文');
      }
    } catch (e) {
      _message('搜尋暫不可用：$e');
    }
  }

  Future<void> _showSearchDetail(OrganizerRow hit,
          {VoidCallback? onOpen, String openLabel = '開啟'}) async =>
      showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
                  title: Text('${hit['title']}'),
                  content: SizedBox(
                      width: 620,
                      child: SingleChildScrollView(
                          child: SelectableText(
                              '${hit['kind']}・${hit['person']}\n\n${hit['text']}'))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('關閉')),
                    if (onOpen != null)
                      FilledButton(onPressed: onOpen, child: Text(openLabel))
                  ]));
  Future<void> _openOrganizerTarget(String section, String id) async {
    if (section == 'divinations') {
      if (!_library.divinations.any((r) => r['id'] == id)) {
        throw StateError('占卦紀錄已不存在');
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => DivinationRecordsPage(
              store: _divinationStore(),
              data: _ziguaData(),
              chartSchool: _school,
              initialRecordId: id,
              onAskAi: _askDivinationAi)));
      return;
    }
    if (section == 'snapshots') {
      if (!_library.snapshots.any((s) => s['id'] == id)) {
        throw StateError('快照已不存在');
      }
      await _openSnapshots(initialId: id);
      return;
    }
    final event = _library.events.where((e) => e['id'] == id).firstOrNull;
    if (event == null) throw StateError('事件已不存在');
    final profile = event['profile'];
    final exact = _library.records
        .where((r) => LibraryData.identity(r) == profile)
        .firstOrNull;
    final aliases = _library.records
        .where(
            (r) => '${r['date']}|${r['gender']}|${r['place'] ?? ''}' == profile)
        .toList();
    final record = exact ?? (aliases.length == 1 ? aliases.single : null);
    zw.Chart? chart;
    if (record != null) {
      final date = DateTime.parse(record['date'] as String),
          time = (record['time'] as String).split(':').map(int.parse).toList();
      final clock =
              DateTime.utc(date.year, date.month, date.day, time[0], time[1]),
          place = record['place'] as String? ?? '';
      await _preparePlace(clock, place);
      final b = _effectiveBirth(clock, place).$1;
      chart = zw.chartFromSolar(
          b.year, b.month, b.day, b.hour, b.minute, record['gender'],
          school: zw.School.fromJson(Map<String, dynamic>.from(
              record['school'] as Map? ?? _school.toJson())),
          twinOrder: record['twinOrder'] as int? ?? 1);
    } else if (profile == _eventOwner) {
      chart = _chart;
    }
    if (!mounted) return;
    if (chart == null) {
      await _showSearchDetail({
        'title': event['title'],
        'kind': '事件',
        'person': '未連結命盤',
        'text':
            '${event['year']}・${event['notes'] ?? ''}\n驗證：${event['outcome'] ?? '待驗證'}'
      }, onOpen: () {
        Navigator.pop(context);
        _openFollowups(section: 'events', target: id);
      }, openLabel: '安排回驗');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EventLogPage(
            chart: chart!,
            ownerKey: '$profile',
            chartOfProfile: _eventChartOf,
            patterns: _effectivePatterns ?? _patterns,
            ownerLabel: '${record?['name'] ?? event['title']}',
            allEvents: _library.events,
            initialYear: event['year'],
            initialEventId: id,
            onSchedule: (target) =>
                _openFollowups(section: 'events', target: target),
            onSaveEvents: (events) async {
              if (!await _changeOrganized((d) {
                d.events = events;
                return d;
              })) {
                throw StateError('事件未儲存');
              }
            })));
  }

  Widget _followupReminder() {
    final pending = Organizer.pending(_library.toJson());
    if (_library.settings['reviewReminderEnabled'] == false ||
        pending.isEmpty) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
        onPressed: _openFollowups,
        icon: const Icon(Icons.fact_check_outlined),
        label: Text('有 ${pending.length} 項到期回驗待辦，查看清單'));
  }
}
