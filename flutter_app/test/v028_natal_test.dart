// 0.28.0 主題擴充 B：本命版主題（個性與天賦、婚姻型態、財富格局、健康體質、六親緣分）與首頁按鈕自選
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/natal_topics.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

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

Future<void> start(WidgetTester tester) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProvider, (call) async => '.');
  addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProvider, null));
  await tester.binding.setSurfaceSize(const Size(430, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map),
    saveLibrary: (data) async {
      memoryData = LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
    },
  ));
  for (var i = 0; i < 15; i++) {
    await settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
}

Map<String, dynamic> asset(String f) => jsonDecode(File('assets/$f').readAsStringSync()) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear(); // 資產快取的 Future 不能跨測試共用
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
  });

  test('與 app/fixtures/natal_topics.json 一致（PWA 對跑同一份）', () {
    final config = asset('natal_topics.json');
    final kb = {for (final e in (asset('kb.json')['entries'] as List).cast<Map<String, dynamic>>()) e['id'] as String: e};
    final teachers = (asset('teachers.json')['entries'] as List).cast<Map<String, dynamic>>();
    final patterns = asset('patterns.json');
    final data = jsonDecode(File('../app/fixtures/natal_topics.json').readAsStringSync()) as Map;
    for (final cs in (data['cases'] as List).cast<Map>()) {
      final b = cs['input'] as List;
      final c = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], b[5]);
      final id = (cs['topic'] as Map)['id'] as String;
      final got = natalTopic(c, id, config: config, kb: kb, teachers: teachers, patterns: patterns);
      expect(jsonEncode(got.toJson()), jsonEncode(cs['topic']), reason: '$b $id');
    }
    expect(natalTopicList(config).map((t) => t['id']), ['personality', 'marriage', 'wealth', 'health', 'kin']);
  });

  testWidgets('分析 → 本命主題：清單六個，點「個性與天賦」列出教材', (tester) async {
    await start(tester);
    await openTool(tester, '本命主題');
    for (final id in ['career', 'personality', 'marriage', 'wealth', 'health', 'kin']) {
      expect(find.byKey(ValueKey('natal-$id')), findsOneWidget, reason: id);
    }
    await tap(tester, find.byKey(const ValueKey('natal-personality')));
    expect(find.text('核心個性'), findsOneWidget);
    expect(find.text('後半生的重心'), findsOneWidget);
    expect(find.textContaining('大耕・'), findsWidgets);
  });

  testWidgets('首頁四個按鈕可自選：換成「婚姻型態」後點了開出本命主題', (tester) async {
    await start(tester);
    await tap(tester, find.byTooltip('門派設定'));
    await tap(tester, find.byKey(const ValueKey('quick-pick')));
    await tester.tap(find.byKey(const ValueKey('quick-pick-0')));
    await settle(tester);
    await tester.tap(find.text('婚姻型態（本命）').last);
    await settle(tester);
    await tap(tester, find.text('儲存').last);
    expect((memoryData.settings['quickButtons'] as List).first, 'n:marriage');
    Navigator.of(tester.element(find.byKey(const ValueKey('quick-pick')))).pop();
    await settle(tester);
    expect(find.byKey(const ValueKey('quick-n:marriage')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-love')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('quick-n:marriage')));
    expect(find.text('對象與相處'), findsOneWidget);
  });
}
