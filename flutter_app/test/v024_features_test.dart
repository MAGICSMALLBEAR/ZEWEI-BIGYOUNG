// 0.24.x 新功能：四柱與節氣、十二宮飛化總表、流年快捷鍵
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/bazi.dart' as bz;
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/palace_tools.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
LibraryData memoryData = LibraryData();

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester, {Size size = const Size(430, 1400)}) async {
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
  setUp(() {
    rootBundle.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => '.');
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
  });

  // App 預設的示範盤
  final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));

  testWidgets('盤心顯示四柱；命盤資料列出納音與出生節氣', (tester) async {
    await start(tester);
    final four = bz.pillarsText(ex.pillars(c));
    expect(find.text(four), findsOneWidget);

    await tester.tap(find.text('紫微斗數命盤'));
    await settle(tester);
    expect(find.text('命盤資料'), findsOneWidget);
    expect(find.text(bz.nayinText(ex.pillars(c))), findsOneWidget);
    expect(find.textContaining('生於${bz.birthTerm(c).previous.name}後'), findsOneWidget);
  });

  testWidgets('窄螢幕（360×640）盤心多一行四柱不溢出', (tester) async {
    await start(tester, size: const Size(360, 640));
    expect(find.text(bz.pillarsText(ex.pillars(c))), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('飛化總表：每種化合計 12 次，飛入與飛星、自化一致', () {
    for (final chart in [c, zw.chartFromSolar(1983, 11, 24, 15, 50, '女')]) {
      final t = FlyingTable(chart);
      expect(t.order.toSet().length, 12);
      expect(t.order.first, chart.mingIndex);
      for (final h in huaOrder) {
        expect([for (var i = 0; i < 12; i++) t.count(i, h)].reduce((a, b) => a + b), 12);
      }
      for (var i = 0; i < 12; i++) {
        expect(t.into(i).length, flyingInto(chart, i).length);
        final self = [for (final m in t.out[i]) if (m.self) '${m.hua}${m.star}'];
        final lixin = [
          for (final h in selfHuaOf(chart))
            if (h.palace == i && !h.centripetal) '${h.hua}${h.star}'
        ];
        expect(self, lixin, reason: chart.palaces[i].name);
      }
      final ji = t.mostHit('忌');
      expect(ji, isNotEmpty);
      final top = t.count(ji.first, '忌');
      expect([for (var i = 0; i < 12; i++) t.count(i, '忌')].every((n) => n <= top), isTrue);
      // 生年四化：四個化各落一宮
      expect([for (var i = 0; i < 12; i++) ...t.birthHua(i)]..sort(), ['忌', '權', '祿', '科']..sort());
    }
  });

  testWidgets('飛化總表可切換飛入／飛出，點宮名開飛星細節', (tester) async {
    await start(tester);
    await openTool(tester, '飛化總表');
    expect(find.text('十二宮飛化總表'), findsOneWidget);
    final t = FlyingTable(c);
    final ji = t.mostHit('忌');
    expect(find.textContaining('忌入最多：${c.palaces[ji.first].name}'), findsOneWidget);
    expect(find.text('化忌'), findsOneWidget);

    await tester.tap(find.text('飛出去向'));
    await settle(tester);
    final out = t.out[c.mingIndex];
    expect(find.text(out.first.star), findsWidgets);

    await tester.tap(find.descendant(of: find.byType(Table), matching: find.text('命宮')).first);
    await settle(tester);
    expect(find.textContaining('宮干飛星／自化'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('流年以農曆年為準：春節前仍算前一年', () {
    expect(zw.lunarYearOf(DateTime(2027, 1, 20)), 2026); // 2027 春節為 2/6
    expect(zw.lunarYearOf(DateTime(2027, 2, 5)), 2026);
    expect(zw.lunarYearOf(DateTime(2027, 2, 6)), 2027);
    expect(zw.lunarYearOf(DateTime(2026, 11, 11)), 2026);
  });

  testWidgets('流年分頁有去年／今年／明年與不疊快捷鍵', (tester) async {
    await start(tester);
    await periodTab(tester, '流年');
    final y = zw.lunarYearOf(DateTime.now());
    String gz(int y) => '${zw.ganChars[(y - 4) % 10]}${zw.zhiChars[(y - 4) % 12]}';
    final header = find.descendant(
        of: find.byKey(const ValueKey('periodTab-流年')), matching: find.byType(Text));
    String headerText() => tester.widgetList<Text>(header).map((t) => t.data).join(' ');

    expect(headerText(), contains('$y'));
    for (final (label, want) in [('明年', y + 1), ('去年', y - 1), ('今年', y)]) {
      final chip = find.text('$label ${gz(want)}');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await settle(tester);
      expect(headerText(), contains('$want'), reason: label);
    }
    await tester.ensureVisible(find.text('不疊').last);
    await tester.tap(find.text('不疊').last);
    await settle(tester);
    expect(headerText(), contains('不疊'));
    expect(tester.takeException(), isNull);
  });
}
