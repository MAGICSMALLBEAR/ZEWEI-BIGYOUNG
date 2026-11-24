import 'package:material_ui/material_ui.dart';

import 'display_prefs.dart';
import 'board_style.dart';
import 'companion.dart';

/// 顯示設定面板：字級、字型（之後的飛星箭頭、中宮顯示也放這裡）
class DisplaySettingsView extends StatefulWidget {
  const DisplaySettingsView({
    super.key,
    required this.fontDir,
    required this.onSave,
    this.extraSections = const [],
    this.showTitle = true,
  });

  /// 是否顯示「顯示設定」標題（分頁時由外層顯示）
  final bool showTitle;

  /// 下載字型存放的資料夾
  final String fontDir;

  /// 存檔：要寫進設定的欄位
  final Future<void> Function(Map<String, dynamic> patch) onSave;

  /// 其他區塊（飛星箭頭、中宮顯示）
  final List<Widget> extraSections;

  @override
  State<DisplaySettingsView> createState() => _DisplaySettingsViewState();
}

class _DisplaySettingsViewState extends State<DisplaySettingsView> {
  late final FontStore _store = FontStore(widget.fontDir);
  String? _downloading;
  double _progress = 0;

  static const _muted = TextStyle(fontSize: 11, color: Color(0xFF8A8378));

  Future<void> _apply(DisplayPrefs p) async {
    displayNotifier.value = p;
    await widget.onSave(p.toSettings());
  }

  Future<void> _pickFont(FontOption f) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!_store.isReady(f)) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('下載「${f.label}」？'),
            content: Text('約 ${f.sizeMB.toStringAsFixed(1)} MB，從 Google Fonts 下載後存在手機上，之後不用網路也能使用。'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('下載')),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        setState(() {
          _downloading = f.key;
          _progress = 0;
        });
        await _store.download(f, onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        });
      }
      await _store.ensureLoaded(f);
      await _apply(displayNotifier.value.copyWith(fontKey: f.key));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('字型下載失敗：$e')));
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  Future<void> _removeFont(FontOption f) async {
    if (displayNotifier.value.fontKey == f.key) {
      await _apply(displayNotifier.value.copyWith(fontKey: 'system'));
    }
    await _store.remove(f);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DisplayPrefs>(
      valueListenable: displayNotifier,
      builder: (context, prefs, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.showTitle) ...[
          const Text('顯示設定', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
        ],
        const Text('字級', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (label, v) in textScaleOptions)
              ChoiceChip(
                label: Text(label, style: const TextStyle(fontSize: 12)),
                selected: (prefs.scale - v).abs() < 0.01,
                onSelected: (selected) {
                  if (selected) _apply(prefs.copyWith(scale: v));
                },
              ),
          ],
        ),
        const Text('全 App 的文字一起放大縮小，會再乘上手機系統的字級設定。', style: _muted),
        const SizedBox(height: 16),
        Row(children: [
          const Expanded(child: Text('字型', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
          Text('已下載 ${_store.downloadedMB().toStringAsFixed(1)} MB', style: _muted),
        ]),
        for (final f in fontOptions) _fontTile(f, prefs),
        const Text('字型皆為 SIL Open Font License 開源授權。', style: _muted),
        const Divider(height: 24),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('顯示盤面導覽伴侶懸浮小助手',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: const Text('提供點擊宮位錦囊與語音解盤；關閉後仍可從選單重新開啟',
              style: _muted),
          value: CompanionController.instance.enabled,
          onChanged: (val) {
            setState(() {
              CompanionController.instance.toggleEnabled();
            });
          },
        ),
        ...widget.extraSections,
      ]),
    );
  }

  Widget _fontTile(FontOption f, DisplayPrefs prefs) {
    final selected = prefs.fontKey == f.key;
    final ready = _store.isReady(f);
    final busy = _downloading == f.key;
    return ListTile(
      key: ValueKey('font-${f.key}'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
          color: selected ? Theme.of(context).colorScheme.primary : null),
      // 已可用的字型直接用該字型顯示名稱，當作預覽
      title: Text('${f.label}　紫微斗數 命宮 化祿',
          style: TextStyle(fontFamily: ready ? f.family : null, fontSize: 15)),
      subtitle: busy
          ? LinearProgressIndicator(value: _progress > 0 ? _progress : null)
          : Text(
              f.isSystem
                  ? f.note
                  : '${f.note}・${f.bundled ? '內建' : ready ? '已下載' : '需下載 ${f.sizeMB.toStringAsFixed(1)} MB'}',
              style: _muted),
      trailing: !f.bundled && ready && !busy
          ? IconButton(
              tooltip: '刪除已下載的字型',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => _removeFont(f))
          : (!ready && !busy ? const Icon(Icons.download, size: 20) : null),
      onTap: _downloading != null ? null : () => _pickFont(f),
    );
  }
}

/// 宮位邊框風格與星曜配色盤設定區塊
class BorderAndStarSection extends StatefulWidget {
  const BorderAndStarSection({
    super.key,
    required this.settings,
    required this.onSave,
  });

  final Map<String, dynamic> Function() settings;
  final Future<void> Function(Map<String, dynamic> patch) onSave;

  @override
  State<BorderAndStarSection> createState() => _BorderAndStarSectionState();
}

class _BorderAndStarSectionState extends State<BorderAndStarSection> {
  @override
  Widget build(BuildContext context) {
    final s = widget.settings();
    final curBorder = borderStyleOf(s);
    final curStar = s['starPreset'] as String? ?? 'classic';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const Text(
          '宮位邊框風格',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text(
          '切換現代圓角卡片、古典雙線、簡約或經典實線邊框。',
          style: TextStyle(fontSize: 11, color: Color(0xFF8A8378)),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in boardBorderStyles.entries)
              ChoiceChip(
                label: Text(entry.value, style: const TextStyle(fontSize: 12)),
                selected: curBorder == entry.key,
                onSelected: (selected) async {
                  if (selected) {
                    await widget.onSave({'boardBorderStyle': entry.key});
                    if (mounted) setState(() {});
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          '星曜配色盤',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text(
          '為 14 主星、六吉星、六煞星與雜曜神煞挑選配色主題。',
          style: TextStyle(fontSize: 11, color: Color(0xFF8A8378)),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in const [
              ('classic', '經典雅致'),
              ('imperial', '皇家紫金'),
              ('vibrant', '活力鮮明'),
              ('darkGold', '黑金曜石'),
            ])
              ChoiceChip(
                label: Text(p.$2, style: const TextStyle(fontSize: 12)),
                selected: curStar == p.$1,
                onSelected: (selected) async {
                  if (selected) {
                    await widget.onSave({'starPreset': p.$1});
                    if (mounted) setState(() {});
                  }
                },
              ),
          ],
        ),
      ],
    );
  }
}
