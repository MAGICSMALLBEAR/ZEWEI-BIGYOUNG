import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/app_controllers.dart';
import 'package:ziwei/credential_store.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/library_repository.dart';
import 'package:ziwei/network_request.dart';
import 'package:ziwei/sync_plan.dart';
import 'package:ziwei/webdav_sync.dart';

Map<String, dynamic> row(String id, [String note = '']) => {
      'id': id,
      'date': '1990-07-12',
      'time': '04:56',
      'gender': '男',
      'notes': note
    };

class MemoryCredentials implements CredentialStore {
  Map<String, String> values = {};
  bool fail = false;
  @override
  Future<Map<String, String>> read() async => Map.from(values);
  @override
  Future<void> write(Map<String, String> data) async {
    if (fail) throw StateError('locked');
    values = Map.from(data);
  }
}

class RealHttp extends HttpOverrides {}

void main() {
  test('三方同步保留雙方新增，傳遞刪除，並逐筆解決修改／刪除衝突', () {
    final base = LibraryData(records: [row('a'), row('b')]);
    final local = LibraryData(records: [row('a', 'local'), row('c')]);
    final remote =
        LibraryData(records: [row('a'), row('b', 'remote'), row('d')]);
    final plan = SyncPlan(local, remote, base: base);
    expect(plan.conflicts.map((d) => d.key), ['records/b']);
    final result = plan.resolve({});
    expect(result.records.map((r) => r['id']).toSet(), {'a', 'c', 'd'});
    expect(result.records.first['notes'], 'local');
    expect(plan.resolve({'records/b'}).records.map((r) => r['id']).toSet(),
        {'a', 'b', 'c', 'd'});
    final deleted = SyncPlan(base, LibraryData(records: [row('a')]), base: base)
        .resolve({});
    expect(deleted.records.map((r) => r['id']), ['a']);
  });
  test('首次同步相同編號不同內容必須列衝突', () {
    final plan = SyncPlan(LibraryData(records: [row('a', 'local')]),
        LibraryData(records: [row('a', 'remote')]));
    expect(plan.conflicts.length, 1);
    expect(plan.resolve({'records/a'}).records.single['notes'], 'remote');
  });
  test('憑證遷移先驗證安全儲存，再清除主檔、上一份與舊設定／壞檔', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei-secret-test-');
    addTearDown(() => dir.delete(recursive: true));
    final data = LibraryData(records: [
      row('a')
    ], settings: {
      'gemini_api_key': 'api-secret',
      'webdav': {'pass': 'dav-secret'},
      'syncBaselines': {
        'target': {'records': []}
      }
    });
    await File('${dir.path}/library.json')
        .writeAsString(jsonEncode(data.toJson()));
    await File('${dir.path}/settings.json')
        .writeAsString(jsonEncode(data.settings));
    await File('${dir.path}/library.corrupt.1.json').writeAsString(
        '{"settings":{"gemini_api_key":"api-secret","webdav":{"pass":"dav-secret"}},broken');
    final secrets = MemoryCredentials();
    final repo = LibraryRepository(dir.path, credentials: secrets);
    final loaded = await repo.load();
    expect(loaded.settings['gemini_api_key'], 'api-secret');
    expect(secrets.values['webdav_pass'], 'dav-secret');
    await for (final file in dir.list()) {
      if (file is File) {
        final raw = await file.readAsString();
        expect(raw, isNot(contains('api-secret')));
        expect(raw, isNot(contains('dav-secret')));
      }
    }
    expect((await LibraryData.load(dir.path)).settings['syncBaselines'],
        isNotNull);
    expect(loaded.backup(), isNot(contains('syncBaselines')));
    loaded.settings.remove('gemini_api_key');
    (loaded.settings['webdav'] as Map).remove('pass');
    await repo.save(loaded);
    expect(secrets.values, isEmpty);
    final reopened =
        await LibraryRepository(dir.path, credentials: secrets).load();
    expect(reopened.settings['gemini_api_key'], isNull);
  });
  test('舊資料中明確清空的憑證不會從安全儲存重新帶回', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei-secret-clear-');
    addTearDown(() => dir.delete(recursive: true));
    final data = LibraryData(settings: {
      'gemini_api_key': '',
      'webdav': {'pass': ''}
    });
    await File('${dir.path}/library.json')
        .writeAsString(jsonEncode(data.toJson()));
    final secrets = MemoryCredentials()
      ..values = {'gemini_api_key': 'stale', 'webdav_pass': 'stale'};
    final restored =
        await LibraryRepository(dir.path, credentials: secrets).load();
    expect(secrets.values, isEmpty);
    expect(restored.settings['gemini_api_key'], isNull);
    expect((restored.settings['webdav'] as Map)['pass'] ?? '', isEmpty);
  });
  test('安全儲存失敗時不改寫舊資料，也禁止未載入就儲存', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei-secret-fail-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/library.json');
    final original = jsonEncode(LibraryData(
        records: [row('a')], settings: {'gemini_api_key': 'keep-me'}).toJson());
    await file.writeAsString(original);
    final secrets = MemoryCredentials()..fail = true;
    final repo = LibraryRepository(dir.path, credentials: secrets);
    await expectLater(repo.load(), throwsStateError);
    expect(await file.readAsString(), original);
    await expectLater(repo.save(LibraryData()), throwsStateError);
    expect(await file.readAsString(), original);
  });
  test('命盤庫寫入排隊、失敗不提交，後續仍可重試', () async {
    final writes = <String>[];
    var fail = true;
    final controller = LibraryController(
        read: () async => LibraryData(records: [row('old')]),
        write: (data) async {
          if (fail) throw StateError('full');
          await Future<void>.delayed(const Duration(milliseconds: 5));
          writes.add(data.records.single['id'] as String);
        });
    await expectLater(controller.save(LibraryData()), throwsStateError);
    await controller.load();
    await expectLater(
        controller.save(LibraryData(records: [row('lost')])), throwsStateError);
    expect(controller.data.records.single['id'], 'old');
    fail = false;
    await Future.wait([
      controller.save(LibraryData(records: [row('a')])),
      controller.save(LibraryData(records: [row('b')]))
    ]);
    expect(writes, ['a', 'b']);
    expect(controller.data.records.single['id'], 'b');
    controller.dispose();
  });
  test('排隊中的同步結果不覆蓋先完成的本機編輯', () async {
    final writes = <String>[];
    final controller = LibraryController(
      read: () async => LibraryData(records: [row('base')]),
      write: (library) async =>
          writes.add(library.records.single['id'] as String),
    );
    addTearDown(controller.dispose);
    await controller.load();
    final expectedRevision = canonical(controller.data.toJson());
    final edit = controller.save(LibraryData(records: [row('local-edit')]));
    final sync = controller.save(LibraryData(records: [row('remote-sync')]),
        expectedRevision: expectedRevision);
    await expectLater(sync, throwsStateError);
    await edit;
    expect(writes, ['local-edit']);
    expect(controller.data.records.single['id'], 'local-edit');
  });
  test('整體期限涵蓋標頭與本文，支援取消與本文大小限制', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        await request.drain<void>();
        if (request.uri.path == '/body') {
          request.response.contentLength = 5;
          request.response.add([65]);
          unawaited(request.response.flush().catchError((Object _) {}));
        } else if (request.uri.path == '/big') {
          request.response.write('x' * 100);
          unawaited(request.response.close().catchError((Object _) {}));
        }
      });
      Uri url(String path) => Uri.parse('http://127.0.0.1:${server.port}$path');
      await expectLater(
          requestText(url('/headers'),
              timeout: const Duration(milliseconds: 60)),
          throwsA(isA<TimeoutException>()));
      await expectLater(
          requestText(url('/body'), timeout: const Duration(milliseconds: 60)),
          throwsA(isA<TimeoutException>()));
      await expectLater(
          requestText(url('/big'), maxBytes: 10), throwsFormatException);
      final cancellation = RequestCancellation();
      final request = requestText(url('/headers'), cancellation: cancellation);
      cancellation.cancel();
      await expectLater(request, throwsA(isA<RequestCancelled>()));
    }, RealHttp());
  });
  test('WebDAV 條件寫入拒絕過期版本，無 ETag 時只另存版本檔', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final files = <String, String>{'/ziwei-backup.json': 'remote-v1'};
      var etag = '"1"';
      var exposeEtag = true;
      server.listen((request) async {
        final path = request.uri.path;
        if (request.method == 'GET') {
          await request.drain<void>();
          if (!files.containsKey(path)) {
            request.response.statusCode = 404;
          } else {
            if (exposeEtag) request.response.headers.set('ETag', etag);
            request.response.write(files[path]);
          }
        } else if (request.method == 'PUT') {
          final body = await utf8.decoder.bind(request).join();
          final match = request.headers.value('If-Match'),
              absent = request.headers.value('If-None-Match');
          if ((match != null && match != etag) ||
              (absent == '*' && files.containsKey(path))) {
            request.response.statusCode = 412;
          } else {
            files[path] = body;
            request.response.statusCode = 201;
            if (path == '/ziwei-backup.json') etag = '"updated"';
          }
        }
        await request.response.close();
      });
      final client = WebDavClient(
          url: 'http://127.0.0.1:${server.port}',
          username: 'u',
          password: 'p',
          allowLocalHttp: true);
      final expected = await client.inspect();
      files['/ziwei-backup.json'] = 'remote-v2';
      etag = '"2"';
      await expectLater(
          client.upload('local-v1', expected), throwsA(isA<SyncConflict>()));
      expect(files['/ziwei-backup.json'], 'remote-v2');
      expect(files.values, contains('local-v1'));
      expect(files.values, contains('remote-v1'));
      final current = await client.inspect();
      expect(
          (await client.upload('merged', current)).message, startsWith('上傳成功'));
      expect(files['/ziwei-backup.json'], 'merged');
      exposeEtag = false;
      final unversioned = await client.inspect();
      expect((await client.upload('fallback', unversioned)).message,
          contains('原檔保留'));
      expect(files['/ziwei-backup.json'], 'merged');
      expect(files.values, contains('fallback'));
      expect(
          () => WebDavClient(
              url: 'http://public.example',
              username: 'u',
              password: 'p',
              allowLocalHttp: true),
          throwsFormatException);
      expect(
          () => WebDavClient(
              url: 'http://127.0.0.1', username: 'u', password: 'p'),
          throwsFormatException);
    }, RealHttp());
  });
}
