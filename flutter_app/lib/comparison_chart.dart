import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'ziwei.dart' as zw;

class ComparisonChart extends StatelessWidget {
  const ComparisonChart({super.key, required this.chart, required this.name});
  final zw.Chart chart;
  final String name;
  @override
  Widget build(BuildContext context) {
    const positions = {
      5: (0, 0),
      6: (1, 0),
      7: (2, 0),
      8: (3, 0),
      4: (0, 1),
      9: (3, 1),
      3: (0, 2),
      10: (3, 2),
      2: (0, 3),
      1: (1, 3),
      0: (2, 3),
      11: (3, 3)
    };
    return SizedBox(
        width: 340,
        height: 450,
        child: Column(children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(
              '${chart.birthY}-${chart.birthM}-${chart.birthD} ${chart.birthTime} ${chart.gender}',
              style: const TextStyle(fontSize: 12)),
          Expanded(child: LayoutBuilder(builder: (ctx, size) {
            final w = size.maxWidth / 4, h = size.maxHeight / 4;
            return Stack(children: [
              for (final p in chart.palaces)
                Positioned(
                    left: positions[p.index]!.$1 * w,
                    top: positions[p.index]!.$2 * h,
                    width: w,
                    height: h,
                    child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                            border: Border.all(color: dk(Colors.grey), width: .5)),
                        child: Column(children: [
                          Text(zw.pn(p.name),
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                          Expanded(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                      p.stars
                                              .where(zw.mainStars.contains)
                                              .isEmpty
                                          ? '空宮'
                                          : p.stars
                                              .where(zw.mainStars.contains)
                                              .map((s) =>
                                                  '$s${p.sihuaMarks[s] ?? ''}')
                                              .join('\n'),
                                      textAlign: TextAlign.center))),
                          Text('${p.gan}${p.zhi}',
                              style: const TextStyle(fontSize: 9)),
                        ]))),
              Positioned(
                  left: w,
                  top: h,
                  width: w * 2,
                  height: h * 2,
                  child: Center(
                      child: Text(
                          '${chart.bureau}\n命宮 ${zw.zhiChars[chart.mingIndex]}\n身宮 ${zw.zhiChars[chart.shenIndex]}',
                          textAlign: TextAlign.center))),
            ]);
          })),
        ]));
  }
}
