part of 'main.dart';

extension _PersonalFeatures on _ChartPageState {
  Widget _boundaryShortcut() => _hint.contains('交界')
      ? TextButton.icon(
          onPressed: _openBoundaryCompare,
          icon: const Icon(Icons.compare_arrows),
          label: const Text('比較前後時辰'))
      : const SizedBox.shrink();
  Future<void> _openSnapshots({String? initialId}) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AiSnapshotsPage(
            initialId: initialId,
            onSchedule: (id) =>
                _openFollowups(section: 'snapshots', target: id),
            library: () => _library,
            save: (next) => _persistLibrary(next),
            onOpenEvents: (snapshot) async {
              final input = Map<String, dynamic>.from(snapshot['input'] as Map);
              final date = DateTime.parse(input['date'] as String);
              final time =
                  (input['time'] as String).split(':').map(int.parse).toList();
              DateTime? fallback;
              if (snapshot['effectiveBirth'] == null) {
                final clock = DateTime.utc(
                    date.year, date.month, date.day, time[0], time[1]);
                await _preparePlace(clock, input['place'] as String? ?? '');
                fallback =
                    _effectiveBirth(clock, input['place'] as String? ?? '', dst: input['dstOverride'] as bool?).$1;
              }
              if (!mounted) return;
              final archivedChart =
                  snapshotChart(snapshot, fallbackBirth: fallback);
              await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => EventLogPage(
                      chart: archivedChart,
                      ownerKey: snapshot['profile'] as String,
                      chartOfProfile: _eventChartOf,
                      patterns: _effectivePatterns ?? _patterns,
                      ownerLabel: '${input['name'] ?? input['date']}',
                      allEvents: _library.events,
                      initialYear: (snapshot['overlayYear'] as int?) ??
                          _year ??
                          DateTime.now().year,
                      onSchedule: (id) =>
                          _openFollowups(section: 'events', target: id),
                      onSaveEvents: (events) async {
                        final next = PersonalData.copy(_library);
                        next.events = events;
                        await _persistLibrary(next);
                      })));
            })));
  }

  ChartView _comparisonView(DateTime birth, zw.School school) {
    final engine = ChartController();
    try {
      return engine.calculate(birth, _gender, school, _twinOrder,
          year: _year, month: _fm, leap: _fmLeap, day: _fd, hour: _fh);
    } finally {
      engine.dispose();
    }
  }

  Future<void> _openBoundaryCompare({bool initialSolarTerm = false}) async {
    try {
      final clock = DateTime.utc(_birthDate.year, _birthDate.month,
          _birthDate.day, _birthTime.hour, _birthTime.minute);
      await _preparePlace(clock, _place);
      final (birth, _) = _effectiveBirth(clock, _place);
      final clocks = boundaryClocks(clock, birth);
      final candidates = <ComparisonCandidate>[];
      for (var i = 0; i < clocks.length; i++) {
        final c = clocks[i];
        if (c.year < 1600 || c.year > 2600) continue;
        await _preparePlace(c, _place);
        final (effective, _) = _effectiveBirth(c, _place);
        if (effective.year < 1600 || effective.year > 2600) continue;
        candidates.add(ComparisonCandidate(['前一時辰', '目前輸入', '後一時辰'][i],
            _comparisonView(effective, _school), c, effective));
      }
      SolarTermCompareBundle? solarTerm;
      try {
        final nearest = bz.nearestJie(birth);
        final termClocks =
            solarTermBoundaryClocks(clock, birth, nearest.term.at);
        final lichunSchool = nearest.isLichun && _school.yearSwitch != '立春'
            ? zw.School.fromJson({..._school.toJson(), 'yearSwitch': '立春'})
            : null;
        final termCandidates = <ComparisonCandidate>[];
        final labels = [
          '${nearest.term.name}前（−5分）',
          '目前輸入',
          '${nearest.term.name}後（+5分）',
        ];
        for (var i = 0; i < termClocks.length; i++) {
          final c = termClocks[i];
          if (c.year < 1600 || c.year > 2600) continue;
          await _preparePlace(c, _place);
          final (effective, _) = _effectiveBirth(c, _place);
          if (effective.year < 1600 || effective.year > 2600) continue;
          termCandidates.add(ComparisonCandidate(
            labels[i],
            _comparisonView(effective, _school),
            c,
            effective,
            lichunView: lichunSchool == null
                ? null
                : _comparisonView(effective, lichunSchool),
          ));
        }
        if (termCandidates.length >= 2) {
          solarTerm = SolarTermCompareBundle(
            term: nearest.term,
            signedMinutes: nearest.signedMinutes,
            isLichun: nearest.isLichun,
            precisionNote: bz.solarTermPrecisionNote(birth.year),
            currentYearSwitch: _school.yearSwitch,
            candidates: termCandidates,
          );
        }
      } catch (_) {}
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => BoundaryComparePage(
              candidates: candidates,
              solarTerm: solarTerm,
              initialSolarTerm: initialSolarTerm,
              onApply: (c) {
                _birthDate = DateTime(c.clock.year, c.clock.month, c.clock.day);
                _birthTime =
                    TimeOfDay(hour: c.clock.hour, minute: c.clock.minute);
                Navigator.pop(context);
                _rebuild();
              })));
    } catch (e) {
      _message('交界比較暫不可用：$e');
    }
  }

  Future<void> _openSchoolCompare() async {
    try {
      final clock = DateTime.utc(_birthDate.year, _birthDate.month,
          _birthDate.day, _birthTime.hour, _birthTime.minute);
      await _preparePlace(clock, _place);
      final (birth, _) = _effectiveBirth(clock, _place);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => SchoolComparePage(
              school: _school,
              buildView: (s) => _comparisonView(birth, s),
              presets: () =>
                  ((_library.settings['schoolPresets'] as List?) ?? [])
                      .map((p) => Map<String, dynamic>.from(p as Map))
                      .toList(),
              onSavePreset: (name, school) async {
                final next = PersonalData.copy(_library);
                final presets = (next.settings['schoolPresets'] as List? ?? [])
                    .where((p) => p['name'] != name)
                    .toList();
                next.settings['schoolPresets'] = [
                  {'name': name, 'school': school.toJson()},
                  ...presets
                ].take(40).toList();
                return _persistLibrary(next);
              },
              onApply: (school) async {
                final next = PersonalData.copy(_library);
                next.settings.addAll(school.toJson());
                if (!await _persistLibrary(next)) return false;
                _school = school;
                _rebuild();
                return true;
              })));
    } catch (e) {
      _message('門派比較暫不可用：$e');
    }
  }

  Widget _backupReminder() =>
      Column(children: [_backupStatusReminder(), _followupReminder()]);

  Widget _backupStatusReminder() {
    if (!_userDataReady ||
        (_library.records.isEmpty &&
            _library.snapshots.isEmpty &&
            _library.events.isEmpty)) {
      return const SizedBox.shrink();
    }
    final status = PersonalData.status(_library);
    if (!status.enabled || !status.overdue) return const SizedBox.shrink();
    return TextButton.icon(
        onPressed: _openRecords,
        icon: const Icon(Icons.backup_outlined),
        label: Text('尚有 ${status.changed} 項變更未備份，查看備份狀態'));
  }

  Future<void> _exportSelected(Set<String> ids) async {
    final data = PersonalData.copy(_library);
    final selected = ids.toSet();
    var notes = true, events = true;
    final names = data.records
        .where((r) => selected.contains(LibraryData.identity(r)))
        .map(recordLabel)
        .toList();
    if (names.isEmpty) return;
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                  title: Text('匯出 ${names.length} 張命盤'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(names.join('、')),
                    CheckboxListTile(
                        title: const Text('包含命盤備註與宮位筆記'),
                        value: notes,
                        onChanged: (v) => update(() => notes = v == true)),
                    CheckboxListTile(
                        title: const Text('包含這些命盤的事件與定盤紀錄'),
                        value: events,
                        onChanged: (v) => update(() => events = v == true)),
                    const Text('此檔案只含勾選命盤及必要出生地資料，可在 App 或 PWA 還原。'),
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('確認匯出'))
                  ],
                )));
    if (ok != true) return;
    final subset = PersonalData.subset(data, selected,
        includeNotes: notes, includeEvents: events);
    try {
      final name =
          'ziwei-selected-${DateTime.now().millisecondsSinceEpoch}.json';
      try {
        if (await DeviceServices.saveText(name, subset.backup())) {
          _message('已匯出 ${names.length} 張指定命盤');
        }
      } on MissingPluginException {
        final dir = await getTemporaryDirectory();
        final file =
            await File('${dir.path}/$name').writeAsString(subset.backup());
        await SharePlus.instance
            .share(ShareParams(files: [XFile(file.path)], text: '指定命盤備份'));
      }
    } catch (e) {
      _message('匯出未完成：$e');
    }
  }
}
