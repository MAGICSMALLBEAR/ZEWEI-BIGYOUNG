part of 'main.dart';

/// 時間疊盤解析（大耕進階班 p7–9 疊宮）：選尺度（大限到流時，三張盤一組）、看全盤重點與單一宮位的參考解析。
/// 流月、流日、流時用運限列選好的盤，換年分界、閏月、晚子時與斗君規則都與盤面一致。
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

  void _openTimeStack(Kb kb, {int? focus}) {
    final periods = _stackPeriods();
    final usable = [
      for (final e in tst.stackWindows.entries)
        if (e.value.every((w) => w == '本命' || periods[w] != null)) e.key
    ];
    if (usable.isEmpty) {
      _message('先排盤並選一個流年，才能看時間疊盤。');
      return;
    }
    var scale = usable.last;
    int? cell = focus;
    const muted = TextStyle(fontSize: 11.5, height: 1.5, color: Color(0xFF8A8378));
    _sheet<void>((ctx, setSheet) {
      final chart = _chart!;
      final ts = tst.timeStack(chart, scale, periods);
      final topName = {for (final c in ts.cells) c.top.name: c.index};
      final idx = cell ?? topName['命宮']!;
      final lines = tst.stackReading(
        ts,
        idx,
        meaning: (p) => kb.palaceMeaning(p)?.summary ?? p,
        starPalace: (s, p) => kb.starPalace(s, p)?.summary,
        pn: zw.pn,
      );
      Color? colorOf(String kind) => switch (kind) {
            'head' => null,
            'note' => const Color(0xFF8A5A00),
            'src' => const Color(0xFF8A8378),
            _ => null,
          };
      return Column(
        key: const ValueKey('time-stack-sheet'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('時間疊盤解析', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const Text('三張盤一組：上面（時間單位小）是在乎與追求，下面是影響的基礎；大限到流時依大耕進階班 p7–9。', style: muted),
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
          if (usable.length < tst.stackWindows.length)
            const Text('流月、流日、流時要先在運限列選好，才能看更細的尺度。', style: muted),
          const SizedBox(height: 10),
          const Text('全盤重點', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          if (ts.highlights.isEmpty) const Text('最上層沒有宮位出現四化或煞忌。', style: muted),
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
                          ? const Color(0xFFB3121B)
                          : const Color(0xFF0A7D32)),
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
