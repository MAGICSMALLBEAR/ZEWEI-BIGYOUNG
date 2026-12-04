/// 講解錄音隔離儲存庫：獨立存放於 `<baseDir>/lesson_recordings/<recordId>/`，
/// 絕不寫入主 JSON 資料庫或 WebDAV 20 MB 備份檔，避免備份膨脹與路徑穿越風險。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'lesson_recording.dart';

class RecordingRepository {
  RecordingRepository(this.baseDir);

  final String baseDir;

  static final RegExp _safeToken = RegExp(r'^[A-Za-z0-9_-]{1,80}$');

  /// 將命盤識別字轉為安全目錄名（保留可讀前綴＋雜湊尾碼，無路徑分隔與 `..`）
  static String safeRecordKey(String recordId) {
    final trimmed = recordId.trim();
    if (_safeToken.hasMatch(trimmed)) return trimmed;
    final clean = trimmed.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final prefix = clean.length > 32 ? clean.substring(0, 32) : clean;
    final hash = utf8.encode(trimmed).fold<int>(0x811C9DC5, (h, b) => ((h ^ b) * 0x01000193) & 0xFFFFFFFF);
    return '${prefix.isEmpty ? 'rec' : prefix}_${hash.toRadixString(16)}';
  }

  static void _validateSessionId(String sessionId) {
    if (!_safeToken.hasMatch(sessionId)) {
      throw ArgumentError('無效的錄音識別碼：$sessionId');
    }
  }

  Directory _recordDir(String recordId) => Directory('$baseDir${Platform.pathSeparator}lesson_recordings${Platform.pathSeparator}${safeRecordKey(recordId)}');

  File timelineFile(String recordId, String sessionId) {
    _validateSessionId(sessionId);
    return File('${_recordDir(recordId).path}${Platform.pathSeparator}$sessionId.timeline.json');
  }

  File audioFile(String recordId, String sessionId, {String ext = 'm4a'}) {
    _validateSessionId(sessionId);
    final safeExt = ext.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return File('${_recordDir(recordId).path}${Platform.pathSeparator}$sessionId.${safeExt.isEmpty ? 'm4a' : safeExt}');
  }

  Future<List<RecordingSession>> listSessions(String recordId) async {
    final dir = _recordDir(recordId);
    if (!dir.existsSync()) return const [];
    final out = <RecordingSession>[];
    for (final entity in dir.listSync()) {
      if (entity is! File || !entity.path.endsWith('.timeline.json')) continue;
      try {
        final raw = jsonDecode(entity.readAsStringSync());
        final s = RecordingSession.fromJson(raw);
        if (s != null) out.add(s);
      } catch (_) {
        // 忽略損壞的索引檔
      }
    }
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  Future<void> saveSession(RecordingSession session) async {
    _validateSessionId(session.id);
    final dir = _recordDir(session.recordId);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final tf = timelineFile(session.recordId, session.id);
    final tmp = File('${tf.path}.tmp');
    tmp.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(session.toJson()));
    tmp.renameSync(tf.path);
  }

  Future<void> deleteSession(String recordId, String sessionId) async {
    _validateSessionId(sessionId);
    final tf = timelineFile(recordId, sessionId);
    RecordingSession? loaded;
    if (tf.existsSync()) {
      try {
        loaded = RecordingSession.fromJson(jsonDecode(tf.readAsStringSync()));
      } catch (_) {}
      tf.deleteSync();
    }
    if (loaded != null && loaded.audioFile.isNotEmpty) {
      final safeName = loaded.audioFile.split('/').last.split('\\').last;
      if (!safeName.contains('..')) {
        final af = File('${_recordDir(recordId).path}${Platform.pathSeparator}$safeName');
        if (af.existsSync()) af.deleteSync();
      }
    }
    for (final ext in const ['m4a', 'wav', 'webm', 'mp4']) {
      final af = audioFile(recordId, sessionId, ext: ext);
      if (af.existsSync()) af.deleteSync();
    }
  }

  /// 產生單段教學封裝 `.zip`（內含 `timeline.json` 與對應音訊檔）
  Future<Uint8List> exportSessionZip(String recordId, String sessionId) async {
    _validateSessionId(sessionId);
    final tf = timelineFile(recordId, sessionId);
    if (!tf.existsSync()) throw StateError('找不到錄音時間軸檔');
    final session = RecordingSession.fromJson(jsonDecode(tf.readAsStringSync()));
    if (session == null) throw StateError('錄音時間軸格式錯誤');
    final files = <String, Uint8List>{
      'timeline.json': Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(session.toJson()))),
    };
    if (session.audioFile.isNotEmpty) {
      final safeName = session.audioFile.split('/').last.split('\\').last;
      if (!safeName.contains('..')) {
        final af = File('${_recordDir(recordId).path}${Platform.pathSeparator}$safeName');
        if (af.existsSync()) {
          files[safeName] = af.readAsBytesSync();
        }
      }
    }
    return buildZipArchive(files);
  }
}
