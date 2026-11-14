import 'package:flutter/services.dart';

import 'daily_brief.dart';

/// 每日流日提醒的原生橋接（Android DailyFortune.kt、iOS AppDelegate.swift）。
/// Windows 與測試環境沒有這條通道：呼叫會丟 MissingPluginException，介面改提示用 .ics。
class DailyService {
  static const channel = MethodChannel('tw.dageng.ziwei/daily');

  /// 預先算好幾天（iOS 待發通知上限 64 則）
  static const days = 60;

  static Future<Map<String, dynamic>> save({
    required bool notify,
    required int hour,
    required int minute,
    required String name,
    required List<DailyBrief> entries,
  }) async =>
      Map<String, dynamic>.from(await channel.invokeMethod<Map>('save', {
            'notify': notify,
            'hour': hour,
            'minute': minute,
            'name': name,
            'entries': [for (final e in entries) e.toJson()],
          }) ??
          {});

  static Future<void> clear() => channel.invokeMethod('clear');

  static Future<Map<String, dynamic>> status() async =>
      Map<String, dynamic>.from(await channel.invokeMethod<Map>('status') ?? {});

  static Future<bool> requestPermission() async =>
      await channel.invokeMethod<bool>('requestPermission') ?? false;

  static Future<bool> notifyNow() async =>
      await channel.invokeMethod<bool>('notifyNow') ?? false;

  /// App 是不是從通知／小工具（daily）或命盤連結（link）打開的
  static Future<({bool daily, String? link})> launchAction() async {
    final m = await channel.invokeMethod<Map>('launchAction') ?? {};
    return (daily: m['daily'] == true, link: m['link'] as String?);
  }
}
