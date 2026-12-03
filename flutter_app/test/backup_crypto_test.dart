import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/backup_crypto.dart';
import 'package:ziwei/library_data.dart';

void main() {
  String toHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  Uint8List fromHex(String hex) {
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  test('SHA-256 與 PBKDF2-HMAC-SHA256 符合 RFC 6070／標準向量（含超過 64 bytes 長密碼）', () {
    // SHA-256("abc")
    expect(toHex(BackupCrypto.sha256(Uint8List.fromList(utf8.encode('abc')))),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');

    final vectors = [
      ('password', 'salt', 1, '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b'),
      ('password', 'salt', 2, 'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43'),
      ('password', 'salt', 4096, 'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a'),
      ('passwordPASSWORDpassword', 'saltSALTsaltSALTsaltSALTsaltSALTsalt', 4096, '348c89dbcbd32b2f32d814b8116e84cf2b17347ebc1800181c4e2a1fb8dd53e1'),
      ('A' * 80, 'long-salt-123456', 2, 'ecda3eb673fdab40ed40fbaa6e3573ae1661e0ecfae2c5e1aae7b6e238fb4ceb'),
    ];
    for (final (pass, salt, iter, want) in vectors) {
      final dk = BackupCrypto.pbkdf2HmacSha256(
          Uint8List.fromList(utf8.encode(pass)),
          Uint8List.fromList(utf8.encode(salt)),
          iter,
          32);
      expect(toHex(dk), want, reason: 'PBKDF2 len=${pass.length} iter=$iter');
    }
  });

  test('AES-256-GCM 符合 NIST SP 800-38D Test Case 13–16 官方向量', () {
    final vectors = [
      ('TC13', '00' * 32, '00' * 12, '', '', '', '530f8afbc74536b9a963b4f1c4cb738b'),
      ('TC14', '00' * 32, '00' * 12, '00' * 16, '', 'cea7403d4d606b6e074ec5d3baf39d18', 'd0d1c8a799996bf0265b98b5d48ab919'),
      (
        'TC15',
        'feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308',
        'cafebabefacedbaddecaf888',
        'd9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255',
        '',
        '522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662898015ad',
        'b094dac5d93471bdec1a502270e3cc6c',
      ),
      (
        'TC16',
        'feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308',
        'cafebabefacedbaddecaf888',
        'd9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39',
        'feedfacedeadbeeffeedfacedeadbeefabaddad2',
        '522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662',
        '76fc6ece0f4e1768cddf8853bb2d551b',
      ),
    ];
    for (final (name, kHex, ivHex, ptHex, aadHex, wantCt, wantTag) in vectors) {
      final k = fromHex(kHex), iv = fromHex(ivHex), pt = fromHex(ptHex), aad = fromHex(aadHex);
      final sealed = BackupCrypto.aes256GcmEncrypt(k, iv, pt, aad);
      expect(toHex(sealed.ciphertext), wantCt, reason: '$name ct');
      expect(toHex(sealed.tag), wantTag, reason: '$name tag');
      final opened = BackupCrypto.aes256GcmDecrypt(k, iv, sealed.ciphertext, sealed.tag, aad);
      expect(opened, isNotNull, reason: '$name decrypt');
      expect(toHex(opened!), ptHex, reason: '$name pt');
      if (aad.isNotEmpty) {
        final badAad = Uint8List.fromList(aad)..[0] ^= 1;
        expect(BackupCrypto.aes256GcmDecrypt(k, iv, sealed.ciphertext, sealed.tag, badAad), isNull, reason: '$name bad aad');
      }
    }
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
        await BackupCrypto.encryptBackupAsync(lib.backup(), '繁中密碼#2026', iterations: 10000);
    expect(cipherText.contains('張三'), isFalse);
    expect(cipherText.contains('1988-05-20'), isFalse);
    final plain = await BackupCrypto.decryptBackupAsync(cipherText, '繁中密碼#2026');
    final restored = LibraryData.parseBackup(plain);
    expect(restored.records.single['name'], '張三');
  });

  test('拒絕錯誤密碼、竄改密文／標籤、損毀 JSON 與不支援版本', () {
    final enc = BackupCrypto.encryptBackup('{"ok":true}', 'Secret99',
        iterations: 10000);
    expect(
      () => BackupCrypto.encryptBackup('{}', '1234567'),
      throwsA(isA<BackupCryptoException>()
          .having((e) => e.kind, 'kind', 'invalidPassword')
          .having((e) => e.message, 'message', contains('至少 8 個字元'))),
    );
    // 預設加密使用 300,000 次迭代，且相容解密舊 4 字密碼與 100,000 次迭代密文
    final defEnc = BackupCrypto.encryptBackup('{"v":300}', 'ValidPass88');
    expect((jsonDecode(defEnc) as Map)['iterations'], 300000);
    expect(BackupCrypto.decryptBackup(defEnc, 'ValidPass88'), '{"v":300}');
    final legacyKey = BackupCrypto.pbkdf2HmacSha256(
        Uint8List.fromList(utf8.encode('abcd')),
        Uint8List.fromList(List.generate(16, (i) => i + 1)),
        100000,
        32);
    final legacySealed = BackupCrypto.aes256GcmEncrypt(
        legacyKey,
        Uint8List.fromList(List.generate(12, (i) => i + 21)),
        Uint8List.fromList(utf8.encode('{"legacy":true}')),
        Uint8List.fromList(utf8.encode('${BackupCrypto.format}:1')));
    final legacyJson = jsonEncode({
      'format': BackupCrypto.format,
      'schema': 1,
      'kdf': BackupCrypto.kdf,
      'iterations': 100000,
      'cipher': BackupCrypto.cipher,
      'salt': base64Encode(List.generate(16, (i) => i + 1)),
      'iv': base64Encode(List.generate(12, (i) => i + 21)),
      'ciphertext': base64Encode(legacySealed.ciphertext),
      'tag': base64Encode(legacySealed.tag),
    });
    expect(BackupCrypto.decryptBackup(legacyJson, 'abcd'), '{"legacy":true}');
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
