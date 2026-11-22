// Run only on a disposable Android emulator with the synthetic upgrade fixture.
// The host selects v038-import.xlsx in the native Documents picker.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ziwei/backup_crypto.dart';
import 'package:ziwei/credential_store.dart';
import 'package:ziwei/daily_service.dart';
import 'package:ziwei/device_services.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/library_repository.dart';
import 'package:ziwei/main.dart' as app;

Future<void> waitFor(WidgetTester tester, Finder finder,
    {Duration timeout = const Duration(seconds: 30)}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(finder, findsWidgets);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
      '0.37 upgrade, XLSX native picker, persistence, crypto, PDF and notifications',
      (tester) async {
    final directory = await getApplicationDocumentsDirectory();
    final repo = LibraryRepository(directory.path);
    final baseline = await repo.load();
    expect(baseline.records.any((r) => r['id'] == 'upgrade-baseline'), isTrue,
        reason:
            'Seed the disposable emulator with the 0.37 upgrade fixture first.');

    app.main();
    await waitFor(tester, find.text('財運'));
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    final dataTools = find.text('命盤資料管理');
    await tester.ensureVisible(dataTools);
    await tester.tap(dataTools);
    await tester.pumpAndSettle();
    await tester.tap(find.text('選擇 Excel (.xlsx)'));
    // Host adb automation now selects the real XLSX in Android DocumentsUI.
    // ignore: avoid_print
    print('V038_NATIVE_PICKER_READY');
    await waitFor(tester, find.textContaining('可匯入 1 筆'),
        timeout: const Duration(seconds: 100));
    final commit = find.text('確認匯入 1 筆');
    await tester.ensureVisible(commit);
    await tester.tap(commit);
    await tester.pumpAndSettle();
    expect(find.text('已匯入 1 筆命盤。'), findsOneWidget);

    final saved = await LibraryRepository(directory.path).load();
    expect(saved.records.any((r) => r['id'] == 'upgrade-baseline'), isTrue);
    expect(saved.records.any((r) => r['name'] == 'Android驗收範例'), isTrue);

    final secrets = PlatformCredentialStore();
    final previousSecrets = await secrets.read();
    await secrets.write({'v038-acceptance': 'synthetic-secret'});
    expect((await secrets.read())['v038-acceptance'], 'synthetic-secret');
    await secrets.write(previousSecrets);
    expect(await secrets.read(), previousSecrets);

    const password = 'v038-acceptance-password';
    final encrypted =
        await BackupCrypto.encryptBackupAsync(saved.backup(), password);
    expect(encrypted.contains('Android驗收範例'), isFalse);
    await expectLater(
        BackupCrypto.decryptBackupAsync(encrypted, 'wrong-password'),
        throwsA(isA<BackupCryptoException>()
            .having((e) => e.kind, 'kind', 'wrongPassword')));
    final plain = await BackupCrypto.decryptBackupAsync(encrypted, password);
    final restored = LibraryData.parseBackup(plain);
    expect(restored.records.length, saved.records.length);

    final external = (await getExternalStorageDirectory())!;
    await File('${external.path}/v038-encrypted.json').writeAsString(encrypted);
    final pdf = await DeviceServices.createPdf('0.38.0 Android 驗收報告\n【命盤與升級】\n'
        '${List.generate(160, (i) => '第 ${i + 1} 筆：繁體中文、紫微斗數與長文換頁；資料保存及測試出處。').join('\n')}');
    expect(pdf, isNotNull);
    final pdfFile = File(pdf!);
    expect(await pdfFile.length(), greaterThan(1000));
    expect(utf8.decode((await pdfFile.readAsBytes()).take(4).toList()), '%PDF');
    await pdfFile.copy('${external.path}/v038-report.pdf');

    final today = DateTime.now();
    final due = today.add(const Duration(minutes: 2));
    String date(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final notifications = await DailyService.saveFollowups(
      enabled: true,
      hour: due.hour,
      minute: due.minute,
      dates: [
        {
          'date': date(due),
          'count': 1,
          'title': '紫微斗數回驗提醒',
          'body': 'Android驗收：到期提醒'
        },
      ],
    );
    expect(notifications['enabled'], isTrue);
    expect(notifications['scheduled'], 1);
    expect(notifications['permission'], isTrue);
    expect(await DailyService.notifyFollowupNow(), isTrue);
    await File('${external.path}/v038-acceptance.json')
        .writeAsString(jsonEncode({
      'upgradePreserved': true,
      'xlsxNativeImport': true,
      'records': saved.records.length,
      'keystoreRoundtrip': true,
      'encryptedRoundtrip': true,
      'wrongPasswordRejected': true,
      'pdfBytes': await pdfFile.length(),
      'notifications': notifications,
      'alarmDue': due.toIso8601String(),
    }));
    // ignore: avoid_print
    print('V038_ACCEPTANCE_PASS');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
