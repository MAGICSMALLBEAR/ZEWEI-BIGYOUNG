// 0.27.0 主題擴充 A：7 個新的流年主題（出外、家運、子女、考試、文書、合夥、平安）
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final topics = jsonDecode(File('assets/topics.json').readAsStringSync()) as Map<String, dynamic>;
  final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
  const newIds = ['travel', 'home', 'children', 'study', 'documents', 'partner', 'safety'];

  test('主題共 14 個，分生活、關係兩組，沒有遺漏', () {
    final list = (topics['topics'] as List).cast<Map<String, dynamic>>();
    expect(list.length, 14);
    final groups = tp.topicGroupsOf(list);
    expect([for (final g in groups) g.$1], ['生活', '關係']);
    final all = [for (final g in groups) ...g.$2.map((t) => t['id'])];
    expect(all.toSet(), {for (final t in list) t['id']});
    expect(all.length, 14);
  });

  test('新主題的報告：宮位、三步驟、方向、教材出處', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    for (final id in newIds) {
      final t = (topics['topics'] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['id'] == id);
      final r = tp.topicReport(c, 2026, id, topics, patterns);
      expect([for (final p in r.palaces) p.name], t['palaces'], reason: id);
      for (final p in r.palaces) {
        expect([for (final s in p.steps) s.layer], tp.steps, reason: id);
        expect(p.factors.length, (t['factors'] as List).length, reason: id);
      }
      expect(r.source, isNotEmpty, reason: id);
      expect(r.teaching, isNotEmpty, reason: id);
    }
    // 平安提醒比照健康只看凶，說明裡有「不是預言」
    final safety = tp.topicReport(c, 2026, 'safety', topics, patterns);
    expect(safety.directions, ['凶']);
    expect(safety.teaching, contains('不是預言'));
    // 文書不論官司勝敗
    expect(tp.topicReport(c, 2026, 'documents', topics, patterns).teaching, contains('不論官司勝敗'));
  });

  setUp(() => rootBundle.clear());

  testWidgets('主題列分兩組，七個新主題都在，點「出外」開出報告', (tester) async {
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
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
      if (find.byKey(const ValueKey('topic-travel')).evaluate().isNotEmpty) break;
    }
    expect(find.text('生活'), findsOneWidget);
    expect(find.text('關係'), findsOneWidget);
    for (final id in newIds) {
      expect(find.byKey(ValueKey('topic-$id')), findsOneWidget, reason: id);
    }
    await tester.ensureVisible(find.byKey(const ValueKey('topic-travel')));
    await tester.tap(find.byKey(const ValueKey('topic-travel')));
    await settle(tester);
    expect(find.textContaining('出外'), findsWidgets);
    expect(find.textContaining('遷移'), findsWidgets);
  });
}
