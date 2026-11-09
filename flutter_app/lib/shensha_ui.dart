part of 'main.dart';

const Map<ss.ShenshaKind, Color> _shenshaColor = {
  ss.ShenshaKind.good: Color(0xFF107C41),
  ss.ShenshaKind.bad: Color(0xFFB3121B),
  ss.ShenshaKind.neutral: Color(0xFF7A209E),
};

extension _ShenshaUi on _ChartPageState {
  /// 宮位面板中的雜曜段落
  List<Widget> _shenshaAt(zw.Palace p) {
    final names = ss.shenshaByPalace(_chart!)[p.index];
    if (names.isEmpty) return const [];
    return [
      const Divider(),
      const Text('神煞雜曜',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      for (final n in names) _shenshaLine(ss.shenshaByName[n]!),
      const Text('雜曜力量輕，輔助判斷，以主星四化為主。',
          style: TextStyle(fontSize: 10, color: Color(0xFFBBBBBB))),
      const SizedBox(height: 4),
    ];
  }

  Widget _shenshaLine(ss.ShenshaInfo info, {String? prefix}) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text.rich(
          TextSpan(children: [
            if (prefix != null)
              TextSpan(
                  text: '$prefix  ',
                  style: const TextStyle(color: Color(0xFF888888))),
            TextSpan(
                text: '${info.name}（${info.kindLabel}）',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _shenshaColor[info.kind])),
            TextSpan(text: ' ${info.meaning}'),
          ]),
          style: const TextStyle(fontSize: 12.5, height: 1.6),
        ),
      );

  /// 全盤雜曜落宮一覽：依宮位或依星曜檢視
  void _openShenshaTable() {
    final chart = _chart!;
    final pos = ss.shenshaOf(chart);
    var byStar = false;
    _sheet<void>((context, setSheet) {
      final byPalace = ss.shenshaByPalace(chart);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('神煞雜曜落宮一覽',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(
            '${chart.yearGz}年 農曆${chart.month}月${chart.lunar.day}日 ${zw.zhiChars[chart.hourZhiIndex]}時；依《紫微斗數全書》安星法',
            style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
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
                      child: Text('${p.name}（${p.gan}${p.zhi}）',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                    if (byPalace[i].isEmpty)
                      const Text('（無）',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFFAAAAAA))),
                    for (final n in byPalace[i])
                      _shenshaLine(ss.shenshaByName[n]!),
                  ]);
            }(),
          ]
        else
          for (final info in ss.shenshaList)
            _shenshaLine(info,
                prefix:
                    '${chart.palaces[pos[info.name]!].name}・${zw.zhiChars[pos[info.name]!]}'),
      ]);
    });
  }
}
