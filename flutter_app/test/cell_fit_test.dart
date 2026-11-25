// 宮格放不下時的取捨（cell_fit.dart）＋小螢幕完整盤的 +N 與內容清單
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/board_style.dart';
import 'package:ziwei/cell_fit.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

LibraryData memoryData = LibraryData();

Future<void> settle(WidgetTester tester) async {
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
  });
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async => LibraryData.fromJson(
        jsonDecode(jsonEncode(memoryData.toJson())) as Map),
    saveLibrary: (data) async {
      memoryData =
          LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
    },
  ));
  for (var i = 0; i < 15; i++) {
    await settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
}

void main() {
  test('模擬換行：項目不拆行，超寬項目自己一行', () {
    expect(wrapLineCount([], 50, 2), 0);
    expect(wrapLineCount([20, 20], 50, 2), 1);
    expect(wrapLineCount([20, 20, 20], 50, 2), 2);
    expect(wrapLineCount([80, 10], 50, 2), 2);
  });

  test('輔星重要性：帶四化 > 六吉六煞與祿馬 > 其他雜曜', () {
    expect(auxRank('天姚', hasHua: true), 0);
    expect(auxRank('文昌', hasHua: false), 1);
    expect(auxRank('天馬', hasHua: false), 1);
    expect(auxRank('天姚', hasHua: false), 2);
  });

  test('放不下時先刪不重要的、同級由後往前，保留原順序', () {
    // 每個 20 寬、一行放 2 個（間距 2）；只給 1 行
    final keep = fitWrap([20, 20, 20, 20], [2, 1, 2, 0], 42, 2, 1);
    expect(keep, [1, 3]);
    expect(fitWrap([20, 20], [0, 0], 42, 2, 0), isEmpty);
  });

  test('空間足夠時全部顯示、沒有 +N', () {
    final plan = planCell(
      avail: 200,
      fixed: 20,
      mainMin: 30,
      width: 80,
      auxWidths: [20, 20, 20],
      auxRanks: [1, 1, 2],
      auxLineHeight: 10,
      shenshaWidths: [15, 15],
      shenshaLineHeight: 8,
      rows: const [CellRow('gods', 8, 4), CellRow('ages-流年', 9, 1)],
    );
    expect(plan.auxKeep, [0, 1, 2]);
    expect(plan.shenshaKeep, [0, 1]);
    expect(plan.rows, {'gods', 'ages-流年'});
    expect(plan.overflow, isFalse);
  });

  test('空間不夠：依序收掉歲數、十二神、神煞與雜曜，全部算進 +N', () {
    // 可用 60－固定 20－主星 20＝20：輔星一行（11）後剩 9，神煞一行 8 後剩 1，整列都放不下
    final plan = planCell(
      avail: 60,
      fixed: 20,
      mainMin: 20,
      width: 45,
      auxWidths: [20, 20, 20, 20],
      auxRanks: [2, 1, 2, 0],
      auxLineHeight: 10,
      shenshaWidths: [20, 20, 20],
      shenshaLineHeight: 8,
      rows: const [
        CellRow('flow', 8, 2),
        CellRow('gods', 8, 4),
        CellRow('ages-流年', 9, 1)
      ],
    );
    expect(plan.auxKeep, [1, 3], reason: '留帶四化與六吉，雜曜收起');
    expect(plan.shenshaKeep, [0, 1]);
    expect(plan.shenshaLines, 1);
    expect(plan.rows, isEmpty);
    expect(plan.hidden, 2 + 1 + 2 + 4 + 1);
  });

  test('主星空間被吃光時輔星仍至少留一行', () {
    final plan = planCell(
      avail: 30,
      fixed: 20,
      mainMin: 20,
      width: 45,
      auxWidths: [20, 20, 20],
      auxRanks: [1, 1, 1],
      auxLineHeight: 10,
    );
    expect(plan.auxKeep, [0, 1]);
    expect(plan.hidden, 1);
  });

  group('盤面', () {
    setUp(() {
      rootBundle.clear();
      memoryData = LibraryData(settings: {
        'leap': '本月',
        'leapRuleVersion': 2,
        ...densityPreset('full'),
        'boardFont': {
          'main': 1.3,
          'aux': 1.3,
          'gods': 1.3,
          'period': 1.3,
          'name': 1.3
        },
      });
    });

    testWidgets('小螢幕完整盤：放不下的收進 +N，點開列出內容，不溢出', (tester) async {
      await start(tester, const Size(360, 760));
      expect(tester.takeException(), isNull);
      final more = find.byWidgetPredicate((w) =>
          w.key is ValueKey &&
          '${(w.key as ValueKey).value}'.startsWith('cell-more-'));
      expect(more, findsWidgets, reason: '360 寬、字級放大的完整盤一定有宮格放不下');
      // 取最上排的 +N（下排會被底部導覽列蓋住）
      final top = more.evaluate().map((e) => find.byWidget(e.widget)).reduce(
          (a, b) => tester.getCenter(a).dy <= tester.getCenter(b).dy ? a : b);
      await tester.ensureVisible(top);
      await tester.pumpAndSettle();
      await tester.tap(top);
      // 宮格有雙擊手勢，單擊要等雙擊判定逾時
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cell-overflow-sheet')), findsOneWidget);
      expect(find.textContaining('格內放不下的'), findsOneWidget);
      expect(find.text('開啟宮位詳情'), findsOneWidget);
    });

    testWidgets('大螢幕精簡盤：每格都放得下，沒有 +N', (tester) async {
      memoryData = LibraryData(settings: {
        'leap': '本月',
        'leapRuleVersion': 2,
        ...densityPreset('compact'),
      });
      await start(tester, const Size(900, 1400));
      final more = find.byWidgetPredicate((w) =>
          w.key is ValueKey &&
          '${(w.key as ValueKey).value}'.startsWith('cell-more-'));
      expect(more, findsNothing);
    });
  });
}
