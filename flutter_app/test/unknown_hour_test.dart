// 時辰不詳：12 時辰都一樣的部分、生年四化落宮與各宮主星分布
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ui_helpers.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/unknown_hour.dart';
import 'package:ziwei/ziwei.dart' as zw;

const pathProvider = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('12 張盤命宮各不相同；固定星曜在每張盤都落同一地支；統計加總都是 12', () {
    final u = unknownHour(1990, 7, 12, '男');
    expect(u.charts.length, 12);
    expect(u.charts.map((c) => c.mingIndex).toSet().length, 12);
    for (var z = 0; z < 12; z++) {
      expect(u.charts[z].hourZhiIndex, z);
    }
    // 庚年：祿存在申、擎羊在酉、陀羅在未（年干系，與時辰無關）
    expect(u.fixedStars[zw.shen], contains('祿存'));
    expect(u.fixedStars[zw.you], contains('擎羊'));
    expect(u.fixedStars[zw.wei], contains('陀羅'));
    for (final cs in u.fixedStars.values) {
      expect(cs.any((s) => s == '文昌' || s == '文曲'), isFalse); // 時系星不會固定
    }
    expect([for (final s in u.sihua) '${s.$2}化${s.$1}'], ['太陽化祿', '武曲化權', '天同化科', '天相化忌']);
    for (final s in u.sihua) {
      expect(s.$3.fold<int>(0, (a, e) => a + e.$2), 12);
    }
    expect(u.palaces.length, 12);
    for (final p in u.palaces) {
      expect(p.$2.fold<int>(0, (a, e) => a + e.$2), 12);
      for (var i = 1; i < p.$2.length; i++) {
        expect(p.$2[i - 1].$2 >= p.$2[i].$2, isTrue);
      }
    }
  });

  testWidgets('工具「時辰不詳」列出固定部分與各宮主星分布', (tester) async {
    rootBundle.clear();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, (call) async => '.');
    addTearDown(() => m.setMockMethodCallHandler(pathProvider, null));
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.binding.setSurfaceSize(null);
      tester.view.reset();
    });
    var data = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    await tester.pumpWidget(ZiweiApp(
      loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map),
      saveLibrary: (d) async => data = d,
    ));
    for (var i = 0; i < 15 && find.text('財運').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();
    }
    await openTool(tester, '時辰不詳');
    expect(find.text('一、不論哪個時辰都一樣'), findsOneWidget);
    expect(find.textContaining('太陽化祿、武曲化權'), findsOneWidget);
    expect(find.textContaining('祿存'), findsWidgets);
    await tester.tap(find.textContaining('去定盤'));
    await tester.pumpAndSettle();
    expect(find.text('定盤：十二時辰比對'), findsOneWidget);
  });
}
