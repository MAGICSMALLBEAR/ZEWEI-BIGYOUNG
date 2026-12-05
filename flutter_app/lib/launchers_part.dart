part of 'main.dart';

// 各功能頁的開啟入口（牌卡、追蹤、日曆、AI 助教、事件日誌、應期等）（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _LaunchersUi on _ChartPageState {
  void _openCards() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ZiweiCardsPage(
          chart: _chart,
          overlay: _overlay,
          monthPeriod: _monthP,
          onLocatePalaces: _chart == null
              ? null
              : (indices, focus, label) {
                  _refresh(() {
                    _cardHighlightIndices = indices;
                    _cardHighlightLabel = label;
                    _selected = focus;
                    _flyingSource = null;
                  });
                  _message('已在命盤標示牌卡【$label】對應宮位');
                },
        ),
      ),
    );
  }

  void _openSihuaTrace([int? palaceIndex]) {
    if (_chart == null) return;
    final initial = palaceIndex ?? _chart!.mingIndex;
    SihuaTraceSheet.show(
      context,
      chart: _chart!,
      initialPalace: initial,
      initialHua: '忌',
      onTraceChanged: (result, activeStep) {
        _refresh(() {
          _activeTrace = result;
          _activeTraceStep = activeStep;
          _flyingSource = null;
          _flyingHidden = false;
        });
      },
      onClearTrace: () {
        _refresh(() {
          _activeTrace = null;
          _activeTraceStep = 0;
        });
      },
    );
  }

  Future<void> _openPerpetualCalendar() async {
    await _almanacReady;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PerpetualCalendarPage(
          initialProMode: _library.settings['calendarProMode'] == true,
          onProModeChanged: (pro) async {
            _library.settings = {..._library.settings, 'calendarProMode': pro};
            await _persistLibrary();
          },
          initialSolarBanner: pc.normalizeSolarBannerMode(_library.settings['calendarSolarBanner']),
          onSolarBannerChanged: (mode) async {
            _library.settings = {..._library.settings, 'calendarSolarBanner': mode};
            await _persistLibrary();
          },
          records: _history,
          events: _library.events,
          hasChart: _chart != null,
          almanac: AlmanacTable.instance,
          onCreateChart: (y, m, d, hour, minute) {
            _refresh(() {
              _birthDate = DateTime(y, m, d);
              _birthTime = TimeOfDay(hour: hour, minute: minute);
              _activeRecord = {};
              _rebuild();
            });
          },
          onOpenDailyChart: (lunar) {
            _refresh(() {
              _year = lunar.year;
              _yearCtrl.text = '${lunar.year}';
              _fm = lunar.month;
              _fmLeap = lunar.isLeap;
              _fd = lunar.day;
              _fh = null;
              _periodTab = '流日';
              _rebuild();
            });
          },
          onOpenDivination: _openDivination,
          onOpenZeri: _chart == null ? null : _openZeri,
          onExportIcs: (year, ics) async {
            final name = 'ziwei-terms-$year.ics';
            try {
              if (!kIsWeb && Platform.isWindows) {
                try {
                  if (await DeviceServices.saveText(name, ics, mime: 'text/calendar')) {
                    _message('節氣行事曆已儲存');
                  }
                  return;
                } on MissingPluginException {
                  // 測試環境退回 SharePlus
                }
              }
              final dir = await getTemporaryDirectory();
              final f = await File('${dir.path}/$name').writeAsString(ics);
              await SharePlus.instance.share(ShareParams(
                files: [XFile(f.path, mimeType: 'text/calendar')],
                text: '$year 年二十四節氣與天赦日行事曆',
              ));
            } catch (e) {
              _message('無法匯出節氣行事曆：$e');
            }
          },
        ),
      ),
    );
  }

  void _openFortuneCalendar() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FortuneCalendarPage(
          chart: _chart!,
          onSelectDay: (ly, lm, ld, leap, [hz]) {
            _refresh(() {
              _year = ly;
              _fm = lm;
              _fmLeap = leap;
              _fd = ld;
              if (hz != null) {
                _fh = hz;
              }
              _rebuild();
            });
          },
        ),
      ),
    );
  }

  /// 從 AI 回答點宮名回到盤面：標出本宮、三方四正並畫該宮飛星
  void _showPalaceOnBoard(int palace) {
    if (_chart == null) return;
    _refresh(() {
      _selected = palace;
      _flyingSource = palace;
      _showSelfHua = true;
      _flyingHidden = false;
    });
    _message('已在盤面標出${_palaceWithGong(palace)}');
  }

  void _openAiAssistant(
    Kb kb, {
    int initialTab = 0,
    String? chartDoc,
    String? customTitle,
    String? contextNote,
    List<String>? customQuickPrompts,
    bool withRefsDefault = true,
    String? initialPrompt,
  }) {
    if (_chart == null) return;
    final notes = _activeRecord['palaceNotes'];
    final ownerEvents = _library.events.where((e) => e['profile'] == _eventOwner).toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiAssistantPage(
          chart: _chart!,
          kb: kb,
          libraryData: _library,
          input: _currentInput(),
          profile: _eventOwner,
          onSaveSnapshot: (row) async {
            try {
              await _libraryController.update((next) {
                if (!next.snapshots.any((s) => s['id'] == row['id'])) next.snapshots.insert(0, row);
                return next;
              });
              if (mounted) _refresh(() {});
              return true;
            } catch (e) { _message('快照未保存：$e'); return false; }
          },
          teachers: _teachAll,
          patterns: _effectivePatterns,
          onPlayVideo: _playCourseVideo,
          chartDoc: chartDoc ?? _currentChartText(footer: false),
          overlayYear: _overlay?.year,
          overlay: _overlay,
          overlayRules: _overlayRules,
          palaceNotes: notes is Map ? Map<String, dynamic>.from(notes) : null,
          events: ownerEvents,
          initialTab: initialTab,
          customTitle: customTitle,
          contextNote: contextNote,
          customQuickPrompts: customQuickPrompts,
          withRefsDefault: withRefsDefault,
          initialPrompt: initialPrompt,
          // 合盤、占卦、時辰不詳的問答講的不是目前本命盤，不做宮名連結（同 PWA ai_ui.js）
          onShowPalace: customTitle == null ? _showPalaceOnBoard : null,
          onSaveLibrary: (lib) async {
            if (!await _persistLibrary(lib)) throw StateError('設定未保存，請重試');
          },
        ),
      ),
    );
  }

  Future<void> _openSynastryAi(zw.Chart other, String partnerName, ex.SynastryDeepResult deep) async {
    if (_chart == null) return;
    final kb = await _kbFuture;
    if (!mounted) return;
    final meName = (_activeRecord['name'] as String? ?? '').trim();
    final otherLabel = partnerName.trim().isEmpty ? '對方' : partnerName.trim();
    final doc = buildSynastryAiDoc(
      me: _chart!,
      other: other,
      synastry: ex.synastry(_chart!, other),
      deep: deep,
      meName: meName.isEmpty ? '我方' : meName,
      otherName: otherLabel,
      relation: rel.relationReport(_chart!, other, _synRelType, year: deep.decadeSync.year),
    );
    _openAiAssistant(
      kb,
      initialTab: 1,
      chartDoc: doc,
      customTitle: 'AI 合盤問答（${meName.isEmpty ? '我方' : meName} ↔ $otherLabel）',
      contextNote: '提問會附上雙方完整命盤、太歲入卦、主星五行配對、大限同步（${deep.decadeSync.year}年）、交叉飛星重點與關係判讀（${rel.relationTypeById(_synRelType).label}）',
      customQuickPrompts: const [
        '請從太歲入卦與宮干交叉飛星，分析我們最適合的相處與溝通模式？',
        '這組配對在感情或合作上最需要注意哪些忌沖地雷與化解方式？',
        '依目前大限同步對照，未來幾年兩人的步調與磨合重點為何？',
      ],
    );
  }

  void _openHealthMap() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HealthMapPage(chart: _chart!),
      ),
    );
  }

  Future<ZiguaData> _ziguaData() => _kbFuture.then((kb) => ZiguaData(
        kb: {for (final e in kb.entries) e.id: e.raw},
        teachers: _teachAll,
        patterns: _effectivePatterns ?? _patterns,
      ));

  /// 占卦紀錄庫；回饋提醒寫進待回驗清單（followups，section 'divinations'）
  DivinationStore _divinationStore() => DivinationStore(
        getRecords: () => _library.divinations,
        setRecords: (v) async {
          _library.divinations = v;
          await _persistLibrary();
        },
        settings: () => _library.settings,
        saveSettings: () async => _persistLibrary(),
        feedbackOf: (id) => _library.followups.where((f) => f['id'] == 'divinations/$id').firstOrNull,
        setFeedback: (r, due, state) async {
          await _changeOrganized((d) => LibraryData.fromJson(Organizer.followup(d.toJson(), 'divinations', r['id'] as String,
              {'due': due, 'state': state, 'title': '占卦回饋：${r['question']}'})));
        },
      );

  /// 卦盤問 AI：帶入卦盤與解卦文字，預設不附本命盤的教材條目
  Future<void> _askDivinationAi(String doc) async {
    final kb = await _kbFuture;
    if (!mounted) return;
    _openAiAssistant(
      kb,
      initialTab: 1,
      chartDoc: doc,
      customTitle: 'AI 紫微占卦解卦',
      contextNote: '提問會附上卦盤、問題、派別、事件宮與吉凶跡象（大耕版另附數字推算）；這是占卦用的卦盤，不是你的本命盤。',
      customQuickPrompts: ziguaAiPrompts,
      withRefsDefault: false,
    );
  }

  void _openDivination() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DivinationPage(
          chart: _chart,
          chartSchool: _school,
          data: _ziguaData(),
          store: _divinationStore(),
          onAskAi: _askDivinationAi,
        ),
      ),
    );
  }

  void _openFortuneCurve() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FortuneCurvePage(
          chart: _chart!,
          onSelectYear: (year) {
            _refresh(() {
              _year = year;
            });
            _rebuild();
          },
        ),
      ),
    );
  }

  /// 事件 profile（命盤庫紀錄 id）→ 命盤；給規則命中率跨命盤統計
  zw.Chart? _eventChartOf(String profile) {
    for (final r in _library.records) {
      if (r['id'] == profile) return _recordChart(r);
    }
    return null;
  }

  void _openEventLog() {
    if (_chart == null) return;
    final name = (_activeRecord['name'] ?? '').toString().trim();
    final label = name.isNotEmpty
        ? name
        : '${_chart!.birthY}-${_chart!.birthM}-${_chart!.birthD}';
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventLogPage(
          chart: _chart!,
          ownerKey: _eventOwner,
          chartOfProfile: _eventChartOf,
          patterns: _effectivePatterns ?? _patterns,
          onSchedule: (id) => _openFollowups(section: 'events', target: id),
          ownerLabel: label,
          allEvents: _library.events,
          initialYear: _year ?? DateTime.now().year,
          onSaveEvents: (next) async {
            _refresh(() => _library.events = next);
            try {
              await _persistLibrary();
            } catch (_) {}
          },
          onJumpToPeriod: (y, m) {
            _refresh(() {
              _year = y;
              _fm = m;
              _fmLeap = false;
              _fd = null;
              _fh = null;
            });
            _rebuild();
          },
          onOpenRectify: () {
            Navigator.of(context).pop();
            _openEventRectification();
          },
        ),
      ),
    );
  }

  void _openYingqi() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => YingqiPage(
          chart: _chart!,
          initialStartYear: _year ?? DateTime.now().year,
          onSelectPeriod: (y, m) {
            _refresh(() {
              _year = y;
              _fm = m;
              _fmLeap = false;
              _fd = null;
              _fh = null;
            });
            _rebuild();
          },
        ),
      ),
    );
  }

  void _openSimilarCharts() {
    if (_chart == null) return;
    final name = (_activeRecord['name'] ?? '').toString().trim();
    final label = name.isNotEmpty
        ? name
        : '${_chart!.birthY}-${_chart!.birthM}-${_chart!.birthD}';
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SimilarChartsPage(
          baseChart: _chart!,
          baseLabel: label,
          records: [..._history, ..._library.partners],
          patterns: _effectivePatterns ?? _patterns,
          events: _library.events,
          excludeIdentity: LibraryData.identity(_currentInput()),
          onLoadRecord: _applyInput,
        ),
      ),
    );
  }

  void _openGroupSynastry() {
    final allSaved = [..._history, ..._library.partners];
    GroupMember? current;
    if (_chart != null) {
      final name = (_activeRecord['name'] ?? '').toString().trim();
      final label = name.isNotEmpty ? name : '目前命盤';
      current = GroupMember(
        id: LibraryData.identity(_currentInput()),
        label: label,
        date:
            '${_birthDate.year}-${_ChartPageState._two(_birthDate.month)}-${_ChartPageState._two(_birthDate.day)}',
        time: '${_ChartPageState._two(_birthTime.hour)}:${_ChartPageState._two(_birthTime.minute)}',
        gender: _gender,
        chart: _chart!,
      );
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GroupSynastryPage(
          savedRecords: allSaved,
          currentMember: current,
          school: _school,
          initialYear: _year ?? _thisLunarYear,
          settings: _library.settings,
        ),
      ),
    );
  }

  void _openCustomPatterns() {
    if (_patterns == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomPatternsPage(
          basePatterns: _patterns!,
          customRules: pt.customPatternsFromSettings(_library.settings),
          disabledIds: pt.disabledPatternIds(_library.settings),
          chart: _chart,
          overlay: _overlay,
          onSave: (rules, disabled) async {
            _refresh(() {
              _library.settings = {
                ..._library.settings,
                'customPatterns': rules,
                'disabledPatterns': disabled.toList(),
              };
            });
            try {
              await _persistLibrary();
            } catch (_) {}
          },
        ),
      ),
    );
  }

  void _openTeacherCompare() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeacherComparePage()));
  }

  Future<void> _openEncyclopedia({int initialTab = 0}) async {
    final encyRaw = await rootBundle.loadString('assets/classical_encyclopedia.json');
    final textsRaw = await rootBundle.loadString('assets/classical_texts.json');
    final exRaw = await rootBundle.loadString('assets/jian_examples.json');
    final basePat = _effectivePatterns ??
        _patterns ??
        jsonDecode(await rootBundle.loadString('assets/patterns.json')) as Map<String, dynamic>;
    final examples =
        ((jsonDecode(exRaw) as Map<String, dynamic>)['examples'] as List? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EncyclopediaHubPage(
          encyclopedia: EncyclopediaData.fromJsonString(encyRaw),
          classicalTexts: ClassicalTextsLibrary.fromJsonString(textsRaw),
          basePatterns: basePat,
          teachers: _teachAll,
          examples: examples,
          records: _history,
          events: _library.events,
          learning: () => _library.learning,
          onSaveLearning: () async {
            await _persistLibrary();
          },
          chart: _chart,
          chartOfRecord: _recordChart,
          onLoadInput: _applyInput,
          onFocusPalace: (idx) {
            _refresh(() {
              _selected = idx;
              _flyingSource = null;
            });
          },
          initialTab: initialTab,
        ),
      ),
    );
  }

  void _openChartSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChartSearchPage(
          patterns: _effectivePatterns ?? _patterns,
          school: _school,
          gender: _gender,
          onPick: (hit, gender) {
            _refresh(() {
              _activeRecord = {};
              _birthDate = DateTime(hit.y, hit.m, hit.d);
              _birthTime = TimeOfDay(hour: hit.hour, minute: hit.minute);
              _gender = gender;
              _twinOrder = 1;
              _place = '';
              _fm = _fd = _fh = null;
              _fmLeap = false;
            });
            _rebuild();
          },
        ),
      ),
    );
  }
}
