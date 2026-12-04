part of 'main.dart';

// 講解步驟（N1）：把目前盤面（選的宮、流年流月、逐步揭露、隱藏的筆跡圖層）連同講稿記成一步，
// 講解時按「下一步」自動切換。步驟存在命盤紀錄 lessonSteps（lesson.dart），同 PWA app.js openLesson。

extension _LessonUi on _ChartPageState {
  /// 目前命盤（已儲存）的講解步驟
  List<LessonStep> get _lessonSteps => lessonStepsOf(_savedCurrent?['lessonSteps']);

  String _lessonPalaceLabel(int i) {
    final c = _chart;
    if (c == null) return zw.zhiChars[i];
    final n = zw.pn(c.palaces[i].name);
    return '${n.endsWith('宮') ? n : '$n宮'}（${zw.zhiChars[i]}）';
  }

  /// 寫回命盤紀錄；回傳是否成功
  Future<bool> _writeLessonSteps(List<LessonStep> steps) async {
    final saved = _savedCurrent;
    if (saved == null) return false;
    final id = LibraryData.identity(saved);
    try {
      final next = await _libraryController.update((cur) {
        for (final r in cur.records) {
          if (LibraryData.identity(r) != id) continue;
          if (steps.isEmpty) {
            r.remove('lessonSteps');
          } else {
            r['lessonSteps'] = [for (final s in steps) s.toJson()];
          }
        }
        return cur;
      });
      if (_activeRecord.isNotEmpty && LibraryData.identity(_activeRecord) == id) {
        _activeRecord = next.records.where((r) => LibraryData.identity(r) == id).firstOrNull ?? _activeRecord;
      }
      if (mounted) _refresh(() {});
      return true;
    } catch (e) {
      _message('講解步驟未儲存：$e');
      return false;
    }
  }

  /// 把目前畫面記成一步
  LessonStep _captureLessonStep(String note) => LessonStep(
        note: note.trim(),
        palace: _selected,
        year: _overlay?.year,
        month: _overlay == null ? null : _fm,
        monthLeap: _fmLeap,
        reveal: _reveal,
        hidden: [for (var k = 0; k < _annot.layers.length; k++) if (_annot.layers[k].hidden) k],
      );

  /// 講解步驟是否自動回放新出現圖層筆跡（預設關閉）
  bool get _lessonAutoReplay => _library.settings['lessonAutoReplay'] == true;

  /// 套用一步：流年流月、選宮與飛星、逐步揭露、筆跡圖層（可視設定回放新出現的圖層）
  void _applyLessonStep(LessonStep s, {Set<int>? prevVisible}) {
    final beforeVisible = prevVisible ??
        {
          for (var k = 0; k < _annot.layers.length; k++)
            if (!_annot.layers[k].hidden) k
        };
    _year = s.year;
    _yearCtrl.text = s.year?.toString() ?? '';
    _fm = s.year == null ? null : s.month;
    _fmLeap = s.monthLeap;
    _fd = null;
    _fh = null;
    _periodTab = s.month != null ? '流月' : '流年';
    _selected = s.palace;
    _flyingSource = s.palace;
    _showSelfHua = s.palace != null;
    _flyingHidden = false;
    _reveal = s.reveal;
    _annot.setHiddenLayers(s.hidden.toSet());
    _rebuild();
    if (_recActive) {
      _recordEvent('lesson_step', {
        'step': _lessonAt,
        'palace': s.palace,
        'year': s.year,
        'month': s.month,
        'monthLeap': s.monthLeap,
        'reveal': s.reveal,
        'hidden': s.hidden,
      });
    }
    final afterVisible = {
      for (var k = 0; k < _annot.layers.length; k++)
        if (!_annot.layers[k].hidden) k
    };
    final newlyShown = afterVisible.difference(beforeVisible);
    if (_lessonAutoReplay &&
        newlyShown.isNotEmpty &&
        _annot.strokes.any((st) => newlyShown.contains(st.layer))) {
      _annot.startReplay(onlyLayers: newlyShown);
    } else if (_annot.replaying) {
      _annot.stopReplay();
    }
  }

  void _startLesson([int at = 0]) {
    final steps = _lessonSteps;
    if (steps.isEmpty) return;
    _lessonAt = at.clamp(0, steps.length - 1);
    _applyLessonStep(steps[_lessonAt!], prevVisible: const {});
  }

  void _stepLesson(int delta) {
    final steps = _lessonSteps;
    if (_lessonAt == null || steps.isEmpty) return;
    final next = (_lessonAt! + delta).clamp(0, steps.length - 1);
    if (next == _lessonAt) return;
    _lessonAt = next;
    _applyLessonStep(steps[next]);
  }

  void _endLesson() => _refresh(() {
        _lessonAt = null;
        _reveal = null;
        if (_annot.replaying) _annot.stopReplay();
      });

  Future<String?> _askLessonNote([String initial = '']) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(initial.isEmpty ? '這一步的講稿' : '修改講稿'),
        content: TextField(
          key: const ValueKey('lesson-note-field'),
          controller: ctrl,
          autofocus: true,
          maxLines: 5,
          minLines: 2,
          maxLength: maxLessonNote,
          decoration: const InputDecoration(hintText: '例如：先看命宮主星，再看三方四正'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            key: const ValueKey('lesson-note-ok'),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('確定'),
          ),
        ],
      ),
    );
  }

  /// 講解步驟面板：列出各步、記下目前畫面、改講稿、排序、刪除、開始講解、複製講稿、錄製講解
  void _openLessonSheet() {
    if (_chart == null) return;
    if (_savedCurrent == null) {
      _message('講解步驟存在命盤紀錄裡，請先儲存這張命盤');
      return;
    }
    var recLoaded = false;
    _sheet<void>((ctx, setSheet) {
      if (!recLoaded) {
        recLoaded = true;
        _refreshRecordings().then((_) {
          if (ctx.mounted) setSheet(() {});
        });
      }
      final steps = _lessonSteps;
      final recs = _recSessions;
      Future<void> write(List<LessonStep> next) async {
        await _writeLessonSteps(next);
        setSheet(() {});
      }

      final muted = TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('講解步驟', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text('先把盤面調到要講的樣子（選宮、流年流月、逐步揭露、筆跡圖層），再按「記下目前畫面」。講解時按下一步自動切換。', style: muted),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.tonalIcon(
            key: const ValueKey('lesson-add'),
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: const Text('記下目前畫面'),
            onPressed: steps.length >= maxLessonSteps
                ? null
                : () async {
                    final note = await _askLessonNote();
                    if (note == null) return;
                    await write([...steps, _captureLessonStep(note)]);
                  },
          ),
          FilledButton.icon(
            key: const ValueKey('lesson-play'),
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('開始講解'),
            onPressed: steps.isEmpty
                ? null
                : () {
                    Navigator.pop(ctx);
                    _startLesson();
                  },
          ),
          OutlinedButton.icon(
            key: const ValueKey('lesson-copy'),
            icon: const Icon(Icons.content_copy, size: 18),
            label: const Text('複製講稿'),
            onPressed: steps.isEmpty
                ? null
                : () {
                    final title = (_savedCurrent?['name'] as String? ?? '').trim();
                    Clipboard.setData(ClipboardData(
                        text: lessonScript(_privacyMode || title.isEmpty ? '這張命盤' : title, steps, _lessonPalaceLabel)));
                    _message('已複製講稿（${steps.length} 步）');
                  },
          ),
          OutlinedButton.icon(
            key: const ValueKey('lesson-export'),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('匯出講義'),
            onPressed: steps.isEmpty
                ? null
                : () {
                    Navigator.pop(ctx);
                    _openLessonExportDialog(steps);
                  },
          ),
          FilledButton.tonalIcon(
            key: const ValueKey('lesson-record-start'),
            icon: const Icon(Icons.mic_none, size: 18),
            label: const Text('錄製講解'),
            onPressed: _recActive || _recPlayingSession != null
                ? null
                : () {
                    Navigator.pop(ctx);
                    _startLessonRecording();
                  },
          ),
        ]),
        if (steps.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text('還沒有步驟', style: muted)),
        SwitchListTile(
          key: const ValueKey('lesson-auto-replay'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('切步時自動回放新圖層筆跡'),
          subtitle: Text('開啟後，切換講解步驟會重播該步新顯示圖層的筆跡', style: muted),
          value: _lessonAutoReplay,
          onChanged: (v) async {
            await _setBoardFlag('lessonAutoReplay', v);
            if (ctx.mounted) setSheet(() {});
          },
        ),
        for (var i = 0; i < steps.length; i++)
          ListTile(
            key: ValueKey('lesson-step-$i'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 13, child: Text('${i + 1}', style: const TextStyle(fontSize: 12))),
            title: Text(steps[i].note.isEmpty ? '（沒有講稿）' : steps[i].note, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(steps[i].summary(_lessonPalaceLabel), style: muted),
            onTap: () {
              Navigator.pop(ctx);
              _startLesson(i);
            },
            trailing: PopupMenuButton<String>(
              key: ValueKey('lesson-step-menu-$i'),
              onSelected: (v) async {
                final next = [...steps];
                switch (v) {
                  case 'edit':
                    final note = await _askLessonNote(steps[i].note);
                    if (note == null) return;
                    next[i] = steps[i].copyWith(note: note.trim());
                  case 'recapture':
                    next[i] = _captureLessonStep(steps[i].note);
                  case 'up':
                    if (i == 0) return;
                    next.insert(i - 1, next.removeAt(i));
                  case 'down':
                    if (i == steps.length - 1) return;
                    next.insert(i + 1, next.removeAt(i));
                  case 'delete':
                    next.removeAt(i);
                }
                await write(next);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('修改講稿')),
                const PopupMenuItem(value: 'recapture', child: Text('改成目前畫面')),
                if (i > 0) const PopupMenuItem(value: 'up', child: Text('上移')),
                if (i < steps.length - 1) const PopupMenuItem(value: 'down', child: Text('下移')),
                const PopupMenuItem(value: 'delete', child: Text('刪除這一步')),
              ],
            ),
          ),
        const Divider(height: 20),
        Text('已錄製講解（${recs.length} 段）', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        Text('錄音與同步時間軸獨立存放在本機，不會進入 JSON 備份或 WebDAV。', style: muted),
        if (recs.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('還沒有講解錄音', style: muted)),
        for (var i = 0; i < recs.length; i++)
          ListTile(
            key: ValueKey('lesson-rec-item-$i'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.mic_none, size: 20),
            title: Text(recs[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '時長 ${_LessonRecordingUi._fmtMmSs(recs[i].durationMs)}・${recs[i].events.length} 筆操作',
              style: muted,
            ),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                key: ValueKey('lesson-rec-play-$i'),
                tooltip: '同步播放',
                icon: const Icon(Icons.play_arrow),
                onPressed: () {
                  Navigator.pop(ctx);
                  _startRecordingPlayback(recs[i]);
                },
              ),
              IconButton(
                key: ValueKey('lesson-rec-zip-$i'),
                tooltip: '匯出 .zip 教學包',
                icon: const Icon(Icons.archive_outlined),
                onPressed: () => _exportRecordingZip(recs[i]),
              ),
              IconButton(
                key: ValueKey('lesson-rec-del-$i'),
                tooltip: '刪除錄音',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await _deleteRecording(recs[i]);
                  if (ctx.mounted) setSheet(() {});
                },
              ),
            ]),
          ),
      ]);
    });
  }

  Future<void> _openLessonExportDialog(List<LessonStep> steps) async {
    var isPdf = true;
    var start = 0;
    var end = steps.length - 1;
    var privacy = _privacyMode;

    final picked = await showDialog<({bool isPdf, int start, int end, bool privacy})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final range = clampLessonExportRange(steps.length, start, end, isPdf: isPdf);
          start = range.start;
          end = range.end;
          final hasStrokes = lessonRangeHasStrokes(steps, _annot.strokes, start, end);
          return AlertDialog(
            key: const ValueKey('lesson-export-dialog'),
            title: const Text('匯出講解講義'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('輸出格式', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        key: const ValueKey('lesson-export-pdf'),
                        label: const Text('多頁 PDF 講義（推薦）'),
                        selected: isPdf,
                        onSelected: (_) => setDlg(() => isPdf = true),
                      ),
                      ChoiceChip(
                        key: const ValueKey('lesson-export-png'),
                        label: const Text('長圖講義 PNG（上限 8 步）'),
                        selected: !isPdf,
                        onSelected: (_) => setDlg(() {
                          isPdf = false;
                          final r = clampLessonExportRange(steps.length, start, end, isPdf: false);
                          start = r.start;
                          end = r.end;
                        }),
                      ),
                    ],
                  ),
                  if (!isPdf && steps.length > maxLongLessonSteps)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '長圖模式單次最多 $maxLongLessonSteps 步（總高上限 $maxLongLessonHeightPx px）；超過請分批選取或改用多頁 PDF。',
                        style: TextStyle(fontSize: 11.5, color: dk(const Color(0xFF8A8378))),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      const Text('步驟範圍：'),
                      DropdownButton<int>(
                        key: const ValueKey('lesson-export-start'),
                        value: start,
                        items: [
                          for (var i = 0; i < steps.length; i++)
                            DropdownMenuItem(value: i, child: Text('第 ${i + 1} 步')),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setDlg(() {
                            start = v;
                            if (end < start) end = start;
                            final r = clampLessonExportRange(steps.length, start, end, isPdf: isPdf);
                            start = r.start;
                            end = r.end;
                          });
                        },
                      ),
                      const Text('到'),
                      DropdownButton<int>(
                        key: const ValueKey('lesson-export-end'),
                        value: end,
                        items: [
                          for (var i = start; i < (isPdf ? steps.length : math.min(steps.length, start + maxLongLessonSteps)); i++)
                            DropdownMenuItem(value: i, child: Text('第 ${i + 1} 步')),
                        ],
                        onChanged: (v) {
                          if (v != null) setDlg(() => end = v);
                        },
                      ),
                    ],
                  ),
                  SwitchListTile(
                    key: const ValueKey('lesson-export-privacy'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('隱私遮罩（隱藏姓名與生辰）'),
                    value: privacy,
                    onChanged: (v) => setDlg(() => privacy = v),
                  ),
                  if (privacy && hasStrokes)
                    Text(
                      '⚠ 隱私遮罩不會遮住手寫筆跡；若筆跡裡寫了姓名或生日，請先隱藏該圖層再匯出。',
                      key: const ValueKey('lesson-export-privacy-warn'),
                      style: TextStyle(fontSize: 12, color: dk(const Color(0xFFB35900))),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
              FilledButton(
                key: const ValueKey('lesson-export-go'),
                onPressed: () => Navigator.pop(ctx, (isPdf: isPdf, start: start, end: end, privacy: privacy)),
                child: Text(isPdf ? '匯出 PDF（${end - start + 1} 頁）' : '匯出長圖（${end - start + 1} 步）'),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null || !mounted) return;
    await _runLessonExport(steps, isPdf: picked.isPdf, start: picked.start, end: picked.end, privacy: picked.privacy);
  }

  Future<void> _runLessonExport(
    List<LessonStep> steps, {
    required bool isPdf,
    required int start,
    required int end,
    required bool privacy,
  }) async {
    final range = clampLessonExportRange(steps.length, start, end, isPdf: isPdf);
    if (range.end < range.start) return;
    final count = range.end - range.start + 1;

    // 完整備份匯出前的盤面狀態，於 try/finally 無條件還原
    final savedYear = _year;
    final savedYearText = _yearCtrl.text;
    final savedFm = _fm;
    final savedFmLeap = _fmLeap;
    final savedFd = _fd;
    final savedFh = _fh;
    final savedPeriodTab = _periodTab;
    final savedSelected = _selected;
    final savedFlyingSource = _flyingSource;
    final savedShowSelfHua = _showSelfHua;
    final savedFlyingHidden = _flyingHidden;
    final savedReveal = _reveal;
    final savedPrivacy = _privacyMode;
    final savedLessonAt = _lessonAt;
    final savedAnnotVisible = _annot.visible;
    final savedHiddenLayers = {
      for (var k = 0; k < _annot.layers.length; k++)
        if (_annot.layers[k].hidden) k,
    };

    var cancelled = false;
    var progressStep = 0;
    void Function(void Function())? setProgress;
    BuildContext? progressDlgCtx;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        progressDlgCtx = ctx;
        return StatefulBuilder(
          builder: (ctx, setS) {
            setProgress = setS;
            return AlertDialog(
              title: Text(isPdf ? '產生多頁 PDF 講義' : '產生長圖講義'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(value: count > 0 ? progressStep / count : null),
                  const SizedBox(height: 10),
                  Text('正在擷取第 $progressStep / $count 步…'),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    cancelled = true;
                  },
                  child: const Text('取消'),
                ),
              ],
            );
          },
        );
      },
    );

    final c = _chart;
    final name = (_savedCurrent?['name'] as String? ?? '').trim();
    String p2(int n) => n.toString().padLeft(2, '0');
    final birthSummary = c == null ? '' : '${c.birthY}-${p2(c.birthM)}-${p2(c.birthD)} ${c.birthTime} ${c.gender}';
    final schoolSummary = _school.isDefault ? '預設門派' : '自訂門派（庚干${_school.geng}／${_school.brightnessSchool}）';
    final headerFull = lessonExportHeader(
      name: name,
      birthSummary: birthSummary,
      schoolSummary: schoolSummary,
      privacy: privacy,
    );
    final headerLines = headerFull.split('\n');
    final headerTitle = headerLines.first;
    final headerSub = headerLines.length > 1 ? headerLines.sublist(1).join(' ') : '';
    final pal = _palette;
    final colors = LongImageColors(
      background: pal.board,
      text: pal.text,
      heading: pal.palaceName,
      line: pal.border,
      muted: pal.muted,
    );

    final pdfPages = <PdfRgbPage>[];
    final longItems = <({ui.Image board, int stepIndex, String summary, String note})>[];
    Uint8List? outputBytes;
    var missingCanvas = false;

    try {
      if (_annot.replaying) _annot.stopReplay();
      if (_annot.selected != null || _annot.laser.isNotEmpty) _annot.clearTransient();
      _annot.set(visible: true);

      for (var i = range.start; i <= range.end; i++) {
        if (cancelled || !mounted) break;
        progressStep = i - range.start + 1;
        setProgress?.call(() {});

        final s = steps[i];
        _year = s.year;
        _yearCtrl.text = s.year?.toString() ?? '';
        _fm = s.year == null ? null : s.month;
        _fmLeap = s.monthLeap;
        _fd = null;
        _fh = null;
        _periodTab = s.month != null ? '流月' : '流年';
        _selected = s.palace;
        _flyingSource = s.palace;
        _showSelfHua = s.palace != null;
        _flyingHidden = false;
        _reveal = s.reveal;
        _privacyMode = privacy;
        _annot.setHiddenLayers(s.hidden.toSet());
        _rebuild();
        await WidgetsBinding.instance.endOfFrame;
        if (cancelled || !mounted) break;

        final boundary = _shareKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary == null) {
          missingCanvas = true;
          break;
        }
        final ratio = isPdf ? 2.0 : 1.8;
        final boardImg = await boundary.toImage(pixelRatio: ratio);
        if (isPdf) {
          try {
            final page = await renderLessonPdfPage(
              boardImg,
              stepIndex: i,
              totalSteps: steps.length,
              pageNumber: i - range.start + 1,
              totalPages: count,
              headerTitle: headerTitle,
              headerSubtitle: headerSub,
              stepSummary: s.summary(_lessonPalaceLabel),
              note: s.note,
              colors: colors,
              includeHeader: i == range.start,
            );
            pdfPages.add(page);
          } finally {
            boardImg.dispose();
          }
        } else {
          longItems.add((board: boardImg, stepIndex: i, summary: s.summary(_lessonPalaceLabel), note: s.note));
        }
      }

      if (!cancelled && !missingCanvas && mounted) {
        if (isPdf && pdfPages.isNotEmpty) {
          outputBytes = buildImagePdf(pdfPages);
        } else if (!isPdf && longItems.isNotEmpty) {
          outputBytes = await composeLessonLongImage(
            longItems,
            headerTitle: headerTitle,
            headerSubtitle: headerSub,
            colors: colors,
          );
        }
      }
    } finally {
      for (final it in longItems) {
        it.board.dispose();
      }
      _year = savedYear;
      _yearCtrl.text = savedYearText;
      _fm = savedFm;
      _fmLeap = savedFmLeap;
      _fd = savedFd;
      _fh = savedFh;
      _periodTab = savedPeriodTab;
      _selected = savedSelected;
      _flyingSource = savedFlyingSource;
      _showSelfHua = savedShowSelfHua;
      _flyingHidden = savedFlyingHidden;
      _reveal = savedReveal;
      _privacyMode = savedPrivacy;
      _lessonAt = savedLessonAt;
      _annot.set(visible: savedAnnotVisible);
      _annot.setHiddenLayers(savedHiddenLayers);
      if (mounted) _rebuild();
      if (progressDlgCtx != null && progressDlgCtx!.mounted) {
        Navigator.of(progressDlgCtx!).pop();
      }
    }

    if (!mounted) return;
    if (missingCanvas) {
      _message('找不到盤面畫布，無法匯出講義');
      return;
    }
    if (cancelled || outputBytes == null) {
      _message('已取消匯出講義');
      return;
    }

    final fileName = lessonExportFileName(isPdf: isPdf, privacy: privacy);
    final mime = isPdf ? 'application/pdf' : 'image/png';
    if (!kIsWeb && Platform.isWindows) {
      try {
        final saved = await DeviceServices.saveBytes(fileName, outputBytes, mime: mime);
        if (saved != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('講義已儲存：$saved'),
              action: SnackBarAction(
                label: '開啟資料夾',
                onPressed: () => DeviceServices.openPath(saved, reveal: true),
              ),
            ),
          );
        }
        return;
      } on MissingPluginException {
        // 測試或未接原生通道時退回 SharePlus
      }
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(outputBytes);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: mime)],
      text: '紫微斗數講解講義${privacy ? '（隱私遮罩）' : ''}',
    ));
  }

  /// 講解中：盤面上方顯示第幾步與講稿，上一步／下一步／結束
  Widget _lessonBar(double width) {
    final steps = _lessonSteps;
    final i = (_lessonAt ?? 0).clamp(0, steps.isEmpty ? 0 : steps.length - 1);
    final note = steps.isEmpty ? '' : steps[i].note;
    return SizedBox(
      key: const ValueKey('lesson-bar'),
      width: width,
      height: 72,
      child: Row(children: [
        IconButton(
          key: const ValueKey('lesson-prev'),
          tooltip: '上一步（←）',
          icon: const Icon(Icons.chevron_left),
          onPressed: i > 0 ? () => _stepLesson(-1) : null,
        ),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('講解 ${i + 1}/${steps.length}',
                key: const ValueKey('lesson-label'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            if (note.isNotEmpty)
              Text(note, key: const ValueKey('lesson-note'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
          ]),
        ),
        IconButton(
          key: const ValueKey('lesson-bar-auto-replay'),
          tooltip: _lessonAutoReplay ? '切步自動回放：開' : '切步自動回放：關',
          icon: Icon(
            Icons.slow_motion_video,
            size: 20,
            color: _lessonAutoReplay ? Theme.of(context).colorScheme.primary : null,
          ),
          onPressed: () => _setBoardFlag('lessonAutoReplay', !_lessonAutoReplay),
        ),
        IconButton(
          key: const ValueKey('lesson-next'),
          tooltip: '下一步（→）',
          icon: const Icon(Icons.chevron_right),
          onPressed: i < steps.length - 1 ? () => _stepLesson(1) : null,
        ),
        IconButton(
          key: const ValueKey('lesson-end'),
          tooltip: '結束講解',
          icon: const Icon(Icons.close),
          onPressed: _endLesson,
        ),
      ]),
    );
  }
}
