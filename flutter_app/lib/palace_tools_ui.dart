part of 'main.dart';

extension _PalaceTools on _ChartPageState {
  /// 「財帛宮」；命宮本身已帶「宮」不再補
  String _palaceWithGong(int i) {
    final n = zw.pn(_chart!.palaces[i].name);
    return n.endsWith('宮') ? n : '$n宮';
  }

  void _openFlyingTable() {
    _sheet<void>((ctx, _) => FlyingTableView(
          chart: _chart!,
          onPalaceTap: (i) {
            Navigator.pop(ctx);
            _openFlying(i);
          },
        ));
  }

  void _openFlying(int initial) {
    var source = initial;
    _refresh(() {
      _flyingSource = source;
      _flyingHidden = false;
    });
    _sheet<void>((ctx, update) {
      final chart = _chart!;
      final from = flyingFrom(chart, source),
          incoming = flyingInto(chart, source);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('宮干飛星／自化',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        DropdownButton<int>(
            value: source,
            items: [
              for (final p in chart.palaces)
                DropdownMenuItem(
                    value: p.index, child: Text('${zw.pn(p.name)}（${p.gan}${p.zhi}）'))
            ],
            onChanged: (v) {
              _refresh(() => _flyingSource = v!);
              update(() => source = v!);
            }),
        Text('以${zw.pn(chart.palaces[source].name)}宮干起四化；庚干版本：${chart.geng}。'),
        const Divider(),
        const Text('飛出：本宮起的四化', style: TextStyle(fontWeight: FontWeight.bold)),
        for (final m in from)
          ListTile(
              dense: true,
              title:
                  Text('化${m.hua}：${m.star} → ${zw.pn(chart.palaces[m.target].name)}'),
              subtitle: m.self ? const Text('同宮自化') : null,
              onTap: () {
                _refresh(() => _relativeTarget = m.target);
                Navigator.pop(ctx);
              }),
        const Divider(),
        const Text('飛入：哪些宮的四化進入本宮',
            style: TextStyle(fontWeight: FontWeight.bold)),
        for (final m in incoming)
          Text(
              '${zw.pn(chart.palaces[m.source].name)} → ${m.star}化${m.hua}${m.self ? '（自化）' : ''}'),
        const Divider(),
        const Text('向心自化／離心自化', style: TextStyle(fontWeight: FontWeight.bold)),
        const Text('離心（↻）：本宮宮干化本宮星，力量往外洩；向心（向）：對宮宮干化本宮星，力量灌入本宮。',
            style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
        for (final h in selfHuaOf(chart).where((h) => h.palace == source))
          Text('${h.kind}自化${h.hua}：${h.star}'
              '${h.centripetal ? '（${zw.pn(chart.palaces[zw.opposite(source)].name)}宮干化入）' : ''}'),
        if (!selfHuaOf(chart).any((h) => h.palace == source))
          const Text('本宮沒有向心或離心自化。', style: TextStyle(color: Color(0xFFAAAAAA))),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('在盤面顯示自化標記（↻離心、向＝向心）'),
            value: _showSelfHua,
            onChanged: (v) {
              _refresh(() => _showSelfHua = v);
              update(() {});
            }),
        TextButton(
            onPressed: () {
              _refresh(() {
                _flyingSource = null;
                _relativeTarget = null;
                _showSelfHua = false;
              });
              Navigator.pop(ctx);
            },
            child: const Text('清除飛星與自化高亮')),
      ]);
    });
  }

  void _openRelativePalace([String? initial]) {
    var base = initial ?? '父母', target = '疾厄';
    _sheet<void>((ctx, update) {
      final result = zw.relativePalace(_chart!, base, target);
      void select() {
        _refresh(() => _relativeTarget = result.index);
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('轉宮查詢',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const Text('把基準宮當作命宮，再找它的相對宮位。'),
        DropdownButton<String>(
            value: base,
            isExpanded: true,
            items: [
              for (final p in zw.palaceNames)
                DropdownMenuItem(value: p, child: Text('基準：${zw.pn(p)}'))
            ],
            onChanged: (v) => update(() => base = v!)),
        DropdownButton<String>(
            value: target,
            isExpanded: true,
            items: [
              for (final p in zw.palaceNames)
                DropdownMenuItem(value: p, child: Text('相對：${zw.pn(p)}'))
            ],
            onChanged: (v) => update(() => target = v!)),
        Text('${zw.pn(base)}之${zw.pn(target)} → 本命${zw.pn(result.name)}（${result.gan}${result.zhi}）',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        Text('主星：${result.stars.where(zw.mainStars.contains).join('、')}'),
        FilledButton(
            onPressed: () {
              select();
              Navigator.pop(ctx);
            },
            child: const Text('在盤面標示位置')),
        TextButton(
            onPressed: () {
              _refresh(() => _relativeTarget = null);
              Navigator.pop(ctx);
            },
            child: const Text('清除轉宮標示')),
      ]);
    });
  }

  List<InlineSpan> _extraStarMarks(zw.Palace p, String star, double size) {
    final marks = <String>[];
    if (_shownSelfHua) {
      for (final h in selfHuaOf(_chart!)
          .where((h) => h.palace == p.index && h.star == star)) {
        marks.add('${h.centripetal ? '向' : '↻'}${h.hua}');
      }
    }
    if (_shownFlying != null) {
      marks.addAll(flyingFrom(_chart!, _shownFlying!)
          .where((m) => m.star == star)
          .map((m) => '飛${m.hua}'));
    }
    return [
      for (final m in marks)
        TextSpan(
            text: ' $m',
            style: TextStyle(
                fontSize: size,
                color: const Color(0xFF8E44AD),
                fontWeight: FontWeight.bold))
    ];
  }

  /// 宮位面板：來因宮與本宮的向心／離心自化
  List<Widget> _selfHuaAt(zw.Palace p) {
    final chart = _chart!;
    final isLaiyin = laiyinIndex(chart) == p.index;
    final here = selfHuaOf(chart).where((h) => h.palace == p.index).toList();
    if (!isLaiyin && here.isEmpty) return const [];
    const style = TextStyle(fontSize: 12.5, height: 1.6);
    return [
      const Divider(),
      if (isLaiyin) ...[
        Text('來因宮（生年干 ${zw.ganChars[chart.yearGan]} 所在）',
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF8E44AD))),
        Text(zw.PalaceNaming.text(laiyinMeaning[p.name] ?? ''), style: style),
        const SizedBox(height: 4),
      ],
      if (here.isNotEmpty) ...[
        const Text('向心／離心自化',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        for (final h in here)
          Text(
              '${h.kind}自化${h.hua}：${h.star}'
              '${h.centripetal ? '（${zw.pn(chart.palaces[zw.opposite(p.index)].name)}宮干化入，力量灌入本宮）' : '（本宮宮干自化，力量往外洩）'}',
              style: style),
        const SizedBox(height: 4),
      ],
    ];
  }

  Widget _toolsStatus() => Wrap(spacing: 6, children: [
        if (_activeTrace != null)
          InputChip(
              avatar: const Icon(Icons.hub, size: 16, color: Colors.deepOrange),
              label: Text('四化追蹤：${_activeTrace!.mode}（${_activeTrace!.initialPalaceName}出發·共${_activeTrace!.steps.length}步）'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onPressed: () => _openSihuaTrace(_activeTrace!.initialPalace),
              onDeleted: () => _refresh(() {
                    _activeTrace = null;
                    _activeTraceStep = 0;
                  })),
        if (_flyingSource != null)
          InputChip(
              avatar: const Icon(Icons.alt_route, size: 16, color: Colors.deepOrange),
              label: Text(_flyingHidden
                  ? '飛星已隱藏：${_palaceWithGong(_flyingSource!)}（雙擊宮位顯示）'
                  : '飛星：${_palaceWithGong(_flyingSource!)}（再點看解讀・雙擊隱藏）'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () => _refresh(() {
                    _flyingSource = null;
                    _selected = null;
                  })),
        if (_relativeTarget != null)
          Chip(
              label: Text('標示：${zw.pn(_chart!.palaces[_relativeTarget!].name)}'),
              onDeleted: () => _refresh(() => _relativeTarget = null)),
        if (_cardHighlightIndices.isNotEmpty)
          Chip(
              avatar: const Icon(Icons.style, size: 14, color: Colors.deepPurple),
              label: Text('牌卡標示：${_cardHighlightLabel ?? ''}'),
              onDeleted: () => _refresh(() {
                    _cardHighlightIndices = const {};
                    _cardHighlightLabel = null;
                  })),
        if (_showSelfHua)
          Chip(
              avatar: const Icon(Icons.sync, size: 14, color: Colors.purple),
              label: const Text('自化標記中'),
              onDeleted: () => _refresh(() => _showSelfHua = false)),
      ]);
}
