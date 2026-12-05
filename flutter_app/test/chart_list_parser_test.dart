// 命例清單整批辨識（與 mobile/chart_list_test.mjs 對應）；資料全為虛構
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/ai_providers.dart';
import 'package:ziwei/chart_import.dart';
import 'package:ziwei/chart_list_parser.dart';
import 'package:ziwei/chart_list_ui.dart';

String _ymd(ChartListRow r) => r.date == null ? '' : ChartListParser.ymd(r.date!);

void main() {
  test('截圖抄寫的各種變形（與 PWA 共用 app/fixtures/chart_list_cases.json）', () {
    final cases = (jsonDecode(File('../app/fixtures/chart_list_cases.json').readAsStringSync())['cases'] as List)
        .cast<Map<String, dynamic>>();
    for (final c in cases) {
      final line = c['line'] as String;
      final r = ChartListParser.parseLine(line);
      final got = <String, Object?>{
        'name': r.name,
        'gender': r.gender,
        'date': r.date == null ? null : _ymd(r),
        'time': r.timeText,
        'note': r.note,
      };
      (c['expect'] as Map<String, dynamic>).forEach((k, v) {
        if (k == 'notesHas') {
          for (final w in (v as List).cast<String>()) {
            expect(r.notes.join('；'), contains(w), reason: '$line 的說明');
          }
        } else {
          expect(got[k], v, reason: '$line 的 $k');
        }
      });
    }
    expect(cases.length, greaterThanOrEqualTo(25));
  });

  group('貼上文字逐列解析', () {
    test('文墨天機清單的寫法：分鐘不補零、備註「無」', () {
      final r = ChartListParser.parseLine('範例甲 男 1933年7月10日 6:0 無');
      expect((r.name, r.gender, _ymd(r), r.timeText, r.note), ('範例甲', '男', '1933-07-10', '06:00', ''));
      expect(r.ok, isTrue);
    });

    test('姓名含數字與「年」不會被當成日期', () {
      final r = ChartListParser.parseLine('2030年運 女 2025年1月29日 0:12 無');
      expect((r.name, r.gender, _ymd(r), r.timeText), ('2030年運', '女', '2025-01-29', '00:12'));
    });

    test('Tab、逗號分隔，斜線日期，其餘當備註', () {
      final r = ChartListParser.parseLine('測試乙\t女\t1980/8/24\t16:30\t好友');
      expect((r.name, _ymd(r), r.timeText, r.note), ('測試乙', '1980-08-24', '16:30', '好友'));
      final c = ChartListParser.parseLine('丙,男,民國79年7月12日,下午4:56,');
      expect((c.name, _ymd(c), c.timeText), ('丙', '1990-07-12', '16:56'));
    });

    test('全形字與簡體', () {
      final r = ChartListParser.parseLine('戊己　女　１９９２年４月２日　１６：００');
      expect((r.name, _ymd(r), r.timeText), ('戊己', '1992-04-02', '16:00'));
    });

    test('明寫農曆才換算，只有時辰填代表時間並提醒', () {
      final r = ChartListParser.parseLine('丁 坤造 農曆 1990年閏五月二十日 寅時');
      expect((r.gender, _ymd(r), r.timeText), ('女', '1990-07-12', '04:00'));
      expect(r.notes.join(), allOf(contains('已換算'), contains('代表時間')));
    });

    test('有問題的列標出來，不會帶入 CSV', () {
      final bad = ChartListParser.parseLine('庚 男 2001年2月30日 1:30');
      expect(bad.problems, contains('缺國曆日期'));
      final noDate = ChartListParser.parseLine('辛 男');
      expect(noDate.problems, ['缺國曆日期']);
      final noGender = ChartListParser.parseLine('壬 1990年1月1日 8:00');
      expect(noGender.problems, ['缺性別']);
      expect(ChartListParser.toCsv([bad, noDate, noGender]).trim().split('\r\n'), hasLength(1));
    });

    test('沒有時間時匯入為時辰不詳', () {
      final r = ChartListParser.parseLine('癸 女 1975年3月3日');
      expect((r.ok, r.timeText), (true, ''));
    });

    test('整段文字跳過表頭與空行', () {
      final rows = ChartListParser.parseText('姓名 性別 生辰 備註\n\n甲 男 1990年1月1日 8:00 無\n乙 女 1991年2月2日 9:00 無\n');
      expect(rows.map((r) => r.name), ['甲', '乙']);
    });
  });

  group('AI 照抄結果', () {
    test('解析 rows、性別、不確定欄位與 unreadable', () {
      final a = ChartListParser.parseAiJson('```json\n{"rows": ['
          '{"name": "甲乙", "gender": "男", "birth": "1987年6月15日 12:37", "note": "無", "unsure": []},'
          '{"name": "丙丁", "gender": "女", "birth": "1970年9月23日 2:30", "note": "", "unsure": ["name", "其他"]},'
          '{"name": "", "gender": "", "birth": "", "note": ""}'
          '], "unreadable": "最後一列被裁到"}\n```');
      expect(a.rows, hasLength(2));
      expect((a.rows[0].name, a.rows[0].gender, _ymd(a.rows[0]), a.rows[0].timeText, a.rows[0].note),
          ('甲乙', '男', '1987-06-15', '12:37', ''));
      expect(a.rows[1].unsure, {'name'});
      expect(a.unreadable, '最後一列被裁到');
    });

    test('不是 JSON 時丟出 FormatException', () {
      expect(() => ChartListParser.parseAiJson('看不懂'), throwsFormatException);
    });
  });

  group('合併與 CSV', () {
    test('多張截圖重疊的列只留一筆', () {
      final a = ChartListParser.parseText('甲 男 1990年1月1日 8:00\n乙 女 1991年2月2日 9:00');
      final b = ChartListParser.parseText('乙 女 1991年2月2日 9:00\n丙 男 1992年3月3日 10:00');
      final (rows, dropped) = ChartListParser.merge(a, b);
      expect(rows.map((r) => r.name), ['甲', '乙', '丙']);
      expect(dropped, 1);
    });

    test('CSV 欄位與匯入範本一致、逐筆分類、未勾選的不帶入、跳脫逗號', () {
      final rows = ChartListParser.parseText('甲 男 1990年1月1日 8:00 同事, 舊識\n乙 女 1991年2月2日\n丙 男 1992年3月3日 10:00');
      rows[0].category = '朋友';
      rows[0].note = '同事, "老"朋友';
      rows[2].selected = false;
      final csv = ChartListParser.toCsv(rows);
      final lines = csv.trim().split('\r\n');
      expect(lines.first, ChartImport.template.split('\r\n').first);
      expect(lines.sublist(1), [
        '甲,1990-01-01,08:00,男,,,,,朋友,截圖匯入,"同事, ""老""朋友"',
        '乙,1991-02-02,,女,,,,,其他,截圖匯入,',
      ]);
      final plan = ChartImport.preview(csv, const [], (_) => null);
      expect(plan.map((e) => e.error), [null, null]);
      expect(plan[1].record!['hourUnknown'], isTrue);
      expect(plan[0].record!['category'], '朋友');
      expect(plan[0].record!['notes'], '同事, "老"朋友');
    });
  });

  group('確認頁', () {
    Future<Uint8List> pngOf(int w, int h) async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFF336699));
      final im = await rec.endRecording().toImage(w, h);
      final bytes = (await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      im.dispose();
      return bytes;
    }

    Future<String? Function()> open(WidgetTester tester, {AiSettings? ai, Future<Uint8List?> Function()? pick}) async {
      String? out;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => out = await Navigator.of(context).push<String>(MaterialPageRoute(
                  builder: (_) => ChartListImportPage(ai: ai, categories: const ['家人', '朋友', '其他'], pickImage: pick))),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return () => out;
    }

    testWidgets('兩張截圖交給 AI、重疊列略過、整批設分類後帶出 CSV', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final png = (await tester.runAsync(() => pngOf(300, 500)))!;
      final replies = [
        {'rows': [
          {'name': '甲乙', 'gender': '男', 'birth': '1987年6月15日 12:37', 'note': '無', 'unsure': []},
          {'name': '丙丁', 'gender': '女', 'birth': '1970年9月23日 2:30', 'note': '無', 'unsure': ['name']},
        ], 'unreadable': ''},
        {'rows': [
          {'name': '丙丁', 'gender': '女', 'birth': '1970年9月23日 2:30', 'note': '無', 'unsure': []},
          {'name': '戊己', 'gender': '男', 'birth': '2001年7月14日 15:55', 'note': '無', 'unsure': []},
        ], 'unreadable': ''},
      ];
      final sent = <AiRequest>[];
      AiProviders.debugTransport = (r) async {
        sent.add(r);
        return (200, jsonEncode({
          'content': [{'type': 'text', 'text': jsonEncode(replies[sent.length - 1])}],
          'stop_reason': 'end_turn',
        }));
      };
      addTearDown(() => AiProviders.debugTransport = null);
      final out = await open(tester,
          ai: AiSettings(provider: aiProviderById('anthropic'), apiKey: 'sk-ant-test'), pick: () async => png);
      for (var i = 0; i < 2; i++) {
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('list-pick-image')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }
      expect(find.text('用 AI 辨識 2 張'), findsOneWidget);
      expect(find.textContaining('所有人的姓名與生辰都會送出'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('list-ai')));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pumpAndSettle();
      expect(sent, hasLength(2));
      final content = ((jsonDecode(sent.first.body!) as Map)['messages'] as List).single['content'] as List;
      expect(content.last['text'], chartListAiPrompt);
      expect(find.textContaining('新增 3 筆（1 筆與前面重複'), findsOneWidget);
      expect(find.textContaining('AI 看不清楚：姓名'), findsOneWidget);
      // 取消第二筆、其餘設為「朋友」，再把第二筆勾回來（保持「其他」）
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('list-bulk-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('朋友').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('list-bulk-apply')));
      await tester.pump();
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('list-submit')));
      await tester.pumpAndSettle();
      expect(out()!.trim().split('\r\n').sublist(1), [
        '甲乙,1987-06-15,12:37,男,,,,,朋友,截圖匯入,',
        '丙丁,1970-09-23,02:30,女,,,,,其他,截圖匯入,',
        '戊己,2001-07-14,15:55,男,,,,,朋友,截圖匯入,',
      ]);
    });

    testWidgets('貼上文字、有問題的列擋住帶入，修正後才可帶入', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final out = await open(tester);
      await tester.tap(find.byKey(const ValueKey('list-text-section')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('list-text')), '甲 男 1990年1月1日 8:00\n乙 女 2001年2月30日');
      await tester.tap(find.byKey(const ValueKey('list-parse-text')));
      await tester.pumpAndSettle();
      expect(find.text('缺國曆日期'), findsOneWidget);
      FilledButton submit() => tester.widget<FilledButton>(find.byKey(const ValueKey('list-submit')));
      expect(submit().onPressed, isNull);
      await tester.enterText(find.widgetWithText(TextField, '國曆日期').last, '2001-02-28');
      await tester.pump();
      expect(submit().onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('list-submit')));
      await tester.pumpAndSettle();
      expect(out()!.trim().split('\r\n'), hasLength(3));
      expect(out(), contains('乙,2001-02-28,,女,,,,,其他,截圖匯入,'));
    });
  });
}
