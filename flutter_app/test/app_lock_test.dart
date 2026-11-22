import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/app_lock.dart';
import 'package:ziwei/app_lock_ui.dart';
import 'package:ziwei/credential_store.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/library_repository.dart';
import 'package:ziwei/main.dart';

class _MemCredentials implements CredentialStore {
  Map<String, String> values = {};
  @override
  Future<Map<String, String>> read() async => Map.from(values);
  @override
  Future<void> write(Map<String, String> next) async =>
      values = Map.from(next);
}

void main() {
  tearDown(() {
    BiometricService.resetDefaults();
    AppLockCrypto.useIsolate = true;
  });

  test('AppLockCrypto 驗證 PIN 長度、加鹽 PBKDF2 雜湊、常數時間比對與異常格式防呆', () {
    expect(AppLockCrypto.validatePin('123'), isNotNull);
    expect(AppLockCrypto.validatePin('1234567890123'), isNotNull);
    expect(AppLockCrypto.validatePin('2468'), isNull);

    final h1 = AppLockCrypto.hashPin('2468', iterations: 10000);
    final h2 = AppLockCrypto.hashPin('2468', iterations: 10000);
    expect(h1, isNot(h2)); // 每次隨機鹽不同
    expect(AppLockCrypto.isValidHash(h1), isTrue);
    expect(AppLockCrypto.verifyPin('2468', h1), isTrue);
    expect(AppLockCrypto.verifyPin('2469', h1), isFalse);
    expect(AppLockCrypto.verifyPin('2468', 'invalid-hash'), isFalse);
  });

  test('AppLockThrottle 連續錯誤 5 次後指數退避冷卻並可重置', () {
    final throttle = AppLockThrottle();
    final t0 = DateTime.utc(2026, 11, 20, 12, 0, 0);
    for (var i = 0; i < 4; i++) {
      expect(throttle.recordFailure(t0), Duration.zero);
      expect(throttle.isCoolingDown(t0), isFalse);
    }
    expect(throttle.recordFailure(t0), const Duration(seconds: 30));
    expect(throttle.isCoolingDown(t0.add(const Duration(seconds: 10))), isTrue);
    expect(throttle.isCoolingDown(t0.add(const Duration(seconds: 31))), isFalse);
    expect(throttle.recordFailure(t0.add(const Duration(seconds: 31))),
        const Duration(seconds: 60));
    throttle.reset();
    expect(throttle.failures, 0);
    expect(throttle.isCoolingDown(t0.add(const Duration(seconds: 35))), isFalse);
  });

  test('AppLockConfig.shouldRelock 依閒置秒數判斷背景重鎖', () {
    final hash = AppLockCrypto.hashPin('1357', iterations: 10000);
    final t0 = DateTime.utc(2026, 11, 20, 12, 0, 0);
    final immediate =
        AppLockConfig(enabled: true, timeoutSeconds: 0, pinHash: hash);
    expect(immediate.shouldRelock(t0, t0), isTrue);

    final oneMin =
        AppLockConfig(enabled: true, timeoutSeconds: 60, pinHash: hash);
    expect(oneMin.shouldRelock(t0, t0.add(const Duration(seconds: 59))), isFalse);
    expect(oneMin.shouldRelock(t0, t0.add(const Duration(seconds: 60))), isTrue);

    final disabled =
        AppLockConfig(enabled: false, timeoutSeconds: 0, pinHash: hash);
    expect(disabled.shouldRelock(t0, t0.add(const Duration(hours: 1))), isFalse);
  });

  test('pinHash 僅存安全憑證區不寫入 library.json，且 appLock 整組排除於可分享備份', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei-applock-');
    addTearDown(() => dir.delete(recursive: true));
    final creds = _MemCredentials();
    final repo = LibraryRepository(dir.path, credentials: creds);
    final data = await repo.load();
    final hash = AppLockCrypto.hashPin('9876', iterations: 10000);
    data.settings[LibraryData.appLockSetting] = AppLockConfig(
      enabled: true,
      biometric: true,
      timeoutSeconds: 300,
      pinHash: hash,
    ).toJson();
    await repo.save(data);

    // 憑證區有 pinHash，磁碟 JSON 與匯出備份都沒有
    expect(creds.values['app_lock_hash'], hash);
    final diskJson = await File('${dir.path}/library.json').readAsString();
    expect(diskJson.contains(hash), isFalse);
    expect(diskJson.contains('pinHash'), isFalse);
    final exported = data.backup();
    expect(exported.contains('appLock'), isFalse);
    expect(exported.contains(hash), isFalse);

    // 重載應自動由安全憑證區還原 pinHash
    final reloaded = await LibraryRepository(dir.path, credentials: creds).load();
    final cfg = AppLockConfig.fromSettings(reloaded.settings);
    expect(cfg.isConfigured, isTrue);
    expect(cfg.biometric, isTrue);
    expect(cfg.timeoutSeconds, 300);
    expect(AppLockCrypto.verifyPin('9876', cfg.pinHash), isTrue);
  });

  testWidgets('AppLockScreen 支援錯碼提示、正確 PIN 解鎖與生物辨識解鎖', (tester) async {
    AppLockCrypto.useIsolate = false;
    final hash = AppLockCrypto.hashPin('2580', iterations: 10000);
    var unlocked = false;
    BiometricService.isAvailable = () async => true;
    BiometricService.authenticate = ({String reason = ''}) async => false;

    await tester.pumpWidget(MaterialApp(
      home: AppLockScreen(
        config: AppLockConfig(enabled: true, biometric: true, pinHash: hash),
        onUnlocked: () => unlocked = true,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-lock-bio-btn')), findsOneWidget);
    await tester.enterText(
        find.byKey(const ValueKey('app-lock-pin-input')), '0000');
    await tester.tap(find.byKey(const ValueKey('app-lock-unlock-btn')));
    await tester.pumpAndSettle();
    expect(unlocked, isFalse);
    expect(find.byKey(const ValueKey('app-lock-error')), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('app-lock-pin-input')), '2580');
    await tester.tap(find.byKey(const ValueKey('app-lock-unlock-btn')));
    await tester.pumpAndSettle();
    expect(unlocked, isTrue);
  });

  testWidgets('ChartPage 啟用啟動鎖時先擋在鎖定頁，解鎖後才顯示命盤並可立即重鎖', (tester) async {
    rootBundle.clear();
    AppLockCrypto.useIsolate = false;
    BiometricService.isAvailable = () async => false;
    final hash = AppLockCrypto.hashPin('4321', iterations: 10000);
    final lib = LibraryData(settings: {
      'leapRuleVersion': 2,
      LibraryData.appLockSetting: AppLockConfig(
        enabled: true,
        biometric: false,
        timeoutSeconds: 60,
        pinHash: hash,
      ).toJson(),
    });

    await tester.pumpWidget(ZiweiApp(
      loadLibrary: () async => lib,
      saveLibrary: (_) async {},
    ));
    for (var i = 0; i < 20 && find.text('紫微斗數已鎖定').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }

    expect(find.text('紫微斗數已鎖定'), findsOneWidget);
    expect(find.byKey(const ValueKey('app-lock-now-btn')), findsNothing);

    await tester.enterText(
        find.byKey(const ValueKey('app-lock-pin-input')), '4321');
    await tester.tap(find.byKey(const ValueKey('app-lock-unlock-btn')));
    for (var i = 0;
        i < 20 && find.byKey(const ValueKey('app-lock-now-btn')).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }

    expect(find.text('紫微斗數已鎖定'), findsNothing);
    expect(find.byKey(const ValueKey('app-lock-now-btn')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('app-lock-now-btn')));
    await tester.pump();
    expect(find.text('紫微斗數已鎖定'), findsOneWidget);
  });
}
