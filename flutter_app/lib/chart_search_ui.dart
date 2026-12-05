import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import 'chart_search.dart';
import 'dark_adapt.dart';
import 'ziwei.dart' as zw;

const List<String> searchStars = [
  ...zw.mainStars,
  '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬', //
  '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫',
  '紅鸞', '天喜', '天刑', '天姚', '咸池',
];

const List<String> _bureaus = ['水二局', '木三局', '金四局', '土五局', '火六局'];
const List<String> _huas = ['祿', '權', '科', '忌'];

/// 在頂層建立 isolate 工作，避免閉包帶到 State 或 async 方法裡的 Future（無法傳到 isolate）
SearchResult Function() _searchJob(SearchQuery q) => () => runSearch(q);

/// 反查尋盤器頁面
class ChartSearchPage extends StatefulWidget {
  const ChartSearchPage({
    super.key,
    required this.patterns,
    required this.school,
    required this.gender,
    required this.onPick,
  });

  final Map<String, dynamic>? patterns;
  final zw.School school;
  final String gender;
  final void Function(SearchHit hit, String gender) onPick;

  @override
  State<ChartSearchPage> createState() => _ChartSearchPageState();
}

class _ChartSearchPageState extends State<ChartSearchPage> {
  final List<SearchCriterion> _criteria = [];
  late String _gender = widget.gender;
  final _fromCtrl = TextEditingController(text: '1920');
  final _toCtrl = TextEditingController(text: '2040');
  bool _running = false, _cancel = false;
  int _progressYear = 0;
  SearchResult? _result;
  String? _error;

  Map<String, String> get _patternNames => {
        for (final p in (widget.patterns?['patterns'] as List? ?? const []))
          (p as Map)['id'] as String: p['name'] as String,
      };

  String? _patternIdByPrefix(String prefix) {
    for (final e in _patternNames.entries) {
      if (e.value.startsWith(prefix)) return e.key;
    }
    return null;
  }

  List<(String, List<SearchCriterion>)> get _presets {
    final huotan = _patternIdByPrefix('火貪');
    return [
      ('紫微天府在寅', const [
        SearchCriterion(type: 'starZhi', star: '紫微', zhi: zw.yin),
        SearchCriterion(type: 'starZhi', star: '天府', zhi: zw.yin),
      ]),
      ('七殺坐命', const [SearchCriterion(type: 'starPalace', star: '七殺', palace: '命宮')]),
      ('武曲化忌坐夫妻', const [
        SearchCriterion(type: 'hua', star: '武曲', hua: '忌', palace: '夫妻')
      ]),
      if (huotan != null)
        ('火貪格在命宮', [SearchCriterion(type: 'pattern', patternId: huotan, palace: '命宮')]),
      ('太陽在午坐命', const [
        SearchCriterion(type: 'starPalace', star: '太陽', palace: '命宮'),
        SearchCriterion(type: 'starZhi', star: '太陽', zhi: zw.wu),
      ]),
      ('命宮空宮', const [SearchCriterion(type: 'empty', palace: '命宮')]),
    ];
  }

  @override
  void dispose() {
    _cancel = true;
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final from = int.tryParse(_fromCtrl.text.trim());
    final to = int.tryParse(_toCtrl.text.trim());
    if (from == null || to == null || from < 1600 || to > 2600 || from > to) {
      setState(() => _error = '年份範圍需在 1600–2600，且起始年不大於結束年');
      return;
    }
    if (_criteria.isEmpty) {
      setState(() => _error = '請至少加入一個條件');
      return;
    }
    setState(() {
      _error = null;
      _running = true;
      _cancel = false;
      _result = null;
      _progressYear = from;
    });
    const limit = 500;
    final hits = <SearchHit>[];
    var scanned = 0;
    var truncated = false;
    final criteria = List<SearchCriterion>.from(_criteria);
    try {
      for (var y = from; y <= to && !_cancel; y += 10) {
        final q = SearchQuery(
          criteria: criteria,
          fromYear: y,
          toYear: (y + 9).clamp(y, to),
          gender: _gender,
          limit: limit - hits.length,
          school: widget.school,
          patterns: widget.patterns,
        );
        final r = await Isolate.run(_searchJob(q));
        hits.addAll(r.hits);
        scanned += r.scannedDays;
        if (!mounted) return;
        setState(() => _progressYear = (y + 10).clamp(from, to));
        if (r.truncated || hits.length >= limit) {
          truncated = true;
          break;
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = '搜尋失敗：$e');
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      _result = SearchResult(hits, truncated || _cancel, scanned);
    });
  }

  Future<void> _addCriterion() async {
    final c = await showDialog<SearchCriterion>(
      context: context,
      builder: (_) => CriterionDialog(patternNames: _patternNames),
    );
    if (c != null) setState(() => _criteria.add(c));
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('反查尋盤器')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('指定星曜、四化或格局，找出符合的出生日期與時辰。條件全部成立才列出。',
              style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
          const SizedBox(height: 8),
          const Text('常用範例', style: TextStyle(fontWeight: FontWeight.w600)),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final (name, cs) in _presets)
              ActionChip(
                label: Text(name),
                onPressed: _running
                    ? null
                    : () => setState(() {
                          _criteria
                            ..clear()
                            ..addAll(cs);
                        }),
              ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const Text('條件', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton.icon(
                onPressed: _running ? null : _addCriterion,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('加入條件')),
          ]),
          if (_criteria.isEmpty)
            Text('（尚未加入條件）', style: TextStyle(color: dk(const Color(0xFFAAAAAA)))),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (var i = 0; i < _criteria.length; i++)
              InputChip(
                label: Text(_criteria[i].label(_patternNames)),
                onDeleted: _running ? null : () => setState(() => _criteria.removeAt(i)),
              ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            SizedBox(
              width: 80,
              child: TextField(
                controller: _fromCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '起始年', isDense: true),
              ),
            ),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('–')),
            SizedBox(
              width: 80,
              child: TextField(
                controller: _toCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '結束年', isDense: true),
              ),
            ),
            const SizedBox(width: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: '男', label: Text('男')),
                ButtonSegment(value: '女', label: Text('女')),
              ],
              selected: {_gender},
              onSelectionChanged: _running ? null : (v) => setState(() => _gender = v.first),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            FilledButton.icon(
              onPressed: _running ? null : _search,
              icon: const Icon(Icons.manage_search),
              label: const Text('開始反查'),
            ),
            const SizedBox(width: 12),
            if (_running)
              TextButton(
                  onPressed: () => setState(() => _cancel = true), child: const Text('停止')),
          ]),
          if (_running) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
            Text('掃描中…已到 $_progressYear 年', style: const TextStyle(fontSize: 12)),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: dk(Colors.red))),
            ),
          if (r != null) ...[
            const Divider(height: 24),
            Text(
                '找到 ${r.hits.length} 筆${r.truncated ? '（已達上限或已停止，僅列前 ${r.hits.length} 筆；可縮小年份範圍）' : ''}，掃描 ${r.scannedDays} 天',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('時辰以中間時刻排盤；子時含前一日 23 點後（依門派晚子時設定）。點一筆即帶回主畫面排盤。',
                style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
            for (final h in r.hits)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${h.dateText}  ${h.hourText}'),
                subtitle: Text(
                    '農曆 ${h.lunar.year}年${h.lunar.isLeap ? '閏' : ''}${h.lunar.month}月${h.lunar.day}日・$_gender'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  widget.onPick(h, _gender);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ],
      ),
    );
  }
}

class CriterionDialog extends StatefulWidget {
  const CriterionDialog({super.key, required this.patternNames});
  final Map<String, String> patternNames;

  @override
  State<CriterionDialog> createState() => CriterionDialogState();
}

class CriterionDialogState extends State<CriterionDialog> {
  String _type = 'starPalace';
  String _star = '紫微';
  String? _huaStar = '武曲';
  String _palace = '命宮';
  String? _optPalace; // 可不指定宮位的條件
  int _zhi = zw.yin;
  String _hua = '忌';
  String? _pattern;
  String _bureau = _bureaus.first;

  @override
  void initState() {
    super.initState();
    _pattern = widget.patternNames.keys.isEmpty ? null : widget.patternNames.keys.first;
  }

  DropdownButtonFormField<T> _dd<T>(
          String label, T value, List<(T, String)> items, void Function(T?) onChanged) =>
      DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true),
        items: [for (final (v, t) in items) DropdownMenuItem(value: v, child: Text(t))],
        onChanged: (v) => setState(() => onChanged(v)),
      );

  List<(String, String)> get _palaceItems => [for (final p in zw.palaceNames) (p, zw.pn(p))];

  SearchCriterion? _build() => switch (_type) {
        'starPalace' => SearchCriterion(type: _type, star: _star, palace: _palace),
        'starZhi' => SearchCriterion(type: _type, star: _star, zhi: _zhi),
        'hua' => SearchCriterion(type: _type, star: _huaStar, hua: _hua, palace: _optPalace),
        'pattern' => _pattern == null
            ? null
            : SearchCriterion(type: _type, patternId: _pattern, palace: _optPalace),
        'shen' => SearchCriterion(type: _type, palace: _palace),
        'bureau' => SearchCriterion(type: _type, value: _bureau),
        'empty' => SearchCriterion(type: _type, palace: _palace),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final fields = <Widget>[
      _dd<String>('條件類型', _type,
          [for (final e in SearchCriterion.types.entries) (e.key, e.value)], (v) => _type = v!),
      if (_type == 'starPalace' || _type == 'starZhi')
        _dd<String>('星曜', _star, [for (final s in searchStars) (s, s)], (v) => _star = v!),
      if (_type == 'starPalace' || _type == 'shen' || _type == 'empty')
        _dd<String>('宮位', _palace, _palaceItems, (v) => _palace = v!),
      if (_type == 'starZhi')
        _dd<int>('地支', _zhi, [for (var i = 0; i < 12; i++) (i, '${zw.zhiChars[i]}宮')],
            (v) => _zhi = v!),
      if (_type == 'hua') ...[
        _dd<String?>('星曜', _huaStar,
            [(null, '任一星'), for (final s in searchStars) (s, s)], (v) => _huaStar = v),
        _dd<String>('四化', _hua, [for (final h in _huas) (h, '化$h')], (v) => _hua = v!),
      ],
      if (_type == 'pattern')
        _pattern == null
            ? const Text('格局資料尚未載入')
            : _dd<String>('格局', _pattern!,
                [for (final e in widget.patternNames.entries) (e.key, e.value)],
                (v) => _pattern = v),
      if (_type == 'hua' || _type == 'pattern')
        _dd<String?>('所在宮位', _optPalace, [(null, '不限'), ..._palaceItems],
            (v) => _optPalace = v),
      if (_type == 'bureau')
        _dd<String>('五行局', _bureau, [for (final b in _bureaus) (b, b)], (v) => _bureau = v!),
    ];
    return AlertDialog(
      title: const Text('加入條件'),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final f in fields)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: f),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
            onPressed: () {
              final c = _build();
              if (c != null) Navigator.pop(context, c);
            },
            child: const Text('加入')),
      ],
    );
  }
}
