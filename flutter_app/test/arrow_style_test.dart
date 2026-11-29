// 飛星箭頭：樣式組、線寬、箭頭、四化顏色；雙擊宮位隱藏／顯示飛星
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/arrow_settings_ui.dart';
import 'package:ziwei/arrow_style.dart';
import 'package:ziwei/flying_painter.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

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

/// 宮格上的宮名（身宮會多「・身」）
Finder cell(String name) => find
    .byWidgetPredicate((w) =>
        w is Text && (w.data == name || w.data == '$name・身') && w.style?.fontWeight == FontWeight.w600)
    .first;

Finder flyingPaint() =>
    find.byWidgetPredicate((w) => w is CustomPaint && w.painter is FlyingLinesPainter);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  setUp(() {
    rootBundle.clear();
    tmp = Directory.systemTemp.createTempSync('ziwei_arrow');
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => tmp.path);
  });
  tearDown(() {
    arrowNotifier.value = const ArrowStyle();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    tmp.deleteSync(recursive: true);
  });

  test('樣式存讀：顏色與樣式組；壞值退回預設', () {
    final s = const ArrowStyle()
        .withPreset('醒目')
        .copyWith(colors: {...defaultHuaColors, '忌': huaPalette[4]});
    final back = ArrowStyle.fromJson(jsonDecode(jsonEncode(s.toJson())));
    expect(back, s);
    expect(back.presetName, '醒目');
    expect(back.color('忌'), huaPalette[4]);
    // 換樣式組保留自選顏色
    expect(back.withPreset('簡約').color('忌'), huaPalette[4]);
    expect(back.withPreset('簡約').curved, isFalse);
    expect(ArrowStyle.fromJson({'width': 99, 'head': 'star', 'colors': {'祿': 'red'}}), const ArrowStyle());
    expect(ArrowStyle.fromJson(null), const ArrowStyle());
    expect(const ArrowStyle().presetName, '經典');
    expect(huaPalette.first, defaultHuaColors['祿']);
  });

  testWidgets('每種箭頭樣式都畫得出來（預覽不丟例外）', (tester) async {
    for (final head in ArrowHead.values) {
      for (final curved in [true, false]) {
        await tester.pumpWidget(MaterialApp(
            home: CustomPaint(
                size: const Size(300, 100),
                painter: ArrowPreviewPainter(ArrowStyle(head: head, curved: curved, width: 3.4)))));
        expect(tester.takeException(), isNull, reason: '$head curved=$curved');
      }
    }
  });

  testWidgets('顯示設定改箭頭樣式與顏色，盤面飛星跟著換並存檔', (tester) async {
    await start(tester);
    await tester.tap(cell('命宮'));
    await tester.pump(const Duration(milliseconds: 400)); // 單擊要等雙擊判定逾時
    await settle(tester);
    expect(flyingPaint(), findsOneWidget);

    await openTool(tester, '顯示設定');
    await tester.tap(find.byKey(const ValueKey('ds-tab-hua')));
    await settle(tester);
    final preset = find.widgetWithText(ChoiceChip, '簡約');
    await tester.ensureVisible(preset);
    await tester.tap(preset);
    await settle(tester);
    final red = find.byKey(ValueKey('color-忌-${huaPalette[4].toARGB32()}'));
    await tester.ensureVisible(red);
    await tester.tap(red);
    await settle(tester);
    expect(arrowNotifier.value.presetName, '簡約');
    expect(arrowNotifier.value.color('忌'), huaPalette[4]);
    final saved = ArrowStyle.fromJson(memoryData.settings['arrowStyle']);
    expect(saved, arrowNotifier.value);

    Navigator.of(tester.element(find.text('顯示設定').first)).pop();
    await settle(tester);
    final painter = tester.widget<CustomPaint>(flyingPaint()).painter as FlyingLinesPainter;
    expect(painter.style.color('忌'), huaPalette[4]);
    expect(painter.style.curved, isFalse);
    // 飛星標籤避開宮名：佔位區涵蓋盤面上的宮名文字
    expect(painter.avoid, hasLength(12));
    final origin = tester.getTopLeft(flyingPaint());
    for (final name in const ['命宮', '兄弟', '夫妻', '子女', '財帛', '疾厄', '遷移', '交友', '官祿', '田宅', '福德', '父母']) {
      final r = tester.getRect(cell(name)).shift(-origin);
      expect(painter.avoid.any((z) => z.inflate(1).contains(r.centerLeft + const Offset(2, 0)) && z.inflate(1).contains(r.centerRight - const Offset(2, 0))),
          isTrue, reason: '$name 宮名 $r 應在佔位區內');
    }

    // 恢復預設
    await openTool(tester, '顯示設定');
    await tester.tap(find.byKey(const ValueKey('ds-tab-hua')));
    await settle(tester);
    final reset = find.descendant(
        of: find.byType(ArrowSettingsSection), matching: find.text('恢復預設'));
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await settle(tester);
    expect(arrowNotifier.value, const ArrowStyle());
    expect(tester.takeException(), isNull);
  });

  testWidgets('雙擊宮位隱藏飛星，再雙擊顯示；單擊其他宮換飛星並取消隱藏', (tester) async {
    await start(tester);
    Future<void> doubleTap(Finder f) async {
      await tester.tap(f);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(f);
      await settle(tester);
    }

    // 沒有飛星時雙擊只提示
    await doubleTap(cell('財帛'));
    expect(find.textContaining('目前沒有飛星可隱藏'), findsOneWidget);

    await tester.tap(cell('命宮'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(flyingPaint(), findsOneWidget);

    expect(find.textContaining('飛星：命宮（'), findsOneWidget); // 命宮不重複「宮」
    await doubleTap(cell('命宮'));
    expect(flyingPaint(), findsNothing);
    expect(find.textContaining('飛星已隱藏：命宮（'), findsWidgets);
    // 隱藏時單擊同一宮：重新顯示飛星，而不是打開解讀
    await tester.tap(cell('命宮'));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    expect(flyingPaint(), findsOneWidget);

    await doubleTap(cell('夫妻'));
    expect(flyingPaint(), findsNothing);
    await doubleTap(cell('夫妻'));
    expect(flyingPaint(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
