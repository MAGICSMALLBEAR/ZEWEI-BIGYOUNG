/// 自訂格局判斷式管理與編輯介面：新增／修改／啟停用／即時測試／匯入匯出 JSON 規則集。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'dark_adapt.dart';
import 'device_services.dart';
import 'patterns.dart' as pt;
import 'ziwei.dart' as zw;

const _locationLabels = {
  'self': '本宮',
  'opp': '對宮',
  'self_opp': '本宮＋對宮',
  'sanfang': '三合兩宮',
  'szz': '三方四正',
  'anhe': '暗合宮',
  'flank': '左右夾宮',
};

const _matchModeLabels = {
  'any': '含任一（any）',
  'all': '全含（all）',
  'count': '計數達門檻（count）',
  'not_any': '排除不含（not any）',
};

const _tokenPresets = [
  '紫微', '天機', '太陽', '武曲', '天同', '廉貞',
  '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍',
  '左輔', '右弼', '天魁', '天鉞', '文昌', '文曲', '祿存', '天馬',
  '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫',
  '紅鸞', '天喜', '天姚', '天刑', '咸池',
  '化祿', '化權', '化科', '化忌',
  '@主星', '@祿', '@吉化', '@六吉', '@四煞', '@空劫', '@羊陀', '@火鈴', '@沖破', '@桃花',
];

class CustomPatternsPage extends StatefulWidget {
  const CustomPatternsPage({
    super.key,
    required this.basePatterns,
    required this.customRules,
    required this.disabledIds,
    required this.onSave,
    this.chart,
    this.overlay,
  });

  final Map<String, dynamic> basePatterns;
  final List<Map<String, dynamic>> customRules;
  final Set<String> disabledIds;
  final Future<void> Function(
      List<Map<String, dynamic>> rules, Set<String> disabled) onSave;
  final zw.Chart? chart;
  final zw.Overlay? overlay;

  @override
  State<CustomPatternsPage> createState() => _CustomPatternsPageState();
}

class _CustomPatternsPageState extends State<CustomPatternsPage> {
  late List<Map<String, dynamic>> _rules;
  late Set<String> _disabled;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _rules = [for (final r in widget.customRules) Map<String, dynamic>.from(r)];
    _disabled = Set<String>.from(widget.disabledIds);
  }

  Map<String, dynamic> get _merged =>
      pt.mergePatternsData(widget.basePatterns, _rules, disabled: _disabled);

  Future<void> _persist() async {
    await widget.onSave(_rules, _disabled);
  }

  List<pt.PatternHit> _testHits() {
    final c = widget.chart;
    if (c == null) return const [];
    return pt.findPatterns(c, _merged);
  }

  Future<void> _editRule([Map<String, dynamic>? initial, int? index]) async {
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _PatternRuleEditorDialog(
        initial: initial,
        groups: Map<String, dynamic>.from(
            (widget.basePatterns['groups'] as Map?) ?? const {}),
      ),
    );
    if (saved == null) return;
    setState(() {
      if (index != null) {
        _rules[index] = saved;
      } else {
        final existing = _rules.indexWhere((r) => r['id'] == saved['id']);
        if (existing >= 0) {
          _rules[existing] = saved;
        } else {
          _rules.add(saved);
        }
      }
    });
    await _persist();
  }

  Future<void> _exportRules() async {
    final text = pt.exportCustomRulesJson(_rules);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('匯出自訂格局規則集'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('共 ${_rules.length} 條自訂規則，可複製或分享 JSON 檔：',
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 240),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(text,
                      style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('關閉')),
          TextButton.icon(
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('複製 JSON'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx)
                    .showSnackBar(const SnackBar(content: Text('已複製規則集 JSON')));
              }
            },
          ),
          FilledButton.icon(
            icon: const Icon(Icons.share, size: 16),
            label: const Text('匯出檔案'),
            onPressed: () async {
              try {
                if (!kIsWeb && Platform.isWindows) {
                  try {
                    if (await DeviceServices.saveText(
                        'ziwei_custom_patterns.json', text)) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(content: Text('已儲存自訂格局規則集')));
                      }
                    }
                    return;
                  } on MissingPluginException {
                    // 測試環境退回 SharePlus
                  }
                }
                final dir = await getTemporaryDirectory();
                final f = await File('${dir.path}/ziwei_custom_patterns.json')
                    .writeAsString(text);
                await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: '紫微自訂格局規則集'));
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx)
                      .showSnackBar(SnackBar(content: Text('分享失敗：$e')));
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _importRules() async {
    final ctrl = TextEditingController();
    final replace = ValueNotifier<bool>(false);
    final imported = await showDialog<List<Map<String, dynamic>>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('匯入自訂格局規則集'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                maxLines: 8,
                decoration: const InputDecoration(
                  hintText: '貼上規則集 JSON（格式：{"patterns":[...]} 或規則陣列）',
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<bool>(
                valueListenable: replace,
                builder: (_, v, __) => CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: v,
                  onChanged: (nv) => replace.value = nv ?? false,
                  title: const Text('覆蓋現有全部自訂規則（不勾選則依 id 合併）',
                      style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              try {
                final list = pt.parseCustomRulesJson(ctrl.text);
                Navigator.pop(ctx, list);
              } catch (e) {
                ScaffoldMessenger.of(ctx)
                    .showSnackBar(SnackBar(content: Text('格式錯誤：$e')));
              }
            },
            child: const Text('匯入'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (imported == null) return;
    setState(() {
      if (replace.value) {
        _rules = imported;
      } else {
        for (final r in imported) {
          final idx = _rules.indexWhere((x) => x['id'] == r['id']);
          if (idx >= 0) {
            _rules[idx] = r;
          } else {
            _rules.add(r);
          }
        }
      }
    });
    await _persist();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已匯入 ${imported.length} 條格局規則')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final builtins =
        (widget.basePatterns['patterns'] as List? ?? const []).cast<Map>();
    final filteredBuiltins = _search.trim().isEmpty
        ? builtins
        : builtins
            .where((p) =>
                (p['name'] ?? '').toString().contains(_search.trim()) ||
                (p['reading'] ?? '').toString().contains(_search.trim()))
            .toList();
    final hits = _testHits();
    final customHits =
        hits.where((h) => _rules.any((r) => r['id'] == h.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('格局規則與自訂判斷式'),
        actions: [
          IconButton(
            tooltip: '匯入規則集 JSON',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: _importRules,
          ),
          IconButton(
            tooltip: '匯出規則集 JSON',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _rules.isEmpty ? null : _exportRules,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editRule(),
        icon: const Icon(Icons.add),
        label: const Text('新增格局規則'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        children: [
          if (widget.chart != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '目前命盤即時測試：共命中 ${hits.length} 條${customHits.isEmpty ? '' : '（含自訂 ${customHits.length} 條）'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    if (hits.isEmpty)
                      Text('此盤尚未命中任何已啟用格局',
                          style: TextStyle(fontSize: 12, color: dk(Colors.grey)))
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final h in hits)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '${zw.zhiChars[h.index]} ${h.name}（${h.kind}）',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('自訂規則（${_rules.length}）',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增規則'),
                onPressed: () => _editRule(),
              ),
            ],
          ),
          if (_rules.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  '尚未建立自訂格局規則。\n點右下角「新增格局規則」，或從下方內建格局點「複製修改」建立屬於自己的師門／個人判斷式，並可隨時匯出 JSON 備份或分享。',
                  style: TextStyle(fontSize: 13, height: 1.5),
                ),
              ),
            )
          else
            for (var i = 0; i < _rules.length; i++)
              Card(
                child: ListTile(
                  title: Text('${_rules[i]['name']}（${_rules[i]['kind']}）',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '定位：${_rules[i]['anchor']}　${_rules[i]['reading']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: _rules[i]['enabled'] != false,
                        onChanged: (v) async {
                          setState(() => _rules[i]['enabled'] = v);
                          await _persist();
                        },
                      ),
                      IconButton(
                        tooltip: '編輯規則',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _editRule(_rules[i], i),
                      ),
                      IconButton(
                        tooltip: '刪除規則',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          setState(() => _rules.removeAt(i));
                          await _persist();
                        },
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 16),
          Text('內建格局（${builtins.length} 條）',
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: '搜尋內建格局名稱或說明…',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 8),
          for (final raw in filteredBuiltins) ...[
            () {
              final id = raw['id'] as String;
              final enabled = !_disabled.contains(id);
              return Card(
                child: ListTile(
                  dense: true,
                  title: Text('${raw['name']}（${raw['kind']}）',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${raw['reading']}',
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '複製為自訂規則修改',
                        icon: const Icon(Icons.copy_all_outlined, size: 20),
                        onPressed: () {
                          final copy = Map<String, dynamic>.from(raw);
                          copy['id'] =
                              'custom_${id}_${DateTime.now().millisecondsSinceEpoch % 10000}';
                          copy['name'] = '${raw['name']}（自訂）';
                          copy['source'] = {'teacher': '自訂規則'};
                          _editRule(copy);
                        },
                      ),
                      Switch(
                        value: enabled,
                        onChanged: (v) async {
                          setState(() {
                            if (v) {
                              _disabled.remove(id);
                            } else {
                              _disabled.add(id);
                            }
                          });
                          await _persist();
                        },
                      ),
                    ],
                  ),
                ),
              );
            }(),
          ],
        ],
      ),
    );
  }
}

class _PatternRuleEditorDialog extends StatefulWidget {
  const _PatternRuleEditorDialog({this.initial, required this.groups});
  final Map<String, dynamic>? initial;
  final Map<String, dynamic> groups;

  @override
  State<_PatternRuleEditorDialog> createState() =>
      _PatternRuleEditorDialogState();
}

class _PatternRuleEditorDialogState extends State<_PatternRuleEditorDialog> {
  late TextEditingController _nameCtrl;
  late TextEditingController _idCtrl;
  late TextEditingController _readingCtrl;
  late TextEditingController _jsonCtrl;
  String _kind = '吉';
  String _anchor = '*';
  Set<String> _anchorPalaces = {};
  Set<String> _anchorZhis = {};
  List<Map<String, dynamic>> _conds = [];
  bool _rawMode = false;

  @override
  void initState() {
    super.initState();
    final init = widget.initial;
    _nameCtrl = TextEditingController(text: init?['name']?.toString() ?? '');
    _idCtrl = TextEditingController(
      text: init?['id']?.toString() ??
          'custom_${DateTime.now().millisecondsSinceEpoch % 100000}',
    );
    _readingCtrl =
        TextEditingController(text: init?['reading']?.toString() ?? '');
    _kind = init?['kind']?.toString() ?? '吉';
    _anchor = init?['anchor']?.toString() ?? '*';
    _anchorPalaces = {
      for (final p in (init?['anchor_palace'] as List? ?? const [])) p.toString()
    };
    _anchorZhis = {
      for (final z in (init?['anchor_zhi'] as List? ?? const [])) z.toString()
    };
    _conds = init != null && init['cond'] is List
        ? [for (final c in (init['cond'] as List)) Map<String, dynamic>.from(c as Map)]
        : [
            {'in': 'szz', 'any': ['化祿']}
          ];
    _jsonCtrl = TextEditingController(
        text: const JsonEncoder.withIndent('  ').convert(_conds));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _idCtrl.dispose();
    _readingCtrl.dispose();
    _jsonCtrl.dispose();
    super.dispose();
  }

  void _syncJsonFromConds() {
    _jsonCtrl.text = const JsonEncoder.withIndent('  ').convert(_conds);
  }

  Map<String, dynamic>? _buildRule() {
    final name = _nameCtrl.text.trim();
    final id = _idCtrl.text.trim();
    if (name.isEmpty || id.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('請填寫格局名稱與識別 ID')));
      return null;
    }
    List<Map<String, dynamic>> conds;
    if (_rawMode) {
      try {
        final decoded = jsonDecode(_jsonCtrl.text);
        if (decoded is! List) throw const FormatException('cond 必須為 JSON 陣列');
        conds = [for (final c in decoded) Map<String, dynamic>.from(c as Map)];
      } catch (e) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('條件 JSON 格式錯誤：$e')));
        return null;
      }
    } else {
      conds = _conds;
    }
    return {
      'id': id,
      'name': name,
      'kind': _kind,
      'anchor': _anchor,
      if (_anchorPalaces.isNotEmpty) 'anchor_palace': _anchorPalaces.toList(),
      if (_anchorZhis.isNotEmpty) 'anchor_zhi': _anchorZhis.toList(),
      'cond': conds,
      'reading':
          _readingCtrl.text.trim().isEmpty ? name : _readingCtrl.text.trim(),
      'source': {'teacher': '自訂規則'},
      'custom': true,
    };
  }

  Widget _buildCondCard(int idx) {
    final raw = _conds[idx];
    final isNotAny = raw['not'] is Map && (raw['not'] as Map)['in'] != null;
    final core = isNotAny ? Map<String, dynamic>.from(raw['not'] as Map) : raw;
    if (core['in'] == null) {
      // 進階條件（or / and / pair / zhi）直接以 JSON 預覽
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          dense: true,
          title: const Text('複合條件（pair / or / and / zhi）'),
          subtitle: Text(jsonEncode(raw), maxLines: 2),
          trailing: IconButton(
            tooltip: '刪除',
            icon: const Icon(Icons.delete_outline, size: 18),
            onPressed: () => setState(() {
              _conds.removeAt(idx);
              _syncJsonFromConds();
            }),
          ),
        ),
      );
    }
    final loc = core['in'] as String;
    final mode = isNotAny
        ? 'not_any'
        : core.containsKey('all')
            ? 'all'
            : core.containsKey('count')
                ? 'count'
                : 'any';
    final List<String> items = List<String>.from(
        (core['all'] ?? core['any'] ?? core['count'] ?? const []) as List);
    final minVal = (core['min'] as int?) ?? 2;

    void writeBack(String newLoc, String newMode, List<String> newItems, int newMin) {
      final inner = <String, dynamic>{'in': newLoc};
      if (newMode == 'all') {
        inner['all'] = newItems;
      } else if (newMode == 'count') {
        inner['count'] = newItems;
        inner['min'] = newMin;
      } else {
        inner['any'] = newItems;
      }
      setState(() {
        _conds[idx] = newMode == 'not_any' ? {'not': inner} : inner;
        _syncJsonFromConds();
      });
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('條件 ${idx + 1}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                IconButton(
                  tooltip: '刪除',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () => setState(() {
                    _conds.removeAt(idx);
                    _syncJsonFromConds();
                  }),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _locationLabels.containsKey(loc) ? loc : 'szz',
                    decoration: const InputDecoration(
                        labelText: '檢查範圍', isDense: true),
                    items: [
                      for (final e in _locationLabels.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) {
                      if (v != null) writeBack(v, mode, items, minVal);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: mode,
                    decoration: const InputDecoration(
                        labelText: '比對方式', isDense: true),
                    items: [
                      for (final e in _matchModeLabels.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) {
                      if (v != null) writeBack(loc, v, items, minVal);
                    },
                  ),
                ),
              ],
            ),
            if (mode == 'count') ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Text('最少顆數：', style: TextStyle(fontSize: 12)),
                  DropdownButton<int>(
                    value: minVal.clamp(1, 6),
                    items: [
                      for (var n = 1; n <= 6; n++)
                        DropdownMenuItem(value: n, child: Text('$n'))
                    ],
                    onChanged: (v) {
                      if (v != null) writeBack(loc, mode, items, v);
                    },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final it in items)
                  InputChip(
                    label: Text(it, style: const TextStyle(fontSize: 11)),
                    onDeleted: () => writeBack(
                        loc,
                        mode,
                        items.where((x) => x != it).toList(),
                        minVal),
                  ),
                PopupMenuButton<String>(
                  tooltip: '加入星曜或記號',
                  child: const Chip(
                    avatar: Icon(Icons.add, size: 16),
                    label: Text('加入星曜', style: TextStyle(fontSize: 11)),
                  ),
                  itemBuilder: (_) => [
                    for (final tok in _tokenPresets)
                      if (!items.contains(tok))
                        PopupMenuItem(value: tok, child: Text(tok)),
                  ],
                  onSelected: (tok) =>
                      writeBack(loc, mode, [...items, tok], minVal),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '新增自訂格局' : '編輯自訂格局'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                          labelText: '格局名稱', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _kind,
                      decoration: const InputDecoration(
                          labelText: '性質', isDense: true),
                      items: const [
                        DropdownMenuItem(value: '吉', child: Text('吉')),
                        DropdownMenuItem(value: '中', child: Text('中')),
                        DropdownMenuItem(value: '凶', child: Text('凶')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _kind = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _idCtrl,
                      decoration: const InputDecoration(
                          labelText: '規則 ID（英文底線）', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _tokenPresets.contains(_anchor) || _anchor == '*'
                          ? _anchor
                          : '*',
                      decoration: const InputDecoration(
                          labelText: '定位星曜／記號', isDense: true),
                      items: [
                        const DropdownMenuItem(value: '*', child: Text('*（不限星）')),
                        for (final t in _tokenPresets)
                          DropdownMenuItem(value: t, child: Text(t)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _anchor = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _readingCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                    labelText: '解讀說明', isDense: true),
              ),
              const SizedBox(height: 10),
              const Text('限定本命宮名（全不選＝任意宮）：',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final p in zw.palaceNames)
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(p, style: const TextStyle(fontSize: 11)),
                      selected: _anchorPalaces.contains(p),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _anchorPalaces.add(p);
                        } else {
                          _anchorPalaces.remove(p);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('限定地支（全不選＝任意地支）：',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final z in zw.zhiChars.split(''))
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(z, style: const TextStyle(fontSize: 11)),
                      selected: _anchorZhis.contains(z),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _anchorZhis.add(z);
                        } else {
                          _anchorZhis.remove(z);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text('判斷條件（須全部成立）：',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        if (!_rawMode) {
                          _syncJsonFromConds();
                        } else {
                          try {
                            final d = jsonDecode(_jsonCtrl.text) as List;
                            _conds = [
                              for (final c in d)
                                Map<String, dynamic>.from(c as Map)
                            ];
                          } catch (_) {}
                        }
                        _rawMode = !_rawMode;
                      });
                    },
                    child: Text(_rawMode ? '切回圖形編輯' : '進階 JSON 編輯'),
                  ),
                ],
              ),
              if (_rawMode)
                TextField(
                  controller: _jsonCtrl,
                  maxLines: 6,
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                )
              else ...[
                for (var i = 0; i < _conds.length; i++) _buildCondCard(i),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('新增條件'),
                    onPressed: () => setState(() {
                      _conds.add({'in': 'szz', 'any': ['化祿']});
                      _syncJsonFromConds();
                    }),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            final rule = _buildRule();
            if (rule != null) Navigator.pop(context, rule);
          },
          child: const Text('儲存規則'),
        ),
      ],
    );
  }
}
