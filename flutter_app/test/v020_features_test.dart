// 0.20.0 新功能：一鍵主題式診斷報告（感情／事業／財運走勢與化解方案）
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/kb.dart';
import 'package:ziwei/topic_diagnostic_ui.dart';
import 'package:ziwei/topics.dart' as tp;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late zw.Chart testChart;
  late Map<String, dynamic> topicsData;
  late Map<String, dynamic> patternsData;
  late Kb kb;

  setUpAll(() async {
    testChart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
    final topicsJson = await rootBundle.loadString('assets/topics.json');
    topicsData = jsonDecode(topicsJson) as Map<String, dynamic>;
    final patternsJson = await rootBundle.loadString('assets/patterns.json');
    patternsData = jsonDecode(patternsJson) as Map<String, dynamic>;
    final kbJson = await rootBundle.loadString('assets/kb.json');
    kb = Kb.fromJsonString(kbJson);
  });

  test('主題診斷報告資料生成：感情／事業／財運', () {
    // 1. 感情診斷
    final loveRep = tp.topicReport(testChart, 2026, 'love', topicsData, patternsData);
    expect(loveRep.title, '感情');
    expect(loveRep.year, 2026);
    expect(loveRep.palaces.first.name, '夫妻');
    expect(loveRep.palaces.first.steps.length, 3); // 流年、大限、本命

    // 2. 事業診斷
    final careerRep = tp.topicReport(testChart, 2026, 'career', topicsData, patternsData);
    expect(careerRep.title, '事業');
    expect(careerRep.palaces.first.name, '官祿');
    expect(careerRep.verdict, isNotEmpty);

    // 3. 財運診斷
    final wealthRep = tp.topicReport(testChart, 2026, 'wealth', topicsData, patternsData);
    expect(wealthRep.title, '財運');
    expect(wealthRep.palaces.map((p) => p.name), containsAll(['財帛', '田宅']));
  });

  testWidgets('TopicDiagnosticSheet UI 渲染與主題切換測試', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TopicDiagnosticSheet(
            chart: testChart,
            overlayYear: 2026,
            currentTopicId: 'wealth',
            topicsData: topicsData,
            patternsData: patternsData,
            kb: kb,
            onExportText: (_) {},
            onSavePdf: (_) {},
            onSharePdf: (_) {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 檢查頂部診斷報告標題與結論
    expect(find.textContaining('財運主題診斷報告'), findsOneWidget);
    expect(find.textContaining('三步走勢推論路徑'), findsOneWidget);
    expect(find.text('複製診斷報告'), findsOneWidget);
    // 錦囊在下方，清單是延遲建構的：先捲到可見
    final content = find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.textContaining('大耕老師與簡少年落地化解錦囊'), 300, scrollable: content);
    expect(find.textContaining('大耕老師與簡少年落地化解錦囊'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('複製診斷報告'), -300, scrollable: content);

    // 切換至感情主題
    final loveChip = find.descendant(of: find.byType(ChoiceChip), matching: find.textContaining('感情'));
    expect(loveChip, findsOneWidget);
    await tester.tap(loveChip);
    await tester.pumpAndSettle();

    await tester.drag(content, const Offset(0, 3000));
    await tester.pumpAndSettle();
    // 驗證已切換為感情診斷報告
    expect(find.textContaining('感情主題診斷報告'), findsOneWidget);
  });
}
