part of 'main.dart';

extension _RectificationFeatures on _ChartPageState {
  String get _eventOwner =>
      _activeRecord['id'] as String? ??
      '${_currentInput()['date']}|$_gender|$_place';

  Future<void> _openEventRectification() async {
    final owner = _eventOwner;
    final c = _chart!;
    final selectedTraits = <String>{};
    final disabledEventIds = <String>{};
    var nearbyOnly = false;
    final hasSavedRecord =
        _savedCurrent != null || _activeRecord['id'] != null;
    final hasUnknownHour = _activeRecord['hourUnknown'] == true;
    const topics = {
      '感情': '夫妻',
      '工作': '官祿',
      '財務': '財帛',
      '不動產': '田宅',
      '健康': '疾厄',
      '遷移': '遷移',
      '父母': '父母',
      '子女': '子女',
      '手足': '兄弟',
      '人際': '交友',
      '心靈': '福德',
      '本命': '命宮',
    };
    bool isRectifiableEvent(Map<String, dynamic> e) {
      final year = e['year'];
      return year is int &&
          year >= c.birthY &&
          year <= 2600 &&
          const {'吉', '凶'}.contains(e['direction']) &&
          (e['palace'] as String? ?? '').isNotEmpty;
    }

    Future<Map<String, dynamic>?> eventDialog(
        [Map<String, dynamic>? old]) async {
      final values = await showDialog<Map<String, String>>(
          context: context,
          builder: (_) => FieldsDialog(
                  title: old == null ? '新增人生事件' : '編輯人生事件',
                  fields: const {
                    'title': '事件名稱',
                    'year': '發生年份',
                    'topic': '主題：感情、工作、財務、不動產、健康、遷移、父母、子女、手足、人際、心靈、本命',
                    'direction': '方向：吉（較順）或凶（受阻）',
                    'notes': '具體經過／可核實細節'
                  },
                  initial: {
                    'title': old?['title'] as String? ?? '',
                    'year': '${old?['year'] ?? _year ?? DateTime.now().year}',
                    'topic': topics.entries
                            .where((e) => e.value == old?['palace'])
                            .firstOrNull
                            ?.key ??
                        '工作',
                    'direction': old?['direction'] as String? ?? '吉',
                    'notes': old?['notes'] as String? ?? ''
                  },
                  multiline: const {
                    'notes'
                  }));
      if (values == null) return null;
      final year = int.tryParse(values['year']!);
      if (values['title']!.isEmpty ||
          year == null ||
          year < c.birthY ||
          year > 2600 ||
          !topics.containsKey(values['topic']) ||
          !['吉', '凶'].contains(values['direction'])) {
        _message('請填事件名稱、有效年份、清單中的主題，以及「吉」或「凶」');
        return null;
      }
      return {
        ...?old,
        ...values,
        'id': old?['id'] ?? 'event-${DateTime.now().microsecondsSinceEpoch}',
        'profile': owner,
        'year': year,
        'palace': topics[values['topic']],
        'outcome': old?['outcome'] ?? '待驗證',
      };
    }

    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
                  final events = _library.events
                      .where((e) => e['profile'] == owner)
                      .toList();
                  final activeEvents = events
                      .where((e) =>
                          isRectifiableEvent(e) &&
                          !disabledEventIds.contains(e['id'] as String? ?? ''))
                      .toList();
                  final saved = _library.assessments
                      .where((e) => e['profile'] == owner)
                      .toList();
                  final traitGroups = <String, List<RectifyTraitOption>>{};
                  for (final opt in rectifyTraitOptions) {
                    traitGroups.putIfAbsent(opt.category, () => []).add(opt);
                  }
                  return Scaffold(
                      appBar: AppBar(
                        title: const Text('定盤：人生事件驗證'),
                        actions: [
                          TextButton.icon(
                              key: const ValueKey('rectify-to-eventlog'),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _openEventLog();
                              },
                              icon: const Icon(Icons.event_note, size: 18),
                              label: const Text('事件日誌')),
                        ],
                      ),
                      body: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            const Text(
                                '可勾選個人事件日誌的重大年份事件，或搭配外貌／六親／婚姻／職業特徵核對候選時辰。符合項數用於比對，並非出生時辰的機率。'),
                            const SizedBox(height: 8),
                            const Text('一、人生事件（與事件日誌共用資料）',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            FilledButton.icon(
                                key: const ValueKey('rectify-add-event'),
                                icon: const Icon(Icons.add),
                                label: const Text('新增事件'),
                                onPressed: () async {
                                  final e = await eventDialog();
                                  if (e == null) return;
                                  _library.events.add(e);
                                  await _persistLibrary();
                                  if (ctx.mounted) update(() {});
                                }),
                            if (events.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Text(
                                    '尚無本盤事件紀錄。你可先新增事件、從右上「事件日誌」匯入管理，或直接勾選下方性格／六親特徵先做初步比對。',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: dk(const Color(0xFF6E675C)))),
                              ),
                            for (final e in events)
                              () {
                                final id = e['id'] as String? ?? '';
                                final valid = isRectifiableEvent(e);
                                final checked =
                                    valid && !disabledEventIds.contains(id);
                                return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Checkbox(
                                      key: ValueKey('rectify-event-check-$id'),
                                      value: checked,
                                      onChanged: !valid
                                          ? null
                                          : (v) => update(() {
                                                if (v == true) {
                                                  disabledEventIds.remove(id);
                                                } else {
                                                  disabledEventIds.add(id);
                                                }
                                              }),
                                    ),
                                    title: Text(
                                        '${e['year']} ${e['title']}（${e['direction']}）'),
                                    subtitle: Text(
                                        '${zw.pn(e['palace'] as String? ?? '')}${valid ? '' : '（年份需介於出生年後）'} · ${e['notes'] ?? ''}'),
                                    onTap: () async {
                                      final edited = await eventDialog(e);
                                      if (edited == null) return;
                                      _library.events = [
                                        for (final x in _library.events)
                                          if (x['id'] == e['id'])
                                            edited
                                          else
                                            x
                                      ];
                                      await _persistLibrary();
                                      if (ctx.mounted) update(() {});
                                    },
                                    trailing: IconButton(
                                        tooltip: '刪除事件',
                                        icon:
                                            const Icon(Icons.delete_outline),
                                        onPressed: () async {
                                          _library.events.removeWhere(
                                              (x) => x['id'] == e['id']);
                                          await _persistLibrary();
                                          if (ctx.mounted) update(() {});
                                        }));
                              }(),
                            const Divider(height: 20),
                            const Text('二、外貌、六親、婚姻與職業特徵（可單獨或搭配事件）',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 6),
                            for (final entry in traitGroups.entries) ...[
                              Text(entry.key,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: dk(const Color(0xFF6E675C)))),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final opt in entry.value)
                                    FilterChip(
                                      key: ValueKey('trait-${opt.id}'),
                                      label: Text(opt.label,
                                          style: const TextStyle(fontSize: 12)),
                                      tooltip: opt.hint,
                                      selected: selectedTraits.contains(opt.id),
                                      onSelected: (v) => update(() {
                                        if (v) {
                                          selectedTraits.add(opt.id);
                                        } else {
                                          selectedTraits.remove(opt.id);
                                        }
                                      }),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                            SwitchListTile(
                              key: const ValueKey('rectify-nearby-only'),
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                  '僅比對目前時間前後時辰（${zw.zhiChars[zw.hourZhi(_birthTime.hour)]}時 ±1 時辰）'),
                              subtitle: const Text(
                                  '已知大致時段、只想釐清相鄰時辰或早晚子交界時可開啟'),
                              value: nearbyOnly,
                              onChanged: (v) => update(() => nearbyOnly = v),
                            ),
                            if (activeEvents.isNotEmpty ||
                                selectedTraits.isNotEmpty)
                              FilledButton(
                                  key: const ValueKey('rectify-run'),
                                  onPressed: () async {
                                    List<RectifyCandidate> result;
                                    try {
                                      result = await scheduleRectification({
                                        'year': c.birthY,
                                        'month': c.birthM,
                                        'day': c.birthD,
                                        'gender': c.gender,
                                        'school': c.school.toJson(),
                                        'events': activeEvents,
                                        'traits': selectedTraits.toList(),
                                        'twinOrder': c.twinOrder,
                                      });
                                    } catch (e) {
                                      _message('無法比較這組條件：$e');
                                      return;
                                    }
                                    if (nearbyOnly) {
                                      final curZhi =
                                          zw.hourZhi(_birthTime.hour);
                                      result = result
                                          .where((r) => const {0, 1, 11}.contains(
                                              (zw.hourZhi(r.hour) -
                                                      curZhi +
                                                      12) %
                                                  12))
                                          .toList();
                                    }
                                    if (!ctx.mounted) return;
                                    final maxScore = result.isEmpty
                                        ? 0
                                        : result
                                            .map((r) => r.score)
                                            .reduce((a, b) => a > b ? a : b);
                                    Navigator.push(
                                        ctx,
                                        MaterialPageRoute<void>(
                                            builder: (resultContext) =>
                                                Scaffold(
                                                    appBar: AppBar(
                                                        title: const Text(
                                                            '時辰候選與事件證據')),
                                                    body: ListView(
                                                        padding:
                                                            const EdgeInsets
                                                                .all(16),
                                                        children: [
                                                          Text(
                                                              nearbyOnly
                                                                  ? '已篩選目前時辰前後 ±1 個時辰的候選（本頁使用目前門派設定）。'
                                                                  : '十二時辰中，子時分早子與晚子各列一個候選；本頁使用目前門派設定。'),
                                                          for (final r
                                                              in result)
                                                            ExpansionTile(
                                                                title: Text(
                                                                    '${r.label}　符合 ${r.score}/${r.total}${maxScore > 0 && r.score == maxScore ? ' ★ 推薦' : ''}'),
                                                                subtitle: Text(
                                                                    '命宮 ${zw.zhiChars[r.chart.mingIndex]}　${r.chart.bureau}${r.eventTotal > 0 && r.traitTotal > 0 ? ' · 事件 ${r.eventScore}/${r.eventTotal} · 特徵 ${r.traitScore}/${r.traitTotal}' : ''}'),
                                                                children: [
                                                                  () {
                                                                    final prof = inspectCandidateProfile(r.chart);
                                                                    return Container(
                                                                      width: double.infinity,
                                                                      margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                                                                      padding: const EdgeInsets.all(10),
                                                                      decoration: BoxDecoration(
                                                                        color: dk(const Color(0xFFF8F4EC)),
                                                                        borderRadius: BorderRadius.circular(8),
                                                                      ),
                                                                      child: Column(
                                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                                        children: [
                                                                          const Text('外貌與專項特徵核對',
                                                                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                                                          Text('・外貌：${prof.appearance.summary}',
                                                                              style: const TextStyle(fontSize: 11.5, height: 1.5)),
                                                                          for (final t in prof.appearance.traits)
                                                                            Text('　($t)', style: TextStyle(fontSize: 11, color: dk(const Color(0xFF6E675C)))),
                                                                          Text('・${prof.siblingsNote}', style: const TextStyle(fontSize: 11.5, height: 1.5)),
                                                                          Text('・${prof.marriageNote}', style: const TextStyle(fontSize: 11.5, height: 1.5)),
                                                                          Text('・${prof.careerNote}', style: const TextStyle(fontSize: 11.5, height: 1.5)),
                                                                        ],
                                                                      ),
                                                                    );
                                                                  }(),
                                                                  if (r.traitEvidence.isNotEmpty)
                                                                    Padding(
                                                                        padding: const EdgeInsets.all(8),
                                                                        child: Column(
                                                                            crossAxisAlignment: CrossAxisAlignment.start,
                                                                            children: [
                                                                              Text('已選特徵核對：${r.traitScore}/${r.traitTotal}',
                                                                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                                                                              for (final rule in r.traitEvidence)
                                                                                Text('${rule.ok ? '✓' : '—'} ${rule.rule}：${rule.detail}',
                                                                                    style: const TextStyle(fontSize: 12, height: 1.6)),
                                                                            ])),
                                                                  for (final evidence in r
                                                                      .evidence)
                                                                    Padding(
                                                                        padding: const EdgeInsets
                                                                            .all(
                                                                            8),
                                                                        child: Column(
                                                                            crossAxisAlignment:
                                                                                CrossAxisAlignment.start,
                                                                            children: [
                                                                              Text('${evidence.event['year']} ${evidence.event['title']}：${evidence.score}/${evidence.rules.length}'),
                                                                              for (final rule in evidence.rules)
                                                                                Text('${rule.ok ? '✓' : '—'} ${rule.rule}：${rule.detail}', style: const TextStyle(fontSize: 12, height: 1.6)),
                                                                            ])),
                                                                  TextButton(
                                                                      onPressed:
                                                                          () async {
                                                                        final note = await showDialog<Map<String, String>>(
                                                                            context:
                                                                                ctx,
                                                                            builder: (_) =>
                                                                                const FieldsDialog(title: '儲存定盤判讀', fields: {
                                                                                  'note': '判斷依據與待查事項'
                                                                                }, multiline: {
                                                                                  'note'
                                                                                }));
                                                                        if (note ==
                                                                            null) {
                                                                          return;
                                                                        }
                                                                        final parts = <String>[
                                                                          if (r.traitEvidence.isNotEmpty)
                                                                            '已選特徵 ${r.traitScore}/${r.traitTotal}\n${r.traitEvidence.map((rule) => '${rule.ok ? '✓' : '—'} ${rule.rule}：${rule.detail}').join('\n')}',
                                                                          ...r.evidence.map((e) =>
                                                                              '${e.event['year']} ${e.event['title']} ${e.score}/${e.rules.length}\n${e.rules.map((rule) => '${rule.ok ? '✓' : '—'} ${rule.rule}：${rule.detail}').join('\n')}'),
                                                                        ];
                                                                        final summary = parts.join('\n\n');
                                                                        _library
                                                                            .assessments
                                                                            .add({
                                                                          'id':
                                                                              'assessment-${DateTime.now().microsecondsSinceEpoch}',
                                                                          'profile':
                                                                              owner,
                                                                          'hour':
                                                                              r.hour,
                                                                          'label':
                                                                              r.label,
                                                                          'score':
                                                                              r.score,
                                                                          'total':
                                                                              r.total,
                                                                          'traits':
                                                                              selectedTraits.toList(),
                                                                          'school': c
                                                                              .school
                                                                              .toJson(),
                                                                          'note':
                                                                              note['note'],
                                                                          'summary':
                                                                              summary,
                                                                          'savedAt':
                                                                              DateTime.now().toIso8601String()
                                                                        });
                                                                        await _persistLibrary();
                                                                        if (ctx
                                                                            .mounted) {
                                                                          update(
                                                                              () {});
                                                                        }
                                                                        _message(
                                                                            '定盤判讀已儲存');
                                                                      },
                                                                      child: const Text(
                                                                          '儲存這份判讀')),
                                                                  Wrap(
                                                                    spacing: 8,
                                                                    runSpacing: 6,
                                                                    children: [
                                                                      OutlinedButton(
                                                                          key: ValueKey('rectify-apply-${r.hour}'),
                                                                          onPressed: () async {
                                                                            Navigator.pop(resultContext);
                                                                            Navigator.pop(ctx);
                                                                            _birthDate = DateTime(c.birthY, c.birthM, c.birthD);
                                                                            await _applyRectifiedTime(r.hour, 30);
                                                                          },
                                                                          child: const Text('套用此候選（排盤時間）')),
                                                                      if (hasSavedRecord)
                                                                        FilledButton.icon(
                                                                            key: ValueKey('rectify-apply-save-${r.hour}'),
                                                                            onPressed: () async {
                                                                              Navigator.pop(resultContext);
                                                                              Navigator.pop(ctx);
                                                                              await _applyRectifiedTime(r.hour, 30, saveToRecord: true);
                                                                            },
                                                                            icon: const Icon(Icons.save_outlined, size: 16),
                                                                            label: Text(hasUnknownHour
                                                                                ? '套用並更新已存命盤（解除時辰不詳）'
                                                                                : '套用並更新已存命盤')),
                                                                    ],
                                                                  ),
                                                                ]),
                                                        ]))));
                                  },
                                  child: const Text('比較候選時辰')),
                            if (activeEvents.isNotEmpty ||
                                selectedTraits.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                    '目前納入：事件 ${activeEvents.length} 件、特徵 ${selectedTraits.length} 項（新增／編輯事件將同步存回事件日誌）',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: dk(const Color(0xFF6E675C)))),
                              ),
                            const SizedBox(height: 8),
                            const Text('事件與備註保存在本機，包含於完整備份。'),
                            if (saved.isNotEmpty)
                              const Text('已儲存的定盤判讀',
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                            for (final row in saved)
                              ExpansionTile(
                                  title: Text(
                                      '${row['label']}　${row['score']}/${row['total']}'),
                                  subtitle: Text('${row['savedAt']}'),
                                  children: [
                                    Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: SelectableText(
                                            '${row['note'] ?? ''}\n${row['summary'] ?? ''}'))
                                  ]),
                          ]));
                })));
  }
}
