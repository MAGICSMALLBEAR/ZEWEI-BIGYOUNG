part of 'main.dart';

class SaveChartDialog extends StatefulWidget {
  final Map<String, dynamic> initialData;
  final List<String> existingCategories;
  final List<String> existingTags;
  final List<String> customCategories;
  final ValueChanged<List<String>>? onCustomCategoriesChanged;
  final bool isEdit;

  const SaveChartDialog({
    super.key,
    required this.initialData,
    required this.existingCategories,
    this.existingTags = const [],
    this.customCategories = const [],
    this.onCustomCategoriesChanged,
    this.isEdit = false,
  });

  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    required Map<String, dynamic> initialData,
    required List<String> existingCategories,
    List<String> existingTags = const [],
    List<String> customCategories = const [],
    ValueChanged<List<String>>? onCustomCategoriesChanged,
    bool isEdit = false,
  }) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => SaveChartDialog(
        initialData: initialData,
        existingCategories: existingCategories,
        existingTags: existingTags,
        customCategories: customCategories,
        onCustomCategoriesChanged: onCustomCategoriesChanged,
        isEdit: isEdit,
      ),
    );
  }

  @override
  State<SaveChartDialog> createState() => _SaveChartDialogState();
}

class _SaveChartDialogState extends State<SaveChartDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _relationCtrl;
  late final TextEditingController _notesCtrl;
  final _tagCtrl = TextEditingController();
  late List<String> _tags;
  late List<String> _custom;
  List<String> _suggested = const [];

  /// 時辰不詳（record['hourUnknown']）：盤面時間只是暫填，開盤時直接進「時辰不詳」頁
  late bool _hourUnknown = widget.initialData['hourUnknown'] == true;

  /// 內建分類（自建分類存在設定 customCategories）
  static const List<String> presetCategories = [
    '自己',
    '伴侶',
    '家人',
    '子女',
    '親戚',
    '長輩',
    '朋友',
    '同學',
    '同事',
    '主管',
    '客戶',
    '合作夥伴',
    '名人',
    '研究案例',
    '練習盤',
    '其他',
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialData['name'] as String? ?? '');
    _categoryCtrl = TextEditingController(text: widget.initialData['category'] as String? ?? '家人');
    _relationCtrl = TextEditingController(text: widget.initialData['relationship'] as String? ?? '');
    _notesCtrl = TextEditingController(text: widget.initialData['notes'] as String? ?? '');
    _tags = List.of(tagsOf(widget.initialData));
    _custom = List.of(widget.customCategories);
    try {
      final i = widget.initialData;
      final d = DateTime.parse(i['date'] as String);
      final t = (i['time'] as String).split(':').map(int.parse).toList();
      _suggested = suggestTags(zw.chartFromSolar(d.year, d.month, d.day, t[0], t[1],
          i['gender'] as String,
          school: i['school'] is Map
              ? zw.School.fromJson(Map<String, dynamic>.from(i['school'] as Map))
              : const zw.School()));
    } catch (_) {}
  }

  void _addTag(String raw) {
    final next = normalizeTags([..._tags, ...raw.split(RegExp(r'[,，、\s]+'))]);
    setState(() {
      _tags = next.take(50).map((t) => t.length > 40 ? t.substring(0, 40) : t).toList();
      _tagCtrl.clear();
    });
  }

  void _setCustom(List<String> next) {
    setState(() => _custom = next);
    widget.onCustomCategoriesChanged?.call(next);
  }

  Future<void> _newCategory() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('建立新分類'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 20,
          decoration: const InputDecoration(labelText: '分類名稱', hintText: '例如：讀書會、2026 諮詢'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('建立')),
        ],
      ),
    );
    final v = name?.trim() ?? '';
    if (v.isEmpty) return;
    if (!presetCategories.contains(v) && !_custom.contains(v)) _setCustom([..._custom, v]);
    setState(() => _categoryCtrl.text = v);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _relationCtrl.dispose();
    _notesCtrl.dispose();
    _tagCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final category = _categoryCtrl.text.trim().isEmpty ? '未分類' : _categoryCtrl.text.trim();
    final relation = _relationCtrl.text.trim();
    final notes = _notesCtrl.text.trim();
    if (category != '未分類' && !presetCategories.contains(category) && !_custom.contains(category)) {
      widget.onCustomCategoriesChanged?.call([..._custom, category]);
    }

    final result = LibraryData.record({
      ...{...widget.initialData}..remove('hourUnknown'),
      if (_hourUnknown) 'hourUnknown': true,
      'name': name,
      'category': category,
      'relationship': relation,
      'notes': notes,
      'tags': _tags,
      'id': widget.isEdit && widget.initialData['id'] != null
          ? widget.initialData['id']
          : 'record-${DateTime.now().microsecondsSinceEpoch}',
      'savedAt': DateTime.now().toUtc().toIso8601String(),
    });
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final allCats = <String>{...presetCategories, ..._custom, ...widget.existingCategories}.toList();
    final curCat = _categoryCtrl.text.trim();
    final bDate = widget.initialData['date'] ?? '';
    final bTime = widget.initialData['time'] ?? '';
    final bGender = widget.initialData['gender'] ?? '男';

    return AlertDialog(
      title: Row(
        children: [
          Icon(widget.isEdit ? Icons.edit : Icons.bookmark_add, color: Colors.amber.shade900),
          const SizedBox(width: 8),
          Text(widget.isEdit ? '編輯命盤資料與分類' : '儲存此命盤至檔案夾'),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Text(
                  '生辰：$bDate  ${_hourUnknown ? '時辰不詳' : bTime}  $bGender命',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              SwitchListTile(
                key: const ValueKey('save-hour-unknown'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _hourUnknown,
                onChanged: (v) => setState(() => _hourUnknown = v),
                title: const Text('時辰不詳', style: TextStyle(fontSize: 13)),
                subtitle: const Text('不知道出生時辰：盤面時間只是暫填，開盤時直接進「時辰不詳」頁比較 12 個時辰',
                    style: TextStyle(fontSize: 11)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '姓名／稱呼 *',
                  hintText: '例如：王小明、小陳',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              const Text('分類（可按「＋ 新增分類」自建，長按自建分類可刪除）：',
                  style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  ...allCats.map((cat) {
                    final sel = curCat == cat;
                    final chip = ChoiceChip(
                      avatar: _custom.contains(cat) ? const Icon(Icons.person_pin, size: 14) : null,
                      label: Text(cat, style: const TextStyle(fontSize: 11)),
                      selected: sel,
                      onSelected: (val) {
                        if (val) {
                          setState(() => _categoryCtrl.text = cat);
                        }
                      },
                    );
                    if (!_custom.contains(cat)) return chip;
                    return GestureDetector(
                      onLongPress: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('刪除分類「$cat」？'),
                            content: const Text('只會從快速選單移除；已存在這個分類的命盤不受影響。'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('刪除')),
                            ],
                          ),
                        );
                        if (ok == true) _setCustom(_custom.where((c) => c != cat).toList());
                      },
                      child: chip,
                    );
                  }),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 14),
                    label: const Text('新增分類', style: TextStyle(fontSize: 11)),
                    onPressed: _newCategory,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _categoryCtrl,
                decoration: const InputDecoration(
                  labelText: '分類名稱 *',
                  hintText: '例如：家人、朋友、客戶、自己...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _relationCtrl,
                decoration: const InputDecoration(
                  labelText: '關係（選填）',
                  hintText: '例如：本人、父親、配偶、摯友、合作夥伴',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              const Text('標籤（可多個，用於篩選與統計）：',
                  style: TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.bold)),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final t in _tags)
                  InputChip(
                    label: Text(t, style: const TextStyle(fontSize: 11)),
                    onDeleted: () => setState(() => _tags.remove(t)),
                  ),
              ]),
              TextField(
                controller: _tagCtrl,
                decoration: InputDecoration(
                  labelText: '新增標籤',
                  hintText: '輸入後按 Enter；可用逗號一次加多個',
                  isDense: true,
                  suffixIcon: IconButton(
                      icon: const Icon(Icons.add), onPressed: () => _addTag(_tagCtrl.text)),
                ),
                onSubmitted: _addTag,
              ),
              () {
                final picks = normalizeTags([..._suggested, ...widget.existingTags])
                    .where((t) => !_tags.contains(t))
                    .take(16)
                    .toList();
                if (picks.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 4, runSpacing: 2, children: [
                    for (final t in picks)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(_suggested.contains(t) ? Icons.auto_awesome : Icons.add,
                            size: 14),
                        label: Text(t, style: const TextStyle(fontSize: 11)),
                        onPressed: () => _addTag(t),
                      ),
                  ]),
                );
              }(),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: '備註事項（選填）',
                  hintText: '例如：詢問投資財運、創業時間點...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.check, size: 16),
          label: const Text('確定儲存'),
        ),
      ],
    );
  }
}

extension _RecordFeatures on _ChartPageState {
  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<bool> _persistLibrary([LibraryData? candidate]) async {
    final next = candidate ?? _library;
    try {
      if (widget.saveLibrary != null) {
        await widget.saveLibrary!(next);
      } else {
        await next.save(await _docDir());
      }
      if (!mounted) return false;
      _refresh(() {
        _library = next;
        _history = next.records;
        zw.PalaceNaming.apply(next.settings); // 還原備份、雲端同步後跟著換
        DisplayNames.apply(next.settings);
        displayNotifier.value = DisplayPrefs.fromSettings(next.settings);
        arrowNotifier.value = ArrowStyle.fromJson(next.settings['arrowStyle']);
      });
      _libraryRevision.value++;
      _loadSavedFont();
      return true;
    } catch (e) {
      _message('資料未儲存：$e');
      return false;
    }
  }

  Future<void> _backupLibrary() async {
    _library.settings = {..._library.settings, ..._school.toJson()};
    try {
      final ok = await DeviceServices.saveText(
          'ziwei-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json',
          _library.backup());
      if (ok) {
        _message('備份已儲存，包含 ${_history.length} 筆命盤與學習紀錄'
            '（不含 Gemini API Key 與 WebDAV 密碼，換機後需重新填寫）');
      }
    } on MissingPluginException {
      final dir = await getTemporaryDirectory();
      final f = await File('${dir.path}/ziwei-backup.json')
          .writeAsString(_library.backup());
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: '紫微斗數使用者資料備份'));
    } catch (e) {
      _message('無法匯出備份：$e');
    }
  }

  Future<void> _restoreLibrary({bool paste = false}) async {
    try {
      String? text;
      if (paste) {
        if (!mounted) return;
        final fields = await showDialog<Map<String, String>>(
            context: context,
            builder: (_) => const FieldsDialog(
                title: '貼上 JSON 備份',
                fields: {'text': '備份內容'},
                multiline: {'text'}));
        text = fields?['text'];
      } else {
        try {
          text = await DeviceServices.readBackup();
        } on MissingPluginException {
          return await _restoreLibrary(paste: true);
        }
      }
      if (text == null || text.trim().isEmpty || !mounted) return;
      final incoming = LibraryData.parseBackup(text);
      var overwrite = false, restoreSettings = true;
      final duplicates = incoming.records
          .where((r) => _history.any(
              (old) => LibraryData.identity(old) == LibraryData.identity(r)))
          .length;
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => StatefulBuilder(
              builder: (ctx, update) => AlertDialog(
                    title: const Text('還原預覽'),
                    content: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                          '命盤 ${incoming.records.length} 筆，其中相同編號 $duplicates 筆。\n'
                          '學習紀錄 ${incoming.learning.length} 筆、事件 ${incoming.events.length} 筆、定盤評估 ${incoming.assessments.length} 筆、合盤對象 ${incoming.partners.length} 筆、自訂出生地 ${incoming.places.length} 筆。\n現有資料會保留並合併。'),
                      CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('以備份更新相同編號的資料'),
                          value: overwrite,
                          onChanged: (v) =>
                              update(() => overwrite = v ?? false)),
                      CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('還原門派設定'),
                          value: restoreSettings,
                          onChanged: (v) =>
                              update(() => restoreSettings = v ?? true)),
                    ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('取消')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('確認合併還原'))
                    ],
                  )));
      if (confirmed != true || !mounted) return;
      final next = _library.merge(incoming,
          overwrite: overwrite, restoreSettings: restoreSettings);
      if (await _persistLibrary(next)) {
        _school = zw.School.fromJson(next.settings);
        _rebuild();
        _message('還原完成，目前共有 ${_history.length} 筆命盤');
      }
    } catch (e) {
      _message('備份無法還原，原有資料保留：$e');
    }
  }

  /// 命盤庫所有標籤，依使用次數排序
  List<String> get _allTags {
    final n = <String, int>{};
    for (final r in _history) {
      for (final t in tagsOf(r)) {
        n[t] = (n[t] ?? 0) + 1;
      }
    }
    return n.keys.toList()..sort((a, b) => n[b]! - n[a]!);
  }

  /// 自建分類（設定 customCategories）
  List<String> get _customCategories => (_library.settings['customCategories'] is List)
      ? (_library.settings['customCategories'] as List).map((e) => '$e').toList()
      : const [];
  void _setCustomCategories(List<String> v) {
    _library.settings['customCategories'] = v;
    _persistLibrary();
  }

  List<String> get _existingCategories => _history
      .map((r) => r['category'] as String? ?? '')
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList();

  /// 套用定盤確認後的時辰（可選擇一併更新已存命盤時間並解除「時辰不詳」標記）
  Future<void> _applyRectifiedTime(int hour, int minute,
      {bool saveToRecord = false}) async {
    if (saveToRecord) {
      final saved = _savedCurrent ??
          (_activeRecord['id'] != null
              ? _history.where((r) => r['id'] == _activeRecord['id']).firstOrNull
              : null);
      if (saved != null) {
        final raw = Map<String, dynamic>.from(saved);
        raw['time'] = '${_ChartPageState._two(hour)}:${_ChartPageState._two(minute)}';
        raw['place'] = '';
        raw.remove('placeName');
        raw.remove('hourUnknown');
        final updated = LibraryData.record(raw);
        final next = [
          for (final r in _history)
            if (LibraryData.identity(r) == LibraryData.identity(saved)) updated else r,
        ];
        if (await _saveHistory(next)) {
          _applyInput(updated);
          _message('已套用定盤時辰並更新命盤【${recordLabel(updated)}】（存為排盤時間，已清除出生地校正）');
          return;
        }
      }
    }
    _birthTime = TimeOfDay(hour: hour, minute: minute);
    _place = '';
    _rebuild();
  }

  /// 目前生辰已存在命盤庫的那一筆（同生日、時間、性別、出生地）
  Map<String, dynamic>? get _savedCurrent {
    final i = _currentInput();
    String k(Map r) => '${r['date']}|${r['time']}|${r['gender']}|${r['place'] ?? ''}|${r['twinOrder'] ?? 1}';
    final id = _activeRecord['id'];
    return _history.where((r) => id != null && r['id'] == id && k(r) == k(i)).firstOrNull ??
        _history.where((r) => k(r) == k(i)).firstOrNull;
  }

  Future<Map<String, dynamic>?> _editRecord(Map<String, dynamic> input,
      {bool create = false}) async {
    return await SaveChartDialog.show(
      context,
      initialData: input,
      existingCategories: _existingCategories,
      existingTags: _allTags,
      customCategories: _customCategories,
      onCustomCategoriesChanged: _setCustomCategories,
      isEdit: !create,
    );
  }

  Future<void> _saveCurrentChart() async {
    final saved = _savedCurrent;
    final r = await SaveChartDialog.show(
      context,
      initialData: saved == null
          ? _currentInput()
          : {
              ..._currentInput(),
              for (final k in ['id', 'name', 'category', 'relationship', 'notes', 'tags', 'hourUnknown'])
                if (saved[k] != null) k: saved[k],
            },
      existingCategories: _existingCategories,
      existingTags: _allTags,
      customCategories: _customCategories,
      onCustomCategoriesChanged: _setCustomCategories,
      isEdit: saved != null,
    );
    if (r != null) {
      final next = [
        r,
        ..._history.where((x) => LibraryData.identity(x) != LibraryData.identity(r))
      ];
      if (await _saveHistory(next, newProfile: r['id'] as String)) {
        _activeRecord = r;
        _message('已成功儲存命盤【${recordLabel(r)}】至分類【${r['category']}】');
      }
    }
  }

  /// 一鍵把命盤庫的閏月規則統一成目前設定（只改規則不同的那幾筆）
  Future<void> _unifyLeapRule(Map<String, LeapStatus> status) async {
    final current = _school.leap;
    final targets = _history.where((r) => status[LibraryData.identity(r)]?.differs == true).toList();
    if (targets.isEmpty) return;
    final changed = targets.where((r) => status[LibraryData.identity(r)]!.changes).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('閏月規則統一為「$current」'),
        content: Text('共 ${targets.length} 筆命盤的閏月規則與目前設定不同。'
            '${changed.isEmpty ? '這些都不是閏月生，改了命盤不會變。' : '其中 ${changed.length} 筆是閏月生，改了之後命宮、身宮或五行局會變：${changed.map(recordLabel).join('、')}。'}'
            '\n\n其他門派設定不動；之後仍可在每筆的門派設定改回。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('全部改')),
        ],
      ),
    );
    if (ok != true) return;
    final ids = {for (final r in targets) LibraryData.identity(r)};
    if (await _saveHistory([for (final r in _history) ids.contains(LibraryData.identity(r)) ? withLeapRule(r, current) : r])) {
      if (_activeRecord.isNotEmpty && ids.contains(LibraryData.identity(_activeRecord))) _applyInput(_activeRecord);
      _message('已將 ${targets.length} 筆命盤的閏月規則改為「$current」');
    }
  }

  void _openRecords() {
    var query = '', category = '';
    final tagFilter = <String>{};
    Map<String, LeapStatus>? leapCache;
    _sheet<void>((ctx, update) {
      final allTags = _allTags;
      final leap = leapCache ??= {
        for (final r in _history) LibraryData.identity(r): leapStatus(r, _school.leap, _recordChart),
      };
      final leapDiffers = leap.values.where((s) => s.differs).length;
      final leapChanges = leap.values.where((s) => s.changes).length;
      tagFilter.retainAll(allTags);
      final groups = _history
          .map((r) => r['category'] as String? ?? '')
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      final filtered = _history
          .where((r) =>
              (category.isEmpty || r['category'] == category) &&
              tagFilter.every(tagsOf(r).contains) &&
              (tagsOf(r).any((t) => t.toLowerCase().contains(query.toLowerCase())) ||
              [
                'name',
                'relationship',
                'category',
                'notes',
                'date',
                'time'
              ].any((k) =>
                  '${r[k] ?? ''}'.toLowerCase().contains(query.toLowerCase()))))
          .toList();
      Future<void> refreshAfter(Future<void> Function() action) async {
        await action();
        if (ctx.mounted) update(() {});
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('命盤檔案（${_history.length}）',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        const Text('點選載入；編輯姓名、關係、分類及備註。備份可在換機後還原。',
            style: TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.tonal(
              onPressed: () async {
                final r = await _editRecord(_currentInput(),
                    create: _activeRecord.isEmpty);
                if (r == null) return;
                final next = [
                  r,
                  ..._history.where(
                      (x) => LibraryData.identity(x) != LibraryData.identity(r))
                ];
                if (await _saveHistory(next, newProfile: r['id'] as String)) {
                  _activeRecord = r;
                }
                if (ctx.mounted) update(() {});
              },
              child: const Text('儲存目前命盤')),
          OutlinedButton(
              onPressed: () async {
                final r = await _editRecord(_currentInput(), create: true);
                if (r != null &&
                    await _saveHistory([r, ..._history],
                        newProfile: r['id'] as String)) {
                  _activeRecord = r;
                }
                if (ctx.mounted) update(() {});
              },
              child: const Text('另存為新命盤')),
          OutlinedButton(
              onPressed: _backupLibrary, child: const Text('匯出完整備份')),
          OutlinedButton(
              onPressed: () => refreshAfter(_restoreLibrary),
              child: const Text('選檔還原')),
          TextButton(
              onPressed: () => refreshAfter(() => _restoreLibrary(paste: true)),
              child: const Text('貼上還原')),
          ElevatedButton.icon(
              icon: const Icon(Icons.cloud_sync, size: 16),
              onPressed: () => _openWebDavSyncDialog(ctx),
              label: const Text('雲端同步')),
          OutlinedButton.icon(
              icon: const Icon(Icons.bar_chart, size: 16),
              onPressed: _history.isEmpty
                  ? null
                  : () => _openRecordStats(
                      category: category.isEmpty ? null : category, tags: tagFilter.toSet()),
              label: const Text('同類盤統計')),
        ]),
        if (leapDiffers > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              key: const ValueKey('unify-leap'),
              icon: Icon(Icons.rule, size: 16, color: leapChanges > 0 ? const Color(0xFFB3121B) : null),
              onPressed: () async {
                await _unifyLeapRule(leap);
                leapCache = null;
                if (ctx.mounted) update(() {});
              },
              label: Text('閏月規則統一為「${_school.leap}」（$leapDiffers 筆不同'
                  '${leapChanges > 0 ? '，$leapChanges 筆閏月生命盤會變' : ''}）'),
            ),
          ),
        TextField(
            decoration: const InputDecoration(
                labelText: '搜尋姓名、關係、分類、標籤、備註或生日', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => update(() => query = v)),
        if (groups.isNotEmpty)
          Wrap(spacing: 6, children: [
            ChoiceChip(
                label: const Text('全部分類'),
                selected: category.isEmpty,
                onSelected: (_) => update(() => category = '')),
            for (final g in groups)
              ChoiceChip(
                  label: Text(g),
                  selected: category == g,
                  onSelected: (_) => update(() => category = g)),
          ]),
        if (allTags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 6, runSpacing: 2, children: [
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('標籤：', style: TextStyle(fontSize: 12)),
              ),
              for (final t in allTags)
                FilterChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(t, style: const TextStyle(fontSize: 11)),
                    selected: tagFilter.contains(t),
                    onSelected: (on) =>
                        update(() => on ? tagFilter.add(t) : tagFilter.remove(t))),
            ]),
          ),
        if (filtered.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('沒有符合的命盤。')),
        SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .45,
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (ctx2, index) {
                final r = filtered[index];
                final cat = (r['category'] as String?)?.trim().isNotEmpty == true
                    ? (r['category'] as String).trim()
                    : '未分類';
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.amber.shade100,
                      child: Text(
                        (r['name'] as String?)?.trim().isNotEmpty == true
                            ? (r['name'] as String).trim().substring(0, 1)
                            : (r['gender'] == '女' ? '女' : '男'),
                        style: TextStyle(
                            color: Colors.amber.shade900,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Row(
                      children: [
                        Text(recordLabel(r),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.blue.shade300),
                          ),
                          child: Text(
                            cat,
                            style: TextStyle(
                                fontSize: 10,
                                color: Colors.blue.shade800,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text('${r['date']} ${r['hourUnknown'] == true ? '時辰不詳' : r['time']} ${r['gender']}命${(r['twinOrder'] ?? 1) > 1 ? '（第 ${r['twinOrder']} 胎）' : ''}'
                        '${[
                      r['relationship'],
                      r['placeName'] ?? r['place']
                    ].where((s) => s != null && s != '').map((s) => ' · $s').join()}'
                        '${tagsOf(r).isEmpty ? '' : '\n標籤：${tagsOf(r).join('、')}'}'
                        '${(r['notes'] ?? '') == '' ? '' : '\n備註：${r['notes']}'}'
                        '\n${leap[LibraryData.identity(r)]?.label ?? ''}'
                        '${leap[LibraryData.identity(r)]?.differs == true ? '　≠ 目前「${_school.leap}」' : ''}',
                        style: TextStyle(
                            color: leap[LibraryData.identity(r)]?.changes == true
                                ? const Color(0xFFB3121B)
                                : null)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _applyInput(r);
                      if (r['hourUnknown'] == true) {
                        _message('已載入命盤：${recordLabel(r)}（時辰不詳，盤面時間為暫填）');
                        _openUnknownHour();
                      } else {
                        _message('已載入命盤：${recordLabel(r)}（分類：$cat）');
                      }
                    },
                  trailing: PopupMenuButton<String>(
                      onSelected: (value) async {
                        if (value == 'edit') {
                          final edited = await _editRecord(r);
                          if (edited != null) {
                            await _saveHistory([
                              for (final x in _history)
                                if (LibraryData.identity(x) ==
                                    LibraryData.identity(r))
                                  edited
                                else
                                  x
                            ]);
                          }
                        } else if (value == 'copy') {
                          final edited = await _editRecord(r, create: true);
                          if (edited != null) {
                            await _saveHistory([edited, ..._history]);
                          }
                        } else if (value == 'delete') {
                          final yes = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                      title: const Text('刪除命盤'),
                                      content: Text('刪除「${recordLabel(r)}」？'),
                                      actions: [
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(c, false),
                                            child: const Text('取消')),
                                        FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(c, true),
                                            child: const Text('刪除'))
                                      ]));
                          if (yes == true) {
                            await _saveHistory(_history
                                .where((x) =>
                                    LibraryData.identity(x) !=
                                    LibraryData.identity(r))
                                .toList());
                          }
                        }
                        if (ctx.mounted) update(() {});
                      },
                      itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('編輯資料')),
                            PopupMenuItem(value: 'copy', child: Text('另存命盤')),
                            PopupMenuItem(value: 'delete', child: Text('刪除'))
                          ]),
                  ),
                );
              },
            )),
      ]);
    });
  }

  Future<void> _openWebDavSyncDialog(BuildContext parentCtx) async {
    final webdav = (_library.settings['webdav'] is Map)
        ? Map<String, dynamic>.from(_library.settings['webdav'] as Map)
        : <String, dynamic>{};

    final urlCtrl = TextEditingController(text: (webdav['url'] ?? '') as String);
    final userCtrl = TextEditingController(text: (webdav['user'] ?? '') as String);
    final passCtrl = TextEditingController(text: (webdav['pass'] ?? '') as String);
    var statusMsg = '';
    var isLoading = false;

    await showDialog(
      context: parentCtx,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.cloud_sync, color: Color(0xFF1565C0)),
              SizedBox(width: 8),
              Text('WebDAV 雲端備份與多裝置同步'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '支援 Nextcloud, 堅果雲, Synology NAS 等相容 WebDAV 服務，可跨手機與電腦雙向無縫同步命盤。',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'WebDAV 伺服器網址 (URL)',
                      hintText: 'https://dav.jianguoyun.com/dav/',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: userCtrl,
                    decoration: const InputDecoration(
                      labelText: '使用者名稱 / 帳號',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '應用程式專用密碼',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (statusMsg.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: statusMsg.contains('成功') ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        statusMsg,
                        style: TextStyle(
                          fontSize: 12,
                          color: statusMsg.contains('成功') ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                        ),
                      ),
                    ),
                  ],
                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.network_check, size: 16),
                        label: const Text('測試連線'),
                        onPressed: isLoading
                            ? null
                            : () async {
                                setDlgState(() {
                                  isLoading = true;
                                  statusMsg = '連線測試中...';
                                });
                                final res = await WebDavSync.testConnection(
                                  url: urlCtrl.text,
                                  username: userCtrl.text,
                                  password: passCtrl.text,
                                );
                                setDlgState(() {
                                  isLoading = false;
                                  statusMsg = res.$2;
                                });
                              },
                      ),
                      FilledButton.icon(
                        icon: const Icon(Icons.cloud_upload, size: 16),
                        label: const Text('上傳備份至雲端'),
                        onPressed: isLoading
                            ? null
                            : () async {
                                setDlgState(() {
                                  isLoading = true;
                                  statusMsg = '正在上傳備份資料...';
                                });
                                _library.settings['webdav'] = {
                                  'url': urlCtrl.text.trim(),
                                  'user': userCtrl.text.trim(),
                                  'pass': passCtrl.text.trim(),
                                };
                                await _persistLibrary();

                                final res = await WebDavSync.uploadBackup(
                                  url: urlCtrl.text,
                                  username: userCtrl.text,
                                  password: passCtrl.text,
                                  backupJson: _library.backup(),
                                );
                                setDlgState(() {
                                  isLoading = false;
                                  statusMsg = res.$2;
                                });
                              },
                      ),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.cloud_download, size: 16),
                        label: const Text('從雲端下載並合併'),
                        onPressed: isLoading
                            ? null
                            : () async {
                                setDlgState(() {
                                  isLoading = true;
                                  statusMsg = '正在自雲端獲取備份...';
                                });
                                final res = await WebDavSync.downloadBackup(
                                  url: urlCtrl.text,
                                  username: userCtrl.text,
                                  password: passCtrl.text,
                                );
                                if (res.$1 != null) {
                                  try {
                                    final incoming = LibraryData.parseBackup(res.$1!);
                                    // merge 回傳新物件，不會改動 _library；要拿回傳值去存
                                    final next = _library.merge(incoming,
                                        overwrite: false, restoreSettings: true);
                                    if (!await _persistLibrary(next)) {
                                      setDlgState(() {
                                        isLoading = false;
                                        statusMsg = '已下載，但寫入本機失敗，原有資料保留。';
                                      });
                                      return;
                                    }
                                    _school = zw.School.fromJson(next.settings);
                                    _rebuild();
                                    setDlgState(() {
                                      isLoading = false;
                                      statusMsg = '下載成功！已合併雲端命盤與紀錄。';
                                    });
                                    _message('已同步雲端資料，現有 ${_history.length} 筆命盤');
                                  } catch (e) {
                                    setDlgState(() {
                                      isLoading = false;
                                      statusMsg = '解析備份內容失敗：$e';
                                    });
                                  }
                                } else {
                                  setDlgState(() {
                                    isLoading = false;
                                    statusMsg = res.$2;
                                  });
                                }
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('關閉'),
            ),
          ],
        ),
      ),
    );
  }
}
