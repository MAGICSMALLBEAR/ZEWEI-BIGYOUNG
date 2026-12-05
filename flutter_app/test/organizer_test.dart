import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/app_controllers.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/organizer.dart';
import 'package:ziwei/organizer_ui.dart';
import 'package:ziwei/personal_data.dart';
import 'package:ziwei/sync_plan.dart';

const at = '2026-11-18T00:00:00.000Z';
const later = '2026-11-19T00:00:00.000Z';
LibraryData sample() => LibraryData.fromJson((jsonDecode(
        File('../app/fixtures/personal_features.json').readAsStringSync())
    as Map)['data'] as Map);
LibraryData deleted() {
  final before = sample(), next = PersonalData.copy(before);
  next.records.removeWhere((r) => r['id'] == 'a');
  return LibraryData.fromJson(
      Organizer.capture(before.toJson(), next.toJson(), at: at));
}

void main() {
  test('刪除、復原、永久清除保留關聯並防止舊備份復活', () {
    final before = sample(), d = deleted();
    expect(d.records.length, 1);
    expect(d.events, before.events);
    expect(d.snapshots, before.snapshots);
    final old = d.merge(before);
    expect(old.records.any((r) => r['id'] == 'a'), false);
    final restored = LibraryData.fromJson(
        Organizer.recover(d.toJson(), 'records/a', at: later));
    expect(restored.records.firstWhere((r) => r['id'] == 'a'),
        before.records.first);
    expect(restored.recovery.single['state'], 'restored');
    final purged = LibraryData.fromJson(
        Organizer.recover(d.toJson(), 'records/a', purge: true, at: later));
    expect(purged.recovery.single.containsKey('before'), false);
    expect(purged.merge(before).records.length, 1);
    expect(() => Organizer.recover(purged.toJson(), 'records/a'),
        throwsStateError);
  });
  test('分類復原只回復分類標籤，較新修改會停止整批復原', () {
    final before = sample(),
        after =
            PersonalData.batch(before, {'a'}, category: '研究', addTags: ['新']);
    final d = LibraryData.fromJson(
        Organizer.capture(before.toJson(), after.toJson(), at: at));
    final id = d.recovery.single['id'] as String;
    d.records.first['notes'] = '後來筆記';
    final r =
        LibraryData.fromJson(Organizer.recover(d.toJson(), id, at: later));
    expect(r.records.first['tags'], before.records.first['tags']);
    expect(r.records.first['notes'], '後來筆記');
    expect(
        Organizer.rows(Organizer.capture(d.toJson(), r.toJson()), 'recovery')
            .length,
        1);
    d.records.first['category'] = '較新';
    expect(() => Organizer.recover(d.toJson(), id), throwsStateError);
  });
  test('三方同步刪除與修改衝突可明確選擇保留遠端修改', () {
    final base = sample(), local = deleted(), remote = sample();
    remote.records.first['notes'] = '遠端修改';
    final plan = SyncPlan(local, remote, base: base);
    expect(plan.conflicts.any((d) => d.key == 'records/a'), true);
    final keep = plan.resolve({'records/a'});
    expect(keep.records.firstWhere((r) => r['id'] == 'a')['notes'], '遠端修改');
    expect(keep.recovery.single['state'], 'restored');
    expect(plan.resolve({}).records.any((r) => r['id'] == 'a'), false);
    expect(SyncPlan(local, base).resolve({}).records.any((r) => r['id'] == 'a'),
        false);
  });
  test('已儲存快照隔離舊介面直接修改，失敗回滾且可重試', () async {
    var stored = sample(), fail = false;
    final c = LibraryController(
        read: () async => stored,
        write: (d) async {
          if (fail) throw StateError('disk');
          stored = PersonalData.copy(d);
        });
    await c.load();
    c.data.records.removeWhere((r) => r['id'] == 'a');
    fail = true;
    await expectLater(c.save(c.data), throwsStateError);
    expect(c.data.records.length, 2);
    fail = false;
    await c.update((d) {
      d.records.removeWhere((r) => r['id'] == 'a');
      return d;
    });
    expect(c.data.recovery.single['before']['id'], 'a');
    expect(stored.recovery.length, 1);
    c.dispose();
  });
  test('統一搜尋涵蓋筆記事件教材，人物與多詞篩選不索引憑證', () {
    final d = sample();
    d.settings['gemini_api_key'] = 'never-index-key';
    d.learning['x'] = {'note': '測試學習記錄'};
    final items = Organizer.index(d.toJson(), materials: [
      {'title': '測試教材', 'text': '內容', 'source': '原文 p3'}
    ]);
    expect(Organizer.search(items, 'never-index-key'), isEmpty);
    expect(Organizer.search(items, '測試 學習', kind: '學習筆記').length, 1);
    expect(Organizer.search(items, '測試', profile: 'a'), isEmpty);
    expect(Organizer.search(items, '原文', kind: '教材').length, 1);
    expect(Organizer.index(deleted().toJson()).any((r) => r['profile'] == 'a'),
        false);
  });
  test('回驗到期、完成與人工應驗結果獨立，刪除復原後提醒恢復', () {
    final d = sample(), event = d.events.first;
    final value = Organizer.followup(
        d.toJson(), 'events', event['id'], {'due': '2026-11-18', 'note': '回頭看'},
        at: at);
    expect(Organizer.pending(value, day: '2026-11-17'), isEmpty);
    expect(Organizer.pending(value, day: '2026-11-18').length, 1);
    final ics = Organizer.followupIcs(Organizer.calendarTasks(value));
    expect(ics, contains('DTSTART;VALUE=DATE:20261118'));
    expect(ics, contains('TRIGGER;RELATED=START:PT9H0M'));
    expect(ics, isNot(contains('回頭看')));
    final moved = Organizer.followup(
        value, 'events', event['id'], {'due': '2026-12-31'},
        at: later);
    final movedIcs = Organizer.followupIcs(Organizer.calendarTasks(moved));
    expect(movedIcs, contains('DTEND;VALUE=DATE:20270101'));
    expect(
        movedIcs, contains(RegExp(r'UID:review-\w+@ziwei').stringMatch(ics)!));
    final done = Organizer.followup(
        value, 'events', event['id'], {'state': 'done'},
        at: later);
    expect(Organizer.pending(done, day: '2026-11-20'), isEmpty);
    expect(Organizer.calendarTasks(done), isEmpty);
    expect(done['events'], value['events']);
    final next = Organizer.copy(value);
    (next['events'] as List).removeWhere((e) => e['id'] == event['id']);
    final removed = Organizer.capture(value, next, at: at);
    expect(Organizer.calendarTasks(removed), isEmpty);
    expect(Organizer.pending(removed, day: '2026-11-18'), isEmpty);
    expect(
        Organizer.pending(
                Organizer.recover(removed, 'events/${event['id']}', at: later),
                day: '2026-11-18')
            .length,
        1);
    expect(Organizer.dateOK('2026-02-30'), false);
    expect(Organizer.dateOK('2028-02-29'), true);
  });
  test('PWA 備份可匯入並保留復原標記與回驗日期', () {
    final d = LibraryData.parseBackup(
        File('../app/fixtures/organizer_pwa_backup.json').readAsStringSync());
    expect(d.records.length, 1);
    expect(d.recovery.single['before']['id'], 'a');
    expect(d.followups.single['due'], '2026-11-18');
    final r = LibraryData.parseBackup(d.backup());
    expect(r.recovery, d.recovery);
    expect(r.followups, d.followups);
    expect(
        () => LibraryData.fromJson({
              ...d.toJson(),
              'recovery': [...d.recovery, ...d.recovery]
            }),
        throwsFormatException);
  });
  testWidgets('回收桶保存失敗保留項目，重試後可復原', (tester) async {
    var data = deleted(), fail = true;
    await tester.pumpWidget(MaterialApp(
        home: RecoveryPage(
            library: () => data,
            change: (change) async {
              if (fail) return false;
              data = change(PersonalData.copy(data));
              return true;
            })));
    await tester.tap(find.widgetWithText(FilledButton, '復原'));
    await tester.pumpAndSettle();
    expect(data.records.length, 1);
    expect(find.textContaining('未保存'), findsOneWidget);
    fail = false;
    await tester.tap(find.widgetWithText(FilledButton, '復原'));
    await tester.pumpAndSettle();
    expect(data.records.length, 2);
    expect(find.text('目前沒有可復原項目。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('搜尋結果能按類型篩選並回傳指定原始紀錄', (tester) async {
    final items = Organizer.index(sample().toJson(), materials: [
      {'title': '共同測試', 'text': '測試內容'}
    ]);
    await tester.pumpWidget(
        MaterialApp(home: UnifiedSearchPage(items: items, people: const {})));
    await tester.enterText(find.byType(TextField), '測試');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '教材'));
    await tester.pumpAndSettle();
    expect(find.text('共同測試'), findsOneWidget);
    expect(find.textContaining('找到 1 筆'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('跨資料搜尋能翻到第 101 筆後、換關鍵詞回第一頁', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: UnifiedSearchPage(
      items: List.generate(
          101,
          (i) => {
                'id': '$i',
                'kind': '教材',
                'title': '目錄篇 $i',
                'text': '通用正文',
                'profile': '',
                'person': '',
              }),
      people: const {},
    )));
    final field = find.byType(TextField);
    await tester.enterText(field, '目錄篇');
    await tester.pump();
    await tester.tap(find.text('下一頁'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一頁'));
    await tester.pumpAndSettle();
    expect(find.text('目錄篇 100'), findsOneWidget);
    await tester.enterText(field, '目錄篇 0');
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(ListTile), matching: find.text('目錄篇 0')), findsOneWidget);
  });

  testWidgets('安排回驗日期並完成待辦不改原 AI 回答', (tester) async {
    var data = sample();
    final snapshot = data.snapshots.first, answer = snapshot['answer'];
    await tester.pumpWidget(MaterialApp(
        home: FollowupsPage(
            library: () => data,
            change: (change) async {
              data = change(PersonalData.copy(data));
              return true;
            },
            onOpen: (_, __) async {},
            initialSection: 'snapshots',
            initialTarget: snapshot['id'])));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '2026-02-30');
    await tester.tap(find.text('保存待辦'));
    await tester.pumpAndSettle();
    expect(find.text('請輸入有效日期'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '2026-11-18');
    await tester.tap(find.text('保存待辦'));
    await tester.pumpAndSettle();
    expect(data.followups.single['due'], '2026-11-18');
    expect(data.snapshots.first['answer'], answer);
    await tester.ensureVisible(find.text('完成待辦'));
    await tester.tap(find.text('完成待辦'));
    await tester.pumpAndSettle();
    expect(data.followups.single['state'], 'done');
    expect(data.snapshots.first['answer'], answer);
    expect(tester.takeException(), isNull);
  });
  test('舊事件補穩定編號，改筆記不改編號', () {
    final d = sample().toJson();
    (d['events'] as List).first.remove('id');
    final normalized = LibraryData.fromJson(d);
    final id = normalized.events.first['id'];
    normalized.events.first['notes'] = '新筆記';
    expect(LibraryData.fromJson(normalized.toJson()).events.first['id'], id);
  });
  testWidgets('回驗保存失敗保留日期與筆記供重試', (tester) async {
    var data = sample(), fail = true;
    final snapshot = data.snapshots.first;
    await tester.pumpWidget(MaterialApp(
        home: FollowupsPage(
            library: () => data,
            change: (change) async {
              if (fail) return false;
              data = change(PersonalData.copy(data));
              return true;
            },
            onOpen: (_, __) async {},
            initialSection: 'snapshots',
            initialTarget: snapshot['id'])));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '2026-11-20');
    await tester.enterText(find.byType(TextFormField).at(1), '未存筆記');
    await tester.tap(find.text('保存待辦'));
    await tester.pumpAndSettle();
    expect(data.followups, isEmpty);
    await tester.ensureVisible(find.text('重試編輯（保留未存內容）'));
    await tester.tap(find.text('重試編輯（保留未存內容）'));
    await tester.pumpAndSettle();
    expect(find.text('未存筆記'), findsOneWidget);
    expect(find.text('2026-11-20'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('保存待辦'));
    await tester.pumpAndSettle();
    expect(data.followups.single['note'], '未存筆記');
    expect(tester.takeException(), isNull);
  });
}
