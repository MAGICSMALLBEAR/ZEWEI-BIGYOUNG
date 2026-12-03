part of 'main.dart';

Map<ss.ShenshaKind, Color> get _shenshaColor => {
  ss.ShenshaKind.good: dk(const Color(0xFF107C41)),
  ss.ShenshaKind.bad: dk(const Color(0xFFB3121B)),
  ss.ShenshaKind.neutral: dk(const Color(0xFF7A209E)),
};

extension _ShenshaUi on _ChartPageState {
  /// 宮位面板中的雜曜段落
  List<Widget> _shenshaAt(zw.Palace p) {
    final names = ss.shenshaByPalace(_chart!, includeExtended: _showExtendedStars)[p.index];
    if (names.isEmpty) return const [];
    return [
      const Divider(),
      const Text('神煞雜曜',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      for (final n in names)
        _shenshaLine(ss.shenshaByName[n]!,
            brightness: zw.starBrightness(n, p.index, _chart!.school.brightnessSchool)),
      Text('雜曜力量輕，輔助判斷，以主星四化為主。',
          style: TextStyle(fontSize: 10, color: dk(const Color(0xFFBBBBBB)))),
      const SizedBox(height: 4),
    ];
  }

  Widget _shenshaLine(ss.ShenshaInfo info, {String? prefix, String? brightness}) {
    final tags = [info.kindLabel, if (brightness != null && brightness.isNotEmpty) brightness].join('・');
    return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text.rich(
          TextSpan(children: [
            if (prefix != null)
              TextSpan(
                  text: '$prefix  ',
                  style: TextStyle(color: dk(const Color(0xFF888888)))),
            TextSpan(
                text: '${info.name}（$tags）',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _shenshaColor[info.kind])),
            TextSpan(text: ' ${zw.PalaceNaming.text(info.meaning)}'),
          ]),
          style: const TextStyle(fontSize: 12.5, height: 1.6),
        ),
      );
  }

  /// 宮位面板中的十二神段落（本命四組；選了流年再加流年歲前、將前）
  List<Widget> _twelveGodsAt(zw.Palace p) {
    final gods = ss.twelveGodsOf(_chart!);
    final sv = _overlay;
    Widget line(String label, String name, String meaning, String group) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: '$label  ',
                  style: TextStyle(color: dk(const Color(0xFF888888)))),
              TextSpan(
                  text: DisplayNames.annotated(group, name),
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: dk(const Color(0xFF8A6D3B)))),
              TextSpan(text: ' ${zw.PalaceNaming.text(meaning)}'),
            ]),
            style: const TextStyle(fontSize: 12.5, height: 1.6),
          ),
        );
    return [
      const Divider(),
      const Text('十二神',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      for (final g in ss.twelveGodGroups)
        line(g.label, gods[g.key]![p.index],
            ss.twelveGodMeaning(g.key, gods[g.key]![p.index]), g.key),
      if (sv != null) ...[
        line('${sv.year}流年歲前', ss.suiqianOf(sv.annual.zhi)[p.index],
            ss.twelveGodMeaning('suiqian', ss.suiqianOf(sv.annual.zhi)[p.index]), 'suiqian'),
        line('${sv.year}流年將前', ss.jiangqianOf(sv.annual.zhi)[p.index],
            ss.twelveGodMeaning('jiangqian', ss.jiangqianOf(sv.annual.zhi)[p.index]), 'jiangqian'),
      ],
      Text('十二神力量輕，輔助判斷，以主星四化為主。',
          style: TextStyle(fontSize: 10, color: dk(const Color(0xFFBBBBBB)))),
      const SizedBox(height: 4),
    ];
  }

  /// 全盤雜曜落宮一覽：依宮位或依星曜檢視
  void _openShenshaTable() {
    final chart = _chart!;
    final pos = ss.shenshaOf(chart);
    final gods = ss.twelveGodsOf(chart);
    var byStar = false;
    _sheet<void>((context, setSheet) {
      final byPalace = ss.shenshaByPalace(chart);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('神煞雜曜與十二神一覽',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(
            '${chart.yearGz}年 農曆${chart.month}月${chart.lunar.day}日 ${zw.zhiChars[chart.hourZhiIndex]}時；命主${ss.mingZhu(chart)}、身主${ss.shenZhu(chart)}；依《紫微斗數全書》安星法',
            style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('依宮位')),
            ButtonSegment(value: true, label: Text('依星曜')),
          ],
          selected: {byStar},
          onSelectionChanged: (v) => setSheet(() => byStar = v.first),
        ),
        const SizedBox(height: 8),
        if (!byStar)
          for (var k = 0; k < 12; k++) ...[
            () {
              final i = (chart.mingIndex - k) % 12; // 命宮起逆排
              final p = chart.palaces[i];
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 2),
                      child: Text('${zw.pn(p.name)}（${p.gan}${p.zhi}）',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                    Text(
                        '十二神：${[for (final g in ss.twelveGodGroups) DisplayNames.annotated(g.key, gods[g.key]![i])].join('、')}',
                        style: TextStyle(
                            fontSize: 12, color: dk(const Color(0xFF8A6D3B)))),
                    if (byPalace[i].isEmpty)
                      Text('（無）',
                          style: TextStyle(
                              fontSize: 12, color: dk(const Color(0xFFAAAAAA)))),
                    for (final n in byPalace[i])
                      _shenshaLine(ss.shenshaByName[n]!),
                  ]);
            }(),
          ]
        else
          for (final info in ss.shenshaList)
            _shenshaLine(info,
                prefix:
                    '${zw.pn(chart.palaces[pos[info.name]!].name)}・${zw.zhiChars[pos[info.name]!]}'),
      ]);
    });
  }
}
