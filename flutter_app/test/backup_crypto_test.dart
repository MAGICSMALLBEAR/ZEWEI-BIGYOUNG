import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/backup_crypto.dart';
import 'package:ziwei/library_data.dart';

void main() {
  test('SHA-256 與 PBKDF2-HMAC-SHA256 符合 RFC / NIST 標準向量', () {
    // SHA-256("abc")
    final digest = BackupCrypto.sha256(Uint8List.fromList(utf8.encode('abc')));
    final hex = digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect(
        hex, 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');

    // RFC 6070 / OpenSSL PBKDF2-HMAC-SHA256("password", "salt", 1, 32)
    final dk = BackupCrypto.pbkdf2HmacSha256(
        Uint8List.fromList(utf8.encode('password')),
        Uint8List.fromList(utf8.encode('salt')),
        1,
        32);
    final dkHex = dk.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect(dkHex,
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
  });

  test('與 PWA / OpenSSL 固定向量逐位元一致，且支援完整備份往返', () async {
    final samplePlain = jsonEncode({
      'format': 'tw.dageng.ziwei.backup',
      'schema': 1,
      'data': {
        'records': [
          {'name': '測試繁中命盤', 'date': '1990-07-12'}
        ]
      },
    });
    final salt = Uint8List.fromList(List.generate(16, (i) => i + 1));
    final iv = Uint8List.fromList(List.generate(12, (i) => i + 21));
    final encrypted = BackupCrypto.encryptBackup(samplePlain, 'Pass1234!',
        iterations: 100000,
        salt: salt,
        iv: iv,
        now: DateTime.utc(2026, 11, 19));
    final env = jsonDecode(encrypted) as Map;
    expect(env['format'], BackupCrypto.format);
    expect(env['ciphertext'],
        'tIAvtCmuhw9weby1SS4wP/7RGxD5izrF4S2pJJx+3ZF2oLrZt19Ii6xEjB52OhPxtD23oHcTntSfwHdwTDpYnNVREM1iTSGzi7bCGSMFIQy1blb1jquNqiP0mmmDyVUmtuPF0//pdyzlUnzweMtQT9hY8DNL');
    expect(env['tag'], 'qp0phpv2pBjFmat3VVb5fA==');
    expect(BackupCrypto.isEncrypted(encrypted), isTrue);
    expect(BackupCrypto.isEncrypted(samplePlain), isFalse);
    expect(BackupCrypto.decryptBackup(encrypted, 'Pass1234!'), samplePlain);

    // 完整 LibraryData 非同步加密往返
    final lib = LibraryData(records: [
      LibraryData.record({
        'name': '張三',
        'date': '1988-05-20',
        'time': '14:30',
        'gender': '男',
        'category': '家人',
      }),
    ]);
    final cipherText =
        await BackupCrypto.encryptBackupAsync(lib.backup(), '繁中密碼#88', iterations: 10000);
    expect(cipherText.contains('張三'), isFalse);
    expect(cipherText.contains('1988-05-20'), isFalse);
    final plain = await BackupCrypto.decryptBackupAsync(cipherText, '繁中密碼#88');
    final restored = LibraryData.parseBackup(plain);
    expect(restored.records.single['name'], '張三');
  });

  test('拒絕錯誤密碼、竄改密文／標籤、損毀 JSON 與不支援版本', () {
    final enc = BackupCrypto.encryptBackup('{"ok":true}', 'Secret99',
        iterations: 10000);
    expect(
      () => BackupCrypto.encryptBackup('{}', '123'),
      throwsA(isA<BackupCryptoException>()
          .having((e) => e.kind, 'kind', 'invalidPassword')),
    );
    expect(
      () => BackupCrypto.decryptBackup(enc, 'WrongPass'),
      throwsA(isA<BackupCryptoException>()
          .having((e) => e.kind, 'kind', 'wrongPassword')),
    );

    final badCt = Map<String, dynamic>.from(jsonDecode(enc) as Map);
    final ctBytes = base64Decode(badCt['ciphertext'] as String);
    ctBytes[0] ^= 1;
    badCt['ciphertext'] = base64Encode(ctBytes);
    expect(
      () => BackupCrypto.decryptBackup(jsonEncode(badCt), 'Secret99'),
      throwsA(isA<BackupCryptoException>()
          .having((e) => e.kind, 'kind', 'wrongPassword')),
    );

    final badTag = Map<String, dynamic>.from(jsonDecode(enc) as Map);
    final tagBytes = base64Decode(badTag['tag'] as String);
    tagBytes[0] ^= 0x80;
    badTag['tag'] = base64Encode(tagBytes);
    expect(
      () => BackupCrypto.decryptBackup(jsonEncode(badTag), 'Secret99'),
      throwsA(isA<BackupCryptoException>()
          .having((e) => e.kind, 'kind', 'wrongPassword')),
    );

    expect(
      () => BackupCrypto.decryptBackup('{broken', 'Secret99'),
      throwsA(isA<BackupCryptoException>()
          .having((e) => e.kind, 'kind', 'corrupted')),
    );

    final badVer = Map<String, dynamic>.from(jsonDecode(enc) as Map);
    badVer['schema'] = 2;
    expect(
      () => BackupCrypto.decryptBackup(jsonEncode(badVer), 'Secret99'),
      throwsA(isA<BackupCryptoException>()
          .having((e) => e.kind, 'kind', 'unsupported')),
    );
  });
}
