// 合盤與關係擴充畫面：雙人看盤「飛入對方」、宮位飛入（正查／反查）、人物入盤（PWA 對應見 mobile/dom_test.mjs）
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/dual_chart_ui.dart';
import 'package:ziwei/group_synastry.dart';
import 'package:ziwei/group_synastry_ui.dart';
import 'package:ziwei/relation.dart';
import 'package:ziwei/relation_ui.dart';
import 'package:ziwei/similar_charts.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final a = zw.chartFromSolar(1958, 3, 12, 8, 20, '男');
  final b = zw.chartFromSolar(1953, 7, 3, 14, 10, '男');
  final records = <Map<String, dynamic>>[
    {'id': 'r1', 'name': '乙同學', 'date': '1992-03-01', 'time': '10:00', 'gender': '女', 'place': '', 'relationship': '配偶'},
    {'id': 'r2', 'name': '丙同學', 'date': '1985-11-03', 'time': '22:10', 'gender': '男', 'place': '', 'relationship': '同事'},
    {'id': 'r3', 'name': '丁同學', 'date': '1992-08-20', 'time': '06:30', 'gender': '女', 'place': ''},
  ];
  zw.Chart? chartOf(Map<String, dynamic> r) => chartFromRecord(r);
  String label(Map<String, dynamic> r) => r['name'] as String;

  testWidgets('雙人看盤：飛入對方標出落點與四化，生年按鈕，對調後跟著換邊', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: DualChartPage(
        left: DualSide('甲方', a),
        right: DualSide('乙方', b),
        records: records,
        chartOf: chartOf,
        settings: const {},
        initialYear: 2026,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dual-fly-summary')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dual-fly')));
    await tester.pumpAndSettle();
    expect(find.textContaining('點任一張盤的宮位'), findsOneWidget);

    final ming = a.mingIndex;
    await tester.tap(find.byKey(ValueKey('dual-cell-甲方-$ming')));
    await tester.pumpAndSettle();
    final r = crossFrom(a, b, palace: '命宮')!;
    expect(find.textContaining(crossSummary(r, 'A', 'B')), findsOneWidget);
    expect(find.byKey(ValueKey('dual-marks-乙方-${r.land}')), findsOneWidget, reason: '乙方盤標出地支落點');
    expect(find.byKey(ValueKey('dual-marks-甲方-$ming')), findsNothing, reason: '來源盤不畫標記');
    expect(find.textContaining('・大限'), findsOneWidget, reason: '流運時附上運限宮名');

    await tester.tap(find.byKey(const ValueKey('dual-taisui-1')));
    await tester.pumpAndSettle();
    final t = taisuiInto(b, a);
    expect(find.textContaining(crossSummary(t, 'B', 'A')), findsOneWidget);
    expect(find.byKey(ValueKey('dual-marks-甲方-${t.land}')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dual-swap')));
    await tester.pumpAndSettle();
    expect(find.textContaining(crossSummary(t, 'A', 'B')), findsOneWidget, reason: '對調後乙方在左邊（A）');
  });

  Future<void> pumpCross(WidgetTester tester, Map<String, dynamic> settings, List<Map<String, dynamic>> saved) async {
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: CrossFlyPage(
        me: RelMember('me', '甲方', a),
        records: records,
        chartOf: chartOf,
        settings: settings,
        initialYear: 2026,
        recordLabel: label,
        onSettings: saved.add,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('宮位飛入：記住的對象、依關係類型、換宮與層、反查', (tester) async {
    final saved = <Map<String, dynamic>>[];
    await pumpCross(tester, {'relationCrossTargets': ['r1', 'r2', 'gone']}, saved);
    expect(find.byKey(const ValueKey('cross-row-r1')), findsOneWidget);
    expect(find.byKey(const ValueKey('cross-row-r2')), findsOneWidget);
    expect(find.text('乙同學（伴侶）'), findsOneWidget, reason: '依紀錄的「關係」欄位');
    expect(find.text('丙同學（同事／下屬／客戶）'), findsOneWidget);
    final r1 = crossFrom(a, chartOf(records[0])!, palace: '命宮', type: 'partner')!;
    expect(find.textContaining(hitText(r1.hits[0])), findsWidgets);

    // 換成生年
    await tester.tap(find.byKey(const ValueKey('cross-palace')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('生年（太歲入卦）').last);
    await tester.pumpAndSettle();
    final t1 = taisuiInto(a, chartOf(records[0])!, type: 'partner');
    expect(find.textContaining('地支落對方${zw.pn(t1.landPalace)}'), findsWidgets);
    expect(find.byKey(const ValueKey('cross-layer')), findsNothing, reason: '生年沒有層');

    // 刪除對象會存檔
    await tester.tap(find.byKey(const ValueKey('cross-target-del-r2')));
    await tester.pumpAndSettle();
    expect(saved.last, {'relationCrossTargets': ['r1']});
    expect(find.byKey(const ValueKey('cross-row-r2')), findsNothing);

    // 加入對象：從命盤庫多選
    await tester.tap(find.byKey(const ValueKey('cross-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rel-pick-r3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rel-pick-done')));
    await tester.pumpAndSettle();
    expect(saved.last, {'relationCrossTargets': ['r1', 'r3']});

    // 反查
    await tester.tap(find.byKey(const ValueKey('cross-tab-back')));
    await tester.pumpAndSettle();
    final members = [
      RelMember('me', '甲方', a),
      for (final r in [records[0], records[2]]) RelMember(r['id'] as String, r['name'] as String, chartOf(r)!),
    ];
    final list = incoming(members, 'me', '命宮');
    if (list.isEmpty) {
      expect(find.text('沒有人的化星進入或沖這一宮。'), findsOneWidget);
    } else {
      expect(find.textContaining('${flySourceText(list.first.source)}：${hitText(list.first.hit)}'), findsWidgets);
    }
    await tester.tap(find.byKey(const ValueKey('back-hua-科')));
    await tester.pumpAndSettle();
    final withKe = incoming(members, 'me', '命宮', huas: const ['祿', '科', '忌']);
    expect(withKe.length, greaterThanOrEqualTo(list.length));
  });

  testWidgets('人物入盤：記住的人、點名字看細節、我在他們盤上', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final saved = <Map<String, dynamic>>[];
    await tester.pumpWidget(MaterialApp(
      home: PeopleBoardPage(
        center: DualSide('甲方', a),
        centerKey: 'me',
        records: records,
        chartOf: chartOf,
        settings: const {
          'relationPeople': {
            'me': ['r1', 'r2'],
            'other': ['r3']
          }
        },
        initialYear: 2026,
        recordLabel: label,
        onSettings: saved.add,
      ),
    ));
    await tester.pumpAndSettle();
    final p1 = taisuiInto(chartOf(records[0])!, a);
    expect(find.text('乙同學・${zw.pn(p1.landPalace)}'), findsOneWidget);
    expect(find.byKey(const ValueKey('people-chip-r2')), findsOneWidget);
    expect(find.byKey(const ValueKey('people-chip-r3')), findsNothing, reason: '別人的清單不混進來');
    expect(find.byKey(ValueKey('dual-marks-甲方-${p1.land}')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('people-chip-r1')));
    await tester.pumpAndSettle();
    expect(find.text(crossSummary(p1, '乙同學', '你')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('people-reverse')));
    await tester.pumpAndSettle();
    expect(find.text(crossSummary(taisuiInto(a, chartOf(records[1])!), '甲方', '丙同學')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('people-del-r2')));
    await tester.pumpAndSettle();
    expect(saved.last, {
      'relationPeople': {
        'me': ['r1'],
        'other': ['r3']
      }
    });
  });

  testWidgets('關係判讀卡：星系格、切換關係類型、互動依據、提醒、性格雷達', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? changed;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          RelationReportCard(me: a, other: b, otherLabel: '乙方', settings: const {}, year: 2026, onTypeChanged: (t) => changed = t),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    final r = relationReport(a, b, 'general', year: 2026);
    final sys = r['systems'] as Map;
    expect(find.textContaining('你 ${(sys['me'] as Map)['name']}'), findsOneWidget);
    expect(find.byKey(const ValueKey('rr-balance')), findsOneWidget);
    expect(find.text('${r['balance']}'), findsWidgets);
    expect(find.byKey(const ValueKey('rr-radar')), findsOneWidget);
    expect(find.textContaining('五條線'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('rr-type-business')));
    await tester.pumpAndSettle();
    expect(changed, 'business');
    expect(find.textContaining('五條線（你的財務體質）'), findsOneWidget);
    final rb = relationReport(a, b, 'business', year: 2026);
    expect(find.textContaining('緣分判斷：${(rb['affinity'] as Map)['pattern']}'), findsOneWidget);
    expect(find.textContaining('官非與小人提醒（${(rb['alerts'] as List).length}）'), findsOneWidget);

    // 點開「對方帶給你」看依據
    await tester.tap(find.byKey(const ValueKey('rr-toMe')));
    await tester.pumpAndSettle();
    final first = ((rb['toMe'] as Map)['sources'] as List).first as Map;
    expect(find.textContaining(flySourceText(FlySourceView.from(first['source'] as Map))), findsWidgets);
    expect(find.textContaining('底子'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('rr-type-partner')));
    await tester.pumpAndSettle();
    expect(find.textContaining('期待對照：你的夫妻宮'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('雙人看盤：關係判讀按鈕開啟判讀卡，關係類型依右邊紀錄', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final rec = records[0];
    await tester.pumpWidget(MaterialApp(
      home: DualChartPage(
        left: DualSide('甲方', a),
        right: DualSide('乙同學', chartOf(rec)!, record: rec),
        records: records,
        chartOf: chartOf,
        settings: const {},
        initialYear: 2026,
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dual-report')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('relation-report')), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(find.byKey(const ValueKey('rr-type-partner')));
    expect(chip.selected, isTrue, reason: '紀錄的關係是配偶');
  });

  testWidgets('多人祿忌流向圖與團隊組成、雙人時間軸與跳雙人看盤', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final members = [
      GroupMember(id: 'm1', label: '甲方', date: '1958-03-12', time: '08:20', gender: '男', chart: a),
      GroupMember(id: 'm2', label: '乙方', date: '1953-07-03', time: '14:10', gender: '男', chart: b),
      GroupMember(id: 'm3', label: '丙方', date: '1985-11-03', time: '22:10', gender: '男', chart: chartOf(records[1])!),
    ];
    await tester.pumpWidget(MaterialApp(
      home: GroupSynastryPage(savedRecords: records, initialMembers: members, initialYear: 2026),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('grp-tab-network')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('grp-net-graph')), findsOneWidget);
    expect(find.byKey(const ValueKey('grp-net-stats')), findsOneWidget);
    expect(find.byKey(const ValueKey('grp-net-team')), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      home: PairTimelinePage(
        left: DualSide('甲方', a),
        right: DualSide('乙方', b),
        records: records,
        chartOf: chartOf,
        settings: const {},
        initialYear: 2026,
        recordLabel: label,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pt-chart')), findsOneWidget);
    expect(find.byKey(const ValueKey('pt-selected')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pt-open-dual')));
    await tester.pumpAndSettle();
    expect(find.text('雙人看盤'), findsOneWidget);
    expect(find.textContaining('2026'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
