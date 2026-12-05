import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/share_templates.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  group('ShareCardTemplate 分享海報版型測試', () {
    final chart = zw.chartFromSolar(
      1990, 7, 12, 4, 56,
      '男',
    );

    testWidgets('現代高雅風 (modern_card) 正常渲染', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareCardTemplate(
              chart: chart,
              templateType: 'modern_card',
              privacyMode: false,
              palaceNotes: const {'命宮': '心志堅定，開創格局'},
            ),
          ),
        ),
      ));
      expect(find.text('紫微斗數・命格詳批'), findsOneWidget);
      expect(find.text('【 命宮主星格局 】'), findsOneWidget);
      expect(find.textContaining('心志堅定'), findsOneWidget);
    });

    testWidgets('古典水墨風 (ink) 正常渲染', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareCardTemplate(
              chart: chart,
              templateType: 'ink',
              privacyMode: true,
            ),
          ),
        ),
      ));
      expect(find.text('紫微斗數・命格玄覽'), findsOneWidget);
      expect(find.text('古籍今用・太極墨韻'), findsOneWidget);
      expect(find.text('大耕審定'), findsOneWidget);
      expect(find.textContaining('某君（隱私模式）'), findsOneWidget);
    });

    testWidgets('深色科技星空風 (starry) 正常渲染', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareCardTemplate(
              chart: chart,
              templateType: 'starry',
              privacyMode: false,
            ),
          ),
        ),
      ));
      expect(find.text('紫微星河・宇宙全息命圖'), findsOneWidget);
      expect(find.text('COSMIC ZIWEI MATRIX SYSTEM'), findsOneWidget);
      expect(find.text('【 核心能量星譜 】'), findsOneWidget);
    });

    testWidgets('紫微帝闕金版 (royal) 正常渲染', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareCardTemplate(
              chart: chart,
              templateType: 'royal',
              privacyMode: false,
            ),
          ),
        ),
      ));
      expect(find.text('紫微帝闕・至尊命圖'), findsOneWidget);
      expect(find.text('IMPERIAL PALACE ZIWEI DOUSHU'), findsOneWidget);
      expect(find.text('【 命宮紫微帝闕格局 】'), findsOneWidget);
    });

    testWidgets('青竹幽蘭淡雅風 (bamboo) 正常渲染', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareCardTemplate(
              chart: chart,
              templateType: 'bamboo',
              privacyMode: true,
            ),
          ),
        ),
      ));
      expect(find.text('青竹幽蘭・身心安和圖'), findsOneWidget);
      expect(find.text('BAMBOO & ORCHID HARMONY'), findsOneWidget);
      expect(find.text('【 命身心性本質 】'), findsOneWidget);
    });

    testWidgets('硃砂曜石暗黑風 (obsidian) 正常渲染', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareCardTemplate(
              chart: chart,
              templateType: 'obsidian',
              privacyMode: false,
            ),
          ),
        ),
      ));
      expect(find.text('曜石硃砂・破局轉運策'), findsOneWidget);
      expect(find.text('CINNABAR OBSIDIAN BREAKTHROUGH'), findsOneWidget);
      expect(find.text('【 破局開創星曜 】'), findsOneWidget);
    });

    testWidgets('四宮長圖 (four_palaces) 正常渲染', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareCardTemplate(
              chart: chart,
              templateType: 'four_palaces',
              privacyMode: false,
            ),
          ),
        ),
      ));
      expect(find.text('三方四正・核心格局詳析'), findsOneWidget);
    });
  });
}
