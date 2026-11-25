part of 'main.dart';

/// 時間疊盤解析（大耕進階班 p7–9 疊宮）：選尺度（大限到流時，三張盤一組）、看全盤重點與單一宮位的參考解析。
/// 流月、流日、流時預設用運限列選好的盤；也可以在這頁直接選農曆月、日、時辰（只在這頁看，不改運限列）。
extension _TimeStackUi on _ChartPageState {
  /// 目前運限列上可用的各層盤
  Map<String, zw.Period> _stackPeriods() => {
        if (_overlay != null) ...{
          '大限': _overlay!.decade,
          '流年': _overlay!.annual,
          '小限': _overlay!.small,
        },
        if (_monthP != null) '流月': _monthP!,
        if (_dayP != null) '流日': _dayP!,
        if (_hourP != null) '流時': _hourP!,
      };

  /// 主題報告用：主題宮（最上層）的三方四正・夾宮・暗合，與時間疊盤的疊併摘要
  List<Widget> _topicPalaceExtras(Kb kb, tp.TopicReport r, int month) {
    final chart = _chart;
    if (chart == null || r.palaces.isEmpty || r.palaces.first.steps.isEmpty) return const [];
    final idx = r.palaces.first.steps.first.index;
    final scale = r.scope == '流月' ? '流月' : (r.scope == '大限' ? '大限' : '流年');
    final ts = tst.timeStack(
        chart, scale, tst.stackPeriods(chart, r.year, month: scale == '流月' ? month : null));
    final lines = tst
        .stackReading(
          ts,
          idx,
          meaning: (p) => kb.palaceMeaning(p)?.summary ?? p,
          starPalace: (s, p) => kb.starPalace(s, p)?.summary,
          pn: zw.pn,
          rules: _overlayRules,
        )
        .where((l) => const {'head', 'pair', 'sign', 'note', 'rule'}.contains(l.$1));
    final muted = TextStyle(fontSize: 11, height: 1.5, color: dk(const Color(0xFF8A8378)));
    return [
      const SizedBox(height: 16),
      Text('${r.scope}${zw.pn(r.palaces.first.name)}的宮位四面與時間疊盤',
          key: const ValueKey('topic-palace-extras'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ..._relationsAt(chart.palaces[idx]),
      const Divider(),
      Text('時間疊盤（$scale 尺度，三張盤一組）', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      for (final (kind, text) in lines)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(zw.PalaceNaming.text(text),
              style: TextStyle(
                fontSize: kind == 'head' ? 13.5 : 12.5,
                height: 1.55,
                fontWeight: kind == 'head' || kind == 'pair' ? FontWeight.w600 : FontWeight.normal,
                color: kind == 'note'
                    ? dk(const Color(0xFF8A5A00))
                    : kind == 'rule'
                        ? dk(const Color(0xFF6B3FA0))
                        : null,
              )),
        ),
      Text('星曜解讀、輔星說法在完整頁；以上是參考整理，不是斷語。', style: muted),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const ValueKey('topic-open-time-stack'),
          onPressed: () {
            Navigator.pop(context);
            _openTimeStack(kb, focus: idx);
          },
          child: const Text('看完整時間疊盤'),
        ),
      ),
    ];
  }

  void _openTimeStack(Kb kb, {int? focus}) {
    List<String> usableOf(Map<String, zw.Period> ps) => [
          for (final e in tst.stackWindows.entries)
            if (e.value.every((w) => w == '本命' || ps[w] != null)) e.key
        ];
    final barPeriods = _stackPeriods();
    if (_overlay == null || usableOf(barPeriods).isEmpty) {
      _message('先排盤並選一個流年，才能看時間疊盤。');
      return;
    }
    final year = _overlay!.year;
    var scale = usableOf(barPeriods).last;
    int? cell = focus;
    // 頁內自選日期：own 為 false 時跟著運限列
    var own = false;
    int? pm, pd, ph;
    var pleap = false;
    final leapM = zw.leapMonthOf(year);
    final muted = TextStyle(fontSize: 11.5, height: 1.5, color: dk(const Color(0xFF8A8378)));
    const zhiHour = ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥'];
    _sheet<void>((ctx, setSheet) {
      final chart = _chart!;
      final periods =
          own ? tst.stackPeriods(chart, year, month: pm, day: pd, hourZhi: ph, leap: pleap) : barPeriods;
      final usable = usableOf(periods);
      if (!usable.contains(scale)) scale = usable.last;
      void pickMonth(String? v) => setSheet(() {
            own = true;
            pm = v == null ? null : int.parse(v.replaceFirst('閏', ''));
            pleap = v != null && v.startsWith('閏');
            pd = null;
            ph = null;
            scale = pm == null ? '流年' : '流月';
          });
      final today = zw.toLunar(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      final ts = tst.timeStack(chart, scale, periods);
      final topName = {for (final c in ts.cells) c.top.name: c.index};
      final idx = cell ?? topName['命宮']!;
      final lines = tst.stackReading(
        ts,
        idx,
        meaning: (p) => kb.palaceMeaning(p)?.summary ?? p,
        starPalace: (s, p) => kb.starPalace(s, p)?.summary,
        pn: zw.pn,
        natalStars: chart.palaces[idx].stars,
        auxPalace: (s, p) => tst.stackAuxText(_teach['star_palace|$s|$p'] ?? const []),
        rules: _overlayRules,
      );
      Color? colorOf(String kind) => switch (kind) {
            'head' => null,
            'note' => dk(const Color(0xFF8A5A00)),
            'rule' => dk(const Color(0xFF6B3FA0)),
            'src' => dk(const Color(0xFF8A8378)),
            _ => null,
          };
      return Column(
        key: const ValueKey('time-stack-sheet'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('時間疊盤解析', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text('三張盤一組：上面（時間單位小）是在乎與追求，下面是影響的基礎；大限到流時依大耕進階班 p7–9。', style: muted),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in tst.stackWindows.keys)
              ChoiceChip(
                key: ValueKey('time-stack-scale-$s'),
                label: Text(s),
                selected: s == scale,
                onSelected: usable.contains(s) ? (_) => setSheet(() => scale = s) : null,
              ),
          ]),
          Text('疊：${ts.window.reversed.join('・')}（由上而下）', style: muted),
          const SizedBox(height: 6),
          // 頁內選日期（$year 流年的農曆月、日、時辰），不改運限列
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            DropdownButton<String?>(
              key: const ValueKey('time-stack-month'),
              value: own && pm != null ? '${pleap ? '閏' : ''}$pm' : null,
              hint: const Text('流月'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('流月（不看）')),
                for (var m = 1; m <= 12; m++) ...[
                  DropdownMenuItem<String?>(value: '$m', child: Text('$m 月')),
                  if (leapM == m) DropdownMenuItem<String?>(value: '閏$m', child: Text('閏 $m 月')),
                ],
              ],
              onChanged: pickMonth,
            ),
            DropdownButton<int?>(
              key: const ValueKey('time-stack-day'),
              value: own ? pd : null,
              hint: const Text('流日'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('流日（不看）')),
                if (own && pm != null)
                  for (var d = 1; d <= zw.daysInLunarMonth(year, pm!, leap: pleap); d++)
                    DropdownMenuItem<int?>(value: d, child: Text('$d 日')),
              ],
              onChanged: own && pm != null
                  ? (v) => setSheet(() {
                        pd = v;
                        ph = null;
                        scale = v == null ? '流月' : '流日';
                      })
                  : null,
            ),
            DropdownButton<int?>(
              key: const ValueKey('time-stack-hour'),
              value: own ? ph : null,
              hint: const Text('流時'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('流時（不看）')),
                if (own && pd != null)
                  for (var h = 0; h < 12; h++) DropdownMenuItem<int?>(value: h, child: Text('${zhiHour[h]}時')),
              ],
              onChanged: own && pd != null
                  ? (v) => setSheet(() {
                        ph = v;
                        scale = v == null ? '流日' : '流時';
                      })
                  : null,
            ),
            if (today.year == year)
              TextButton(
                key: const ValueKey('time-stack-today'),
                onPressed: () => setSheet(() {
                  own = true;
                  pm = today.month;
                  pleap = today.isLeap;
                  pd = today.day;
                  ph = ((DateTime.now().hour + 1) ~/ 2) % 12;
                  scale = '流時';
                }),
                child: const Text('現在'),
              ),
            if (own)
              TextButton(
                key: const ValueKey('time-stack-follow-bar'),
                onPressed: () => setSheet(() {
                  own = false;
                  scale = usableOf(barPeriods).last;
                }),
                child: const Text('改回運限列'),
              ),
          ]),
          Text(
              own
                  ? '在這頁選的日期（$year 流年），不會改動盤面與運限列。'
                  : '目前跟著運限列；選流月、流日、流時可以看更細的尺度（只在這頁）。',
              style: muted),
          const SizedBox(height: 10),
          const Text('全盤重點', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          if (ts.highlights.isEmpty) Text('最上層沒有宮位出現四化或煞忌。', style: muted),
          for (final i in ts.highlights.take(6))
            InkWell(
              key: ValueKey('time-stack-hl-$i'),
              onTap: () => setSheet(() => cell = i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  '${ts.cells[i].top.layer}${zw.pn(ts.cells[i].top.name)}'
                  '（${ts.cells[i].layers.reversed.skip(1).map((x) => '${x.layer}${zw.pn(x.name)}').join('、')}）'
                  '：凶 ${ts.cells[i].badLayers} 層・吉 ${ts.cells[i].goodLayers} 層'
                  '${ts.cells[i].reverse ? '・逆反' : ''}${ts.cells[i].weak.isNotEmpty ? '・影響較小' : ''}',
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      fontWeight: i == idx ? FontWeight.w700 : FontWeight.normal,
                      color: ts.cells[i].badLayers > ts.cells[i].goodLayers
                          ? dk(const Color(0xFFB3121B))
                          : dk(const Color(0xFF0A7D32))),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text('看哪一宮（${ts.window.last}）', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final n in zw.palaceNames)
              if (topName[n] != null)
                ChoiceChip(
                  key: ValueKey('time-stack-focus-$n'),
                  label: Text(zw.pn(n), style: const TextStyle(fontSize: 12)),
                  selected: topName[n] == idx,
                  onSelected: (_) => setSheet(() => cell = topName[n]),
                ),
          ]),
          const Divider(),
          for (final (kind, text) in lines)
            Padding(
              padding: EdgeInsets.only(top: kind == 'head' ? 0 : 4),
              child: Text(
                zw.PalaceNaming.text(text),
                key: kind == 'head' ? const ValueKey('time-stack-head') : null,
                style: TextStyle(
                  fontSize: kind == 'head' ? 15 : (kind == 'src' ? 11 : 13),
                  height: 1.6,
                  fontWeight: kind == 'head' || kind == 'pair' ? FontWeight.w600 : FontWeight.normal,
                  color: colorOf(kind),
                ),
              ),
            ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openPalace(kb, chart.palaces[idx]);
            },
            child: const Text('開啟這一格的宮位詳情'),
          ),
        ],
      );
    });
  }
}
