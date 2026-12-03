import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'backup_crypto.dart';
import 'network_request.dart';

/// 準備要送到 WebDAV 雲端的備份字串：啟用加密時以 AES-256-GCM 端對端加密。
Future<String> prepareWebDavPayload(String plainBackup,
    {required bool encrypt, required String encryptPassword}) async {
  if (!encrypt) return plainBackup;
  if (encryptPassword.length < BackupCrypto.minPasswordLength) {
    throw const FormatException('已勾選雲端端對端加密，請先輸入至少 ${BackupCrypto.minPasswordLength} 個字元的加密密碼');
  }
  return BackupCrypto.encryptBackupAsync(plainBackup, encryptPassword);
}

class RemoteBackup {
  const RemoteBackup({this.data, this.etag, this.modified});
  final String? data, etag, modified;
  bool get exists => data != null;
  bool get canReplace =>
      etag != null && etag!.startsWith('"') && etag!.endsWith('"');
}

class RemoteVersion {
  const RemoteVersion({
    required this.name,
    this.modified,
    this.sizeBytes,
    this.etag,
  });
  final String name;
  final String? modified;
  final int? sizeBytes;
  final String? etag;

  static final _snapshotRe =
      RegExp(r'^ziwei-backup\.(\d+)\.[0-9a-f]+\.json$');

  bool get isSnapshotVersion => _snapshotRe.hasMatch(name);

  DateTime? get timestamp {
    final m = _snapshotRe.firstMatch(name);
    if (m != null) {
      final us = int.tryParse(m.group(1)!);
      if (us != null && us > 1000000000000000) {
        return DateTime.fromMicrosecondsSinceEpoch(us, isUtc: true);
      }
    }
    if (modified != null && modified!.trim().isNotEmpty) {
      final iso = DateTime.tryParse(modified!.trim());
      if (iso != null) return iso.toUtc();
      try {
        return HttpDate.parse(modified!.trim()).toUtc();
      } catch (_) {}
    }
    return null;
  }

  String get sizeLabel {
    final b = sizeBytes;
    if (b == null || b < 0) return '未知大小';
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class SyncConflict implements Exception {
  SyncConflict(this.message);
  final String message;
  @override
  String toString() => message;
}

class UploadOutcome {
  const UploadOutcome(this.message, {required this.published});
  final String message;
  final bool published;
}

/// 每次操作使用獨立且有期限的連線；上傳不得無條件覆寫既有檔案。
class WebDavClient {
  WebDavClient(
      {required String url,
      required this.username,
      required this.password,
      this.allowLocalHttp = false,
      this.timeout = const Duration(seconds: 30),
      RequestCancellation? cancellation})
      : base = Uri.parse(url.trim()),
        cancellation = cancellation ?? RequestCancellation() {
    final host = base.host.toLowerCase();
    final ip = host.split('.').map(int.tryParse).toList();
    final privateIp = ip.length == 4 &&
        ip.every((n) => n != null && n >= 0 && n <= 255) &&
        (ip[0] == 10 ||
            ip[0] == 127 ||
            (ip[0] == 192 && ip[1] == 168) ||
            (ip[0] == 172 && ip[1]! >= 16 && ip[1]! <= 31));
    final local = host == 'localhost' || host == '::1' || privateIp;
    if (base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        (base.scheme != 'https' &&
            !(base.scheme == 'http' && allowLocalHttp && local))) {
      throw const FormatException(
          '請使用 HTTPS 網址；區網 HTTP 需勾選允許，且僅限私人 IP 或 localhost。');
    }
  }
  final Uri base;
  final String username, password;
  final bool allowLocalHttp;
  final Duration timeout;
  final RequestCancellation cancellation;
  Uri target(String fileName) {
    if (!RegExp(r'^[a-zA-Z0-9._-]+\.json$').hasMatch(fileName)) {
      throw const FormatException('備份檔名不正確');
    }
    final directory = base.path.endsWith('/') ? base.path : '${base.path}/';
    return base.replace(path: '$directory$fileName');
  }

  Future<NetworkResponse> _send(Uri uri,
          {String method = 'GET',
          String? body,
          Map<String, String> headers = const {}}) =>
      requestText(uri,
          method: method,
          body: body,
          timeout: timeout,
          cancellation: cancellation,
          headers: {
            if (username.isNotEmpty)
              'Authorization':
                  'Basic ${base64Encode(utf8.encode('$username:$password'))}',
            if (body != null) 'Content-Type': 'application/json; charset=utf-8',
            ...headers,
          });
  Future<String> testConnection() async {
    final response =
        await _send(base, method: 'PROPFIND', headers: {'Depth': '0'});
    if (response.status >= 200 && response.status < 300) return '連線成功';
    if (response.status == 401 || response.status == 403) {
      throw const FormatException('認證失敗，請檢查帳號與密碼');
    }
    final head = await _send(base, method: 'HEAD');
    if (head.status >= 200 && head.status < 300) return '連線成功（伺服器未提供目錄資訊）';
    throw FormatException('伺服器回應 ${response.status}');
  }

  Future<RemoteBackup> inspect({String fileName = 'ziwei-backup.json'}) async {
    final res = await _send(target(fileName));
    if (res.status == 404) return const RemoteBackup();
    if (res.status != 200) throw FormatException('下載失敗，狀態碼 ${res.status}');
    return RemoteBackup(data: res.body, etag: res.etag, modified: res.modified);
  }

  Future<void> _put(
      String name, String data, Map<String, String> conditions) async {
    final response = await _send(target(name),
        method: 'PUT', body: data, headers: conditions);
    if (response.status == 412 || response.status == 409) {
      throw SyncConflict('雲端版本已改變，請重新預覽再上傳。');
    }
    if (response.status < 200 || response.status >= 300) {
      throw FormatException('上傳失敗，狀態碼 ${response.status}');
    }
  }

  String _versionName() {
    final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    final random = Random.secure();
    final suffix = List.generate(
            12, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    return 'ziwei-backup.$stamp.$suffix.json';
  }

  /// 解析 WebDAV PROPFIND (Depth: 1) 的 XML 回應，挑出安全合法的 .json 備份與歷史版本。
  static List<RemoteVersion> parsePropfindXml(String xml) {
    final responses = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?response\b[^>]*>([\s\S]*?)</(?:[A-Za-z0-9_-]+:)?response>',
      caseSensitive: false,
    ).allMatches(xml);
    final byName = <String, RemoteVersion>{};
    String? tagText(String block, String tag) {
      final m = RegExp(
        '<([A-Za-z0-9_-]+:)?$tag\\b[^>]*>([\\s\\S]*?)</([A-Za-z0-9_-]+:)?$tag>',
        caseSensitive: false,
      ).firstMatch(block);
      if (m == null) return null;
      return m
          .group(2)!
          .replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&apos;', "'")
          .trim();
    }

    for (final match in responses) {
      final block = match.group(1)!;
      if (RegExp(r'<(?:[A-Za-z0-9_-]+:)?collection\b', caseSensitive: false)
          .hasMatch(block)) {
        continue;
      }
      final rawHref = tagText(block, 'href');
      if (rawHref == null || rawHref.isEmpty || rawHref.endsWith('/')) {
        continue;
      }
      String decoded;
      try {
        decoded = Uri.decodeComponent(Uri.parse(rawHref).path);
      } catch (_) {
        decoded = rawHref;
      }
      final segments = decoded.split('/').where((s) => s.isNotEmpty).toList();
      if (segments.isEmpty) continue;
      final name = segments.last;
      if (!RegExp(r'^[a-zA-Z0-9._-]+\.json$').hasMatch(name)) continue;
      final lenText = tagText(block, 'getcontentlength');
      final sizeBytes = lenText == null ? null : int.tryParse(lenText);
      final modified = tagText(block, 'getlastmodified');
      final etag = tagText(block, 'getetag');
      byName[name] = RemoteVersion(
        name: name,
        modified: modified,
        sizeBytes: sizeBytes,
        etag: etag,
      );
    }
    final list = byName.values.toList();
    list.sort((a, b) {
      final ta = a.timestamp, tb = b.timestamp;
      if (ta != null && tb != null) {
        final cmp = tb.compareTo(ta);
        if (cmp != 0) return cmp;
      } else if (ta != null || tb != null) {
        return ta != null ? -1 : 1;
      }
      return b.name.compareTo(a.name);
    });
    return list;
  }

  /// 列出雲端目錄內的備份與歷史版本檔（依時間由新到舊）。
  Future<List<RemoteVersion>> listVersions() async {
    const propfindBody = '<?xml version="1.0" encoding="utf-8"?>'
        '<d:propfind xmlns:d="DAV:">'
        '<d:prop>'
        '<d:getlastmodified/>'
        '<d:getcontentlength/>'
        '<d:getetag/>'
        '<d:resourcetype/>'
        '</d:prop>'
        '</d:propfind>';
    final response = await _send(
      base,
      method: 'PROPFIND',
      body: propfindBody,
      headers: {
        'Depth': '1',
        'Content-Type': 'application/xml; charset=utf-8',
      },
    );
    if (response.status == 401 || response.status == 403) {
      throw const FormatException('認證失敗，請檢查帳號與密碼');
    }
    if (response.status != 207 && response.status != 200) {
      throw FormatException(
          '此伺服器未支援目錄列表（狀態碼 ${response.status}），可手動輸入版本檔名下載。');
    }
    return parsePropfindXml(response.body);
  }

  /// 在選版還原前，將目前本機備份另存為一個獨立雲端版本檔（不覆寫主備份）。
  Future<String> saveLocalSnapshot(String backup) async {
    if (utf8.encode(backup).length > 20 * 1024 * 1024) {
      throw const FormatException('備份超過 20 MB 上限，請先透過本機匯出保留資料');
    }
    final version = _versionName();
    await _put(version, backup, {'If-None-Match': '*'});
    return version;
  }

  /// 先保留遠端舊版與本次新版，再以條件寫入發布；不支援 ETag 時只新增版本檔。
  Future<UploadOutcome> upload(String backup, RemoteBackup expected,
      {String fileName = 'ziwei-backup.json'}) async {
    if (utf8.encode(backup).length > 20 * 1024 * 1024) {
      throw const FormatException('備份超過 20 MB 上限，請先透過本機匯出保留資料');
    }
    if (expected.exists) {
      await _put(_versionName(), expected.data!, {'If-None-Match': '*'});
    }
    final version = _versionName();
    await _put(version, backup, {'If-None-Match': '*'});
    if (expected.exists && !expected.canReplace) {
      return UploadOutcome(
          '已保存版本檔：$version\n伺服器未提供安全覆寫所需的版本資訊，原檔保留。可在「遠端檔名」填入版本檔名下載。',
          published: false);
    }
    try {
      await _put(
          fileName,
          backup,
          expected.exists
              ? {'If-Match': expected.etag!}
              : {'If-None-Match': '*'});
    } on SyncConflict {
      throw SyncConflict('雲端版本已改變，未覆寫原檔。你的備份已保存在 $version；請重新預覽。');
    }
    return UploadOutcome('上傳成功，已保留可復原版本：$version', published: true);
  }
}
