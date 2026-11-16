// 童限（《紫微斗數全書》安童限訣）：起大限前依虛歲取命、財、疾、夫、福、官
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/chart_text.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('虛歲 1 到局數減 1 依序取命宮、財帛、疾厄…；入大限後回傳 null', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男'); // 金四局：4 歲起大限
    expect(c.bureauNumber, 4);
    String at(int age) => c.palaces[zw.tongxianOf(c, age)!.mingIndex].name;
    expect([at(1), at(2), at(3)], ['命宮', '財帛', '疾厄']);
    expect(zw.tongxianOf(c, 4), isNull);
    expect(zw.tongxianOf(c, 0), isNull);
    final t = zw.tongxianOf(c, 3)!;
    final p = c.palaces[t.mingIndex];
    expect(t.kind, '童限');
    expect(t.label, '童限 虛歲3');
    expect(t.gz, '${p.gan}${p.zhi}');
    expect(t.sihuaMap, zw.sihuaOf(zw.ganChars.indexOf(p.gan), c.geng, c.school));
    expect(t.names[t.mingIndex], '命宮');
  });

  test('疊出生年不再出錯：大限層是童限，命盤文字標成童限', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final ov = zw.overlay(c, c.lunar.year);
    expect(ov.decade.kind, '童限');
    expect(zw.decadeOf(c, 4).kind, '大限');
    final t = chartText(c, periods: [ov.decade, ov.annual, ov.small], year: ov.year, age: ov.age);
    expect(t, contains('童限：虛歲1（${c.ming.gan}${c.ming.zhi}），童限命宮在${c.ming.zhi}（本命命宮）'));
    expect(t, contains('童限四化：'));
  });

  test('水二局只有虛歲 1 是童限', () {
    for (var y = 1960; y < 2000; y++) {
      final c = zw.chartFromSolar(y, 3, 10, 8, 0, '女');
      if (c.bureauNumber != 2) continue;
      expect(zw.tongxianOf(c, 1), isNotNull);
      expect(zw.tongxianOf(c, 2), isNull);
      return;
    }
    fail('找不到水二局的盤');
  });
}
