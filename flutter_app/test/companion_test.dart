import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/companion.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  group('CompanionController 伴侶系統測試', () {
    late CompanionController controller;

    setUp(() {
      controller = CompanionController.instance;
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

    test('點選宮位觸發錦囊與四化情境', () {
      controller.setCompanion('golden_crow');

      // 遇到化祿
      final luPalace = zw.Palace(
        index: 2,
        name: '財帛宮',
        gan: '甲',
        zhi: '寅',
        stars: ['武曲', '化祿'],
      );
      controller.onPalaceTap(luPalace, null);
      expect(controller.state, CompanionState.happy);
      expect(controller.currentTip, contains('金烏報喜'));
      expect(controller.currentTip, contains('化祿'));

      // 遇到化忌
      final jiPalace = zw.Palace(
        index: 4,
        name: '官祿宮',
        gan: '乙',
        zhi: '辰',
        stars: ['天機', '化忌'],
      );
      controller.onPalaceTap(jiPalace, null);
      expect(controller.state, CompanionState.alert);
      expect(controller.currentTip, contains('化忌'));
    });

    test('命宮主星智能推薦', () {
      final chartMaster = zw.Chart(
        solarDate: '1990-01-01',
        lunarDate: '1989-12-05',
        gender: '男',
        yearGan: '庚',
        yearZhi: '午',
        bureau: '金四局',
        mingGongZhi: '寅',
        shenGongZhi: '申',
        school: '中州',
        geng: '陽武同相',
        palaces: [
          zw.Palace(index: 0, name: '命宮', gan: '甲', zhi: '寅', stars: ['紫微', '天相']),
        ],
      );
      expect(controller.recommendCompanion(chartMaster), 'master_gengyun');

      final chartCat = zw.Chart(
        solarDate: '1990-01-01',
        lunarDate: '1989-12-05',
        gender: '男',
        yearGan: '庚',
        yearZhi: '午',
        bureau: '金四局',
        mingGongZhi: '寅',
        shenGongZhi: '申',
        school: '中州',
        geng: '陽武同相',
        palaces: [
          zw.Palace(index: 0, name: '命宮', gan: '甲', zhi: '寅', stars: ['文曲', '巨門']),
        ],
      );
      expect(controller.recommendCompanion(chartCat), 'wenqu_cat');
    });

    test('新手村導覽步驟與完成標記', () {
      expect(CompanionController.onboardingSteps.length, 4);
      for (final step in CompanionController.onboardingSteps) {
        expect(step.id.isNotEmpty, isTrue);
        expect(step.title.isNotEmpty, isTrue);
        expect(step.content.isNotEmpty, isTrue);
      }

      controller.resetOnboarding();
      expect(controller.hasOnboarded, isFalse);

      controller.completeOnboarding();
      expect(controller.hasOnboarded, isTrue);
    });
  });
}
