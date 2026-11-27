import 'dark_adapt.dart';
import 'package:material_ui/material_ui.dart';
import 'divination_ui.dart';
import 'zigua.dart';
import 'ziwei.dart' as zw;

/// 占卦紀錄庫：資料放在 LibraryData.divinations，自建分類與組別放在設定
class DivinationStore {
  DivinationStore({
    required this.getRecords,
    required this.setRecords,
    required this.settings,
    required this.saveSettings,
  });

  final List<Map<String, dynamic>> Function() getRecords;
  final Future<void> Function(List<Map<String, dynamic>>) setRecords;
  final Map<String, dynamic> Function() settings;
  final Future<void> Function() saveSettings;

  /// 內建分類：七個占卦主題加常見問事
  static const presetCategories = [
    '事業工作', '投資求財', '感情桃花', '合夥簽約', '健康平安', '家宅置產', '綜合運勢',
    '學業考試', '人際關係', '出行遷移', '尋物失物', '官司訴訟', '其他',
  ];
  static const outcomes = ['未回饋', '應驗', '部分應驗', '不準'];

  List<Map<String, dynamic>> get records => getRecords();

  List<String> _list(String key) =>
      settings()[key] is List ? (settings()[key] as List).map((e) => '$e').toList() : <String>[];
  Future<void> _setList(String key, List<String> v) async {
    settings()[key] = v;
    await saveSettings();
  }

  List<String> get customCategories => _list('divinationCategories');
  Future<void> setCustomCategories(List<String> v) => _setList('divinationCategories', v);
  List<String> get customGroups => _list('divinationGroups');
  Future<void> setCustomGroups(List<String> v) => _setList('divinationGroups', v);

  Iterable<String> _used(String key) => records
      .map((r) => r[key] as String? ?? '')
      .where((s) => s.isNotEmpty);
  List<String> get allCategories =>
      <String>{...presetCategories, ...customCategories, ..._used('category')}.toList();
  List<String> get allGroups => <String>{...customGroups, ..._used('group')}.toList();

  /// 所有標籤，依使用次數排序
  List<String> get allTags {
    final n = <String, int>{};
    for (final r in records) {
      for (final t in tagsOfDivination(r)) {
        n[t] = (n[t] ?? 0) + 1;
      }
    }
    return n.keys.toList()..sort((a, b) => n[b]! - n[a]!);
  }

  Future<void> upsert(Map<String, dynamic> r) =>
      setRecords([r, ...records.where((x) => x['id'] != r['id'])]);
  Future<void> remove(String id) => setRecords(records.where((x) => x['id'] != id).toList());
}

List<String> tagsOfDivination(Map r) =>
    r['tags'] is List ? (r['tags'] as List).map((e) => '$e').toList() : const [];



Color verdictColorOf(String v) => switch (v) {
      '大吉' => dk(const Color(0xFF107C41)),
      '吉' => dk(const Color(0xFF0078D4)),
      '平' => dk(const Color(0xFFB45309)),
      '凶' => dk(const Color(0xFFD35400)),
      '大凶' => dk(const Color(0xFFB3121B)),
      _ => dk(Colors.grey),
    };

String _fmtTime(String iso) {
  final t = DateTime.tryParse(iso);
  if (t == null) return iso;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

Future<String?> _askName(BuildContext context, String title, String hint) async {
  final ctrl = TextEditingController();
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: 20,
        decoration: InputDecoration(labelText: '名稱', hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('建立')),
      ],
    ),
  );
  final s = v?.trim() ?? '';
  return s.isEmpty ? null : s;
}

Future<bool> _confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('刪除')),
        ],
      ),
    ) ==
    true;

/// 存檔／編輯對話框：問題、分類、組別、標籤、應驗結果、備註
class DivinationSaveDialog extends StatefulWidget {
  const DivinationSaveDialog(
      {super.key, required this.store, required this.initial, this.isEdit = false});
  final DivinationStore store;
  final Map<String, dynamic> initial;
  final bool isEdit;

  static Future<Map<String, dynamic>?> show(
          BuildContext context, DivinationStore store, Map<String, dynamic> initial,
          {bool isEdit = false}) =>
      showDialog<Map<String, dynamic>>(
          context: context,
          builder: (_) => DivinationSaveDialog(store: store, initial: initial, isEdit: isEdit));

  @override
  State<DivinationSaveDialog> createState() => _DivinationSaveDialogState();
}

class _DivinationSaveDialogState extends State<DivinationSaveDialog> {
  late final _question = TextEditingController(text: widget.initial['question'] as String? ?? '');
  late final _notes = TextEditingController(text: widget.initial['notes'] as String? ?? '');
  final _tagCtrl = TextEditingController();
  late String _category = widget.initial['category'] as String? ?? '其他';
  late String _group = widget.initial['group'] as String? ?? '';
  late String _outcome = widget.initial['outcome'] as String? ?? '未回饋';
  late List<String> _tags = List.of(tagsOfDivination(widget.initial));

  DivinationStore get s => widget.store;

  @override
  void dispose() {
    _question.dispose();
    _notes.dispose();
    _tagCtrl.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final add = raw.split(RegExp(r'[,，、\s]+')).map((t) => t.trim()).where((t) => t.isNotEmpty);
    setState(() {
      _tags = <String>{..._tags, ...add}.take(30).toList();
      _tagCtrl.clear();
    });
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(t,
            style: TextStyle(fontSize: 11, color: dk(Colors.black54), fontWeight: FontWeight.bold)),
      );

  /// 可選的晶片列；自建項目長按可刪除，最後一顆是「＋新增」
  Widget _choices({
    required List<String> items,
    required List<String> custom,
    required String selected,
    required ValueChanged<String> onSelect,
    required Future<void> Function(List<String>) setCustom,
    required String addLabel,
    required String hint,
    String? emptyLabel,
  }) =>
      Wrap(spacing: 6, runSpacing: 4, children: [
        if (emptyLabel != null)
          ChoiceChip(
              label: Text(emptyLabel, style: const TextStyle(fontSize: 11)),
              selected: selected.isEmpty,
              onSelected: (_) => onSelect('')),
        for (final c in items)
          GestureDetector(
            onLongPress: !custom.contains(c)
                ? null
                : () async {
                    if (await _confirm(context, '刪除「$c」？', '只會從快速選單移除；已存的紀錄不受影響。')) {
                      await setCustom(custom.where((x) => x != c).toList());
                      if (mounted) setState(() {});
                    }
                  },
            child: ChoiceChip(
              avatar: custom.contains(c) ? const Icon(Icons.person_pin, size: 14) : null,
              label: Text(c, style: const TextStyle(fontSize: 11)),
              selected: selected == c,
              onSelected: (_) => onSelect(c),
            ),
          ),
        ActionChip(
          avatar: const Icon(Icons.add, size: 14),
          label: Text(addLabel, style: const TextStyle(fontSize: 11)),
          onPressed: () async {
            final v = await _askName(context, addLabel, hint);
            if (v == null) return;
            if (!items.contains(v)) await setCustom([...custom, v]);
            onSelect(v);
          },
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final pickTags = s.allTags.where((t) => !_tags.contains(t)).take(16).toList();
    return AlertDialog(
      title: Text(widget.isEdit ? '編輯占卦紀錄' : '存入占卦紀錄'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${_fmtTime(widget.initial['time'] as String? ?? '')}　'
                '${widget.initial['verdictTitle'] ?? ''}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _question,
                maxLines: 2,
                minLines: 1,
                decoration: const InputDecoration(
                    labelText: '問事', border: OutlineInputBorder(), isDense: true),
              ),
              _label('分類（長按自建分類可刪除）'),
              _choices(
                items: <String>{...s.allCategories, if (_category.isNotEmpty) _category}.toList(),
                custom: s.customCategories,
                selected: _category,
                onSelect: (v) => setState(() => _category = v.isEmpty ? '其他' : v),
                setCustom: s.setCustomCategories,
                addLabel: '新增分類',
                hint: '例如：搬家、面試',
              ),
              _label('組別（同一件事或同一個人的卦放同一組）'),
              _choices(
                items: s.allGroups,
                custom: s.customGroups,
                selected: _group,
                onSelect: (v) => setState(() => _group = v),
                setCustom: s.setCustomGroups,
                addLabel: '新增組別',
                hint: '例如：2026 換工作、幫小陳問',
                emptyLabel: '不分組',
              ),
              _label('標籤'),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final t in _tags)
                  InputChip(
                      label: Text(t, style: const TextStyle(fontSize: 11)),
                      onDeleted: () => setState(() => _tags.remove(t))),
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
              if (pickTags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 4, runSpacing: 2, children: [
                    for (final t in pickTags)
                      ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.add, size: 14),
                          label: Text(t, style: const TextStyle(fontSize: 11)),
                          onPressed: () => _addTag(t)),
                  ]),
                ),
              _label('應驗結果（事後回來記錄）'),
              Wrap(spacing: 6, children: [
                for (final o in DivinationStore.outcomes)
                  ChoiceChip(
                      label: Text(o, style: const TextStyle(fontSize: 11)),
                      selected: _outcome == o,
                      onSelected: (_) => setState(() => _outcome = o)),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(
                    labelText: '備註（後續發展、實際結果）',
                    border: OutlineInputBorder(),
                    isDense: true),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton.icon(
          icon: const Icon(Icons.check, size: 16),
          label: const Text('確定儲存'),
          onPressed: () => Navigator.pop(context, {
            ...widget.initial,
            'question': _question.text.trim().isEmpty
                ? widget.initial['question']
                : _question.text.trim(),
            'category': _category,
            'group': _group,
            'tags': _tags,
            'outcome': _outcome,
            'notes': _notes.text.trim(),
          }),
        ),
      ],
    );
  }
}

/// 占卦紀錄庫：搜尋、依分類／組別／標籤／應驗篩選，可依組別分段顯示
class DivinationRecordsPage extends StatefulWidget {
  const DivinationRecordsPage({
    super.key,
    required this.store,
    this.data,
    this.chartSchool = const zw.School(),
    this.initialRecordId,
  });

  /// 教材資料：新版（v2）紀錄用來重開卦盤
  final Future<ZiguaData>? data;
  final zw.School chartSchool;
  final DivinationStore store;
  final String? initialRecordId;

  @override
  State<DivinationRecordsPage> createState() => _DivinationRecordsPageState();
}

class _DivinationRecordsPageState extends State<DivinationRecordsPage> {
  String _query = '', _category = '', _outcome = '';
  String? _group; // null＝全部組別；''＝未分組
  final _tagFilter = <String>{};
  bool _byGroup = true;

  DivinationStore get s => widget.store;

  @override
  void initState() {
    super.initState();
    final id = widget.initialRecordId;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final record in s.records) {
        if (record['id'] == id) {
          _detail(record);
          break;
        }
      }
    });
  }

  bool _match(Map<String, dynamic> r) {
    final q = _query.toLowerCase();
    final text = [
      r['question'], r['category'], r['group'], r['notes'], r['verdictTitle'], r['palace'],
      ...tagsOfDivination(r),
    ].join(' ').toLowerCase();
    return (q.isEmpty || text.contains(q)) &&
        (_category.isEmpty || r['category'] == _category) &&
        (_group == null || (r['group'] as String? ?? '') == _group) &&
        (_outcome.isEmpty || (r['outcome'] ?? '未回饋') == _outcome) &&
        _tagFilter.every(tagsOfDivination(r).contains);
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final next = await DivinationSaveDialog.show(context, s, r, isEdit: true);
    if (next == null) return;
    await s.upsert(next);
    if (mounted) setState(() {});
  }

  void _detail(Map<String, dynamic> r) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(r['verdictTitle'] as String? ?? '',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: verdictColorOf(r['verdict'] as String? ?? ''))),
            const SizedBox(height: 6),
            Text('問事：${r['question']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(
                r['v'] == 2
                    ? '${_fmtTime(r['time'] as String)}　${r['topic'] ?? ''}　事件宮 ${((r['eventPalaces'] as List?) ?? []).map((p) => zw.pn('$p')).join('、')}'
                        '${(r['range'] as String? ?? '').isEmpty ? '' : '　${r['range']}'}'
                    : '${_fmtTime(r['time'] as String)}　${r['topic'] ?? ''}　'
                        '${zw.pn(r['palace'] as String? ?? '')}　第 ${r['number'] ?? '-'} 卦（舊版時間盤）',
                style: TextStyle(fontSize: 12, color: dk(Colors.black54))),
            if (r['v'] == 2 && widget.data != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('zg-reopen'),
                  icon: const Icon(Icons.grid_view, size: 16),
                  label: const Text('打開卦盤與解卦'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _reopen(r);
                  },
                ),
              ),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              Chip(label: Text('分類：${r['category']}'), visualDensity: VisualDensity.compact),
              if ((r['group'] as String? ?? '').isNotEmpty)
                Chip(label: Text('組別：${r['group']}'), visualDensity: VisualDensity.compact),
              Chip(label: Text('應驗：${r['outcome'] ?? '未回饋'}'), visualDensity: VisualDensity.compact),
              for (final t in tagsOfDivination(r))
                Chip(label: Text('#$t'), visualDensity: VisualDensity.compact),
            ]),
            if ((r['mainStars'] as List? ?? []).isNotEmpty || (r['hua'] as List? ?? []).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('星曜：${[...(r['mainStars'] as List? ?? []), ...(r['hua'] as List? ?? [])].join('、')}',
                    style: const TextStyle(fontSize: 12)),
              ),
            const SizedBox(height: 10),
            Text(
                r['v'] == 2
                    ? r['explanation'] as String? ?? ''
                    : (r['explanation'] as String? ?? '').replaceAll('簡少年斷曰：', '舊版程式解讀：'),
                style: const TextStyle(fontSize: 13, height: 1.6)),
            for (final x in ((r['signs'] as List?) ?? const []).take(40))
              Text(zw.PalaceNaming.text('$x'), style: const TextStyle(fontSize: 11.5, height: 1.45)),
            const SizedBox(height: 8),
            for (final a in (r['advice'] as List? ?? []))
              Text('• $a', style: const TextStyle(fontSize: 12, height: 1.5)),
            if ((r['notes'] as String? ?? '').isNotEmpty) ...[
              const Divider(height: 24),
              Text('備註：${r['notes']}', style: const TextStyle(fontSize: 13)),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('編輯分類、組別、標籤'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _edit(r);
                  },
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('刪除'),
                onPressed: () async {
                  if (!await _confirm(ctx, '刪除這筆占卦紀錄？', '刪除後可在「我的 → 回收桶與操作復原」找回。')) return;
                  await s.remove(r['id'] as String);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) setState(() {});
                },
              ),
            ]),
          ],
        ),
      ),
    );
  }

  /// 新版紀錄：用種子與生辰重排同一張卦盤
  Future<void> _reopen(Map<String, dynamic> r) async {
    final data = await widget.data;
    if (data == null || !mounted) return;
    final cast = <String, dynamic>{
      'v': 2,
      'school': r['school'],
      'method': r['method'],
      'input': r['input'],
      'steps': r['steps'],
      'branch': r['branch'],
      'seed': r['seed'],
      'birth': r['birth'],
      'chartSchool': r['chartSchool'],
      'topic': r['topicId'],
      'eventPalaces': r['eventPalaces'],
      'range': r['range'] ?? '',
    };
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('占卦紀錄')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          Text('問題：${r['question']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          ZiguaResultView(cast: cast, data: data, question: '${r['question']}', settings: s.settings(), chartSchool: widget.chartSchool),
        ]),
      ),
    ));
  }

  Widget _tile(Map<String, dynamic> r) {
    final v = r['verdict'] as String? ?? '';
    final v2 = r['v'] == 2;
    final group = r['group'] as String? ?? '';
    final tags = tagsOfDivination(r);
    return ListTile(
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: v2 ? dk(const Color(0xFF6D5D8C)) : verdictColorOf(v),
        child: Text(v2 ? (r['school'] == 'dageng' ? '耕' : '簡') : v,
            style: TextStyle(color: dk(Colors.white), fontSize: 12, fontWeight: FontWeight.bold)),
      ),
      title: Text(r['question'] as String? ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          _fmtTime(r['time'] as String),
          r['category'],
          if (!_byGroup && group.isNotEmpty) '組別 $group',
          if ((r['outcome'] ?? '未回饋') != '未回饋') r['outcome'],
          if (tags.isNotEmpty) tags.map((t) => '#$t').join(' '),
        ].join('・'),
        style: const TextStyle(fontSize: 11),
      ),
      onTap: () => _detail(r),
      trailing: IconButton(
          tooltip: '編輯',
          icon: const Icon(Icons.edit_outlined, size: 20),
          onPressed: () => _edit(r)),
    );
  }

  Widget _filterRow(String label, List<Widget> chips) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            SizedBox(width: 40, child: Text(label, style: TextStyle(fontSize: 11, color: dk(Colors.black54)))),
            for (final c in chips) Padding(padding: const EdgeInsets.only(right: 6), child: c),
          ]),
        ),
      );

  FilterChip _chip(String label, bool on, VoidCallback tap) => FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: on,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(tap));

  @override
  Widget build(BuildContext context) {
    final all = s.records;
    final usedCats = <String>{for (final r in all) r['category'] as String? ?? ''}..remove('');
    final groups = s.allGroups;
    final tags = s.allTags;
    _tagFilter.retainAll(tags);
    final list = all.where(_match).toList()
      ..sort((a, b) => '${b['time']}'.compareTo('${a['time']}'));
    final judged = list.where((r) => (r['outcome'] ?? '未回饋') != '未回饋').toList();
    final hit = judged.where((r) => r['outcome'] == '應驗').length +
        judged.where((r) => r['outcome'] == '部分應驗').length * 0.5;

    final body = <Widget>[];
    if (_byGroup) {
      final by = <String, List<Map<String, dynamic>>>{};
      for (final r in list) {
        by.putIfAbsent(r['group'] as String? ?? '', () => []).add(r);
      }
      final keys = by.keys.toList()
        ..sort((a, b) => a.isEmpty ? 1 : (b.isEmpty ? -1 : a.compareTo(b)));
      for (final k in keys) {
        body.add(Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Text('${k.isEmpty ? '未分組' : k}（${by[k]!.length}）',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        ));
        body.addAll(by[k]!.map(_tile));
      }
    } else {
      body.addAll(list.map(_tile));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('占卦紀錄庫（${all.length}）'),
        actions: [
          IconButton(
            tooltip: _byGroup ? '改為依時間排列' : '改為依組別分段',
            icon: Icon(_byGroup ? Icons.view_list : Icons.folder_copy_outlined),
            onPressed: () => setState(() => _byGroup = !_byGroup),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: '搜尋問事、分類、組別、標籤或備註',
                isDense: true),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
        ),
        if (usedCats.isNotEmpty)
          _filterRow('分類', [
            _chip('全部', _category.isEmpty, () => _category = ''),
            for (final c in usedCats) _chip(c, _category == c, () => _category = _category == c ? '' : c),
          ]),
        if (groups.isNotEmpty)
          _filterRow('組別', [
            _chip('全部', _group == null, () => _group = null),
            _chip('未分組', _group == '', () => _group = _group == '' ? null : ''),
            for (final g in groups) _chip(g, _group == g, () => _group = _group == g ? null : g),
          ]),
        if (tags.isNotEmpty)
          _filterRow('標籤', [
            for (final t in tags)
              _chip('#$t', _tagFilter.contains(t),
                  () => _tagFilter.contains(t) ? _tagFilter.remove(t) : _tagFilter.add(t)),
          ]),
        _filterRow('應驗', [
          _chip('全部', _outcome.isEmpty, () => _outcome = ''),
          for (final o in DivinationStore.outcomes)
            _chip(o, _outcome == o, () => _outcome = _outcome == o ? '' : o),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '共 ${list.length} 筆'
              '${judged.isEmpty ? '' : '・已回饋 ${judged.length} 筆，應驗率 ${(hit / judged.length * 100).round()}%'}',
              style: TextStyle(fontSize: 12, color: dk(Colors.black54)),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: all.isEmpty
              ? const Center(child: Text('還沒有占卦紀錄。\n起卦後按「存入占卦紀錄」。', textAlign: TextAlign.center))
              : list.isEmpty
                  ? const Center(child: Text('沒有符合條件的紀錄'))
                  : ListView(children: body),
        ),
      ]),
    );
  }
}
