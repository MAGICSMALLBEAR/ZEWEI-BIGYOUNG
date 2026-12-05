part of 'main.dart';

extension _RecordFeatures on _ChartPageState {
  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<bool> _persistLibrary([LibraryData? candidate, String? expectedRevision]) async {
    var next = candidate ?? _library;
    try {
      next = await _libraryController.save(next, expectedRevision: expectedRevision);
      if (!mounted) return false;
      _refresh(() {
        zw.PalaceNaming.apply(next.settings); // 還原備份、雲端同步後跟著換
        DisplayNames.apply(next.settings);
        displayNotifier.value = DisplayPrefs.fromSettings(next.settings);
        applyAppearance(next.settings);
        arrowNotifier.value = ArrowStyle.fromJson(next.settings['arrowStyle']);
      });
      unawaited(_loadSavedFont());
      return true;
    } catch (e) {
      _message('資料未儲存：$e');
      return false;
    }
  }

  Future<String?> _askBackupPassword(
      {required bool confirm, String? errorText}) async {
    if (!mounted) return null;
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    var obscure = true;
    var inlineError = errorText;
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => AlertDialog(
            title: Text(confirm ? '設定加密備份密碼' : '輸入加密備份密碼'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    confirm
                        ? '以 AES-256-GCM 加密完整備份，App 與 PWA 皆可解密還原。\n忘記密碼將無法還原，系統不會保存備份密碼。'
                        : '偵測到密碼加密備份，請輸入匯出時設定的密碼。',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('backup-password-input'),
                    controller: passCtrl,
                    obscureText: obscure,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: '備份密碼（至少 ${BackupCrypto.minPasswordLength} 字元）',
                      suffixIcon: IconButton(
                        tooltip: obscure ? '顯示密碼' : '隱藏密碼',
                        icon: Icon(
                            obscure ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => update(() => obscure = !obscure),
                      ),
                    ),
                  ),
                  if (confirm) ...[
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('backup-password-confirm'),
                      controller: confirmCtrl,
                      obscureText: obscure,
                      decoration: const InputDecoration(labelText: '再次輸入密碼'),
                    ),
                  ],
                  if (inlineError != null && inlineError!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      inlineError!,
                      key: const ValueKey('backup-password-error'),
                      style: TextStyle(
                          color: dk(const Color(0xFFB3121B)), fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
              FilledButton(
                onPressed: () {
                  final pass = passCtrl.text;
                  if (confirm) {
                    if (pass.length < BackupCrypto.minPasswordLength) {
                      update(() => inlineError = '請輸入至少 ${BackupCrypto.minPasswordLength} 個字元的備份密碼');
                      return;
                    }
                    if (pass != confirmCtrl.text) {
                      update(() => inlineError = '兩次輸入的密碼不一致');
                      return;
                    }
                  } else if (pass.isEmpty) {
                    update(() => inlineError = '請輸入備份密碼');
                    return;
                  }
                  Navigator.pop(ctx, pass);
                },
                child: Text(confirm ? '確認加密匯出' : '解密並預覽'),
              ),
            ],
          ),
        ),
      );
    } finally {
      passCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _backupLibrary({bool encrypted = false}) async {
    String? password;
    if (encrypted) {
      password = await _askBackupPassword(confirm: true);
      if (password == null || !mounted) return;
    }
    _library.settings = {..._library.settings, ..._school.toJson()};
    final covered = PersonalData.copy(_library);
    final dateTag = DateTime.now().toIso8601String().substring(0, 10);
    final fileName = encrypted
        ? 'ziwei-backup-$dateTag-encrypted.json'
        : 'ziwei-backup-$dateTag.json';
    try {
      final payload = encrypted
          ? await BackupCrypto.encryptBackupAsync(covered.backup(), password!)
          : covered.backup();
      final ok = await DeviceServices.saveText(fileName, payload);
      if (ok) {
        final recorded = await _persistLibrary(
            PersonalData.markBackup(_library, covered, 'exported'));
        if (!recorded) {
          _message('備份檔已交付，但備份狀態未寫入，請重新開啟後核對檔案。');
          return;
        }
        _message(encrypted
            ? '已儲存密碼加密備份（AES-256），包含 ${_history.length} 筆命盤與學習紀錄'
                '（不含 AI 服務金鑰與 WebDAV 密碼）'
            : '備份已儲存，包含 ${_history.length} 筆命盤與學習紀錄'
                '（不含 AI 服務金鑰與 WebDAV 密碼，換機後需重新填寫）');
      }
    } on MissingPluginException {
      final payload = encrypted
          ? await BackupCrypto.encryptBackupAsync(covered.backup(), password!)
          : covered.backup();
      final dir = await getTemporaryDirectory();
      final f = await File('${dir.path}/$fileName').writeAsString(payload);
      final result = await SharePlus.instance.share(ShareParams(
          files: [XFile(f.path)],
          text: encrypted ? '紫微斗數密碼加密備份' : '紫微斗數使用者資料備份'));
      if (result.status == ShareResultStatus.success) {
        await _persistLibrary(
            PersonalData.markBackup(_library, covered, 'exported'));
      }
    } catch (e) {
      _message('無法匯出備份：$e');
    }
  }

  Future<void> _restoreLibrary(
      {bool paste = false,
      String? initialText,
      String? initialPassword}) async {
    try {
      String? text = initialText;
      if (text == null) {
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
      }
      if (text == null || text.trim().isEmpty || !mounted) return;
      var plain = text;
      if (BackupCrypto.isEncrypted(text)) {
        var decrypted = false;
        if (initialPassword != null && initialPassword.isNotEmpty) {
          try {
            plain = await BackupCrypto.decryptBackupAsync(text, initialPassword);
            decrypted = true;
          } on BackupCryptoException {
            // 自動嘗試保存的密碼失敗時，退回手動輸入密碼對話框
          }
        }
        String? errorText;
        while (!decrypted) {
          final pass =
              await _askBackupPassword(confirm: false, errorText: errorText);
          if (pass == null || !mounted) return;
          try {
            plain = await BackupCrypto.decryptBackupAsync(text, pass);
            decrypted = true;
          } on BackupCryptoException catch (e) {
            if (e.kind == 'wrongPassword' || e.kind == 'invalidPassword') {
              errorText = '${e.message}，請再試一次';
              continue;
            }
            rethrow;
          }
        }
      }
      if (!mounted) return;
      final incoming = LibraryData.parseBackup(plain);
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
                          '學習紀錄 ${incoming.learning.length} 筆、事件 ${incoming.events.length} 筆、定盤評估 ${incoming.assessments.length} 筆、合盤對象 ${incoming.partners.length} 筆、自訂出生地 ${incoming.places.length} 筆。\n'
                          'AI 快照 ${incoming.snapshots.length} 筆、回收與復原紀錄 ${incoming.recovery.length} 筆、回驗待辦 ${incoming.followups.length} 筆。\n現有資料會保留並合併。'),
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
  List<String> get _customCategories =>
      (_library.settings['customCategories'] is List)
          ? (_library.settings['customCategories'] as List)
              .map((e) => '$e')
              .toList()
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
              ? _history
                  .where((r) => r['id'] == _activeRecord['id'])
                  .firstOrNull
              : null);
      if (saved != null) {
        final raw = Map<String, dynamic>.from(saved);
        raw['time'] =
            '${_ChartPageState._two(hour)}:${_ChartPageState._two(minute)}';
        raw['place'] = '';
        raw.remove('placeName');
        raw.remove('hourUnknown');
        final updated = LibraryData.record(raw);
        final next = [
          for (final r in _history)
            if (LibraryData.identity(r) == LibraryData.identity(saved))
              updated
            else
              r,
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
    String k(Map r) =>
        '${r['date']}|${r['time']}|${r['gender']}|${r['place'] ?? ''}|${r['twinOrder'] ?? 1}';
    final id = _activeRecord['id'];
    return _history
            .where((r) => id != null && r['id'] == id && k(r) == k(i))
            .firstOrNull ??
        _history.where((r) => k(r) == k(i)).firstOrNull;
  }

  Future<Map<String, dynamic>?> _editRecord(Map<String, dynamic> input,
      {bool create = false}) async {
    return SaveChartDialog.show(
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
              for (final k in [
                'id',
                'name',
                'category',
                'relationship',
                'notes',
                'tags',
                'hourUnknown'
              ])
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
        ..._history
            .where((x) => LibraryData.identity(x) != LibraryData.identity(r))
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
    final targets = _history
        .where((r) => status[LibraryData.identity(r)]?.differs == true)
        .toList();
    if (targets.isEmpty) return;
    final changed =
        targets.where((r) => status[LibraryData.identity(r)]!.changes).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('閏月規則統一為「$current」'),
        content: Text('共 ${targets.length} 筆命盤的閏月規則與目前設定不同。'
            '${changed.isEmpty ? '這些都不是閏月生，改了命盤不會變。' : '其中 ${changed.length} 筆是閏月生，改了之後命宮、身宮或五行局會變：${changed.map(recordLabel).join('、')}。'}'
            '\n\n其他門派設定不動；之後仍可在每筆的門派設定改回。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('全部改')),
        ],
      ),
    );
    if (ok != true) return;
    final ids = {for (final r in targets) LibraryData.identity(r)};
    if (await _saveHistory([
      for (final r in _history)
        ids.contains(LibraryData.identity(r)) ? withLeapRule(r, current) : r
    ])) {
      if (_activeRecord.isNotEmpty &&
          ids.contains(LibraryData.identity(_activeRecord))) {
        _applyInput(_activeRecord);
      }
      _message('已將 ${targets.length} 筆命盤的閏月規則改為「$current」');
    }
  }

  void _openRecords() {
    var query = '', category = '';
    var typeKey = ''; // 共盤：只看這個盤型
    var sharedOnly = false; // 共盤：只看有同盤型的人
    final selected = <String>{};
    final tagFilter = <String>{};
    Map<String, LeapStatus>? leapCache;
    _sheet<void>((ctx, update) {
      selected.retainAll(_history.map(LibraryData.identity));
      final allTags = _allTags;
      final leap = leapCache ??= {
        for (final r in _history)
          LibraryData.identity(r): leapStatus(r, _school.leap, _recordChart),
      };
      final leapDiffers = leap.values.where((s) => s.differs).length;
      final leapChanges = leap.values.where((s) => s.changes).length;
      tagFilter.retainAll(allTags);
      // 共盤分組：盤型 key → 紀錄；紀錄 → 所屬組
      final shared = sharedTypeGroups(_history, _recordType);
      final groupOf = <String, String>{
        for (final e in shared.entries)
          for (final r in e.value) LibraryData.identity(r): e.key
      };
      if (typeKey.isNotEmpty && !shared.containsKey(typeKey)) typeKey = '';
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
              (tagsOf(r).any(
                      (t) => t.toLowerCase().contains(query.toLowerCase())) ||
                  ['name', 'relationship', 'category', 'notes', 'date', 'time']
                      .any((k) => '${r[k] ?? ''}'
                          .toLowerCase()
                          .contains(query.toLowerCase()))) &&
              (typeKey.isEmpty || groupOf[LibraryData.identity(r)] == typeKey) &&
              (!sharedOnly || groupOf.containsKey(LibraryData.identity(r))))
          .toList();
      if (sharedOnly && typeKey.isEmpty) {
        // 同組排在一起，組的順序依第一位出現的順序
        final order = <String, int>{};
        for (final r in filtered) {
          order.putIfAbsent(groupOf[LibraryData.identity(r)]!, () => order.length);
        }
        final pos = {for (var i = 0; i < filtered.length; i++) LibraryData.identity(filtered[i]): i};
        int rank(Map<String, dynamic> r) =>
            order[groupOf[LibraryData.identity(r)]]! * 100000 + pos[LibraryData.identity(r)]!;
        filtered.sort((a, b) => rank(a).compareTo(rank(b)));
      }
      Future<void> refreshAfter(Future<void> Function() action) async {
        await action();
        if (ctx.mounted) update(() {});
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        BackupStatusCard(
            data: _library,
            onBackup: () => refreshAfter(_backupLibrary),
            onEncryptedBackup: () =>
                refreshAfter(() => _backupLibrary(encrypted: true)),
            onManageAutoBackup: () => refreshAfter(_openAutoBackupDialog),
            onReminder: (enabled) async {
              final next = PersonalData.copy(_library);
              next.settings['backupState'] = {
                ...(next.settings['backupState'] as Map? ?? {}),
                'enabled': enabled
              };
              await _persistLibrary(next);
              if (ctx.mounted) update(() {});
            }),
        Text('命盤檔案（${_history.length}）',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        const Text('點選載入；編輯姓名、關係、分類及備註。備份可在換機後還原。',
            style: TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          TextButton(
              onPressed: () => update(
                  () => selected.addAll(filtered.map(LibraryData.identity))),
              child: const Text('全選目前結果')),
          TextButton(
              onPressed: () => update(selected.clear),
              child: const Text('清除勾選')),
          Text('已選 ${selected.length} 筆'),
          OutlinedButton(
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      final fields = await showDialog<Map<String, String>>(
                          context: ctx,
                          builder: (_) => const FieldsDialog(
                                  title: '批次分類與標籤',
                                  fields: {
                                    'category': '新分類（留空維持原分類）',
                                    'add': '新增標籤（逗號分隔）',
                                    'remove': '移除標籤（逗號分隔）'
                                  }));
                      if (fields == null) return;
                      try {
                        List<String> split(String k) => normalizeTags(
                            (fields[k] ?? '').split(RegExp(r'[,，、\s]+')));
                        final next = PersonalData.batch(_library, selected,
                            category: (fields['category'] ?? '').trim().isEmpty
                                ? null
                                : fields['category'],
                            addTags: split('add'),
                            removeTags: split('remove'));
                        await _persistLibrary(next);
                      } catch (e) {
                        _message('批次更新失敗：$e');
                      }
                      if (ctx.mounted) update(() {});
                    },
              child: const Text('批次分類／標籤')),
          OutlinedButton(
              onPressed:
                  selected.isEmpty ? null : () => _exportSelected(selected),
              child: const Text('匯出勾選命盤')),
        ]),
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
              onPressed: () => refreshAfter(_backupLibrary),
              child: const Text('匯出完整備份')),
          OutlinedButton.icon(
              icon: const Icon(Icons.lock_outline, size: 16),
              onPressed: () =>
                  refreshAfter(() => _backupLibrary(encrypted: true)),
              label: const Text('密碼加密備份')),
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
                      category: category.isEmpty ? null : category,
                      tags: tagFilter.toSet()),
              label: const Text('同類盤統計')),
        ]),
        if (leapDiffers > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              key: const ValueKey('unify-leap'),
              icon: Icon(Icons.rule,
                  size: 16,
                  color: leapChanges > 0 ? dk(const Color(0xFFB3121B)) : null),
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
                labelText: '搜尋姓名、關係、分類、標籤、備註或生日',
                prefixIcon: Icon(Icons.search)),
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
                    onSelected: (on) => update(
                        () => on ? tagFilter.add(t) : tagFilter.remove(t))),
            ]),
          ),
        if (shared.isNotEmpty || typeKey.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 6, runSpacing: 2, children: [
              FilterChip(
                  key: const ValueKey('rec-shared-only'),
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.people_outline, size: 16),
                  tooltip: '命盤庫裡排出同一張盤（年干支、性別、月、時、紫微位置全同）的人',
                  label: Text('只看共盤（${shared.length} 組）', style: const TextStyle(fontSize: 11)),
                  selected: sharedOnly,
                  onSelected: (on) => update(() => sharedOnly = on)),
              if (typeKey.isNotEmpty)
                InputChip(
                    key: const ValueKey('rec-type-filter'),
                    visualDensity: VisualDensity.compact,
                    label: Text('盤型：${_recordType(shared[typeKey]!.first)!.label}',
                        style: const TextStyle(fontSize: 11)),
                    onDeleted: () => update(() => typeKey = '')),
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
                final cat =
                    (r['category'] as String?)?.trim().isNotEmpty == true
                        ? (r['category'] as String).trim()
                        : '未分類';
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    selected: selected.contains(LibraryData.identity(r)),
                    leading: CircleAvatar(
                      backgroundColor: dk(Colors.amber.shade100),
                      child: Text(
                        (r['name'] as String?)?.trim().isNotEmpty == true
                            ? (r['name'] as String).trim().substring(0, 1)
                            : (r['gender'] == '女' ? '女' : '男'),
                        style: TextStyle(
                            color: dk(Colors.amber.shade900),
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                            child: Text(recordLabel(r),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold))),
                        if (groupOf[LibraryData.identity(r)] case final g?)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: InkWell(
                              key: ValueKey('rec-shared-${LibraryData.identity(r)}'),
                              borderRadius: BorderRadius.circular(4),
                              onTap: () => update(() => typeKey = typeKey == g ? '' : g),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: dk(Colors.purple.shade50),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: dk(Colors.purple.shade300)),
                                ),
                                child: Text('共盤 ${shared[g]!.length}',
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: dk(Colors.purple.shade800),
                                        fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(maxWidth: 80),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: dk(Colors.blue.shade50),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: dk(Colors.blue.shade300)),
                          ),
                          child: Text(
                            cat,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 10,
                                color: dk(Colors.blue.shade800),
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(
                        '${r['date']} ${r['hourUnknown'] == true ? '時辰不詳' : r['time']} ${r['gender']}命${(r['twinOrder'] ?? 1) > 1 ? '（第 ${r['twinOrder']} 胎）' : ''}'
                        '${[
                          r['relationship'],
                          r['placeName'] ?? r['place']
                        ].where((s) => s != null && s != '').map((s) => ' · $s').join()}'
                        '${tagsOf(r).isEmpty ? '' : '\n標籤：${tagsOf(r).join('、')}'}'
                        '${(r['notes'] ?? '') == '' ? '' : '\n備註：${r['notes']}'}'
                        '\n${leap[LibraryData.identity(r)]?.label ?? ''}'
                        '${leap[LibraryData.identity(r)]?.differs == true ? '　≠ 目前「${_school.leap}」' : ''}',
                        style: TextStyle(
                            color:
                                leap[LibraryData.identity(r)]?.changes == true
                                    ? dk(const Color(0xFFB3121B))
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
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Checkbox(
                          value: selected.contains(LibraryData.identity(r)),
                          onChanged: (v) => update(() {
                                if (v == true) {
                                  selected.add(LibraryData.identity(r));
                                } else {
                                  selected.remove(LibraryData.identity(r));
                                }
                              })),
                      PopupMenuButton<String>(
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
                                          content:
                                              Text('刪除「${recordLabel(r)}」？'),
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
                                PopupMenuItem(
                                    value: 'edit', child: Text('編輯資料')),
                                PopupMenuItem(
                                    value: 'copy', child: Text('另存命盤')),
                                PopupMenuItem(
                                    value: 'delete', child: Text('刪除'))
                              ]),
                    ]),
                  ),
                );
              },
            )),
      ]);
    });
  }

  /// 開 App 時自動檢查 WebDAV 雲端（設定開啟才做，每次啟動一次）：雲端有還沒合併的變動就提示，連不上時不打擾
  Future<void> _maybeAutoCheckWebDav() async {
    if (_webdavAutoChecked || !webDavAutoCheckOn(_library.settings)) return;
    _webdavAutoChecked = true;
    WebDavAutoCheckResult? r;
    try {
      r = await webDavAutoCheck(_library);
    } catch (_) {
      return;
    }
    if (r == null || !mounted) return;
    if (r.note != null) {
      _message(r.note!);
      return;
    }
    if (r.changes == 0) return;
    final when = r.modified == null ? '' : '（雲端時間 ${r.modified}）';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      key: const ValueKey('webdav-auto-check'),
      duration: const Duration(seconds: 12),
      content: Text(r.firstSync
          ? '雲端備份與本機有 ${r.changes} 項不同，這台裝置還沒同步過$when'
          : '雲端備份有 ${r.changes} 項本機還沒合併的變動$when'),
      action: SnackBarAction(label: '開啟同步', onPressed: () => _openWebDavSyncDialog(context)),
    ));
  }

  Future<void> _openWebDavSyncDialog(BuildContext parentCtx) async {
    await showDialog<void>(
        context: parentCtx,
        builder: (_) => WebDavSyncDialog(
              library: () => _library,
              save: (next, expectedRevision) async {
                final ok = await _persistLibrary(next, expectedRevision);
                if (ok && mounted) {
                  _school = zw.School.fromJson(next.settings);
                  _rebuild();
                }
                return ok;
              },
            ));
  }

  /// 啟動後靜默檢查是否需要建立每週本機自動加密快照（不阻斷操作、密碼存於 OS 憑證區）
  Future<void> _maybeAutoBackup() async {
    if (_autoBackupChecked || !AutoBackupManager.shouldRun(_library)) return;
    _autoBackupChecked = true;
    final cfg = _library.settings[LibraryData.autoBackupSetting] as Map? ?? {};
    final pass = cfg['pass'] as String? ?? '';
    try {
      final dir = await _docDir();
      final mgr = AutoBackupManager(dir);
      final snapshot = PersonalData.copy(_library);
      final entry = await mgr.createSnapshot(snapshot, pass);
      final list = await mgr.listSnapshots();
      final hash = AutoBackupManager.contentHash(snapshot);
      await _libraryController.update((cur) {
        final prev = Map<String, dynamic>.from(
            cur.settings[LibraryData.autoBackupSetting] as Map? ?? {});
        prev
          ..['lastAt'] = entry.createdAt.toIso8601String()
          ..['lastHash'] = hash
          ..['lastCount'] = list.length
          ..remove('lastError');
        cur.settings[LibraryData.autoBackupSetting] = prev;
        return cur;
      });
    } catch (e) {
      if (!mounted) return;
      try {
        await _libraryController.update((cur) {
          final prev = Map<String, dynamic>.from(
              cur.settings[LibraryData.autoBackupSetting] as Map? ?? {});
          prev['lastError'] = '$e';
          cur.settings[LibraryData.autoBackupSetting] = prev;
          return cur;
        });
      } catch (_) {}
    }
  }

  Future<String?> _askAutoBackupPassword() async {
    final webdavPass =
        ((_library.settings[LibraryData.webdavSetting] as Map?)?['encryptPass']
                as String?) ??
            '';
    final canReuseWebDav = webdavPass.length >= BackupCrypto.minPasswordLength;
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    var obscure = true;
    String? inlineError;
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => AlertDialog(
            title: const Text('設定自動快照密碼'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '自動快照會以 AES-256-GCM 加密保存於本機，密碼只存於系統安全憑證區，不進明文資料檔與備份。\n請設定至少 ${BackupCrypto.minPasswordLength} 個字元的密碼並妥善記住。',
                    style: TextStyle(fontSize: 12),
                  ),
                  if (canReuseWebDav) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const ValueKey('auto-backup-reuse-webdav'),
                      icon: const Icon(Icons.key, size: 16),
                      label: const Text('沿用 WebDAV 加密密碼'),
                      onPressed: () => Navigator.pop(ctx, webdavPass),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('auto-backup-pass-1'),
                    controller: passCtrl,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      labelText: '快照密碼（至少 ${BackupCrypto.minPasswordLength} 字元）',
                      suffixIcon: IconButton(
                        tooltip: obscure ? '顯示密碼' : '隱藏密碼',
                        icon: Icon(
                            obscure ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => update(() => obscure = !obscure),
                      ),
                    ),
                  ),
                  TextField(
                    key: const ValueKey('auto-backup-pass-2'),
                    controller: confirmCtrl,
                    obscureText: obscure,
                    decoration: const InputDecoration(labelText: '再次輸入密碼'),
                  ),
                  if (inlineError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(inlineError!,
                          style: TextStyle(
                              color: dk(const Color(0xFFB3121B)), fontSize: 12)),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
              FilledButton(
                key: const ValueKey('auto-backup-pass-ok'),
                onPressed: () {
                  final p = passCtrl.text;
                  if (p.length < BackupCrypto.minPasswordLength) {
                    update(() => inlineError =
                        '請輸入至少 ${BackupCrypto.minPasswordLength} 個字元的密碼');
                    return;
                  }
                  if (p != confirmCtrl.text) {
                    update(() => inlineError = '兩次輸入的密碼不一致');
                    return;
                  }
                  Navigator.pop(ctx, p);
                },
                child: const Text('儲存密碼'),
              ),
            ],
          ),
        ),
      );
    } finally {
      passCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _openAutoBackupDialog() async {
    final dir = await _docDir();
    final mgr = AutoBackupManager(dir);
    var list = await mgr.listSnapshots();
    var busy = false;
    String? statusMsg;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final cfg = Map<String, dynamic>.from(
              _library.settings[LibraryData.autoBackupSetting] as Map? ?? {});
          final enabled = cfg['enabled'] == true;
          final pass = cfg['pass'] as String? ?? '';
          final hasPass = pass.length >= BackupCrypto.minPasswordLength;

          Future<void> saveCfg(Map<String, dynamic> patch) async {
            final next = PersonalData.copy(_library);
            final cur = Map<String, dynamic>.from(
                next.settings[LibraryData.autoBackupSetting] as Map? ?? {});
            cur.addAll(patch);
            next.settings[LibraryData.autoBackupSetting] = cur;
            await _persistLibrary(next);
          }

          Future<void> createNow() async {
            var usePass = pass;
            if (usePass.length < BackupCrypto.minPasswordLength) {
              final picked = await _askAutoBackupPassword();
              if (picked == null || !ctx.mounted) return;
              usePass = picked;
              await saveCfg({'pass': picked});
            }
            update(() {
              busy = true;
              statusMsg = '正在以 AES-256-GCM 建立加密快照…';
            });
            try {
              final snap = PersonalData.copy(_library);
              snap.settings = {...snap.settings, ..._school.toJson()};
              final entry = await mgr.createSnapshot(snap, usePass);
              list = await mgr.listSnapshots();
              await saveCfg({
                'lastAt': entry.createdAt.toIso8601String(),
                'lastHash': AutoBackupManager.contentHash(snap),
                'lastCount': list.length,
                'lastError': null,
              });
              if (ctx.mounted) {
                update(() {
                  busy = false;
                  statusMsg = '已建立自動快照：${entry.fileName}';
                });
              }
            } catch (e) {
              if (ctx.mounted) {
                update(() {
                  busy = false;
                  statusMsg = '建立失敗：$e';
                });
              }
            }
          }

          return AlertDialog(
            title: const Text('每週自動加密快照'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '每 $autoBackupIntervalDays 天且資料有變動時於本機自動加密保留最新 $autoBackupMaxKeep 份（AES-256-GCM），可匯出至他處或在誤刪時還原。',
                      style: TextStyle(fontSize: 12),
                    ),
                    SwitchListTile(
                      key: const ValueKey('auto-backup-switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('開啟每週自動加密快照'),
                      value: enabled,
                      onChanged: busy
                          ? null
                          : (v) async {
                              if (v && !hasPass) {
                                final picked = await _askAutoBackupPassword();
                                if (picked == null || !ctx.mounted) return;
                                await saveCfg({
                                  'enabled': true,
                                  'pass': picked,
                                  'lastCount': list.length,
                                });
                              } else {
                                await saveCfg({
                                  'enabled': v,
                                  'lastCount': list.length,
                                });
                              }
                              if (ctx.mounted) update(() {});
                            },
                    ),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      OutlinedButton.icon(
                        key: const ValueKey('auto-backup-set-pass'),
                        onPressed: busy
                            ? null
                            : () async {
                                final picked = await _askAutoBackupPassword();
                                if (picked == null || !ctx.mounted) return;
                                await saveCfg({'pass': picked});
                                if (ctx.mounted) {
                                  update(() => statusMsg = '已更新自動快照密碼');
                                }
                              },
                        icon: const Icon(Icons.lock_reset, size: 16),
                        label: Text(hasPass ? '變更快照密碼' : '設定快照密碼'),
                      ),
                      FilledButton.tonalIcon(
                        key: const ValueKey('auto-backup-now'),
                        onPressed: busy ? null : createNow,
                        icon: const Icon(Icons.save_alt, size: 16),
                        label: const Text('立即建立快照'),
                      ),
                    ]),
                    if (statusMsg != null) ...[
                      const SizedBox(height: 6),
                      Text(statusMsg!,
                          style: TextStyle(
                              fontSize: 12,
                              color: dk(const Color(0xFF1F6A3A)))),
                    ],
                    const SizedBox(height: 10),
                    Text('本機快照（${list.length}/$autoBackupMaxKeep）',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text('尚無自動快照', style: TextStyle(fontSize: 12)),
                      ),
                    for (final item in list)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.createdAt
                            .toLocal()
                            .toString()
                            .split('.')
                            .first),
                        subtitle: Text(
                            '${(item.bytes / 1024).toStringAsFixed(1)} KB・${item.fileName}',
                            style: const TextStyle(fontSize: 11)),
                        trailing: Wrap(spacing: 2, children: [
                          TextButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    final raw =
                                        await mgr.readSnapshot(item.fileName);
                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    await _restoreLibrary(
                                      initialText: raw,
                                      initialPassword: pass,
                                    );
                                  },
                            child: const Text('還原'),
                          ),
                          IconButton(
                            tooltip: '匯出',
                            icon: const Icon(Icons.share, size: 18),
                            onPressed: busy
                                ? null
                                : () async {
                                    final raw =
                                        await mgr.readSnapshot(item.fileName);
                                    try {
                                      final ok = await DeviceServices.saveText(
                                          item.fileName, raw);
                                      if (ok && ctx.mounted) {
                                        update(() =>
                                            statusMsg = '已匯出 ${item.fileName}');
                                      }
                                    } on MissingPluginException {
                                      final tmp = await getTemporaryDirectory();
                                      final f = await File(
                                              '${tmp.path}/${item.fileName}')
                                          .writeAsString(raw);
                                      await SharePlus.instance.share(
                                          ShareParams(files: [XFile(f.path)]));
                                    }
                                  },
                          ),
                          IconButton(
                            tooltip: '刪除',
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: busy
                                ? null
                                : () async {
                                    await mgr.deleteSnapshot(item.fileName);
                                    list = await mgr.listSnapshots();
                                    await saveCfg({'lastCount': list.length});
                                    if (ctx.mounted) update(() {});
                                  },
                          ),
                        ]),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('關閉')),
            ],
          );
        },
      ),
    );
  }
}
