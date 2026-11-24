// 中宮顯示：項目勾選、順序、共用與每張盤的自訂文字、代碼
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/center_panel.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  setUp(() {
    rootBundle.clear();
    tmp = Directory.systemTemp.createTempSync('ziwei_center');
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => tmp.path);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    tmp.deleteSync(recursive: true);
  });

  final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
  final ov = zw.overlay(c, 2026);
  List<String> labels(List<CenterLine> ls) => [for (final l in ls) l.label.isEmpty ? l.kind.name : l.label];

  test('預設版面：原本中宮加上八字起運與日主強弱（0.46.0）', () {
    final ls = centerLines(CenterContext(chart: c, overlay: ov), centerLayoutOf({}));
    expect(labels(ls), ['title', 'summary', '西曆', '農曆', '四柱', '起運', '日主', '命宮', '流年', '大限', 'layers', 'hint']);
    expect(centerLines(CenterContext(chart: c, overlay: ov, privacy: true), centerLayoutOf({})).map((l) => l.label),
        isNot(contains('起運')), reason: '隱私遮罩時不列八字');
    expect(ls[2].value, '1990-07-12  04:56');
  });

  test('設定解析：未知項目丟掉、缺的補在後面；隱藏與排序生效', () {
    final layout = centerLayoutOf({
      'centerLayout': [
        {'id': 'annual', 'on': true},
        {'id': 'bogus', 'on': true},
        {'id': 'title', 'on': false},
        {'id': 'annual', 'on': false}, // 重複的忽略
        {'id': 'mingzhu', 'on': true},
      ]
    });
    expect(layout.length, centerItemLabels.length);
    expect(layout.take(3).map((i) => i.id), ['annual', 'title', 'mingzhu']);
    final ls = centerLines(CenterContext(chart: c, overlay: ov), layout);
    expect(labels(ls).take(2), ['流年', '命主']);
    expect(labels(ls), isNot(contains('title')));
  });

  test('自訂文字：每張盤一段在前、共用一段在後，代碼帶入，隱私時姓名改「某君」', () {
    final layout = [const CenterItem('custom', true)];
    final x = CenterContext(
      chart: c,
      overlay: ov,
      record: const {'name': '王同學', 'centerNote': '{姓名}　{虛歲} 歲・{未知}'},
      sharedText: '大耕工作室 {流年}{流年干支} {今天}',
      today: DateTime(2026, 11, 12),
    );
    final ls = centerLines(x, layout);
    expect(ls.map((l) => l.value), ['王同學　${ov.age} 歲・{未知}', '大耕工作室 2026${ov.annual.gz} 2026-11-12']);
    final priv = centerLines(
        CenterContext(chart: c, overlay: ov, privacy: true, record: const {'name': '王同學', 'centerNote': '{姓名}'}),
        layout);
    expect(priv.single.value, '某君');
    // 空白文字不佔行
    expect(centerLines(CenterContext(chart: c, sharedText: '  '), layout), isEmpty);
  });

  test('隱私遮罩：四柱、納音、節氣不顯示，生日遮住', () {
    final layout = centerLayoutOf({
      'centerLayout': [
        for (final id in ['solar', 'pillars', 'nayin', 'jieqi']) {'id': id, 'on': true}
      ]
    }).where((i) => ['solar', 'pillars', 'nayin', 'jieqi'].contains(i.id)).toList();
    final ls = centerLines(CenterContext(chart: c, privacy: true), layout);
    expect(labels(ls), ['西曆']);
    expect(ls.single.value, startsWith('****'));
  });

  test('命盤紀錄的 centerNote 必須是文字（隨備份還原）', () {
    final r = {'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'centerNote': '問事業'};
    expect(LibraryData.record(r)['centerNote'], '問事業');
    expect(() => LibraryData.record({...r, 'centerNote': 3}), throwsFormatException);
  });

  testWidgets('顯示設定：取消勾選西曆、加入共用文字，中宮立即更新並存檔', (tester) async {
    await start(tester);
    expect(find.text('1990-07-12  04:56'), findsOneWidget);
    await openTool(tester, '顯示設定');
    await tester.tap(find.byKey(const ValueKey('ds-tab-center')));
    await settle(tester);
    final solar = find.descendant(
        of: find.byKey(const ValueKey('center-solar')), matching: find.byType(Checkbox));
    await tester.ensureVisible(solar);
    await tester.tap(solar);
    await settle(tester);
    final field = find.byKey(const ValueKey('center-text'));
    await tester.ensureVisible(field);
    await tester.enterText(field, '大耕工作室 ');
    await tester.tap(find.text('{流年干支}'));
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);
    expect(memoryData.settings['centerText'], '大耕工作室 {流年干支}');
    final saved = centerLayoutOf(memoryData.settings);
    expect(saved.firstWhere((i) => i.id == 'solar').on, isFalse);

    Navigator.of(tester.element(find.text('顯示設定').first)).pop();
    await settle(tester);
    expect(find.text('1990-07-12  04:56'), findsNothing);
    final y = zw.lunarYearOf(DateTime.now());
    final gz = '${zw.ganChars[(y - 4) % 10]}${zw.zhiChars[(y - 4) % 12]}';
    expect(find.text('大耕工作室 $gz'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('項目全開時中宮自動縮小、不溢出（360 寬）', (tester) async {
    memoryData.settings['centerLayout'] = [for (final id in centerItemLabels.keys) {'id': id, 'on': true}];
    memoryData.settings['centerText'] = '很長的共用文字' * 8;
    const size = Size(360, 640);
    await tester.binding.setSurfaceSize(size);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    await start(tester);
    expect(find.text('紫微斗數命盤'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('每張盤的中宮文字：未存盤時提示儲存；存盤後可寫，盤面帶入姓名', (tester) async {
    Finder field(String label) =>
        find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);
    await start(tester);
    await tester.tap(find.text('紫微斗數命盤'));
    await settle(tester);
    expect(find.text('命盤儲存後才能寫這張盤自己的中宮文字。'), findsOneWidget);
    Navigator.of(tester.element(find.text('命盤資料'))).pop();
    await settle(tester);

    await openTool(tester, '儲存命盤');
    await tester.enterText(field('姓名／稱呼 *'), '甲同學');
    await tester.enterText(field('分類名稱 *'), '測試');
    await tester.tap(find.text('確定儲存'));
    await settle(tester);

    await tester.tap(find.text('紫微斗數命盤'));
    await settle(tester);
    final note = find.byKey(const ValueKey('center-note'));
    await tester.ensureVisible(note);
    await tester.enterText(note, '{姓名}　問：今年換工作');
    final save = find.widgetWithText(FilledButton, '儲存');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await settle(tester);
    expect(memoryData.records.single['centerNote'], '{姓名}　問：今年換工作');
    expect(find.text('甲同學　問：今年換工作'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
