part of 'main.dart';

// 講解錄音＋同步時間軸回放（N10 第二步）：
// 錄音檔與 .timeline.json 獨立存於 lesson_recordings/，不進主 JSON 備份與 WebDAV；
// 回放透過 _annot.setExternalFrame(...) 與面板還原快照實現「不破壞原盤面與筆跡」。

extension _LessonRecordingUi on _ChartPageState {
  Future<RecordingRepository> _ensureRecRepo() async {
    if (_recRepo != null) return _recRepo!;
    String dir;
    try {
      dir = await _docDir();
    } catch (_) {
      dir = Directory.systemTemp.path;
    }
    _recRepo = RecordingRepository(dir);
    return _recRepo!;
  }

  String? get _recRecordKey {
    final saved = _savedCurrent;
    if (saved == null) return null;
    final id = LibraryData.identity(saved);
    return id.isEmpty ? null : id;
  }

  Future<void> _refreshRecordings() async {
    final key = _recRecordKey;
    if (key == null) {
      if (mounted) _refresh(() => _recSessions = const []);
      return;
    }
    final repo = await _ensureRecRepo();
    final list = await repo.listSessions(key);
    if (mounted) _refresh(() => _recSessions = list);
  }

  void _onRecordingEvent(String type, Map<String, dynamic> payload) {
    _recordEvent(type, payload);
  }

  void _recordEvent(String type, Map<String, dynamic> payload) {
    if (!_recActive) return;
    final t = (DateTime.now().millisecondsSinceEpoch - _recStartMs).clamp(0, maxRecordingMs);
    _recEvents.add(RecordingEvent(tMs: t, type: type, payload: payload));
  }

  static String _fmtMmSs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 3600);
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _startLessonRecording() async {
    final key = _recRecordKey;
    if (key == null) {
      _message('請先儲存這張命盤，再錄製講解');
      return;
    }
    if (_recActive) return;
    if (_recPlayingSession != null) {
      await _stopRecordingPlayback();
    }
    final repo = await _ensureRecRepo();
    final id = 'rec_${DateTime.now().millisecondsSinceEpoch}';
    final isWin = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    final ext = isWin ? 'wav' : 'm4a';
    final targetFile = repo.audioFile(key, id, ext: ext);
    targetFile.parent.createSync(recursive: true);

    Map<String, dynamic> res;
    try {
      res = await AudioService.startRecording(targetFile.path, maxDurationMs: maxRecordingMs);
    } on MissingPluginException {
      _message('此環境不支援原生麥克風錄音');
      return;
    } catch (e) {
      _message('無法開始錄音：$e');
      return;
    }
    if (res['ok'] != true) {
      _message(res['reason']?.toString() ?? '未取得麥克風權限或無法開始錄音');
      return;
    }

    final hidden = <int>[
      for (var k = 0; k < _annot.layers.length; k++)
        if (_annot.layers[k].hidden) k,
    ];
    final initState = RecordingInitialState(
      palace: _selected,
      year: _overlay?.year ?? _year,
      month: _overlay == null ? _fm : _fm,
      monthLeap: _fmLeap,
      reveal: _reveal,
      lessonStep: _lessonAt,
      hiddenLayers: hidden,
      strokes: List<Stroke>.of(_annot.strokes),
    );

    _recTimer?.cancel();
    _recEvents.clear();
    _recSessionId = id;
    _recAudioPath = targetFile.path;
    _recMimeType = (res['mimeType'] as String?) ?? (isWin ? 'audio/wav' : 'audio/mp4');
    _recInitState = initState;
    _recStartMs = DateTime.now().millisecondsSinceEpoch;
    _recElapsedMs = 0;
    _recLastPeriodKey = '${initState.year}|${initState.month}|${initState.monthLeap}';

    if (!mounted) return;
    _refresh(() => _recActive = true);
    _recTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!_recActive || !mounted) return;
      final el = (DateTime.now().millisecondsSinceEpoch - _recStartMs).clamp(0, maxRecordingMs);
      _refresh(() => _recElapsedMs = el);
      if (el >= maxRecordingMs) {
        _stopLessonRecording(save: true);
      }
    });
  }

  Future<void> _stopLessonRecording({bool save = true}) async {
    if (!_recActive) return;
    _recTimer?.cancel();
    _recTimer = null;

    Map<String, dynamic> stopRes = const {};
    try {
      stopRes = await AudioService.stopRecording();
    } catch (_) {}

    final id = _recSessionId;
    final key = _recRecordKey;
    final path = (stopRes['path'] as String?) ?? _recAudioPath;
    final dur = (stopRes['durationMs'] as num?)?.round() ??
        (DateTime.now().millisecondsSinceEpoch - _recStartMs).clamp(0, maxRecordingMs);
    final initState = _recInitState ?? const RecordingInitialState();
    final events = List<RecordingEvent>.of(_recEvents);

    _recSessionId = null;
    _recAudioPath = null;
    _recInitState = null;
    _recEvents.clear();
    _recLastPeriodKey = null;
    if (mounted) _refresh(() => _recActive = false);

    if (!save || id == null || key == null) {
      if (path != null && path.isNotEmpty) {
        try {
          final f = File(path);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
      _message('已取消錄音');
      return;
    }

    final repo = await _ensureRecRepo();
    final audioName = path != null && path.isNotEmpty ? path.split('/').last.split('\\').last : '';
    final nowIso = DateTime.now().toIso8601String();
    final title = '講解錄音 ${nowIso.substring(5, 16).replaceAll('T', ' ')}';
    final session = RecordingSession(
      id: id,
      recordId: key,
      title: title,
      createdAt: nowIso,
      durationMs: dur > 0 ? dur : _recElapsedMs,
      audioFile: audioName,
      mimeType: _recMimeType,
      initialState: initState,
      events: events,
    );
    await repo.saveSession(session);
    await _refreshRecordings();
    if (mounted) _message('已儲存講解錄音（${_fmtMmSs(session.durationMs)}）');
  }

  Future<void> _startRecordingPlayback(RecordingSession s) async {
    if (_recActive) await _stopLessonRecording(save: false);
    _recPlayTimer?.cancel();
    try {
      await AudioService.stopPlayback();
    } catch (_) {}

    _recPlayBackup ??= {
      'year': _year,
      'yearText': _yearCtrl.text,
      'fm': _fm,
      'fmLeap': _fmLeap,
      'fd': _fd,
      'fh': _fh,
      'periodTab': _periodTab,
      'selected': _selected,
      'flyingSource': _flyingSource,
      'showSelfHua': _showSelfHua,
      'flyingHidden': _flyingHidden,
      'reveal': _reveal,
      'lessonAt': _lessonAt,
    };

    final repo = await _ensureRecRepo();
    String audioPath = '';
    if (s.audioFile.isNotEmpty) {
      final safeName = s.audioFile.split('/').last.split('\\').last;
      if (!safeName.contains('..')) {
        audioPath = '${repo.timelineFile(s.recordId, s.id).parent.path}${Platform.pathSeparator}$safeName';
      }
    }
    var hasAudio = false;
    var effectiveDur = s.durationMs;
    if (audioPath.isNotEmpty) {
      try {
        final playRes = await AudioService.startPlayback(audioPath);
        if (playRes['ok'] == true) {
          hasAudio = true;
          final d = (playRes['durationMs'] as num?)?.round() ?? 0;
          if (d > effectiveDur) effectiveDur = d;
        }
      } catch (_) {}
    }

    _recPlayAudioReady = hasAudio;
    _recPlayingSession = effectiveDur != s.durationMs
        ? RecordingSession(
            v: s.v,
            id: s.id,
            recordId: s.recordId,
            title: s.title,
            createdAt: s.createdAt,
            durationMs: effectiveDur,
            audioFile: s.audioFile,
            mimeType: s.mimeType,
            initialState: s.initialState,
            events: s.events,
          )
        : s;
    _recPlayPaused = false;
    _recPlayPosMs = 0;
    _applyRecordingFrame(0);

    _recPlayTimer = Timer.periodic(const Duration(milliseconds: 50), (_) async {
      final active = _recPlayingSession;
      if (active == null || _recPlayPaused || !mounted) return;
      var nextPos = _recPlayPosMs + 50;
      if (_recPlayAudioReady) {
        try {
          final st = await AudioService.getPlaybackPosition();
          if (st.positionMs >= 0) nextPos = st.positionMs;
          if (!st.playing && nextPos >= active.durationMs - 120) {
            nextPos = active.durationMs;
          }
        } catch (_) {
          _recPlayAudioReady = false;
        }
      }
      if (!mounted || _recPlayingSession == null) return;
      if (nextPos >= active.durationMs) {
        _recPlayPosMs = active.durationMs;
        _applyRecordingFrame(active.durationMs);
        _refresh(() => _recPlayPaused = true);
        return;
      }
      _recPlayPosMs = nextPos;
      _applyRecordingFrame(nextPos);
    });
  }

  void _applyRecordingFrame(int posMs) {
    final s = _recPlayingSession;
    if (s == null || !mounted) return;
    final frame = evaluateRecordingAt(s, posMs);
    final periodChanged = _year != frame.year || _fm != frame.month || _fmLeap != frame.monthLeap;

    _selected = frame.palace;
    _flyingSource = frame.palace;
    _showSelfHua = frame.palace != null;
    _flyingHidden = false;
    _year = frame.year;
    _yearCtrl.text = frame.year?.toString() ?? '';
    _fm = frame.year == null ? null : frame.month;
    _fmLeap = frame.monthLeap;
    _fd = null;
    _fh = null;
    _periodTab = _fm != null ? '流月' : '流年';
    _reveal = frame.reveal;
    _lessonAt = frame.lessonStep;

    final hiddenSet = frame.hiddenLayers.toSet();
    final extLayers = [
      for (var k = 0; k < _annot.layers.length; k++) AnnoLayer(_annot.layers[k].name, hiddenSet.contains(k)),
    ];
    _annot.setExternalFrame(
      strokes: frame.strokes,
      layers: extLayers,
      laser: frame.laser,
      laserAlpha: frame.laserAlpha,
    );

    if (periodChanged) {
      _rebuild();
    } else {
      _refresh(() {});
    }
  }

  Future<void> _toggleRecordingPlayPause() async {
    final s = _recPlayingSession;
    if (s == null) return;
    if (_recPlayPaused) {
      if (_recPlayPosMs >= s.durationMs) {
        await _seekRecordingPlayback(0);
      }
      if (_recPlayAudioReady) {
        try {
          await AudioService.resumePlayback();
        } catch (_) {}
      }
      if (mounted) _refresh(() => _recPlayPaused = false);
    } else {
      if (_recPlayAudioReady) {
        try {
          await AudioService.pausePlayback();
        } catch (_) {}
      }
      if (mounted) _refresh(() => _recPlayPaused = true);
    }
  }

  Future<void> _seekRecordingPlayback(int ms) async {
    final s = _recPlayingSession;
    if (s == null) return;
    final clamped = ms.clamp(0, s.durationMs);
    _recPlayPosMs = clamped;
    if (_recPlayAudioReady) {
      try {
        await AudioService.seekPlayback(clamped);
      } catch (_) {}
    }
    _applyRecordingFrame(clamped);
  }

  Future<void> _stopRecordingPlayback() async {
    _recPlayTimer?.cancel();
    _recPlayTimer = null;
    try {
      await AudioService.stopPlayback();
    } catch (_) {}
    _annot.clearExternalFrame();
    final bk = _recPlayBackup;
    _recPlayBackup = null;
    _recPlayingSession = null;
    _recPlayPaused = false;
    _recPlayPosMs = 0;
    _recPlayAudioReady = false;
    if (bk != null && mounted) {
      _year = bk['year'] as int?;
      _yearCtrl.text = bk['yearText'] as String? ?? '';
      _fm = bk['fm'] as int?;
      _fmLeap = bk['fmLeap'] == true;
      _fd = bk['fd'] as int?;
      _fh = bk['fh'] as int?;
      _periodTab = bk['periodTab'] as String? ?? '流年';
      _selected = bk['selected'] as int?;
      _flyingSource = bk['flyingSource'] as int?;
      _showSelfHua = bk['showSelfHua'] == true;
      _flyingHidden = bk['flyingHidden'] == true;
      _reveal = bk['reveal'] as int?;
      _lessonAt = bk['lessonAt'] as int?;
      _rebuild();
    } else if (mounted) {
      _refresh(() {});
    }
  }

  Future<void> _deleteRecording(RecordingSession s) async {
    final repo = await _ensureRecRepo();
    await repo.deleteSession(s.recordId, s.id);
    if (_recPlayingSession?.id == s.id) {
      await _stopRecordingPlayback();
    }
    await _refreshRecordings();
    if (mounted) _message('已刪除講解錄音');
  }

  Future<void> _exportRecordingZip(RecordingSession s) async {
    try {
      final repo = await _ensureRecRepo();
      final bytes = await repo.exportSessionZip(s.recordId, s.id);
      final fileName = '${s.id}.zip';
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
        try {
          final saved = await DeviceServices.saveBytes(fileName, bytes, mime: 'application/zip');
          if (saved != null && mounted) {
            _message('已匯出錄音教學包：$saved');
          }
          return;
        } on MissingPluginException {
          // 測試環境退回 SharePlus / 訊息
        }
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/zip')],
        text: '${s.title}（錄音教學包）',
      ));
    } catch (e) {
      if (mounted) _message('匯出錄音包失敗：$e');
    }
  }

  Widget _recordingBar(double width) {
    if (_recActive) {
      return SizedBox(
        key: const ValueKey('recording-bar'),
        width: width,
        height: 48,
        child: Card(
          margin: const EdgeInsets.only(bottom: 4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(children: [
              const Icon(Icons.fiber_manual_record, color: Colors.red, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '錄音中 ${_fmtMmSs(_recElapsedMs)} / 60:00',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                key: const ValueKey('rec-cancel'),
                onPressed: () => _stopLessonRecording(save: false),
                child: const Text('取消'),
              ),
              const SizedBox(width: 4),
              FilledButton(
                key: const ValueKey('rec-stop-save'),
                style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _stopLessonRecording(save: true),
                child: const Text('停止並儲存'),
              ),
            ]),
          ),
        ),
      );
    }

    final s = _recPlayingSession;
    if (s == null) return const SizedBox.shrink();
    final maxMs = math.max(1, s.durationMs);
    final val = _recPlayPosMs.clamp(0, maxMs).toDouble();
    return SizedBox(
      key: const ValueKey('recording-bar'),
      width: width,
      height: 52,
      child: Card(
        margin: const EdgeInsets.only(bottom: 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(children: [
            IconButton(
              key: const ValueKey('rec-play-toggle'),
              visualDensity: VisualDensity.compact,
              tooltip: _recPlayPaused ? '播放' : '暫停',
              icon: Icon(_recPlayPaused ? Icons.play_arrow : Icons.pause),
              onPressed: _toggleRecordingPlayPause,
            ),
            Expanded(
              child: Slider(
                key: const ValueKey('rec-play-slider'),
                min: 0,
                max: maxMs.toDouble(),
                value: val,
                onChanged: (v) => _seekRecordingPlayback(v.round()),
              ),
            ),
            Text(
              '${_fmtMmSs(_recPlayPosMs)}/${_fmtMmSs(s.durationMs)}',
              style: const TextStyle(fontSize: 12),
            ),
            IconButton(
              key: const ValueKey('rec-play-close'),
              visualDensity: VisualDensity.compact,
              tooltip: '結束回放',
              icon: const Icon(Icons.close),
              onPressed: _stopRecordingPlayback,
            ),
          ]),
        ),
      ),
    );
  }
}
