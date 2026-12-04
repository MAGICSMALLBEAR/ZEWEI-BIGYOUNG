/// 四平台講解錄音與播放原生橋接（tw.dageng.ziwei/audio）。
/// Android：MediaRecorder(M4A)+MediaPlayer；iOS：AVAudioRecorder(M4A)+AVAudioPlayer；
/// Windows：waveIn(WAV)+MCI；測試環境透過 [debugHandler] 注入假實作。
library;

import 'package:flutter/services.dart';

import 'lesson_recording.dart';

class AudioService {
  static const channel = MethodChannel('tw.dageng.ziwei/audio');

  /// 測試用假橋接，設定後不走 MethodChannel
  static Future<dynamic> Function(String method, Map<String, dynamic> args)? debugHandler;

  static Future<T?> _call<T>(String method, [Map<String, dynamic> args = const {}]) async {
    final h = debugHandler;
    if (h != null) return await h(method, args) as T?;
    return await channel.invokeMethod<T>(method, args);
  }

  /// 開始錄音至 [path]；回傳 `{ok, mimeType, ext}`（權限被拒回 `{ok: false, reason}`）
  static Future<Map<String, dynamic>> startRecording(
    String path, {
    int maxDurationMs = maxRecordingMs,
  }) async {
    final res = await _call<Map>('startRecording', {
      'path': path,
      'maxDurationMs': maxDurationMs,
    });
    return res == null ? {'ok': false} : Map<String, dynamic>.from(res);
  }

  /// 停止錄音；回傳 `{path, durationMs}`
  static Future<Map<String, dynamic>> stopRecording() async {
    final res = await _call<Map>('stopRecording');
    return res == null ? {} : Map<String, dynamic>.from(res);
  }

  /// 開始播放音訊檔；回傳 `{ok, durationMs}`
  static Future<Map<String, dynamic>> startPlayback(String path) async {
    final res = await _call<Map>('startPlayback', {'path': path});
    return res == null ? {'ok': false} : Map<String, dynamic>.from(res);
  }

  static Future<void> pausePlayback() => _call<void>('pausePlayback');
  static Future<void> resumePlayback() => _call<void>('resumePlayback');
  static Future<void> seekPlayback(int positionMs) => _call<void>('seekPlayback', {'positionMs': positionMs});
  static Future<void> stopPlayback() => _call<void>('stopPlayback');

  /// 查詢播放進度 `{positionMs, durationMs, playing}`
  static Future<({int positionMs, int durationMs, bool playing})> getPlaybackPosition() async {
    final res = await _call<Map>('getPlaybackPosition');
    if (res == null) return (positionMs: 0, durationMs: 0, playing: false);
    return (
      positionMs: (res['positionMs'] as num?)?.round() ?? 0,
      durationMs: (res['durationMs'] as num?)?.round() ?? 0,
      playing: res['playing'] == true,
    );
  }
}
