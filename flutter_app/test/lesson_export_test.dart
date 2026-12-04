import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ziwei/lesson_export.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/pdf_image_builder.dart';
import 'package:ziwei/share_long.dart';
import 'ui_helpers.dart';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('純 Dart PDF 產生器', () {
    test('rgbaToRgb 去除 Alpha 通道並依白底混合', () {
      final rgba = Uint8List.fromList([10, 20, 30, 255, 40, 50, 60, 128]);
      final rgb = rgbaToRgb(rgba, 2, 1);
      expect(rgb, [10, 20, 30, 147, 152, 157]);
    });

    test('buildImagePdf 可產出含 xref 與 %%EOF 的多頁 FlateDecode PDF 1.4', () {
      final pages = <PdfRgbPage>[];
      for (var i = 0; i < 10; i++) {
        const w = 16, h = 12;
        final rgb = Uint8List(w * h * 3);
        for (var k = 0; k < rgb.length; k += 3) {
          rgb[k] = (i * 20) & 0xFF;
          rgb[k + 1] = 100;
          rgb[k + 2] = 180;
        }
        pages.add(PdfRgbPage(width: w, height: h, rgbBytes: rgb));
      }

      final bytes = buildImagePdf(pages);
      final text = latin1.decode(bytes, allowInvalid: true);
      expect(text.startsWith('%PDF-1.4\n'), isTrue);
      expect(text.endsWith('%%EOF\n'), isTrue);
      expect(text, contains('/Type /Pages'));
      expect(text, contains('/Count 10 >>'));
      expect('/Filter /FlateDecode'.allMatches(text).length, 10);

      // 驗證 xref 與每個物件的實際 byte offset 完全吻合
      final xrefMatch = RegExp(r'startxref\n(\d+)\n%%EOF').firstMatch(text);
      expect(xrefMatch, isNotNull);
      final startXref = int.parse(xrefMatch!.group(1)!);
      expect(text.substring(startXref, startXref + 4), 'xref');
      final entries = RegExp(r'(\d{10}) 00000 n ').allMatches(text.substring(startXref)).toList();
      expect(entries.length, 2 + pages.length * 3);
      for (final m in entries) {
        final offset = int.parse(m.group(1)!);
        expect(text.substring(offset, offset + 10), contains(' obj\n'));
      }
    });
  });

  group('講解步驟匯出範圍、標頭與畫布合成', () {
    test('PDF 最多 60 步、PNG 最多 8 步且反序先夾起點', () {
      expect(clampLessonExportRange(20, 12, 3, isPdf: true), (start: 12, end: 12));
      expect(clampLessonExportRange(20, 2, 15, isPdf: false), (start: 2, end: 9));
      expect(clampLessonExportRange(20, 15, 2, isPdf: false), (start: 15, end: 15));
      expect(clampLessonExportRange(70, 0, 69, isPdf: true), (start: 0, end: 59));
    });

    test('隱私模式遮蔽命主姓名與出生年月日', () {
      final pub = lessonExportHeader(
        name: '王小明',
        birthSummary: '1990-07-12 04:56 男',
        schoolSummary: '閏月本月',
        privacy: false,
      );
      expect(pub, contains('王小明・紫微斗數講解講義'));
      expect(pub, contains('1990-07-12'));

      final priv = lessonExportHeader(
        name: '王小明',
        birthSummary: '1990-07-12 04:56 男',
        schoolSummary: '閏月本月',
        privacy: true,
      );
      expect(priv, isNot(contains('王小明')));
      expect(priv, isNot(contains('1990-07-12')));
      expect(priv, contains('某君・紫微斗數講解講義'));
    });

    test('renderLessonPdfPage 與 composeLessonLongImage 可產出合法 PNG 與尺寸限制', () async {
      Future<ui.Image> solidImg(int w, int h) async {
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec);
        c.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFFFAF6EE));
        final pic = rec.endRecording();
        final img = await pic.toImage(w, h);
        pic.dispose();
        return img;
      }

      const palette = LongImageColors(
        background: Color(0xFFFAF6EE),
        text: Color(0xFF222222),
        heading: Color(0xFF5C3D1E),
        line: Color(0xFFD9CBB6),
        muted: Color(0xFF777777),
      );

      final board = await solidImg(400, 500);
      final page = await renderLessonPdfPage(
        board,
        stepIndex: 0,
        totalSteps: 2,
        pageNumber: 1,
        totalPages: 2,
        headerTitle: '範例講義',
        headerSubtitle: '1990-07-12 男',
        stepSummary: '命宮（子）・2026 流年',
        note: '先看命宮主星與三方四正',
        colors: palette,
        includeHeader: true,
      );
      expect(page.width, greaterThan(400));
      expect(page.height, greaterThan(500));
      expect(page.rgbBytes.length, page.width * page.height * 3);
      board.dispose();

      final items = <({ui.Image board, int stepIndex, String summary, String note})>[];
      for (var i = 0; i < 8; i++) {
        items.add((
          board: await solidImg(300, 375),
          stepIndex: i,
          summary: '宮$i・2026 流年',
          note: '第 ${i + 1} 步重點說明',
        ));
      }
      final png = await composeLessonLongImage(
        items,
        headerTitle: '長圖講義',
        headerSubtitle: '匿名模式',
        colors: palette,
      );
      for (final it in items) {
        it.board.dispose();
      }
      // PNG magic header
      expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      expect(frame.image.height, lessThanOrEqualTo(maxLongLessonHeightPx));
      frame.image.dispose();
      codec.dispose();
    });
  });

  group('講解步驟匯出對話框與盤面還原測試', () {
    testWidgets('開啟匯出講義對話框：有可見筆跡時顯示提醒、PNG 上限 8 步、關閉後原狀態保留', (tester) async {
      final memoryData = LibraryData(
        settings: {'leap': '本月', 'leapRuleVersion': 2},
        records: [
          {
            'id': 'r1',
            'name': '甲同學',
            'date': '1990-07-12',
            'time': '04:56',
            'gender': '男',
            'year': 2026,
            'place': '',
            'annotations': {
              'v': 1,
              'strokes': [
                {
                  'k': 'pen',
                  'c': '#d32f2f',
                  'w': 0.007,
                  'p': [
                    [0.1, 0.1],
                    [0.2, 0.2],
                  ],
                  'l': 0,
                }
              ],
            },
            'lessonSteps': [
              for (var i = 0; i < 10; i++) {'note': '步驟 ${i + 1}', 'palace': i % 12, 'year': 2026},
            ],
          }
        ],
      );

      await tester.binding.setSurfaceSize(const Size(430, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      const device = MethodChannel('tw.dageng.ziwei/device');
      const daily = MethodChannel('tw.dageng.ziwei/daily');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProvider, (_) async => '.');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(device, (_) async => null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(daily, (_) async => null);
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pathProvider, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(device, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(daily, null);
      });

      await tester.pumpWidget(ZiweiApp(
        loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map),
        saveLibrary: (_) async {},
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();

      await openTool(tester, '命盤庫（');
      await _tap(tester, find.text('甲同學'));
      ScaffoldMessenger.of(tester.element(find.byKey(const ValueKey('board-draw-btn')))).clearSnackBars();
      await tester.pumpAndSettle();

      await _tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
      await tester.ensureVisible(find.byKey(const ValueKey('cm-lesson')));
      await _tap(tester, find.byKey(const ValueKey('cm-lesson')));
      await _tap(tester, find.byKey(const ValueKey('lesson-export')));

      expect(find.byKey(const ValueKey('lesson-export-dialog')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('lesson-export-privacy')));
      expect(find.byKey(const ValueKey('lesson-export-privacy-warn')), findsOneWidget);
      expect(find.textContaining('隱私遮罩不會遮住手寫筆跡'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('lesson-export-png')));
      expect(find.textContaining('長圖模式單次最多 8 步'), findsOneWidget);
      expect(find.text('匯出長圖（8 步）'), findsOneWidget);

      await _tap(tester, find.text('取消'));
      expect(find.byKey(const ValueKey('lesson-export-dialog')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
