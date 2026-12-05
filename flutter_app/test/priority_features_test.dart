import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/ai_assistant.dart';
import 'package:ziwei/ai_context.dart';
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/rectification.dart' show rectificationRunner, rectifyFromInput, scheduleRectification;
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');
const _dailyChannel = MethodChannel('tw.dageng.ziwei/daily');
const _deviceChannel = MethodChannel('tw.dageng.ziwei/device');
LibraryData _mem = LibraryData();

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester) async {
  const size = Size(430, 1400);
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
  });
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(_mem.toJson())) as Map),
    saveLibrary: (data) async {
      _mem = LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
    },
  ));
  for (var i = 0; i < 15; i++) {
    await _settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    _mem = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2, 'gemini_api_key': 'KEY'});
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_pathProvider, (_) async => '.');
    messenger.setMockMethodCallHandler(_deviceChannel, (_) async => 480);
    messenger.setMockMethodCallHandler(_dailyChannel, (call) async {
      if (call.method == 'status') return {'notify': false, 'days': 0, 'permission': true};
      if (call.method == 'launchAction') return {'daily': false, 'link': null};
      return true;
    });
  });

  tearDown(() {
    AiAssistantEngine.debugTransport = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_pathProvider, null);
    messenger.setMockMethodCallHandler(_deviceChannel, null);
    messenger.setMockMethodCallHandler(_dailyChannel, null);
  });

  test('宮位四面與時間疊盤摘要與 PWA 逐字相同（app/fixtures/ai_relation_lines.json）', () {
    final cases = jsonDecode(File('../app/fixtures/ai_relation_lines.json').readAsStringSync()) as List;
    expect(cases, hasLength(4));
    for (final raw in cases) {
      final i = (raw as Map)['input'] as Map;
      final b = (i['birth'] as List).cast<int>();
      final c = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], i['gender'] as String);
      final y = i['year'] as int;
      expect(relationStackLines(c, zw.overlay(c, y), i['question'] as String), raw['lines'], reason: '$b $y');
    }
  });

  test('命宮星系原型與運限碰撞與 PWA 逐字相同（app/fixtures/ai_archetype_lines.json）', () {
    final cases = jsonDecode(File('../app/fixtures/ai_archetype_lines.json').readAsStringSync()) as List;
    expect(cases, hasLength(5));
    for (final raw in cases) {
      final i = (raw as Map)['input'] as Map;
      final b = (i['birth'] as List).cast<int>();
      final c = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], i['gender'] as String);
      final y = i['year'] as int?;
      expect(archetypeCollisionLines(c, y == null ? null : zw.overlay(c, y)), raw['lines'], reason: '$b $y');
    }
  });

  test('buildAiInsights 與 buildSynastryAiDoc 輸出完整結構', () {
    final me = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final other = zw.chartFromSolar(1992, 3, 18, 14, 20, '女');
    final ov = zw.overlay(me, 2026);
    final rules = jsonDecode(File('assets/overlay_rules.json').readAsStringSync()) as Map<String, dynamic>;
    final insights = buildAiInsights(
      me,
      overlay: ov,
      overlayRules: rules,
      palaceNotes: const {'官祿': '準備接任研發主管'},
      events: const [
        {'year': 2025, 'month': 6, 'palace': '官祿', 'direction': '吉', 'title': '晉升主管', 'outcome': '應驗', 'notes': '部門調動'},
      ],
      question: '今年工作發展如何？',
    );
    expect(insights, contains('【來因宮與飛星結構】'));
    expect(insights, contains('【2026年疊宮與引動重點】'));
    expect(insights, contains('三代引動計分：'));
    expect(insights, contains('準備接任研發主管'));
    expect(insights, contains('晉升主管'));
    expect(insights, contains('【2026年宮位四面與時間疊盤】'));
    expect(insights, contains('【命宮星系原型與2026年運限碰撞】'));
    expect(insights, contains('- 流年官祿（'));

    final syn = ex.synastry(me, other);
    final deep = ex.synastryDeep(me, other, targetYear: 2026);
    final doc = buildSynastryAiDoc(me: me, other: other, synastry: syn, deep: deep, meName: '甲方', otherName: '乙方');
    expect(doc, contains('【雙人合盤核心分析】'));
    expect(doc, contains('【甲方 命盤】'));
    expect(doc, contains('【乙方 命盤】'));
    expect(doc, contains('【紫微斗數命盤】'));
    expect(doc, contains('大限同步對照'));
    expect(doc, contains('宮干交叉飛星重點'));
  });

  testWidgets('AI 回答裡的宮名可點，點了回盤面標出那一宮', (tester) async {
    AiAssistantEngine.debugTransport = (url, key, body) async => (200, jsonEncode({
          'candidates': [
            {'content': {'parts': [{'text': '命宮見化祿，夫妻宮要留意溝通。'}]}}
          ]
        }));
    _mem = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2, 'gemini_api_key': 'KEY'});
    await _start(tester);
    await openTool(tester, 'AI 助教');
    await _tap(tester, find.text('AI 智能問答').last);
    await tester.enterText(find.byType(TextField).last, '感情如何？');
    await _tap(tester, find.byIcon(Icons.send));
    expect(find.text('點畫底線的宮名，回盤面標出那一宮'), findsOneWidget);
    // SelectableText 內的連結：取出「夫妻宮」那段的點擊辨識器觸發
    final answer = tester.widget<SelectableText>(find.byKey(const ValueKey('ai-answer-0')));
    final spans = answer.textSpan!.children!.cast<TextSpan>();
    expect(spans.where((t) => t.recognizer != null).map((t) => t.text), ['命宮', '夫妻宮']);
    (spans.firstWhere((t) => t.text == '夫妻宮').recognizer! as TapGestureRecognizer).onTap!();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('AI 智能問答'), findsNothing, reason: '點宮名後回到盤面');
    expect(find.textContaining('已在盤面標出夫妻宮'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI 多輪對話、筆記事件注入與新對話切換', (tester) async {
    final requests = <Map<String, dynamic>>[];
    AiAssistantEngine.debugTransport = (url, key, body) async {
      requests.add(jsonDecode(body) as Map<String, dynamic>);
      return (200, jsonEncode({
        'candidates': [
          {'content': {'parts': [{'text': '第${requests.length}輪建議 [T1]'}]}}
        ]
      }));
    };

    _mem = LibraryData(
      settings: {'leap': '本月', 'leapRuleVersion': 2, 'gemini_api_key': 'KEY'},
      records: [
        LibraryData.record({
          'id': 'rec-ai-1',
          'name': '測試命主',
          'date': '1990-07-12',
          'time': '04:56',
          'gender': '男',
          'year': 2026,
          'saved': true,
          'palaceNotes': {'官祿': '今年準備轉管理職'},
        }),
      ],
      events: [
        {
          'id': 'ev-ai-1',
          'profile': 'rec-ai-1',
          'title': '取得關鍵證照',
          'year': 2024,
          'palace': '官祿',
          'direction': '吉',
          'outcome': '應驗',
        }
      ],
    );

    await _start(tester);
    await openTool(tester, '命盤庫（');
    await _tap(tester, find.textContaining('測試命主').first);

    await openTool(tester, 'AI 助教');
    await _tap(tester, find.text('AI 智能問答').last);
    expect(find.byKey(const ValueKey('ai-with-insights')), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '今年工作運如何？');
    await _tap(tester, find.byIcon(Icons.send));
    expect(requests.length, 1);
    final c1 = requests[0]['contents'] as List;
    expect(c1.length, 1);
    final t1 = c1[0]['parts'][0]['text'] as String;
    expect(t1, contains('【來因宮與飛星結構】'));
    expect(t1, contains('今年準備轉管理職'));
    expect(t1, contains('取得關鍵證照'));

    await tester.enterText(find.byType(TextField).last, '那明年適合跳槽嗎？');
    await _tap(tester, find.byIcon(Icons.send));
    expect(requests.length, 2);
    final c2 = requests[1]['contents'] as List;
    expect(c2.length, 3);
    expect(c2[0]['role'], 'user');
    expect(c2[1]['role'], 'model');
    expect(c2[2]['role'], 'user');
    expect(c2[2]['parts'][0]['text'], contains('【使用者追問】'));

    await _tap(tester, find.byKey(const ValueKey('ai-with-insights')));
    await tester.enterText(find.byType(TextField).last, '重新問健康');
    await _tap(tester, find.byKey(const ValueKey('ai-preview-request')));
    expect(requests.length, 2);
    final preview = tester.widgetList<SelectableText>(find.byType(SelectableText))
        .map((text) => text.data ?? '').firstWhere((text) => text.contains('重新問健康'));
    expect(preview, isNot(contains('取得關鍵證照')));
    await _tap(tester, find.text('關閉').last);
    expect(find.textContaining('第2輪建議'), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.send));
    expect(requests.length, 3);
    final c3 = requests[2]['contents'] as List;
    expect(c3.length, 1);
    expect(c3[0]['parts'][0]['text'], isNot(contains('【來因宮與飛星結構】')));
  });

  testWidgets('合盤頁面點擊「問 AI 合盤」帶入雙盤上下文並可發問', (tester) async {
    final requests = <Map<String, dynamic>>[];
    AiAssistantEngine.debugTransport = (url, key, body) async {
      requests.add(jsonDecode(body) as Map<String, dynamic>);
      return (200, jsonEncode({
        'candidates': [
          {'content': {'parts': [{'text': '合盤深度建議 [T1]'}]}}
        ]
      }));
    };

    await _start(tester);
    await openTool(tester, '合盤');
    await _tap(tester, find.text('帶入我的盤'));
    expect(find.byKey(const ValueKey('synastry-ask-ai')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('synastry-ask-ai')));
    expect(find.textContaining('AI 合盤問答'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '我們合作需要注意什麼？');
    await _tap(tester, find.byIcon(Icons.send));
    expect(requests.length, 1);
    final sent = requests[0]['contents'][0]['parts'][0]['text'] as String;
    expect(sent, contains('【雙人合盤核心分析】'));
    expect(sent, contains('大限同步對照'));
    expect(sent, contains('【紫微斗數命盤】'));
  });

  testWidgets('事件日誌 ↔ 定盤連動、特徵勾選、前後時辰篩選與更新已存命盤解除時辰不詳', (tester) async {
    // 定盤改同步計算：假時鐘下等背景 isolate 的真實耗時會偶發逾時（isolate 結果由 feature_calculation_test 核對）
    rectificationRunner = (input) async => rectifyFromInput(input);
    addTearDown(() => rectificationRunner = scheduleRectification);
    _mem = LibraryData(
      settings: {'leap': '本月', 'leapRuleVersion': 2},
      records: [
        LibraryData.record({
          'id': 'rec-rect-1',
          'name': '未知時辰者',
          'date': '1990-07-12',
          'time': '12:00',
          'gender': '男',
          'year': 2026,
          'saved': true,
          'hourUnknown': true,
        }),
      ],
      events: [
        {
          'id': 'ev-rect-1',
          'profile': 'rec-rect-1',
          'title': '重大升遷',
          'year': 2020,
          'palace': '官祿',
          'direction': '吉',
          'outcome': '應驗',
          'notes': '升任主管',
        }
      ],
    );

    await _start(tester);
    await openTool(tester, '命盤庫（');
    await _tap(tester, find.textContaining('未知時辰者').first);
    // 載入 hourUnknown 命盤會自動開啟「時辰不詳」頁面，先關閉以測事件日誌 → 定盤流程
    Navigator.of(tester.element(find.textContaining('子時').first)).pop();
    await _settle(tester);

    await openTool(tester, '事件日誌與年度回顧');
    expect(find.textContaining('重大升遷'), findsWidgets);
    expect(find.byKey(const ValueKey('eventlog-to-rectify')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('eventlog-to-rectify')));

    expect(find.text('定盤：人生事件驗證'), findsOneWidget);
    expect(find.textContaining('重大升遷'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('trait-body_solid')));
    await _tap(tester, find.byKey(const ValueKey('trait-car_manage')));
    await _tap(tester, find.byKey(const ValueKey('rectify-nearby-only')));
    await _tap(tester, find.byKey(const ValueKey('rectify-run')));

    expect(find.text('時辰候選與事件證據'), findsOneWidget);
    expect(find.textContaining('· 特徵 '), findsWidgets);
    // 12:00 (午時) 前後 ±1 時辰僅 巳(10)、午(12)、未(14)，故不會出現子時（早子）
    expect(find.textContaining('子時（早子）'), findsNothing);
    expect(find.textContaining('午時'), findsOneWidget);

    await _tap(tester, find.textContaining('午時').first);
    expect(find.byKey(const ValueKey('rectify-apply-save-12')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('rectify-apply-save-12')));

    final updated = _mem.records.firstWhere((r) => r['id'] == 'rec-rect-1');
    expect(updated['hourUnknown'], isNull);
    expect(updated['time'], '12:30');
  });
}
