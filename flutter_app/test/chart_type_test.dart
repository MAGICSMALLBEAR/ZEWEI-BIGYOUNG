import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/chart_type.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('盤型：命宮、身宮、五行局與原盤一致', () {
    for (final (y, m, d, h, g) in const [
      (1990, 7, 12, 4, '男'),
      (1983, 11, 24, 15, '女'),
      (2001, 6, 1, 9, '男'),
      (1966, 2, 20, 19, '女'),
      (2023, 3, 5, 1, '男'),
    ]) {
      final c = zw.chartFromSolar(y, m, d, h, 10, g);
      final t = ChartType.of(c);
      expect(t.mingIndex, c.mingIndex, reason: '$y-$m-$d 命宮');
      expect(t.shenIndex, c.shenIndex, reason: '$y-$m-$d 身宮');
      expect(t.bureau, c.bureau, reason: '$y-$m-$d 五行局');
      expect(t.valid, isTrue);
      expect(ChartType.hourFor(t.mingIndex, t.month), t.hourZhi);
      expect(ChartType.monthFor(t.mingIndex, t.hourZhi), t.month);
    }
  });

  test('找同盤型：原生辰在結果裡，每筆排出來都是同盤型', () {
    for (final (y, m, d, h, g, school) in [
      (1990, 7, 12, 4, '男', const zw.School()),
      (1983, 11, 24, 15, '女', const zw.School(leap: '下月')),
      (1966, 2, 3, 19, '女', const zw.School(yearSwitch: '立春')),
      (1987, 7, 30, 9, '男', const zw.School(leap: '本月')), // 農曆閏六月
    ]) {
      final c = zw.chartFromSolar(y, m, d, h, 10, g, school: school);
      final t = ChartType.of(c);
      final hits = findSameType(t, fromYear: y - 70, toYear: y + 70, school: school);
      expect(hits.any((e) => e.y == y && e.m == m && e.d == d && e.hourZhi == c.hourZhiIndex), isTrue,
          reason: '$y-$m-$d 應找得到自己');
      for (final e in hits) {
        final x = zw.chartFromSolar(e.y, e.m, e.d, e.hour, e.minute, g, school: school);
        expect(ChartType.of(x), t, reason: '${e.dateText} ${e.hourText}');
      }
      // 年干支每 60 年一輪：140 年內至少兩輪
      expect({for (final e in hits) e.lunar.year}.length, greaterThanOrEqualTo(2));
    }
  });

  test('撥盤：任何年干、命宮、紫微組合修正後都排得出代表生辰', () {
    for (var g = 0; g < 10; g++) {
      for (var ming = 0; ming < 12; ming += 5) {
        for (var z = 0; z < 12; z += 4) {
          final t = ChartType(
            yearGan: g,
            yearZhi: g % 12,
            gender: g.isEven ? '男' : '女',
            month: 3,
            hourZhi: ChartType.hourFor(ming, 3),
            ziweiIndex: z,
          ).normalized();
          expect(t.valid, isTrue);
          expect(t.mingIndex, ming);
          final hit = representativeOf(t, aroundYear: 1990);
          expect(hit, isNotNull, reason: t.label);
          final c = zw.chartFromSolar(hit!.y, hit.m, hit.d, hit.hour, hit.minute, t.gender);
          expect(ChartType.of(c), t, reason: t.label);
          expect((hit.y - 1990).abs(), lessThanOrEqualTo(31));
        }
      }
    }
  });

  test('紫微在每個局可安的位置與年支選項', () {
    for (final b in zw.bureauNum.keys) {
      final days = ChartType.ziweiDays(b);
      expect(days.values.expand((e) => e).length, 30);
    }
    expect(ChartType.yearZhiOptions(7), [1, 3, 5, 7, 9, 11]); // 辛：丑卯巳未酉亥
    expect(ChartType.yearZhiOptions(0), [0, 2, 4, 6, 8, 10]);
  });
}
