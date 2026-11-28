import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ziwei/device_services.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
  await tester.pumpAndSettle();
}

Future<void> _startWide(WidgetTester tester,
    {Size size = const Size(1440, 960)}) async {
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
  });
  var data = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async =>
        LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map),
    saveLibrary: (next) async {
      data = LibraryData.fromJson(jsonDecode(jsonEncode(next.toJson())) as Map);
    },
  ));
  for (var i = 0; i < 15; i++) {
    await _settle(tester);
    if (find.byKey(const ValueKey('tool-search-open')).evaluate().isNotEmpty) {
      break;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_pathProvider, (call) async => '.');
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_pathProvider, null);
    messenger.setMockMethodCallHandler(DeviceServices.channel, null);
  });

  testWidgets('桌面三欄：可透過按鈕與 Ctrl+B / Ctrl+I 收合與展開左右欄',
      (tester) async {
    await _startWide(tester);
    expect(find.byKey(const ValueKey('tool-search-open')), findsOneWidget);
    expect(find.textContaining('命宮（'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('wide-toggle-left')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('tool-search-open')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('wide-toggle-right')));
    await _settle(tester);
    expect(find.textContaining('命宮（'), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await _settle(tester);
    expect(find.byKey(const ValueKey('tool-search-open')), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await _settle(tester);
    expect(find.textContaining('命宮（'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面快捷鍵：Ctrl+K 開啟找功能；F11 進入全螢幕並以 Esc 退出',
      (tester) async {
    await _startWide(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await _settle(tester);
    expect(find.byKey(const ValueKey('tool-search')), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await _settle(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.f11);
    await _settle(tester);
    expect(find.byKey(const ValueKey('board-fullscreen')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);
    expect(find.byKey(const ValueKey('board-fullscreen')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('DeviceServices 桌面通道方法正確傳遞參數與回傳值', () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(DeviceServices.channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'saveBytes':
          return r'C:\Users\demo\Desktop\chart.png';
        case 'openPath':
          return true;
        case 'setWindowTheme':
          return null;
      }
      return null;
    });

    final path = await DeviceServices.saveBytes(
      'chart.png',
      Uint8List.fromList([1, 2, 3]),
    );
    expect(path, r'C:\Users\demo\Desktop\chart.png');
    final opened = await DeviceServices.openPath(path!, reveal: true);
    expect(opened, isTrue);
    await DeviceServices.setWindowTheme('dark');

    expect(calls.map((c) => c.method).toList(),
        ['saveBytes', 'openPath', 'setWindowTheme']);
    expect((calls[0].arguments as Map)['name'], 'chart.png');
    expect((calls[1].arguments as Map)['reveal'], isTrue);
    expect((calls[2].arguments as Map)['mode'], 'dark');
  });
}
