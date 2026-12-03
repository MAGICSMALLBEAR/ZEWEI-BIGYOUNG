// 開 App 自動檢查 WebDAV 雲端（N2）：只比對、不寫入；以本機假伺服器驗證
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/backup_crypto.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/webdav_auto_check.dart';

/// flutter_test 預設攔下所有 HTTP；這裡要連本機假伺服器（同 webdav_history_test）
class _RealHttpOverrides extends HttpOverrides {}

Map<String, dynamic> _rec(String id, String name) => LibraryData.record({
      'id': id,
      'name': name,
      'date': '1990-07-12',
      'time': '04:56',
      'gender': '男',
      'saved': true,
    });

void main() {
  late HttpServer server;
  final files = <String, String>{};
  final methods = <String>[];

  setUpAll(() => HttpOverrides.global = _RealHttpOverrides());
  tearDownAll(() => HttpOverrides.global = null);

  setUp(() async {
    files.clear();
    methods.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      methods.add(req.method);
      final name = req.uri.path.split('/').last;
      if (req.method == 'GET' && files.containsKey(name)) {
        req.response.statusCode = 200;
        req.response.headers.set('Last-Modified', 'Tue, 01 Dec 2026 04:00:00 GMT');
        req.response.write(files[name]);
      } else {
        req.response.statusCode = req.method == 'GET' ? 404 : 405;
      }
      await req.response.close().catchError((Object _) {});
    });
  });
  tearDown(() => server.close(force: true));

  LibraryData local({bool on = true, Map<String, dynamic>? baselines, String encryptPass = ''}) => LibraryData(
        settings: {
          'webdav': {
            'url': 'http://127.0.0.1:${server.port}/dav/',
            'user': 'u',
            'pass': 'p',
            'allowLocalHttp': true,
            'autoCheck': on,
            'encryptPass': encryptPass,
          },
          if (baselines != null) 'syncBaselines': baselines,
        },
        records: [_rec('a', '甲')],
      );

  String target() => 'http://127.0.0.1:${server.port}/dav/ziwei-backup.json|u';

  test('沒開啟或沒填網址時不連線', () async {
    files['ziwei-backup.json'] = LibraryData(records: [_rec('b', '乙')]).backup();
    expect(await webDavAutoCheck(local(on: false)), isNull);
    expect(webDavAutoCheckOn({'webdav': {'autoCheck': true, 'url': ' '}}), isFalse);
    expect(methods, isEmpty);
  });

  test('雲端沒有檔案時回傳 null；只用 GET，不上傳', () async {
    expect(await webDavAutoCheck(local()), isNull);
    expect(methods, ['GET']);
  });

  test('沒同步過：和本機比，雲端多一筆就提示 1 項', () async {
    files['ziwei-backup.json'] = LibraryData(records: [_rec('a', '甲'), _rec('b', '乙')]).backup();
    final r = (await webDavAutoCheck(local()))!;
    expect(r.firstSync, isTrue);
    expect(r.changes, 1);
    expect(r.modified, contains('2026'));
    expect(methods.every((m) => m == 'GET'), isTrue);
  });

  test('有上次同步基準：雲端和基準相同就是 0 項（本機自己的修改不算）', () async {
    final remote = LibraryData(records: [_rec('a', '甲')]);
    files['ziwei-backup.json'] = remote.backup();
    final base = {target(): remote.toJson()};
    final mine = local(baselines: base)..records.add(_rec('c', '本機新增'));
    final r = (await webDavAutoCheck(mine))!;
    expect(r.firstSync, isFalse);
    expect(r.changes, 0);

    // 另一台裝置上傳了新的一筆 → 雲端相對基準多 1 項
    files['ziwei-backup.json'] = LibraryData(records: [_rec('a', '甲'), _rec('d', '別台新增')]).backup();
    expect((await webDavAutoCheck(mine))!.changes, 1);
  });

  test('雲端已加密：有存密碼就解密比對，沒存密碼回傳說明', () async {
    final plain = LibraryData(records: [_rec('a', '甲'), _rec('b', '乙')]).backup();
    files['ziwei-backup.json'] = await BackupCrypto.encryptBackupAsync(plain, 'secret12');
    final noPass = (await webDavAutoCheck(local()))!;
    expect(noPass.note, contains('加密'));
    final withPass = (await webDavAutoCheck(local(encryptPass: 'secret12')))!;
    expect(withPass.note, isNull);
    expect(withPass.changes, 1);
    expect(jsonEncode(files.keys.toList()), '["ziwei-backup.json"]', reason: '自動檢查不寫入雲端');
  });
}
