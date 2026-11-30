part of 'main.dart';

// 分享命盤：風格選擇與長圖輸出（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _ShareUi on _ChartPageState {
  /// 高解析長圖浮水印：姓名（有存檔且有名字時）與公曆生辰
  String _shareWatermark() {
    final c = _chart!;
    final name = (_activeRecord['name'] as String? ?? '').trim();
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${name.isEmpty ? '' : '$name　'}${c.birthY}-${p2(c.birthM)}-${p2(c.birthD)} ${c.birthTime} ${c.gender}';
  }

  Future<void> _share() async {
    var selectedTemplate = 'classic';
    final notes = _palaceNotes;
    var withNotes = notes.isNotEmpty;
    var withAnnotations = _annot.visible;
    var withWatermark = false;
    bool boardTpl(String t) => t == 'classic' || t == 'hires';
    final templateBoundaryKey = GlobalKey();
    var capturing = false;

    final result = await showDialog<Object?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('分享命盤風格'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final t in [
                        ('classic', '經典全盤'),
                        ('ink', '古典水墨'),
                        ('modern_card', '現代高雅'),
                        ('starry', '科技星空'),
                        ('royal', '紫微帝闕'),
                        ('bamboo', '青竹幽蘭'),
                        ('obsidian', '硃砂曜石'),
                        ('four_palaces', '四宮長圖'),
                        ('hires', '高解析長圖'),
                      ])
                        ChoiceChip(
                          label: Text(t.$2, style: const TextStyle(fontSize: 12)),
                          selected: selectedTemplate == t.$1,
                          onSelected: capturing
                              ? null
                              : (_) => setDialogState(() => selectedTemplate = t.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    title: const Text('隱私遮罩模式'),
                    subtitle: const Text('隱藏姓名生日，安全分享至社群'),
                    value: _privacyMode,
                    onChanged: capturing
                        ? null
                        : (val) {
                            setDialogState(() => _privacyMode = val);
                            _refresh(() => _privacyMode = val);
                          },
                  ),
                  if (selectedTemplate == 'hires')
                    SwitchListTile(
                      key: const ValueKey('share-watermark'),
                      title: const Text('加上姓名與生辰浮水印'),
                      subtitle: Text(_privacyMode ? '隱私遮罩時不加' : '斜放淡字鋪滿全圖，看得出是誰的盤'),
                      value: withWatermark && !_privacyMode,
                      onChanged: capturing || _privacyMode
                          ? null
                          : (val) => setDialogState(() => withWatermark = val),
                    ),
                  if (_annot.strokes.isNotEmpty && boardTpl(selectedTemplate))
                    SwitchListTile(
                      key: const ValueKey('share-with-annotations'),
                      title: const Text('附上畫筆標註'),
                      subtitle: Text('在${selectedTemplate == 'hires' ? '高解析長圖' : '經典全盤分享圖'}顯示目前的 ${visibleStrokes(_annot.strokes, _annot.layers).length} 筆標註（隱藏的圖層不帶）'),
                      value: withAnnotations,
                      onChanged: capturing
                          ? null
                          : (val) => setDialogState(() => withAnnotations = val),
                    ),
                  // 隱私遮罩只處理姓名與生日，手寫筆跡原樣帶出去
                  if (_privacyMode && withAnnotations && _annot.strokes.isNotEmpty && boardTpl(selectedTemplate))
                    Padding(
                      key: const ValueKey('share-anno-privacy-hint'),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Text(
                        '⚠ 隱私遮罩不會遮住手寫筆跡。筆跡裡如果寫了姓名、生日或其他私人資訊，請關掉「附上畫筆標註」。',
                        style: TextStyle(fontSize: 12, height: 1.4, color: dk(const Color(0xFFB35900))),
                      ),
                    ),
                  if (selectedTemplate == 'hires')
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Text('上半是高解析全盤（照目前的顯示設定），下半接整盤文字（含目前的運限）。',
                          style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
                    ),
                  if (notes.isNotEmpty && !boardTpl(selectedTemplate))
                    SwitchListTile(
                      title: const Text('附上宮位筆記'),
                      subtitle: Text('海報放命宮筆記，四宮長圖逐宮附上（共 ${notes.length} 則）'),
                      value: withNotes,
                      onChanged: capturing
                          ? null
                          : (val) => setDialogState(() => withNotes = val),
                    ),
                  if (!boardTpl(selectedTemplate) && _chart != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 280),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: dk(Colors.black12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        child: RepaintBoundary(
                          key: templateBoundaryKey,
                          child: ShareCardTemplate(
                            chart: _chart!,
                            templateType: selectedTemplate,
                            privacyMode: _privacyMode,
                            palaceNotes: withNotes ? notes : const {},
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: capturing ? null : () => Navigator.pop(ctx, null),
              child: const Text('取消'),
            ),
            ElevatedButton.icon(
              icon: capturing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.share),
              onPressed: capturing
                  ? null
                  : () async {
                      if (boardTpl(selectedTemplate)) {
                        Navigator.pop(ctx, selectedTemplate);
                        return;
                      }
                      setDialogState(() => capturing = true);
                      try {
                        await WidgetsBinding.instance.endOfFrame;
                        final boundary = templateBoundaryKey.currentContext
                            ?.findRenderObject() as RenderRepaintBoundary?;
                        if (boundary == null) {
                          throw StateError('無法取得海報畫布');
                        }
                        final image = await boundary.toImage(pixelRatio: 3);
                        try {
                          final data = await image.toByteData(
                              format: ui.ImageByteFormat.png);
                          if (data == null) {
                            throw StateError('海報轉檔失敗');
                          }
                          if (ctx.mounted) {
                            Navigator.pop(ctx, data.buffer.asUint8List());
                          }
                        } finally {
                          image.dispose();
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => capturing = false);
                          ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
                              SnackBar(content: Text('海報擷取失敗：$e')));
                        }
                      }
                    },
              label: Text(capturing ? '產生中...' : '確定分享'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;

    final Uint8List bytes;
    if (result == 'classic' || result == 'hires') {
      // 選取框與雷射筆只在畫面上，截圖前清掉
      if (_annot.selected != null || _annot.laser.isNotEmpty) {
        _annot.clearTransient();
        await WidgetsBinding.instance.endOfFrame;
      }
      final prevVisible = _annot.visible;
      if (withAnnotations != prevVisible) {
        _annot.set(visible: withAnnotations);
        await WidgetsBinding.instance.endOfFrame;
      }
      try {
        final boundary =
            _shareKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary == null) return;
        // 高解析長圖：盤面寬約 1800 像素，再接整盤文字
        final ratio = result == 'hires' ? math.max(3.0, 1800 / math.max(1.0, boundary.size.width)) : 3.0;
        final image = await boundary.toImage(pixelRatio: ratio);
        try {
          if (result == 'hires') {
            final pal = _palette;
            bytes = await composeLongImage(
              image,
              ctext.longImageLines(_currentChartText(footer: false), privacy: _privacyMode),
              colors: LongImageColors(
                  background: pal.board, text: pal.text, heading: pal.palaceName, line: pal.border, muted: pal.muted),
              watermark: withWatermark && !_privacyMode ? _shareWatermark() : null,
            );
          } else {
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            if (data == null) return;
            bytes = data.buffer.asUint8List();
          }
        } finally {
          image.dispose();
        }
      } finally {
        if (_annot.visible != prevVisible) {
          _annot.set(visible: prevVisible);
        }
      }
    } else if (result is Uint8List) {
      bytes = result;
    } else {
      return;
    }

    final fileName =
        'ziwei-$selectedTemplate-${_privacyMode ? 'anonymous' : _birthDate.toIso8601String().substring(0, 10)}.png';
    if (!kIsWeb && Platform.isWindows) {
      try {
        final saved = await DeviceServices.saveBytes(fileName, bytes, mime: 'image/png');
        if (saved != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('命盤圖已儲存：$saved'),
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
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)],
        text: '紫微斗數命盤${_privacyMode ? '（隱私遮罩）' : ''}'));
  }
}
