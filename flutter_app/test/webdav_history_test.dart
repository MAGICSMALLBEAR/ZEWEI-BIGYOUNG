import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/backup_crypto.dart';
import 'package:ziwei/credential_store.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/library_repository.dart';
import 'package:ziwei/sync_plan.dart';
import 'package:ziwei/webdav_sync.dart';

class _RealHttpOverrides extends HttpOverrides {}

class _MemCredentials implements CredentialStore {
  Map<String, String> values = {};
  @override
  Future<Map<String, String>> read() async => Map.from(values);
  @override
  Future<void> write(Map<String, String> next) async =>
      values = Map.from(next);
}

void main() {
  test('parsePropfindXml 解析不同命名空間並過濾目錄與非 JSON，依時間由新到舊排序', () {
    const xml = '''<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:">
  <D:response>
    <D:href>/dav/ziwei/</D:href>
    <D:propstat><D:prop><D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/dav/ziwei/notes.txt</D:href>
    <D:propstat><D:prop><D:getcontentlength>120</D:getcontentlength></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/dav/ziwei/ziwei-backup.1700000000000000.aaaa1111bbbb2222cccc3333.json</D:href>
    <D:propstat><D:prop>
      <D:getlastmodified>Tue, 14 Nov 2023 22:13:20 GMT</D:getlastmodified>
      <D:getcontentlength>2048</D:getcontentlength>
      <D:getetag>"v1"</D:getetag>
    </D:prop></D:propstat>
  </D:response>
  <d:response xmlns:d="DAV:">
    <d:href>/dav/ziwei/ziwei-backup.1763510400000000.111122223333444455556666.json</d:href>
    <d:propstat><d:prop>
      <d:getlastmodified>Wed, 19 Nov 2025 00:00:00 GMT</d:getlastmodified>
      <d:getcontentlength>51200</d:getcontentlength>
      <d:getetag>"v2"</d:getetag>
    </d:prop></d:propstat>
  </d:response>
  <response>
    <href>/dav/ziwei/ziwei-backup.json</href>
    <propstat><prop>
      <getlastmodified>Thu, 19 Nov 2026 04:00:00 GMT</getlastmodified>
      <getcontentlength>65536</getcontentlength>
      <getetag>"v3"</getetag>
    </prop></propstat>
  </response>
</D:multistatus>''';
    final versions = WebDavClient.parsePropfindXml(xml);
    expect(versions.map((v) => v.name).toList(), [
      'ziwei-backup.json',
      'ziwei-backup.1763510400000000.111122223333444455556666.json',
      'ziwei-backup.1700000000000000.aaaa1111bbbb2222cccc3333.json',
    ]);
    expect(versions[0].isSnapshotVersion, isFalse);
    expect(versions[0].sizeLabel, '64.0 KB');
    expect(versions[1].isSnapshotVersion, isTrue);
    expect(versions[1].sizeLabel, '50.0 KB');
    expect(versions[2].sizeBytes, 2048);
  });

  test('本機假 WebDAV 支援 listVersions、選版差異下載、還原前留存現況與 405 降級提示', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final files = <String, String>{};
      var allowPropfind = true;
      final oldLib = LibraryData(records: [
        LibraryData.record({
          'id': 'rec-1',
          'name': '舊版命盤',
          'date': '1990-07-12',
          'time': '08:30',
          'gender': '男',
          'category': '自己',
        }),
      ]);
      final newLib = LibraryData(records: [
        LibraryData.record({
          'id': 'rec-1',
          'name': '新版命盤',
          'date': '1990-07-12',
          'time': '08:30',
          'gender': '男',
          'category': '自己',
        }),
        LibraryData.record({
          'id': 'rec-2',
          'name': '本機新增',
          'date': '1995-03-04',
          'time': '12:00',
          'gender': '女',
          'category': '家人',
        }),
      ]);
      const oldName =
          'ziwei-backup.1763000000000000.abcdef0123456789abcdef01.json';
      files[oldName] = oldLib.backup();
      files['ziwei-backup.json'] = newLib.backup();

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        final path = req.uri.path;
        if (req.method == 'PROPFIND') {
          if (!allowPropfind) {
            req.response.statusCode = 405;
            await req.response.close().catchError((Object _) {});
            return;
          }
          final items = files.entries.map((e) {
            final len = utf8.encode(e.value).length;
            return '<d:response><d:href>/dav/${e.key}</d:href><d:propstat><d:prop>'
                '<d:getlastmodified>Thu, 19 Nov 2026 04:00:00 GMT</d:getlastmodified>'
                '<d:getcontentlength>$len</d:getcontentlength>'
                '</d:prop></d:propstat></d:response>';
          }).join();
          req.response.statusCode = 207;
          req.response.write(
              '<?xml version="1.0" encoding="utf-8"?><d:multistatus xmlns:d="DAV:">$items</d:multistatus>');
          await req.response.close().catchError((Object _) {});
          return;
        }
        final name = path.split('/').last;
        if (req.method == 'GET') {
          if (!files.containsKey(name)) {
            req.response.statusCode = 404;
          } else {
            req.response.statusCode = 200;
            req.response.write(files[name]);
          }
          await req.response.close().catchError((Object _) {});
          return;
        }
        if (req.method == 'PUT') {
          final body = await utf8.decoder.bind(req).join();
          files[name] = body;
          req.response.statusCode = 201;
          await req.response.close().catchError((Object _) {});
          return;
        }
        req.response.statusCode = 405;
        await req.response.close().catchError((Object _) {});
      });

      final client = WebDavClient(
        url: 'http://127.0.0.1:${server.port}/dav/',
        username: 'u',
        password: 'p',
        allowLocalHttp: true,
      );

      final versions = await client.listVersions();
      expect(versions.length, 2);
      expect(versions.any((v) => v.name == oldName), isTrue);

      // 選舊版下載並比對差異
      final picked = await client.inspect(fileName: oldName);
      expect(picked.exists, isTrue);
      final remoteOld = LibraryData.parseBackup(picked.data!);
      final plan = SyncPlan(newLib, remoteOld);
      expect(plan.differences.length, 2);
      expect(plan.conflicts.length, 1);

      // 還原前先留存目前本機現況到雲端新版本檔（不可覆寫主備份）
      final savedCopy = await client.saveLocalSnapshot(newLib.backup());
      expect(savedCopy.startsWith('ziwei-backup.'), isTrue);
      expect(files.containsKey(savedCopy), isTrue);
      expect(LibraryData.parseBackup(files[savedCopy]!).records.length, 2);

      // 伺服器不支援 PROPFIND 目錄列表時回傳清楚提示
      allowPropfind = false;
      await expectLater(
        client.listVersions(),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('未支援目錄列表'))),
      );
    }, _RealHttpOverrides());
  });

  test('WebDAV 端對端加密：上傳主檔與歷史快照皆為密文，且 encryptPass 只進安全憑證區不寫入磁碟與備份', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei-dav-enc-');
    addTearDown(() => dir.delete(recursive: true));
    final creds = _MemCredentials();
    final repo = LibraryRepository(dir.path, credentials: creds);
    final loaded = await repo.load();
    loaded.records.add(LibraryData.record({
      'id': 'rec-secret',
      'name': '機密命主王小明',
      'date': '1991-05-06',
      'time': '09:15',
      'gender': '男',
      'notes': '絕不可明文外洩的私人筆記',
    }));
    loaded.settings['webdav'] = {
      'url': 'https://dav.example.com/',
      'user': 'alice',
      'pass': 'dav-app-pass',
      'encrypt': true,
      'encryptPass': 'e2ee-secret-999',
    };
    await repo.save(loaded);

    // 憑證區應保存 encryptPass；磁碟 library.json 與匯出備份絕不可出現密碼明文
    expect(creds.values['webdav_encrypt_pass'], 'e2ee-secret-999');
    final diskJson = await File('${dir.path}/library.json').readAsString();
    expect(diskJson.contains('e2ee-secret-999'), isFalse);
    expect(diskJson.contains('dav-app-pass'), isFalse);
    final exported = loaded.backup();
    expect(exported.contains('e2ee-secret-999'), isFalse);
    expect(exported.contains('dav-app-pass'), isFalse);

    // 重新載入應自動由安全憑證區帶回 encryptPass
    final reloaded = await LibraryRepository(dir.path, credentials: creds).load();
    expect((reloaded.settings['webdav'] as Map)['encrypt'], isTrue);
    expect((reloaded.settings['webdav'] as Map)['encryptPass'], 'e2ee-secret-999');

    // 密碼不足 4 字元應拒絕加密上傳
    await expectLater(
      prepareWebDavPayload(exported, encrypt: true, encryptPassword: '123'),
      throwsA(isA<FormatException>()),
    );

    // 啟用端對端加密後，上傳 payload 不含命主姓名或筆記，且可正確解密還原
    final encPayload = await prepareWebDavPayload(
      exported,
      encrypt: true,
      encryptPassword: 'e2ee-secret-999',
    );
    expect(BackupCrypto.isEncrypted(encPayload), isTrue);
    expect(encPayload.contains('機密命主王小明'), isFalse);
    expect(encPayload.contains('絕不可明文外洩'), isFalse);
    final decrypted =
        await BackupCrypto.decryptBackupAsync(encPayload, 'e2ee-secret-999');
    final parsed = LibraryData.parseBackup(decrypted);
    expect(parsed.records.single['name'], '機密命主王小明');
    expect(parsed.records.single['notes'], '絕不可明文外洩的私人筆記');
  });
}
