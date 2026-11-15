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
      final layers = _layers;
      final periodMarks = periodFlyingFrom(chart, source, layers);
      final incoming = flyingInto(chart, source);
      final rel = heluoAndAnheOf(chart, source);
      final reactions =
          birthSelfReactions(chart).where((r) => r.palace == source).toList();
      final chains =
          selfHuaChains(chart).where((c) => c.items.any((s) => s.palace == source)).toList();
      final activePeriods = [
        for (final (layer, p) in layers)
          if (p != null) (layer, p),
      ];
      String fmtRoles(List<(String, String)> rs) =>
          rs.map((r) => '${r.$1}${zw.pn(r.$2)}').join('／');
      String fmtLinks(List<FlyingMark> links) => links
          .map((m) =>
              '${zw.pn(chart.palaces[m.source].name)}→${zw.pn(chart.palaces[m.target].name)}（${m.star}化${m.hua}）')
          .join('；');

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('宮干飛星／自化（欽天活盤）',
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
        if (periodMarks.isNotEmpty && layers.length > 1)
          Text('活盤疊宮：${fmtRoles(periodMarks.first.sourceRoles)}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
        const Divider(),
        const Text('飛出：本宮起的四化', style: TextStyle(fontWeight: FontWeight.bold)),
        for (final pm in periodMarks)
          ListTile(
              dense: true,
              title: Text(
                  '化${pm.mark.hua}：${pm.mark.star}（${starGenderLabel(pm.mark.star)}） → ${zw.pn(chart.palaces[pm.mark.target].name)}'),
              subtitle: Text(
                pm.mark.self
                    ? '同宮自化${layers.length > 1 ? '（${fmtRoles(pm.targetRoles)}）' : ''}'
                    : layers.length > 1
                        ? '落 ${fmtRoles(pm.targetRoles)}${pm.mark.hua == '忌' ? '；沖 ${fmtRoles(pm.clashRoles)}' : ''}'
                        : (pm.mark.hua == '忌'
                            ? '忌沖對宮：${zw.pn(chart.palaces[zw.opposite(pm.mark.target)].name)}'
                            : '飛宮引動'),
                style: const TextStyle(fontSize: 12),
              ),
              onTap: () {
                _refresh(() => _relativeTarget = pm.mark.target);
                Navigator.pop(ctx);
              }),
        if (activePeriods.isNotEmpty) ...[
          const Divider(),
          const Text('運限天干四化（活盤干飛星）',
              style: TextStyle(fontWeight: FontWeight.bold)),
          for (final (layer, p) in activePeriods)
            Text(
              '$layer（${zw.ganChars[p.gan]}干）：${[
                for (final e in p.sihuaMap.entries)
                  () {
                    final idx = chart.palaces.firstWhere((pl) => pl.stars.contains(e.value)).index;
                    final role = p.names[idx] ?? chart.palaces[idx].name;
                    return '${e.value}化${e.key}→${zw.pn(role)}';
                  }()
              ].join('、')}',
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
        ],
        const Divider(),
        const Text('飛入：哪些宮的四化進入本宮',
            style: TextStyle(fontWeight: FontWeight.bold)),
        for (final m in incoming)
          Text(
              '${zw.pn(chart.palaces[m.source].name)} → ${m.star}（${starGenderLabel(m.star)}）化${m.hua}${m.self ? '（自化）' : ''}'),
        const Divider(),
        const Text('向心自化／離心自化與生年交感',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const Text('離心（↻）：本宮宮干化本宮星，力量往外洩；向心（向）：對宮宮干化本宮星，力量灌入本宮。',
            style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
        for (final h in selfHuaOf(chart).where((h) => h.palace == source))
          Text('${h.kind}自化${h.hua}：${h.star}（${starGenderLabel(h.star)}）'
              '${h.centripetal ? '（${zw.pn(chart.palaces[zw.opposite(source)].name)}宮干化入）' : ''}'),
        if (!selfHuaOf(chart).any((h) => h.palace == source))
          const Text('本宮沒有向心或離心自化。', style: TextStyle(color: Color(0xFFAAAAAA))),
        for (final r in reactions)
          Text('【${r.kind}】${r.summary}',
              style: const TextStyle(fontSize: 12, color: Color(0xFFB3121B))),
        for (final c in chains)
          Text('【${c.group}】${c.summary}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF6C3483))),
        const Divider(),
        const Text('河洛共宗與暗合互照', style: TextStyle(fontWeight: FontWeight.bold)),
        if (rel.heluoLabel != null)
          Text(rel.heluoLabel!, style: const TextStyle(fontSize: 12)),
        if (rel.heluoLinks.isNotEmpty)
          Text('共宗互飛：${fmtLinks(rel.heluoLinks)}',
              style: const TextStyle(fontSize: 12)),
        Text('暗合宮：${zw.pn(chart.palaces[rel.anhePartner].name)}（${chart.palaces[rel.anhePartner].zhi}）',
            style: const TextStyle(fontSize: 12)),
        if (rel.anheLinks.isNotEmpty)
          Text('暗合互飛：${fmtLinks(rel.anheLinks)}',
              style: const TextStyle(fontSize: 12)),
        for (final s in rel.sharedTargets)
          Text('共振：$s', style: const TextStyle(fontSize: 12, color: Color(0xFF14508C))),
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

  /// 宮位面板：來因宮體用、向心／離心自化、生年交感與河洛／暗合
  List<Widget> _selfHuaAt(zw.Palace p) {
    final chart = _chart!;
    final laiyin = laiyinDetail(chart);
    final isLaiyin = laiyin.palace == p.index;
    final here = selfHuaOf(chart).where((h) => h.palace == p.index).toList();
    final reactions =
        birthSelfReactions(chart).where((r) => r.palace == p.index).toList();
    final chains =
        selfHuaChains(chart).where((c) => c.items.any((s) => s.palace == p.index)).toList();
    final rel = heluoAndAnheOf(chart, p.index);
    final hasRel = rel.heluoLinks.isNotEmpty ||
        rel.anheLinks.isNotEmpty ||
        rel.sharedTargets.isNotEmpty;
    if (!isLaiyin && here.isEmpty && reactions.isEmpty && !hasRel) return const [];
    const style = TextStyle(fontSize: 12.5, height: 1.6);
    String fmtLinks(List<FlyingMark> links) => links
        .map((m) =>
            '${zw.pn(chart.palaces[m.source].name)}→${zw.pn(chart.palaces[m.target].name)}(${m.star}化${m.hua})')
        .join('；');
    return [
      const Divider(),
      if (isLaiyin) ...[
        Text('來因宮（生年干 ${zw.ganChars[chart.yearGan]} 所在）',
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF8E44AD))),
        Text(zw.PalaceNaming.text(laiyin.meaning), style: style),
        Text(laiyin.tiYongSummary, style: style),
        const SizedBox(height: 4),
      ],
      if (here.isNotEmpty) ...[
        const Text('向心／離心自化',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        for (final h in here)
          Text(
              '${h.kind}自化${h.hua}：${h.star}（${starGenderLabel(h.star)}）'
              '${h.centripetal ? '（${zw.pn(chart.palaces[zw.opposite(p.index)].name)}宮干化入，力量灌入本宮）' : '（本宮宮干自化，力量往外洩）'}',
              style: style),
        for (final r in reactions)
          Text('・${r.kind}：${r.summary}',
              style: style.copyWith(color: const Color(0xFFB3121B))),
        for (final c in chains)
          Text('・${c.group}：${c.summary}',
              style: style.copyWith(color: const Color(0xFF6C3483))),
        const SizedBox(height: 4),
      ],
      if (hasRel) ...[
        const Text('河洛共宗與暗合互照',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        if (rel.heluoLabel != null && rel.heluoLinks.isNotEmpty)
          Text('${rel.heluoLabel!}：${fmtLinks(rel.heluoLinks)}', style: style),
        if (rel.anheLinks.isNotEmpty)
          Text(
              '暗合${zw.pn(chart.palaces[rel.anhePartner].name)}：${fmtLinks(rel.anheLinks)}',
              style: style),
        for (final s in rel.sharedTargets)
          Text('・$s', style: style.copyWith(color: const Color(0xFF14508C))),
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
