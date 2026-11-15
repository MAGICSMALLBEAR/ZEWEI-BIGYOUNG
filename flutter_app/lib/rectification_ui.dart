part of 'main.dart';

extension _RectificationFeatures on _ChartPageState {
  String get _eventOwner =>
      _activeRecord['id'] as String? ??
      '${_currentInput()['date']}|$_gender|$_place';

  Future<void> _openEventRectification() async {
    final owner = _eventOwner;
    final c = _chart!;
    const topics = {
      '感情': '夫妻',
      '工作': '官祿',
      '財務': '財帛',
      '健康': '疾厄',
      '父母': '父母',
      '子女': '子女',
      '手足': '兄弟',
      '人際': '交友',
      '心靈': '福德'
    };
    Future<Map<String, dynamic>?> eventDialog(
        [Map<String, dynamic>? old]) async {
      final values = await showDialog<Map<String, String>>(
          context: context,
          builder: (_) => FieldsDialog(
                  title: old == null ? '新增人生事件' : '編輯人生事件',
                  fields: const {
                    'title': '事件名稱',
                    'year': '發生年份',
                    'topic': '主題：感情、工作、財務、健康、父母、子女、手足、人際、心靈',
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
          year > 2100 ||
          !topics.containsKey(values['topic']) ||
          !['吉', '凶'].contains(values['direction'])) {
        _message('請填事件名稱、有效年份、清單中的主題，以及「吉」或「凶」');
        return null;
      }
      return {
        ...values,
        'id': old?['id'] ?? 'event-${DateTime.now().microsecondsSinceEpoch}',
        'profile': owner,
        'year': year,
        'palace': topics[values['topic']]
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
                  final saved = _library.assessments
                      .where((e) => e['profile'] == owner)
                      .toList();
                  return Scaffold(
                      appBar: AppBar(title: const Text('定盤：人生事件驗證')),
                      body: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            const Text(
                                '先記錄能確認年份的人生事件，再比較候選時辰符合哪些規則。符合項數用於比對，並非出生時辰的機率。'),
                            FilledButton.icon(
                                icon: const Icon(Icons.add),
                                label: const Text('新增事件'),
                                onPressed: () async {
                                  final e = await eventDialog();
                                  if (e == null) return;
                                  _library.events.add(e);
                                  await _persistLibrary();
                                  if (ctx.mounted) update(() {});
                                }),
                            for (final e in events)
                              ListTile(
                                  title: Text(
                                      '${e['year']} ${e['title']}（${e['direction']}）'),
                                  subtitle: Text(
                                      '${zw.pn(e['palace'] as String? ?? '')} · ${e['notes'] ?? ''}'),
                                  onTap: () async {
                                    final edited = await eventDialog(e);
                                    if (edited == null) return;
                                    _library.events = [
                                      for (final x in _library.events)
                                        if (x['id'] == e['id']) edited else x
                                    ];
                                    await _persistLibrary();
                                    if (ctx.mounted) update(() {});
                                  },
                                  trailing: IconButton(
                                      tooltip: '刪除事件',
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () async {
                                        _library.events.removeWhere(
                                            (x) => x['id'] == e['id']);
                                        await _persistLibrary();
                                        if (ctx.mounted) update(() {});
                                      })),
                            if (events.isNotEmpty)
                              FilledButton(
                                  onPressed: () async {
                                    List<RectifyCandidate> result;
                                    try {
                                      result = await scheduleRectification({
                                        'year': c.birthY,
                                        'month': c.birthM,
                                        'day': c.birthD,
                                        'gender': c.gender,
                                        'school': c.school.toJson(),
                                        'events': events
                                      });
                                    } catch (e) {
                                      _message('無法比較這組事件：$e');
                                      return;
                                    }
                                    if (!ctx.mounted) return;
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
                                                          const Text(
                                                              '十二時辰中，子時分早子與晚子各列一個候選；本頁使用目前門派設定。'),
                                                          for (final r
                                                              in result)
                                                            ExpansionTile(
                                                                title: Text(
                                                                    '${r.label}　符合 ${r.score}/${r.total}'),
                                                                subtitle: Text(
                                                                    '命宮 ${zw.zhiChars[r.chart.mingIndex]}　${r.chart.bureau}'),
                                                                children: [
                                                                  () {
                                                                    final prof = inspectCandidateProfile(r.chart);
                                                                    return Container(
                                                                      width: double.infinity,
                                                                      margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                                                                      padding: const EdgeInsets.all(10),
                                                                      decoration: BoxDecoration(
                                                                        color: const Color(0xFFF8F4EC),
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
                                                                            Text('　($t)', style: const TextStyle(fontSize: 11, color: Color(0xFF6E675C))),
                                                                          Text('・${prof.siblingsNote}', style: const TextStyle(fontSize: 11.5, height: 1.5)),
                                                                          Text('・${prof.marriageNote}', style: const TextStyle(fontSize: 11.5, height: 1.5)),
                                                                          Text('・${prof.careerNote}', style: const TextStyle(fontSize: 11.5, height: 1.5)),
                                                                        ],
                                                                      ),
                                                                    );
                                                                  }(),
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
                                                                        final summary = r
                                                                            .evidence
                                                                            .map((e) =>
                                                                                '${e.event['year']} ${e.event['title']} ${e.score}/${e.rules.length}\n${e.rules.map((rule) => '${rule.ok ? '✓' : '—'} ${rule.rule}：${rule.detail}').join('\n')}')
                                                                            .join('\n\n');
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
                                                                  OutlinedButton(
                                                                      onPressed:
                                                                          () {
                                                                        Navigator.pop(
                                                                            resultContext);
                                                                        Navigator.pop(
                                                                            ctx);
                                                                        _birthDate = DateTime(
                                                                            c.birthY,
                                                                            c.birthM,
                                                                            c.birthD);
                                                                        _birthTime = TimeOfDay(
                                                                            hour:
                                                                                r.hour,
                                                                            minute: 30);
                                                                        _place =
                                                                            '';
                                                                        _rebuild();
                                                                      },
                                                                      child: const Text(
                                                                          '套用此候選（排盤時間）')),
                                                                ]),
                                                        ]))));
                                  },
                                  child: const Text('比較候選時辰')),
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
