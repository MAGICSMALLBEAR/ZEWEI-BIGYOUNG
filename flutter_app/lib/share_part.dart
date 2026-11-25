part of 'main.dart';

// 分享命盤：風格選擇與長圖輸出（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _ShareUi on _ChartPageState {
  Future<void> _share() async {
    var selectedTemplate = 'classic';
    final notes = _palaceNotes;
    var withNotes = notes.isNotEmpty;
    var withAnnotations = _annot.visible;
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
                  if (_annot.strokes.isNotEmpty && selectedTemplate == 'classic')
                    SwitchListTile(
                      key: const ValueKey('share-with-annotations'),
                      title: const Text('附上畫筆標註'),
                      subtitle: Text('在經典全盤分享圖顯示目前的 ${_annot.strokes.length} 筆標註'),
                      value: withAnnotations,
                      onChanged: capturing
                          ? null
                          : (val) => setDialogState(() => withAnnotations = val),
                    ),
                  if (notes.isNotEmpty && selectedTemplate != 'classic')
                    SwitchListTile(
                      title: const Text('附上宮位筆記'),
                      subtitle: Text('海報放命宮筆記，四宮長圖逐宮附上（共 ${notes.length} 則）'),
                      value: withNotes,
                      onChanged: capturing
                          ? null
                          : (val) => setDialogState(() => withNotes = val),
                    ),
                  if (selectedTemplate != 'classic' && _chart != null) ...[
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
                      if (selectedTemplate == 'classic') {
                        Navigator.pop(ctx, 'classic');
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
    if (result == 'classic') {
      final prevVisible = _annot.visible;
      if (withAnnotations != prevVisible) {
        _annot.set(visible: withAnnotations);
        await WidgetsBinding.instance.endOfFrame;
      }
      try {
        final boundary =
            _shareKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary == null) return;
        final image = await boundary.toImage(pixelRatio: 3);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) return;
          bytes = data.buffer.asUint8List();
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

    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/ziwei-$selectedTemplate-${_privacyMode ? 'anonymous' : _birthDate.toIso8601String().substring(0, 10)}.png');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)],
        text: '紫微斗數命盤${_privacyMode ? '（隱私遮罩）' : ''}'));
  }
}
