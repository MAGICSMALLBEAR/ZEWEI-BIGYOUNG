import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ziwei/daily_reminder_ui.dart';
import 'package:ziwei/daily_service.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpDaily(WidgetTester tester, Map<String, dynamic> statusResult) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      DailyService.channel,
      (call) async => call.method == 'status' ? statusResult : null,
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(DailyService.channel, null),
    );

    const sampleInput = {'id': 'r1', 'name': '測試命盤', 'date': '1990-07-12', 'time': '04:56', 'gender': '男'};
    await tester.pumpWidget(
      MaterialApp(
        home: DailyReminderPage(
          settings: const {'input': sampleInput, 'notify': false, 'hour': 7, 'minute': 30},
          records: const [sampleInput],
          currentInput: sampleInput,
          chartOf: (inp) => zw.chartFromSolar(1990, 7, 12, 4, 56, '男'),
          onSave: (saved) async => statusResult,
          onShareIcs: (file, ics) async {},
          onOpenDay: (inp, day) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('iOS 小工具 App Group 已啟用時顯示診斷列', (tester) async {
    await pumpDaily(tester, {
      'widgetGroupReady': true,
      'widgetGroupId': 'group.tw.dageng.ziwei',
    });

    final w = find.byKey(const ValueKey('daily-ios-widget-status'));
    expect(w, findsOneWidget);
    expect(find.textContaining('共用群組已接通（group.tw.dageng.ziwei）'), findsOneWidget);
  });

  testWidgets('iOS 小工具 App Group 未就緒時提示免費 Apple ID 側載限制', (tester) async {
    await pumpDaily(tester, {
      'widgetGroupReady': false,
      'widgetGroupId': '',
    });

    final w = find.byKey(const ValueKey('daily-ios-widget-status'));
    expect(w, findsOneWidget);
    final msg = tester.widget<Text>(w).data ?? '';
    expect(msg, contains('共用群組尚未接通'));
    expect(msg, contains('免費 Apple ID 側載'));
  });
}
