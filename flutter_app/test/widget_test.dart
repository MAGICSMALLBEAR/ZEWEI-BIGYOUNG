// 介面 smoke test：啟動 App（預設 1990-07-12 04:56 男、流年為今年），
// 點命宮，確認詳情頁出現三代判斷式、本命或流年格局。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/main.dart';

void main() {
  // 資產會被 rootBundle 快取；前一個測試留下的快取 Future 在下一個測試的 fake-async 裡不會觸發回呼，
  // 每個測試前清掉，讓 App 重新載入 assets（實際 App 只有一個實例，不受影響）。
  setUp(rootBundle.clear);

  testWidgets('點宮位顯示三代判斷式與格局', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(const ZiweiApp());
    // 等知識庫與格局定義（assets）載入
    for (var i = 0; i < 20 && find.text('命宮').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();

    expect(find.text('命宮'), findsWidgets);
    await tester.tap(find.text('命宮').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('判斷式'), findsNWidgets(2)); // 吉凶各一組
    expect(find.textContaining('三代論'), findsNWidgets(2));
    // 宮位詳情是可捲動清單，格局在下方：捲到底再找
    await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.textContaining('格局'), findsWidgets);
  });

  testWidgets('主題按鈕開出財運報告', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(const ZiweiApp());
    for (var i = 0; i < 50 && find.text('財運').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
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
    await tester.drag(find.byType(ListView).last, const Offset(0, -6000));
    await tester.pumpAndSettle();
    expect(find.text('吳明光延伸觀看'), findsOneWidget);
    expect(find.textContaining('第 24 節'), findsOneWidget);
  });

  testWidgets('盤面三色四化標籤與點宮位高亮', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(const ZiweiApp());
    for (var i = 0; i < 50 && find.text('財運').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    Finder byColor(int argb) => find.byWidgetPredicate((w) =>
        w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == Color(argb));

    // 每層四化 4 個標籤（含輔星）＋中央圖例 1 個
    expect(byColor(0xFFC0392B), findsNWidgets(5)); // 本命
    expect(byColor(0xFF1E8449), findsNWidgets(5)); // 大限
    expect(byColor(0xFF1F5FA8), findsNWidgets(5)); // 流年

    // 點命宮：本宮金底 1、三方四正淡黃 3、夾宮淡藍 2
    await tester.tap(find.text('命宮').first);
    await tester.pumpAndSettle();
    expect(byColor(0xFFFBE9C4), findsOneWidget);
    expect(byColor(0xFFFDF4DF), findsNWidgets(3));
    expect(byColor(0xFFE9F1F8), findsNWidgets(2));
    // 第 7 階段：詳情並列各老師說法（預設盤命宮七殺）
    expect(find.textContaining('簡少年・七殺在命宮'), findsOneWidget);
    expect(find.textContaining('吳明光・七殺在命宮'), findsOneWidget);
    expect(find.textContaining('吳明光 第 6 集'), findsWidgets);

    // 關閉詳情後高亮清除
    Navigator.of(tester.element(find.textContaining('判斷式').first)).pop();
    await tester.pumpAndSettle();
    expect(byColor(0xFFFBE9C4), findsNothing);
    expect(byColor(0xFFFDF4DF), findsNothing);
  });

  testWidgets('階段 8：定盤十二時辰、合盤、出生地選單', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(const ZiweiApp());
    for (var i = 0; i < 50 && find.text('定盤').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.text('出生地：不校正'), findsOneWidget);
    // 04:56 距卯時交界 4 分：提示時辰交界
    expect(find.textContaining('時辰交界附近'), findsOneWidget);

    await tester.tap(find.text('定盤'));
    await tester.pumpAndSettle();
    expect(find.textContaining('定盤：十二時辰比對'), findsOneWidget);
    expect(find.textContaining('寅時（03:00–05:00）'), findsOneWidget);
    Navigator.of(tester.element(find.textContaining('定盤：十二時辰比對'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('合盤'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('帶入我的盤'));
    await tester.pumpAndSettle();
    // 預設對象 1990-01-01（己巳年，與命主庚午年不同）→ 年柱
    expect(find.textContaining('對方年柱 己巳'), findsOneWidget);
    expect(find.textContaining('己干化祿：武曲'), findsOneWidget);
  });
}
