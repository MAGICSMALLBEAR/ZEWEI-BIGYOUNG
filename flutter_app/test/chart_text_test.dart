// 複製命盤文字給 AI：整張盤與目前運限轉成純文字
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ui_helpers.dart';
import 'package:ziwei/chart_text.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/ziwei.dart' as zw;

const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
LibraryData memoryData = LibraryData();
String? copied;

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    copied = null;
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, (call) async => '.');
    m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
  });
  tearDown(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, null);
    m.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('本命盤：基本資料、十二宮各一行、亮度與生年四化；沒疊運限就沒有運限段', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final t = chartText(c);
    expect(t, startsWith('【紫微斗數命盤】'));
    expect(t, contains('五行局：${c.bureau}'));
    expect(t, contains('生年四化：太陽化祿入夫妻宮（卯）'));
    final rows = t.split('\n').where((l) => l.contains('｜主星：')).toList();
    expect(rows.length, 12);
    expect(rows.first, startsWith('命宮（${c.ming.gan}${c.ming.zhi}）'));
    expect(t, contains('武曲(得)化權'));
    expect(t, isNot(contains('【運限】')));
  });

  test('疊上流年：列出大限、流年、小限與各層四化落在本命哪一宮', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final ov = zw.overlay(c, 2026);
    final t = chartText(c, periods: [ov.decade, ov.annual, ov.small], year: 2026, age: ov.age);
    expect(t, contains('【運限】2026年（虛歲37）'));
    expect(t, contains('大限：34-43歲（甲申），大限命宮在申（本命田宅宮）'));
    expect(t, contains('流年四化：天同化祿入財帛宮（丑）'));
    expect(t, contains('小限：虛歲 37'));
  });

  testWidgets('工具「複製命盤給 AI」把目前盤面文字放進剪貼簿', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.binding.setSurfaceSize(null);
      tester.view.reset();
    });
    await tester.pumpWidget(ZiweiApp(
      loadLibrary: () async =>
          LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map),
      saveLibrary: (data) async => memoryData = data,
    ));
    for (var i = 0; i < 15; i++) {
      await settle(tester);
      if (find.text('財運').evaluate().isNotEmpty) break;
    }
    await openTool(tester, '複製命盤給 AI');
    expect(copied, isNotNull);
    expect(copied, startsWith('【紫微斗數命盤】'));
    expect(copied, contains('｜主星：'));
    expect(find.textContaining('已複製命盤文字'), findsOneWidget);
  });
}
