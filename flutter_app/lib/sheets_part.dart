part of 'main.dart';

// 底部面板、課程大綱、定盤與合盤（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _SheetsUi on _ChartPageState {
  // ------------------------------------------------------------ 階段 8：紀錄、定盤、合盤
  Future<T?> _sheet<T>(Widget Function(BuildContext, StateSetter) body) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        constraints: _wide ? const BoxConstraints(maxWidth: 760) : null,
        builder: (context) => StatefulBuilder(
          builder: (context, setSheet) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.7,
            maxChildSize: 0.92,
            builder: (context, scroll) => SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: body(context, setSheet),
            ),
          ),
        ),
      );

  /// 課程大綱：topic 給主題 id 只列相關集數
  List<Widget> _lectureTiles(String? topic) => [
        ValueListenableBuilder<int>(
            valueListenable: _libraryRevision,
            builder: (_, value, child) =>
                Column(children: _courseTiles(topic, (fn) => _refresh(fn))))
      ];

  void _openLectures() => _openCourseLibrary();

  void _openHistory() => _openRecords();

  void _openRectify() {
    final c = _chart!;
    final list =
        ex.rectify(c.birthY, c.birthM, c.birthD, _gender, _geng, _school);
    String names(List<String> a) => a.isEmpty ? '空宮' : a.join();
    _sheet<void>((context, setSheet) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('定盤：十二時辰比對',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _openEventRectification();
              },
              icon: const Icon(Icons.fact_check),
              label: const Text('以人生事件驗證時辰')),
          Text(
              '簡少年 Ch22：以事件為核心推敲、以父母職業輔助推敲。對照個性（命宮）、父母、兄弟狀況，'
              '挑最像的時辰；點選即改用該時辰（以真太陽時計）。',
              style: TextStyle(
                  fontSize: 11, height: 1.6, color: dk(const Color(0xFF8A8378)))),
          const SizedBox(height: 8),
          for (var z = 0; z < 12; z++) ...[
            () {
              final candChart = zw.chartFromSolar(
                  c.birthY, c.birthM, c.birthD, z * 2, 0, _gender,
                  geng: _geng, school: _school);
              final prof = inspectCandidateProfile(candChart);
              return Card(
                color: z == c.hourZhiIndex ? dk(const Color(0xFFFBF3DF)) : null,
                child: ListTile(
                  dense: true,
                  title: Text(
                      '${list[z].zhi}時（${_ChartPageState._two(z == 0 ? 23 : z * 2 - 1)}:00–${_ChartPageState._two(z * 2 + 1)}:00）'
                      '　命宮${list[z].ming}：${names(list[z].mingStars)}'),
                  subtitle: Text(
                      '身宮 ${zw.pn(list[z].shen)}　${list[z].bureau}　父母 ${names(list[z].parents)}　兄弟 ${names(list[z].siblings)}\n'
                      '外貌：${prof.appearance.summary}\n'
                      '${prof.siblingsNote}\n${prof.marriageNote}\n${prof.careerNote}'),
                  onTap: () {
                    Navigator.of(context).pop();
                    _birthDate = DateTime(c.birthY, c.birthM, c.birthD);
                    _birthTime = TimeOfDay(hour: z * 2, minute: z == 0 ? 30 : 0);
                    _place = '';
                    _rebuild();
                  },
                ),
              );
            }(),
          ],
        ]));
  }

  /// 時辰不詳：12 時辰都成立的部分、生年四化落宮與各宮主星的可能分布
  void _openUnknownHour() {
    final u = uh.unknownHour(_birthDate.year, _birthDate.month, _birthDate.day, _gender,
        school: _school, twinOrder: _twinOrder);
    final c0 = u.charts.first;
    final pillars = bz.baziPillars(c0).take(3).map(bz.gz).join(' ');
    final muted = TextStyle(fontSize: 11, height: 1.6, color: dk(const Color(0xFF8A8378)));
    const head = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 64, child: Text(k, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
            Expanded(child: Text(v, style: const TextStyle(fontSize: 13, height: 1.5))),
          ]),
        );
    _sheet<void>((context, setSheet) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('時辰不詳', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          Text(
              '${_birthDate.year}-${_ChartPageState._two(_birthDate.month)}-${_ChartPageState._two(_birthDate.day)}　$_gender：'
              '把子時到亥時 12 張盤都排出來比較。宮位要靠時辰才能定，下面先列出不論哪個時辰都成立的部分，'
              '再列各宮在 12 個時辰下可能的主星。想確定時辰請用「定盤」。',
              style: muted),
          TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _openRectify();
              },
              icon: const Icon(Icons.manage_history),
              label: const Text('去定盤（十二時辰逐一比對、以人生事件驗證）')),
          TextButton.icon(
              key: const ValueKey('uh-ask-ai'),
              onPressed: () async {
                Navigator.pop(context);
                final kb = await _kbFuture;
                if (!mounted) return;
                _openAiAssistant(
                  kb,
                  initialTab: 1,
                  chartDoc: uh.unknownHourText(u, _gender),
                  customTitle: 'AI 時辰不詳問答',
                  contextNote: '提問只附上 12 個時辰都成立的部分與各宮主星分布，不附任何單一時辰的命盤；'
                      '盤面時間是暫填，所以預設不附教材條目',
                  customQuickPrompts: const [
                    '不論出生時辰，這張盤一定成立的個性與優勢是什麼？',
                    '生年化忌在不同時辰會落在哪些宮？各代表要注意什麼？',
                    '要確定我的出生時辰，應該先回想哪些人生事件？',
                  ],
                  withRefsDefault: false,
                );
              },
              icon: const Icon(Icons.smart_toy),
              label: const Text('問 AI（附 12 時辰比較，不假定時辰）')),
          const Divider(),
          const Text('一、不論哪個時辰都一樣', style: head),
          const SizedBox(height: 4),
          row('農曆', '${c0.lunar}，${c0.yearGz}年'),
          row('八字', '$pillars（年月日三柱；時柱未知）'),
          row('生年四化', [for (final s in u.sihua) '${s.$2}化${s.$1}'].join('、')),
          for (final e in u.fixedStars.entries)
            row('${zw.zhiChars[e.key]}宮', e.value.join('、')),
          Text('以上星曜不論哪個時辰都落在同一地支；落在哪個宮名，要看時辰決定的命宮。', style: muted),
          const Divider(),
          const Text('二、生年四化落在哪一宮（12 個時辰中有幾個）', style: head),
          const SizedBox(height: 4),
          for (final s in u.sihua) row('${s.$2}化${s.$1}', uh.tallyText(s.$3)),
          const Divider(),
          const Text('三、各宮主星的可能（12 個時辰中有幾個）', style: head),
          const SizedBox(height: 4),
          for (final p in u.palaces) row(zw.pn(p.$1), uh.tallyText(p.$2)),
          Text('次數越多，表示越多時辰會得到這個組合；但每個時辰的機率相同，仍須以定盤確認。', style: muted),
        ]));
  }

  /// 雙人看盤：左邊預設目前命盤，右邊從命盤庫選（[right] 給定時直接帶入）
  void _openDualChart({Map<String, dynamic>? right, zw.Chart? rightChart, String? rightName}) {
    final c = _chart;
    if (c == null) return;
    final name = (_activeRecord['name'] as String? ?? '').trim();
    final rc = rightChart ?? (right == null ? null : _recordChart(right));
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DualChartPage(
        left: DualSide(name.isEmpty ? '目前命盤' : name, c, record: _activeRecord.isEmpty ? null : _activeRecord),
        right: rc == null ? null : DualSide(rightName ?? (right == null ? '對方的盤' : recordLabel(right)), rc, record: right),
        records: _history,
        chartOf: _recordChart,
        settings: _library.settings,
        initialYear: _year ?? _thisLunarYear,
        recordLabel: recordLabel,
      ),
    ));
  }

  /// 目前命盤當成成員（宮位飛入、人物入盤用；鍵與命盤庫紀錄相同）
  rel.RelMember _meMember() {
    final name = (_activeRecord['name'] as String? ?? '').trim();
    final key = _activeRecord.isEmpty ? rel.memberKey(_currentInput()) : rel.memberKey(_activeRecord);
    return rel.RelMember(key, name.isEmpty ? '目前命盤' : name, _chart!);
  }

  Future<void> _saveRelationSettings(Map<String, dynamic> patch) async {
    _refresh(() => _library.settings = {..._library.settings, ...patch});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  /// 宮位飛入：某宮（或生年）對多人；反查誰飛入
  void _openCrossFly() {
    if (_chart == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CrossFlyPage(
        me: _meMember(),
        records: _history,
        chartOf: _recordChart,
        settings: _library.settings,
        initialYear: _year ?? _thisLunarYear,
        recordLabel: recordLabel,
        onSettings: _saveRelationSettings,
      ),
    ));
  }

  /// 人物入盤：命盤庫的人依太歲入卦落在目前命盤
  void _openPeopleBoard() {
    final c = _chart;
    if (c == null) return;
    final me = _meMember();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PeopleBoardPage(
        center: DualSide(me.label, c, record: _activeRecord.isEmpty ? null : _activeRecord),
        centerKey: me.id,
        records: _history,
        chartOf: _recordChart,
        settings: _library.settings,
        initialYear: _year ?? _thisLunarYear,
        recordLabel: recordLabel,
        onSettings: _saveRelationSettings,
      ),
    ));
  }

  /// 雙人時間軸：疊合兩人運勢曲線並標記重點年份
  void _openPairTimeline() {
    final c = _chart;
    if (c == null) return;
    final name = (_activeRecord['name'] as String? ?? '').trim();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PairTimelinePage(
        left: DualSide(name.isEmpty ? '目前命盤' : name, c, record: _activeRecord.isEmpty ? null : _activeRecord),
        records: _history,
        chartOf: _recordChart,
        settings: _library.settings,
        initialYear: _year ?? _thisLunarYear,
        recordLabel: recordLabel,
      ),
    ));
  }

  void _openSynastry() {
    var date = DateTime(1990, 1, 1);
    var time = const TimeOfDay(hour: 12, minute: 0);
    var gender = _gender == '男' ? '女' : '男';
    var place = '';
    var partnerName = '';
    String? partnerId;
    var otherSchool = _school;
    zw.Chart? otherChart;
    ex.Synastry? result;
    void compute() {
      final (b, _) = _effectiveBirth(
          DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
          place);
      final other = zw.chartFromSolar(
          b.year, b.month, b.day, b.hour, b.minute, gender,
          school: otherSchool);
      otherChart = other;
      result = ex.synastry(_chart!, other);
    }

    const why = {
      '年': '兩人不同年，用對方的年柱',
      '月': '同年，改用對方的月柱',
      '日': '同年同月，改用對方的日柱',
      '時': '同年月日，用對方的時柱'
    };
    _sheet<void>((context, setSheet) {
      final r = result;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('合盤（太歲入卦）',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        if (partnerName.isNotEmpty) Text('對象：$partnerName'),
        Wrap(spacing: 8, children: [
          for (final source in [
            ('從命盤檔案帶入', _history),
            ('選擇已存對象', _library.partners)
          ])
            TextButton(
                onPressed: () async {
                  final chosen = await _chooseRecord(source.$2, source.$1);
                  if (chosen == null || !context.mounted) return;
                  setSheet(() {
                    date = DateTime.parse(chosen['date'] as String);
                    final parts = (chosen['time'] as String)
                        .split(':')
                        .map(int.parse)
                        .toList();
                    time = TimeOfDay(hour: parts[0], minute: parts[1]);
                    gender = chosen['gender'] as String;
                    place = chosen['place'] as String? ?? '';
                    partnerName = chosen['name'] as String? ?? '';
                    partnerId = chosen['id'] as String?;
                    otherSchool = chosen['school'] is Map
                        ? zw.School.fromJson(
                            Map<String, dynamic>.from(chosen['school']))
                        : _school;
                    result = null;
                    otherChart = null;
                  });
                  try {
                    await _preparePlace(
                        DateTime.utc(date.year, date.month, date.day, time.hour,
                            time.minute),
                        place);
                    if (context.mounted) setSheet(compute);
                  } catch (e) {
                    _message('對方出生地時區無法計算：$e');
                  }
                },
                child: Text(source.$1)),
          TextButton(
              onPressed: () async {
                final label = await showDialog<Map<String, String>>(
                    context: context,
                    builder: (_) => FieldsDialog(
                        title: '保存合盤對象',
                        fields: const {'name': '姓名／稱呼'},
                        initial: {'name': partnerName}));
                if (label == null) return;
                final row = LibraryData.record({
                  'id': partnerId ??
                      'partner-${DateTime.now().microsecondsSinceEpoch}',
                  'date': '${date.year}-${_ChartPageState._two(date.month)}-${_ChartPageState._two(date.day)}',
                  'time': '${_ChartPageState._two(time.hour)}:${_ChartPageState._two(time.minute)}',
                  'gender': gender,
                  'place': place,
                  'name': label['name'],
                  'school': otherSchool.toJson()
                });
                _library.partners = [
                  row,
                  ..._library.partners.where((r) =>
                      LibraryData.identity(r) != LibraryData.identity(row))
                ];
                await _persistLibrary();
                if (context.mounted) {
                  setSheet(() {
                    partnerName = label['name']!;
                    partnerId = row['id'] as String;
                  });
                }
              },
              child: const Text('保存對象')),
        ]),
        Text('簡少年 Ch21：合盤順序 年→月→日→時（同年就合月，以此類推）；先帶生肖再帶天干；有密切互動才成立。',
            style:
                TextStyle(fontSize: 11, height: 1.6, color: dk(const Color(0xFF8A8378)))),
        Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ActionChip(
                label:
                    Text('${date.year}-${_ChartPageState._two(date.month)}-${_ChartPageState._two(date.day)}'),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(1600),
                      lastDate: DateTime(2600, 12, 31));
                  if (d != null) {
                    setSheet(() {
                      date = d;
                      result = null;
                      otherChart = null;
                    });
                  }
                },
              ),
              ActionChip(
                label: Text('${_ChartPageState._two(time.hour)}:${_ChartPageState._two(time.minute)}'),
                onPressed: () async {
                  final t =
                      await showTimePicker(context: context, initialTime: time);
                  if (t != null) {
                    setSheet(() {
                      time = t;
                      result = null;
                      otherChart = null;
                    });
                  }
                },
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: '男', label: Text('男')),
                  ButtonSegment(value: '女', label: Text('女'))
                ],
                selected: {gender},
                onSelectionChanged: (s) => setSheet(() {
                  gender = s.first;
                  result = null;
                  otherChart = null;
                }),
              ),
              DropdownButton<String>(
                value: place,
                items: [
                  const DropdownMenuItem(value: '', child: Text('不校正')),
                  for (final k in ex.places.keys)
                    DropdownMenuItem(value: k, child: Text(k)),
                  for (final p in _library.places)
                    DropdownMenuItem<String>(
                        value: p['id'] as String,
                        child: Text((p['name'] as String).length > 20
                            ? '${(p['name'] as String).substring(0, 20)}…'
                            : p['name'] as String)),
                ],
                onChanged: (v) => setSheet(() {
                  place = v ?? '';
                  result = null;
                  otherChart = null;
                }),
              ),
              FilledButton(
                  onPressed: () async {
                    try {
                      await _preparePlace(
                          DateTime.utc(date.year, date.month, date.day,
                              time.hour, time.minute),
                          place);
                      if (context.mounted) setSheet(compute);
                    } catch (e) {
                      _message('對方出生地時區無法計算：$e');
                    }
                  },
                  child: const Text('帶入我的盤')),
            ]),
        if (otherChart != null)
          _bothCharts(otherChart!, partnerName, onAskAi: (deep) {
            Navigator.pop(context);
            _openSynastryAi(otherChart!, partnerName, deep);
          }),
        if (r != null) ...[
          const SizedBox(height: 10),
          Text(
              '對方${r.level}柱 ${r.gan}${r.zhi}：生肖（${r.zhi}）落在你的${zw.pn(r.palace)}宮'
              '${r.palaceStars.isEmpty ? '' : '（${r.palaceStars.join()}）'}',
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, height: 1.6)),
          Text(
              '${why[r.level]}。對方在你生命中扮演「${zw.pn(r.palace)}」的角色；下列是對方天干 ${r.gan} 的四化飛入你盤的位置。',
              style: TextStyle(
                  fontSize: 11, height: 1.6, color: dk(const Color(0xFF8A8378)))),
          for (final (hua, star, palace) in r.sihua) ...[
            const SizedBox(height: 6),
            Text(
                '${r.gan}干化$hua：$star${palace.isEmpty ? '（不在盤上）' : ' → 你的${zw.pn(palace)}宮'}',
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            if (palace.isNotEmpty)
              for (final e in _teachOf('sihua_palace', ['化$hua'], palace))
                Text(
                    zw.PalaceNaming.text('${e['teacher']}・化$hua在${zw.pn(palace)}：${(e['text'] as List).join('；')}'),
                    style: const TextStyle(fontSize: 12, height: 1.7)),
          ],
        ],
      ]);
    });
  }
}
