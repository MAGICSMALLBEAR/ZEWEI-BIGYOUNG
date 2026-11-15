import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'center_panel.dart';

/// 顯示設定裡的「中宮顯示」區塊：勾選項目、拖曳排序、共用自訂文字與代碼
class CenterSettingsSection extends StatefulWidget {
  const CenterSettingsSection({super.key, required this.settings, required this.onSave});

  final Map<String, dynamic> Function() settings;
  final Future<void> Function(Map<String, dynamic> patch) onSave;

  @override
  State<CenterSettingsSection> createState() => _CenterSettingsSectionState();
}

class _CenterSettingsSectionState extends State<CenterSettingsSection> {
  late List<CenterItem> _items = centerLayoutOf(widget.settings());
  late final _text = TextEditingController(text: widget.settings()['centerText'] as String? ?? '');
  Timer? _debounce;

  static const _muted = TextStyle(fontSize: 11, color: Color(0xFF8A8378));

  @override
  void dispose() {
    _debounce?.cancel();
    if (_debounce != null) widget.onSave({'centerText': _text.text});
    _text.dispose();
    super.dispose();
  }

  Future<void> _saveLayout(List<CenterItem> items) async {
    setState(() => _items = items);
    await widget.onSave({'centerLayout': [for (final i in items) i.toJson()]});
  }

  void _textChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _debounce = null;
      widget.onSave({'centerText': _text.text});
    });
  }

  void _insert(String code) {
    final sel = _text.selection;
    final t = _text.text;
    final at = sel.isValid ? sel.start : t.length;
    final end = sel.isValid ? sel.end : t.length;
    final put = '{$code}';
    _text.value = TextEditingValue(
      text: t.replaceRange(at, end, put),
      selection: TextSelection.collapsed(offset: at + put.length),
    );
    _textChanged(_text.text);
  }

  bool get _isDefault {
    final d = centerLayoutOf(const {});
    return List.generate(d.length, (i) => d[i].id == _items[i].id && d[i].on == _items[i].on).every((x) => x);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 16),
        Row(children: [
          const Expanded(child: Text('中宮顯示', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
          TextButton(
              onPressed: _isDefault ? null : () => _saveLayout(centerLayoutOf(const {})),
              child: const Text('恢復預設')),
        ]),
        const Text('勾選要顯示的項目，按住右側把手拖曳調整順序。項目多時中宮會自動縮小字。', style: _muted),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          // onReorderItem 的 to 已扣掉被移走的那一格
          onReorderItem: (from, to) {
            final items = [..._items];
            final it = items.removeAt(from);
            items.insert(to, it);
            _saveLayout(items);
          },
          children: [
            for (var i = 0; i < _items.length; i++)
              ListTile(
                key: ValueKey('center-${_items[i].id}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Checkbox(
                  value: _items[i].on,
                  onChanged: (v) {
                    final items = [..._items];
                    items[i] = CenterItem(items[i].id, v ?? false);
                    _saveLayout(items);
                  },
                ),
                title: Text(_items[i].label, style: const TextStyle(fontSize: 13)),
                trailing: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('自訂文字（全部命盤共用）', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        TextField(
          key: const ValueKey('center-text'),
          controller: _text,
          minLines: 1,
          maxLines: 4,
          maxLength: 200,
          onChanged: _textChanged,
          decoration: const InputDecoration(
            isDense: true,
            border: OutlineInputBorder(),
            hintText: '例如：大耕紫微工作室　{今天}',
          ),
        ),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (final e in centerPlaceholders.entries)
            Tooltip(
              message: e.value,
              child: ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text('{${e.key}}', style: const TextStyle(fontSize: 11)),
                onPressed: () => _insert(e.key),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        const Text('每張盤各自的文字：點中宮 →「命盤資料」裡編輯，存在命盤紀錄、隨備份匯出。'
            '兩段都可用上面的代碼；「自訂文字」項目要勾選才會顯示。', style: _muted),
      ]);
}
