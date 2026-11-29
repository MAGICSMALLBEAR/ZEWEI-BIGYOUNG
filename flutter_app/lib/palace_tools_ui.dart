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
          arrow: _arrow,
          onPalaceTap: (i) {
            Navigator.pop(ctx);
            _openFlying(i);
          },
        ));
  }

  void _openCollisionRadar() {
    _sheet<void>((ctx, _) {
      final chart = _chart!;
      final decadeP = _overlay?.decade;
      final annualP = _overlay?.annual;
      final monthP = _monthP;
      final r = scanCollisionRadar(chart,
          decade: decadeP, annual: annualP, monthly: monthP);
      final hasDecade = decadeP != null;
      final hasAnnual = annualP != null;
      final hasMonthly = monthP != null;

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.radar, color: dk(const Color(0xFFB3121B))),
          const SizedBox(width: 8),
          const Text('三代吉煞重疊雷達',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text(
            '掃描運限多層立體碰撞（本命'
            '${hasDecade ? '＋${decadeP.label}' : ''}'
            '${hasAnnual ? '＋${annualP.label}' : ''}'
            '${hasMonthly ? '＋${monthP.label}' : ''}）：'
            '三忌會沖、祿星疊聚、流煞重逢、羊陀夾忌與歲前凶煞引動。',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
        const SizedBox(height: 10),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: dk(const Color(0xFFFDE8E8)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: dk(const Color(0xFFB3121B)).withValues(alpha: 0.3)),
            ),
            child: Text('高危變故警訊：${r.dangerCount} 項',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: dk(const Color(0xFFB3121B)))),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: dk(const Color(0xFFE8F5E9)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: dk(const Color(0xFF107C41)).withValues(alpha: 0.3)),
            ),
            child: Text('吉會機遇疊聚：${r.auspiciousCount} 項',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: dk(const Color(0xFF107C41)))),
          ),
        ]),
        const Divider(),
        if (r.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text('目前層級無多重忌沖或重煞碰撞，運局相對平穩。',
                  style: TextStyle(color: dk(const Color(0xFF8A8378)))),
            ),
          )
        else
          for (final item in r.items)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              color: item.isDanger
                  ? dk(const Color(0xFFFFF5F5))
                  : dk(const Color(0xFFF4FAF6)),
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: item.isDanger
                      ? dk(const Color(0xFFB3121B)).withValues(alpha: 0.2)
                      : dk(const Color(0xFF107C41)).withValues(alpha: 0.2),
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListTile(
                dense: true,
                leading: Icon(
                  item.isDanger ? Icons.warning_amber_rounded : Icons.stars,
                  color: item.isDanger
                      ? dk(const Color(0xFFB3121B))
                      : dk(const Color(0xFF107C41)),
                ),
                title: Row(children: [
                  Text(item.kind,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: item.isDanger
                            ? dk(const Color(0xFFB3121B))
                            : dk(const Color(0xFF107C41)),
                      )),
                  const SizedBox(width: 8),
                  Text(
                    item.palaceNames.map((n) => '【${zw.pn(n)}】').join(' ↔ '),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ]),
                subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(item.summary,
                          style: const TextStyle(fontSize: 12, height: 1.4)),
                      const SizedBox(height: 2),
                      Text('引動星曜／層級：${item.stars.join("、")}',
                          style: TextStyle(
                              fontSize: 11, color: dk(const Color(0xFF8A8378)))),
                    ]),
                onTap: () {
                  _refresh(() {
                    _relativeTarget = item.palaces.first;
                  });
                  Navigator.pop(ctx);
                },
              ),
            ),
      ]);
    });
  }

  void _openTaijiSheet([int? initialBase]) {
    var baseIndex = initialBase ?? (_chart!.mingIndex - 1 + 12) % 12;
    _sheet<void>((ctx, update) {
      final chart = _chart!;
      final t = rotateTaiji(chart, baseIndex);

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.swap_horiz, color: dk(const Color(0xFF14508C))),
          const SizedBox(width: 8),
          const Text('六親借宮立極（太極翻轉）',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text('以任一宮為太極命宮重排全盤，深入觀照六親之一生格局與吉凶造化。',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
        const SizedBox(height: 8),
        DropdownButton<int>(
          value: baseIndex,
          isExpanded: true,
          items: [
            for (var i = 0; i < 12; i++)
              DropdownMenuItem(
                value: i,
                child: Text(
                  '【${zw.pn(chart.palaces[i].name)}】立極（${chart.palaces[i].gan}${chart.palaces[i].zhi}）- ${taijiRoleDefinitions.firstWhere((r) => r.$1 == (chart.mingIndex - i + 12) % 12, orElse: () => (
                        0,
                        '自訂',
                        ''
                      )).$2}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => update(() => baseIndex = v!),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: dk(const Color(0xFFF0F4F8)),
            borderRadius: BorderRadius.circular(6),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('當前立極視角：${t.roleLabel}',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: dk(const Color(0xFF14508C)))),
            const SizedBox(height: 2),
            Text(t.roleDescription,
                style: TextStyle(fontSize: 12, color: dk(const Color(0xFF555555)))),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          FilledButton.tonal(
            onPressed: () {
              _refresh(() => _relativeTarget = baseIndex);
              Navigator.pop(ctx);
            },
            child: const Text('在盤面標示此立極命宮'),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              _refresh(() => _relativeTarget = null);
              Navigator.pop(ctx);
            },
            child: const Text('清除標示'),
          ),
        ]),
        const Divider(),
        const Text('全盤十二宮太極映射一覽：',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        for (final p in t.palaces)
          ListTile(
            dense: true,
            visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
            leading: CircleAvatar(
              radius: 14,
              backgroundColor: p.index == baseIndex
                  ? dk(const Color(0xFF14508C))
                  : dk(const Color(0xFFE0E0E0)),
              child: Text(
                p.taijiName.substring(0, 1),
                style: TextStyle(
                  fontSize: 11,
                  color: p.index == baseIndex ? dk(Colors.white) : dk(Colors.black87),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: Row(children: [
              Text(
                '太極【${zw.pn(p.taijiName)}】',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: p.index == baseIndex ? dk(const Color(0xFF14508C)) : null,
                ),
              ),
              const SizedBox(width: 6),
              Text('（原 ${zw.pn(p.originalName)}·${p.gan}${p.zhi}）',
                  style:
                      TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
            ]),
            subtitle: Text(
              '${p.relativeMeaning}｜主星：${p.mainStars.isEmpty ? '無主星' : p.mainStars.join("、")}',
              style: const TextStyle(fontSize: 11.5),
            ),
            onTap: () {
              _refresh(() => _relativeTarget = p.index);
              Navigator.pop(ctx);
            },
          ),
      ]);
    });
  }

  void _openStarSystemAnalysis([int? initialPalace]) {
    var palaceIdx = initialPalace ?? _chart!.mingIndex;
    _sheet<void>((ctx, update) {
      final chart = _chart!;
      final sys = identifyStarSystem(chart, palaceIdx);
      final ev = evaluateSanfangWeights(chart, palaceIdx);
      final patterns = scanZhongzhouPatterns(chart);

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.auto_stories, color: dk(const Color(0xFF14508C))),
          const SizedBox(width: 8),
          const Text('中州派星系與格局深化',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        Text('中州派 60 星系原型解構、三方四正星曜力量量化、百官朝拱度與主煞互涉格局。',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
        const SizedBox(height: 10),
        DropdownButton<int>(
          value: palaceIdx,
          isExpanded: true,
          items: [
            for (var i = 0; i < 12; i++)
              DropdownMenuItem(
                value: i,
                child: Text(
                  '【${zw.pn(chart.palaces[i].name)}】（${chart.palaces[i].gan}${chart.palaces[i].zhi}）- ${identifyStarSystem(chart, i).systemName}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => update(() => palaceIdx = v!),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: dk(const Color(0xFFF0F4F8)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: dk(const Color(0xFFD0DCE5))),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('星系原型：${sys.systemName}（${sys.archetype}）',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: dk(const Color(0xFF14508C)),
                    fontSize: 13.5)),
            const SizedBox(height: 4),
            Text(sys.essence,
                style: const TextStyle(fontSize: 12, height: 1.5)),
            const SizedBox(height: 4),
            Text('🌟 見吉昇華：${sys.auspiciousTraits}',
                style: TextStyle(
                    fontSize: 11.5, color: dk(const Color(0xFF107C41)), height: 1.4)),
            const SizedBox(height: 2),
            Text('⚠️ 見煞隱患：${sys.inauspiciousTraits}',
                style: TextStyle(
                    fontSize: 11.5, color: dk(const Color(0xFFB3121B)), height: 1.4)),
          ]),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: dk(const Color(0xFFFAFAFA)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: dk(const Color(0xFFE0E0E0))),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('百官朝拱度：${ev.baiguanTier}',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: dk(const Color(0xFF333333)))),
              Text('淨分 ${ev.netScore > 0 ? "+" : ""}${ev.netScore}',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: ev.netScore >= 0
                          ? dk(const Color(0xFF107C41))
                          : dk(const Color(0xFFB3121B)))),
            ]),
            const SizedBox(height: 4),
            Text('格局綜合定性：${ev.structureGrade}',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: ev.netScore >= 0
                        ? dk(const Color(0xFF107C41))
                        : dk(const Color(0xFFB3121B)))),
            const SizedBox(height: 4),
            Text(
                '・吉曜匯聚（+${ev.baiguanScore}分）：${ev.auspiciousStars.isEmpty ? "無主力吉曜" : ev.auspiciousStars.join("、")}',
                style: TextStyle(
                    fontSize: 11, color: dk(const Color(0xFF555555)), height: 1.3)),
            Text(
                '・煞忌破耗（-${ev.shajiScore}分）：${ev.inauspiciousStars.isEmpty ? "無重大煞忌" : ev.inauspiciousStars.join("、")}',
                style: TextStyle(
                    fontSize: 11, color: dk(const Color(0xFF777777)), height: 1.3)),
          ]),
        ),
        const Divider(),
        const Text('全盤中州派特殊互涉格局：',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        if (patterns.isEmpty)
          Text('本盤未形成特殊天相生死夾局或火鈴暴發等極端格局。',
              style: TextStyle(color: dk(const Color(0xFF8A8378)), fontSize: 12))
        else
          for (final pt in patterns)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              elevation: 0,
              color: pt.isAuspicious
                  ? dk(const Color(0xFFF4FAF6))
                  : dk(const Color(0xFFFFF5F5)),
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: pt.isAuspicious
                      ? dk(const Color(0xFF107C41)).withValues(alpha: 0.2)
                      : dk(const Color(0xFFB3121B)).withValues(alpha: 0.2),
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: ListTile(
                dense: true,
                visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
                leading: Icon(
                  pt.isAuspicious ? Icons.verified : Icons.warning_amber,
                  color: pt.isAuspicious
                      ? dk(const Color(0xFF107C41))
                      : dk(const Color(0xFFB3121B)),
                ),
                title: Text(pt.name,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: pt.isAuspicious
                          ? dk(const Color(0xFF107C41))
                          : dk(const Color(0xFFB3121B)),
                    )),
                subtitle: Text(pt.summary,
                    style: const TextStyle(fontSize: 11.5, height: 1.3)),
                onTap: () {
                  _refresh(() => _relativeTarget = pt.palaces.first);
                  Navigator.pop(ctx);
                },
              ),
            ),
      ]);
    });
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
      final chains = selfHuaChains(chart)
          .where((c) => c.items.any((s) => s.palace == source))
          .toList();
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
                    value: p.index,
                    child: Text('${zw.pn(p.name)}（${p.gan}${p.zhi}）'))
            ],
            onChanged: (v) {
              _refresh(() => _flyingSource = v!);
              update(() => source = v!);
            }),
        Text('以${zw.pn(chart.palaces[source].name)}宮干起四化；庚干版本：${chart.geng}。'),
        if (periodMarks.isNotEmpty && layers.length > 1)
          Text('活盤疊宮：${fmtRoles(periodMarks.first.sourceRoles)}',
              style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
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
                    final idx = chart.palaces
                        .firstWhere((pl) => pl.stars.contains(e.value))
                        .index;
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
        Text('離心（↻）：本宮宮干化本宮星，力量往外洩；向心（向）：對宮宮干化本宮星，力量灌入本宮。',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
        for (final h in selfHuaOf(chart).where((h) => h.palace == source))
          Text('${h.kind}自化${h.hua}：${h.star}（${starGenderLabel(h.star)}）'
              '${h.centripetal ? '（${zw.pn(chart.palaces[zw.opposite(source)].name)}宮干化入）' : ''}'),
        if (!selfHuaOf(chart).any((h) => h.palace == source))
          Text('本宮沒有向心或離心自化。',
              style: TextStyle(color: dk(const Color(0xFFAAAAAA)))),
        for (final r in reactions)
          Text('【${r.kind}】${r.summary}',
              style: TextStyle(fontSize: 12, color: dk(const Color(0xFFB3121B)))),
        for (final c in chains)
          Text('【${c.group}】${c.summary}',
              style: TextStyle(fontSize: 12, color: dk(const Color(0xFF6C3483)))),
        const Divider(),
        const Text('河洛共宗與暗合互照', style: TextStyle(fontWeight: FontWeight.bold)),
        if (rel.heluoLabel != null)
          Text(rel.heluoLabel!, style: const TextStyle(fontSize: 12)),
        if (rel.heluoLinks.isNotEmpty)
          Text('共宗互飛：${fmtLinks(rel.heluoLinks)}',
              style: const TextStyle(fontSize: 12)),
        Text(
            '暗合宮：${zw.pn(chart.palaces[rel.anhePartner].name)}（${chart.palaces[rel.anhePartner].zhi}）',
            style: const TextStyle(fontSize: 12)),
        if (rel.anheLinks.isNotEmpty)
          Text('暗合互飛：${fmtLinks(rel.anheLinks)}',
              style: const TextStyle(fontSize: 12)),
        for (final s in rel.sharedTargets)
          Text('共振：$s',
              style: TextStyle(fontSize: 12, color: dk(const Color(0xFF14508C)))),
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
        Text(
            '${zw.pn(base)}之${zw.pn(target)} → 本命${zw.pn(result.name)}（${result.gan}${result.zhi}）',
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

  static String _selfHuaSymbol(bool centripetal, String? style) {
    if (style == 'circle') return centripetal ? '⇥' : '↺';
    if (style == 'arrow') return centripetal ? '➔' : '⟳';
    if (style == 'badge') return centripetal ? '向' : '離';
    return centripetal ? '向' : '↻';
  }

  List<InlineSpan> _extraStarMarks(zw.Palace p, String star, double size) {
    final marks = <(String, Color)>[];
    if (_shownSelfHua && !_selfHuaArrows) {
      final style = _library.settings['selfHuaBadgeStyle'] as String?;
      for (final h in selfHuaOf(_chart!)
          .where((h) => h.palace == p.index && h.star == star && !_hiddenHua.contains(h.hua))) {
        final sym = _selfHuaSymbol(h.centripetal, style);
        final col = h.hua == '忌'
            ? dk(const Color(0xFFD83B01))
            : (h.hua == '祿' ? dk(const Color(0xFF1E8449)) : dk(const Color(0xFF8E44AD)));
        marks.add(('$sym${h.hua}', col));
      }
    }
    if (_shownFlying != null) {
      marks.addAll(flyingFrom(_chart!, _shownFlying!)
          .where((m) => m.star == star && !_hiddenHua.contains(m.hua))
          .map((m) => ('飛${m.hua}', dk(const Color(0xFF8E44AD)))));
    }
    return [
      for (final m in marks)
        TextSpan(
            text: ' ${m.$1}',
            style: TextStyle(
                fontSize: size,
                color: m.$2,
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
    final chains = selfHuaChains(chart)
        .where((c) => c.items.any((s) => s.palace == p.index))
        .toList();
    final rel = heluoAndAnheOf(chart, p.index);
    final hasRel = rel.heluoLinks.isNotEmpty ||
        rel.anheLinks.isNotEmpty ||
        rel.sharedTargets.isNotEmpty;
    final fxList = faxiangOf(chart).where((f) => f.palace == p.index).toList();
    final sjList = scanSpecialJiPatterns(chart)
        .where((s) => s.sourcePalace == p.index || s.targetPalace == p.index)
        .toList();
    if (!isLaiyin &&
        here.isEmpty &&
        reactions.isEmpty &&
        !hasRel &&
        fxList.isEmpty &&
        sjList.isEmpty) {
      return const [];
    }
    const style = TextStyle(fontSize: 12.5, height: 1.6);
    String fmtLinks(List<FlyingMark> links) => links
        .map((m) =>
            '${zw.pn(chart.palaces[m.source].name)}→${zw.pn(chart.palaces[m.target].name)}(${m.star}化${m.hua})')
        .join('；');
    return [
      const Divider(),
      if (isLaiyin) ...[
        Text('來因宮（生年干 ${zw.ganChars[chart.yearGan]} 所在）',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: dk(const Color(0xFF8E44AD)))),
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
              style: style.copyWith(color: dk(const Color(0xFFB3121B)))),
        for (final c in chains)
          Text('・${c.group}：${c.summary}',
              style: style.copyWith(color: dk(const Color(0xFF6C3483)))),
        const SizedBox(height: 4),
      ],
      if (fxList.isNotEmpty) ...[
        Text('欽天自化法象生年（因果溯源）',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: dk(const Color(0xFF14508C)))),
        for (final fx in fxList)
          Text(
              '・法象生年${fx.selfHua.hua}【${zw.pn(fx.birthPalaceName)}】（${fx.birthStar}）：${fx.summary}',
              style: style.copyWith(color: dk(const Color(0xFF14508C)))),
        const SizedBox(height: 4),
      ],
      if (sjList.isNotEmpty) ...[
        Text('飛星特殊忌格',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: dk(const Color(0xFFB3121B)))),
        for (final sj in sjList)
          Text('・${sj.name}：${sj.summary}',
              style: style.copyWith(
                  color: sj.isAuspicious
                      ? dk(const Color(0xFF107C41))
                      : dk(const Color(0xFFB3121B)))),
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
          Text('・$s', style: style.copyWith(color: dk(const Color(0xFF14508C)))),
        const SizedBox(height: 4),
      ],
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: dk(const Color(0xFFF7F9FC)),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: dk(const Color(0xFFE2E8F0))),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.auto_stories, size: 15, color: dk(const Color(0xFF14508C))),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '中州派星系：${identifyStarSystem(chart, p.index).systemName}（${identifyStarSystem(chart, p.index).archetype}）',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: dk(const Color(0xFF14508C))),
              ),
            ),
          ]),
          const SizedBox(height: 3),
          Text(identifyStarSystem(chart, p.index).essence,
              style: TextStyle(
                  fontSize: 11.5, color: dk(const Color(0xFF555555)), height: 1.4)),
          const SizedBox(height: 4),
          Text(
              '三方四正：百官朝拱 ${evaluateSanfangWeights(chart, p.index).baiguanScore}分（${evaluateSanfangWeights(chart, p.index).baiguanTier}）｜煞忌破耗 ${evaluateSanfangWeights(chart, p.index).shajiScore}分',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: dk(const Color(0xFF333333)))),
          Text('格局定性：${evaluateSanfangWeights(chart, p.index).structureGrade}',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: evaluateSanfangWeights(chart, p.index).netScore >= 0
                      ? dk(const Color(0xFF107C41))
                      : dk(const Color(0xFFB3121B)))),
        ]),
      ),
      const SizedBox(height: 6),
      Builder(
        builder: (bCtx) => Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.swap_horiz, size: 15),
              label: Text('以【${zw.pn(p.name)}】借宮立極'),
              onPressed: () {
                Navigator.pop(bCtx);
                _openTaijiSheet(p.index);
              },
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.auto_stories, size: 15),
              label: const Text('星系格局詳析'),
              onPressed: () {
                Navigator.pop(bCtx);
                _openStarSystemAnalysis(p.index);
              },
            ),
          ),
        ]),
      ),
    ];
  }

  Widget _toolsStatus() => Wrap(spacing: 6, children: [
        if (_activeTrace != null)
          InputChip(
              avatar: Icon(Icons.hub, size: 16, color: dk(Colors.deepOrange)),
              label: Text(
                  '四化追蹤：${_activeTrace!.mode}（${_activeTrace!.initialPalaceName}出發·共${_activeTrace!.steps.length}步）'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onPressed: () => _openSihuaTrace(_activeTrace!.initialPalace),
              onDeleted: () => _refresh(() {
                    _activeTrace = null;
                    _activeTraceStep = 0;
                  })),
        if (_flyingSource != null)
          InputChip(
              avatar: Icon(Icons.alt_route,
                  size: 16, color: dk(Colors.deepOrange)),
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
              label:
                  Text('標示：${zw.pn(_chart!.palaces[_relativeTarget!].name)}'),
              onDeleted: () => _refresh(() => _relativeTarget = null)),
        if (_cardHighlightIndices.isNotEmpty)
          Chip(
              avatar:
                  Icon(Icons.style, size: 14, color: dk(Colors.deepPurple)),
              label: Text('牌卡標示：${_cardHighlightLabel ?? ''}'),
              onDeleted: () => _refresh(() {
                    _cardHighlightIndices = const {};
                    _cardHighlightLabel = null;
                  })),
        if (_showSelfHua)
          Chip(
              avatar: Icon(Icons.sync, size: 14, color: dk(Colors.purple)),
              label: const Text('自化標記中'),
              onDeleted: () => _refresh(() => _showSelfHua = false)),
      ]);
}
