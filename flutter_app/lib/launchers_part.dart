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

  void _openAiAssistant(Kb kb) {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiAssistantPage(
          chart: _chart!,
          kb: kb,
          libraryData: _library,
          teachers: _teachAll,
          patterns: _effectivePatterns,
          onPlayVideo: _playCourseVideo,
          chartDoc: _currentChartText(footer: false),
          overlayYear: _overlay?.year,
          onSaveLibrary: (lib) async {
            _library = lib;
            await lib.save(await _docDir());
          },
        ),
      ),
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

  void _openDivination() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DivinationPage(
          chart: _chart,
          store: DivinationStore(
            getRecords: () => _library.divinations,
            setRecords: (v) async {
              _library.divinations = v;
              await _persistLibrary();
            },
            settings: () => _library.settings,
            saveSettings: () async => _persistLibrary(),
          ),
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
