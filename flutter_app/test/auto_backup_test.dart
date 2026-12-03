import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/auto_backup.dart';
import 'package:ziwei/backup_crypto.dart';
import 'package:ziwei/credential_store.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/library_repository.dart';

class _MemCredentialStore implements CredentialStore {
  final Map<String, String> values = {};

  @override
  Future<Map<String, String>> read() async => Map<String, String>.from(values);

  @override
  Future<void> write(Map<String, String> next) async {
    values
      ..clear()
      ..addAll(next);
  }
}

void main() {
  Map<String, dynamic> sampleRec(String id, String name) => LibraryData.record({
        'id': id,
        'name': name,
        'date': '1990-07-12',
        'time': '08:00',
        'gender': '男',
      });

  test('shouldRun：7 天條件、資料有無、雜湊去重與密碼長度', () {
    final empty = LibraryData(settings: {
      LibraryData.autoBackupSetting: {'enabled': true, 'pass': 'ValidPass88'},
    });
    expect(AutoBackupManager.shouldRun(empty), isFalse, reason: '無使用者資料不建立');

    final data = LibraryData(
      records: [sampleRec('r1', '甲')],
      settings: {
        LibraryData.autoBackupSetting: {'enabled': true, 'pass': 'ValidPass88'},
      },
    );
    expect(AutoBackupManager.shouldRun(data), isTrue, reason: '首次啟用且有資料應執行');

    final hash = AutoBackupManager.contentHash(data);
    data.settings[LibraryData.autoBackupSetting] = {
      'enabled': true,
      'pass': 'ValidPass88',
      'lastAt': '2026-12-01T00:00:00Z',
      'lastHash': hash,
    };
    expect(
      AutoBackupManager.shouldRun(data, now: DateTime.utc(2026, 12, 10)),
      isFalse,
      reason: '資料未變動不重複建立',
    );

    data.records.add(sampleRec('r2', '乙'));
    expect(
      AutoBackupManager.shouldRun(data, now: DateTime.utc(2026, 12, 4)),
      isFalse,
      reason: '未滿 7 天不執行',
    );
    expect(
      AutoBackupManager.shouldRun(data, now: DateTime.utc(2026, 12, 9)),
      isTrue,
      reason: '滿 7 天且內容有變動應執行',
    );

    data.settings[LibraryData.autoBackupSetting]['pass'] = 'short';
    expect(
      AutoBackupManager.shouldRun(data, now: DateTime.utc(2026, 12, 9)),
      isFalse,
      reason: '密碼不足 8 字不執行',
    );
  });

  test('輪替保留最近 5 份、解密還原往返與路徑穿越防護', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei_auto_bak_');
    addTearDown(() => dir.delete(recursive: true));
    final mgr = AutoBackupManager(dir.path);

    for (var i = 1; i <= 7; i++) {
      final data = LibraryData(records: [sampleRec('r$i', '命例$i')]);
      await mgr.createSnapshot(
        data,
        'AutoPass#2026',
        now: DateTime.utc(2026, 12, i, 9, 0, 0),
        iterations: 10000,
      );
    }

    final list = await mgr.listSnapshots();
    expect(list.length, autoBackupMaxKeep);
    expect(list.first.fileName, startsWith('ziwei_auto_20261207_'));
    expect(list.last.fileName, startsWith('ziwei_auto_20261203_'));

    final raw = await mgr.readSnapshot(list.first.fileName);
    expect(BackupCrypto.isEncrypted(raw), isTrue);
    expect(raw.contains('命例7'), isFalse);
    final plain = await BackupCrypto.decryptBackupAsync(raw, 'AutoPass#2026');
    final restored = LibraryData.parseBackup(plain);
    expect(restored.records.single['name'], '命例7');

    await mgr.deleteSnapshot(list.first.fileName);
    expect((await mgr.listSnapshots()).length, 4);

    await expectLater(
      mgr.readSnapshot('../library.json'),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      mgr.deleteSnapshot('..\\secret.txt'),
      throwsA(isA<FormatException>()),
    );
  });

  test('密碼僅存在 CredentialStore，不寫入明文磁碟檔或備份 JSON', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei_auto_cred_');
    addTearDown(() => dir.delete(recursive: true));
    final creds = _MemCredentialStore();
    final repo = LibraryRepository(dir.path, credentials: creds);
    await repo.load();

    final data = LibraryData(
      records: [sampleRec('r1', '測試')],
      settings: {
        LibraryData.autoBackupSetting: {
          'enabled': true,
          'pass': 'VaultSecret#99',
          'lastCount': 1,
        },
      },
    );
    expect(data.backup().contains('VaultSecret#99'), isFalse);
    expect(data.backup().contains('autoBackup'), isFalse);
    await repo.save(data);

    final onDisk = await File('${dir.path}/library.json').readAsString();
    expect(onDisk.contains('VaultSecret#99'), isFalse);
    final diskJson = jsonDecode(onDisk) as Map;
    expect((diskJson['settings'] as Map)['autoBackup']['enabled'], isTrue);
    expect((diskJson['settings'] as Map)['autoBackup']['pass'], isNull);
    expect(creds.values['auto_backup_pass'], 'VaultSecret#99');

    final reloaded = await LibraryRepository(dir.path, credentials: creds).load();
    expect(
      (reloaded.settings[LibraryData.autoBackupSetting] as Map)['pass'],
      'VaultSecret#99',
    );
  });
}
