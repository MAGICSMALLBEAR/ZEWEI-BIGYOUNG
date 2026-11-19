import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/chart_import.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/organizer.dart';
import 'package:ziwei/research_library_ui.dart';
import 'package:ziwei/research_tools.dart';
import 'package:ziwei/research_ui.dart';

void main() {
  final fixture = jsonDecode(
          File('../app/fixtures/research_features.json').readAsStringSync())
      as Map<String, dynamic>;
  LibraryData data() => LibraryData.fromJson(fixture);

  test('CSV 引號、換行、固定時差、未知時辰及重新確認', () {
    final rows = ChartImport.preview('\uFEFF${fixture['csv']}', [],
        (p) => p == '台北' ? (id: p, name: p) : null);
    expect(rows.map((e) => e.line), [2, 4, 5, 6, 7]);
    expect(rows.first.record!['name'], '甲,乙');
    expect(rows.first.record!['notes'], '兩行\n引號"測試"');
    expect(rows.first.record!['time'], '07:05');
    expect(rows[1].record!['hourUnknown'], isTrue);
    expect(rows[1].record!['time'], '12:00');
    expect(rows[1].place, {
      'id': 'csv-place:330:77200000',
      'name': '自訂時區',
      'longitude': 77.2,
      'offsetMinutes': 330
    });
    expect(
        rows.skip(2).every((e) => e.record == null && e.error != null), isTrue);
    final local = data();
    ChartImport.apply(local, rows, {});
    expect(local.records.length, 5);
    expect(() => ChartImport.apply(local, rows, {}), throwsFormatException);
    expect(
        () => ChartImport.preview(
            '姓名,姓名,生日,性別\n甲,甲,1990-01-01,女', [], (_) => null),
        throwsFormatException);
    expect(() => ChartImport.preview('姓名,生日,性別\n"甲', [], (_) => null),
        throwsFormatException);
  });

  test('跨年時間軸與合併保留筆記、回驗和快照原始命盤', () {
    final local = data();
    final group = ChartImport.duplicates(local.records).single;
    expect(group.map((r) => r['id']), ['retain', 'duplicate']);
    final merged = ChartImport.mergeDuplicate(local, group.first, group.last);
    expect(merged.records.length, 2);
    expect(merged.records.first['notes'], '主檔筆記\n\n來源筆記');
    expect(merged.records.first['palaceNotes']['命宮'], '主宮位筆記\n\n來源宮位筆記');
    expect(merged.events.first['profile'], 'retain');
    expect(merged.events.last['profile'], '1990-07-12|男|');
    expect(merged.snapshots.single['profile'], 'retain');
    expect(merged.snapshots.single['input']['time'], '05:05');
    expect(merged.followups, local.followups);
    final older =
        LibraryData.fromJson({...merged.toJson(), 'events': local.events});
    expect(older.events.first['profile'], 'retain');
    final restored = Organizer.recover(merged.toJson(), 'records/duplicate');
    expect(restored['records'], hasLength(3));
    expect(restored['snapshots'][0]['profile'], 'retain');
    final timeline = ResearchTools.timeline(
        merged.toJson(), merged.records.first,
        palace: '官祿');
    expect(timeline.map((r) => r['title']), ['後續核對', '工作發展', '入職']);
    expect(timeline.last['dateLabel'], '2022 年農曆 5 月');
    expect(ResearchTools.reviewCounts(merged.snapshots, '模型')['test-model'],
        {'待驗證': 0, '應驗': 0, '部分應驗': 1, '未應驗': 0});
    expect(
        () => ChartImport.mergeDuplicate(
            local, {...group.first, 'notes': '已修改'}, group.last),
        throwsFormatException);
  });

  test('複習卡錯題排程與 App 備份合併保留新進度', () {
    final local = data(), incoming = data();
    const id = 'study-card:c1';
    final wrong = ResearchTools.reviewed(local.learning[id], false,
        now: DateTime(2026, 11, 18, 12));
    expect((wrong['due'], wrong['mistakes'], wrong['lastResult']),
        ('2026-11-19', 1, 'wrong'));
    final right =
        ResearchTools.reviewed(wrong, true, now: DateTime(2026, 11, 19, 12));
    final twice =
        ResearchTools.reviewed(right, true, now: DateTime(2026, 11, 20, 12));
    expect((twice['due'], twice['attempts'], twice['streak']),
        ('2026-11-23', 3, 2));
    incoming.learning[id] = twice;
    final merged = local.merge(LibraryData.parseBackup(incoming.backup()));
    expect(merged.learning[id]['due'], '2026-11-23');
    expect(merged.learning[id]['source'], '入門班 p71');

    // 編輯、封存、解除封存與自訂複習間隔
    final edited = ResearchTools.updateCard(twice,
        question: '化忌的化解原則？',
        due: '2026-12-01',
        customIntervals: const [2, 5, 12],
        archived: true,
        now: DateTime(2026, 11, 21, 12));
    expect(edited['archived'], isTrue);
    expect(edited['customIntervals'], [2, 5, 12]);
    final unarchived = ResearchTools.updateCard(edited,
        archived: false, now: DateTime(2026, 11, 22, 12));
    expect(unarchived.containsKey('archived'), isFalse);
    final customDue = ResearchTools.reviewed(unarchived, true,
        now: DateTime(2026, 11, 22, 12));
    expect(customDue['due'], '2026-12-04');

    // 整合報告章節範本與備份驗證
    final tpls = ResearchTools.upsertReportTemplate(const {}, {
      'name': '年度檢視',
      'mask': true,
      'summary': true,
      'sources': true,
      'notes': false,
      'topics': ['wealth', 'career'],
    });
    expect(tpls.single['topics'], ['career', 'wealth']);
    final tplLib = data();
    tplLib.settings['reportTemplates'] = tpls;
    final restored = LibraryData.parseBackup(tplLib.backup());
    expect(ResearchTools.reportTemplates(restored.settings).single['name'],
        '年度檢視');
  });

  testWidgets('整合報告預覽後匯出相同內容，預設遮蔽生辰與私人筆記', (tester) async {
    final local = data();
    var exported = '';
    await tester.pumpWidget(MaterialApp(
        home: IntegratedReportPage(
      library: () => local,
      topics: const {'career': '事業'},
      initialYear: 2026,
      supportsPdf: true,
      chartChapters: (_, __, summary, ___, ____) async => [if (summary) '命盤摘要'],
      export: (text, pdf) async => exported = text,
    )));
    await tester.scrollUntilVisible(find.text('生成預覽'), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('生成預覽'));
    await tester.pumpAndSettle();
    final preview =
        tester.widget<SelectableText>(find.byType(SelectableText)).data!;
    expect(preview, contains('命盤：某君'));
    expect(preview, isNot(contains('1990-07-12')));
    expect(preview, isNot(contains('主檔筆記')));
    await tester.tap(find.text('匯出 TXT'));
    await tester.pumpAndSettle();
    expect(exported, preview);
  });

  testWidgets('CSV 預覽只提交通過的列', (tester) async {
    final local = data();
    var saved = 0;
    await tester.pumpWidget(MaterialApp(
        home: ChartDataToolsPage(
      library: () => local,
      resolvePlace: (p) => (id: p, name: p),
      exportTemplate: () async {},
      saveCsv: (rows) async =>
          saved = rows.where((r) => r.record != null).length,
      merge: (_, __) async {},
    )));
    await tester.enterText(find.byType(TextField),
        'name,date,gender\n匯入,1999/1/2,女\n錯誤,2000-02-30,女');
    await tester.tap(find.text('逐列預覽'));
    await tester.pumpAndSettle();
    expect(find.text('可匯入 1 筆，略過 1 筆。'), findsOneWidget);
    expect(saved, 0);
    await tester.ensureVisible(find.text('確認匯入 1 筆'));
    await tester.tap(find.text('確認匯入 1 筆'));
    await tester.pumpAndSettle();
    expect(saved, 1);
  });
}
