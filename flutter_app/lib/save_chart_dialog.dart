import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'library_data.dart';
import 'record_stats.dart';
import 'ziwei.dart' as zw;

class SaveChartDialog extends StatefulWidget {
  /// 內建分類（命例清單整批辨識等處共用）
  static const List<String> presetCategories = _SaveChartDialogState.presetCategories;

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
    _nameCtrl = TextEditingController(
        text: widget.initialData['name'] as String? ?? '');
    _categoryCtrl = TextEditingController(
        text: widget.initialData['category'] as String? ?? '家人');
    _relationCtrl = TextEditingController(
        text: widget.initialData['relationship'] as String? ?? '');
    _notesCtrl = TextEditingController(
        text: widget.initialData['notes'] as String? ?? '');
    _tags = List.of(tagsOf(widget.initialData));
    _custom = List.of(widget.customCategories);
    try {
      final i = widget.initialData;
      final d = DateTime.parse(i['date'] as String);
      final t = (i['time'] as String).split(':').map(int.parse).toList();
      _suggested = suggestTags(zw.chartFromSolar(
          d.year, d.month, d.day, t[0], t[1], i['gender'] as String,
          school: i['school'] is Map
              ? zw.School.fromJson(
                  Map<String, dynamic>.from(i['school'] as Map))
              : const zw.School()));
    } catch (_) {}
  }

  void _addTag(String raw) {
    final next = normalizeTags([..._tags, ...raw.split(RegExp(r'[,，、\s]+'))]);
    setState(() {
      _tags = next
          .take(50)
          .map((t) => t.length > 40 ? t.substring(0, 40) : t)
          .toList();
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
          decoration: const InputDecoration(
              labelText: '分類名稱', hintText: '例如：讀書會、2026 諮詢'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('建立')),
        ],
      ),
    );
    final v = name?.trim() ?? '';
    if (v.isEmpty) return;
    if (!presetCategories.contains(v) && !_custom.contains(v)) {
      _setCustom([..._custom, v]);
    }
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
    final category =
        _categoryCtrl.text.trim().isEmpty ? '未分類' : _categoryCtrl.text.trim();
    final relation = _relationCtrl.text.trim();
    final notes = _notesCtrl.text.trim();
    if (category != '未分類' &&
        !presetCategories.contains(category) &&
        !_custom.contains(category)) {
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
    final allCats = <String>{
      ...presetCategories,
      ..._custom,
      ...widget.existingCategories
    }.toList();
    final curCat = _categoryCtrl.text.trim();
    final bDate = widget.initialData['date'] ?? '';
    final bTime = widget.initialData['time'] ?? '';
    final bGender = widget.initialData['gender'] ?? '男';

    return AlertDialog(
      title: Row(
        children: [
          Icon(widget.isEdit ? Icons.edit : Icons.bookmark_add,
              color: dk(Colors.amber.shade900)),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: dk(Colors.amber.shade50),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: dk(Colors.amber.shade200)),
                ),
                child: Text(
                  '生辰：$bDate  ${_hourUnknown ? '時辰不詳' : bTime}  $bGender命',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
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
              Text('分類（可按「＋ 新增分類」自建，長按自建分類可刪除）：',
                  style: TextStyle(
                      fontSize: 11,
                      color: dk(Colors.black54),
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  ...allCats.map((cat) {
                    final sel = curCat == cat;
                    final chip = ChoiceChip(
                      avatar: _custom.contains(cat)
                          ? const Icon(Icons.person_pin, size: 14)
                          : null,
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
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('取消')),
                              FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('刪除')),
                            ],
                          ),
                        );
                        if (ok == true) {
                          _setCustom(_custom.where((c) => c != cat).toList());
                        }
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
              Text('標籤（可多個，用於篩選與統計）：',
                  style: TextStyle(
                      fontSize: 11,
                      color: dk(Colors.black54),
                      fontWeight: FontWeight.bold)),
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
                      tooltip: '加入標籤',
                      icon: const Icon(Icons.add),
                      onPressed: () => _addTag(_tagCtrl.text)),
                ),
                onSubmitted: _addTag,
              ),
              () {
                final picks =
                    normalizeTags([..._suggested, ...widget.existingTags])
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
                        avatar: Icon(
                            _suggested.contains(t)
                                ? Icons.auto_awesome
                                : Icons.add,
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
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消')),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.check, size: 16),
          label: const Text('確定儲存'),
        ),
      ],
    );
  }
}
