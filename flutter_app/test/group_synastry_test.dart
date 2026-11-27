import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/group_synastry.dart';
import 'package:ziwei/group_synastry_ui.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('buildGroupMatrix computes NxN pairwise scores and bidirectional synastry', () {
    final members = [
      GroupMember(
        id: 'm1',
        label: '甲成員',
        date: '1988-03-10',
        time: '08:00',
        gender: '男',
        chart: zw.chartFromSolar(1988, 3, 10, 8, 0, '男'),
      ),
      GroupMember(
        id: 'm2',
        label: '乙成員',
        date: '1990-07-22',
        time: '14:00',
        gender: '女',
        chart: zw.chartFromSolar(1990, 7, 22, 14, 0, '女'),
      ),
      GroupMember(
        id: 'm3',
        label: '丙成員',
        date: '1993-11-05',
        time: '18:00',
        gender: '男',
        chart: zw.chartFromSolar(1993, 11, 5, 18, 0, '男'),
      ),
    ];

    final mat = buildGroupMatrix(members);
    expect(mat.members.length, 3);
    expect(mat.averageScore, inInclusiveRange(20, 99));
    expect(mat.bestPair, isNotNull);
    expect(mat.cautionPair, isNotNull);

    for (var i = 0; i < 3; i++) {
      expect(mat.cells[i][i], isNull);
      for (var j = 0; j < 3; j++) {
        if (i == j) continue;
        final cell = mat.cells[i][j]!;
        expect(cell.score, inInclusiveRange(20, 99));
        expect(cell.synastry.sihua.length, 4);
      }
    }
  });

  testWidgets('GroupSynastryPage renders NxN matrix and opens bidirectional detail on tap', (tester) async {
    final m1 = GroupMember(
      id: 'm1',
      label: '甲成員',
      date: '1988-03-10',
      time: '08:00',
      gender: '男',
      chart: zw.chartFromSolar(1988, 3, 10, 8, 0, '男'),
    );
    final m2 = GroupMember(
      id: 'm2',
      label: '乙成員',
      date: '1990-07-22',
      time: '14:00',
      gender: '女',
      chart: zw.chartFromSolar(1990, 7, 22, 14, 0, '女'),
    );
    final m3 = GroupMember(
      id: 'm3',
      label: '丙成員',
      date: '1993-11-05',
      time: '18:00',
      gender: '男',
      chart: zw.chartFromSolar(1993, 11, 5, 18, 0, '男'),
    );

    await tester.pumpWidget(MaterialApp(
      home: GroupSynastryPage(
        savedRecords: const [],
        initialMembers: [m1, m2, m3],
      ),
    ));

    expect(find.text('多人關係圖'), findsOneWidget);
    expect(find.text('評分矩陣'), findsOneWidget);
    expect(find.text('祿忌流向圖'), findsOneWidget);
    expect(find.textContaining('團體平均契合度：'), findsOneWidget);

    final cellTap = find.descendant(
      of: find.byType(Table),
      matching: find.byType(InkWell),
    );
    await tester.ensureVisible(cellTap.first);
    await tester.tap(cellTap.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('雙向太歲入卦：'), findsOneWidget);
    expect(find.textContaining('雙向綜合契合度：'), findsOneWidget);
  });
}
