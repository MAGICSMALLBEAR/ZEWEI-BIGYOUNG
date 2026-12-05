// 學習路徑（U5）：資料、進度切換與頁面操作
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/learning_path.dart';
import 'package:ziwei/tool_menu.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

void main() {
  final path = LearningPath(jsonDecode(File('assets/learning_path.json').readAsStringSync()) as Map<String, dynamic>);

  test('三級 18 步，每步的功能都在 App 選單裡', () {
    expect([for (final l in path.levels) l.title], ['入門', '初階', '進階']);
    expect(path.steps.length, 18);
    expect({for (final s in path.steps) s.id}.length, path.steps.length);
    for (final s in path.steps) {
      if (s.tool != null) expect(toolKeywords.containsKey(s.tool), isTrue, reason: '${s.id}：${s.tool}');
    }
  });

  test('打勾、取消與下一步', () {
    var p = path.toggle(null, 'b1', DateTime(2026, 12, 5));
    expect(p, {'b1': '2026-12-05'});
    expect(path.next(p)?.id, 'b2');
    p = path.toggle(p, 'b1', DateTime(2026, 12, 6));
    expect(p, isEmpty);
    expect(path.progress({'b1': '2026-01-01', 'gone': 'x'}).keys, ['b1']);
    expect(path.next({for (final s in path.steps) s.id: '2026-12-05'}), isNull);
  });

  testWidgets('頁面：打勾更新進度、開啟功能、需要命盤的功能停用', (tester) async {
    Map<String, String>? saved;
    final opened = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: LearningPathPage(
        progress: const {'b1': '2026-12-01'},
        onChanged: (p) => saved = p,
        onOpenTool: (t) {
          opened.add(t);
          return true;
        },
        toolAvailable: (t) => t != '飛星',
      ),
    ));
    await _settle(tester);
    expect(find.textContaining('已完成 1 / 18 步・下一步：跟著新手村走一遍'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('learning-step-b2')), matching: find.byType(Checkbox)));
    await _settle(tester);
    expect(saved?.keys.toSet(), {'b1', 'b2'});
    expect(find.textContaining('已完成 2 / 18 步'), findsOneWidget);
    await tester.tap(find.text('開啟「小耕童子新手村導覽」'));
    expect(opened, ['小耕童子新手村導覽']);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('learning-step-a1')), 300);
    expect(find.text('「飛星」需要先排盤'), findsOneWidget);
  });
}
