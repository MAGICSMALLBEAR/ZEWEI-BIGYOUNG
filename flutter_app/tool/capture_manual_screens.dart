// 圖文手冊截圖產生器。只使用虛構資料，不呼叫 Gemini 或讀取使用者資料。
// 執行：flutter test tool/capture_manual_screens.dart --reporter expanded
// 可用 ZIWEI_MANUAL_OUTPUT 指定輸出目錄；預設 ../docs/images/manual。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

import '../test/ui_helpers.dart';

final screenKey = GlobalKey();
late Directory scratch;

LibraryData demoLibrary() => LibraryData(
      settings: {'leap': '本月', 'leapRuleVersion': 2},
      records: [
        LibraryData.record({
          'id': 'manual-demo-a',
          'name': '示範甲（虛構）',
          'date': '1990-07-12',
          'time': '04:56',
          'gender': '男',
          'year': 2026,
          'place': '',
          'saved': true,
          'category': '練習盤',
          'tags': ['教學示範'],
          'notes': '本紀錄僅用於操作手冊，不代表真實人物。',
          'palaceNotes': {'官祿': '示範：年度學習目標'},
        }),
        LibraryData.record({
          'id': 'manual-demo-b',
          'name': '示範乙（虛構）',
          'date': '1992-03-18',
          'time': '14:20',
          'gender': '女',
          'year': 2026,
          'place': '',
          'saved': true,
          'category': '練習盤',
          'tags': ['教學示範'],
        }),
      ],
      events: [
        {
          'id': 'manual-event-1',
          'profile': 'manual-demo-a',
          'title': '示範：完成進修課程',
          'year': 2026,
          'month': 6,
          'palace': '官祿',
          'direction': '吉',
          'outcome': '待驗證',
          'notes': '虛構事件，僅供示範操作。'
        },
      ],
    );

Future<void> settle(WidgetTester tester) async {
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> start(WidgetTester tester, {bool wide = false}) async {
  const size = Size(430, 1000);
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
  });
  await tester.pumpWidget(RepaintBoundary(
    key: screenKey,
    child: ZiweiApp(
      key: UniqueKey(),
      loadLibrary: () async => demoLibrary(),
      saveLibrary: (_) async {},
    ),
  ));
  for (var i = 0; i < 30; i++) {
    await settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
  await openTool(tester, '命盤庫（');
  await tap(tester, find.textContaining('示範甲（虛構）').first);
  if (wide) {
    const desktop = Size(1440, 1000);
    await tester.binding.setSurfaceSize(desktop);
    tester.view.physicalSize = desktop;
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
  }
}

Future<void> capture(WidgetTester tester, String name) async {
  ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
      .clearSnackBars();
  await tester.pump(const Duration(seconds: 1));
  await settle(tester);
  final error = tester.takeException();
  if (error != null) throw error;
  final boundary =
      screenKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = Directory(
        Platform.environment['ZIWEI_MANUAL_OUTPUT'] ?? '../docs/images/manual');
    await out.create(recursive: true);
    await File('${out.path}/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  WidgetsApp.debugAllowBannerOverride = false;
  setUpAll(() async {
    final font = File('C:/Windows/Fonts/msjh.ttc');
    if (!font.existsSync()) throw StateError('需要中文字型 msjh.ttc；請依平台調整產生器。');
    for (final family in ['PingFang TC', 'Roboto', 'Ahem']) {
      final loader = FontLoader(family);
      loader.addFont(Future.value(font.readAsBytesSync().buffer.asByteData()));
      await loader.load();
    }
    for (final font in {
      'Huninn': 'assets/fonts/Huninn.ttf',
      'Noto Sans TC': 'assets/fonts/NotoSansTC-Regular.ttf',
      'Iansui': 'assets/fonts/Iansui-Regular.ttf',
    }.entries) {
      final loader = FontLoader(font.key);
      loader.addFont(
          Future.value(File(font.value).readAsBytesSync().buffer.asByteData()));
      await loader.load();
    }
    final iconFont = File(
        'C:/src/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (iconFont.existsSync()) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(
          Future.value(iconFont.readAsBytesSync().buffer.asByteData()));
      await loader.load();
    }
  });
  setUp(() async {
    rootBundle.clear();
    scratch = await Directory.systemTemp.createTemp('ziwei-manual-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => scratch.path);
    messenger.setMockMethodCallHandler(
        const MethodChannel('tw.dageng.ziwei/device'), (_) async => null);
    messenger.setMockMethodCallHandler(
        const MethodChannel('tw.dageng.ziwei/daily'), (call) async {
      if (call.method == 'status') {
        return {'notify': false, 'days': 0, 'permission': true};
      }
      if (call.method == 'launchAction') return {'daily': false, 'link': null};
      return true;
    });
  });
  tearDown(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'plugins.flutter.io/path_provider',
      'tw.dageng.ziwei/device',
      'tw.dageng.ziwei/daily'
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
    await scratch.delete(recursive: true);
  });

  final scenes = <String, Future<void> Function(WidgetTester)>{
    '01-home': (_) async {},
    '02-birth-form': (t) => openBirthForm(t),
    '03-navigation': (t) => tap(t, find.text('分析').last),
    '04-library': (t) => openTool(t, '命盤庫（'),
    '05-save-chart': (t) => openTool(t, '儲存命盤'),
    '06-calendar': (t) => openTool(t, '運勢日曆'),
    '07-events': (t) => openTool(t, '事件日誌與年度回顧'),
    '08-rectification': (t) async {
      await openTool(t, '定盤');
      await tap(t, find.text('以人生事件驗證時辰'));
    },
    '09-unknown-hour': (t) => openTool(t, '時辰不詳'),
    '10-ai-assistant': (t) async {
      await openTool(t, 'AI 助教');
      await tap(t, find.text('Gemini 智能問答').last);
    },
    '11-synastry': (t) async {
      await openTool(t, '合盤');
      await tap(t, find.text('帶入我的盤'));
    },
    '12-display': (t) => openTool(t, '顯示設定'),
    '13-school': (t) async {
      await tap(t, find.text('我的').last);
      await tap(t, find.text('門派與盤面設定').last);
    },
    '14-flying-table': (t) => openTool(t, '飛化總表'),
    '15-annual-review': (t) async {
      await openTool(t, '事件日誌與年度回顧');
      await tap(t, find.text('年度回顧').last);
    },
    '16-month-period': (t) => periodTab(t, '流月'),
    '17-desktop': (_) async {},
  };
  for (final scene in scenes.entries) {
    testWidgets('手冊截圖 ${scene.key}', (tester) async {
      await start(tester, wide: scene.key == '17-desktop');
      await scene.value(tester);
      await capture(tester, scene.key);
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    });
  }
}
