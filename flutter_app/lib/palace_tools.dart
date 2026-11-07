import 'ziwei.dart' as zw;

class FlyingMark {
  FlyingMark(this.source, this.target, this.hua, this.star);
  final int source, target;
  final String hua, star;
  bool get self => source == target;
}

List<FlyingMark> flyingFrom(zw.Chart chart, int source) {
  if (source < 0 || source > 11) throw RangeError.range(source, 0, 11);
  final gan = zw.ganChars.indexOf(chart.palaces[source].gan);
  final stars = zw.sihuaQuad(gan, chart.geng);
  return [
    for (var k = 0; k < 4; k++)
      FlyingMark(
          source,
          chart.palaces.firstWhere((p) => p.stars.contains(stars[k])).index,
          ['祿', '權', '科', '忌'][k],
          stars[k])
  ];
}

List<FlyingMark> flyingInto(zw.Chart chart, int target) => [
      for (var i = 0; i < 12; i++)
        ...flyingFrom(chart, i).where((m) => m.target == target),
    ];
