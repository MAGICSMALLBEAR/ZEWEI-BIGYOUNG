part of 'main.dart';

/// 宮位筆記：每張已存命盤的每個宮位可以寫自己的判斷。
/// 存在命盤紀錄的 palaceNotes（宮名 → 文字），隨備份匯出、與 PWA 互通；
/// 宮格右上角標 ✎，主題報告與分享圖（現代卡片、四宮長圖）會附上。
extension _PalaceNoteUi on _ChartPageState {
  Map<String, String> get _palaceNotes => palaceNotesOf(_activeRecord);

  String _palaceNote(String palace) => _palaceNotes[palace] ?? '';

  // ------------------------------------------------------------ 畫筆標註（與宮位筆記一樣存在命盤紀錄）
  String get _annotationKey {
    final c = _chart;
    if (_activeRecord.isNotEmpty) return LibraryData.identity(_activeRecord);
    return c == null ? '' : 'unsaved:${c.birthY}-${c.birthM}-${c.birthD} ${c.birthTime} ${c.gender}';
  }

  /// 換盤時載入該盤筆跡；未存檔時畫的筆跡在儲存命盤後一併寫入
  void _syncAnnotations() {
    final k = _annotationKey;
    if (k == _annotKey) return;
    final c = _chart;
    final unsavedSig = c == null ? '' : 'unsaved:${c.birthY}-${c.birthM}-${c.birthD} ${c.birthTime} ${c.gender}';
    final sameUnsaved = unsavedSig.isNotEmpty && _annotKey == unsavedSig;
    final carry = sameUnsaved && _activeRecord.isNotEmpty && docOf(_activeRecord).isEmpty && !_annot.doc.isEmpty
        ? _annot.doc
        : null;
    _annotKey = k;
    if (carry != null) {
      Future.microtask(() => _saveAnnotations(carry));
      return;
    }
    final doc = _activeRecord.isEmpty ? const AnnoDoc([]) : docOf(_activeRecord);
    _annot.loadSilently(doc.strokes, doc.layers);
    _annot.stylusOnly = _library.settings['annoStylusOnly'] == true;
    _annot.editing = false;
    _annot.tool = 'pen'; // 換盤時回到筆，和 PWA 一致
    _annotEditingSeen = false;
  }

  /// 筆跡改變時排入存檔（AnnotationSaver 合併連續變更、依序寫入）
  Future<void> _saveAnnotations(AnnoDoc doc) {
    if (_activeRecord.isEmpty) return Future.value();
    return _annotSaver.save(LibraryData.identity(_activeRecord), doc);
  }

  /// 實際寫入：在資料寫入佇列中才把筆跡套到最新的命盤清單，不用呼叫當時的舊快照，
  /// 以免和同時進行的其他存檔（宮位筆記等）互相覆蓋
  Future<void> _writeAnnotations(String id, AnnoDoc doc) async {
    try {
      final next = await _libraryController.update((cur) {
        applyRecordAnnotations(cur.records, id, doc, LibraryData.identity);
        return cur;
      });
      if (!mounted) return;
      if (_activeRecord.isNotEmpty && LibraryData.identity(_activeRecord) == id) {
        _activeRecord = next.records.where((r) => LibraryData.identity(r) == id).firstOrNull ?? _activeRecord;
        _annotKey = _annotationKey;
      }
      _refresh(() {});
    } catch (e) {
      _message('筆跡未儲存：$e');
    }
  }

  Future<String?> _askAnnotationText([String initial = '']) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(initial.isEmpty ? '加入文字' : '修改文字'),
        content: TextField(
          key: const ValueKey('anno-text-field'),
          controller: ctrl,
          autofocus: true,
          maxLength: maxTextLength,
          decoration: const InputDecoration(hintText: '例如：這一年換工作'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              key: const ValueKey('anno-text-ok'), onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('加入')),
        ],
      ),
    );
  }

  /// 畫筆模式或筆跡回放時盤面上方的工具列
  Widget _annotationBar() => AnimatedBuilder(
        animation: _annot,
        builder: (context, _) => _annot.replaying
            ? AnnotationReplayBar(controller: _annot)
            : !_annot.editing
                ? const SizedBox.shrink()
                : AnnotationToolbar(
                    controller: _annot,
                    askText: _askAnnotationText,
                    hint: _activeRecord.isEmpty
                        ? '這張盤還沒儲存：筆跡先留在畫面上，儲存命盤後才會保存'
                        : '筆跡自動存在這張命盤，隨備份帶走；畫筆模式時暫停縮放與點宮位',
                  ),
      );

  Future<void> _setPalaceNote(String palace, String text) async {
    if (_activeRecord.isEmpty) return;
    final notes = {...?(_activeRecord['palaceNotes'] as Map?)?.cast<String, dynamic>()};
    final t = text.trim();
    if (t.isEmpty) {
      notes.remove(palace);
    } else {
      notes[palace] = t;
    }
    final r = {..._activeRecord, 'palaceNotes': notes};
    final id = LibraryData.identity(r);
    await _saveHistory([for (final x in _history) LibraryData.identity(x) == id ? r : x]);
    _refresh(() {});
  }

  Future<void> _editPalaceNote(zw.Palace p) async {
    final ctrl = TextEditingController(text: _palaceNote(p.name));
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${zw.pn(p.name)}${p.name.endsWith('宮') ? '' : '宮'}筆記'),
        content: TextField(
          key: const ValueKey('palace-note-field'),
          controller: ctrl,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          maxLength: 2000,
          decoration: const InputDecoration(
              border: OutlineInputBorder(), hintText: '寫下你對這一宮的判斷、印證過的事'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          if (ctrl.text.isNotEmpty)
            TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('刪除')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('儲存')),
        ],
      ),
    );
    if (text == null) return;
    await _setPalaceNote(p.name, text);
    _message(text.trim().isEmpty ? '已刪除筆記' : '已儲存${zw.pn(p.name)}筆記');
  }

  /// 宮位詳情最上方的「我的筆記」區塊（用 StatefulBuilder，改完不必關掉面板）
  Widget _palaceNoteBox(zw.Palace p) => StatefulBuilder(builder: (ctx, setBox) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final note = _palaceNote(p.name);
        return Container(
          key: ValueKey('palace-note-${p.name}'),
          margin: const EdgeInsets.only(top: 6, bottom: 4),
          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF26231C) : const Color(0xFFFFF8E7),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isDark ? const Color(0xFF4A4232) : const Color(0xFFF0DFB5)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.only(top: 2, right: 6),
              child: Text('📝', style: TextStyle(fontSize: 14)),
            ),
            Expanded(
              child: _activeRecord.isEmpty
                  ? Text('儲存命盤後，可以在每個宮位寫自己的筆記。',
                      style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378))))
                  : Text(note.isEmpty ? '我的筆記（點右邊新增）' : note,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: note.isEmpty ? dk(const Color(0xFF8A8378)) : null)),
            ),
            if (_activeRecord.isEmpty)
              TextButton(onPressed: _saveCurrentChart, child: const Text('儲存'))
            else
              IconButton(
                key: ValueKey('edit-note-${p.name}'),
                tooltip: note.isEmpty ? '新增筆記' : '修改筆記',
                icon: Icon(note.isEmpty ? Icons.add_comment_outlined : Icons.edit_note, size: 20),
                onPressed: () async {
                  await _editPalaceNote(p);
                  setBox(() {});
                },
              ),
          ]),
        );
      });
}
