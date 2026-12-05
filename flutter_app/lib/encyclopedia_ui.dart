/// 紫微百科與驗證 UI（小百科：古書格局與四張格表／古籍原典閱讀／初識命盤／初探南派北派；統計；學理驗證）
library;

import 'package:material_ui/material_ui.dart';

import 'classical_texts_ui.dart';
import 'encyclopedia.dart';
import 'study_marks.dart';
import 'ziwei.dart' as zw;

class EncyclopediaHubPage extends StatefulWidget {
  const EncyclopediaHubPage({
    super.key,
    required this.encyclopedia,
    this.classicalTexts,
    required this.basePatterns,
    required this.teachers,
    required this.examples,
    required this.records,
    required this.events,
    required this.learning,
    required this.onSaveLearning,
    required this.chart,
    required this.chartOfRecord,
    required this.onLoadInput,
    required this.onFocusPalace,
    this.initialTab = 0,
  });

  final EncyclopediaData encyclopedia;
  final ClassicalTextsLibrary? classicalTexts;
  final Map<String, dynamic> basePatterns;
  final List<Map<String, dynamic>> teachers;
  final List<Map<String, dynamic>> examples;
  final List<Map<String, dynamic>> records;
  final List<Map<String, dynamic>> events;
  final Map<String, dynamic> Function() learning;
  final Future<void> Function() onSaveLearning;
  final zw.Chart? chart;
  final zw.Chart? Function(Map<String, dynamic>) chartOfRecord;
  final void Function(Map<String, dynamic>) onLoadInput;
  final void Function(int) onFocusPalace;
  final int initialTab;

  @override
  State<EncyclopediaHubPage> createState() => _EncyclopediaHubPageState();
}

class _EncyclopediaHubPageState extends State<EncyclopediaHubPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 2),
  );
  late final List<SampleChart> _exampleSamples =
      examplesFromJson(widget.examples, widget.chart?.school ?? const zw.School());
  late final List<SampleChart> _recordSamples =
      recordsToSamples(widget.records, widget.chartOfRecord);
  late bool _useRecords = _recordSamples.isNotEmpty;
  String? _expandedStatId;
  late String _verifyPatternId = widget.encyclopedia.patterns.first.id;
  late final TextEditingController _noteCtrl = TextEditingController();
  String _noteLoadedFor = '';

  List<SampleChart> get _samples => _useRecords ? _recordSamples : _exampleSamples;

  @override
  void dispose() {
    _tabs.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _syncNoteController(String patternId) {
    if (_noteLoadedFor == patternId) return;
    _noteLoadedFor = patternId;
    final saved = readTheoryNote(widget.learning(), patternId);
    _noteCtrl.text = (saved?['note'] as String?) ?? '';
  }

  void _loadSampleChart(SampleChart s) {
    Navigator.of(context).pop();
    if (s.record != null) {
      widget.onLoadInput(s.record!);
    } else if (s.example != null) {
      final dt = s.example!['dt'] as List;
      widget.onLoadInput({
        'date':
            '${dt[0]}-${(dt[1] as num).toInt().toString().padLeft(2, '0')}-${(dt[2] as num).toInt().toString().padLeft(2, '0')}',
        'time':
            '${(dt[3] as num).toInt().toString().padLeft(2, '0')}:${(dt[4] as num).toInt().toString().padLeft(2, '0')}',
        'gender': s.example!['gender'] ?? '男',
        'place': '',
      });
    }
  }

  void _openClassics({String? initialPatternId, String? initialChapterId}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClassicalPatternsPage(
          encyclopedia: widget.encyclopedia,
          classicalTexts: widget.classicalTexts,
          basePatterns: widget.basePatterns,
          teachers: widget.teachers,
          learning: widget.learning,
          onSaveLearning: widget.onSaveLearning,
          chart: widget.chart,
          initialPatternId: initialPatternId,
          initialChapterId: initialChapterId,
          onFocusPalace: (idx) {
            widget.onFocusPalace(idx);
            Navigator.of(context).popUntil((r) => r.isFirst);
          },
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openClassicalTexts({String? initialParagraphId}) {
    final lib = widget.classicalTexts;
    if (lib == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClassicalTextsPage(
          library: lib,
          encyclopedia: widget.encyclopedia,
          initialParagraphId: initialParagraphId,
          onOpenPattern: (pid) => _openClassics(initialPatternId: pid),
        ),
      ),
    );
  }

  void _openDingZaSheet(List<DingZaHit> hits) {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        builder: (ctx, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(16),
          children: [
            const Text('本盤〈定雜局〉運限格（大限／流年）',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              '《紫微斗數全書》卷一〈定雜局〉共 8 條皆論大限與流年行運吉凶，不混入本命格局評分；點擊大限項目可跳至該限對應宮位。',
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            if (hits.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('本盤各大限及流年暫無觸發〈定雜局〉條目。'),
                ),
              )
            else
              for (final h in hits)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '#${h.no} ${h.name}（${h.unit} ${h.startAge ?? ''}–${h.endAge ?? ''} 歲・${h.palaceName ?? ''}）',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: Text(
                      '原注：${h.note}'
                      '${h.detail.isNotEmpty ? '\n${h.detail}' : ''}'
                      '\n判定性質：${h.status == 'disputed' ? '古注分歧（採通用現代運算定義）' : '可演繹'}',
                    ),
                    trailing: h.palaceIndex == null
                        ? null
                        : TextButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              widget.onFocusPalace(h.palaceIndex!);
                              Navigator.of(context).popUntil((r) => r.isFirst);
                            },
                            child: const Text('跳至宮位'),
                          ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  void _openIntroPreview() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _IntroPreviewPage(
          onOpenSouthNorth: _openSouthNorth,
        ),
      ),
    );
  }

  void _openSouthNorth() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SouthNorthGuidePage(
          encyclopedia: widget.encyclopedia,
          basePatterns: widget.basePatterns,
          chart: widget.chart,
          onOpenChapter: (chId) {
            Navigator.of(context).pop();
            _openClassics(initialChapterId: chId);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentHits = widget.chart == null
        ? const <ClassicalMatchHit>[]
        : matchClassicalPatterns(widget.chart!, widget.encyclopedia, widget.basePatterns,
            includeBorrowed: true);
    final marksCount = allClassicMarks(widget.learning(), widget.encyclopedia).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('紫微百科與驗證'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: '小百科'),
            Tab(text: '統計'),
            Tab(text: '學理驗證'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildEncyclopediaTab(currentHits.length, marksCount),
          _buildStatsTab(),
          _buildVerifyTab(),
        ],
      ),
    );
  }

  Widget _buildEncyclopediaTab(int hitCount, int marksCount) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: cs.primaryContainer.withValues(alpha: 0.32),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openClassics(),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.menu_book_outlined),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('紫微斗數—古書格局',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                      Icon(Icons.chevron_right),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.encyclopedia.patterns.length} 格・古書原文與白話，名家怎麼看'
                    '${hitCount > 0 ? '｜本盤命中 $hitCount 格' : ''}'
                    '${marksCount > 0 ? '｜已劃線 $marksCount 筆' : ''}',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final sample in const [
                        ('ri_yue_fan_bei', '日月反背'),
                        ('ma_tou_dai_jian', '馬頭帶箭'),
                        ('shi_zhong_yin_yu', '石中隱玉'),
                      ])
                        ActionChip(
                          label: Text(sample.$2),
                          onPressed: () => _openClassics(initialPatternId: sample.$1),
                        ),
                      ActionChip(
                        label: Text('+${(widget.encyclopedia.patterns.length - 3).clamp(0, 999)} 格'),
                        onPressed: () => _openClassics(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.classicalTexts != null) ...[
          const SizedBox(height: 12),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openClassicalTexts(),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.library_books_outlined),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text('古籍原典閱讀',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                        Icon(Icons.chevron_right),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '《紫微斗數全書》・《骨髓賦》・《紫微斗數全集》共 ${widget.classicalTexts!.totalParagraphs} 段・跨書檢索與格局雙向溯源',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (widget.chart != null) ...[
          const SizedBox(height: 12),
          Builder(builder: (_) {
            final dzHits = detectDingZa(widget.chart!);
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openDingZaSheet(dzHits),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.timeline_outlined),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text('本盤〈定雜局〉運限格（大限／流年）',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                          Chip(
                            label: Text('命中 ${dzHits.length} 條'),
                            visualDensity: VisualDensity.compact,
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '《全書》卷一〈定雜局〉8 條行運格獨立判定，不混入本命格清單',
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
        const SizedBox(height: 12),
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _openIntroPreview,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.grid_view_outlined),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('紫微斗數—初識命盤',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                      Icon(Icons.chevron_right),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('8 段・排盤原理與結構摘要（第二階段將補齊互動教具）',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final sec in introSections) Chip(label: Text(sec.title)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _openSouthNorth,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.compare_arrows),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('紫微斗數—初探南派・北派',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                      Icon(Icons.chevron_right),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('4 段・兩大系統、同一張盤、派別地圖、共同古籍',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  const Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Chip(label: Text('兩大系統')),
                      Chip(label: Text('同一張盤')),
                      Chip(label: Text('派別地圖')),
                      Chip(label: Text('共同古籍')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sampleSourceRow() => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          ChoiceChip(
            label: Text('我的命盤庫（${_recordSamples.length}）'),
            selected: _useRecords,
            onSelected: (_) => setState(() {
              _useRecords = true;
              _expandedStatId = null;
            }),
          ),
          ChoiceChip(
            label: Text('講義 60 範例盤（${_exampleSamples.length}）'),
            selected: !_useRecords,
            onSelected: (_) => setState(() {
              _useRecords = false;
              _expandedStatId = null;
            }),
          ),
        ],
      );

  Widget _buildStatsTab() {
    final samples = _samples;
    final rows = patternFrequencyStats(samples, widget.encyclopedia, widget.basePatterns);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _sampleSourceRow(),
        const SizedBox(height: 8),
        Text('${widget.encyclopedia.patterns.length} 古書格局出現排行（樣本共 ${samples.length} 張）',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 8),
        if (samples.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('目前命盤庫尚無資料，可先切換到「講義 60 範例盤」檢視統計分布。'),
          )
        else
          for (final r in rows) ...[
            InkWell(
              onTap: () => setState(() {
                _expandedStatId = _expandedStatId == r.pattern.id ? null : r.pattern.id;
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 112,
                      child: Text('${r.pattern.name} (${r.pattern.kind})',
                          style: const TextStyle(fontSize: 12.5),
                          overflow: TextOverflow.ellipsis),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(value: r.ratio, minHeight: 11),
                      ),
                    ),
                    SizedBox(
                      width: 82,
                      child: Text(
                        '${r.count}/${r.total} (${(r.ratio * 100).toStringAsFixed(0)}%)',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expandedStatId == r.pattern.id && r.matchedSamples.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final s in r.matchedSamples.take(20))
                      ActionChip(
                        label: Text(s.title, style: const TextStyle(fontSize: 11.5)),
                        onPressed: () => _loadSampleChart(s),
                      ),
                  ],
                ),
              ),
          ],
      ],
    );
  }

  Widget _buildVerifyTab() {
    final target = widget.encyclopedia.byId(_verifyPatternId) ?? widget.encyclopedia.patterns.first;
    _syncNoteController(target.id);
    final vr = verifyClassicalPattern(
      target,
      _samples,
      widget.encyclopedia,
      widget.basePatterns,
      widget.events,
    );
    final saved = readTheoryNote(widget.learning(), target.id);
    final verdict = (saved?['verdict'] as String?) ?? theoryVerdicts.first;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _sampleSourceRow(),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: target.id,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: '選擇要驗證的古書格局',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: [
            for (final cp in widget.encyclopedia.patterns)
              DropdownMenuItem(
                value: cp.id,
                child: Text('${cp.index}. ${cp.name}（${cp.kind}）'),
              ),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() {
              _verifyPatternId = v;
              _noteLoadedFor = '';
            });
          },
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${target.name}・命中 ${vr.matchedCount}／${vr.totalSamples}（${(vr.rate * 100).toStringAsFixed(1)}%）',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text('成格條件：${target.condition}', style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('學理驗證結論（存入學習紀錄）',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in theoryVerdicts)
                      ChoiceChip(
                        label: Text(v),
                        selected: verdict == v,
                        onSelected: (_) async {
                          widget.learning()[theoryNoteKey(target.id)] =
                              buildTheoryNoteValue(target.id, v, _noteCtrl.text);
                          await widget.onSaveLearning();
                          if (mounted) setState(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '實證心得與例外補充',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () async {
                      widget.learning()[theoryNoteKey(target.id)] =
                          buildTheoryNoteValue(target.id, verdict, _noteCtrl.text);
                      await widget.onSaveLearning();
                      if (mounted) setState(() {});
                    },
                    child: const Text('儲存驗證結論'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text('命中命盤（${vr.matchedCount}）',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (vr.matches.isEmpty)
          const Text('目前樣本中尚無符合此格的命盤。')
        else
          for (final m in vr.matches)
            Card(
              child: ListTile(
                title: Text(m.sample.title),
                subtitle: Text(
                  '${m.sample.subtitle}\n落點：${m.palaces.join('、')}'
                  '${m.events.isNotEmpty ? '\n事件：${m.events.map((e) => '${e['year']} ${e['title']}').join('；')}' : ''}',
                ),
                isThreeLine: m.events.isNotEmpty,
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _loadSampleChart(m.sample),
              ),
            ),
      ],
    );
  }
}

class ClassicalPatternsPage extends StatefulWidget {
  const ClassicalPatternsPage({
    super.key,
    required this.encyclopedia,
    this.classicalTexts,
    required this.basePatterns,
    required this.teachers,
    required this.learning,
    required this.onSaveLearning,
    required this.chart,
    required this.onFocusPalace,
    this.initialPatternId,
    this.initialChapterId,
  });

  final EncyclopediaData encyclopedia;
  final ClassicalTextsLibrary? classicalTexts;
  final Map<String, dynamic> basePatterns;
  final List<Map<String, dynamic>> teachers;
  final Map<String, dynamic> Function() learning;
  final Future<void> Function() onSaveLearning;
  final zw.Chart? chart;
  final void Function(int) onFocusPalace;
  final String? initialPatternId;
  final String? initialChapterId;

  @override
  State<ClassicalPatternsPage> createState() => _ClassicalPatternsPageState();
}

class _ClassicalPatternsPageState extends State<ClassicalPatternsPage> {
  String _query = '';
  String _groupMode = 'book';
  late String _activeKey = widget.initialChapterId ?? widget.encyclopedia.chapters.first.id;
  late final Map<String, ClassicalMatchHit> _hitsById = widget.chart == null
      ? const {}
      : {
          for (final h in matchClassicalPatterns(
              widget.chart!, widget.encyclopedia, widget.basePatterns,
              includeBorrowed: true))
            h.pattern.id: h,
        };

  @override
  void initState() {
    super.initState();
    if (widget.initialPatternId != null) {
      final p = widget.encyclopedia.byId(widget.initialPatternId!);
      if (p != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openDetail(p);
        });
      }
    }
  }

  void _openDetail(ClassicalPattern p) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PatternDetailPage(
          pattern: p,
          chapter: widget.encyclopedia.chapterOf(p.chapter),
          encyclopedia: widget.encyclopedia,
          classicalTexts: widget.classicalTexts,
          hit: _hitsById[p.id],
          teachers: widget.teachers,
          learning: widget.learning,
          onSaveLearning: widget.onSaveLearning,
          onFocusPalace: widget.onFocusPalace,
          onOpenPattern: (pid) {
            final target = widget.encyclopedia.byId(pid);
            if (target != null && mounted) {
              _openDetail(target);
            }
          },
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openMyMarks() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final marks = allClassicMarks(widget.learning(), widget.encyclopedia);
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.7,
            builder: (_, ctrl) => ListView(
              controller: ctrl,
              padding: const EdgeInsets.all(16),
              children: [
                Text('古書格局・我的劃線（${marks.length}）',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (marks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('尚未新增任何古書格局劃線或筆記。'),
                  )
                else
                  for (final m in marks)
                    Card(
                      child: ListTile(
                        title: Text(m.pattern?.name ?? '第 ${m.entry.value['page']} 格'),
                        subtitle: Text(m.entry.value['kind'] == 'bookmark'
                            ? '書籤：${m.entry.value['note'] ?? ''}'
                            : '${m.entry.value['quote']}${m.entry.value['note'] == null ? '' : '\n${m.entry.value['note']}'}'),
                        trailing: IconButton(
                          tooltip: '刪除',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            widget.learning()[m.entry.key] = StudyMarks.removed(m.entry.value);
                            await widget.onSaveLearning();
                            update(() {});
                            if (mounted) setState(() {});
                          },
                        ),
                        onTap: m.pattern == null
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _openDetail(m.pattern!);
                              },
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = switch (_groupMode) {
      'star' => widget.encyclopedia.groupByStar(_query),
      'table' => widget.encyclopedia.groupByClassicTable(_query),
      _ => widget.encyclopedia.groupByChapter(_query),
    };
    final marks = allClassicMarks(widget.learning(), widget.encyclopedia);
    final markedPages = {for (final m in marks) (m.entry.value['page'] as num).toInt()};
    final visibleGroups = _query.trim().isNotEmpty
        ? groups
        : groups.where((g) => g.key == _activeKey).toList();
    final showGroups = visibleGroups.isEmpty ? groups : visibleGroups;

    return Scaffold(
      appBar: AppBar(title: const Text('紫微斗數—古書格局')),
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 720;
        final navList = [
          for (final g in groups)
            ListTile(
              dense: true,
              selected: g.key == _activeKey,
              title: Text(g.shortLabel, style: const TextStyle(fontSize: 13)),
              trailing: Text('${g.patterns.length}', style: const TextStyle(fontSize: 11)),
              onTap: () => setState(() => _activeKey = g.key),
            ),
        ];

        final content = Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: TextField(
                decoration: InputDecoration(
                  hintText: '搜尋 ${widget.encyclopedia.patterns.length} 格',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('古書'),
                    selected: _groupMode == 'book',
                    onSelected: (_) => setState(() {
                      _groupMode = 'book';
                      _activeKey = widget.encyclopedia.chapters.first.id;
                    }),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('主星'),
                    selected: _groupMode == 'star',
                    onSelected: (_) => setState(() {
                      _groupMode = 'star';
                      final gs = widget.encyclopedia.groupByStar();
                      _activeKey = gs.isNotEmpty ? gs.first.key : '';
                    }),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('四張格表'),
                    selected: _groupMode == 'table',
                    onSelected: (_) => setState(() {
                      _groupMode = 'table';
                      final gs = widget.encyclopedia.groupByClassicTable();
                      _activeKey = gs.isNotEmpty ? gs.first.key : '';
                    }),
                  ),
                  const Spacer(),
                  ActionChip(
                    avatar: const Icon(Icons.highlight_outlined, size: 16),
                    label: Text('我的劃線 (${marks.length})'),
                    onPressed: _openMyMarks,
                  ),
                ],
              ),
            ),
            if (!wide)
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final g in groups)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('${g.shortLabel} ${g.patterns.length}'),
                          selected: g.key == _activeKey,
                          onSelected: (_) => setState(() => _activeKey = g.key),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final g in showGroups) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(g.label,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          ),
                          Text('${g.patterns.length} 格', style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cp in g.patterns)
                          _patternButton(
                            cp,
                            hit: _hitsById[cp.id],
                            hasMark: markedPages.contains(cp.index),
                            width: wide ? 176 : 156,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ],
        );

        if (!wide) return content;
        return Row(
          children: [
            SizedBox(
              width: 170,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: navList,
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ],
        );
      }),
    );
  }

  String? _statusBadge(ClassicalPattern cp) {
    final ct = cp.classicTable;
    if (ct == null) return null;
    if (ct.strictStatus == 'unreachable') return '幾何無解';
    if (ct.unit == '運限') return '運限格';
    if (ct.strictStatus == 'disputed') return '古注分歧';
    return null;
  }

  Widget _patternButton(
    ClassicalPattern cp, {
    ClassicalMatchHit? hit,
    required bool hasMark,
    required double width,
  }) {
    final cs = Theme.of(context).colorScheme;
    final badge = _statusBadge(cp);
    return SizedBox(
      width: width,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: hit != null ? cs.primaryContainer.withValues(alpha: 0.28) : null,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () => _openDetail(cp),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (hasMark) ...[
              const Icon(Icons.circle, size: 8, color: Color(0xFFD4A017)),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                badge == null ? cp.name : '${cp.name}・$badge',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (hit != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.star, size: 13, color: Color(0xFFB3862C)),
            ],
          ],
        ),
      ),
    );
  }
}

class _PatternDetailPage extends StatefulWidget {
  const _PatternDetailPage({
    required this.pattern,
    required this.chapter,
    this.encyclopedia,
    this.classicalTexts,
    required this.hit,
    required this.teachers,
    required this.learning,
    required this.onSaveLearning,
    required this.onFocusPalace,
    this.onOpenPattern,
  });

  final ClassicalPattern pattern;
  final ClassicalChapter? chapter;
  final EncyclopediaData? encyclopedia;
  final ClassicalTextsLibrary? classicalTexts;
  final ClassicalMatchHit? hit;
  final List<Map<String, dynamic>> teachers;
  final Map<String, dynamic> Function() learning;
  final Future<void> Function() onSaveLearning;
  final void Function(int) onFocusPalace;
  final void Function(String patternId)? onOpenPattern;

  @override
  State<_PatternDetailPage> createState() => _PatternDetailPageState();
}

class _PatternDetailPageState extends State<_PatternDetailPage> {
  Future<void> _addHighlight() async {
    final cp = widget.pattern;
    final fullTxt = patternFullText(cp);
    var quote = cp.original;
    var note = '';
    var color = 'yellow';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, upd) => AlertDialog(
          title: const Text('新增劃線／筆記'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 6,
                children: [
                  for (final seg in [
                    ('原文', cp.original),
                    ('白話', cp.plain),
                    ('條件', cp.condition),
                  ])
                    ChoiceChip(
                      label: Text(seg.$1),
                      selected: quote == seg.$2,
                      onSelected: (_) => upd(() => quote = seg.$2),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final c in StudyMarks.colors)
                    ChoiceChip(
                      label: Text(StudyMarks.colorNames[c] ?? c),
                      selected: color == c,
                      onSelected: (_) => upd(() => color = c),
                    ),
                ],
              ),
              TextField(
                decoration: const InputDecoration(labelText: '筆記（選填）'),
                maxLines: 2,
                onChanged: (v) => note = v,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('儲存')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final e = StudyMarks.highlight(fullTxt, classicBookKey, cp.index, quote, 0, color, note);
    widget.learning()[e.key] = e.value;
    await widget.onSaveLearning();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cp = widget.pattern;
    final marks = classicMarksFor(widget.learning(), cp.index);
    final teacherLinks = linkTeacherEntries(cp, widget.teachers);

    return Scaffold(
      appBar: AppBar(
        title: Text(cp.name),
        actions: [
          IconButton(
            tooltip: '加入或移除書籤',
            icon: Icon(marks.any((m) => m.key == StudyMarks.bookmarkKey(classicBookKey, cp.index))
                ? Icons.bookmark
                : Icons.bookmark_border),
            onPressed: () async {
              final bk = StudyMarks.bookmarkKey(classicBookKey, cp.index);
              final cur = widget.learning()[bk];
              if (cur is Map && cur['deleted'] != true) {
                widget.learning()[bk] = StudyMarks.removed(cur);
              } else {
                final bm = StudyMarks.bookmark(classicBookKey, cp.index, cp.name);
                widget.learning()[bm.key] = bm.value;
              }
              await widget.onSaveLearning();
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(label: Text(widget.chapter?.title ?? cp.chapter)),
              Chip(label: Text('格局性質：${cp.kind}')),
              for (final s in cp.stars) Chip(label: Text(s)),
            ],
          ),
          if (widget.hit != null) ...[
            const SizedBox(height: 10),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35),
              child: ListTile(
                leading: const Icon(Icons.star, color: Color(0xFFB3862C)),
                title: Text('本盤命中於：${widget.hit!.palaceNames.join('、')}'),
                trailing: TextButton(
                  onPressed: () => widget.onFocusPalace(widget.hit!.palaceIndices.first),
                  child: const Text('跳至命盤該宮'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          _sectionCard('古書原文', cp.original),
          _sectionCard('白話翻譯', cp.plain),
          _sectionCard('成格條件', cp.condition),
          _sectionCard('名家怎麼看', cp.mastersView),
          if (cp.classicTable != null) _classicTableCard(context, cp.classicTable!),
          if (cp.sourceRef != null && widget.classicalTexts != null) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('查看古籍原文出處'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ClassicalTextsPage(
                      library: widget.classicalTexts!,
                      encyclopedia: widget.encyclopedia,
                      initialParagraphId: cp.sourceRef,
                      onOpenPattern: widget.onOpenPattern,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('個人劃線與筆記',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      TextButton(
                        onPressed: _addHighlight,
                        child: const Text('＋新增劃線'),
                      ),
                    ],
                  ),
                  if (marks.isEmpty)
                    const Text('尚未建立劃線。')
                  else
                    for (final m in marks)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(m.value['kind'] == 'bookmark'
                            ? '🔖 ${m.value['note'] ?? cp.name}'
                            : '${m.value['quote']}'),
                        subtitle: m.value['note'] != null && m.value['kind'] != 'bookmark'
                            ? Text('${m.value['note']}')
                            : null,
                        trailing: IconButton(
                          tooltip: '刪除',
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async {
                            widget.learning()[m.key] = StudyMarks.removed(m.value);
                            await widget.onSaveLearning();
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                ],
              ),
            ),
          ),
          if (teacherLinks.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('三位老師教材延伸',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final t in teacherLinks)
              Card(
                child: ListTile(
                  title: Text('${t['teacher']}・${t['title']}'),
                  subtitle: Text((t['text'] as List? ?? const []).join(' ')),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _classicTableCard(BuildContext context, ClassicTableMeta ct) {
    final cs = Theme.of(context).colorScheme;
    final statusLabel = switch (ct.strictStatus) {
      'unreachable' => '幾何無解',
      'disputed' => '古注分歧',
      _ => '可演繹',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: ct.strictStatus == 'unreachable'
          ? cs.errorContainer.withValues(alpha: 0.25)
          : cs.surfaceContainerHighest.withValues(alpha: 0.4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '《全書》卷一〈${ct.table}〉第 ${ct.no} 格（${ct.unit}・$statusLabel）',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (ct.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('卷一原注：${ct.note}', style: const TextStyle(height: 1.45)),
            ],
            if (ct.geometryWhy != null && ct.geometryWhy!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '數理幾何驗證：${ct.geometryWhy}',
                style: TextStyle(fontSize: 12.5, height: 1.45, color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(String title, String body) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(body, style: const TextStyle(height: 1.5)),
            ],
          ),
        ),
      );
}

class _IntroPreviewPage extends StatelessWidget {
  const _IntroPreviewPage({required this.onOpenSouthNorth});
  final VoidCallback onOpenSouthNorth;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('紫微斗數—初識命盤')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                title: const Text('紫微斗數—初探南派・北派'),
                subtitle: const Text('理解星情格局與四化飛星兩大系統'),
                trailing: const Icon(Icons.chevron_right),
                onTap: onOpenSouthNorth,
              ),
            ),
            const SizedBox(height: 10),
            for (final s in introSections)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${s.title}　${s.subtitle}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(s.coreFormula, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(s.previewNote, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
}

class SouthNorthGuidePage extends StatefulWidget {
  const SouthNorthGuidePage({
    super.key,
    required this.encyclopedia,
    required this.basePatterns,
    required this.chart,
    required this.onOpenChapter,
  });

  final EncyclopediaData encyclopedia;
  final Map<String, dynamic> basePatterns;
  final zw.Chart? chart;
  final void Function(String chapterId) onOpenChapter;

  @override
  State<SouthNorthGuidePage> createState() => _SouthNorthGuidePageState();
}

class _SouthNorthGuidePageState extends State<SouthNorthGuidePage> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    final sample = widget.chart ?? zw.chartFromSolar(1990, 5, 15, 10, 0, '男');
    final snap = analyzeSouthNorth(sample, widget.encyclopedia, widget.basePatterns);
    const navTitles = ['兩大系統', '同一張盤', '派別地圖', '共同古籍'];

    Widget bodySection() {
      switch (_section) {
        case 1:
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('分析命盤：${snap.chartSummary}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('南派（三合・星情格局）',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(snap.mingBrightnessSummary),
                      Text(snap.shenInfo),
                      Text('三方：${snap.sanfangSummary}'),
                      const SizedBox(height: 6),
                      Text(
                          '古書格局：${snap.matchedClassics.isEmpty ? '以星情結構判讀' : snap.matchedClassics.map((e) => e.pattern.name).join('、')}'),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('北派（來因・四化・飛宮）',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text('來因宮：${snap.laiyinPalace}'),
                      Text(snap.laiyinDetailText),
                      const SizedBox(height: 6),
                      for (final row in snap.natalHuaRows) Text('・$row'),
                      const SizedBox(height: 6),
                      if (snap.selfHuaRows.isNotEmpty) ...[
                        const Text('全盤自化：', style: TextStyle(fontWeight: FontWeight.w600)),
                        for (final sh in snap.selfHuaRows) Text('・$sh'),
                      ],
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text('合參筆記：${snap.synthesisComment}'),
                ),
              ),
            ],
          );
        case 2:
          return Column(
            children: [
              for (final item in southNorthSchoolMap)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text('${item.group}｜${item.name}'),
                    subtitle: Text('${item.focus}\n${item.notes}'),
                    isThreeLine: true,
                  ),
                ),
            ],
          );
        case 3:
          return Column(
            children: [
              for (final bk in commonClassicBooks)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(bk.title),
                    subtitle: Text('${bk.era}｜${bk.desc}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => widget.onOpenChapter(bk.chapterId),
                  ),
                ),
            ],
          );
        default:
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(1.2),
                      1: FlexColumnWidth(2),
                      2: FlexColumnWidth(2),
                    },
                    border: TableBorder.symmetric(inside: BorderSide(color: Theme.of(context).dividerColor)),
                    children: [
                      const TableRow(children: [
                        Padding(padding: EdgeInsets.all(6), child: Text('比較項', style: TextStyle(fontWeight: FontWeight.w700))),
                        Padding(padding: EdgeInsets.all(6), child: Text('南派（三合派）', style: TextStyle(fontWeight: FontWeight.w700))),
                        Padding(padding: EdgeInsets.all(6), child: Text('北派（四化・飛星派）', style: TextStyle(fontWeight: FontWeight.w700))),
                      ]),
                      for (final r in southNorthSystemTable)
                        TableRow(children: [
                          Padding(padding: const EdgeInsets.all(6), child: Text(r.aspect, style: const TextStyle(fontWeight: FontWeight.w600))),
                          Padding(padding: const EdgeInsets.all(6), child: Text(r.south)),
                          Padding(padding: const EdgeInsets.all(6), child: Text(r.north)),
                        ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final d in southNorthDetailCompare)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(d.$2, style: const TextStyle(height: 1.5)),
                      ],
                    ),
                  ),
                ),
            ],
          );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('紫微斗數—初探南派・北派')),
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 720;
        if (wide) {
          return Row(
            children: [
              SizedBox(
                width: 170,
                child: ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    for (var i = 0; i < navTitles.length; i++)
                      ListTile(
                        dense: true,
                        selected: _section == i,
                        title: Text(navTitles[i]),
                        onTap: () => setState(() => _section = i),
                      ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: bodySection(),
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  for (var i = 0; i < navTitles.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(navTitles[i]),
                        selected: _section == i,
                        onSelected: (_) => setState(() => _section = i),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: bodySection(),
              ),
            ),
          ],
        );
      }),
    );
  }
}
