// 顯示設定：字級四段、字型（內建 3 種＋下載 7 種）
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/display_prefs.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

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
  late Directory tmp;
  setUp(() {
    rootBundle.clear();
    tmp = Directory.systemTemp.createTempSync('ziwei_fonts');
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => tmp.path);
  });
  tearDown(() {
    displayNotifier.value = const DisplayPrefs();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    tmp.deleteSync(recursive: true);
  });

  test('設定值驗證：未知字級或字型退回預設', () {
    expect(DisplayPrefs.fromSettings({}), const DisplayPrefs());
    expect(DisplayPrefs.fromSettings({'textScale': 1.3, 'fontKey': 'iansui'}),
        const DisplayPrefs(scale: 1.3, fontKey: 'iansui'));
    expect(DisplayPrefs.fromSettings({'textScale': 5, 'fontKey': 'comic'}), const DisplayPrefs());
    expect(textScaleOptions.map((o) => o.$1), ['極小', '小', '中', '中大', '大', '特大']);
    expect(fontOptions.where((f) => !f.isSystem).length, greaterThanOrEqualTo(10));
    expect(fontOptions.where((f) => f.bundled && !f.isSystem).map((f) => f.family),
        ['Huninn', 'Noto Sans TC', 'Iansui']);
  });

  test('FontStore：內建字型免下載；未下載的回報未就緒；刪除後不再佔空間', () async {
    final store = FontStore(tmp.path);
    expect(store.isReady(fontByKey('huninn')), isTrue);
    final wenkai = fontByKey('wenkai');
    expect(store.isReady(wenkai), isFalse);
    expect(await store.ensureLoaded(wenkai), isFalse);
    // 模擬已下載：放一個內建字型檔當作文楷
    final f = File('${tmp.path}/fonts/wenkai.ttf')..createSync(recursive: true);
    f.writeAsBytesSync(File('assets/fonts/Huninn.ttf').readAsBytesSync());
    expect(store.isReady(wenkai), isTrue);
    expect(store.downloadedMB(), greaterThan(4));
    expect(await store.ensureLoaded(wenkai), isTrue);
    await store.remove(wenkai);
    expect(store.isReady(wenkai), isFalse);
    expect(store.downloadedMB(), 0);
  });

  for (final size in const [Size(360, 640), Size(430, 1400)]) {
    testWidgets('特大字級在 ${size.width.toInt()} 寬螢幕上命盤不溢出', (tester) async {
      memoryData.settings['textScale'] = 1.3;
      await start(tester, size: size);
      expect(displayNotifier.value.scale, 1.3);
      expect(find.text('紫微斗數命盤'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('顯示設定：切換字級與內建字型，全 App 套用並存檔', (tester) async {
    await start(tester);
    await openTool(tester, '顯示設定');
    expect(find.text('顯示設定'), findsWidgets);
    await tester.tap(find.text('大'));
    await settle(tester);
    expect(displayNotifier.value.scale, 1.15);
    expect(memoryData.settings['textScale'], 1.15);

    final tile = find.byKey(const ValueKey('font-huninn'));
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await settle(tester);
    expect(memoryData.settings['fontKey'], 'huninn');
    final ctx = tester.element(find.text('顯示設定').first);
    expect(Theme.of(ctx).textTheme.bodyMedium?.fontFamily, 'Huninn');
    expect(MediaQuery.of(ctx).textScaler.scale(10), closeTo(11.5, 0.01));
    // 需下載的字型標示大小
    expect(find.textContaining('需下載 27.8 MB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
