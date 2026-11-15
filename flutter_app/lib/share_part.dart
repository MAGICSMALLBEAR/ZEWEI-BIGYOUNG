part of 'main.dart';

// 分享命盤：風格選擇與長圖輸出（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _ShareUi on _ChartPageState {
  Future<void> _share() async {
    var selectedTemplate = 'classic';
    final notes = _palaceNotes;
    var withNotes = notes.isNotEmpty;
    final templateBoundaryKey = GlobalKey();

    final shouldShare = await showDialog<bool>(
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
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'classic', label: Text('經典全盤')),
                      ButtonSegment(value: 'modern_card', label: Text('現代卡片')),
                      ButtonSegment(value: 'four_palaces', label: Text('四宮長圖')),
                    ],
                    selected: {selectedTemplate},
                    onSelectionChanged: (set) => setDialogState(() => selectedTemplate = set.first),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    title: const Text('隱私遮罩模式'),
                    subtitle: const Text('隱藏姓名生日，安全分享至社群'),
                    value: _privacyMode,
                    onChanged: (val) {
                      setDialogState(() => _privacyMode = val);
                      _refresh(() => _privacyMode = val);
                    },
                  ),
                  if (notes.isNotEmpty && selectedTemplate != 'classic')
                    SwitchListTile(
                      title: const Text('附上宮位筆記'),
                      subtitle: Text('現代卡片放命宮筆記，四宮長圖逐宮附上（共 ${notes.length} 則）'),
                      value: withNotes,
                      onChanged: (val) => setDialogState(() => withNotes = val),
                    ),
                  if (selectedTemplate != 'classic' && _chart != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 280),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black12,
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
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.share),
              onPressed: () => Navigator.pop(ctx, true),
              label: const Text('確定分享'),
            ),
          ],
        ),
      ),
    );
    if (shouldShare != true) return;

    final boundary = (selectedTemplate != 'classic' && templateBoundaryKey.currentContext != null)
        ? templateBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?
        : _shareKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;

    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/ziwei-$selectedTemplate-${_privacyMode ? 'anonymous' : _birthDate.toIso8601String().substring(0, 10)}.png');
    await file.writeAsBytes(data.buffer.asUint8List());
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)],
        text: '紫微斗數命盤${_privacyMode ? '（隱私遮罩）' : ''}'));
  }
}
