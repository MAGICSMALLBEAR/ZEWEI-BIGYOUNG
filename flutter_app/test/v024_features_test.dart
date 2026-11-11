// 0.24.x 新功能：四柱與節氣
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/bazi.dart' as bz;
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/ziwei.dart' as zw;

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
}
