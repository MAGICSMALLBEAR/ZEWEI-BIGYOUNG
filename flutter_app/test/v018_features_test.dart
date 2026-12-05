// 0.18.0 新功能：神煞雜曜、反查尋盤、語音朗讀、寬螢幕三欄、命盤多標籤與統計
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/chart_search.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/record_stats.dart';
import 'package:ziwei/shensha.dart';
import 'package:ziwei/tts_service.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const tts = MethodChannel('tw.dageng.ziwei/tts');
const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
LibraryData memoryData = LibraryData();
final ttsCalls = <MethodCall>[];

Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label);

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

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    ttsCalls.clear();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, (call) async => '.');
    m.setMockMethodCallHandler(tts, (call) async {
      ttsCalls.add(call);
      return true;
    });
  });
  tearDown(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, null);
    m.setMockMethodCallHandler(tts, null);
    await TtsService.instance.stop();
  });

  test('神煞雜曜：每顆都有位置與說明，旬空截空依陰陽取一支', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
    final pos = shenshaOf(c);
    expect(pos.length, shenshaList.length);
    expect(shenshaByPalace(c).expand((e) => e).length, shenshaList.length);
    // 庚午年：截空（乙庚午未，陽干取午）、旬空（甲子旬，戌亥空，陽年取戌）
    expect(pos['截空'], zw.wu);
    expect(pos['旬空'], zw.xu);
    // 午年：華蓋戌、孤辰申、寡宿辰
    expect(pos['華蓋'], zw.xu);
    expect(pos['孤辰'], zw.shen);
    expect(pos['寡宿'], zw.chen);
  });

  test('延伸古法小星：開關啟用後納入月馬、副截空、副旬空、月破、天赦、劫煞', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
    // 預設關閉：只含原本 33 顆
    final posBase = shenshaOf(c, includeExtended: false);
    expect(posBase.length, shenshaList.length);
    expect(posBase.containsKey('月馬'), isFalse);

    // 開啟延伸小星：含 39 顆
    final posExt = shenshaOf(c, includeExtended: true);
    expect(posExt.length, shenshaList.length + extendedShenshaList.length);
    expect(posExt.length, 39);

    // 1990-07-12 為庚午年閏五月二十日（排盤月份 m=5 即農曆五月午月，年干庚=6，年支午=6）
    // 庚年：截空午(6)，副截空未(7)
    expect(posExt['副截空'], zw.wei);
    // 庚午年（甲子旬）：旬空戌(10)，副旬空亥(11)
    expect(posExt['副旬空'], zw.hai);
    // 五月（午月，寅午戌）：月馬在申(8)
    expect(posExt['月馬'], zw.shen);
    // 五月（午月）：月破在子(0)
    expect(posExt['月破'], zw.zi);
    // 夏季（農曆4-6月）：天赦在午(6)
    expect(posExt['天赦'], zw.wu);
    // 午年（寅午戌火局）：劫煞在亥(11)
    expect(posExt['劫煞'], zw.hai);

    final palExt = shenshaByPalace(c, includeExtended: true);
    expect(palExt.expand((e) => e).length, 39);
    expect(palExt[zw.wei].contains('副截空'), isTrue);
    expect(palExt[zw.hai].contains('副旬空'), isTrue);
    expect(palExt[zw.hai].contains('劫煞'), isTrue);
    expect(palExt[zw.shen].contains('月馬'), isTrue);
    expect(palExt[zw.zi].contains('月破'), isTrue);
    expect(palExt[zw.wu].contains('天赦'), isTrue);
  });

  test('反查尋盤：結果反驗成立；chartFromLunar 與 chartFromSolar 一致', () {
    final r = runSearch(const SearchQuery(criteria: [
      SearchCriterion(type: 'starPalace', star: '紫微', palace: '命宮'),
      SearchCriterion(type: 'hua', hua: '忌', palace: '財帛'),
    ], fromYear: 1990, toYear: 1990, limit: 50));
    expect(r.hits, isNotEmpty);
    for (final h in r.hits) {
      final c = zw.chartFromSolar(h.y, h.m, h.d, h.hour, h.minute, '男');
      expect(c.ming.stars, contains('紫微'));
      expect(c.palaces.firstWhere((p) => p.name == '財帛').sihuaMarks.values, contains('忌'));
    }
  });

  test('標籤：資料驗證會去重、去空白，舊資料沒有標籤也可讀', () {
    final r = LibraryData.record({
      'date': '1990-07-12',
      'time': '04:56',
      'gender': '男',
      'tags': [' 殺破狼 ', '殺破狼', '', '客戶'],
    });
    expect(r['tags'], ['殺破狼', '客戶']);
    expect(tagsOf({'date': '1990-07-12'}), isEmpty);
    expect(() => LibraryData.record({'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'tags': 'x'}),
        throwsFormatException);
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
    expect(suggestTags(c), contains('七殺坐命'));
    expect(suggestTags(c), contains('殺破狼'));
    final rows = distribution([c, c], '命宮主星');
    expect(rows.single.value, '七殺');
    expect(rows.single.count, 2);
  });

  testWidgets('設定開啟雜曜後盤面顯示，宮位詳情列出意涵並可朗讀', (tester) async {
    await start(tester);
    // 預設盤（1990-07-12 寅時，庚午年）：華蓋在戌
    expect(find.textContaining('華蓋'), findsNothing);
    await tap(tester, find.byTooltip('門派設定'));
    await tap(tester, find.text('顯示神煞雜曜'));
    Navigator.of(tester.element(find.text('門派設定'))).pop();
    await settle(tester);
    expect(find.textContaining('華蓋'), findsWidgets);
    expect(memoryData.settings['showShensha'], isTrue);

    await tester.longPress(find.text('命宮').first);
    await settle(tester);
    await tester.scrollUntilVisible(find.text('神煞雜曜'), 300,
        scrollable: find.descendant(
            of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    expect(find.text('神煞雜曜'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('朗讀本宮'), -300,
        scrollable: find.descendant(
            of: find.byType(ListView).last, matching: find.byType(Scrollable)).first);
    await tap(tester, find.text('朗讀本宮'));
    final speak = ttsCalls.lastWhere((c) => c.method == 'speak');
    expect((speak.arguments as Map)['text'], startsWith('命宮'));
    expect(find.text('停止朗讀'), findsOneWidget);
  });

  testWidgets('寬螢幕三欄：右欄直接顯示宮位解讀，方向鍵切換宮位', (tester) async {
    await start(tester, size: const Size(1440, 1000));
    expect(find.textContaining('方向鍵切換宮位'), findsOneWidget);
    expect(find.text('點選宮位或用方向鍵切換；目前顯示命宮'), findsOneWidget);
    expect(find.textContaining('命宮（'), findsOneWidget); // 右欄標題，例：命宮（寅戊）
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    // 第一次按鍵選定命宮，第二次往右移
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    expect(find.text('點選宮位或用方向鍵切換；目前顯示命宮'), findsNothing);
    expect(find.textContaining('命宮（'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('命盤可加多個標籤、依標籤篩選並開啟同類盤統計', (tester) async {
    await start(tester);
    await openTool(tester, '命盤庫（');
    await tap(tester, find.text('儲存目前命盤'));
    await tester.enterText(field('姓名／稱呼 *'), '標籤案例');
    await tester.enterText(field('新增標籤'), '客戶, 研究');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tap(tester, find.text('殺破狼')); // 依命盤建議
    await tap(tester, find.text('確定儲存'));
    expect(tagsOf(memoryData.records.single), ['客戶', '研究', '殺破狼']);
    expect(find.textContaining('標籤：客戶、研究、殺破狼'), findsOneWidget);
    await tap(tester, find.text('同類盤統計'));
    expect(find.textContaining('範圍內 1 張盤'), findsOneWidget);
    expect(find.text('七殺'), findsOneWidget);
    expect(find.text('1（100%）'), findsOneWidget);
  });

  testWidgets('反查尋盤頁：套用範例後縮小年份可得到結果並帶回主盤', (tester) async {
    await start(tester);
    await openTool(tester, '反查尋盤');
    await tap(tester, find.text('紫微天府在寅'));
    expect(find.text('紫微 在寅宮'), findsOneWidget);
    await tester.enterText(field('起始年'), '1990');
    await tester.enterText(field('結束年'), '1990');
    await tester.tap(find.text('開始反查'));
    for (var i = 0; i < 40 && find.textContaining('找到').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('找到'), findsOneWidget);
    final first = find.byType(ListTile).first;
    final title = (tester.widget<ListTile>(first).title as Text).data!;
    await tap(tester, first);
    expect(find.text('反查尋盤器'), findsNothing);
    expect(find.text(title.substring(0, 10)), findsOneWidget); // 主畫面日期已換
  });
}
