// 手機尺寸下實際操作課程清單與主題延伸觀看；無須啟動 Android 模擬器。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ui_helpers.dart';
import 'package:ziwei/companion.dart';
import 'package:ziwei/main.dart';

final _screenKey = GlobalKey();

Future<void> capture(WidgetTester tester, String name) async {
  final output = Platform.environment['ZIWEI_QA_OUTPUT'];
  if (output == null) return;
  final boundary =
      _screenKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(output).create(recursive: true);
    await File('$output/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> loadApp(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(430, 932));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester
      .pumpWidget(RepaintBoundary(key: _screenKey, child: const ZiweiApp()));
  for (var i = 0; i < 40; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 75)));
    await tester.pump();
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    CompanionController.instance.onPersist = null;
    CompanionController.instance.completeOnboarding();
  });
  setUpAll(() async {
    // 測試預設字型為 Ahem；載入本機中文字型以便用真實字寬檢查手機排版。
    final fontFile = File('C:/Windows/Fonts/msjh.ttc');
    if (fontFile.existsSync()) {
      final loader = FontLoader('PingFang TC');
      loader.addFont(
          Future.value(fontFile.readAsBytesSync().buffer.asByteData()));
      await loader.load();
    }
  });

  testWidgets('課程清單可展開摘要、時間及最後一課', (tester) async {
    await loadApp(tester);
    await openTool(tester, '課程');
    expect(find.byType(ExpansionTile), findsNWidgets(17));
    final first = find.textContaining('第 12 節');
    await tester.ensureVisible(first);
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.textContaining('建立本命盤的閱讀順序'), findsOneWidget);
    expect(find.text('07:24　案例一：逐宮讀出人物特徵'), findsOneWidget);
    expect(find.textContaining('逐宮讀出人物特徵'), findsOneWidget);
    await capture(tester, 'courses');
    final last = find.textContaining('第 28 節');
    await tester.ensureVisible(last);
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(find.textContaining('整理課程中的紫微風水取位方法'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('財運延伸觀看顯示相關課程與已補齊的合作前提', (tester) async {
    await loadApp(tester);
    await tester.ensureVisible(find.text('財運'));
    await tester.tap(find.text('財運'));
    await tester.pumpAndSettle();
    final list = find.byType(ListView).last;
    await tester.scrollUntilVisible(
      find.text('吳明光延伸觀看'),
      300,
      scrollable:
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
      maxScrolls: 80,
    );
    await tester.pumpAndSettle();
    expect(find.text('吳明光延伸觀看'), findsOneWidget);
    expect(find.text('簡少年實戰提示'), findsOneWidget);
    expect(find.text('14-1　如何看「財運」'), findsOneWidget);
    expect(find.textContaining('如何看健康狀態'), findsNothing);
    expect(find.textContaining('第 24 節'), findsOneWidget);
    expect(find.textContaining('第 25 節'), findsOneWidget);
    expect(find.textContaining('第 20 節'), findsNothing);
    final practical = find.textContaining('第 25 節');
    await tester.ensureVisible(practical);
    await tester.tap(practical);
    await tester.pumpAndSettle();
    expect(find.text('33:24　合作對象：太歲入卦與適用前提'), findsOneWidget);
    expect(find.textContaining('彼此熟識或已有長期合作關係者'), findsOneWidget);
    await tester.ensureVisible(find.textContaining('彼此熟識或已有長期合作關係者'));
    await tester.pumpAndSettle();
    await capture(tester, 'wealth_extended');
    expect(tester.takeException(), isNull);
  });
}
