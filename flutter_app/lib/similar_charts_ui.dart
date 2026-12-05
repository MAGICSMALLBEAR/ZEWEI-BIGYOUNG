/// 相似命盤比對介面：搜尋同命宮主星、同格局或同大限走向的命盤，並交叉對照個人經歷與事件日誌。
library;

import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'patterns.dart' as pt;
import 'similar_charts.dart';
import 'ziwei.dart' as zw;

class SimilarChartsPage extends StatefulWidget {
  const SimilarChartsPage({
    super.key,
    required this.baseChart,
    required this.baseLabel,
    required this.records,
    this.patterns,
    this.events = const [],
    this.excludeIdentity,
    this.onLoadRecord,
  });

  final zw.Chart baseChart;
  final String baseLabel;
  final List<Map<String, dynamic>> records;
  final Map<String, dynamic>? patterns;
  final List<Map<String, dynamic>> events;
  final String? excludeIdentity;
  final ValueChanged<Map<String, dynamic>>? onLoadRecord;

  @override
  State<SimilarChartsPage> createState() => _SimilarChartsPageState();
}

enum _SimilarFilter { all, mainStar, pattern, dayunFlow, withEvents }

class _SimilarChartsPageState extends State<SimilarChartsPage> {
  _SimilarFilter _filter = _SimilarFilter.all;
  String _query = '';
  late List<SimilarChartMatch> _allMatches;

  @override
  void initState() {
    super.initState();
    _allMatches = compareSimilarCharts(
      widget.baseChart,
      widget.records,
      patterns: widget.patterns,
      events: widget.events,
      excludeIdentity: widget.excludeIdentity,
    );
  }

  List<SimilarChartMatch> get _filtered {
    final q = _query.trim().toLowerCase();
    return [
      for (final m in _allMatches)
        if (_matchesFilter(m) && _matchesQuery(m, q)) m,
    ];
  }

  bool _matchesFilter(SimilarChartMatch m) => switch (_filter) {
        _SimilarFilter.all => true,
        _SimilarFilter.mainStar => m.hasMainStarMatch,
        _SimilarFilter.pattern => m.hasPatternMatch,
        _SimilarFilter.dayunFlow => m.sameDayunFlow,
        _SimilarFilter.withEvents => m.events.isNotEmpty,
      };

  bool _matchesQuery(SimilarChartMatch m, String q) {
    if (q.isEmpty) return true;
    final hay = [
      m.label,
      m.mingStars.join(' '),
      m.sharedPatterns.join(' '),
      (m.record['notes'] ?? '').toString(),
      if (m.record['tags'] is List) (m.record['tags'] as List).join(' '),
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final ownMing = widget.baseChart.palaces[widget.baseChart.mingIndex].stars
        .where(zw.mainStars.contains)
        .toList();
    final baseMing = ownMing.isNotEmpty
        ? ownMing
        : zw
            .borrowedStars(widget.baseChart, widget.baseChart.mingIndex)
            .where(zw.mainStars.contains)
            .toList();
    final basePatCount = widget.patterns == null
        ? 0
        : pt.findPatterns(widget.baseChart, widget.patterns!).length;
    final list = _filtered;

    return Scaffold(
      appBar: AppBar(title: const Text('相似命盤比對')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('基準盤：${widget.baseLabel}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(
                          '命宮${zw.zhiChars[widget.baseChart.mingIndex]}（${baseMing.isEmpty ? '空宮' : baseMing.join('、')}）｜'
                          '${widget.baseChart.bureau}｜'
                          '大限${widget.baseChart.dayunDirection == 1 ? '順行' : '逆行'}'
                          '${widget.patterns != null ? '｜命中 $basePatCount 條格局' : ''}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: '搜尋姓名、主星、格局、備註或標籤',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _chip('全部匹配（${_allMatches.length}）', _SimilarFilter.all),
                      _chip('同命宮主星', _SimilarFilter.mainStar),
                      _chip('同格局', _SimilarFilter.pattern),
                      _chip('同大限走向', _SimilarFilter.dayunFlow),
                      _chip('有事件經歷', _SimilarFilter.withEvents),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _allMatches.isEmpty
                            ? '命盤庫中目前找不到結構相似的命盤（先多儲存幾張命盤紀錄即可比對）。'
                            : '此篩選條件下沒有相符命盤。',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _buildCard(context, list[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, _SimilarFilter f) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(text, style: const TextStyle(fontSize: 12)),
          selected: _filter == f,
          onSelected: (_) => setState(() => _filter = f),
        ),
      );

  Widget _buildCard(BuildContext context, SimilarChartMatch m) {
    final notes = (m.record['notes'] ?? '').toString().trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: m.score >= 60
                      ? dk(const Color(0xFF1B5E20))
                      : dk(const Color(0xFF4E342E)),
                  child: Text('${m.score}%',
                      style:
                          TextStyle(color: dk(Colors.white), fontSize: 11)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.label,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w700)),
                      Text(
                        '${m.record['date']} ${m.record['time']}（${m.record['gender']}）｜'
                        '命宮${zw.zhiChars[m.chart.mingIndex]} ${m.mingStars.join('、')}',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final r in m.reasons)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(r, style: const TextStyle(fontSize: 11)),
                  ),
              ],
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('命盤筆記：$notes',
                  style: const TextStyle(fontSize: 12.5, height: 1.35)),
            ],
            if (m.events.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('交叉對照經歷（${m.events.length} 筆事件）：',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    for (final ev in m.events.take(5))
                      Text(
                        '• ${ev['year']}年${ev['month'] != null ? '${ev['month']}月' : ''} '
                        '[${ev['direction'] ?? '吉'}·${zw.pn((ev['palace'] ?? '').toString())}] '
                        '${ev['title']}（${ev['outcome'] ?? '待驗證'}）',
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ),
              ),
            ],
            if (widget.onLoadRecord != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.open_in_new, size: 15),
                  label: const Text('載入此命盤', style: TextStyle(fontSize: 12)),
                  onPressed: () {
                    widget.onLoadRecord!(m.record);
                    Navigator.of(context).pop();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
