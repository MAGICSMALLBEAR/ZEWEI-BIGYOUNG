import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/lecture_pages.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(LecturePages.reset);

  test('教材條目、格局、大耕星曜說明引用的講義頁都找得到文字', () async {
    final lp = await LecturePages.load();
    Future<List> entries(String f, String key) async =>
        (jsonDecode(await rootBundle.loadString('assets/$f')) as Map)[key] as List;
    var n = 0;
    void check(Map s, String from) {
      if (s['book'] == null) return;
      for (final p in (s['pages'] as List?) ?? [s['page']]) {
        n++;
        expect(lp.text(s['book'] as String, p as int), isNotNull, reason: '$from ${s['book']} p$p');
      }
    }

    for (final e in await entries('teachers.json', 'entries')) {
      check(e['source'] as Map, 'teachers');
    }
    for (final e in await entries('kb.json', 'entries')) {
      check(e['source'] as Map, 'kb');
    }
    for (final e in await entries('patterns.json', 'patterns')) {
      check(e['source'] as Map, 'patterns');
    }
    expect(n, greaterThan(1000));
    // 大耕講義 OCR 的字間空格已清掉
    expect(lp.text('入門班', 79), contains('貪狼星'));
    expect(lp.teacher('ch9-10'), '簡少年');
    expect(lp.pagesOf('入門班'), orderedEquals([...lp.pagesOf('入門班')]..sort()));
  });

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

  testWidgets('點講義頁碼開該頁 OCR 原文，可翻下一頁', (tester) async {
    await tester.pumpWidget(host(const SourceLinks(
        source: {'teacher': '簡少年', 'book': 'ch9-10', 'pages': [104]})));
    expect(find.text('簡少年 ch9-10'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lecture-ch9-10-104')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.text('簡少年講義 ch9-10　第 104 頁'), findsOneWidget);
    expect(find.textContaining('田宅宮代表家運變動'), findsOneWidget);
    await tester.tap(find.text('下一頁'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第 105 頁'), findsOneWidget);
    await tester.tap(find.text('關閉'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第 105 頁'), findsNothing);
  });

  testWidgets('大耕條目沒寫老師時用預設；影片出處點了跳播', (tester) async {
    (int, String)? played;
    await tester.pumpWidget(host(Column(children: [
      const SourceLinks(source: {'book': '入門班', 'page': 79}, teacher: '大耕'),
      SourceLinks(
          source: const {'teacher': '吳明光', 'video': 3, 'time': '06:08'},
          onPlayVideo: (v, t) => played = (v, t)),
    ])));
    expect(find.text('大耕 入門班'), findsOneWidget);
    expect(find.text('講義 p79'), findsOneWidget);
    await tester.tap(find.text('▶ 吳明光 第 3 集 06:08'));
    expect(played, (3, '06:08'));
  });
}
