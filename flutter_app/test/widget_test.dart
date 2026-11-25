// 介面 smoke test：啟動 App（預設 1990-07-12 04:56 男、流年為今年），
// 點命宮，確認詳情頁出現三代判斷式、本命或流年格局。
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'ui_helpers.dart';

import 'package:ziwei/main.dart';
import 'package:ziwei/library_data.dart';

void main() {
  // 資產會被 rootBundle 快取；前一個測試留下的快取 Future 在下一個測試的 fake-async 裡不會觸發回呼，
  // 每個測試前清掉，讓 App 重新載入 assets（實際 App 只有一個實例，不受影響）。
  setUp(rootBundle.clear);

  testWidgets('點宮位顯示三代判斷式與格局', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(ZiweiApp(loadLibrary: () async => LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2})));
    // 等知識庫與格局定義（assets）載入
    for (var i = 0; i < 20 && find.text('命宮').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();

    expect(find.text('命宮'), findsWidgets);
    await tester.longPress(find.text('命宮').first); // 單點只畫飛星，長按開詳情
    await tester.pumpAndSettle();

    expect(find.textContaining('判斷式'), findsNWidgets(2)); // 吉凶各一組
    expect(find.textContaining('三代論'), findsNWidgets(2));
    // 宮位詳情是可捲動清單，格局在下方：捲到格局出現（0.49.0 起中間多了宮位四面）
    for (var k = 0; k < 3; k++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('格局'), findsWidgets);
    // 進階班疊宮：這張盤命宮在辰、暗合交友，講義有「命宮↔僕役宮」示例（p10）
    expect(find.text('疊宮（大耕進階班）'), findsOneWidget);
    expect(find.byKey(const ValueKey('overlay-anhe')), findsOneWidget);
    expect(find.textContaining('容易受朋友影響'), findsOneWidget);
    expect(find.byKey(const ValueKey('lecture-進階班-10')), findsOneWidget);
  });

  testWidgets('主題按鈕開出財運報告', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(ZiweiApp(loadLibrary: () async => LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2})));
    for (var i = 0; i < 50 && find.text('財運').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.text('財運'), findsOneWidget);
    for (final t in ['感情', '事業', '健康', '親情', '人際', '心靈']) {
      expect(find.text(t), findsOneWidget);
    }
    await tester.tap(find.text('財運'));
    await tester.pumpAndSettle();
    expect(find.textContaining('今年財運如何'), findsOneWidget);
    expect(find.textContaining('流年財帛'), findsWidgets); // 步驟標題，判斷式內也可能提到
    expect(find.textContaining('大限財帛'), findsWidgets);
    // 主題報告改為診斷版面（0.20.0），延伸觀看在最下方：捲動到可見
    await tester.scrollUntilVisible(find.text('吳明光延伸觀看'), 300,
        scrollable: find
            .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable))
            .first,
        maxScrolls: 80);
    await tester.pumpAndSettle();
    expect(find.text('吳明光延伸觀看'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('第 24 節'), 250,
        scrollable: find
            .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    expect(find.textContaining('第 24 節'), findsOneWidget);
  });

  testWidgets('盤面三色四化標籤與點宮位高亮', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(ZiweiApp(loadLibrary: () async => LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2})));
    for (var i = 0; i < 50 && find.text('財運').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    Finder byColor(int argb) => find.byWidgetPredicate((w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).color == Color(argb));

    // 每層四化 4 個標籤（含輔星）＋中央圖例 1 個
    expect(byColor(0xFFC0392B), findsNWidgets(5)); // 本命
    expect(byColor(0xFF1E8449), findsNWidgets(5)); // 大限
    expect(byColor(0xFF1F5FA8), findsNWidgets(5)); // 流年

    // 點命宮：本宮金底 1、三方四正淡黃 3、夾宮淡藍 2
    await tester.longPress(find.text('命宮').first); // 單點只畫飛星，長按開詳情
    await tester.pumpAndSettle();
    expect(byColor(0xFFFBE9C4), findsOneWidget);
    expect(byColor(0xFFFDF4DF), findsNWidgets(3));
    expect(byColor(0xFFE9F1F8), findsNWidgets(2));
    // 第 7 階段：詳情並列各老師說法（預設盤命宮七殺）
    final sheetScroll = find
        .descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        )
        .first;
    // 0.26.0 起最上方多了宮位筆記區塊，往下捲才建到老師說法
    await tester.scrollUntilVisible(find.textContaining('簡少年・七殺在命宮'), 200, scrollable: sheetScroll);
    expect(find.textContaining('簡少年・七殺在命宮'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('吳明光・七殺在命宮'),
      150,
      scrollable: sheetScroll,
    );
    expect(find.textContaining('吳明光・七殺在命宮'), findsOneWidget);
    expect(find.textContaining('吳明光 第 6 集'), findsWidgets);

    // 關閉詳情後高亮清除
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    expect(byColor(0xFFFBE9C4), findsNothing);
    expect(byColor(0xFFFDF4DF), findsNothing);
  });

  testWidgets('階段 8：定盤十二時辰、合盤、出生地選單', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(ZiweiApp(loadLibrary: () async => LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2})));
    for (var i = 0; i < 50 && find.text('財運').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await openBirthForm(tester);
    expect(find.text('出生地：不校正'), findsOneWidget);
    // 04:56 距卯時交界 4 分：提示時辰交界
    expect(find.textContaining('時辰交界附近'), findsOneWidget);

    await openTool(tester, '定盤');
    expect(find.textContaining('定盤：十二時辰比對'), findsOneWidget);
    expect(find.textContaining('寅時（03:00–05:00）'), findsOneWidget);
    Navigator.of(tester.element(find.textContaining('定盤：十二時辰比對'))).pop();
    await tester.pumpAndSettle();

    await openTool(tester, '合盤');
    await tester.tap(find.text('帶入我的盤'));
    await tester.pumpAndSettle();
    // 預設對象 1990-01-01（己巳年，與命主庚午年不同）→ 年柱
    expect(find.textContaining('對方年柱 己巳'), findsOneWidget);
    expect(find.textContaining('己干化祿：武曲'), findsOneWidget);
  });

  Future<void> boot(WidgetTester tester,
      {Map<String, dynamic>? settings, Future<void> Function(LibraryData)? save}) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    await tester.pumpWidget(ZiweiApp(
        loadLibrary: () async =>
            LibraryData(settings: settings ?? {'leap': '本月', 'leapRuleVersion': 2}),
        saveLibrary: save));
    for (var i = 0; i < 50 && find.text('財運').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
  }

  testWidgets('點大限切到該大限第一年，流年列列出十年', (WidgetTester tester) async {
    await boot(tester);
    Future<void> tapChip(String t) async {
      await tester.ensureVisible(find.text(t));
      await tester.pump();
      await tester.tap(find.text(t));
      await tester.pump();
    }

    // 1990 庚午年生、金四局男命：44-53 歲大限在申宮（甲申）；選大限後自動跳到流年分頁
    await periodTab(tester, '大限');
    await tapChip('44-53 甲申');
    expect(find.text('2033 癸丑'), findsOneWidget); // 1990 + 44 − 1
    expect(find.text('2042 壬戌'), findsOneWidget); // 十年最後一年
    expect(find.textContaining('2033　癸丑年'), findsOneWidget); // 中央流年列
    await tapChip('2035 乙卯');
    expect(find.textContaining('2035　乙卯年'), findsOneWidget);
  });

  testWidgets('童限：起大限前可選，盤面以安童限訣的宮位當大限層', (WidgetTester tester) async {
    await boot(tester);
    Future<void> tapChip(String t) async {
      await tester.ensureVisible(find.text(t));
      await tester.pump();
      await tester.tap(find.text(t));
      await tester.pump();
    }

    // 金四局 4 歲起大限：虛歲 1–3 為童限（1990–1992）
    await periodTab(tester, '大限');
    await tapChip('童限 1-3');
    expect(find.text('1990 庚午'), findsOneWidget);
    expect(find.text('1992 壬申'), findsOneWidget);
    expect(find.textContaining('童限 虛歲1'), findsWidgets); // 中央大限列
    await tapChip('1992 壬申');
    expect(find.textContaining('童限 虛歲3'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('流月→流日→流時：盤面換成最內三層', (WidgetTester tester) async {
    await boot(tester);
    Future<void> tapChip(String t) async {
      await tester.ensureVisible(find.text(t));
      await tester.pump();
      await tester.tap(find.text(t));
      await tester.pump();
    }

    await periodTab(tester, '大限');
    await tapChip('44-53 甲申');
    await periodTab(tester, '流月');
    await tapChip('3月');
    expect(find.textContaining('流月 '), findsNWidgets(12)); // 十二宮各一個流月宮名
    expect(find.textContaining('盤面：大限／流年／流月'), findsOneWidget);
    await tapChip('5');
    expect(find.textContaining('流日 '), findsNWidgets(12));
    expect(find.textContaining('國曆 2033-'), findsOneWidget);
    expect(find.textContaining('盤面：流年／流月／流日'), findsOneWidget);
    await tapChip('午');
    expect(find.textContaining('流時 '), findsNWidgets(12));
    expect(find.textContaining('盤面：流月／流日／流時'), findsOneWidget);
    // 再點一次流月＝取消，盤面回到大限／流年
    await periodTab(tester, '流月');
    await tapChip('3月');
    expect(find.textContaining('流月 '), findsNothing);
    expect(find.textContaining('流年 '), findsNWidgets(12));
  });

  testWidgets('舊版設定的閏月「本月」會轉成「月中」一次，之後手動改回會保留', (WidgetTester tester) async {
    LibraryData? saved;
    await boot(tester, settings: {'geng': '陽武陰同', 'lateZi': '隔日', 'leap': '本月'},
        save: (d) async => saved = d);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(find.textContaining('閏月規則已改為「月中」'), findsOneWidget);
    expect(saved?.settings['leap'], '月中');
    expect(saved?.settings['leapRuleVersion'], 2);
    // 1990-07-12 閏五月二十日：月中 → 命宮在巳
    expect(find.text('巳　身宮 酉'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // 已是版本 2：明確的「本月」不再轉換
    await boot(tester, settings: {'leap': '本月', 'leapRuleVersion': 2});
    expect(find.textContaining('閏月規則已改為'), findsNothing);
    expect(find.text('辰　身宮 申'), findsOneWidget);
  });

  testWidgets('門派設定頁：改晚子時並可恢復預設', (WidgetTester tester) async {
    await boot(tester, settings: {});
    await tester.tap(find.byTooltip('門派設定'));
    await tester.pumpAndSettle();
    expect(find.text('門派設定'), findsOneWidget);
    expect(find.text('恢復大耕預設'), findsNothing);
    await tester.ensureVisible(find.text('當日'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('當日'));
    await tester.pumpAndSettle();
    expect(find.text('恢復大耕預設'), findsOneWidget);
    // 設定面板較長，按鈕可能在畫面外，先捲進來
    await tester.ensureVisible(find.text('恢復大耕預設'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('恢復大耕預設'));
    await tester.pumpAndSettle();
    expect(find.text('恢復大耕預設'), findsNothing);
  });
}
