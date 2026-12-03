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

  /// 講解步驟面板：列出各步、記下目前畫面、改講稿、排序、刪除、開始講解、複製講稿
  void _openLessonSheet() {
    if (_chart == null) return;
    if (_savedCurrent == null) {
      _message('講解步驟存在命盤紀錄裡，請先儲存這張命盤');
      return;
    }
    _sheet<void>((ctx, setSheet) {
      final steps = _lessonSteps;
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
      ]);
    });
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
