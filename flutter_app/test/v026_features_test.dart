// 0.26.0 新功能：每日流日提醒、命盤連結／QR code、宮位筆記、盤面精簡度與縮放、
// 離線城市表、問題導向首頁、AI 助教引用教材、擇日黃曆宜忌、命盤庫閏月規則
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/ai_assistant.dart';
import 'package:ziwei/ai_context.dart';
import 'package:ziwei/almanac.dart';
import 'package:ziwei/board_style.dart';
import 'package:ziwei/career_fit.dart';
import 'package:ziwei/chart_link.dart';
import 'package:ziwei/cities.dart';
import 'package:ziwei/daily_brief.dart';
import 'package:ziwei/daily_reminder_ui.dart';
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/leap_rule.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/report_export.dart';
import 'package:ziwei/share_templates.dart';
import 'package:ziwei/zeri.dart' as zr;
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
const dailyChannel = MethodChannel('tw.dageng.ziwei/daily');
const deviceChannel = MethodChannel('tw.dageng.ziwei/device');
final deviceCalls = <MethodCall>[];
LibraryData memoryData = LibraryData();
final dailyCalls = <MethodCall>[];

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

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('../app/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    dailyCalls.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProvider, (call) async => '.');
    deviceCalls.clear();
    messenger.setMockMethodCallHandler(deviceChannel, (call) async {
      deviceCalls.add(call);
      if (call.method == 'timeZoneOffset') {
        final a = Map<String, dynamic>.from(call.arguments as Map);
        // 洛杉磯：夏令 UTC−7、冬令 UTC−8（測試只用到這個時區）
        return a['zone'] == 'America/Los_Angeles' ? ((a['month'] as int) >= 4 && (a['month'] as int) <= 10 ? -420 : -480) : 480;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(dailyChannel, (call) async {
      dailyCalls.add(call);
      switch (call.method) {
        case 'save':
          final args = Map<String, dynamic>.from(call.arguments as Map);
          final entries = args['entries'] as List;
          return {
            'notify': args['notify'],
            'hour': args['hour'],
            'minute': args['minute'],
            'days': entries.length,
            'lastDate': entries.isEmpty ? '' : (entries.last as Map)['date'],
            'permission': true,
          };
        case 'status':
          return {'notify': false, 'days': 0, 'permission': true};
        case 'requestPermission':
        case 'notifyNow':
          return true;
        case 'launchAction':
          return {'daily': false, 'link': null};
      }
      return null;
    });
  });
  tearDown(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProvider, null);
    messenger.setMockMethodCallHandler(dailyChannel, null);
    messenger.setMockMethodCallHandler(deviceChannel, null);
  });

  group('每日流日提醒', () {
    test('與 app/fixtures/daily.json 一致（PWA 對跑同一份）', () {
      for (final cs in (fixture('daily.json')['cases'] as List).cast<Map>()) {
        final b = cs['input'] as List;
        final school = zw.School.fromJson(
            {...const zw.School().toJson(), ...Map<String, dynamic>.from(cs['school'] as Map)});
        final c = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], b[5], school: school);
        final r = cs['range'] as List;
        final list = dailyBriefs(c, r[0], r[1], r[2], r[3]);
        for (var k = 0; k < list.length; k++) {
          final exp = (cs['days'] as List)[k] as List;
          expect([list[k].dateKey, list[k].title, list[k].body], exp.take(3).toList());
        }
      }
    });

    test('內容：宜忌來自擇日九項評分，.ics 折行與提醒時間正確', () {
      final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final b = dailyBrief(c, 2026, 11, 14);
      expect(b.title, startsWith('11/14（六）'));
      expect(b.body, contains('四化：'));
      expect(b.hua.map((h) => h.hua), ['祿', '權', '科', '忌']);
      final ics = dailyIcs(dailyBriefs(c, 2026, 11, 14, 2), hour: 8, minute: 0, uidPrefix: 'u');
      expect(ics, contains('TRIGGER;RELATED=START:PT8H0M'));
      expect(ics, contains('DTSTART;VALUE=DATE:20261114'));
      for (final line in ics.split('\r\n')) {
        expect(utf8.encode(line).length, lessThanOrEqualTo(75), reason: line);
      }
    });

    testWidgets('選命盤、開通知、送測試通知，會把 60 天推給原生', (tester) async {
      memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
        {'id': 'me', 'name': '本人', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'place': ''}
      ]);
      await start(tester);
      await openTool(tester, '每日運勢提醒');
      expect(find.text('每日運勢提醒'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('daily-profile')));
      await settle(tester);
      await tester.tap(find.textContaining('本人').last);
      await settle(tester);
      expect(find.textContaining('流日命宮疊'), findsWidgets);
      await tap(tester, find.byKey(const ValueKey('daily-notify')));
      final save = dailyCalls.lastWhere((c) => c.method == 'save');
      final args = Map<String, dynamic>.from(save.arguments as Map);
      expect(args['notify'], true);
      expect((args['entries'] as List).length, 60);
      expect(args['name'], '本人');
      expect(dailyCalls.any((c) => c.method == 'requestPermission'), true);
      final stored = memoryData.settings['dailyReminder'] as Map;
      expect(stored['notify'], true);
      expect((stored['input'] as Map)['id'], 'me');
      await tap(tester, find.text('送一則測試通知'));
      expect(dailyCalls.any((c) => c.method == 'notifyNow'), true);
      expect(find.textContaining('桌面小工具：'), findsOneWidget);
    });

    testWidgets('Windows：每日提醒頁改說明系統匣（N9，原生端 daily_tray_channel.cpp）', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await tester.pumpWidget(MaterialApp(
          home: DailyReminderPage(
            settings: const {'notify': true, 'hour': 7, 'minute': 30},
            records: const [
              {'id': 'me', 'name': '本人', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'place': ''}
            ],
            currentInput: null,
            chartOf: (i) => zw.chartFromSolar(1990, 7, 12, 4, 56, '男'),
            onSave: (s) async => null,
            onShareIcs: (name, ics) async {},
            onOpenDay: (input, day) {},
          ),
        ));
        await tester.pump();
        expect(find.textContaining('系統匣：工作列右下角'), findsOneWidget);
        expect(find.textContaining('（App 開著或留在系統匣時）'), findsOneWidget);
        expect(find.textContaining('桌面小工具：'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('命盤連結', () {
    test('與 app/fixtures/link.json 一致，壞連結會報錯', () {
      final data = fixture('link.json');
      for (final cs in (data['cases'] as List).cast<Map>()) {
        final l = parseChartLink(cs['url'] as String);
        expect(l.code, cs['code']);
        expect(jsonEncode(l.toJson()), jsonEncode(cs['link']));
        expect(parseChartLink('請看 ${cs['url']} 謝謝').date, (cs['link'] as Map)['d']);
      }
      for (final bad in (data['bad'] as List).cast<String>()) {
        expect(() => parseChartLink(bad), throwsFormatException, reason: bad);
      }
    });

    testWidgets('分享面板有 QR code；貼上別人的連結會確認後排盤並套用門派', (tester) async {
      await start(tester);
      await openTool(tester, '命盤連結／QR code');
      expect(find.byKey(const ValueKey('chart-qr')), findsOneWidget);
      expect(find.textContaining('ziwei://chart#chart='), findsOneWidget);
      final other = ChartLink(
          date: '1985-02-20',
          time: '23:30',
          gender: '女',
          place: '台北',
          school: ChartLink.schoolDiff({'lateZi': '當日'}),
          name: '測試者',
          year: 2026);
      await tester.enterText(find.byKey(const ValueKey('paste-link')), other.link('https://x/index.html'));
      await tap(tester, find.text('開啟'));
      expect(find.text('收到命盤連結'), findsOneWidget);
      expect(find.text('姓名：測試者'), findsOneWidget);
      await tap(tester, find.text('排盤'));
      expect(find.textContaining('1985-02-20'), findsWidgets);
      expect(find.textContaining('出生地 台北'), findsOneWidget);
    });
  });

  group('宮位筆記', () {
    testWidgets('已存命盤的宮位可寫筆記，存進紀錄、宮格標 ✎', (tester) async {
      memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
        {'id': 'me', 'name': '筆記測試', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'place': ''}
      ]);
      await start(tester);
      await openTool(tester, '命盤庫（');
      await tap(tester, find.text('筆記測試').last);
      await tester.longPress(find.text('命宮').first);
      await settle(tester);
      expect(find.text('我的筆記（點右邊新增）'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('edit-note-命宮')));
      await tester.enterText(find.byKey(const ValueKey('palace-note-field')), '個性急，做事快');
      await tap(tester, find.text('儲存').last);
      expect(find.text('個性急，做事快'), findsOneWidget);
      final rec = memoryData.records.single;
      expect((rec['palaceNotes'] as Map)['命宮'], '個性急，做事快');
      Navigator.of(tester.element(find.text('個性急，做事快'))).pop();
      await settle(tester);
      expect(find.byKey(const ValueKey('note-mark-命宮')), findsOneWidget);
      // 重新載入資料後仍在（備份格式驗證通過）
      final again = LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map);
      expect((again.records.single['palaceNotes'] as Map)['命宮'], '個性急，做事快');
    });

    test('報告段落依十二宮順序，格式錯誤會擋下', () {
      final notes = palaceNotesOf({
        'palaceNotes': {'官祿': ' 換工作應驗 ', '命宮': '急', '夫妻': '  '}
      });
      expect(notes, {'官祿': '換工作應驗', '命宮': '急'});
      expect(palaceNotesLines(notes), ['【我的宮位筆記】', '命宮：急', '官祿：換工作應驗', '']);
      expect(
          () => LibraryData.record({
                'date': '1990-07-12', 'time': '04:56', 'gender': '男',
                'palaceNotes': {'命宮': 123}
              }),
          throwsFormatException);
    });

    testWidgets('分享圖：四宮長圖逐宮附筆記、現代卡片附命宮筆記', (tester) async {
      final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      const notes = {'命宮': '命宮的筆記', '官祿': '官祿的筆記'};
      await tester.pumpWidget(MaterialApp(
          home: SingleChildScrollView(
              child: ShareCardTemplate(chart: c, templateType: 'four_palaces', palaceNotes: notes))));
      expect(find.textContaining('命宮的筆記'), findsOneWidget);
      await tester.pumpWidget(MaterialApp(
          home: SingleChildScrollView(
              child: ShareCardTemplate(chart: c, templateType: 'modern_card', palaceNotes: notes))));
      expect(find.textContaining('我的命宮筆記：命宮的筆記'), findsOneWidget);
    });
  });

  group('盤面精簡度、配色與縮放', () {
    test('精簡度預設組與輔星過濾', () {
      expect(densityPreset('full'), {
        'boardDensity': 'full', 'showShensha': true, 'showTwelveGods': true, 'palaceLabelLayers': 2,
        'showPalaceAges': true, 'showDirections': true,
      });
      expect(visibleAux(['擎羊', '紅鸞', '文昌', '天姚'], 'compact'), ['擎羊', '文昌']);
      expect(visibleAux(['擎羊', '紅鸞'], 'standard'), ['擎羊', '紅鸞']);
      expect(densityOf({'boardDensity': 'x'}), 'standard');
      expect(boardPalette('paper', false).board, const Color(0xFFF3EAD7));
      // 0.50.0 起每個主題都有自己的深色版，深色不再一律同一套
      expect(boardPalette('paper', true).board, const Color(0xFF1A1510));
    });

    testWidgets('設定精簡盤後紅鸞不顯示；紙色換盤面底色；放大鈕可縮放與還原', (tester) async {
      await start(tester);
      expect(find.text('紅鸞'), findsWidgets);
      await tap(tester, find.byTooltip('門派設定'));
      await tap(tester, find.descendant(of: find.byKey(const ValueKey('board-density')), matching: find.text('精簡')));
      await tap(tester, find.byKey(const ValueKey('board-theme-paper')));
      expect(memoryData.settings['boardDensity'], 'compact');
      expect(memoryData.settings['showShensha'], false);
      expect(memoryData.settings['boardTheme'], 'paper');
      Navigator.of(tester.element(find.byKey(const ValueKey('board-density')))).pop();
      await settle(tester);
      expect(find.text('紅鸞'), findsNothing);
      expect(find.text('擎羊'), findsWidgets);
      final board = tester.widgetList<Container>(find.byType(Container)).where((c) => c.color == const Color(0xFFF3EAD7));
      expect(board, isNotEmpty);
      final viewer = find.byKey(const ValueKey('board-zoom'));
      double scale() => tester.widget<InteractiveViewer>(viewer).transformationController!.value.getMaxScaleOnAxis();
      await tap(tester, find.byKey(const ValueKey('zoom-in')));
      expect(scale(), closeTo(1.25, 0.001));
      await tap(tester, find.byKey(const ValueKey('zoom-reset')));
      expect(scale(), closeTo(1, 0.001));
    });
  });

  group('離線城市表', () {
    test('約 2,000 個城市，搜尋與 app/fixtures/cities.json 一致', () {
      final t = CityTable.parse(File('assets/cities.json').readAsStringSync());
      final data = fixture('cities.json');
      expect(t.cities.length, data['count']);
      expect(t.cities.length, greaterThanOrEqualTo(1900));
      for (final s in (data['search'] as List).cast<Map>()) {
        final got = [for (final c in t.search(s['q'] as String, exclude: ex.places.keys.toSet())) c.key];
        expect(got, s['keys'], reason: s['q'] as String);
      }
      final la = t.search('Los Angeles, US').first;
      expect(la.zone, 'America/Los_Angeles');
      expect(la.key, startsWith('city:Los Angeles,US,'));
      expect(t.match(la.label, la.longitude)?.key, la.key);
    });

    testWidgets('出生地搜尋列出全球城市；選洛杉磯後依出生當日時區校正並存成 city: 鍵', (tester) async {
      await start(tester);
      await openBirthForm(tester);
      await tap(tester, find.text('搜尋／自訂出生地'));
      await tester.enterText(
          find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == '城市名稱（中文或英文，可加國家）'),
          'los angeles');
      await settle(tester);
      expect(find.text('全球城市（離線）'), findsOneWidget);
      await tap(tester, find.text('洛杉磯（美國）').first);
      await settle(tester);
      expect(deviceCalls.any((c) => c.method == 'timeZoneOffset' && (c.arguments as Map)['zone'] == 'America/Los_Angeles'), true);
      expect(find.textContaining('時區校正'), findsWidgets);
      await openTool(tester, '儲存命盤');
      Finder f(String label) => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);
      await tester.enterText(f('姓名／稱呼 *'), '洛杉磯出生');
      await tester.enterText(f('分類名稱 *'), '測試');
      await tap(tester, find.text('確定儲存'));
      final rec = memoryData.records.single;
      expect(rec['place'], startsWith('city:Los Angeles,US,'));
      expect(rec['placeName'], '洛杉磯（美國）');
    });
  });

  group('問題導向首頁', () {
    test('適合什麼工作與 app/fixtures/career.json 一致', () {
      final kb = {
        for (final e in ((jsonDecode(File('assets/kb.json').readAsStringSync()) as Map)['entries'] as List)
            .cast<Map<String, dynamic>>())
          e['id'] as String: e
      };
      final teachers = ((jsonDecode(File('assets/teachers.json').readAsStringSync()) as Map)['entries'] as List)
          .cast<Map<String, dynamic>>();
      for (final cs in (fixture('career.json')['cases'] as List).cast<Map>()) {
        final b = cs['input'] as List;
        final c = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], b[5]);
        expect(jsonEncode(careerFit(c, kb, teachers).toJson()), jsonEncode(cs['fit']), reason: '$b');
      }
    });

    testWidgets('四個按鈕：今年感情、適合什麼工作、今天宜忌；可收起再從設定打開', (tester) async {
      await start(tester);
      expect(find.byKey(const ValueKey('quick-love')), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('quick-career')));
      expect(find.text('工作舞台'), findsOneWidget);
      expect(find.text('做事風格'), findsOneWidget);
      expect(find.textContaining('大耕・'), findsWidgets);
      Navigator.of(tester.element(find.text('工作舞台'))).pop();
      await settle(tester);
      await tap(tester, find.byKey(const ValueKey('quick-today')));
      expect(find.textContaining('今天宜忌　'), findsOneWidget);
      expect(find.textContaining('四化：'), findsWidgets);
      await tap(tester, find.text('看今天的流日盤'));
      final lunar = zw.toLunar(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      expect(find.textContaining('流日'), findsWidgets);
      expect(lunar.day, greaterThan(0));
      await tap(tester, find.byKey(const ValueKey('quick-love')));
      expect(find.textContaining('感情'), findsWidgets);
      Navigator.of(tester.element(find.textContaining('感情').last)).pop();
      await settle(tester);
      await tap(tester, find.byKey(const ValueKey('quick-hide')));
      expect(find.byKey(const ValueKey('quick-love')), findsNothing);
      expect(memoryData.settings['quickBar'], false);
      await tap(tester, find.byTooltip('門派設定'));
      await tap(tester, find.byKey(const ValueKey('quick-bar-switch')));
      expect(memoryData.settings['quickBar'], true);
    });
  });

  group('AI 助教引用教材', () {
    test('與 app/fixtures/ai_context.json 一致（宮位、條目、格局、完整提問、引用解析）', () {
      final kb = {
        for (final e in ((jsonDecode(File('assets/kb.json').readAsStringSync()) as Map)['entries'] as List)
            .cast<Map<String, dynamic>>())
          e['id'] as String: e
      };
      final teachers = ((jsonDecode(File('assets/teachers.json').readAsStringSync()) as Map)['entries'] as List)
          .cast<Map<String, dynamic>>();
      final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
      final data = fixture('ai_context.json');
      final answers = (data['answers'] as List).cast<String>();
      for (final cs in (data['cases'] as List).cast<Map>()) {
        final b = cs['input'] as List;
        final c = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], b[5]);
        final ctx = buildAiContext(c, cs['q'] as String, kb: kb, teachers: teachers, patterns: patterns);
        expect(jsonEncode(ctx.toJson()), jsonEncode(cs['ctx']), reason: '${cs['q']}');
        expect(AiAssistantEngine.buildPrompt(c, cs['q'] as String, ctx), cs['prompt']);
        for (var k = 0; k < answers.length; k++) {
          expect([for (final r in ctx.cited(answers[k])) r.id], (cs['cited'] as List)[k]);
        }
      }
      expect(focusPalaces('今年感情與工作'), ['命宮', '夫妻', '官祿']);
    });

    testWidgets('提問附上教材，回答下方列出引用的條目；關掉就不附', (tester) async {
      String? sent;
      AiAssistantEngine.debugTransport = (url, key, body) async {
        sent = ((jsonDecode(body) as Map)['contents'] as List).first['parts'].first['text'] as String;
        return (200, jsonEncode({
          'candidates': [
            {'content': {'parts': [{'text': '你適合專業技術 [T1]，也可考慮 [T2]。\n引用：T1、T2'}]}}
          ]
        }));
      };
      addTearDown(() => AiAssistantEngine.debugTransport = null);
      memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2, 'gemini_api_key': 'KEY'});
      await start(tester);
      await openTool(tester, 'AI 助教');
      await tap(tester, find.text('AI 智能問答').last);
      await tester.enterText(find.byType(TextField).last, '我適合創業嗎？');
      await tap(tester, find.byIcon(Icons.send));
      await settle(tester);
      expect(sent, contains('【相關教材條目】'));
      expect(sent, contains('[T1] '));
      expect(sent, contains('【來因宮與飛星結構】'));
      // 附整張命盤（十二宮、亮度、四化），不含給外部 AI 的提示行
      expect(sent, contains('【紫微斗數命盤】'));
      expect(sent, contains('【十二宮】'));
      expect(sent, isNot(contains('（以上由紫微斗數排盤 App 產生')));
      expect(find.byKey(const ValueKey('ai-chart-doc-note')), findsOneWidget);
      expect(find.text('引用的教材（2 條）'), findsOneWidget);
      expect(find.textContaining('[T2] '), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('ai-new-chat')));
      await tester.enterText(find.byType(TextField).last, '我適合創業嗎？');
      await tap(tester, find.byKey(const ValueKey('ai-with-refs')));
      await tap(tester, find.byIcon(Icons.send));
      await settle(tester);
      expect(sent, isNot(contains('【相關教材條目】')));
      expect(find.byKey(const ValueKey('ai-cited-title')), findsNothing);
    });
  });

  group('擇日黃曆宜忌', () {
    test('與 app/fixtures/almanac_days.json 一致（1096 天）並處理諸事不宜與宜忌衝突', () {
      final t = AlmanacTable.parse(File('assets/almanac.json').readAsStringSync());
      final days = (fixture('almanac_days.json')['days'] as List).cast<List>();
      expect(days.length, 1096);
      for (final row in days) {
        final parts = (row[0] as String).split('-').map(int.parse).toList();
        final got = almanacDay(t, parts[0], parts[1], parts[2]).toJson();
        expect(jsonEncode(got), jsonEncode(row[1]), reason: row[0] as String);
      }
      final conflict = AlmanacDay(
          monthGan: 0, monthZhi: 2, dayGan: 0, dayZhi: 0, yi: const ['納財'], ji: const ['立券']);
      expect(almanacFit(conflict, 'contract'), '忌');
      final allBad = AlmanacDay(
          monthGan: 0, monthZhi: 2, dayGan: 0, dayZhi: 0, yi: const ['諸事不宜'], ji: const ['無']);
      expect(almanacFit(allBad, 'move'), '忌');
    });

    testWidgets('今天宜忌顯示農民曆；擇日列出黃曆宜忌並可避開忌日', (tester) async {
      await start(tester);
      await tap(tester, find.byKey(const ValueKey('quick-today')));
      expect(find.byKey(const ValueKey('today-almanac')), findsOneWidget);
      expect(find.textContaining('農民曆：'), findsWidgets);
      await tap(tester, find.text('擇日').last);
      expect(find.byKey(const ValueKey('zeri-skip-ji')), findsOneWidget);
      final alm = AlmanacTable.instance!;
      final now = DateTime.now();
      final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男',
          school: zw.School.fromJson(memoryData.settings));
      expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('zeri-advanced'))).value, isTrue);
      final allDays = zr.zeriRange(chart, 'contract', now.year, now.month, now.day, 30,
          advanced: true);
      final bestAll = zr.zeriBest(allDays, 10);
      final firstTile = find.byKey(ValueKey('zeri-${bestAll.first.dateText}'));
      expect(firstTile, findsOneWidget);
      await tap(tester, firstTile);
      expect(find.textContaining('農民曆宜：'), findsWidgets);
      final filtered = allDays
          .where((d) => almanacFit(almanacDay(alm, d.y, d.m, d.d), 'contract') != '忌')
          .toList();
      final bestFiltered = zr.zeriBest(filtered, 10);
      await tap(tester, find.byKey(const ValueKey('zeri-skip-ji')));
      expect(find.byKey(ValueKey('zeri-${bestFiltered.first.dateText}')), findsOneWidget);
      for (final d in bestAll) {
        if (almanacFit(almanacDay(alm, d.y, d.m, d.d), 'contract') == '忌') {
          expect(find.byKey(ValueKey('zeri-${d.dateText}')), findsNothing);
        }
      }
    });
  });

  group('命盤庫閏月規則', () {
    final records = [
      {'id': 'a', 'name': '閏月生', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'place': '',
        'school': {'leap': '本月'}},
      {'id': 'b', 'name': '一般盤', 'date': '1985-02-20', 'time': '23:30', 'gender': '女', 'place': '',
        'school': {'leap': '本月'}},
      {'id': 'c', 'name': '已是月中', 'date': '1990-07-12', 'time': '04:56', 'gender': '女', 'place': '',
        'school': {'leap': '月中'}},
    ];

    test('標出規則、是否閏月生、改用目前設定會不會變', () {
      zw.Chart? chartOf(Map<String, dynamic> r) {
        final d = DateTime.parse(r['date'] as String);
        final t = (r['time'] as String).split(':').map(int.parse).toList();
        return zw.chartFromSolar(d.year, d.month, d.day, t[0], t[1], r['gender'] as String,
            school: zw.School.fromJson({...const zw.School().toJson(), ...(r['school'] as Map).cast<String, dynamic>()}));
      }
      final a = leapStatus(records[0], '月中', chartOf);
      expect([a.rule, a.leapBorn, a.differs, a.changes], ['本月', true, true, true]);
      expect(a.label, contains('改用目前設定命盤會不同'));
      final b = leapStatus(records[1], '月中', chartOf);
      expect([b.leapBorn, b.differs, b.changes], [false, true, false]);
      final c = leapStatus(records[2], '月中', chartOf);
      expect([c.differs, c.changes], [false, false]);
      expect((withLeapRule(records[0], '月中')['school'] as Map)['leap'], '月中');
    });

    testWidgets('命盤庫列出每筆的閏月規則，一鍵統一為目前設定', (tester) async {
      memoryData = LibraryData(settings: {'leap': '月中', 'leapRuleVersion': 2}, records: records);
      await start(tester);
      await openTool(tester, '命盤庫（');
      expect(find.textContaining('閏月生・閏月規則 本月（改用目前設定命盤會不同）'), findsOneWidget);
      expect(find.textContaining('2 筆不同，1 筆閏月生命盤會變'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('unify-leap')));
      expect(find.textContaining('閏月生'), findsWidgets);
      await tap(tester, find.text('全部改'));
      for (final r in memoryData.records) {
        expect((r['school'] as Map)['leap'], '月中', reason: '${r['name']}');
      }
      expect(find.byKey(const ValueKey('unify-leap')), findsNothing);
    });
  });
}
