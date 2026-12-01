import 'package:flutter/services.dart';

import 'daily_brief.dart';
import 'organizer.dart';

/// 待回驗清單的原生推播排程建構器（純 Dart，不含任何命盤姓名／筆記個資）
class FollowupSchedule {
  static const maxScheduledDates = 16;

  /// 將可回驗的待辦依到期日分組，僅保留今天（含）之後最多 16 個日期。
  static List<Map<String, dynamic>> build(Map<String, dynamic> data,
      {DateTime? now}) {
    final today = Organizer.today(now);
    final tasks = Organizer.calendarTasks(data);
    final counts = <String, int>{};
    for (final t in tasks) {
      final due = t['due'] as String;
      if (due.compareTo(today) < 0) continue;
      counts[due] = (counts[due] ?? 0) + 1;
    }
    final dates = counts.keys.toList()..sort();
    return [
      for (final date in dates.take(maxScheduledDates))
        {
          'date': date,
          'count': counts[date]!,
          'title': '紫微斗數回驗提醒',
          'body': '今天有 ${counts[date]} 筆待回驗項目到期，開啟 App 查看並記錄應驗結果。',
        },
    ];
  }
}

/// 每日流日提醒與待回驗推播的原生橋接（Android DailyFortune.kt、iOS AppDelegate.swift、Windows daily_tray_channel.cpp 系統匣）。
/// 測試環境與 PWA 沒有這條通道：呼叫會丟 MissingPluginException，介面改提示用 .ics。
class DailyService {
  static const channel = MethodChannel('tw.dageng.ziwei/daily');

  /// 預先算好幾天（Android 60 天；iOS 原生端依 64 則上限取 48 則流日＋16 則回驗）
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

  static Future<Map<String, dynamic>> saveFollowups({
    required bool enabled,
    required int hour,
    required int minute,
    required List<Map<String, dynamic>> dates,
  }) async =>
      Map<String, dynamic>.from(
          await channel.invokeMethod<Map>('saveFollowups', {
                'enabled': enabled,
                'hour': hour,
                'minute': minute,
                'dates': dates,
              }) ??
              {});

  static Future<Map<String, dynamic>> followupStatus() async =>
      Map<String, dynamic>.from(
          await channel.invokeMethod<Map>('followupStatus') ?? {});

  static Future<bool> notifyFollowupNow() async =>
      await channel.invokeMethod<bool>('notifyFollowupNow') ?? false;

  static Future<void> clear() => channel.invokeMethod('clear');

  static Future<Map<String, dynamic>> status() async =>
      Map<String, dynamic>.from(await channel.invokeMethod<Map>('status') ?? {});

  static Future<bool> requestPermission() async =>
      await channel.invokeMethod<bool>('requestPermission') ?? false;

  static Future<bool> notifyNow() async =>
      await channel.invokeMethod<bool>('notifyNow') ?? false;

  /// App 是不是從通知／小工具（daily／followups）或命盤連結（link）打開的
  static Future<({bool daily, bool followups, String? link})>
      launchAction() async {
    final m = await channel.invokeMethod<Map>('launchAction') ?? {};
    return (
      daily: m['daily'] == true,
      followups: m['followups'] == true,
      link: m['link'] as String?
    );
  }
}
