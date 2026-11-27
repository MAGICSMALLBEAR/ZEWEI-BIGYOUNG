part of 'main.dart';

extension _LearningFeatures on _ChartPageState {
  Map<String, dynamic> _learn(String key) =>
      Map<String, dynamic>.from(_library.learning[key] as Map? ?? {});
  Future<void> _setLearning(String key, Map<String, dynamic> values) async {
    _library.learning[key] = {
      ..._learn(key),
      ...values,
      'updatedAt': DateTime.now().toUtc().toIso8601String()
    };
    await _persistLibrary();
  }

  void _openQuiz() => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => QuizPage(
              current: _chart,
              records: _history,
              chartOf: _recordChart,
              school: _school,
              learning: () => _library.learning,
              save: () async => _persistLibrary(),
              year: DateTime.now().year)));

  void _openPractice() => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => PracticeListPage(learning: () => _library.learning, save: () async => _persistLibrary())));

  void _openStudyMarks() => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => StudyMarksPage(
              learning: () => _library.learning,
              save: () async => _persistLibrary(),
              playVideo: _playCourseVideo)));

  Future<void> _openSearch() async {
    final items = await buildSearchIndex();
    if (!mounted) return;
    Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => ContentSearchPage(
                items: items,
                onOpen: (item) {
                  if (item.video != null) {
                    final course = _lectures
                        .where((e) => e['video'] == item.video)
                        .firstOrNull;
                    if (course != null) {
                      _openLesson(course, focus: item.time);
                      return;
                    }
                  }
                  showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (ctx) => SafeArea(
                          child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: SizedBox(
                                  height: MediaQuery.sizeOf(ctx).height * .8,
                                  child: SingleChildScrollView(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(item.title,
                                            style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold)),
                                        SelectableText(item.source,
                                            style: TextStyle(
                                                color: dk(Colors.grey))),
                                        const Divider(),
                                        SelectableText(item.text),
                                      ]))))));
                })));
  }

  Widget _sectionCard(Map<String, dynamic> course, Map<String, dynamic> section,
      StateSetter update) {
    final key = 'section:${course['video']}:${section['time']}';
    final state = _learn(key);
    final video = course['video'] as int;
    // 這一節的影片筆記：從本節起點到下一節起點（第一節從 0 秒起）
    final sections = (course['sections'] as List).cast<Map>();
    final at = sections.indexWhere((s) => s['time'] == section['time']);
    final from = at <= 0 ? 0 : StudyMarks.parseTime(section['time'] as String) ?? 0;
    final to = at >= 0 && at + 1 < sections.length
        ? StudyMarks.parseTime(sections[at + 1]['time'] as String) ?? StudyMarks.maxSeconds + 1
        : StudyMarks.maxSeconds + 1;
    final notes = StudyMarks.videoNotes(_library.learning, video)
        .where((e) => (e.value['seconds'] as int) >= from && (e.value['seconds'] as int) < to)
        .toList();
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${section['time']}　${section['title']}',
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          Text((section['points'] as List).join('\n'),
              style: const TextStyle(fontSize: 12, height: 1.6)),
          Wrap(spacing: 4, children: [
            TextButton.icon(
                onPressed: () => _playCourseVideo(
                    course['video'] as int, section['time'] as String,
                    onSaved: () {
                      if (mounted) update(() {});
                    }),
                icon: const Icon(Icons.play_circle_outline, size: 18),
                label: Text('播放 ${section['time']}')),
            TextButton.icon(
                onPressed: () async {
                  await _setLearning(key, {'read': state['read'] != true});
                  if (mounted) update(() {});
                },
                icon: Icon(
                    state['read'] == true
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    size: 18),
                label: Text(state['read'] == true ? '已讀' : '標記已讀')),
            IconButton(
                tooltip: '收藏分節',
                icon: Icon(state['favorite'] == true
                    ? Icons.bookmark
                    : Icons.bookmark_border),
                onPressed: () async {
                  await _setLearning(
                      key, {'favorite': state['favorite'] != true});
                  if (mounted) update(() {});
                }),
            TextButton(
                onPressed: () async {
                  final value = await showDialog<Map<String, String>>(
                      context: context,
                      builder: (_) => FieldsDialog(
                          title: '分節筆記',
                          fields: const {'note': '我的筆記'},
                          initial: {'note': state['note'] as String? ?? ''},
                          multiline: const {'note'}));
                  if (value != null) {
                    await _setLearning(key, value);
                    if (mounted) update(() {});
                  }
                },
                child: const Text('筆記')),
            TextButton.icon(
                key: ValueKey('video-note-add-$video-${section['time']}'),
                onPressed: () async {
                  final start = _lastVideoPos[video] ?? StudyMarks.parseTime(section['time'] as String) ?? 0;
                  final r = await showVideoNoteDialog(context, video, start);
                  if (r == null) return;
                  final e = StudyMarks.videoNote(video, r.seconds, r.note);
                  _library.learning[e.key] = e.value;
                  await _persistLibrary();
                  if (mounted) update(() {});
                },
                icon: const Icon(Icons.more_time, size: 18),
                label: const Text('記一筆')),
          ]),
          if ((state['note'] ?? '') != '')
            Text('我的筆記：${state['note']}',
                style: TextStyle(color: dk(const Color(0xFF14508C)), height: 1.5)),
          for (final e in notes)
            Row(key: ValueKey('video-note-${e.key}'), children: [
              TextButton(
                  key: ValueKey('video-note-play-${e.key}'),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => _playCourseVideo(video, StudyMarks.formatTime(e.value['seconds'] as int)),
                  child: Text('▶ ${StudyMarks.formatTime(e.value['seconds'] as int)}')),
              Expanded(
                  child: Text('${e.value['note']}',
                      style: TextStyle(fontSize: 12, height: 1.5, color: dk(const Color(0xFF14508C))))),
              IconButton(
                  key: ValueKey('video-note-del-${e.key}'),
                  tooltip: '刪除這筆',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () async {
                    _library.learning[e.key] = StudyMarks.removed(e.value);
                    await _persistLibrary();
                    if (mounted) update(() {});
                  }),
            ]),
        ]));
  }

  List<Widget> _courseTiles(String? topic, StateSetter update,
          {String filter = '全部'}) =>
      [
        for (final course in _lectures.where(
            (e) => topic == null || (e['topics'] as List).contains(topic)))
          if (filter == '全部' ||
              (filter == '收藏' &&
                  (_learn('course:${course['video']}')['favorite'] == true ||
                      (course['sections'] as List).any((s) =>
                          _learn('section:${course['video']}:${s['time']}')[
                              'favorite'] ==
                          true))) ||
              (filter == '未讀' &&
                  (course['sections'] as List).any((s) =>
                      _learn(
                          'section:${course['video']}:${s['time']}')['read'] !=
                      true)))
            ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                    '第 ${course['lesson']} 節　${course['title']}（影片 ${course['video']}）',
                    style: const TextStyle(fontSize: 13)),
                children: [
                  if (course['summary'] is String)
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Text(course['summary'],
                            style: const TextStyle(fontSize: 12, height: 1.6))),
                  Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                            '已讀 ${(course['sections'] as List).where((s) => _learn('section:${course['video']}:${s['time']}')['read'] == true).length}/${(course['sections'] as List).length}'),
                        IconButton(
                            tooltip: '收藏課程',
                            icon: Icon(_learn('course:${course['video']}')[
                                        'favorite'] ==
                                    true
                                ? Icons.star
                                : Icons.star_border),
                            onPressed: () async {
                              final k = 'course:${course['video']}';
                              await _setLearning(k,
                                  {'favorite': _learn(k)['favorite'] != true});
                              if (mounted) update(() {});
                            }),
                        TextButton(
                            onPressed: () => _openLesson(course),
                            child: const Text('開啟課程')),
                      ]),
                  for (final section in (course['sections'] as List)
                      .cast<Map<String, dynamic>>())
                    _sectionCard(course, section, update),
                ]),
      ];

  void _openCourseLibrary() {
    var filter = '全部';
    _sheet<void>((ctx, update) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('吳明光課程大綱',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const Text('課程摘要、分節回看、收藏與筆記。學習紀錄會包含在完整備份。',
              style: TextStyle(fontSize: 12)),
          Wrap(spacing: 6, children: [
            for (final f in ['全部', '收藏', '未讀'])
              ChoiceChip(
                  label: Text(f),
                  selected: filter == f,
                  onSelected: (_) => update(() => filter = f))
          ]),
          ..._courseTiles(null, update, filter: filter),
        ]));
  }

  void _openLesson(Map<String, dynamic> course, {String? focus}) {
    Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (ctx) => StatefulBuilder(
                builder: (ctx, update) => Scaffold(
                      appBar: AppBar(
                          title: Text(
                              '第 ${course['lesson']} 節　${course['title']}')),
                      body: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text(course['summary'] as String? ?? ''),
                            const Divider(),
                            if (focus != null) ...[
                              const Text('搜尋定位',
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                              for (final s in (course['sections'] as List)
                                  .cast<Map<String, dynamic>>()
                                  .where((s) => s['time'] == focus))
                                _sectionCard(course, s, update),
                              const Divider(),
                              const Text('全課內容'),
                            ],
                            for (final s in (course['sections'] as List)
                                .cast<Map<String, dynamic>>())
                              _sectionCard(course, s, update),
                          ]),
                    ))));
  }
}
