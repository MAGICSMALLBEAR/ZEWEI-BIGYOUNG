import 'dart:convert';
import 'dart:io';

/// WebDAV 雲端同步與備份模組（純 dart:io 實作，跨 Windows / Android 無外部依賴）
class WebDavSync {
  /// 測試 WebDAV 伺服器連線
  static Future<(bool ok, String message)> testConnection({
    required String url,
    required String username,
    required String password,
  }) async {
    try {
      final uri = Uri.parse(url.trim());
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final request = await client.openUrl('PROPFIND', uri);
      
      _setAuthHeader(request, username, password);
      request.headers.set('Depth', '0');

      final response = await request.close();
      if (response.statusCode >= 200 && response.statusCode < 300 || response.statusCode == 207) {
        return (true, '連線成功！WebDAV 伺服器回應正常（${response.statusCode}）');
      } else if (response.statusCode == 401) {
        return (false, '認證失敗（401 Unauthorized）：請檢查使用者名稱或密碼。');
      } else {
        // 部分伺服器可能不允許 PROPFIND 根目錄，嘗試以 GET 或 HEAD 測試
        final getReq = await client.getUrl(uri);
        _setAuthHeader(getReq, username, password);
        final getResp = await getReq.close();
        if (getResp.statusCode >= 200 && getResp.statusCode < 400) {
          return (true, '連線成功！WebDAV 伺服器回應正常（${getResp.statusCode}）');
        }
        return (false, '伺服器回應狀態碼：${response.statusCode}');
      }
    } catch (e) {
      return (false, '連線失敗：$e');
    }
  }

  /// 上傳備份檔案至 WebDAV 伺服器
  static Future<(bool ok, String message)> uploadBackup({
    required String url,
    required String username,
    required String password,
    required String backupJson,
    String fileName = 'ziwei-backup.json',
  }) async {
    try {
      var targetUrl = url.trim();
      if (!targetUrl.endsWith('/')) {
        targetUrl += '/';
      }
      targetUrl += fileName;

      final uri = Uri.parse(targetUrl);
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final request = await client.putUrl(uri);

      _setAuthHeader(request, username, password);
      request.headers.contentType = ContentType('application', 'json', charset: 'utf-8');

      final bytes = utf8.encode(backupJson);
      request.contentLength = bytes.length;
      request.add(bytes);

      final response = await request.close();
      if (response.statusCode >= 200 && response.statusCode < 300 || response.statusCode == 201 || response.statusCode == 204) {
        return (true, '成功備份至雲端！檔案：$fileName');
      } else {
        return (false, '上傳失敗，狀態碼：${response.statusCode}');
      }
    } catch (e) {
      return (false, '上傳發生例外：$e');
    }
  }

  /// 從 WebDAV 伺服器下載備份檔案
  static Future<(String? data, String message)> downloadBackup({
    required String url,
    required String username,
    required String password,
    String fileName = 'ziwei-backup.json',
  }) async {
    try {
      var targetUrl = url.trim();
      if (!targetUrl.endsWith('/')) {
        targetUrl += '/';
      }
      targetUrl += fileName;

      final uri = Uri.parse(targetUrl);
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final request = await client.getUrl(uri);

      _setAuthHeader(request, username, password);

      final response = await request.close();
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        return (body, '下載成功');
      } else if (response.statusCode == 404) {
        return (null, '雲端尚未有任何備份檔案（404 Not Found）');
      } else {
        return (null, '下載失敗，狀態碼：${response.statusCode}');
      }
    } catch (e) {
      return (null, '下載發生例外：$e');
    }
  }

  static void _setAuthHeader(HttpClientRequest request, String username, String password) {
    if (username.isNotEmpty) {
      final auth = base64Encode(utf8.encode('$username:$password'));
      request.headers.set(HttpHeaders.authorizationHeader, 'Basic $auth');
    }
  }
}
