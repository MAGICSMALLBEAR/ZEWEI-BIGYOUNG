// 時辰不詳：12 時辰都一樣的部分、生年四化落宮與各宮主星分布
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ui_helpers.dart';
import 'package:ziwei/ai_assistant.dart';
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

  test('命盤紀錄的 hourUnknown：只接受 true／false，false 不存', () {
    final base = {'date': '1990-07-12', 'time': '12:00', 'gender': '男'};
    expect(LibraryData.record({...base, 'hourUnknown': true})['hourUnknown'], true);
    expect(LibraryData.record({...base, 'hourUnknown': false}).containsKey('hourUnknown'), isFalse);
    expect(() => LibraryData.record({...base, 'hourUnknown': 'yes'}), throwsFormatException);
  });

  testWidgets('命盤庫標記「時辰不詳」的盤：清單顯示時辰不詳，開盤直接進比較頁，摘要列標示暫排；儲存時可切換', (tester) async {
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
    var data = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
      {'id': 'u1', 'name': '外婆', 'date': '1940-03-15', 'time': '12:00', 'gender': '女', 'place': '', 'hourUnknown': true},
    ]);
    await tester.pumpWidget(ZiweiApp(
      loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map),
      saveLibrary: (d) async => data = d,
    ));
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 15 && find.text('財運').evaluate().isEmpty; i++) {
      await settle();
    }
    await openTool(tester, '命盤庫（');
    expect(find.textContaining('1940-03-15 時辰不詳 女命'), findsOneWidget);
    await tester.tap(find.text('外婆'));
    await settle();
    expect(find.text('一、不論哪個時辰都一樣'), findsOneWidget);
    expect(find.textContaining('1940-03-15　女'), findsOneWidget);
    // 關掉比較頁，摘要列顯示「時辰不詳（暫排 12:00）」
    await tester.tapAt(const Offset(215, 20));
    await settle();
    expect(find.byKey(const ValueKey('summary-hour-unknown')), findsOneWidget);
    expect(find.text('時辰不詳（暫排 12:00）'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('summary-hour-unknown')));
    await settle();
    expect(find.text('一、不論哪個時辰都一樣'), findsOneWidget);
    await tester.tapAt(const Offset(215, 20));
    await settle();

    // 編輯儲存：關掉「時辰不詳」後紀錄不再帶旗標，摘要列恢復顯示時間
    await openTool(tester, '儲存命盤');
    final sw = find.byKey(const ValueKey('save-hour-unknown'));
    expect(tester.widget<SwitchListTile>(sw).value, isTrue);
    await tester.tap(sw);
    await settle();
    await tester.tap(find.text('確定儲存'));
    await settle();
    expect(data.records.single['hourUnknown'], isNull);
    expect(find.byKey(const ValueKey('summary-hour-unknown')), findsNothing);
  });

  testWidgets('時辰不詳頁「問 AI」：只附 12 時辰比較，預設不附教材與單一時辰命盤', (tester) async {
    rootBundle.clear();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, (call) async => '.');
    String? sent;
    AiAssistantEngine.debugTransport = (url, key, body) async {
      sent = ((jsonDecode(body) as Map)['contents'] as List).last['parts'].first['text'] as String;
      return (200, jsonEncode({
        'candidates': [
          {'content': {'parts': [{'text': '回答'}]}}
        ]
      }));
    };
    addTearDown(() {
      m.setMockMethodCallHandler(pathProvider, null);
      AiAssistantEngine.debugTransport = null;
    });
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.binding.setSurfaceSize(null);
      tester.view.reset();
    });
    var data = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2, 'gemini_api_key': 'KEY'});
    await tester.pumpWidget(ZiweiApp(
      loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map),
      saveLibrary: (d) async => data = d,
    ));
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 15 && find.text('財運').evaluate().isEmpty; i++) {
      await settle();
    }
    await openTool(tester, '時辰不詳');
    final ask = find.byKey(const ValueKey('uh-ask-ai'));
    await tester.ensureVisible(ask);
    await tester.tap(ask);
    await settle();
    expect(find.text('AI 時辰不詳問答'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('ai-with-refs'))).value, isFalse);
    expect(find.byKey(const ValueKey('ai-with-insights')), findsNothing);
    await tester.enterText(find.byType(TextField).last, '我適合什麼工作？');
    await tester.tap(find.byIcon(Icons.send));
    await settle();
    expect(sent, contains('【紫微斗數命盤：出生時辰不詳】'));
    expect(sent, contains('【各宮主星的可能】'));
    expect(sent, isNot(contains('【十二宮】')));
    expect(sent, isNot(contains('【相關教材條目】')));
    expect(sent, isNot(contains('【來因宮與飛星結構】')));
    expect(find.text('回答'), findsOneWidget);
  });

  test('給 AI 的時辰不詳文字：列出固定星曜、四化與各宮分布，提醒不要假定時辰', () {
    final t = unknownHourText(unknownHour(1990, 7, 12, '男'), '男');
    expect(t, startsWith('【紫微斗數命盤：出生時辰不詳】'));
    expect(t, contains('公曆：1990-07-12（時辰不詳）'));
    expect(t, contains('生年四化：太陽化祿、武曲化權、天同化科、天相化忌'));
    expect(t, contains('申宮：'));
    expect(t, contains('不要假定特定時辰'));
    expect(t.split('\n').where((l) => l.startsWith('命宮：')).length, 1);
  });
}
