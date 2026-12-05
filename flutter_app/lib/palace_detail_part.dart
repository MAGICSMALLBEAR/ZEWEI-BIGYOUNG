part of 'main.dart';

// 宮位解讀：四化與流曜、格局、引動、三師說法、朗讀稿（自 main.dart 拆出；與 _ChartPageState 共用狀態）

Map<String, Color> get _kindColor => {
  '吉': dk(const Color(0xFF0A7D32)),
  '凶': dk(const Color(0xFFB3121B)),
  '中': dk(const Color(0xFF8A6D1F)),
};

// 各老師條目索引：類型｜星（排序）｜宮或欄位（對應 mobile/app.js teach()）
String _teachKey(Map<String, dynamic> e) {
  final stars = (e['stars'] as List?)?.cast<String>().toList() ??
      [if (e['star'] != null) e['star'] as String];
  stars.sort();
  return '${e['type']}|${stars.join('+')}|${e['palace'] ?? e['field'] ?? ''}';
}

extension _PalaceDetailUi on _ChartPageState {
  /// 大限／流年的四化落在本宮哪顆星，以及本宮有哪些流曜
  List<String> _periodHere(zw.Period per, zw.Palace p) => [
        for (final e in per.sihuaMap.entries)
          if (p.stars.contains(e.value)) '${e.value}化${e.key}',
        for (final e in per.stars.entries)
          if (e.value == p.index) e.key,
      ];


  /// 全盤格局：有流年時用三層疊盤；本命沒有、疊盤才成立的標 flow
  PatternOverview? _patternOverviewData() {
    final pat = _effectivePatterns;
    if (pat == null || _chart == null) return null;
    final natal = pt.findPatterns(_chart!, pat, null, true);
    final all = _overlay == null
        ? null
        : pt.findPatterns(
            _chart!, pat, yd.boardTokens(yd.layerItems(_overlay!)), true);
    return buildPatternOverview(natal, all);
  }

  /// 本宮格局：回傳 (格局, 是否流年才出現)
  List<(pt.PatternHit, bool)> _patternsAt(int index) => [
        for (final e in _patternOverviewData()?.filter(palace: index) ?? const <PatternOverviewItem>[])
          (e.hit, e.flow),
      ];

  static String _patternTag(pt.PatternHit h, bool flow) =>
      flow ? (h.borrowed ? '流年借星格局' : '流年格局') : (h.borrowed ? '借星格局' : '格局');

  /// 分析 → 本盤格局總覽：全盤命中格局依吉凶中分組，可依宮位篩選、點選跳到該宮詳情
  /// 依編號找格局定義（含自訂）
  Map? _patternDef(String id) {
    for (final p in (_effectivePatterns?['patterns'] as List? ?? const [])) {
      if (p is Map && p['id'] == id) return p;
    }
    return null;
  }

  /// 格局群組（@祿、@四煞…），成立條件文字用
  Map<String, List<String>> get _patternGroups => {
        for (final e in ((_effectivePatterns?['groups'] as Map?) ?? const {}).entries)
          '${e.key}': (e.value as List).cast<String>(),
      };

  /// 一條格局的成立條件（小字條列）
  Widget _patternConditions(Map pat, {Key? key}) {
    final lines = pt.patternConditionLines(pat, _patternGroups);
    final muted = TextStyle(fontSize: 12, height: 1.5, color: dk(const Color(0xFF6B655C)));
    return Padding(
      key: key,
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('成立條件（全部符合才算）', style: muted.copyWith(fontWeight: FontWeight.w600)),
        for (final l in lines) Text('・${zw.PalaceNaming.text(l)}', style: muted),
      ]),
    );
  }

  /// 全部格局一覽（N8）：每條規則的成立條件、出處，以及本盤是否成立、在哪一宮
  void _openPatternCatalog(Kb kb) {
    final data = _effectivePatterns;
    final chart = _chart;
    if (data == null || chart == null) return;
    final pats = [for (final p in (data['patterns'] as List? ?? const [])) Map<String, dynamic>.from(p as Map)];
    final hits = pt.findPatterns(chart, data, null, true);
    final hitAt = <String, List<pt.PatternHit>>{};
    for (final h in hits) {
      (hitAt[h.id] ??= []).add(h);
    }
    String filter = 'all';
    String? kind;
    final query = TextEditingController();
    _sheet<void>((ctx, update) {
      final q = query.text.trim();
      bool shown(Map<String, dynamic> p) {
        final on = hitAt.containsKey(p['id']);
        if (filter == 'hit' && !on) return false;
        if (filter == 'miss' && on) return false;
        if (kind != null && p['kind'] != kind) return false;
        return q.isEmpty || '${p['name']}${p['reading']}'.contains(q);
      }

      final hitCount = pats.where((p) => hitAt.containsKey(p['id'])).length;
      final muted = TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)));
      Widget chip(String key, String label, bool on, VoidCallback f) => ChoiceChip(
            key: ValueKey('pc-$key'),
            label: Text(label, style: const TextStyle(fontSize: 12)),
            selected: on,
            onSelected: (_) => update(f),
          );
      final list = pats.where(shown).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('全部格局一覽', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text('共 ${pats.length} 條規則（含自訂），本盤成立 $hitCount 條（含空宮借星，不含運限疊盤）。條件由規則自動轉成文字，「本宮」指格局所在的宮。', style: muted),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('pc-search'),
          controller: query,
          decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search, size: 18), hintText: '搜尋格局名稱或解讀'),
          onChanged: (_) => update(() {}),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          chip('all', '全部 ${pats.length}', filter == 'all', () => filter = 'all'),
          chip('hit', '本盤成立 $hitCount', filter == 'hit', () => filter = 'hit'),
          chip('miss', '未成立 ${pats.length - hitCount}', filter == 'miss', () => filter = 'miss'),
          for (final k in patternKindOrder)
            if (pats.any((p) => p['kind'] == k))
              chip('kind-$k', '$k格', kind == k, () => kind = kind == k ? null : k),
        ]),
        if (list.isEmpty) const Padding(padding: EdgeInsets.only(top: 12), child: Text('這個篩選條件下沒有格局。')),
        for (final p in list)
          Container(
            key: ValueKey('pc-item-${p['id']}'),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
            decoration: BoxDecoration(
                border: Border(left: BorderSide(color: _kindColor[p['kind']] ?? dk(Colors.grey), width: 3))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '${p['name']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                TextSpan(text: '　${p['kind']}格', style: TextStyle(fontSize: 12, color: _kindColor[p['kind']])),
              ])),
              Text(
                p['enabled'] == false
                    ? '已停用（自訂格局設定）'
                    : hitAt[p['id']] == null
                        ? '本盤未成立'
                        : '✓ 本盤成立：${hitAt[p['id']]!.map((h) => '${zw.pn(h.palace)}宮${h.borrowed ? '（借星）' : ''}').join('、')}',
                key: ValueKey('pc-status-${p['id']}'),
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: hitAt[p['id']] == null ? null : FontWeight.w600,
                    color: hitAt[p['id']] == null ? dk(const Color(0xFF8A8378)) : dk(const Color(0xFF2E7D32))),
              ),
              _patternConditions(p),
              Text(zw.PalaceNaming.text('${p['reading']}'), style: const TextStyle(fontSize: 13, height: 1.6)),
              SourceLinks(
                  source: Map<String, dynamic>.from((p['source'] as Map?) ?? const {'teacher': '自訂規則'}),
                  onPlayVideo: _playCourseVideo),
            ]),
          ),
      ]);
    });
  }

  void _openPatternOverview(Kb kb) {
    String? kind;
    int? palace;
    _sheet<void>((ctx, update) {
      final o = _patternOverviewData();
      final chart = _chart!;
      final rules = ((_effectivePatterns?['patterns'] as List?) ?? const []).length;
      if (o == null) return const Text('格局資料尚未載入');
      final shown = o.filter(kind: kind, palace: palace);
      Widget kindChip(String? k, String label, int n) => ChoiceChip(
            key: ValueKey('po-kind-${k ?? 'all'}'),
            label: Text('$label $n', style: TextStyle(fontSize: 12, color: k == null ? null : _kindColor[k])),
            selected: kind == k,
            onSelected: (_) => update(() => kind = k),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('本盤格局總覽', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(
            '以 $rules 條格局規則（含自訂）檢查全盤，含空宮借星。'
            '${_overlay == null ? '' : '已疊入目前運限：只在疊盤才成立的標「流年」。'}',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
        TextButton.icon(
          key: const ValueKey('po-catalog'),
          icon: const Icon(Icons.rule, size: 18),
          label: Text('全部格局一覽與成立條件（$rules 條）'),
          onPressed: () {
            Navigator.pop(ctx);
            _openPatternCatalog(kb);
          },
        ),
        const SizedBox(height: 4),
        if (o.total == 0) ...[
          const Text('本盤沒有符合的格局。', style: TextStyle(fontSize: 14)),
          TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openCustomPatterns();
              },
              child: const Text('查看或自訂格局規則')),
        ] else ...[
          Wrap(spacing: 6, runSpacing: 6, children: [
            kindChip(null, '全部', o.total),
            for (final k in patternKindOrder)
              if (o.count(k) > 0) kindChip(k, '$k格', o.count(k)),
          ]),
          const SizedBox(height: 8),
          Text('宮位分布（點選只看該宮）', style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in o.perPalace.entries)
              FilterChip(
                key: ValueKey('po-palace-${e.key}'),
                visualDensity: VisualDensity.compact,
                label: Text('${zw.pn(chart.palaces[e.key].name)} ${e.value}', style: const TextStyle(fontSize: 12)),
                selected: palace == e.key,
                onSelected: (_) => update(() => palace = palace == e.key ? null : e.key),
              ),
          ]),
          if (shown.isEmpty)
            const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('這個篩選條件下沒有格局。')),
          for (final k in patternKindOrder)
            if (shown.any((e) => e.hit.kind == k)) ...[
              const SizedBox(height: 12),
              Text('$k格（${shown.where((e) => e.hit.kind == k).length}）',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _kindColor[k])),
              for (final e in shown.where((e) => e.hit.kind == k))
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.fromLTRB(10, 6, 6, 4),
                  decoration: BoxDecoration(
                      border: Border(left: BorderSide(color: _kindColor[k] ?? dk(Colors.grey), width: 3))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: e.hit.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          TextSpan(
                              text: '　${zw.pn(e.hit.palace)}宮'
                                  '${e.hit.borrowed ? '・借星' : ''}${e.flow ? '・流年' : ''}',
                              style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
                        ])),
                      ),
                      TextButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openPalace(kb, chart.palaces[e.hit.index]);
                          },
                          child: const Text('看這一宮')),
                    ]),
                    Text(zw.PalaceNaming.text(e.hit.reading), style: const TextStyle(fontSize: 13, height: 1.6)),
                    if (_patternDef(e.hit.id) case final def?) _patternConditions(def),
                    SourceLinks(source: e.hit.source, onPlayVideo: _playCourseVideo),
                  ]),
                ),
            ],
        ],
      ]);
    });
  }

  /// 三代判斷式與本宮引動（有流年時）
  List<Widget> _yindongAt(zw.Palace p) {
    final ov = _overlay;
    if (ov == null) return const [];
    final small =
        TextStyle(fontSize: 12, height: 1.6, color: dk(const Color(0xFF8A8378)));
    final smallOk =
        TextStyle(fontSize: 12, height: 1.6, color: dk(const Color(0xFF33302B)));
    final out = <Widget>[];
    for (final dir in const ['凶', '吉']) {
      final tc = yd.topicCheck(_chart!, ov.year, p.name, dir);
      out.addAll([
        const Divider(),
        Text('${ov.year} ${tc.topic}・$dir　判斷式 ${tc.score}/4',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _kindColor[dir])),
        for (final r in tc.rules)
          Text('${r.ok ? '✓ ' : '・'}${r.rule}：${r.detail}',
              style: r.ok ? smallOk : small),
      ]);
    }
    final o = yd.yearOverview(_chart!, ov.year);
    final stacks = o.stacks.where((s) => s.index == p.index).toList();
    final yj = o.yuji.where((y) => y.$1 == p.index).toList();
    if (stacks.isNotEmpty || yj.isNotEmpty) {
      out.addAll([
        const Divider(),
        const Text('本宮引動',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        for (final s in stacks)
          Text('${s.kind}：${s.items.join('、')}', style: smallOk),
        for (final y in yj)
          Text(
              '雙忌找餘忌：${y.$2.map((r) => '${r.$2}（${zw.zhiChars[r.$1]}宮）').join('、')}',
              style: smallOk),
      ]);
    }
    out.addAll(_overlayRulesAt(p, ov));
    return out;
  }

  /// 大耕進階班：本格命中的疊宮規則、本宮與暗合宮的講義示例（沒有就不顯示）
  List<Widget> _overlayRulesAt(zw.Palace p, zw.Overlay ov) {
    final rules = _overlayRules;
    if (rules == null) return const [];
    final hits = orl.overlayRuleHits(_chart!, ov, rules).where((h) => h.$1 == p.index).toList();
    final k = orl.anheRuleIndex(_chart!, rules)[p.index];
    if (hits.isEmpty && k < 0) return const [];
    final body = TextStyle(fontSize: 12, height: 1.6, color: dk(const Color(0xFF33302B)));
    final note = TextStyle(fontSize: 11, height: 1.6, color: dk(const Color(0xFF8A8378)));
    String layers(Map when) => [
          for (final (key, label) in const [('annual', '流年'), ('small', '小限'), ('decade', '大限'), ('natal', '本命')])
            if (when[key] != null) '$label${zw.pn(when[key] as String)}'
        ].join('疊');
    final partner = _chart!.palaces[zw.anhe(p.index)];
    return [
      const Divider(),
      const Text('疊宮（大耕進階班）', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      for (final (_, r) in hits) ...[
        Text('${layers(r['when'] as Map)}：${r['reading']}', key: ValueKey('overlay-${r['id']}'), style: body),
        SourceLinks(source: r['source'] as Map, teacher: '大耕'),
      ],
      if (k >= 0) ...[
        Text('暗合${partner.zhi}宮・${zw.pn(partner.name)}：${(rules['anhe'] as List)[k]['reading']}',
            key: const ValueKey('overlay-anhe'), style: body),
        SourceLinks(source: (rules['anhe'] as List)[k]['source'] as Map, teacher: '大耕'),
      ],
      Text('講義：下面的宮位是影響的基礎，會影響上面宮位的狀況；怎麼影響要看宮位內的星曜。', style: note),
    ];
  }


  /// 宮位四面：三方四正（含三合拱）→ 夾宮 → 暗合宮（簡少年 ch11-1 看一個宮位的順序）；
  /// 有疊運限時，大限、流年的四化與流曜一起算
  List<Widget> _relationsAt(zw.Palace p) {
    final chart = _chart!;
    final layers = rl.relationLayers(chart, _overlay);
    final r = rl.palaceRelations(chart, p.index, layers);
    String at(int j) => '${chart.palaces[j].zhi}・${zw.pn(chart.palaces[j].name)}';
    String hua(rl.RelHua h) => '${layers.length > 1 ? h.$1 : ''}${h.$2}化${h.$3}';
    String num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    String reading(String name) {
      final s = rl.relationReading[name.split('（').first];
      return s == null ? '' : ' — $s';
    }
    String szzText(rl.RelPalace x) {
      final parts = [
        if (x.main.isNotEmpty) x.main.join(''),
        if (x.good.isNotEmpty) '吉 ${x.good.join(' ')}',
        if (x.bad.isNotEmpty) '煞 ${x.bad.join(' ')}',
        if (x.hua.isNotEmpty) x.hua.map(hua).join(' '),
      ];
      return parts.isEmpty ? '空宮' : parts.join('｜');
    }
    // 祿存、大祿、年祿不是四化，直接寫星名
    String anheItem(rl.RelHua h) => const {'祿存', '大祿', '年祿'}.contains(h.$2) ? h.$2 : hua(h);
    const body = TextStyle(fontSize: 12.5, height: 1.6);
    final note = TextStyle(fontSize: 11, height: 1.5, color: dk(const Color(0xFF8A8378)));
    const head = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600);
    Widget line(String kind, String title, String rest, {Key? key}) => Text.rich(
          TextSpan(children: [
            TextSpan(
                text: title,
                style: TextStyle(fontWeight: FontWeight.w600, color: _kindColor[kind])),
            TextSpan(text: rest),
          ]),
          key: key,
          style: body,
        );
    final t = r.tally;
    final anheP = chart.palaces[r.anheIndex];
    return [
      const Divider(),
      Text('三方四正・夾宮・暗合${layers.length > 1 ? '（含${layers.skip(1).map((l) => l.$1).join('、')}）' : ''}',
          key: const ValueKey('relations-section'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      Text(
          '加權：祿 ${num(t['祿']!)}・權 ${num(t['權']!)}・科 ${num(t['科']!)}・忌 ${num(t['忌']!)}'
          '｜吉星 ${num(t['吉']!)}・煞星 ${num(t['煞']!)}',
          key: const ValueKey('relations-tally'),
          style: body),
      Text('本宮、對宮、夾宮、暗合宮各 100%，三方 50%；夾宮只算成對的星與四化。', style: note),
      const SizedBox(height: 4),
      const Text('三方四正與三合拱', style: head),
      for (final x in r.szz)
        Text('${x.role} ${at(x.index)}（${(x.weight * 100).round()}%）：${szzText(x)}', style: body),
      for (final g in r.gong)
        line(
          g.kind,
          g.name,
          '：${g.members.map((m) => '${m.$1}（${zw.pn(chart.palaces[m.$2].name)}）').join('、')}${reading(g.name)}',
          key: ValueKey('relations-gong-${g.name}'),
        ),
      const SizedBox(height: 4),
      Text('夾宮 ${at(r.flankIndex[0])}／${at(r.flankIndex[1])}', style: head),
      if (r.flank.isEmpty)
        Text('左右兩宮沒有成對的星或四化，夾宮不起作用（星星成對相夾才有效果）。', style: note),
      for (final f in r.flank)
        line(
          f.kind,
          f.name,
          '：${f.pair.join('｜')}${f.ok ? (f.name == '羊陀夾' ? '（本宮見煞，成立）' : '') : '（本宮未見忌、煞，不成立）'}${reading(f.name)}',
          key: ValueKey('relations-flank-${f.name}'),
        ),
      const SizedBox(height: 4),
      Text('暗合 ${at(r.anheIndex)}', style: head),
      if (r.anheHua.isEmpty)
        Text('${zw.pn(anheP.name)}沒有四化或祿，暗合宮看有四化的主星和輔星。', style: note),
      for (final h in r.anheHua)
        line(
          h.$3 == '忌' ? '凶' : '吉',
          '暗${h.$3}',
          '：${anheItem(h)} — ${rl.anheMeaning[h.$3]}',
        ),
      for (final c in r.anheCombos)
        line(c.$2, c.$1, reading(c.$1), key: ValueKey('relations-anhe-${c.$1}')),
      for (final n in r.anheNotes) Text('簡少年 p${n.$2}：${zw.PalaceNaming.text(n.$1)}', style: note),
      Text('簡少年 ch11 p14–19、ch10 p124–131；大耕入門班 p34–36。暗合宮最常用在副業與不為人知的事。', style: note),
    ];
  }

  List<Map<String, dynamic>> _teachOf(
      String type, List<String> stars, String palace) {
    final s = [...stars]..sort();
    return _teach['$type|${s.join('+')}|$palace'] ?? const [];
  }

  /// 本宮各老師說法：主星、雙星組合、輔星、四化在宮；星性與宮位規則可展開
  List<Widget> _teacherWidgets(zw.Palace p) {
    final purple = dk(const Color(0xFF6B3FA0));
    final mains = p.stars.where(zw.mainStars.contains).toList();
    final seen = <String>{};
    final items = <(String, Map<String, dynamic>)>[
      if (mains.length == 2)
        for (final e in _teachOf('combo_nature', mains, '特點'))
          ('${mains.join()} 特點', e),
      for (final s in mains)
        for (final e in _teachOf('star_palace', [s], p.name))
          ('$s在${zw.pn(p.name)}', e),
      if (mains.length == 2)
        for (final e in _teachOf('star_palace', mains, p.name))
          (
            '${mains.join()}在${zw.pn(p.name)}${e['topic'] != null ? '（${e['topic']}）' : ''}',
            e
          ),
      for (final s in p.stars.where((s) => !zw.mainStars.contains(s)))
        for (final e in _teachOf('star_palace', [s], p.name))
          ('${e['topic'] ?? s}在${zw.pn(p.name)}', e),
      for (final m in p.sihuaMarks.entries)
        for (final e in _teachOf('sihua_palace', ['化${m.value}'], p.name))
          ('化${m.value}在${zw.pn(p.name)}（${m.key}）', e),
    ].where((it) => seen.add(it.$2['id'] as String)).toList();
    final natures = <String>[
      for (final s in mains)
        for (final f in ['人物形象', '事件形象', '${_chart!.gender}命'])
          for (final e in _teachOf('star_nature', [s], f))
            zw.PalaceNaming.text('${e['teacher']}・$s $f：${(e['text'] as List).join('；')}'),
      // 本宮生年四化的四化牌卡（簡少年 ch7-8）
      for (final m in p.sihuaMarks.entries)
        for (final f in ['人物形象', '事件形象'])
          for (final e in _teachOf('star_nature', ['${m.key}化${m.value}'], f))
            zw.PalaceNaming.text(
                '${e['teacher']}・${m.key}化${m.value} $f：${(e['text'] as List).join('；')}'),
    ];
    final rules = _teachAll
        .where((e) => e['type'] == 'palace_rule' && e['palace'] == p.name)
        .toList();
    const body = TextStyle(fontSize: 13, height: 1.7);
    return [
      for (final (title, e) in items) ...[
        const SizedBox(height: 6),
        Text('${e['teacher']}・$title',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: purple)),
        Text(zw.PalaceNaming.text((e['text'] as List).join('；')), style: body),
        SourceLinks(source: e['source'] as Map, onPlayVideo: _playCourseVideo),
        if (e['detail'] != null)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            dense: true,
            title: Text('逐字稿',
                style: TextStyle(fontSize: 11, color: purple)),
            children: [
              Text(e['detail'] as String,
                  style: const TextStyle(fontSize: 12, height: 1.7))
            ],
          ),
      ],
      if (natures.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('星性（${natures.length}）',
              style: TextStyle(fontSize: 12, color: purple)),
          children: [
            for (final n in natures)
              Text(n, style: const TextStyle(fontSize: 12, height: 1.7))
          ],
        ),
      if (rules.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('簡少年 ${zw.pn(p.name)}宮規則（${rules.length}）',
              style: TextStyle(fontSize: 12, color: purple)),
          children: [
            for (final e in rules)
              Text(zw.PalaceNaming.text('${e['title']}：${(e['text'] as List).join('；')}'),
                  style: const TextStyle(fontSize: 12, height: 1.7)),
          ],
        ),
    ];
  }

  /// 宮位面板的朗讀稿：宮義 → 星曜 → 雜曜 → 格局 → 組合
  String _palaceSpeech(Kb kb, zw.Palace p, List combos) {
    final b = StringBuffer('${zw.pn(p.name)}，${p.zhi}宮。')
      ..writeln(kb.palaceMeaning(p.name)?.summary ?? '');
    for (final s in p.stars.where((s) => kb.isMain(s) || kb.isSha(s))) {
      final mk = p.sihuaMarks[s];
      b.writeln('$s${mk == null ? '' : '化$mk'}。${kb.starPalace(s, p.name)?.summary ?? ''}');
    }
    final sha = ss.shenshaByPalace(_chart!, includeExtended: _showExtendedStars)[p.index];
    if (sha.isNotEmpty) {
      b.writeln('雜曜：${[for (final n in sha) '$n，${ss.shenshaByName[n]!.meaning}'].join('')}');
    }
    final gods = ss.twelveGodsOf(_chart!);
    b.writeln('十二神：${[for (final g in ss.twelveGodGroups) DisplayNames.name(g.key, gods[g.key]![p.index])].join('、')}。');
    for (final (h, flow) in _patternsAt(p.index)) {
      final tag = _patternTag(h, flow);
      b.writeln('$tag${h.name}。${h.reading}');
    }
    for (final c in combos) {
      b.writeln('組合${c.title}。${c.summary}');
    }
    return zw.PalaceNaming.text(b.toString());
  }

  /// 宮位解讀內容：手機放在底部面板，寬螢幕放在右欄。run 包住會開新畫面的動作（面板先關再開）。
  List<Widget> _palaceDetail(Kb kb, zw.Palace p, void Function(VoidCallback) run) {
    final chart = _chart!;
    final opp = chart.palaces[(p.index + 6) % 12];
    final here = p.stars.where(kb.isMain).toList();
    final there = opp.stars.where(kb.isMain).toList();
    final combos = kb.combosFor(here, there);
    return [
            Text('${zw.pn(p.name)}（${p.zhi}${p.gan}）',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700)),
            if (_overlay != null)
              Text(
                [
                  for (final (l, per) in [
                    ('流時', _hourP),
                    ('流日', _dayP),
                    ('流月', _monthP)
                  ])
                    if (per != null) '$l ${zw.pn(per.nameAt(p.index))}',
                  '流年 ${zw.pn(_overlay!.annual.nameAt(p.index))}',
                  '大限 ${zw.pn(_overlay!.decade.nameAt(p.index))}',
                  '小限 ${zw.pn(_overlay!.small.nameAt(p.index))}',
                ].join('／'),
                style:
                    TextStyle(fontSize: 11, color: dk(const Color(0xFF888888))),
              ),
            if (_overlay != null)
              for (final (label, per) in [
                ('大限', _overlay!.decade),
                ('流年', _overlay!.annual),
                if (_monthP != null) ('流月', _monthP!),
                if (_dayP != null) ('流日', _dayP!),
                if (_hourP != null) ('流時', _hourP!),
              ])
                if (_periodHere(per, p).isNotEmpty)
                  Text('$label：${_periodHere(per, p).join('、')}',
                      style: TextStyle(
                          fontSize: 11, color: dk(const Color(0xFF888888)))),
            _palaceNoteBox(p),
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: [
              TextButton(
                  onPressed: () => run(() => _openFlying(p.index)),
                  child: const Text('宮干飛星／自化')),
              TextButton(
                  onPressed: () => run(() => _openSihuaTrace(p.index)),
                  child: const Text('四化追蹤鏈（追忌/追祿）')),
              TextButton(
                  onPressed: () => run(() => _openRelativePalace(p.name)),
                  child: const Text('以此宮轉宮')),
              TextButton(
                  key: const ValueKey('palace-time-stack'),
                  onPressed: () => run(() => _openTimeStack(kb, focus: p.index)),
                  child: const Text('時間疊盤')),
              SpeakButton(
                  label: '朗讀本宮',
                  text: () => _palaceSpeech(kb, p, combos)),
            ]),
            Text(zw.PalaceNaming.text(kb.palaceMeaning(p.name)?.summary ?? ''),
                style: const TextStyle(fontSize: 13, height: 1.6)),
            const SizedBox(height: 12),
            for (final s
                in p.stars.where((s) => kb.isMain(s) || kb.isSha(s)))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (kb.isSha(s) ? '煞星 ' : '') +
                          s +
                          (p.sihuaMarks[s] == null
                              ? ''
                              : '（${p.sihuaMarks[s]}）'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: kb.isSha(s)
                            ? dk(const Color(0xFFB3121B))
                            : dk(const Color(0xFF14508C)),
                      ),
                    ),
                    Text(zw.PalaceNaming.text(kb.starPalace(s, p.name)?.summary ?? ''),
                        style: const TextStyle(fontSize: 13, height: 1.7)),
                    if (kb.starPalace(s, p.name)?.raw['source'] case final Map src)
                      SourceLinks(source: src, teacher: '大耕'),
                  ],
                ),
              ),
            ..._shenshaAt(p),
            ..._yindongAt(p),
            ..._relationsAt(p),
            for (final (h, flow) in _patternsAt(p.index)) ...[
              const Divider(),
              Text('${_patternTag(h, flow)} ${h.name}（${h.kind}）',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _kindColor[h.kind])),
              const SizedBox(height: 4),
              Text(zw.PalaceNaming.text(h.reading),
                  style: const TextStyle(fontSize: 13, height: 1.7)),
              SourceLinks(source: h.source, onPlayVideo: _playCourseVideo),
            ],
            ..._teacherWidgets(p),
            TeacherCompareSection(palace: p.name, stars: p.stars, sihuaMarks: p.sihuaMarks),
            for (final c in combos) ...[
              const Divider(),
              Text('組合 ${c.title}',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: dk(const Color(0xFFB3862C)))),
              const SizedBox(height: 4),
              Text(zw.PalaceNaming.text(c.summary),
                  style: const TextStyle(fontSize: 13, height: 1.7)),
              if (c.notes.isNotEmpty)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('補充 ${c.notes.length} 段',
                      style: TextStyle(
                          fontSize: 12, color: dk(const Color(0xFF14508C)))),
                  children: [
                    for (final n in c.notes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(n,
                            style:
                                const TextStyle(fontSize: 12, height: 1.7)),
                      ),
                  ],
                ),
              Text('初階班 p${c.page}',
                  style: TextStyle(
                      fontSize: 10, color: dk(const Color(0xFFBBBBBB)))),
            ],
            ..._selfHuaAt(p),
            ..._twelveGodsAt(p),
    ];
  }

  void _openPalace(Kb kb, zw.Palace p) {
    _refresh(() => _selected = p.index);
    if (_wide) return; // 寬螢幕：右欄即時顯示，不開面板

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // 半透明遮罩，讓盤面高亮仍看得到
      barrierColor: dk(Colors.black12),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          builder: (context, controller) {
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: _palaceDetail(kb, p, (action) {
                Navigator.pop(context);
                action();
              }),
            );
          },
        );
      },
    ).whenComplete(() {
      if (mounted) _refresh(() => _selected = null);
    });
  }
}
