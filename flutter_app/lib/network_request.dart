import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class RequestCancelled implements Exception {
  @override
  String toString() => '已取消連線';
}

class RequestCancellation {
  final _cancelled = Completer<void>();
  bool get isCancelled => _cancelled.isCompleted;
  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }

  void check() {
    if (isCancelled) throw RequestCancelled();
  }

  Future<T> bind<T>(Future<T> operation) {
    check();
    return Future.any([
      operation,
      _cancelled.future.then<T>((_) => throw RequestCancelled())
    ]);
  }
}

class NetworkResponse {
  const NetworkResponse(this.status, this.body, this.etag, this.modified);
  final int status;
  final String body;
  final String? etag, modified;
}

/// 期限涵蓋 DNS、連線、上傳、標頭及本文；取消／逾時都會關閉底層連線。
Future<NetworkResponse> requestText(
  Uri uri, {
  String method = 'GET',
  Map<String, String> headers = const {},
  String? body,
  Duration timeout = const Duration(seconds: 30),
  int maxBytes = 20 * 1024 * 1024,
  RequestCancellation? cancellation,
}) async {
  cancellation?.check();
  final client = HttpClient()..connectionTimeout = timeout;
  Future<NetworkResponse> send() async {
    final request = await client.openUrl(method, uri);
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    if (body != null) {
      final bytes = utf8.encode(body);
      request.contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close();
    if (response.contentLength > maxBytes) {
      throw const FormatException('回應超過允許大小');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > maxBytes) {
        throw const FormatException('回應超過允許大小');
      }
      bytes.add(chunk);
    }
    return NetworkResponse(
        response.statusCode,
        utf8.decode(bytes.takeBytes()),
        response.headers.value(HttpHeaders.etagHeader),
        response.headers.value(HttpHeaders.lastModifiedHeader));
  }

  try {
    final operation = send().timeout(timeout,
        onTimeout: () => throw TimeoutException('連線逾時，請稍後重試', timeout));
    return await (cancellation?.bind(operation) ?? operation);
  } finally {
    client.close(force: true);
  }
}
