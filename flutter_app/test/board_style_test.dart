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

      // 0.50.0：預設跟隨盤面主題；淺色可另選配色盤，深色一律用主題的深色星曜色
      final theme = starPaletteOf({}, false);
      expect(theme.major, boardPalette('default', false).mainStar);
      expect(theme.auspicious, boardPalette('default', false).good);
      expect(starPaletteOf({'starPreset': 'classic'}, false).major, const Color(0xFF212121));

      final imperial = starPaletteOf({'starPreset': 'imperial'}, false);
      expect(imperial.major, const Color(0xFF6A1B9A));
      expect(starPaletteOf({'starPreset': 'imperial'}, true).major, boardPalette('default', true).mainStar);

      final dark = starPaletteOf({'boardTheme': 'paper'}, true);
      expect(dark.major, boardPalette('paper', true).mainStar);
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
