import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/board_style.dart';

void main() {
  group('BoardStyle 盤面邊框與星曜配色測試', () {
    test('宮位邊框樣式正常判定', () {
      expect(boardBorderStyles.length, 4);
      expect(boardBorderStyles['classic'], '經典實線');
      expect(boardBorderStyles['rounded'], '圓角卡片');
      expect(boardBorderStyles['traditional'], '古典雙線');
      expect(boardBorderStyles['minimal'], '簡約無框');

      expect(borderStyleOf({}), 'classic');
      expect(borderStyleOf({'boardBorderStyle': 'rounded'}), 'rounded');
      expect(borderStyleOf({'boardBorderStyle': 'traditional'}), 'traditional');
      expect(borderStyleOf({'boardBorderStyle': 'minimal'}), 'minimal');
      expect(borderStyleOf({'boardBorderStyle': 'unknown'}), 'classic');
    });

    test('星曜配色盤主題正常取得', () {
      expect(starPresets.length, 4);
      expect(starPresets.containsKey('classic'), isTrue);
      expect(starPresets.containsKey('imperial'), isTrue);
      expect(starPresets.containsKey('vibrant'), isTrue);
      expect(starPresets.containsKey('darkGold'), isTrue);

      final classic = starPaletteOf({}, false);
      expect(classic.major, const Color(0xFF212121));
      expect(classic.auspicious, const Color(0xFF1976D2));
      expect(classic.inauspicious, const Color(0xFFC62828));

      final imperial = starPaletteOf({'starPreset': 'imperial'}, false);
      expect(imperial.major, const Color(0xFF6A1B9A));

      final dark = starPaletteOf({}, true);
      expect(dark.major, const Color(0xFFE8E8E8));
    });

    test('六吉星與六煞星清單完整', () {
      expect(auspiciousStars.contains('左輔'), isTrue);
      expect(auspiciousStars.contains('右弼'), isTrue);
      expect(auspiciousStars.contains('文昌'), isTrue);
      expect(auspiciousStars.contains('文曲'), isTrue);
      expect(auspiciousStars.contains('天魁'), isTrue);
      expect(auspiciousStars.contains('天鉞'), isTrue);

      expect(inauspiciousStars.contains('擎羊'), isTrue);
      expect(inauspiciousStars.contains('陀羅'), isTrue);
      expect(inauspiciousStars.contains('火星'), isTrue);
      expect(inauspiciousStars.contains('鈴星'), isTrue);
      expect(inauspiciousStars.contains('地空'), isTrue);
      expect(inauspiciousStars.contains('地劫'), isTrue);
    });
  });
}
