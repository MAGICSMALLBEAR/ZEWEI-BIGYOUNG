import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/companion.dart';
import 'package:ziwei/companion_ui.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  group('CompanionController 伴侶系統測試', () {
    late CompanionController controller;

    setUp(() {
      controller = CompanionController.instance;
      controller.onPersist = null;
      controller.applySettings({});
      controller.closeBubble();
    });

    test('7 位核心伴侶資料齊全', () {
      expect(CompanionController.characters.length, 7);
      const expected = [
        'xiaogeng',
        'wenqu_cat',
        'xuanjia_turtle',
        'golden_crow',
        'moon_rabbit',
        'master_gengyun',
        'fortune_fox'
      ];
      for (final id in expected) {
        expect(CompanionController.characters.containsKey(id), isTrue);
        final c = CompanionController.characters[id]!;
        expect(c.name.isNotEmpty, isTrue);
        expect(c.title.isNotEmpty, isTrue);
        expect(c.star.isNotEmpty, isTrue);
        expect(c.intro.isNotEmpty, isTrue);
        expect(c.voicePitch > 0, isTrue);
        expect(c.voiceRate > 0, isTrue);
      }
    });

    test('切換伴侶角色', () {
      controller.setCompanion('xuanjia_turtle');
      expect(controller.activeId, 'xuanjia_turtle');
      expect(controller.active.name, '玄甲阿龜');
      expect(controller.state, CompanionState.happy);
      expect(controller.bubbleOpen, isTrue);
      expect(controller.currentTip, contains('玄甲阿龜'));
    });

    test('點選宮位觸發錦囊與四化情境（含 sihuaMarks、祿存防誤判、overlay）', () {
      controller.setCompanion('golden_crow');

      // 1. 直接帶化祿字串
      final luPalace = zw.Palace(2, '寅', '甲', '財帛宮')..stars = ['武曲', '化祿'];
      controller.onPalaceTap(luPalace, null);
      expect(controller.state, CompanionState.happy);
      expect(controller.currentTip, contains('金烏報喜'));
      expect(controller.currentTip, contains('化祿'));

      // 2. 真實排盤格式：sihuaMarks 含忌
      final natalJiPalace = zw.Palace(4, '辰', '乙', '官祿宮')
        ..stars = ['天機']
        ..sihuaMarks = {'天機': '忌'};
      controller.onPalaceTap(natalJiPalace, null);
      expect(controller.state, CompanionState.alert);
      expect(controller.currentTip, contains('化忌'));

      // 3. 祿存不得誤判為化祿
      final lucunPalace = zw.Palace(5, '巳', '丁', '交友宮')
        ..stars = ['天梁', '祿存'];
      controller.onPalaceTap(lucunPalace, null);
      expect(controller.state, CompanionState.speaking);
      expect(controller.currentTip, isNot(contains('化祿')));

      // 4. 疊盤大限／流年化忌應觸發 alert
      final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final ov = zw.overlay(chart, 2026);
      final annJiStar = ov.annual.sihuaMap['忌']!;
      final targetPalace = chart.palaces.firstWhere((p) => p.stars.contains(annJiStar));
      if (!targetPalace.sihuaMarks.values.contains('忌')) {
        controller.onPalaceTap(targetPalace, chart, ov);
        expect(controller.state, CompanionState.alert);
      }
    });

    test('命宮主星智能推薦（以 mingIndex 為準而非子宮）', () {
      final p1 = zw.Palace(0, '寅', '甲', '命宮')..stars = ['紫微', '天相'];
      final chartMaster = zw.Chart(
        birthY: 1990,
        birthM: 1,
        birthD: 1,
        hour: 12,
        minute: 0,
        gender: '男',
        lunar: zw.LunarDate(1989, 12, 5, false),
        yearGan: 6,
        yearZhi: 6,
        hourZhiIndex: 6,
        mingIndex: 0,
        shenIndex: 6,
        bureau: '金四局',
        ziweiIndex: 2,
        palaces: [p1],
        dayunDirection: 1,
      );
      expect(controller.recommendCompanion(chartMaster), 'master_gengyun');

      // 12 宮命盤且 mingIndex != 0（子宮為太陽、命宮為太陰）
      final palaces = [
        for (var i = 0; i < 12; i++)
          zw.Palace(i, zw.zhiChars[i], '甲', i == 5 ? '命宮' : '其他宮')
            ..stars = i == 0 ? ['太陽'] : (i == 5 ? ['太陰'] : ['天相']),
      ];
      final chartNonZeroMing = zw.Chart(
        birthY: 1990,
        birthM: 1,
        birthD: 1,
        hour: 12,
        minute: 0,
        gender: '男',
        lunar: zw.LunarDate(1989, 12, 5, false),
        yearGan: 6,
        yearZhi: 6,
        hourZhiIndex: 6,
        mingIndex: 5,
        shenIndex: 5,
        bureau: '金四局',
        ziweiIndex: 2,
        palaces: palaces,
        dayunDirection: 1,
      );
      expect(controller.recommendCompanion(chartNonZeroMing), 'moon_rabbit');
    });

    test('設定持久化 applySettings / toSettings / onPersist 往返', () {
      final persisted = <Map<String, dynamic>>[];
      controller.onPersist = persisted.add;

      controller.setCompanion('wenqu_cat');
      controller.completeOnboarding();
      controller.toggleEnabled();
      expect(persisted.length, 3);
      expect(persisted.last, {
        'companionId': 'wenqu_cat',
        'companionEnabled': false,
        'companionOnboarded': true,
      });

      controller.applySettings({});
      expect(controller.activeId, 'xiaogeng');
      expect(controller.enabled, isTrue);
      expect(controller.hasOnboarded, isFalse);

      controller.applySettings(persisted.last);
      expect(controller.activeId, 'wenqu_cat');
      expect(controller.enabled, isFalse);
      expect(controller.hasOnboarded, isTrue);
    });

    test('新手村導覽步驟與完成標記（含新版五組導覽文案）', () {
      expect(CompanionController.onboardingSteps.length, 4);
      for (final step in CompanionController.onboardingSteps) {
        expect(step.id.isNotEmpty, isTrue);
        expect(step.title.isNotEmpty, isTrue);
        expect(step.content.isNotEmpty, isTrue);
      }
      final step4 = CompanionController.onboardingSteps[3].content;
      for (final label in ['運勢', '分析', '占卜', '學習', '我的']) {
        expect(step4, contains(label));
      }

      controller.resetOnboarding();
      expect(controller.hasOnboarded, isFalse);

      controller.completeOnboarding();
      expect(controller.hasOnboarded, isTrue);
    });

    testWidgets('手機尺寸下靠左與靠頂邊界點擊宮位後，人物與關閉按鈕均留在畫面內可關閉', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                SizedBox.expand(),
                CompanionFloatingWidget(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const viewport = Rect.fromLTWH(0, 0, 390, 700);
      void expectInside(Finder finder, String name) {
        final r = tester.getRect(finder);
        expect(r.left, greaterThanOrEqualTo(viewport.left), reason: '$name left=$r');
        expect(r.right, lessThanOrEqualTo(viewport.right), reason: '$name right=$r');
        expect(r.top, greaterThanOrEqualTo(viewport.top), reason: '$name top=$r');
        expect(r.bottom, lessThanOrEqualTo(viewport.bottom), reason: '$name bottom=$r');
      }

      // 1. 拖曳頭像至左側邊界並放手吸附
      await tester.drag(find.byKey(const ValueKey('companion-avatar')), const Offset(-350, 0));
      await tester.pumpAndSettle();

      // 模擬點擊宮位展開氣泡
      final palace = zw.Palace(2, '寅', '甲', '財帛宮')..stars = ['武曲'];
      controller.onPalaceTap(palace, null);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('companion-bubble')), findsOneWidget);
      expectInside(find.byKey(const ValueKey('companion-avatar')), '靠左頭像');
      expectInside(find.byKey(const ValueKey('companion-bubble')), '靠左氣泡');
      expectInside(find.byKey(const ValueKey('companion-bubble-close')), '靠左關閉鈕');

      // 點擊關閉鈕可順利關閉氣泡
      await tester.tap(find.byKey(const ValueKey('companion-bubble-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('companion-bubble')), findsNothing);

      // 2. 拖曳頭像至頂部邊界並放手
      await tester.drag(find.byKey(const ValueKey('companion-avatar')), const Offset(0, -600));
      await tester.pumpAndSettle();

      controller.onPalaceTap(palace, null);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('companion-bubble')), findsOneWidget);
      expectInside(find.byKey(const ValueKey('companion-avatar')), '靠頂頭像');
      expectInside(find.byKey(const ValueKey('companion-bubble')), '靠頂翻轉氣泡');
      expectInside(find.byKey(const ValueKey('companion-bubble-close')), '靠頂關閉鈕');
      // 確認氣泡確實往下展開（在頭像下方）
      expect(
        tester.getRect(find.byKey(const ValueKey('companion-bubble'))).top,
        greaterThan(tester.getRect(find.byKey(const ValueKey('companion-avatar'))).bottom),
      );

      await tester.tap(find.byKey(const ValueKey('companion-bubble-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('companion-bubble')), findsNothing);
    });
  });
}
