// 無障礙（U6）：系統字級放大時主畫面、五組功能清單、學習路徑與使用統計不溢出；圖示按鈕都念得出用途
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');
const _dailyChannel = MethodChannel('tw.dageng.ziwei/daily');
const _deviceChannel = MethodChannel('tw.dageng.ziwei/device');
LibraryData _mem = LibraryData();

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester, double scale) async {
  const size = Size(390, 844);
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(_mem.toJson())) as Map),
    saveLibrary: (data) async => _mem = LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map),
  ));
  for (var i = 0; i < 15; i++) {
    await _settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    _mem = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2, 'onboardingDone': true, 'companionTourDone': true});
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_pathProvider, (_) async => '.');
    messenger.setMockMethodCallHandler(_deviceChannel, (_) async => 480);
    messenger.setMockMethodCallHandler(_dailyChannel, (call) async {
      if (call.method == 'status') return {'notify': false, 'days': 0, 'permission': true};
      if (call.method == 'launchAction') return {'daily': false, 'link': null};
      return true;
    });
  });

  tearDown(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_pathProvider, null);
    messenger.setMockMethodCallHandler(_deviceChannel, null);
    messenger.setMockMethodCallHandler(_dailyChannel, null);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('系統字級 ×$scale：主畫面與五組功能清單不溢出', (tester) async {
      await _start(tester, scale);
      expect(tester.takeException(), isNull);
      for (final g in ['運勢', '分析', '占卜', '學習', '我的']) {
        await tester.tap(find.text(g).last);
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: '$g 組');
        await tester.tapAt(const Offset(195, 20));
        await _settle(tester);
      }
    });
  }

  testWidgets('系統字級 ×2：學習路徑與使用統計不溢出，圖示按鈕有說明', (tester) async {
    await _start(tester, 2.0);
    await tester.tap(find.text('學習').last);
    await _settle(tester);
    final lp = find.text('學習路徑').last;
    await tester.ensureVisible(lp);
    await tester.tap(lp);
    await _settle(tester);
    expect(find.byKey(const ValueKey('learning-path')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await _settle(tester);

    await tester.tap(find.text('我的').last);
    await _settle(tester);
    final us = find.text('使用統計').last;
    await tester.ensureVisible(us);
    await tester.tap(us);
    await _settle(tester);
    expect(find.byKey(const ValueKey('usage-stats')), findsOneWidget);
    expect(find.text('學習路徑'), findsWidgets, reason: '剛才開過的學習路徑應記進使用統計');
    expect(tester.takeException(), isNull);

    for (final b in tester.widgetList<IconButton>(find.byType(IconButton))) {
      expect(b.tooltip, isNotNull, reason: '${b.icon}');
    }
  });
}
