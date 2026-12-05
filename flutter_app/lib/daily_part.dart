part of 'main.dart';

/// 每日流日提醒：設定頁、啟動時推送未來 60 天給原生、從通知點進來時打開。
extension _DailyUi on _ChartPageState {
  Map<String, dynamic> get _dailySettings => _library.settings['dailyReminder'] is Map
      ? Map<String, dynamic>.from(_library.settings['dailyReminder'] as Map)
      : <String, dynamic>{};

  /// 提醒用的命盤：命盤庫裡同 id 的那一筆優先（改過門派、出生地會跟著變）
  Map<String, dynamic>? get _dailyInput {
    final s = _dailySettings;
    if (s['input'] is! Map) return null;
    final input = Map<String, dynamic>.from(s['input'] as Map);
    final id = input['id'];
    if (id != null) {
      for (final r in _history) {
        if (r['id'] == id) return reminderInput(r);
      }
    }
    return input;
  }

  /// 依設定算好未來 60 天推給原生（Android 小工具、iOS 通知、Windows 系統匣）；沒有原生通道（PWA、測試）時略過
  Future<Map<String, dynamic>?> _pushDaily() async {
    final s = _dailySettings;
    final input = _dailyInput;
    try {
      if (input == null) {
        await DailyService.clear();
        return null;
      }
      final chart = _recordChart(input);
      if (chart == null) return null;
      final now = DateTime.now();
      return await DailyService.save(
        notify: s['notify'] == true,
        hour: (s['hour'] as int?) ?? 7,
        minute: (s['minute'] as int?) ?? 30,
        name: (s['name'] as String?) ?? '',
        entries: dailyBriefs(chart, now.year, now.month, now.day, DailyService.days),
      );
    } on MissingPluginException {
      return null;
    } catch (e) {
      _message('每日提醒更新失敗：$e');
      return null;
    }
  }

  Map<String, dynamic> get _followupNotifySettings =>
      _library.settings['reviewNotify'] is Map
          ? Map<String, dynamic>.from(_library.settings['reviewNotify'] as Map)
          : <String, dynamic>{};

  Future<Map<String, dynamic>?> _pushFollowupNotifications() async {
    final s = _followupNotifySettings;
    try {
      return await DailyService.saveFollowups(
        enabled: s['enabled'] == true,
        hour: (s['hour'] as int?) ?? 9,
        minute: (s['minute'] as int?) ?? 0,
        dates: FollowupSchedule.build(_library.toJson()),
      );
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// App 啟動、資料載入後：補滿排程，並處理「從通知／小工具／命盤連結打開」
  Future<void> _afterLibraryLoaded() async {
    await _pushDaily();
    await _pushFollowupNotifications();
    try {
      DailyService.channel.setMethodCallHandler((call) async {
        if (call.method == 'openDaily') _openDailyReminder();
        if (call.method == 'openFollowups') _openFollowups();
        if (call.method == 'openLink' && call.arguments is String) unawaited(_openChartLink(call.arguments as String));
        return null;
      });
      final launch = await DailyService.launchAction();
      if (launch.link != null) unawaited(_openChartLink(launch.link!));
      if (launch.followups) _openFollowups();
      if (launch.daily && _dailyInput != null) _openDailyReminder();
    } on MissingPluginException {
      // 沒有原生通道
    } catch (_) {}
  }

  void _openDailyReminder() {
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DailyReminderPage(
        settings: {..._dailySettings, if (_dailyInput != null) 'input': _dailyInput},
        records: _history,
        currentInput: _chart == null ? null : _currentInput(),
        chartOf: _recordChart,
        onSave: (s) async {
          _library.settings = {..._library.settings, 'dailyReminder': s};
          await _persistLibrary();
          return _pushDaily();
        },
        onShareIcs: (name, ics) async {
          try {
            if (!kIsWeb && Platform.isWindows) {
              try {
                if (await DeviceServices.saveText(name, ics,
                    mime: 'text/calendar')) {
                  _message('流日行事曆已儲存');
                }
                return;
              } on MissingPluginException {
                // 測試環境退回 SharePlus
              }
            }
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/$name');
            await file.writeAsString(ics);
            await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/calendar')], text: '紫微流日運勢行事曆'));
          } catch (e) {
            _message('無法分享行事曆檔：$e');
          }
        },
        onOpenDay: (input, day) {
          final rec = input['id'] == null
              ? null
              : _history.where((r) => r['id'] == input['id']).firstOrNull;
          if (rec != null) {
            _applyInput(rec);
          } else {
            _applyInput({...input, 'year': _year});
          }
          final lunar = zw.toLunar(day.year, day.month, day.day);
          _refresh(() {
            _year = lunar.year;
            _yearCtrl.text = '${lunar.year}';
            _fm = lunar.month;
            _fmLeap = lunar.isLeap;
            _fd = lunar.day;
            _fh = null;
            _periodTab = '流日';
          });
          _rebuild();
        },
      ),
    ));
  }
}
