// 手機尺寸下實際操作課程清單與主題延伸觀看；無須啟動 Android 模擬器。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/companion.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/study_marks.dart';

import 'ui_helpers.dart';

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

  testWidgets('課程分節「記一筆」存影片時間筆記，我的書籤與筆記列得到', (tester) async {
    await loadApp(tester);
    await openTool(tester, '課程');
    final first = find.textContaining('第 12 節');
    await tester.ensureVisible(first);
    await tester.tap(first);
    await tester.pumpAndSettle();
    final add = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('video-note-add-')).first;
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    final start = tester.widget<TextField>(find.byKey(const ValueKey('video-note-time'))).controller!.text;
    await tester.tap(find.byKey(const ValueKey('video-note-shift10')));
    await tester.enterText(find.byKey(const ValueKey('video-note-text')), '這段要重看');
    await tester.tap(find.byKey(const ValueKey('video-note-save')));
    await tester.pumpAndSettle();
    final at = StudyMarks.formatTime(StudyMarks.parseTime(start)! + 10);
    expect(find.text('▶ $at'), findsOneWidget);
    expect(find.text('這段要重看'), findsOneWidget);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    await openTool(tester, '我的書籤與筆記');
    expect(find.textContaining('影片筆記 1'), findsOneWidget);
    expect(find.text('這段要重看'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('看盤題庫：從選單開啟，用目前命盤出題、作答看依據（手機寬度不溢位）', (tester) async {
    await loadApp(tester);
    await openTool(tester, '看盤題庫');
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('quiz-source-目前命盤'))).selected, isTrue);
    await tester.tap(find.byKey(const ValueKey('quiz-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quiz-board')), findsOneWidget);
    final opt = find.byKey(const ValueKey('quiz-opt-0'));
    await tester.scrollUntilVisible(opt, 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(opt);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quiz-result')), findsOneWidget);
    expect(find.byKey(const ValueKey('quiz-basis')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('講義範例盤練習：從選單開啟清單、進到一張範例盤（手機寬度不溢位）', (tester) async {
    await loadApp(tester);
    await openTool(tester, '講義範例盤練習');
    for (var i = 0; i < 20 && find.byKey(const ValueKey('pr-ex-ch1-6-22')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.textContaining('講義 60 張範例盤'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pr-ex-ch1-6-22')));
    await tester.pumpAndSettle();
    expect(find.text('流年大限的用途：找出容易出問題的時間點'), findsOneWidget);
    expect(find.byKey(const ValueKey('quiz-board')), findsOneWidget);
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
