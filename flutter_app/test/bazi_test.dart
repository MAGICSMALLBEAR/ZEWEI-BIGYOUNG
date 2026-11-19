import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/bazi.dart';
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('節氣時刻（VSOP87D）與官方交節時刻（東八區）誤差在 1 分鐘內', () {
    // 中央氣象署／香港天文台公布的交節時刻（東八區）
    final official = {
      (1990, '立春'): DateTime.utc(1990, 2, 4, 10, 14),
      (2000, '立春'): DateTime.utc(2000, 2, 4, 20, 40),
      (2024, '立春'): DateTime.utc(2024, 2, 4, 16, 27),
      (2024, '春分'): DateTime.utc(2024, 3, 20, 11, 6),
      (2024, '夏至'): DateTime.utc(2024, 6, 21, 4, 51),
      (2024, '秋分'): DateTime.utc(2024, 9, 22, 20, 44),
      (2024, '冬至'): DateTime.utc(2024, 12, 21, 17, 20),
      (2025, '立春'): DateTime.utc(2025, 2, 3, 22, 10),
      (2026, '立春'): DateTime.utc(2026, 2, 4, 4, 2),
    };
    official.forEach((k, want) {
      final got = solarTermsAround(k.$1)
          .firstWhere((t) => t.name == k.$2 && t.at.year == k.$1)
          .at;
      expect(got.difference(want).inMinutes.abs(), lessThanOrEqualTo(1),
          reason: '$k：$got vs $want');
    });
  });

  test('nearestJie 與節氣交界前後四柱差異計算正確', () {
    final nearLichun = nearestJie(DateTime.utc(2024, 2, 4, 16, 20));
    expect(nearLichun.term.name, '立春');
    expect(nearLichun.isLichun, isTrue);
    expect(nearLichun.signedMinutes, inInclusiveRange(-10, -5));
    expect(formatTermOffset('立春', nearLichun.signedMinutes), startsWith('生於立春交節前'));
    expect(solarTermPrecisionNote(2024), contains('±1 分鐘'));
    expect(solarTermPrecisionNote(1750), contains('ΔT'));

    final pre = zw.chartFromSolar(2024, 2, 4, 16, 20, '男');
    final post = zw.chartFromSolar(2024, 2, 4, 16, 35, '男');
    expect(changedPillarLabels(baziPillars(pre), baziPillars(post)),
        ['年柱', '月柱']);
  });

  test('納音全名的五行與排盤用的納音五行一致', () {
    for (var i = 0; i < 60; i++) {
      final p = (i % 10, i % 12);
      expect(nayinName(p).substring(2), zw.nayinOf(p.$1, p.$2), reason: gz(p));
    }
  });

  test('四柱沿用教材截圖（年月依農曆），八字以節氣交接', () {
    // 簡少年講義 p106：紫微、八字一致
    final a = zw.chartFromSolar(1983, 11, 24, 15, 50, '女');
    expect(pillarsText(ex.pillars(a)), '癸亥 癸亥 丙辰 丙申');
    expect(pillarsText(baziPillars(a)), '癸亥 癸亥 丙辰 丙申');
    expect(nayinText(ex.pillars(a)), '大海水 大海水 沙中土 山下火');

    // 簡少年講義 p112：農曆十月，但已過大雪 → 八字月柱為子月
    final b = zw.chartFromSolar(1995, 12, 8, 0, 1, '女');
    expect(pillarsText(ex.pillars(b)), '乙亥 丁亥 癸酉 壬子');
    expect(pillarsText(baziPillars(b)), '乙亥 戊子 癸酉 壬子');
    expect(birthTerm(b).previous.name, '大雪');
  });

  test('立春後、春節前出生：八字換年，紫微仍是前一年', () {
    final c = zw.chartFromSolar(2024, 2, 5, 12, 0, '男');
    expect(pillarsText(ex.pillars(c)).substring(0, 5), '癸卯 乙丑');
    expect(pillarsText(baziPillars(c)).substring(0, 5), '甲辰 丙寅');
    expect(baziPillars(c).sublist(2), ex.pillars(c).sublist(2));
    final t = birthTerm(c);
    expect((t.previous.name, t.next.name), ('立春', '雨水'));
    expect(t.nearJie, isFalse);
    expect(birthTermText(t), startsWith('生於立春後 '));

    // 立春前一小時內：仍算前一年，並提示月柱可能有誤差
    final d = zw.chartFromSolar(2024, 2, 4, 16, 0, '男');
    expect(pillarsText(baziPillars(d)).substring(0, 5), '癸卯 乙丑');
    expect(birthTerm(d).nearJie, isTrue);
  });
}
