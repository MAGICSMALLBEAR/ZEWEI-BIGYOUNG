import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'daily_brief.dart';
import 'daily_service.dart';
import 'dark_adapt.dart';
import 'ziwei.dart' as zw;

/// 「我的 → 每日運勢提醒」：選一張命盤、設定通知時間，預覽今天與未來幾天。
/// 設定存在 library.settings['dailyReminder']（隨備份）：
///   {input: 命盤生辰, name: 顯示名稱, notify: 是否通知, hour, minute}
class DailyReminderPage extends StatefulWidget {
  const DailyReminderPage({
    super.key,
    required this.settings,
    required this.records,
    required this.currentInput,
    required this.chartOf,
    required this.onSave,
    required this.onShareIcs,
    required this.onOpenDay,
  });

  /// 目前的 dailyReminder 設定（可能為空）
  final Map<String, dynamic> settings;
  final List<Map<String, dynamic>> records;

  /// 畫面上這張盤的輸入（還沒存也可以選）
  final Map<String, dynamic>? currentInput;
  final zw.Chart? Function(Map<String, dynamic> input) chartOf;

  /// 存設定並推送給原生；回傳原生狀態（沒有原生通道時為 null）
  final Future<Map<String, dynamic>?> Function(Map<String, dynamic> settings) onSave;
  final Future<void> Function(String fileName, String ics) onShareIcs;

  /// 切到那一天的流日盤（換成提醒用的那張命盤）
  final void Function(Map<String, dynamic> input, DateTime day) onOpenDay;

  @override
  State<DailyReminderPage> createState() => _DailyReminderPageState();
}

String _choiceLabel(Map<String, dynamic> r) {
  final name = (r['name'] as String? ?? '').trim();
  final birth = '${r['date']} ${r['time']} ${r['gender']}';
  return name.isEmpty ? birth : '$name（$birth）';
}

/// 提醒用的生辰：只留排盤需要的欄位
Map<String, dynamic> reminderInput(Map<String, dynamic> r) => {
      for (final k in const ['id', 'name', 'date', 'time', 'gender', 'place', 'twinOrder', 'school'])
        if (r[k] != null) k: r[k],
    };

class _DailyReminderPageState extends State<DailyReminderPage> {
  late Map<String, dynamic>? _input =
      widget.settings['input'] is Map ? Map<String, dynamic>.from(widget.settings['input']) : null;
  late bool _notify = widget.settings['notify'] == true;
  late int _hour = (widget.settings['hour'] as int?) ?? 7;
  late int _minute = (widget.settings['minute'] as int?) ?? 30;
  Map<String, dynamic>? _status;
  bool _native = true;
  /// Windows：通知與「小工具」改由系統匣負責（windows/runner/daily_tray_channel.cpp）
  bool get _windows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    DailyService.status().then((s) {
      if (mounted) setState(() => _status = s);
    }).catchError((Object e) {
      if (mounted && e is MissingPluginException) setState(() => _native = false);
    });
  }

  String get _name {
    final i = _input;
    if (i == null) return '';
    final n = (i['name'] as String? ?? '').trim();
    return n.isEmpty ? '${i['date']} ${i['gender']}' : n;
  }

  /// 下拉選單：命盤庫的每一張＋目前畫面上的盤（若沒存過）
  List<(String, Map<String, dynamic>)> get _choices {
    final out = <(String, Map<String, dynamic>)>[
      for (final r in widget.records) (r['id'] as String? ?? _choiceLabel(r), reminderInput(r)),
    ];
    final cur = widget.currentInput;
    if (cur != null && !widget.records.any((r) => _sameBirth(r, cur))) {
      out.insert(0, ('current', reminderInput({...cur, 'id': null, 'name': '目前畫面上的命盤'})));
    }
    final sel = _input;
    if (sel != null && !out.any((e) => _sameBirth(e.$2, sel))) {
      out.insert(0, ('saved', sel));
    }
    return out;
  }

  static bool _sameBirth(Map a, Map b) =>
      a['date'] == b['date'] &&
      a['time'] == b['time'] &&
      a['gender'] == b['gender'] &&
      (a['place'] ?? '') == (b['place'] ?? '') &&
      (a['twinOrder'] ?? 1) == (b['twinOrder'] ?? 1);

  String? get _selectedKey {
    final sel = _input;
    if (sel == null) return null;
    for (final c in _choices) {
      if (_sameBirth(c.$2, sel)) return c.$1;
    }
    return null;
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final s = await widget.onSave({
        if (_input != null) 'input': _input,
        'name': _name,
        'notify': _notify,
        'hour': _hour,
        'minute': _minute,
      });
      if (mounted) setState(() => _status = s ?? _status);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleNotify(bool v) async {
    if (v && _native) {
      try {
        final ok = await DailyService.requestPermission();
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('沒有通知權限：請到系統設定 → 應用程式 → 紫微斗數 → 通知，開啟後再試一次。')));
        }
      } on MissingPluginException {
        _native = false;
      }
    }
    setState(() => _notify = v);
    await _save();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: _hour, minute: _minute));
    if (t == null) return;
    setState(() {
      _hour = t.hour;
      _minute = t.minute;
    });
    await _save();
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final input = _input;
    final chart = input == null ? null : widget.chartOf(input);
    final now = DateTime.now();
    final briefs = chart == null ? const <DailyBrief>[] : dailyBriefs(chart, now.year, now.month, now.day, 7);
    final muted = Theme.of(context).textTheme.bodySmall?.color;
    return Scaffold(
      appBar: AppBar(title: const Text('每日運勢提醒')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        const Text('每天早上推送「今日流日命宮、四化落宮與宜忌」。內容依下面這張命盤計算，'
            '與擇日用同一套評分，僅供參考。'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const ValueKey('daily-profile'),
          initialValue: _selectedKey,
          isExpanded: true,
          decoration: const InputDecoration(labelText: '提醒哪一張命盤', border: OutlineInputBorder()),
          items: [
            for (final c in _choices)
              DropdownMenuItem(value: c.$1, child: Text(_choiceLabel(c.$2), overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (k) async {
            final c = _choices.firstWhere((e) => e.$1 == k);
            setState(() => _input = c.$2);
            await _save();
          },
        ),
        const SizedBox(height: 8),
        if (_native) ...[
          SwitchListTile(
            key: const ValueKey('daily-notify'),
            contentPadding: EdgeInsets.zero,
            title: const Text('每天通知'),
            subtitle: Text(_notify
                ? '每天 ${_two(_hour)}:${_two(_minute)}${_windows ? '（App 開著或留在系統匣時）' : ''}'
                : _windows
                    ? '關閉（系統匣仍會顯示今天的內容）'
                    : '關閉（桌面小工具仍會顯示今天的內容）'),
            value: _notify,
            onChanged: input == null || _busy ? null : _toggleNotify,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text('通知時間 ${_two(_hour)}:${_two(_minute)}'),
            onTap: _busy ? null : _pickTime,
          ),
          if (_status != null && _status!['permission'] == false && _notify)
            Text('⚠ 尚未允許通知：請到系統設定開啟紫微斗數的通知權限。',
                style: TextStyle(color: dk(const Color(0xFFB3121B)), fontSize: 12)),
          if (_status != null && (_status!['days'] as int? ?? 0) > 0)
            Text('已預先算好 ${_status!['days']} 天（到 ${_status!['lastDate']}）；每次打開 App 會自動往後補。',
                style: TextStyle(fontSize: 12, color: muted)),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.notifications_active_outlined, size: 18),
              label: const Text('送一則測試通知'),
              onPressed: input == null
                  ? null
                  : () async {
                      await _save();
                      final ok = await DailyService.notifyNow();
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('沒有通知權限，請先到系統設定開啟。')));
                      }
                    },
            ),
          ]),
          const SizedBox(height: 8),
          Text(
              _windows
                  ? '系統匣：工作列右下角的紫微斗數圖示，滑鼠移上去看今天的流日，右鍵看四化與宜忌；在右鍵選單勾「關閉視窗時留在系統匣」，關掉視窗也會照時間提醒。'
                  : _ios
                      ? 'iOS 桌面小工具：長按桌面 → 左上角「＋」→ 搜尋「紫微斗數」加入小／中尺寸「今日流日運勢」（免費 Apple ID 側載會佔用主 App＋小工具共 2 個 App ID 配額）。'
                      : '桌面小工具：長按桌面空白處 → 小工具 → 紫微斗數「今日流日運勢」。',
              key: const ValueKey('daily-widget-note'),
              style: TextStyle(fontSize: 12, color: muted)),
          if (_status != null && _status!.containsKey('widgetGroupReady'))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _status!['widgetGroupReady'] == true
                    ? '✓ iOS 桌面小工具共用群組已接通（${_status!['widgetGroupId']}）'
                    : '⚠ iOS 小工具共用群組尚未接通（免費 Apple ID 側載若未勾選 App Group 會出現此提示；每日通知仍可正常運作）',
                key: const ValueKey('daily-ios-widget-status'),
                style: TextStyle(
                  fontSize: 11.5,
                  color: _status!['widgetGroupReady'] == true ? dk(const Color(0xFF1F6E3B)) : dk(const Color(0xFFB35900)),
                ),
              ),
            ),
        ] else
          Text('這個平台沒有本機通知；可以匯出行事曆檔（.ics），匯入手機或電腦行事曆後每天提醒。',
              style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          key: const ValueKey('daily-ics'),
          icon: const Icon(Icons.event, size: 18),
          label: const Text('匯出 30 天行事曆（.ics）'),
          onPressed: chart == null
              ? null
              : () {
                  final list = dailyBriefs(chart, now.year, now.month, now.day, 30);
                  final uid = '${input!['date']}-${input['time']}-${input['gender']}'.replaceAll(RegExp(r'[^0-9A-Za-z男女-]'), '');
                  widget.onShareIcs(
                      'ziwei-daily-${now.year}${_two(now.month)}${_two(now.day)}.ics',
                      dailyIcs(list, hour: _hour, minute: _minute, uidPrefix: uid, name: _name));
                },
        ),
        const Divider(height: 28),
        if (chart == null)
          const Text('先選一張命盤。')
        else
          for (final b in briefs)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(b.body, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                isThreeLine: true,
                onTap: () {
                  widget.onOpenDay(input!, DateTime(b.y, b.m, b.d));
                  Navigator.pop(context);
                },
              ),
            ),
        if (chart != null)
          Text('點任一天可切到那天的流日盤。', style: TextStyle(fontSize: 12, color: muted)),
      ]),
    );
  }
}
