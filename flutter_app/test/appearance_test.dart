// 配色與深淺色（0.50.0）：每個主題淺深兩組、四化配色、配色頁、深色模式與主題一起套用
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/appearance_ui.dart';
import 'package:ziwei/board_style.dart';
import 'package:ziwei/board_themes_data.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

void main() {
  test('每個主題都有自己的淺色與深色版', () {
    expect(boardThemes.length, 10);
    final darkBoards = <Color>{};
    for (final k in boardThemes.keys) {
      final l = boardPalette(k, false), d = boardPalette(k, true);
      expect(l.tile, isNot(d.tile), reason: k);
      darkBoards.add(d.tile);
    }
    expect(darkBoards.length, greaterThan(6), reason: '深色不再一律同一套');
  });

  test('四化配色：預設跟隨主題，可另選；色弱友善不用紅綠', () {
    expect(huaSchemeOf({}), 'classic');
    expect(huaSchemeOf({'boardTheme': 'ink'}), 'mono');
    expect(huaSchemeOf({'boardTheme': 'ink', 'huaScheme': 'cvd'}), 'cvd');
    expect(huaSchemeOf({'huaScheme': 'nope'}), 'classic');
    final cvd = huaPaletteOf({'huaScheme': 'cvd'}, false);
    expect(cvd.hua('祿'), const Color(0xFF0072B2));
    expect(huaPaletteOf({}, false).layer('本命'), Color(huaSchemeColors['classic']!['light']!['layer.本命']!));
    expect(themeModeOf({'themeMode': 'dark'}), 'dark');
    expect(themeModeOf({}), 'system');
  });

  testWidgets('配色頁：選主題、明暗、四化與星曜顏色都寫入設定', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var settings = <String, dynamic>{};
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AppearanceSheet(
            settings: () => settings,
            onSave: (patch) async {
              settings = {...settings, ...patch}..removeWhere((k, v) => v == null);
            },
          ),
        ),
      ),
    ));
    expect(find.byKey(const ValueKey('preview-light')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-dark')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('appearance-theme-eyecare')));
    await tester.pumpAndSettle();
    expect(settings['boardTheme'], 'eyecare');
    expect(find.textContaining('暖色低藍光'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('appearance-mode')), matching: find.text('深色')));
    await tester.pumpAndSettle();
    expect(settings['themeMode'], 'dark');
    await tester.tap(find.byKey(const ValueKey('appearance-hua-cvd')));
    await tester.pumpAndSettle();
    expect(settings['huaScheme'], 'cvd');
    await tester.tap(find.byKey(const ValueKey('appearance-star-imperial')));
    await tester.pumpAndSettle();
    expect(settings['starPreset'], 'imperial');
    expect(settings['starColors'], {'major': '#6a1b9a', 'auspicious': '#d48806', 'inauspicious': '#cf1322', 'auxiliary': '#595959'});
    // 0.52.0 逐類自訂（與 PWA 同格式 starColors，從目前的顏色起改）
    await tester.ensureVisible(find.byKey(const ValueKey('appearance-starcolor-inauspicious-e65100')));
    await tester.tap(find.byKey(const ValueKey('appearance-starcolor-inauspicious-e65100')));
    await tester.pumpAndSettle();
    expect(settings.containsKey('starPreset'), isFalse);
    expect(settings['starColors'], {'major': '#6a1b9a', 'auspicious': '#d48806', 'inauspicious': '#e65100', 'auxiliary': '#595959'});
    expect(find.byKey(const ValueKey('appearance-star-custom')), findsOneWidget);
    expect(starPaletteOf(settings, false).inauspicious, const Color(0xFFE65100));
    expect(starPaletteOf(settings, true).inauspicious, isNot(const Color(0xFFE65100)), reason: '深色用主題的星曜色');
    await tester.tap(find.byKey(const ValueKey('appearance-star-theme')));
    await tester.pumpAndSettle();
    expect(settings.containsKey('starPreset'), isFalse);
    expect(settings.containsKey('starColors'), isFalse);
    expect(find.byKey(const ValueKey('appearance-star-custom')), findsNothing);
  });

  test('PWA 存的自訂星曜色（#rrggbb）在 App 讀得到，缺的類別用經典雅致', () {
    final p = starPaletteOf({'starColors': {'major': '#0958d9', 'auxiliary': 'bad'}}, false);
    expect(p.major, const Color(0xFF0958D9));
    expect(p.auxiliary, starPresets['classic']!.auxiliary);
    expect(customStarPalette({'starPreset': 'vibrant', 'starColors': {'major': '#000000'}}), isNull, reason: '有配色盤時以配色盤為準');
  });

  testWidgets('存檔的深色與紙色：App 頁面與盤面都用紙色的深色版', (tester) async {
    rootBundle.clear();
    addTearDown(() {
      themeNotifier.value = ThemeMode.system;
      boardThemeNotifier.value = 'default';
    });
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ZiweiApp(
        loadLibrary: () async => LibraryData(settings: {
              'leap': '本月',
              'leapRuleVersion': 2,
              'boardTheme': 'paper',
              'themeMode': 'dark',
            })));
    for (var i = 0; i < 20 && find.text('命宮').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(themeNotifier.value, ThemeMode.dark);
    final pal = boardPalette('paper', true);
    final ctx = tester.element(find.text('命宮').first);
    expect(Theme.of(ctx).brightness, Brightness.dark);
    expect(Theme.of(ctx).scaffoldBackgroundColor, pal.page);
    final tiles = tester.widgetList<Container>(find.byType(Container)).where((c) {
      final d = c.decoration;
      return d is BoxDecoration && d.color == pal.tile;
    });
    expect(tiles, isNotEmpty, reason: '宮格用紙色深色版的底色');
  });
}
