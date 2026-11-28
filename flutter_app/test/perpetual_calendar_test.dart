import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ziwei/almanac.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/perpetual_calendar.dart' as pc;
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
  await tester.pumpAndSettle();
}

Future<(WidgetTester, LibraryData Function())> _startApp(
  WidgetTester tester, {
  Size size = const Size(430, 1400),
  Map<String, dynamic>? settings,
}) async {
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
  });
  var data = LibraryData(settings: {
    'leap': '本月',
    'leapRuleVersion': 2,
    ...?settings,
  });
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async =>
        LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map),
    saveLibrary: (next) async {
      data = LibraryData.fromJson(jsonDecode(jsonEncode(next.toJson())) as Map);
    },
  ));
  for (var i = 0; i < 15; i++) {
    await _settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
  return (tester, () => data);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AlmanacTable almanac;

  setUpAll(() {
    almanac = AlmanacTable.parse(File('assets/almanac.json').readAsStringSync());
  });

  setUp(() {
    rootBundle.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (call) async => '.');
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, null);
  });

  test('引擎驗證：基準日、24 節氣、雙軌干支、五鼠遁、吉日與干支反查、ICS', () {
    final d2024 = pc.dayInfo(2024, 1, 1, almanac: almanac);
    expect(d2024.lunar.year, 2023);
    expect(d2024.lunar.month, 11);
    expect(d2024.lunar.day, 20);
    expect(d2024.dayGz, '甲子');
    expect(d2024.isTianShe, isTrue);
    expect(d2024.mansionName, '畢月烏');
    expect(d2024.almanac?.zhiXing, '建');
    expect(d2024.almanac?.chong, '沖馬');
    expect(d2024.almanac?.sha, '煞南');
    expect(d2024.hours.length, 12);
    expect(d2024.hours.first.ganZhi, '甲子');

    final terms2026 = pc.yearSolarTerms(2026);
    expect(terms2026.length, 24);
    expect(terms2026.where((r) => r.term.isJie).length, 12);

    final feb3 = pc.dayInfo(2026, 2, 3, almanac: almanac);
    final feb4 = pc.dayInfo(2026, 2, 4, almanac: almanac);
    expect(feb3.baziYearGz, '乙巳');
    expect(feb4.baziYearGz, '丙午');
    expect(feb4.lunarYearGz, '乙巳');
    expect(feb4.termToday?.name, '立春');

    final leapSolar = zw.solarFromLunar(2023, 2, 15, leap: true);
    final leapBack = zw.toLunar(leapSolar.year, leapSolar.month, leapSolar.day);
    expect(leapBack.isLeap, isTrue);
    expect(leapBack.month, 2);
    expect(leapBack.day, 15);

    expect(pc.daysBetween(DateTime(2026, 1, 1), DateTime(2026, 1, 11)), 10);
    expect(pc.zodiacAgeTable(2026, maxAge: 10).first.xuAge, 1);

    final hits = pc.searchAuspiciousDays(
      startY: 2026,
      startM: 1,
      startD: 1,
      spanDays: 60,
      almanac: almanac,
      huangDaoOnly: true,
    );
    expect(hits, isNotEmpty);
    expect(hits.every((h) => h.isHuangDao), isTrue);

    final gzHits = pc.searchByGanzhi(
      startYear: 2024,
      endYear: 2024,
      dayGz: '甲子',
      almanac: almanac,
    );
    expect(gzHits.any((h) => h.dateText == '2024-01-01'), isTrue);

    final ics = pc.buildTermsIcs(2026);
    expect(ics, contains('BEGIN:VCALENDAR'));
    expect(ics, contains('立春'));
    expect(ics, contains('天赦日'));

    // 24 節氣風景與三候對照
    expect(pc.solarTermMetaList.length, 24);
    for (var i = 0; i < 24; i++) {
      final meta = pc.solarTermMeta(i);
      expect(meta.hous.length, 3);
      expect(meta.houIcons.length, 3);
      expect(File(meta.assetPath).existsSync(), isTrue, reason: meta.assetPath);
    }
    expect(pc.solarTermMeta(21).file, '01_lichun.webp');
    expect(pc.solarTermMeta(0).file, '04_chunfen.webp');
    expect(pc.solarTermMeta(18).file, '22_dongzhi.webp');
    expect(pc.houIndexOf(0), 0);
    expect(pc.houIndexOf(4), 0);
    expect(pc.houIndexOf(5), 1);
    expect(pc.houIndexOf(10), 2);
    expect(pc.termProgressRatio(0, 15), 0.0);
    expect(pc.termProgressRatio(5, 10), closeTo(1 / 3, 1e-6));
    expect(pc.normalizeSolarBannerMode('minimal'), 'minimal');
    expect(pc.normalizeSolarBannerMode('off'), 'off');
    expect(pc.normalizeSolarBannerMode('invalid'), 'full');
  });

  testWidgets('首頁今日曆訊列顯示與開關、進入萬年曆並切換一般／命理師雙模式', (tester) async {
    final (_, getData) = await _startApp(tester);
    expect(find.byKey(const ValueKey('home-calendar-banner')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-calendar-banner')));
    await _settle(tester);

    expect(find.byKey(const ValueKey('pcal-mode-toggle')), findsOneWidget);
    // 預設為一般模式（3 個分頁：月曆、24 節氣、常用工具）
    expect(find.text('常用工具'), findsOneWidget);
    expect(find.text('五鼠遁十二時辰'), findsNothing);

    // 切換到命理師模式（4 個分頁：含黃曆找吉日、命理工具、十二時辰）
    await tester.tap(find.text('命理師'));
    await _settle(tester);
    expect(getData().settings['calendarProMode'], isTrue);
    expect(find.text('黃曆找吉日'), findsOneWidget);
    expect(find.text('五鼠遁十二時辰'), findsOneWidget);

    // 節氣風景橫幅、三候進度時間軸與顯示模式切換
    expect(find.byKey(const ValueKey('pcal-solar-banner')), findsOneWidget);
    expect(find.byKey(const ValueKey('pcal-hou-timeline')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pcal-banner-menu')));
    await _settle(tester);
    await tester.tap(find.text('僅時間軸（無背景圖）'), warnIfMissed: false);
    await _settle(tester);
    expect(getData().settings['calendarSolarBanner'], 'minimal');
    expect(find.byKey(const ValueKey('pcal-solar-banner')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pcal-banner-menu')));
    await _settle(tester);
    await tester.tap(find.text('關閉節氣橫幅'), warnIfMissed: false);
    await _settle(tester);
    expect(getData().settings['calendarSolarBanner'], 'off');
    expect(find.byKey(const ValueKey('pcal-solar-banner')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('pcal-banner-menu')));
    await _settle(tester);
    await tester.tap(find.text('風景橫幅＋時間軸'), warnIfMissed: false);
    await _settle(tester);
    expect(getData().settings['calendarSolarBanner'], 'full');

    // 切到「24 節氣」分頁：四季橫向時間軸與點選切換預覽
    await tester.tap(find.byKey(const ValueKey('pcal-tab-1')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('pcal-season-timeline')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pcal-term-node-21')));
    await _settle(tester);
    expect(find.text('跳至該日'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pcal-tab-0')));
    await _settle(tester);

    // 切到「看此日流日」返回首頁並測試收起首頁今日曆訊列
    await tester.ensureVisible(find.byKey(const ValueKey('pcal-open-daily')));
    await tester.tap(find.byKey(const ValueKey('pcal-open-daily')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('home-calendar-banner')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-calendar-banner-hide')));
    await _settle(tester);
    expect(getData().settings['calendarBanner'], isFalse);
    expect(find.byKey(const ValueKey('home-calendar-banner')), findsNothing);

    // 也可從「運勢 → 萬年曆」開啟
    await openTool(tester, '萬年曆');
    expect(find.byKey(const ValueKey('pcal-mode-toggle')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
