part of 'main.dart';

extension _ComparisonFeatures on _ChartPageState {
  Future<Map<String, dynamic>?> _chooseRecord(
      List<Map<String, dynamic>> records, String title) {
    var query = '';
    return showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
              final found = records
                  .where((r) =>
                      '${recordLabel(r)} ${r['date']} ${r['relationship'] ?? ''}'
                          .toLowerCase()
                          .contains(query.toLowerCase()))
                  .toList();
              return SafeArea(
                  child: SizedBox(
                      height: MediaQuery.sizeOf(ctx).height * .7,
                      child: Column(children: [
                        Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(title,
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold))),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                                decoration:
                                    const InputDecoration(labelText: '搜尋姓名或生日'),
                                onChanged: (v) => update(() => query = v))),
                        if (found.isEmpty)
                          const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('尚未儲存符合的命盤。')),
                        Expanded(
                            child: ListView.builder(
                                itemCount: found.length,
                                itemBuilder: (_, i) => ListTile(
                                    title: Text(recordLabel(found[i])),
                                    subtitle: Text(
                                        '${found[i]['date']} ${found[i]['time']} ${found[i]['gender']}'),
                                    onTap: () =>
                                        Navigator.pop(ctx, found[i])))),
                      ])));
            }));
  }

  Widget _bothCharts(
    zw.Chart other,
    String partnerName, {
    void Function(ex.SynastryDeepResult deep)? onAskAi,
  }) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(),
        Row(children: [
          const Expanded(
            child: Text('雙盤並排（可左右滑動）', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          TextButton.icon(
            key: const ValueKey('syn-open-dual'),
            icon: const Icon(Icons.view_column_outlined, size: 18),
            label: const Text('雙人看盤'),
            onPressed: () => _openDualChart(
                rightChart: other, rightName: partnerName.isEmpty ? '對方的盤' : partnerName),
          ),
        ]),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ComparisonChart(
                  chart: _chart!,
                  name: (_activeRecord['name'] as String? ?? '').isEmpty
                      ? '我的盤'
                      : _activeRecord['name']),
              const SizedBox(width: 12),
              ComparisonChart(
                  chart: other,
                  name: partnerName.isEmpty ? '對方的盤' : partnerName),
            ])),
        const SizedBox(height: 12),
        const Text('反向：我在對方盤中的位置',
            style: TextStyle(fontWeight: FontWeight.bold)),
        Builder(builder: (_) {
          final back = ex.synastry(other, _chart!);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    '我的${back.level}柱 ${back.gan}${back.zhi} → 對方${back.palace}宮${back.palaceStars.isEmpty ? '' : '（${back.palaceStars.join()}）'}'),
                for (final (hua, star, palace) in back.sihua)
                  Text('${back.gan}干化$hua：$star → 對方$palace宮'),
              ]);
        }),
        const SizedBox(height: 12),
        _DeepSynastrySection(
          me: _chart!,
          other: other,
          otherLabel: partnerName.isEmpty ? '對方' : partnerName,
          onAskAi: onAskAi,
        ),
        RelationReportCard(
          me: _chart!,
          other: other,
          otherLabel: partnerName.isEmpty ? '對方' : partnerName,
          settings: _library.settings,
          initialType: _synRelType,
          year: _year ?? _thisLunarYear,
          kbFuture: _kbFuture,
          onTypeChanged: (t) => _synRelType = t,
        ),
      ]);
}

class _DeepSynastrySection extends StatefulWidget {
  const _DeepSynastrySection({
    required this.me,
    required this.other,
    required this.otherLabel,
    this.onAskAi,
  });

  final zw.Chart me;
  final zw.Chart other;
  final String otherLabel;
  final void Function(ex.SynastryDeepResult deep)? onAskAi;

  @override
  State<_DeepSynastrySection> createState() => _DeepSynastrySectionState();
}

class _DeepSynastrySectionState extends State<_DeepSynastrySection> {
  int _year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final deep = ex.synastryDeep(widget.me, widget.other, targetYear: _year);
    final sm = deep.starMatch;
    final ds = deep.decadeSync;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '進階合盤解析（綜合 ${deep.compositeScore} 分）',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: '前一年大限',
                  icon: const Icon(Icons.chevron_left, size: 18),
                  onPressed: () => setState(() => _year--),
                ),
                Text('$_year年', style: const TextStyle(fontSize: 12)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: '下一年大限',
                  icon: const Icon(Icons.chevron_right, size: 18),
                  onPressed: () => setState(() => _year++),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '主星配對：我方 ${sm.meStars.isEmpty ? '空宮' : sm.meStars.join('・')}${sm.meBorrowed ? '(借)' : ''}[${sm.meGroup}] ↔ '
              '${widget.otherLabel} ${sm.otherStars.isEmpty ? '空宮' : sm.otherStars.join('・')}${sm.otherBorrowed ? '(借)' : ''}[${sm.otherGroup}]',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            Text('・${sm.summary}', style: const TextStyle(fontSize: 12, height: 1.5)),
            const SizedBox(height: 6),
            Text('大限同步：${ds.note}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            if (ds.me.crossHits.isNotEmpty)
              Text('・我大限（${ds.me.decadeLabel} ${ds.me.ganZhi}）→ ${ds.me.crossHits.join('、')}',
                  style: const TextStyle(fontSize: 12, height: 1.5)),
            if (ds.other.crossHits.isNotEmpty)
              Text('・對方大限（${ds.other.decadeLabel} ${ds.other.ganZhi}）→ ${ds.other.crossHits.join('、')}',
                  style: const TextStyle(fontSize: 12, height: 1.5)),
            if (deep.aCrossHighlights.isNotEmpty || deep.bCrossHighlights.isNotEmpty) ...[
              const SizedBox(height: 6),
              const Text('宮干交叉飛星重點（含忌沖）：',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              for (final h in [...deep.aCrossHighlights.take(6), ...deep.bCrossHighlights.take(6)])
                Text('・$h', style: const TextStyle(fontSize: 12, height: 1.5)),
            ],
            if (widget.onAskAi != null) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const ValueKey('synastry-ask-ai'),
                icon: const Icon(Icons.smart_toy, size: 18),
                label: const Text('問 AI 合盤（附雙盤與交叉飛星）'),
                onPressed: () => widget.onAskAi!(deep),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
