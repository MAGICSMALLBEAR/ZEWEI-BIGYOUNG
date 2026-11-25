// 0.52.0 深色模式換色與箭頭跟著四化配色
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/arrow_style.dart';
import 'package:ziwei/board_style.dart';
import 'package:ziwei/dark_adapt.dart';

double _lum(Color c) => c.computeLuminance();

void main() {
  tearDown(() => dkDark = false);

  test('淺色模式原樣；深色模式淺底變深、深字變淺，保留色相與透明度', () {
    dkDark = false;
    expect(dk(const Color(0xFFFFF8E1)), const Color(0xFFFFF8E1));
    dkDark = true;
    expect(_lum(dk(Colors.white)), lessThan(0.05));
    expect(_lum(dk(const Color(0xFFB3121B))), greaterThan(0.2), reason: '深紅字在深底要看得到');
    final pale = HSLColor.fromColor(const Color(0xFFE8F5E9)), flipped = HSLColor.fromColor(dk(const Color(0xFFE8F5E9)));
    expect((pale.hue - flipped.hue).abs(), lessThan(2));
    expect(dk(Colors.black.withValues(alpha: 0.3)).a, closeTo(0.3, 0.01));
    expect(dk(Colors.transparent), Colors.transparent);
  });

  test('飛星箭頭：沒自訂顏色時跟著四化配色，自訂過就照自訂', () {
    final cvd = huaPaletteOf({'huaScheme': 'cvd'}, false);
    const plain = ArrowStyle();
    expect(plain.customColors, isFalse);
    expect(plain.followHua(cvd.hua).color('祿'), cvd.hua('祿'));
    final mine = plain.copyWith(colors: {...defaultHuaColors, '忌': const Color(0xFFE91E63)});
    expect(mine.customColors, isTrue);
    expect(mine.followHua(cvd.hua).color('忌'), const Color(0xFFE91E63));
    expect(mine.followHua(cvd.hua).color('祿'), defaultHuaColors['祿']);
  });
}
