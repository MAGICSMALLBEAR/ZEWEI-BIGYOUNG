part of 'main.dart';

extension _RecordStats on _ChartPageState {
  /// 由命盤紀錄排盤（含門派、雙胞胎與出生地真太陽時；出生地無法換算時用原時間）
  zw.Chart? _recordChart(Map<String, dynamic> r) {
    try {
      final d = DateTime.parse(r['date'] as String);
      final t = (r['time'] as String).split(':').map(int.parse).toList();
      final school = r['school'] is Map
          ? zw.School.fromJson(Map<String, dynamic>.from(r['school'] as Map))
          : _school;
      var b = DateTime.utc(d.year, d.month, d.day, t[0], t[1]);
      final place = r['place'] as String? ?? '';
      if (place.isNotEmpty) {
        try {
          b = _effectiveBirth(b, place).$1;
        } catch (_) {}
      }
      return zw.chartFromSolar(b.year, b.month, b.day, b.hour, b.minute, r['gender'] as String,
          school: school, twinOrder: r['twinOrder'] is int ? r['twinOrder'] as int : 1);
    } catch (_) {
      return null;
    }
  }

  void _openRecordStats({String? category, Set<String> tags = const {}}) {
    var cat = category;
    final tagSel = {...tags};
    var dimension = statDimensions.keys.first;
    var byCondition = false;
    final criteria = <SearchCriterion>[];
    String? expanded; // 分布統計中展開名單的值
    final patternNames = {
      for (final p in (_patterns?['patterns'] as List? ?? const []))
        (p as Map)['id'] as String: p['name'] as String,
    };
    final matcher = _patterns == null ? null : pt.PatternMatcher(_patterns!);
    // 排盤一次重複使用
    final charts = <String, zw.Chart?>{
      for (final r in _history) LibraryData.identity(r): _recordChart(r),
    };

    _sheet<void>((ctx, update) {
      final cats = _history
          .map((r) => r['category'] as String? ?? '')
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      final allTags = _allTags;
      final scope = [
        for (final r in _history)
          if ((cat == null || r['category'] == cat) &&
              tagSel.every(tagsOf(r).contains) &&
              charts[LibraryData.identity(r)] != null)
            r
      ];
      zw.Chart chartOf(Map<String, dynamic> r) => charts[LibraryData.identity(r)]!;
      final scopeCharts = [for (final r in scope) chartOf(r)];

      Widget names(List<Map<String, dynamic>> rs) => Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 6),
            child: Wrap(spacing: 4, runSpacing: 2, children: [
              for (final r in rs)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(recordLabel(r), style: const TextStyle(fontSize: 11)),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _applyInput(r);
                  },
                ),
            ]),
          );

      Widget bar(String label, int count, int total, {VoidCallback? onTap, bool open = false}) {
        final ratio = total == 0 ? 0.0 : count / total;
        return InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(
                  width: 96,
                  child: Text(label, style: const TextStyle(fontSize: 12.5), overflow: TextOverflow.ellipsis)),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 12,
                    backgroundColor: dk(const Color(0x14000000)),
                    color: dk(const Color(0xFFB3862C)),
                  ),
                ),
              ),
              SizedBox(
                width: 84,
                child: Text('$count（${(ratio * 100).toStringAsFixed(0)}%）',
                    textAlign: TextAlign.end, style: const TextStyle(fontSize: 12)),
              ),
              if (onTap != null) Icon(open ? Icons.expand_less : Icons.expand_more, size: 16),
            ]),
          ),
        );
      }

      final body = <Widget>[];
      if (!byCondition) {
        final rows = distribution(scopeCharts, dimension);
        final f = statDimensions[dimension]!;
        body.add(DropdownButton<String>(
          value: dimension,
          items: [
            for (final k in statDimensions.keys) DropdownMenuItem(value: k, child: Text(k)),
          ],
          onChanged: (v) => update(() {
            dimension = v!;
            expanded = null;
          }),
        ));
        if (dimension == '命宮主星') {
          body.add(Text('雙主星同宮時兩顆星各計一次，比例加總會超過 100%。',
              style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))));
        }
        for (final row in rows) {
          body.add(bar(row.value, row.count, row.total,
              open: expanded == row.value,
              onTap: () => update(() => expanded = expanded == row.value ? null : row.value)));
          if (expanded == row.value) {
            body.add(names([
              for (final r in scope)
                if (f(chartOf(r)).contains(row.value)) r
            ]));
          }
        }
      } else {
        final hits = [
          for (final r in scope)
            if (criteria.isNotEmpty && matchAll(criteria, chartOf(r), matcher)) r
        ];
        body.addAll([
          Row(children: [
            const Text('條件（全部成立）', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton.icon(
                onPressed: () async {
                  final c = await showDialog<SearchCriterion>(
                      context: ctx, builder: (_) => CriterionDialog(patternNames: patternNames));
                  if (c != null) update(() => criteria.add(c));
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('加入條件')),
          ]),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (var i = 0; i < criteria.length; i++)
              InputChip(
                  label: Text(criteria[i].label(patternNames)),
                  onDeleted: () => update(() => criteria.removeAt(i))),
          ]),
          if (criteria.isEmpty)
            Text('例：「生年四化：任一星化忌坐財帛」，看檔案庫中有幾張盤符合。',
                style: TextStyle(fontSize: 12, color: dk(const Color(0xFFAAAAAA))))
          else ...[
            const SizedBox(height: 8),
            bar('符合', hits.length, scope.length),
            if (hits.isNotEmpty) names(hits),
          ],
        ]);
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('同類盤統計', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text('範圍內 ${scope.length} 張盤（共 ${_history.length} 張）；依各盤出生地與門派排盤',
            style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 2, children: [
          ChoiceChip(
              label: const Text('全部分類'),
              selected: cat == null,
              onSelected: (_) => update(() => cat = null)),
          for (final c in cats)
            ChoiceChip(label: Text(c), selected: cat == c, onSelected: (_) => update(() => cat = c)),
        ]),
        if (allTags.isNotEmpty)
          Wrap(spacing: 6, runSpacing: 2, children: [
            for (final t in allTags)
              FilterChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(t, style: const TextStyle(fontSize: 11)),
                  selected: tagSel.contains(t),
                  onSelected: (on) => update(() => on ? tagSel.add(t) : tagSel.remove(t))),
          ]),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('分布統計')),
            ButtonSegment(value: true, label: Text('條件統計')),
          ],
          selected: {byCondition},
          onSelectionChanged: (v) => update(() => byCondition = v.first),
        ),
        const SizedBox(height: 8),
        if (scope.isEmpty)
          Text('範圍內沒有命盤。', style: TextStyle(color: dk(const Color(0xFFAAAAAA))))
        else
          ...body,
      ]);
    });
  }
}
