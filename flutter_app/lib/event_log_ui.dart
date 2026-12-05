/// 個人事件日誌與年度回顧介面（事件管理 ＋ 12 流月引動與實際事件並列對照）。
library;

import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'event_log.dart';
import 'rule_hits.dart';
import 'ziwei.dart' as zw;

const _outcomes = ['待驗證', '應驗', '部分應驗', '未應驗'];

class EventLogPage extends StatefulWidget {
  const EventLogPage({
    super.key,
    required this.chart,
    required this.ownerKey,
    required this.ownerLabel,
    required this.allEvents,
    required this.initialYear,
    required this.onSaveEvents,
    this.onJumpToPeriod,
    this.onOpenRectify,
    this.initialEventId,
    this.onSchedule,
    this.chartOfProfile,
    this.patterns,
  });

  /// 事件 profile → 命盤（規則命中率「命盤庫全部」用；沒給時只能看這張盤）
  final zw.Chart? Function(String profile)? chartOfProfile;

  /// assets/patterns.json（含自訂格局）；沒給時規則命中率不含格局
  final Map<String, dynamic>? patterns;

  final String? initialEventId;
  final void Function(String id)? onSchedule;
  final zw.Chart chart;
  final String ownerKey;
  final String ownerLabel;
  final List<Map<String, dynamic>> allEvents;
  final int initialYear;
  final Future<void> Function(List<Map<String, dynamic>> nextEvents)
      onSaveEvents;
  final void Function(int year, int? month)? onJumpToPeriod;
  final VoidCallback? onOpenRectify;

  @override
  State<EventLogPage> createState() => _EventLogPageState();
}

class _EventLogPageState extends State<EventLogPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  late List<Map<String, dynamic>> _events;
  late int _reviewYear;
  bool _onlyCurrentOwner = true;
  String _dirFilter = '全部';
  String _search = '';
  bool _ruleAllCharts = false;
  Map<String, dynamic>? _ruleReport;
  String? _ruleReportKey;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _events = [for (final e in widget.allEvents) Map<String, dynamic>.from(e)];
    _reviewYear = widget.initialYear.clamp(widget.chart.birthY, 2600);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final e =
          _events.where((e) => e['id'] == widget.initialEventId).firstOrNull;
      if (mounted && e != null) _editEvent(e);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _persist() async {
    _ruleReport = null;
    await widget.onSaveEvents(_events);
  }

  // ---------------------------------------------------------- 規則命中率（F7 事件回驗閉環）
  Map<String, dynamic> _ruleHits() {
    final all = _ruleAllCharts && widget.chartOfProfile != null;
    final key = '$all|${_events.length}|${identityHashCode(_events)}';
    if (_ruleReport != null && _ruleReportKey == key) return _ruleReport!;
    _ruleReportKey = key;
    return _ruleReport = ruleHitsReport(
      all ? _events : _ownerEvents,
      (p) => p == widget.ownerKey ? widget.chart : widget.chartOfProfile?.call(p),
      patData: widget.patterns,
    );
  }

  static String _pct(Object? x) => x == null ? '—' : '${((x as num) * 100).round()}%';

  Widget _liftChip(Map<String, dynamic> r) {
    final enough = r['enough'] == true;
    final lift = r['lift'] as num?;
    final (text, color) = !enough
        ? ('樣本不足', const Color(0xFF8A8378))
        : lift == null
            ? ('無法比較', const Color(0xFF8A8378))
            : lift >= 1.2
                ? ('比平常高 ×${lift.toStringAsFixed(2)}', const Color(0xFF2E7D32))
                : lift <= 0.8
                    ? ('比平常低 ×${lift.toStringAsFixed(2)}', const Color(0xFFB3261E))
                    : ('和平常差不多', const Color(0xFF6D5D4B));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: dk(color)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: dk(color))),
    );
  }

  String _rateLine(Map<String, dynamic> r) => r['enough'] == true
      ? '說中 ${_pct(r['hitRate'])}（${r['fired']}/${r['applicable']}）・平常年份 ${_pct(r['baseRate'])}'
      : '說中 ${r['fired']}/${r['applicable']} 筆（至少 $ruleMinSample 筆才列比例）';

  Widget _buildRuleHitsTab() {
    final rep = _ruleHits();
    final rules = (rep['rules'] as List).cast<Map<String, dynamic>>();
    final teachers = (rep['teachers'] as List).cast<Map<String, dynamic>>();
    final events = (rep['events'] as List).cast<Map<String, dynamic>>();
    final skipped = (rep['skipped'] as List).cast<Map<String, dynamic>>();
    final byId = {for (final e in events) e['id']: e};
    final muted = TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)), height: 1.5);
    return ListView(
      key: const ValueKey('rule-hits'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        Text('拿事件日誌裡真實發生的事，反查事件那一年各條規則有沒有在事件宮位成立。'
            '「平常年份」是同一宮位在前後 ${rep['window']} 年的成立比例：規則本來就常成立時，說中不代表準；'
            '說中比例明顯高於平常，才表示這條規則對你的命例有參考價值。',
            style: muted),
        if (widget.chartOfProfile != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 8, children: [
              ChoiceChip(
                label: const Text('只看這張盤'),
                selected: !_ruleAllCharts,
                onSelected: (_) => setState(() => _ruleAllCharts = false),
              ),
              ChoiceChip(
                key: const ValueKey('rule-hits-all'),
                label: const Text('命盤庫全部事件'),
                selected: _ruleAllCharts,
                onSelected: (_) => setState(() => _ruleAllCharts = true),
              ),
            ]),
          ),
        const SizedBox(height: 8),
        if (events.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('還沒有可回驗的事件：事件要填年份、事件宮與吉凶。', textAlign: TextAlign.center),
          )
        else ...[
          Text('依老師（${events.length} 筆事件）', style: const TextStyle(fontWeight: FontWeight.w700)),
          for (final t in teachers)
            Card(
              child: ListTile(
                dense: true,
                title: Row(children: [
                  Expanded(child: Text('${t['teacher']}（${t['rules']} 條規則，任一條成立就算）')),
                  _liftChip(t),
                ]),
                subtitle: Text(_rateLine(t)),
              ),
            ),
          const SizedBox(height: 8),
          const Text('各條規則', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final r in rules)
            ExpansionTile(
              key: ValueKey('rule-${r['id']}'),
              tilePadding: EdgeInsets.zero,
              dense: true,
              title: Row(children: [
                Expanded(child: Text('${r['teacher']}・${r['label']}', style: const TextStyle(fontSize: 13))),
                _liftChip(r),
              ]),
              subtitle: Text(_rateLine(r), style: const TextStyle(fontSize: 12)),
              children: [
                if ((r['eventIds'] as List).isEmpty)
                  Text('沒有說中的事件', style: muted)
                else
                  for (final id in r['eventIds'] as List)
                    if (byId[id] case final e?)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                            '・${e['year']}${e['month'] != null ? ' 農曆${e['month']}月' : ''} ${zw.pn(e['palace'] as String)}（${e['direction']}）${e['title']}',
                            style: const TextStyle(fontSize: 12, height: 1.6)),
                      ),
              ],
            ),
        ],
        if (skipped.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
                '略過 ${skipped.length} 筆：${{for (final s in skipped) s['reason']}.join('、')}',
                style: muted),
          ),
        if (widget.patterns == null)
          Text('（這裡沒有載入格局資料，規則只含三代論與流月）', style: muted),
      ],
    );
  }

  Future<void> _editEvent([Map<String, dynamic>? old]) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _EventEditorDialog(
        chart: widget.chart,
        ownerKey: widget.ownerKey,
        defaultYear: _reviewYear,
        initial: old,
      ),
    );
    if (result == null) return;
    setState(() {
      if (old != null) {
        final idx = _events.indexWhere((e) => e['id'] == old['id']);
        if (idx >= 0) {
          _events[idx] = result;
        } else {
          _events.add(result);
        }
      } else {
        _events.add(result);
      }
    });
    await _persist();
  }

  Future<void> _deleteEvent(Map<String, dynamic> ev) async {
    setState(() => _events.removeWhere((e) => e['id'] == ev['id']));
    await _persist();
  }

  Future<void> _setOutcome(Map<String, dynamic> ev, String outcome) async {
    final idx = _events.indexWhere((e) => e['id'] == ev['id']);
    if (idx < 0) return;
    setState(() => _events[idx] = {..._events[idx], 'outcome': outcome});
    await _persist();
  }

  List<Map<String, dynamic>> get _ownerEvents => [
        for (final e in _events)
          if (e['profile'] == widget.ownerKey) e
      ];

  Widget _buildLogTab() {
    final list = filterEvents(
      _events,
      owner: _onlyCurrentOwner ? widget.ownerKey : null,
      direction: _dirFilter == '全部' ? null : _dirFilter,
      query: _search,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              label: Text('僅顯示本盤（${widget.ownerLabel}）'),
              selected: _onlyCurrentOwner,
              onSelected: (v) => setState(() => _onlyCurrentOwner = v),
            ),
            for (final d in const ['全部', '吉', '凶'])
              ChoiceChip(
                label: Text(d),
                selected: _dirFilter == d,
                onSelected: (_) => setState(() => _dirFilter = d),
              ),
            if (widget.onOpenRectify != null)
              ActionChip(
                key: const ValueKey('eventlog-to-rectify'),
                avatar: const Icon(Icons.manage_history, size: 16),
                label: const Text('用事件去定盤'),
                onPressed: widget.onOpenRectify,
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: '搜尋事件標題、宮位或備註…',
            isDense: true,
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '目前沒有符合條件的事件紀錄。\n點右下角「＋ 新增事件」記錄求職升遷、婚戀、購屋、健康等重要節點，年底即可在「年度回顧」對照流月引動與應驗率！',
                style: TextStyle(fontSize: 13, height: 1.5),
              ),
            ),
          )
        else
          for (final e in list) _eventTile(e),
      ],
    );
  }

  Widget _eventTile(Map<String, dynamic> e) {
    final y = e['year'] as int;
    final m = e['month'];
    final dateStr = m is int && m >= 1 && m <= 12 ? '$y 年農曆 $m 月' : '$y 年';
    final dir = e['direction'] as String;
    final outcome = (e['outcome'] ?? '待驗證').toString();
    final isJi = dir == '凶';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isJi
                        ? dk(const Color(0xFFFFEBEE))
                        : dk(const Color(0xFFE8F5E9)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '$dir·${zw.pn(e['palace'] as String)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isJi
                          ? dk(const Color(0xFFC62828))
                          : dk(const Color(0xFF2E7D32)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    e['title'] as String,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: '驗證結果',
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(outcome, style: const TextStyle(fontSize: 11)),
                  ),
                  itemBuilder: (_) => [
                    for (final o in _outcomes)
                      PopupMenuItem(value: o, child: Text(o)),
                  ],
                  onSelected: (o) => _setOutcome(e, o),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(dateStr,
                style: TextStyle(fontSize: 12, color: dk(Colors.grey))),
            if ((e['notes'] ?? '').toString().trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(e['notes'].toString(), style: const TextStyle(fontSize: 13)),
            ],
            const SizedBox(height: 6),
            Wrap(
              children: [
                if (widget.onSchedule != null)
                  TextButton(
                      onPressed: () => widget.onSchedule!(e['id']),
                      child: const Text('安排回驗')),
                if (widget.onJumpToPeriod != null)
                  TextButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 15),
                    label: const Text('排該月盤', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      widget.onJumpToPeriod!(
                          y, m is int && m >= 1 && m <= 12 ? m : null);
                      Navigator.of(context).pop();
                    },
                  ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: '編輯',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _editEvent(e),
                ),
                IconButton(
                  tooltip: '刪除',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () => _deleteEvent(e),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnualReviewTab() {
    final review = buildAnnualReview(widget.chart, _reviewYear, _ownerEvents);
    final yearsWithEvents = {
      for (final e in _ownerEvents)
        if (e['year'] is int) e['year'] as int,
      _reviewYear,
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    final hitPct = review.hitRate == null
        ? '尚無已驗證事件'
        : '${(review.hitRate! * 100).round()}%（${review.hitCount}/${review.verifiedCount}）';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: '前一年',
              icon: const Icon(Icons.chevron_left),
              onPressed: _reviewYear > widget.chart.birthY
                  ? () => setState(() => _reviewYear--)
                  : null,
            ),
            Text('$_reviewYear 年（虛歲 ${review.age}）',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            IconButton(
              tooltip: '後一年',
              icon: const Icon(Icons.chevron_right),
              onPressed: _reviewYear < 2600
                  ? () => setState(() => _reviewYear++)
                  : null,
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final y in yearsWithEvents.take(6))
              ChoiceChip(
                label: Text('$y'),
                selected: _reviewYear == y,
                onSelected: (_) => setState(() => _reviewYear = y),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('年度總覽：流年命宮落【${zw.pn(review.annualMingName)}】',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                    '流年化祿：${zw.pn(review.annualLuPalace)}　｜　流年化忌：${zw.pn(review.annualJiPalace)}',
                    style: const TextStyle(fontSize: 12.5)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text('人工驗證應驗率：$hitPct',
                          style: const TextStyle(fontSize: 12)),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '命盤引動吻合：${review.ruleAlignedCount} 件',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (review.unscheduledEvents.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('全年未指定月份事件',
              style: TextStyle(fontWeight: FontWeight.w700)),
          for (final er in review.unscheduledEvents) _reviewEventChip(er),
        ],
        const SizedBox(height: 12),
        const Text('12 流月引動與實際事件對照',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        for (final row in review.months) _monthReviewCard(row),
      ],
    );
  }

  Widget _reviewEventChip(EventMatchResult er) {
    final e = er.event;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: er.isMatched ? dk(const Color(0xFFE8F5E9)) : dk(const Color(0xFFF5F5F5)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              er.isMatched ? dk(const Color(0xFF81C784)) : dk(const Color(0xFFDDDDDD)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                  '【${e['direction']}·${zw.pn(e['palace'] as String)}】${e['title']}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13)),
              const Spacer(),
              Text((e['outcome'] ?? '待驗證').toString(),
                  style: TextStyle(fontSize: 11, color: dk(Colors.black54))),
            ],
          ),
          if (er.reasons.isNotEmpty)
            Text('✓ ${er.reasons.join('；')}',
                style:
                    TextStyle(fontSize: 11.5, color: dk(const Color(0xFF1B5E20)))),
        ],
      ),
    );
  }

  Widget _monthReviewCard(MonthReviewRow row) {
    final t = row.trigger;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(t.label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(width: 8),
                Text('月命【${zw.pn(t.mingPalaceName)}】',
                    style:
                        TextStyle(fontSize: 12, color: dk(Colors.black54))),
                const Spacer(),
                if (widget.onJumpToPeriod != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () {
                      widget.onJumpToPeriod!(_reviewYear, t.month);
                      Navigator.of(context).pop();
                    },
                    child: const Text('排盤', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            Text(
              '月祿：${t.luStar}（${zw.pn(t.luPalace)}）｜ 月忌：${t.jiStar}（${zw.pn(t.jiPalace)}）',
              style: const TextStyle(fontSize: 12),
            ),
            if (row.events.isNotEmpty) ...[
              for (final er in row.events) _reviewEventChip(er),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('個人事件日誌與年度回顧'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.list_alt), text: '事件日誌'),
            Tab(icon: Icon(Icons.analytics_outlined), text: '年度回顧'),
            Tab(icon: Icon(Icons.fact_check_outlined), text: '規則命中率'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editEvent(),
        icon: const Icon(Icons.add),
        label: const Text('新增事件'),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildLogTab(),
          _buildAnnualReviewTab(),
          _buildRuleHitsTab(),
        ],
      ),
    );
  }
}

class _EventEditorDialog extends StatefulWidget {
  const _EventEditorDialog({
    required this.chart,
    required this.ownerKey,
    required this.defaultYear,
    this.initial,
  });

  final zw.Chart chart;
  final String ownerKey;
  final int defaultYear;
  final Map<String, dynamic>? initial;

  @override
  State<_EventEditorDialog> createState() => _EventEditorDialogState();
}

class _EventEditorDialogState extends State<_EventEditorDialog> {
  late TextEditingController _titleCtrl;
  late TextEditingController _yearCtrl;
  late TextEditingController _notesCtrl;
  String _palace = '官祿';
  String _direction = '吉';
  String _outcome = '待驗證';
  int? _month;

  @override
  void initState() {
    super.initState();
    final old = widget.initial;
    _titleCtrl = TextEditingController(text: old?['title']?.toString() ?? '');
    _yearCtrl =
        TextEditingController(text: '${old?['year'] ?? widget.defaultYear}');
    _notesCtrl = TextEditingController(text: old?['notes']?.toString() ?? '');
    _palace = old?['palace']?.toString() ?? '官祿';
    if (!zw.palaceNames.contains(_palace)) _palace = '官祿';
    _direction = old?['direction']?.toString() ?? '吉';
    _outcome = old?['outcome']?.toString() ?? '待驗證';
    final om = old?['month'];
    _month = (om is int && om >= 1 && om <= 12) ? om : null;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _yearCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '新增個人事件' : '編輯個人事件'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleCtrl,
                decoration:
                    const InputDecoration(labelText: '事件名稱（例：升職加薪、簽約買房）'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _yearCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: '年份'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: _month,
                      decoration: const InputDecoration(labelText: '農曆月份'),
                      items: [
                        const DropdownMenuItem<int?>(
                            value: null, child: Text('不指定月份')),
                        for (var m = 1; m <= 12; m++)
                          DropdownMenuItem<int?>(value: m, child: Text('$m 月')),
                      ],
                      onChanged: (v) => setState(() => _month = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _palace,
                      decoration: const InputDecoration(labelText: '對應宮位'),
                      items: [
                        for (final p in zw.palaceNames)
                          DropdownMenuItem(value: p, child: Text(zw.pn(p))),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _palace = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _direction,
                      decoration: const InputDecoration(labelText: '吉凶方向'),
                      items: const [
                        DropdownMenuItem(value: '吉', child: Text('吉（順遂收穫）')),
                        DropdownMenuItem(value: '凶', child: Text('凶（壓力受阻）')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _direction = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _outcomes.contains(_outcome) ? _outcome : '待驗證',
                decoration: const InputDecoration(labelText: '驗證狀態'),
                items: [
                  for (final o in _outcomes)
                    DropdownMenuItem(value: o, child: Text(o)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _outcome = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '具體細節／備註'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            final title = _titleCtrl.text.trim();
            final year = int.tryParse(_yearCtrl.text.trim());
            if (title.isEmpty || year == null || year < 1600 || year > 2600) {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('請輸入事件名稱與 1600–2600 有效年份')));
              return;
            }
            Navigator.pop(context, {
              'id': widget.initial?['id'] ??
                  'event-${DateTime.now().microsecondsSinceEpoch}',
              'profile': widget.initial?['profile'] ?? widget.ownerKey,
              'title': title,
              'year': year,
              if (_month != null) 'month': _month,
              'palace': _palace,
              'direction': _direction,
              'outcome': _outcome,
              'notes': _notesCtrl.text.trim(),
            });
          },
          child: const Text('儲存'),
        ),
      ],
    );
  }
}
