// 講義書籤與劃線、影片時間筆記、我的書籤與筆記：畫面操作（與 PWA dom_test.mjs 同流程）
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/lecture_pages.dart';
import 'package:ziwei/study_marks.dart';
import 'package:ziwei/study_marks_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, dynamic> learning;
  var saves = 0;
  setUp(() {
    // 資產快取裡的讀取若建在前一個測試的假時鐘裡，之後就永遠讀不完
    rootBundle.clear();
    LecturePages.reset();
    learning = {};
    saves = 0;
    LectureMarkHost.current = LectureMarkHost(learning: () => learning, save: () async => saves++);
  });
  tearDown(() => LectureMarkHost.current = null);

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));
  Future<void> openPage(WidgetTester tester) async {
    await tester.pumpWidget(host(const SourceLinks(source: {'teacher': '簡少年', 'book': 'ch9-10', 'pages': [104]})));
    await tester.tap(find.byKey(const ValueKey('lecture-ch9-10-104')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
  }

  String? highlightKey() => learning.keys.where((k) => k.startsWith('lecture-mark:ch9-10:104:') && !k.endsWith(':bm')).firstOrNull;

  testWidgets('講義頁：加書籤、劃線（擋下不在本頁的字）、改顏色附註、刪除', (tester) async {
    await openPage(tester);
    expect(find.text('簡少年講義 ch9-10　第 104 頁'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('lecture-bookmark')));
    await tester.pumpAndSettle();
    expect((learning['lecture-mark:ch9-10:104:bm'] as Map)['kind'], 'bookmark');
    expect(find.byTooltip('移除書籤'), findsOneWidget);
    expect(find.text('本頁書籤與劃線'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('lecture-highlight')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('lecture-hl-quote')), '不在這一頁的字');
    await tester.tap(find.byKey(const ValueKey('lecture-hl-save')));
    await tester.pumpAndSettle();
    expect(find.text('這一頁找不到這段文字'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('lecture-hl-quote')), '田宅宮代表家運變動');
    await tester.tap(find.byKey(const ValueKey('lecture-hl-color-green')));
    await tester.enterText(find.byKey(const ValueKey('lecture-hl-note')), '家運');
    await tester.tap(find.byKey(const ValueKey('lecture-hl-save')));
    await tester.pumpAndSettle();
    final k = highlightKey()!;
    expect(learning[k], containsPair('quote', '田宅宮代表家運變動'));
    expect(learning[k], containsPair('color', 'green'));
    expect(learning[k], containsPair('note', '家運'));
    expect(StudyMarks.validMark(learning[k]), isTrue);
    expect(find.textContaining('「田宅宮代表家運變動」'), findsOneWidget);
    // 講義文字上有劃線底色
    final rich = tester.widget<SelectableText>(find.byKey(const ValueKey('lecture-text')));
    final spans = (rich.textSpan!.children!).cast<TextSpan>();
    expect(spans.where((s) => s.style?.backgroundColor == markColors['green']).map((s) => s.text), ['田宅宮代表家運變動']);

    // 改附註與顏色（劃線文字不能改）
    await tester.tap(find.byKey(const ValueKey('lecture-mark-edit-1')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('lecture-hl-quote'))).enabled, isFalse);
    await tester.tap(find.byKey(const ValueKey('lecture-hl-color-pink')));
    await tester.enterText(find.byKey(const ValueKey('lecture-hl-note')), '家運變動要看田宅');
    await tester.tap(find.byKey(const ValueKey('lecture-hl-save')));
    await tester.pumpAndSettle();
    expect(learning[k], containsPair('color', 'pink'));
    expect(learning[k], containsPair('note', '家運變動要看田宅'));

    // 書籤附註
    await tester.tap(find.byKey(const ValueKey('lecture-mark-edit-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('lecture-bm-note')), '第二次再看');
    await tester.tap(find.byKey(const ValueKey('lecture-bm-save')));
    await tester.pumpAndSettle();
    expect(learning['lecture-mark:ch9-10:104:bm'], containsPair('note', '第二次再看'));

    await tester.tap(find.byKey(const ValueKey('lecture-mark-del-1')));
    await tester.pumpAndSettle();
    expect(learning[k], containsPair('deleted', true));
    expect(find.textContaining('「田宅宮代表家運變動」'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('lecture-bookmark')));
    await tester.pumpAndSettle();
    expect(learning['lecture-mark:ch9-10:104:bm'], containsPair('deleted', true));
    expect(find.text('本頁書籤與劃線'), findsNothing);
    expect(saves, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('沒有學習資料可寫時不顯示書籤與劃線鈕', (tester) async {
    LectureMarkHost.current = null;
    await openPage(tester);
    expect(find.text('簡少年講義 ch9-10　第 104 頁'), findsOneWidget);
    expect(find.byKey(const ValueKey('lecture-bookmark')), findsNothing);
    expect(find.byKey(const ValueKey('lecture-highlight')), findsNothing);
  });

  testWidgets('影片筆記：預設帶本節起點、±10 秒、時間打錯擋下', (tester) async {
    ({int seconds, String note})? got;
    await tester.pumpWidget(host(Builder(
        builder: (context) => TextButton(
            onPressed: () async => got = await showVideoNoteDialog(context, 19, 610), child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('第 19 集　記一筆'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('video-note-time'))).controller!.text, '10:10');
    await tester.tap(find.byKey(const ValueKey('video-note-shift10')));
    await tester.tap(find.byKey(const ValueKey('video-note-shift-60')));
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('video-note-time'))).controller!.text, '09:20');
    await tester.enterText(find.byKey(const ValueKey('video-note-text')), '化忌重點');
    await tester.enterText(find.byKey(const ValueKey('video-note-time')), 'abc');
    await tester.tap(find.byKey(const ValueKey('video-note-save')));
    await tester.pump();
    expect(find.textContaining('時間格式不正確'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('video-note-time')), '1:02:03');
    await tester.tap(find.byKey(const ValueKey('video-note-save')));
    await tester.pumpAndSettle();
    expect(got, (seconds: 3723, note: '化忌重點'));
  });

  testWidgets('我的書籤與筆記：篩選、點影片從該秒播放、點講義開頁、刪除', (tester) async {
    final now = DateTime.utc(2026, 11, 26);
    for (final e in [
      StudyMarks.bookmark('ch9-10', 104, '家運', now: now),
      StudyMarks.videoNote(19, 610, '化忌在命', now: now, id: 'v1'),
    ]) {
      learning[e.key] = e.value;
    }
    (int, String)? played;
    await tester.pumpWidget(MaterialApp(
        home: StudyMarksPage(learning: () => learning, save: () async => saves++, playVideo: (e, t) => played = (e, t))));
    expect(find.textContaining('講義書籤 1、劃線 0、影片筆記 1'), findsOneWidget);
    expect(find.text('講義 ch9-10 p104　書籤'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('study-marks-filter-影片')));
    await tester.pumpAndSettle();
    expect(find.text('講義 ch9-10 p104　書籤'), findsNothing);
    await tester.tap(find.text('影片 第 19 集 10:10'));
    expect(played, (19, '10:10'));
    await tester.tap(find.byKey(const ValueKey('study-marks-filter-全部')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('講義 ch9-10 p104　書籤'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.text('簡少年講義 ch9-10　第 104 頁'), findsOneWidget);
    await tester.tap(find.text('關閉'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('study-mark-del-video-note:19:v1')));
    await tester.pumpAndSettle();
    expect(learning['video-note:19:v1'], containsPair('deleted', true));
    expect(find.textContaining('影片筆記 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
