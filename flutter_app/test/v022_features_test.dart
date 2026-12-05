// 0.22.0 新功能：命主身主、十二神、來因宮、向心／離心自化、擇日
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/palace_tools.dart';
import 'package:ziwei/shensha.dart';
import 'package:ziwei/tts_service.dart';
import 'package:ziwei/zeri.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const tts = MethodChannel('tw.dageng.ziwei/tts');
const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
LibraryData memoryData = LibraryData();
final ttsCalls = <MethodCall>[];

Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label);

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

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    ttsCalls.clear();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, (call) async => '.');
    m.setMockMethodCallHandler(tts, (call) async {
      ttsCalls.add(call);
      return true;
    });
  });
  tearDown(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, null);
    m.setMockMethodCallHandler(tts, null);
    await TtsService.instance.stop();
  });

  final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));

  test('十二神每組 12 宮各一、來因宮宮干等於生年干、擇日分數等於理由加總', () {
    final g = twelveGodsOf(c);
    for (final grp in twelveGodGroups) {
      expect(g[grp.key]!.toSet().length, 12, reason: grp.label);
    }
    expect(c.palaces[laiyinIndex(c)].gan, zw.ganChars[c.yearGan]);
    final d = zeriDay(c, 'money', 2026, 11, 10);
    expect(d.reasons.fold<int>(0, (a, r) => a + int.parse(r.split(' ').last)), d.score);
  });

  testWidgets('盤心顯示命主身主與來因宮；開啟十二神後宮格顯示，宮位詳情列出意涵', (tester) async {
    await start(tester);
    expect(find.text('${mingZhu(c)}　身主 ${shenZhu(c)}'), findsNothing);
    await tap(tester, find.text('紫微斗數命盤'));
    expect(find.text('命盤資料'), findsOneWidget);
    expect(find.text('${mingZhu(c)}　身主 ${shenZhu(c)}'), findsOneWidget);
    final lp = c.palaces[laiyinIndex(c)];
    expect(find.text('${lp.name} ${lp.gan}${lp.zhi}'), findsOneWidget);
    Navigator.of(tester.element(find.text('命盤資料'))).pop();
    await settle(tester);
    final line = [for (final grp in twelveGodGroups) twelveGodsOf(c)[grp.key]![c.mingIndex]].join(' ');
    expect(find.text(line), findsNothing);
    await tap(tester, find.byTooltip('門派設定'));
    await tap(tester, find.text('顯示十二神'));
    Navigator.of(tester.element(find.text('門派設定'))).pop();
    await settle(tester);
    expect(find.text(line), findsOneWidget);
    expect(memoryData.settings['showTwelveGods'], isTrue);

    await tester.longPress(find.text('命宮').first);
    await settle(tester);
    await tester.scrollUntilVisible(find.text('十二神'), 300,
        scrollable: find.descendant(
            of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    expect(find.text('十二神'), findsOneWidget);
    final cs = twelveGodsOf(c)['changsheng']![c.mingIndex];
    expect(find.textContaining(twelveGodMeaning('changsheng', cs)), findsOneWidget);
    if (laiyinIndex(c) == c.mingIndex) {
      expect(find.text('來因宮（生年干 ${zw.ganChars[c.yearGan]} 所在）'), findsOneWidget);
    }
  });

  testWidgets('擇日：列出最適合的日子，點「看這天的流日盤」切到該流日', (tester) async {
    await start(tester);
    await openTool(tester, '擇日');
    expect(find.textContaining('最適合的日子'), findsOneWidget);
    final now = DateTime.now();
    final best = zeriBest(zeriRange(c, 'contract', now.year, now.month, now.day, 30), 10);
    expect(find.textContaining(best.first.dateText), findsWidgets);
    await tap(tester, find.textContaining(best.first.dateText).first);
    await tap(tester, find.text('看這天的流日盤').first);
    expect(find.textContaining(best.first.period.label.split(' ').last), findsWidgets);
  });
}
