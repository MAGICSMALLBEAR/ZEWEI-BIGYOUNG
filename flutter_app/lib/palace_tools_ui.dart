part of 'main.dart';

extension _PalaceTools on _ChartPageState {
  void _openFlying(int initial) {
    var source = initial;
    _refresh(() => _flyingSource = source);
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
                    value: p.index, child: Text('${p.name}（${p.gan}${p.zhi}）'))
            ],
            onChanged: (v) {
              _refresh(() => _flyingSource = v!);
              update(() => source = v!);
            }),
        Text('以${chart.palaces[source].name}宮干起四化；庚干版本：${chart.geng}。'),
        const Divider(),
        const Text('飛出：本宮起的四化', style: TextStyle(fontWeight: FontWeight.bold)),
        for (final m in from)
          ListTile(
              dense: true,
              title:
                  Text('化${m.hua}：${m.star} → ${chart.palaces[m.target].name}'),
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
              '${chart.palaces[m.source].name} → ${m.star}化${m.hua}${m.self ? '（自化）' : ''}'),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('在盤面顯示自化標記'),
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
                DropdownMenuItem(value: p, child: Text('基準：$p'))
            ],
            onChanged: (v) => update(() => base = v!)),
        DropdownButton<String>(
            value: target,
            isExpanded: true,
            items: [
              for (final p in zw.palaceNames)
                DropdownMenuItem(value: p, child: Text('相對：$p'))
            ],
            onChanged: (v) => update(() => target = v!)),
        Text('$base之$target → 本命${result.name}（${result.gan}${result.zhi}）',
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
    if (_showSelfHua) {
      marks.addAll(flyingFrom(_chart!, p.index)
          .where((m) => m.self && m.star == star)
          .map((m) => '↻${m.hua}'));
    }
    if (_flyingSource != null) {
      marks.addAll(flyingFrom(_chart!, _flyingSource!)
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
              label: Text('飛星：${_chart!.palaces[_flyingSource!].name}宮（再點宮位看解讀）'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () => _refresh(() {
                    _flyingSource = null;
                    _selected = null;
                  })),
        if (_relativeTarget != null)
          Chip(
              label: Text('標示：${_chart!.palaces[_relativeTarget!].name}'),
              onDeleted: () => _refresh(() => _relativeTarget = null)),
        if (_showSelfHua)
          Chip(
              avatar: const Icon(Icons.sync, size: 14, color: Colors.purple),
              label: const Text('自化標記中'),
              onDeleted: () => _refresh(() => _showSelfHua = false)),
      ]);
}
