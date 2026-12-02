part of 'main.dart';

extension _ResearchFeatures on _ChartPageState {
  Future<zw.Chart> _researchChart(OrganizerRow record) async {
    final date = DateTime.parse(record['date']);
    final time = (record['time'] as String).split(':').map(int.parse).toList();
    final clock =
        DateTime.utc(date.year, date.month, date.day, time[0], time[1]);
    await _citiesReady;
    await _preparePlace(clock, record['place'] as String? ?? '');
    return _recordChart(record) ?? (throw StateError('無法讀取此命盤的排盤資料'));
  }

  void _openResearchTimeline() =>
      Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => ResearchTimelinePage(
            library: () => _library,
            loadChart: _researchChart,
            openRecord: _openOrganizerTarget),
      ));

  /// full：「完整報告匯出」，預選目前命盤並勾選全部主題
  Future<void> _openIntegratedReport({bool full = false}) async {
    try {
      final topics = _topics ??
          jsonDecode(await rootBundle.loadString('assets/topics.json'))
              as Map<String, dynamic>;
      final patterns = _effectivePatterns ??
          jsonDecode(await rootBundle.loadString('assets/patterns.json'))
              as Map<String, dynamic>;
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => IntegratedReportPage(
                library: () => _library,
                topics: {
                  for (final Map row in topics['topics'])
                    row['id']: row['title']
                },
                initialYear: _year ?? DateTime.now().year,
                supportsPdf: Platform.isAndroid || Platform.isIOS,
                initialRecord: _activeRecord.isEmpty ? null : LibraryData.identity(_activeRecord),
                allTopics: full,
                chartChapters:
                    (record, year, summary, selected, sources) async {
                  if (!summary && selected.isEmpty) return <String>[];
                  final chart = await _researchChart(record);
                  return [
                    if (summary)
                      [
                        '【命盤摘要】',
                        '${chart.bureau}・命宮 ${chart.ming.zhi}・身宮 ${chart.shen.zhi}',
                        researchPeriod(chart, year),
                      ].join('\n'),
                    for (final id in selected)
                      _researchTopicText(
                          tp.topicReport(chart, year, id, topics, patterns),
                          sources),
                  ];
                },
                export: (text, pdf) async {
                  if (pdf) {
                    if (await DeviceServices.savePdf(
                        'ziwei-integrated-report.pdf', text)) {
                      _message('整合報告已儲存');
                    }
                  } else {
                    await _saveResearchText(
                        'ziwei-integrated-report.txt', text, 'text/plain');
                  }
                },
                saveTemplates: (templates) async {
                  await _libraryController.update((data) {
                    data.settings['reportTemplates'] = templates;
                    return data;
                  });
                  if (mounted) _refresh(() {});
                },
              )));
    } catch (e) {
      _message('整合報告暫不可用：$e');
    }
  }

  String _researchTopicText(tp.TopicReport report, bool sources) => [
        '【流年主題・${report.title}】',
        report.question,
        report.verdict,
        for (final p in report.palaces)
          '${zw.pn(p.name)}・吉 ${p.good.score}/4・凶 ${p.bad.score}/4'
              '${p.steps.isEmpty ? '' : '\n${p.steps.map((s) => '${s.layer} ${s.zhi} ${s.mainStars.isEmpty ? s.borrowed.join('、') : s.mainStars.join('、')}').join('／')}'}',
        ...report.notes,
        if (sources) '出處 ${sourceText(report.source)}',
      ].join('\n');

  void _openStudyCards() => Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => StudyCardsPage(
            library: () => _library,
            materials: buildSearchIndex,
            write: (id, value, {correct}) async {
              await _libraryController.update((data) {
                if (value != null) {
                  if (!ResearchTools.validCard(value)) {
                    throw const FormatException('問題、答案或出處格式不正確');
                  }
                  final key = id.isNotEmpty
                      ? id
                      : '${ResearchTools.cardPrefix}${DateTime.now().microsecondsSinceEpoch}';
                  data.learning[key] = value;
                } else {
                  final previous = ResearchTools.cards(data.learning)[id];
                  if (previous == null || correct == null) {
                    throw StateError('這張複習卡已不存在');
                  }
                  data.learning[id] = ResearchTools.reviewed(previous, correct);
                }
                return data;
              });
              if (mounted) _refresh(() {});
            },
            openSource: (card) {
              final book = card['book'], page = card['page'];
              if (book is String && page is int) {
                showLecturePage(context, book, page);
              } else {
                final course = _lectures
                    .where((c) => c['video'] == card['video'])
                    .firstOrNull;
                if (course != null) {
                  _openLesson(course, focus: card['time'] as String?);
                } else if (card['video'] is int && card['time'] is String) {
                  _playCourseVideo(card['video'], card['time']);
                } else {
                  _message('請依出處查閱原教材');
                }
              }
            },
          )));

  CsvPlace? _csvPlace(String name) {
    if (ex.places.containsKey(name)) return (id: name, name: name);
    final custom = _library.places
        .where((p) => p['id'] == name || p['name'] == name)
        .toList();
    if (custom.length == 1) {
      return (id: custom.single['id'], name: custom.single['name']);
    }
    if (custom.length > 1) return null;
    final table = CityTable.instance;
    if (table == null) return null;
    final exact = table.byKey[name];
    if (exact != null) return (id: exact.key, name: exact.label);
    final key = cityKey(name);
    final found = table.cities
        .where((c) => [c.name, c.en, c.label].any((s) => cityKey(s) == key))
        .toList();
    return found.length == 1
        ? (id: found.single.key, name: found.single.label)
        : null;
  }

  Future<void> _openChartDataTools() async {
    await _citiesReady;
    if (!mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => ChartDataToolsPage(
              library: () => _library,
              ai: AiSettingsStore.read(_library.settings),
              categories: {
                ...SaveChartDialog.presetCategories,
                ..._customCategories,
              }.toList(),
              resolvePlace: _csvPlace,
              readCsv: Platform.isAndroid || Platform.isIOS || Platform.isWindows
                  ? () => DeviceServices.readBackup(csv: true)
                  : null,
              readXlsx: () async {
                if (Platform.isAndroid || Platform.isIOS) {
                  return DeviceServices.readXlsx();
                }
                if (Platform.isWindows) {
                  try {
                    return await DeviceServices.readXlsx();
                  } on MissingPluginException {
                    // 測試環境退回手動輸入路徑
                  }
                }
                if (!mounted) return null;
                final fields = await showDialog<Map<String, String>>(
                  context: context,
                  builder: (_) => const FieldsDialog(
                    title: '開啟本機 .xlsx 檔案',
                    fields: {'path': '完整檔案路徑（例如 C:\\Users\\…\\名單.xlsx）'},
                  ),
                );
                final rawPath = (fields?['path'] ?? '').trim().replaceAll('"', '');
                if (rawPath.isEmpty) return null;
                final f = File(rawPath);
                if (!await f.exists()) {
                  throw const FormatException('找不到指定的 .xlsx 檔案');
                }
                return f.readAsBytes();
              },
              exportTemplate: () => _saveResearchText(
                  'ziwei-import-template.csv',
                  '\uFEFF${ChartImport.template}',
                  'text/csv'),
              saveCsv: (rows) async {
                await _libraryController.update((data) {
                  ChartImport.apply(data, rows, _school.toJson());
                  return data;
                });
                if (mounted) _refresh(() {});
              },
              merge: (keep, other) async {
                final next = await _libraryController.update(
                    (data) => ChartImport.mergeDuplicate(data, keep, other));
                if (!mounted) return;
                if (_activeRecord['id'] == LibraryData.identity(other)) {
                  _applyInput(next.records.firstWhere((r) =>
                      LibraryData.identity(r) == LibraryData.identity(keep)));
                } else {
                  _refresh(() {});
                }
              },
            )));
  }

  Future<void> _saveResearchText(
      String filename, String text, String mime) async {
    try {
      if (await DeviceServices.saveText(filename, text, mime: mime)) {
        _message('檔案已儲存');
      }
      return;
    } on MissingPluginException {
      if (!Platform.isWindows) rethrow;
    }
    final dir = await getDownloadsDirectory();
    if (dir == null) throw StateError('找不到下載資料夾');
    final dot = filename.lastIndexOf('.');
    final path =
        '${dir.path}/${filename.substring(0, dot)}-${DateTime.now().microsecondsSinceEpoch}${filename.substring(dot)}';
    final file = await File(path).writeAsString(text);
    _message('已儲存至 ${file.path}');
  }
}
