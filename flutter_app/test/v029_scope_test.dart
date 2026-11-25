// 0.29.0 主題擴充 C：主題報告可切換流年／大限／流月三種時間層
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/topics.dart' as tp;
import 'package:ziwei/ziwei.dart' as zw;

const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
LibraryData memoryData = LibraryData();

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
  });
  final topics = jsonDecode(File('assets/topics.json').readAsStringSync()) as Map<String, dynamic>;
  final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;

  test('大限版、流月版與 Python 基準一致（判斷式、結論、步驟、時間標籤）', () {
    final cases = (jsonDecode(File('../app/fixtures/expected.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
    var n = 0;
    for (final c in cases.take(30)) {
      final i = c['input'] as Map<String, dynamic>;
      final chart = zw.chartFromSolar(i['y'] as int, i['m'] as int, i['d'] as int, i['h'] as int, i['mi'] as int, i['g'] as String);
      for (final (key, scope) in [('topic_decade', '大限'), ('topic_month', '流月')]) {
        final exp = c[key] as Map<String, dynamic>;
        final month = scope == '流月'
            ? int.parse(RegExp(r'^閏?(\d+)月').firstMatch(exp['label'] as String)!.group(1)!)
            : null;
        final r = tp.topicReport(chart, c['year'] as int, exp['id'] as String, topics, patterns,
            scope: scope, month: month);
        expect(r.scope, scope);
        expect(r.label, exp['label']);
        expect(r.verdict, exp['verdict']);
        final p = (exp['palaces'] as List).first as Map;
        expect([for (final s in r.palaces.first.steps) s.layer], [for (final s in p['steps'] as List) s['layer']]);
        expect([for (final x in r.palaces.first.bad.rules) [x.rule, x.ok, x.detail]], (p['bad'] as Map)['rules']);
        n++;
      }
    }
    expect(n, 60);
  }, skip: !File('../app/fixtures/expected.json').existsSync());

  testWidgets('主題報告切到大限、流月，文字跟著換', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => '.');
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null));
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ZiweiApp(
      loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map),
      saveLibrary: (data) async => memoryData = data,
    ));
    for (var i = 0; i < 15; i++) {
      await settle(tester);
      if (find.byKey(const ValueKey('topic-wealth')).evaluate().isNotEmpty) break;
    }
    await tap(tester, find.byKey(const ValueKey('topic-wealth')));
    expect(find.byKey(const ValueKey('topic-scope')), findsOneWidget);
    expect(find.textContaining('今年財運如何'), findsWidgets);
    // 0.52.0 主題宮的三方四正・夾宮・暗合與時間疊盤摘要
    await tester.dragUntilVisible(
        find.byKey(const ValueKey('topic-palace-extras')), find.byType(ListView).last, const Offset(0, -300));
    expect(find.textContaining('流年財帛的宮位四面與時間疊盤'), findsOneWidget);
    expect(find.byKey(const ValueKey('relations-section')), findsOneWidget);
    await tester.dragUntilVisible(
        find.byKey(const ValueKey('topic-open-time-stack')), find.byType(ListView).last, const Offset(0, -300));
    expect(find.textContaining('時間疊盤（流年 尺度'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 6000));
    await settle(tester);
    await tap(tester, find.descendant(of: find.byKey(const ValueKey('topic-scope')), matching: find.text('大限')));
    expect(find.textContaining('這十年財運如何'), findsWidgets);
    // 推論路徑在報告中段，往下捲才建出來；大限版只有大限→本命兩層
    await tester.dragUntilVisible(find.textContaining('由近而遠 大限→本命'), find.byType(ListView).last, const Offset(0, -300));
    expect(find.textContaining('由近而遠 大限→本命'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 3000));
    await settle(tester);
    await tap(tester, find.descendant(of: find.byKey(const ValueKey('topic-scope')), matching: find.text('流月')));
    expect(find.textContaining('這個月財運如何'), findsWidgets);
    expect(find.byKey(const ValueKey('topic-month')), findsOneWidget);
    await tester.dragUntilVisible(find.textContaining('由近而遠 流月→流年→大限→本命'), find.byType(ListView).last, const Offset(0, -300));
    await tester.drag(find.byType(ListView).last, const Offset(0, 3000));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('topic-month')));
    await settle(tester);
    await tester.tap(find.text('3月').last);
    await settle(tester);
    expect(find.textContaining('農曆 3月'), findsWidgets);
  });
}
