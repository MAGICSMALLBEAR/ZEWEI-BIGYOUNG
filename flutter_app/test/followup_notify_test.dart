import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/daily_service.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/organizer_ui.dart';

void main() {
  test('FollowupSchedule.build 依到期日分組、略過過去與失效項目，且不含任何個資', () {
    final data = <String, dynamic>{
      'events': [
        {'id': 'e1', 'title': '張三轉職面試', 'year': 2026, 'palace': '官祿'},
        {'id': 'e2', 'title': '李四簽約', 'year': 2026, 'palace': '財帛'},
        {'id': 'e3', 'title': '過去事件', 'year': 2026, 'palace': '命宮'},
      ],
      'snapshots': [
        {'id': 's1', 'question': '王五私人問題', 'answer': '回答'},
      ],
      'followups': [
        {
          'id': 'events/e1',
          'section': 'events',
          'target': 'e1',
          'due': '2026-11-25',
          'state': 'open',
          'title': '張三轉職面試',
          'note': '機密備註',
        },
        {
          'id': 'events/e2',
          'section': 'events',
          'target': 'e2',
          'due': '2026-11-25',
          'state': 'open',
          'title': '李四簽約',
          'note': '',
        },
        {
          'id': 'events/e3',
          'section': 'events',
          'target': 'e3',
          'due': '2026-11-10',
          'state': 'open',
          'title': '過去事件',
          'note': '',
        },
        {
          'id': 'snapshots/s1',
          'section': 'snapshots',
          'target': 's1',
          'due': '2026-11-30',
          'state': 'open',
          'title': '王五私人問題',
          'note': '',
        },
        {
          'id': 'events/missing',
          'section': 'events',
          'target': 'missing',
          'due': '2026-12-01',
          'state': 'open',
          'title': '已刪事件',
          'note': '',
        },
      ],
    };
    final scheduled = FollowupSchedule.build(data, now: DateTime(2026, 11, 19));
    expect(scheduled.length, 2);
    expect(scheduled[0]['date'], '2026-11-25');
    expect(scheduled[0]['count'], 2);
    expect(scheduled[0]['title'], '紫微斗數回驗提醒');
    expect(scheduled[0]['body'], contains('2 筆'));
    expect(scheduled[1]['date'], '2026-11-30');
    expect(scheduled[1]['count'], 1);
    final raw = scheduled.toString();
    expect(raw, isNot(contains('張三')));
    expect(raw, isNot(contains('李四')));
    expect(raw, isNot(contains('王五')));
    expect(raw, isNot(contains('機密備註')));
  });

  testWidgets('FollowupsPage 原生推播開關與測試通知呼叫正確通道', (tester) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DailyService.channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'followupStatus' => {
            'enabled': false,
            'hour': 9,
            'minute': 0,
            'scheduled': 0,
            'nextDate': '',
            'permission': true,
          },
        'requestPermission' => true,
        'saveFollowups' => {
            'enabled': true,
            'hour': 9,
            'minute': 0,
            'scheduled': 1,
            'nextDate': '2099-12-31',
            'permission': true,
          },
        'notifyFollowupNow' => true,
        _ => null,
      };
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DailyService.channel, null));

    var lib = LibraryData(
      events: [
        {'id': 'e1', 'title': '未來事件', 'year': 2099, 'palace': '官祿'}
      ],
      followups: [
        {
          'id': 'events/e1',
          'section': 'events',
          'target': 'e1',
          'due': '2099-12-31',
          'state': 'open',
          'title': '未來事件',
          'note': '',
        }
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: FollowupsPage(
        library: () => lib,
        supportsNativePush: true,
        change: (fn) async {
          lib = fn(lib);
          return true;
        },
        onOpen: (_, __) async {},
        onSyncNativePush: () => DailyService.saveFollowups(
          enabled: (lib.settings['reviewNotify'] as Map?)?['enabled'] == true,
          hour: 9,
          minute: 0,
          dates: FollowupSchedule.build(lib.toJson()),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('到期日發送背景推播通知'));
    await tester.pumpAndSettle();
    expect(calls.any((c) => c.method == 'requestPermission'), isTrue);
    expect(calls.any((c) => c.method == 'saveFollowups'), isTrue);
    expect((lib.settings['reviewNotify'] as Map)['enabled'], isTrue);

    await tester.tap(find.text('送一則測試通知'));
    await tester.pumpAndSettle();
    expect(calls.any((c) => c.method == 'notifyFollowupNow'), isTrue);
    expect(find.textContaining('已送出測試通知'), findsOneWidget);
  });
}
