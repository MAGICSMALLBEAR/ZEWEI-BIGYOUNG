// 宮名切換（交友／僕役、官祿／事業）：只換顯示，內部查表仍用原名
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/ai_assistant.dart';
import 'package:ziwei/kb.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/report_export.dart';
import 'package:ziwei/sihua_trace_meanings.dart';
import 'package:ziwei/topics.dart' as tp;
import 'package:ziwei/yindong.dart' as yd;
import 'package:ziwei/ziwei.dart' as zw;

const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
LibraryData memoryData = LibraryData();

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester) async {
  const size = Size(430, 1400);
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
  });
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async =>
        LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map),
    saveLibrary: (data) async {
      memoryData = LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
    },
  ));
  for (var i = 0; i < 15; i++) {
    await settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
}

/// 宮格上的宮名（身宮會多「・身」）
Finder cell(String name) =>
    find.byWidgetPredicate((w) => w is Text && (w.data == name || w.data == '$name・身'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => '.');
  });
  // PalaceNaming 是全域設定，每個測試後都要恢復預設
  tearDown(() {
    zw.PalaceNaming.apply(const {});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
  });

  final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));

  test('pn 與 text：只換宮名，一般用語與「官祿主」不動', () {
    expect(zw.pn('交友'), '交友');
    expect(zw.PalaceNaming.text('沖僕役宮、事業宮'), '沖交友宮、官祿宮'); // 預設也統一用詞
    zw.PalaceNaming.apply({'palaceFriend': '僕役', 'palaceCareer': '事業'});
    expect(zw.pn('交友'), '僕役');
    expect(zw.pn('官祿'), '事業');
    expect(zw.pn('命宮'), '命宮');
    expect(zw.pn(zw.pn('官祿')), '事業');
    expect(zw.PalaceNaming.text('沖交友宮・遭友背叛'), '沖僕役宮・遭友背叛');
    expect(zw.PalaceNaming.text('出外交友廣闊'), '出外交友廣闊');
    expect(zw.PalaceNaming.text('看流日財帛、官祿：錢與事業'), '看流日財帛、事業：錢與事業');
    expect(zw.PalaceNaming.text('太陽為官祿主'), '太陽為官祿主');
    // 不認識的值退回預設
    zw.PalaceNaming.apply({'palaceFriend': '朋友', 'palaceCareer': 3});
    expect((zw.PalaceNaming.friend, zw.PalaceNaming.career), ('交友', '官祿'));
  });

  test('切換後內部名稱與查表不受影響，顯示文字換成新名稱', () async {
    zw.PalaceNaming.apply({'palaceFriend': '僕役', 'palaceCareer': '事業'});
    expect(c.palaces.map((p) => p.name), containsAll(['交友', '官祿']));
    final kb = Kb.fromJsonString(await rootBundle.loadString('assets/kb.json'));
    final career = c.palaces.firstWhere((p) => p.name == '官祿');
    final main = career.stars.firstWhere(zw.mainStars.contains, orElse: () => '');
    if (main.isNotEmpty) expect(kb.starPalace(main, '官祿'), isNotNull);

    final tc = yd.topicCheck(c, 2026, '官祿');
    expect(tc.topic, '官祿'); // 內部名稱
    expect(tc.rules.first.detail, contains('事業'));
    expect(tc.rules.first.detail, isNot(contains('官祿')));

    final readings = AiAssistantEngine.generateLocalReadings(c).values.join();
    expect(readings, contains('事業宮'));
    expect(readings, isNot(contains('官祿宮')));

    expect(SihuaTraceMeanings.getClashImpact('交友'), contains('沖僕役宮'));
    expect(SihuaTraceMeanings.getStepAction(sourceName: '官祿', targetName: '交友', hua: '忌', star: '武曲'),
        allOf(contains('【事業】'), contains('【僕役】')));

    final topics = jsonDecode(await rootBundle.loadString('assets/topics.json')) as Map<String, dynamic>;
    final patterns = jsonDecode(await rootBundle.loadString('assets/patterns.json')) as Map<String, dynamic>;
    final text = topicReportText(tp.topicReport(c, 2026, 'career', topics, patterns), kb, c, {});
    expect(text, contains('事業'));
    expect(text, isNot(contains('官祿宮')));
    expect(RegExp('官祿(?!主)').hasMatch(text), isFalse);
  });

  testWidgets('設定切換宮名後，盤面宮格立即換名並存檔', (tester) async {
    await start(tester);
    expect(cell('官祿'), findsWidgets);
    await tester.tap(find.byTooltip('門派設定'));
    await tester.pumpAndSettle();
    for (final label in ['僕役', '事業']) {
      final seg = find.descendant(
          of: find.byType(SegmentedButton<String>), matching: find.text(label));
      await tester.ensureVisible(seg);
      await tester.tap(seg);
      await settle(tester);
    }
    expect(memoryData.settings['palaceFriend'], '僕役');
    expect(memoryData.settings['palaceCareer'], '事業');
    Navigator.of(tester.element(find.text('門派設定'))).pop();
    await settle(tester);
    expect(cell('官祿'), findsNothing);
    expect(cell('交友'), findsNothing);
    expect(cell('事業'), findsWidgets);
    expect(cell('僕役'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('啟動時讀取已存的宮名設定', (tester) async {
    memoryData = LibraryData(settings: {
      'leap': '本月',
      'leapRuleVersion': 2,
      'palaceFriend': '僕役',
      'palaceCareer': '事業',
    });
    await start(tester);
    expect(cell('事業'), findsWidgets);
    expect(cell('官祿'), findsNothing);
  });
}
