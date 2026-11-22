/// App 啟動鎖核心邏輯（純 Dart，零外部套件）。
/// PIN 以 PBKDF2-HMAC-SHA256（100,000 次迭代 + 16 位元組隨機鹽）雜湊後存入平台安全憑證區，
/// 不落地至明文 library.json，也不隨完整備份匯出。
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'backup_crypto.dart';
import 'device_services.dart';

class AppLockConfig {
  const AppLockConfig({
    this.enabled = false,
    this.biometric = false,
    this.timeoutSeconds = 60,
    this.pinHash = '',
  });

  final bool enabled;
  final bool biometric;
  final int timeoutSeconds; // 0=立即、60=1分、300=5分、900=15分
  final String pinHash;

  static const validTimeouts = [0, 60, 300, 900];

  bool get isConfigured => enabled && AppLockCrypto.isValidHash(pinHash);

  factory AppLockConfig.fromSettings(Map<String, dynamic> settings) {
    final raw = settings['appLock'];
    if (raw is! Map) return const AppLockConfig();
    final t = raw['timeoutSeconds'];
    final timeout =
        t is int && validTimeouts.contains(t) ? t : 60;
    return AppLockConfig(
      enabled: raw['enabled'] == true,
      biometric: raw['biometric'] == true,
      timeoutSeconds: timeout,
      pinHash: raw['pinHash'] is String ? raw['pinHash'] as String : '',
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'biometric': biometric,
        'timeoutSeconds': timeoutSeconds,
        'pinHash': pinHash,
      };

  AppLockConfig copyWith({
    bool? enabled,
    bool? biometric,
    int? timeoutSeconds,
    String? pinHash,
  }) =>
      AppLockConfig(
        enabled: enabled ?? this.enabled,
        biometric: biometric ?? this.biometric,
        timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
        pinHash: pinHash ?? this.pinHash,
      );

  /// 判斷背景切回前景時是否已超過鎖定閒置時間。
  bool shouldRelock(DateTime? backgroundedAt, DateTime now) {
    if (!isConfigured || backgroundedAt == null) return false;
    if (timeoutSeconds <= 0) return true;
    return now.difference(backgroundedAt).inSeconds >= timeoutSeconds;
  }

  static String timeoutLabel(int seconds) => switch (seconds) {
        0 => '切換到背景立即鎖定',
        60 => '離開 1 分鐘後鎖定',
        300 => '離開 5 分鐘後鎖定',
        900 => '離開 15 分鐘後鎖定',
        _ => '離開 $seconds 秒後鎖定',
      };
}

class AppLockCrypto {
  static const scheme = 'pbkdf2-sha256';
  static const defaultIterations = 100000;
  static const minPinLength = 4;
  static const maxPinLength = 12;

  static String? validatePin(String pin) {
    if (pin.length < minPinLength) {
      return '請輸入至少 $minPinLength 個字元的啟動鎖密碼／PIN';
    }
    if (pin.length > maxPinLength) {
      return '密碼長度請勿超過 $maxPinLength 個字元';
    }
    return null;
  }

  static bool isValidHash(String raw) {
    final parts = raw.split(':');
    if (parts.length != 4 || parts[0] != scheme) return false;
    final iter = int.tryParse(parts[1]);
    if (iter == null || iter < 10000 || iter > 1000000) return false;
    try {
      final salt = base64Decode(parts[2]);
      final digest = base64Decode(parts[3]);
      return salt.length == 16 && digest.length == 32;
    } catch (_) {
      return false;
    }
  }

  static String hashPin(String pin,
      {int iterations = defaultIterations, Uint8List? salt}) {
    final err = validatePin(pin);
    if (err != null) throw FormatException(err);
    final actualSalt = salt ?? _randomBytes(16);
    if (actualSalt.length != 16) {
      throw const FormatException('雜湊鹽值長度不正確');
    }
    final digest = BackupCrypto.pbkdf2HmacSha256(
      Uint8List.fromList(utf8.encode(pin)),
      actualSalt,
      iterations,
      32,
    );
    return '$scheme:$iterations:${base64Encode(actualSalt)}:${base64Encode(digest)}';
  }

  static bool verifyPin(String pin, String storedHash) {
    if (pin.isEmpty || !isValidHash(storedHash)) return false;
    final parts = storedHash.split(':');
    final iter = int.parse(parts[1]);
    final salt = Uint8List.fromList(base64Decode(parts[2]));
    final expected = Uint8List.fromList(base64Decode(parts[3]));
    final actual = BackupCrypto.pbkdf2HmacSha256(
      Uint8List.fromList(utf8.encode(pin)),
      salt,
      iter,
      32,
    );
    var diff = 0;
    for (var i = 0; i < expected.length; i++) {
      diff |= expected[i] ^ actual[i];
    }
    return diff == 0;
  }

  /// 預設在背景 Isolate 執行 PBKDF2 避免卡住畫面；Widget 測試可改 false。
  static bool useIsolate = true;

  static Future<String> hashPinAsync(String pin,
          {int iterations = defaultIterations}) =>
      useIsolate
          ? Isolate.run(() => hashPin(pin, iterations: iterations))
          : Future<String>.value(hashPin(pin, iterations: iterations));

  static Future<bool> verifyPinAsync(String pin, String storedHash) =>
      useIsolate
          ? Isolate.run(() => verifyPin(pin, storedHash))
          : Future<bool>.value(verifyPin(pin, storedHash));

  static Uint8List _randomBytes(int length) {
    final r = Random.secure();
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = r.nextInt(256);
    }
    return out;
  }
}

/// 連續錯誤保護：連錯 5 次鎖 30 秒，之後每多錯 1 次加倍（上限 5 分鐘）。
class AppLockThrottle {
  int _failures = 0;
  DateTime? _lockedUntil;

  int get failures => _failures;

  Duration remaining(DateTime now) {
    final until = _lockedUntil;
    if (until == null || !until.isAfter(now)) return Duration.zero;
    return until.difference(now);
  }

  bool isCoolingDown(DateTime now) => remaining(now) > Duration.zero;

  Duration recordFailure(DateTime now) {
    _failures++;
    if (_failures < 5) return Duration.zero;
    final shift = (_failures - 5).clamp(0, 4);
    final seconds = (30 * (1 << shift)).clamp(30, 300);
    _lockedUntil = now.add(Duration(seconds: seconds));
    return Duration(seconds: seconds);
  }

  void reset() {
    _failures = 0;
    _lockedUntil = null;
  }
}

/// 可替換的生物辨識／系統驗證介面（便於單元與 Widget 測試注入 mock）。
class BiometricService {
  static Future<bool> Function() isAvailable =
      DeviceServices.biometricAvailable;
  static Future<bool> Function({String reason}) authenticate =
      DeviceServices.biometricAuth;

  static void resetDefaults() {
    isAvailable = DeviceServices.biometricAvailable;
    authenticate = DeviceServices.biometricAuth;
  }
}
