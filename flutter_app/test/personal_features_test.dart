import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/ai_snapshots_ui.dart';
import 'package:ziwei/app_controllers.dart';
import 'package:ziwei/backup_status_ui.dart';
import 'package:ziwei/chart_comparison_tools.dart';
import 'package:ziwei/chart_comparison_tools_ui.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/personal_data.dart';
import 'package:ziwei/ziwei.dart' as zw;

Map<String, dynamic> get fixture => jsonDecode(
        File('../app/fixtures/personal_features.json').readAsStringSync())
    as Map<String, dynamic>;
LibraryData sample() => LibraryData.fromJson(fixture['data'] as Map);

void main() {
  test('備份計數包含修改、新增與刪除，排除密碼、狀態紀錄與儲存時間戳', () {
    var data = sample();
    data.settings['gemini_api_key'] = 'secret';
    data = PersonalData.markBackup(data, data, 'exported',
        now: DateTime.utc(2026, 11, 18));
    expect(PersonalData.status(data).changed, 0);
    data.records[0]['savedAt'] = '2026-12-01';
    data.settings['gemini_api_key'] = 'new-secret';
    expect(PersonalData.status(data).changed, 0);
    data.records[0]['notes'] = '修改';
    data.records.removeLast();
    data.records.add({...data.records.first, 'id': 'c'});
    expect(PersonalData.status(data).changed, 3);
    expect(PersonalData.status(data, now: DateTime.utc(2026, 11, 26)).overdue,
        true);
    expect(data.backup(), isNot(contains('backupState')));
    final restored = data.merge(sample());
    expect(restored.settings['backupState'], data.settings['backupState']);
    expect(
        PersonalData.status(PersonalData.markBackup(data, data, 'uploaded'))
            .changed,
        0);
  });
  test('批次操作只修改勾選筆數，子集匯出不帶出他人事件或筆記', () {
    final data = sample();
    final next = PersonalData.batch(data, {'a'},
        category: '讀書會', addTags: ['研究', '研究'], removeTags: ['家人']);
    expect(next.records.first['tags'], ['研究']);
    expect(next.records.first['category'], '讀書會');
    expect(next.records.last['category'], isNull);
    expect(data.records.first['tags'], ['家人']);
    final subset = PersonalData.subset(next, {'a'}, includeNotes: false);
    expect(subset.records.length, 1);
    expect(subset.events.single['id'], 'event-a');
    expect(subset.backup(), isNot(contains('乙的筆記')));
    expect(subset.records.single['notes'], isNull);
    expect(subset.snapshots, isEmpty);
    expect(PersonalData.status(next).changed, greaterThan(0));
  });
  test('快照完整備份與合併不依賴還原設定，拒絕損壞引用及回驗', () {
    final data = sample();
    final restored = LibraryData.parseBackup(data.backup());
    expect(restored.snapshots, data.snapshots);
    expect(LibraryData().merge(restored, restoreSettings: false).snapshots,
        data.snapshots);
    expect(data.merge(restored).snapshots.length, 1);
    final bad = PersonalData.copy(data);
    bad.snapshots.first['review'] = {
      'status': 'bad',
      'note': '',
      'eventIds': []
    };
    expect(() => LibraryData.parseBackup(bad.backup()), throwsFormatException);
    final pwa = File('../app/fixtures/personal_pwa_backup.json');
    expect(LibraryData.parseBackup(pwa.readAsStringSync()).snapshots,
        data.snapshots);
  });
  test('時間比較跨午夜且三個候選為相鄰不同行支', () {
    final clock = DateTime.utc(1990, 1, 1, 0, 5),
        corrected = DateTime.utc(1989, 12, 31, 23, 55);
    final values = boundaryClocks(clock, corrected);
    expect(
        values.map((d) => d.toIso8601String()).toList(), fixture['boundary']);
    final hours = values
        .map((d) => corrected.add(d.difference(clock)))
        .map((d) => ((d.hour + 1) ~/ 2) % 12)
        .toSet();
    expect(hours.length, 3);
    expect(values.first.year, 1989);
  });
  test('十六項門派比較與固定跨端基準一致，涵蓋飛化與運限', () {
    ChartView view(zw.School school) {
      final c = ChartController();
      final v = c.calculate(DateTime.utc(1990, 7, 12, 4, 56), '男', school, 1,
          year: 2026, month: 1, day: 5, hour: 3);
      c.dispose();
      return v;
    }

    final base = view(const zw.School());
    expect(compareCharts(base, base), isEmpty);
    for (final c in fixture['cases'] as List) {
      final rows = compareCharts(
          base,
          view(zw.School.fromJson(
              Map<String, dynamic>.from(c['school'] as Map))));
      expect([
        for (final r in rows)
          {
            'palace': r.palace,
            'field': r.field,
            'before': r.before,
            'after': r.after,
            if (r.index != null) 'index': r.index
          }
      ], c['differences'], reason: c['field'] as String);
    }
    expect(
        compareCharts(base, view(const zw.School(geng: '陽武陰同')))
            .any((d) => d.field == '宮干飛化'),
        true);
  });
  test('快速連續保存兩筆資料不會互相覆蓋', () async {
    final controller = LibraryController(
        read: () async => LibraryData(),
        write: (_) async =>
            Future<void>.delayed(const Duration(milliseconds: 5)));
    await controller.load();
    await Future.wait([
      for (final id in ['a', 'b'])
        controller.update((data) {
          data.snapshots.add({...sample().snapshots.first, 'id': id});
          return data;
        })
    ]);
    expect(controller.data.snapshots.map((s) => s['id']).toSet(), {'a', 'b'});
    controller.dispose();
  });
  testWidgets('備份狀態可切換提醒與呼叫完整備份', (tester) async {
    var tapped = false, enabled = true;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: BackupStatusCard(
                data: sample(),
                onBackup: () => tapped = true,
                onReminder: (v) => enabled = v))));
    await tester.tap(find.text('立即完整備份'));
    expect(tapped, true);
    await tester.tap(find.byType(Switch));
    expect(enabled, false);
  });
  test('快照使用保存時的排盤時間與設定重建，不依賴目前出生地', () {
    final snapshot = {
      ...sample().snapshots.single,
      'effectiveBirth': '1990-07-12T03:01:00.000Z'
    };
    final chart =
        snapshotChart(snapshot, fallbackBirth: DateTime.utc(2000, 1, 1));
    expect(chart.birthY, 1990);
    expect(chart.hour, 3);
    expect(chart.minute, 1);
    // 舊快照沒有 customSihua（0.72.0 新增），讀出時補預設空字串
    expect(chart.school.toJson(), {...(snapshot['school'] as Map), 'customSihua': ''});
    final invalid = sample();
    invalid.snapshots.single['effectiveBirth'] = 'not-a-date';
    expect(
        () => LibraryData.parseBackup(invalid.backup()), throwsFormatException);
  });
  testWidgets('交界比較先預覽，選定後才套用相鄰時辰', (tester) async {
    final clock = DateTime.utc(1990, 7, 12, 13, 45);
    final clocks = boundaryClocks(clock, clock);
    final candidates = <ComparisonCandidate>[];
    for (var i = 0; i < clocks.length; i++) {
      final engine = ChartController();
      final c = clocks[i];
      candidates.add(ComparisonCandidate(['前一時辰', '目前輸入', '後一時辰'][i],
          engine.calculate(c, '男', const zw.School(), 1), c, c));
      engine.dispose();
    }
    ComparisonCandidate? applied;
    await tester.pumpWidget(MaterialApp(
        home: BoundaryComparePage(
            candidates: candidates, onApply: (c) => applied = c)));
    await tester.tap(find.text('後一時辰'));
    await tester.pumpAndSettle();
    expect(applied, isNull);
    final button = find.text('套用此鐘錶時間');
    await tester.scrollUntilVisible(button, 500,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(button);
    expect(applied?.clock.hour, 15);
    expect(applied?.clock.minute, 1);
  });
  testWidgets('回驗寫入失敗保留輸入，可在原視窗重試', (tester) async {
    var data = sample();
    var allowSave = false;
    await tester.pumpWidget(MaterialApp(
        home: AiSnapshotsPage(
            library: () => data,
            save: (next) async {
              if (!allowSave) return false;
              data = next;
              return true;
            },
            onOpenEvents: (_) async {})));
    await tester.tap(find.text('工作如何調整？'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, '人工回驗筆記（原始回答保留）');
    await tester.ensureVisible(field);
    await tester.enterText(field, '不可遺失的回驗筆記');
    final button = find.text('保存回驗');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('回驗未保存，請重試'), findsOneWidget);
    expect((data.snapshots.single['review'] as Map)['note'], '');
    allowSave = true;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect((data.snapshots.single['review'] as Map)['note'], '不可遺失的回驗筆記');
    expect(tester.takeException(), isNull);
  });
  testWidgets('快照回驗保留原始答案並連結事件', (tester) async {
    var data = sample();
    await tester.pumpWidget(MaterialApp(
        home: AiSnapshotsPage(
            library: () => data,
            save: (next) async {
              data = next;
              return true;
            },
            onOpenEvents: (_) async {})));
    await tester.tap(find.text('工作如何調整？'));
    await tester.pumpAndSettle();
    final notes = find.widgetWithText(TextField, '人工回驗筆記（原始回答保留）');
    await tester.ensureVisible(notes);
    await tester.enterText(notes, '已與主管討論');
    final event = find.text('2026・新工作');
    await tester.ensureVisible(event);
    await tester.tap(event);
    final save = find.text('保存回驗');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(data.snapshots.single['answer'], '先累積經驗 [T1]');
    expect((data.snapshots.single['review'] as Map)['eventIds'], ['event-a']);
    expect((data.snapshots.single['review'] as Map)['note'], '已與主管討論');
    expect((data.snapshots.single['reviewHistory'] as List).length, 1);
  });
}
