import 'package:flutter/services.dart' show MissingPluginException;
import 'package:material_ui/material_ui.dart';

import 'daily_service.dart';
import 'dark_adapt.dart';
import 'library_data.dart';
import 'organizer.dart';

typedef OrganizedChange = Future<bool> Function(
    LibraryData Function(LibraryData));

class RecoveryPage extends StatefulWidget {
  const RecoveryPage({super.key, required this.library, required this.change});
  final LibraryData Function() library;
  final OrganizedChange change;
  @override
  State<RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<RecoveryPage> {
  String? error;
  bool busy = false;
  Future<void> act(String id, {bool purge = false}) async {
    if (purge &&
        await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                        title: const Text('永久清除此回收項目？'),
                        content: const Text(
                            '清除後無法從回收桶復原。只清除此項目的內容；關聯事件與 AI 快照仍保留。刪除標記會保留，避免舊備份將它復活。'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('取消')),
                          FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('永久清除'))
                        ])) !=
            true) {
      return;
    }
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final ok = await widget.change((d) => LibraryData.fromJson(
          Organizer.recover(d.toJson(), id, purge: purge)));
      if (!ok) throw StateError('未保存，請重試');
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget
        .library()
        .recovery
        .where((r) => ['deleted', 'active'].contains(r['state']))
        .toList()
      ..sort((a, b) => (b['at'] as String).compareTo(a['at']));
    return Scaffold(
        appBar: AppBar(title: const Text('回收桶與操作復原')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('刪除的命盤、事件、占卦可在此復原。分類／標籤若已再次修改，復原會停止，不覆蓋新資料。沒有自動到期清除。'),
          if (error != null)
            Text(error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (entries.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24), child: Text('目前沒有可復原項目。')),
          for (final r in entries)
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r['type'] == 'batch'
                              ? '分類／標籤修改（${(r['changes'] as List).length} 筆）'
                              : '${{
                                  'records': '命盤',
                                  'events': '事件',
                                  'divinations': '占卦'
                                }[r['section']]}：${(r['before'] as Map?)?['name'] ?? (r['before'] as Map?)?['title'] ?? (r['before'] as Map?)?['question'] ?? (r['before'] as Map?)?['date'] ?? r['key']}'),
                          Text('${r['at']}'),
                          Wrap(spacing: 8, children: [
                            FilledButton.tonal(
                                onPressed: busy ? null : () => act(r['id']),
                                child: Text(
                                    r['type'] == 'batch' ? '復原分類／標籤' : '復原')),
                            if (r['type'] == 'delete')
                              TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => act(r['id'], purge: true),
                                  child: const Text('永久清除'))
                          ]),
                        ]))),
        ]));
  }
}

class UnifiedSearchPage extends StatefulWidget {
  const UnifiedSearchPage(
      {super.key, required this.items, required this.people, this.onOpen});
  final List<OrganizerRow> items;
  final Map<String, String> people;
  final Future<void> Function(OrganizerRow)? onOpen;
  @override
  State<UnifiedSearchPage> createState() => _UnifiedSearchPageState();
}

class _UnifiedSearchPageState extends State<UnifiedSearchPage> {
  String query = '', kind = '全部', profile = '';
  static const pageSize = 50;
  int page = 0;

  void filter(VoidCallback update) => setState(() {
        update();
        page = 0;
      });

  @override
  Widget build(BuildContext context) {
    final found =
        Organizer.search(widget.items, query, kind: kind, profile: profile);
    final pages = (found.length / pageSize).ceil();
    final rows = found.skip(page * pageSize).take(pageSize).toList();
    return Scaffold(
        appBar: AppBar(title: const Text('跨資料搜尋')),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                      labelText: '搜尋命盤、筆記、事件、教材與 AI 回答',
                      prefixIcon: Icon(Icons.search)),
                  onChanged: (v) => filter(() => query = v))),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButton<String>(
                  isExpanded: true,
                  value: profile,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('全部人物與教材')),
                    for (final p in widget.people.entries)
                      DropdownMenuItem(value: p.key, child: Text(p.value))
                  ],
                  onChanged: (v) => filter(() => profile = v ?? ''))),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final k in [
                  '全部',
                  '命盤',
                  '宮位筆記',
                  '事件',
                  'AI 快照',
                  '學習筆記',
                  '教材'
                ])
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                          label: Text(k),
                          selected: kind == k,
                          onSelected: (_) => filter(() => kind = k)))
              ])),
          Text(
              query.trim().isEmpty ? '輸入關鍵詞，在本機搜尋資料。' : '找到 ${found.length} 筆'),
          if (pages > 1)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TextButton(
                  onPressed: page > 0 ? () => setState(() => page--) : null,
                  child: const Text('上一頁')),
              Text('第 ${page + 1}／$pages 頁'),
              TextButton(
                  onPressed:
                      page + 1 < pages ? () => setState(() => page++) : null,
                  child: const Text('下一頁')),
            ]),
          Expanded(
              child: ListView.builder(
                  key: ValueKey(page),
                  itemCount: rows.length,
                  itemBuilder: (c, i) {
                    final row = rows[i], text = row['text'] as String;
                    final lowerText = text.toLowerCase();
                    final at = query
                            .trim()
                            .toLowerCase()
                            .split(RegExp(r'\s+'))
                            .map(lowerText.indexOf)
                            .where((i) => i >= 0)
                            .firstOrNull ??
                        0;
                    final start = at > 40 ? at - 40 : 0,
                        end = (start + 160).clamp(0, text.length);
                    final snippet =
                        '${start > 0 ? '…' : ''}${text.substring(start, end)}${end < text.length ? '…' : ''}';
                    return ListTile(
                        title: Text('${row['title']}'),
                        subtitle:
                            Text('${row['kind']}・${row['person']}\n$snippet'),
                        onTap: () {
                          final open = widget.onOpen;
                          if (open == null) {
                            Navigator.pop(context, row);
                          } else {
                            open(row);
                          }
                        });
                  })),
        ]));
  }
}

class FollowupsPage extends StatefulWidget {
  const FollowupsPage(
      {super.key,
      required this.library,
      required this.change,
      required this.onOpen,
      this.onExportIcs,
      this.supportsNativePush = false,
      this.onSyncNativePush,
      this.initialSection,
      this.initialTarget});
  final LibraryData Function() library;
  final OrganizedChange change;
  final Future<void> Function(String section, String id) onOpen;
  final Future<void> Function(String ics)? onExportIcs;
  final bool supportsNativePush;
  final Future<Map<String, dynamic>?> Function()? onSyncNativePush;
  final String? initialSection, initialTarget;
  @override
  State<FollowupsPage> createState() => _FollowupsPageState();
}

class _FollowupsPageState extends State<FollowupsPage> {
  Map<String, dynamic>? pushStatus;
  String? pushNotice;

  @override
  void initState() {
    super.initState();
    if (widget.supportsNativePush) {
      _refreshPushStatus();
    }
    if (widget.initialSection != null && widget.initialTarget != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) edit(widget.initialSection!, widget.initialTarget!);
      });
    }
  }

  Future<void> _refreshPushStatus() async {
    try {
      final st = await DailyService.followupStatus();
      if (mounted) setState(() => pushStatus = st);
    } on MissingPluginException {
      // 測試或桌面無原生通道
    } catch (_) {}
  }

  Future<void> _updatePushSettings({bool? enabled, int? hour, int? minute}) async {
    if (busy) return;
    setState(() {
      busy = true;
      pushNotice = null;
      error = null;
    });
    try {
      final prev = widget.library().settings['reviewNotify'] is Map
          ? Map<String, dynamic>.from(
              widget.library().settings['reviewNotify'] as Map)
          : <String, dynamic>{};
      final nextEnabled = enabled ?? (prev['enabled'] == true);
      final nextHour = hour ?? (prev['hour'] as int? ?? 9);
      final nextMinute = minute ?? (prev['minute'] as int? ?? 0);
      if (nextEnabled) {
        try {
          final granted = await DailyService.requestPermission();
          if (!granted) {
            pushNotice = '尚未授予通知權限，請到系統設定允許「紫微斗數」發送通知。';
          }
        } on MissingPluginException {
          // 測試環境無原生橋接
        }
      }
      final ok = await widget.change((d) {
        d.settings['reviewNotify'] = {
          'enabled': nextEnabled,
          'hour': nextHour,
          'minute': nextMinute,
        };
        return d;
      });
      if (!ok) {
        error = '推播設定未保存，請重試';
      } else {
        final st = await widget.onSyncNativePush?.call();
        if (mounted && st != null) pushStatus = st;
      }
    } catch (e) {
      if (mounted) error = '推播排程失敗：$e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String filter = '待辦', query = '';
  String? error;
  bool busy = false;
  final drafts = <String, OrganizerRow>{};
  String? retrySection, retryTarget;
  Future<void> edit(String section, String target) async {
    final prior = widget
        .library()
        .followups
        .where((f) => f['section'] == section && f['target'] == target)
        .firstOrNull;
    final value = await showDialog<OrganizerRow>(
        context: context,
        builder: (_) =>
            _FollowupEditor(initial: drafts['$section/$target'] ?? prior));
    if (value == null || !mounted) return;
    await save(section, target, value);
  }

  Future<void> save(String section, String target, Map value) async {
    setState(() {
      busy = true;
      error = null;
    });
    final prior = widget
        .library()
        .followups
        .where((f) => f['id'] == '$section/$target')
        .firstOrNull;
    drafts['$section/$target'] = {...?prior, ...value};
    retrySection = section;
    retryTarget = target;
    try {
      if (!await widget.change((d) => LibraryData.fromJson(
          Organizer.followup(d.toJson(), section, target, value)))) {
        throw StateError('未保存，請重試');
      }
      drafts.remove('$section/$target');
      retrySection = retryTarget = null;
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> pick() async {
    final items = Organizer.index(widget.library().toJson())
        .where((r) => ['事件', 'AI 快照'].contains(r['kind']))
        .toList();
    final found = await Navigator.push<OrganizerRow>(context,
        MaterialPageRoute(builder: (_) => _FollowupTargetPicker(items: items)));
    if (found != null && mounted) {
      await edit(found['kind'] == '事件' ? 'events' : 'snapshots', found['id']);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.library(), day = Organizer.today();
    final calendarTasks = Organizer.calendarTasks(data.toJson());
    final entries = data.followups
        .where((f) =>
            (filter == '全部' ||
                (filter == '到期'
                    ? f['state'] == 'open' &&
                        (f['due'] as String).compareTo(day) <= 0
                    : filter == '待辦'
                        ? f['state'] == 'open'
                        : f['state'] == 'done')) &&
            '${f['title']} ${f['note']}'
                .toLowerCase()
                .contains(query.toLowerCase()))
        .toList()
      ..sort((a, b) => (a['due'] as String).compareTo(b['due']));
    return Scaffold(
        appBar: AppBar(title: const Text('待回驗清單與提醒')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('開啟程式時顯示到期提醒。匯出所有可回驗待辦至行事曆可設定當天 09:00 提醒，檔案只含日期與通用標題。'),
          SwitchListTile(
              title: const Text('顯示到期提醒'),
              value: data.settings['reviewReminderEnabled'] != false,
              onChanged: busy
                  ? null
                  : (v) async {
                      final ok = await widget.change((d) {
                        d.settings['reviewReminderEnabled'] = v;
                        return d;
                      });
                      if (mounted) {
                        setState(() {
                          if (!ok) error = '提醒設定未保存，請重試';
                        });
                      }
                    }),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Builder(builder: (ctx) {
                final cfg = data.settings['reviewNotify'] is Map
                    ? data.settings['reviewNotify'] as Map
                    : const {};
                final enabled = cfg['enabled'] == true;
                final hour = (cfg['hour'] as int?) ?? 9;
                final minute = (cfg['minute'] as int?) ?? 0;
                final hhmm =
                    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
                final upcoming = FollowupSchedule.build(data.toJson());
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('原生背景推播通知（不含命盤個資）',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    if (!widget.supportsNativePush)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                            '目前平台不支援系統背景推播，請使用開啟畫面提醒或匯出 .ics 行事曆。',
                            style: TextStyle(fontSize: 12)),
                      )
                    else ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('到期日發送背景推播通知'),
                        subtitle: Text(
                          '使用通用標題「紫微斗數回驗提醒」，不顯示姓名或筆記；目前排程 ${upcoming.length} 個未來到期日'
                          '${upcoming.isEmpty ? '' : '（最近：${upcoming.first['date']}）'}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        value: enabled,
                        onChanged: busy
                            ? null
                            : (v) => _updatePushSettings(enabled: v),
                      ),
                      Wrap(spacing: 8, children: [
                        OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  final picked = await showTimePicker(
                                    context: ctx,
                                    initialTime:
                                        TimeOfDay(hour: hour, minute: minute),
                                  );
                                  if (picked != null && mounted) {
                                    await _updatePushSettings(
                                        hour: picked.hour,
                                        minute: picked.minute);
                                  }
                                },
                          icon: const Icon(Icons.schedule, size: 16),
                          label: Text('提醒時間 $hhmm'),
                        ),
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  try {
                                    final ok =
                                        await DailyService.notifyFollowupNow();
                                    if (mounted) {
                                      setState(() => pushNotice = ok
                                          ? '已送出測試通知（iOS 約 2 秒後顯示）'
                                          : '尚未取得通知權限，請先開啟推播並允許通知');
                                    }
                                  } on MissingPluginException {
                                    if (mounted) {
                                      setState(() =>
                                          pushNotice = '此環境無原生通知通道');
                                    }
                                  }
                                },
                          icon: const Icon(Icons.notifications_none, size: 16),
                          label: const Text('送一則測試通知'),
                        ),
                      ]),
                      if (pushStatus?['permission'] == false && enabled)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('⚠ 系統尚未允許通知權限，請於系統設定開啟。',
                              style: TextStyle(
                                  fontSize: 12, color: dk(const Color(0xFFB3121B)))),
                        ),
                      if (pushNotice != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(pushNotice!,
                              style: const TextStyle(fontSize: 12)),
                        ),
                    ],
                  ],
                );
              }),
            ),
          ),
          FilledButton.icon(
              onPressed: busy ? null : pick,
              icon: const Icon(Icons.add),
              label: const Text('新增回驗待辦')),
          if (widget.onExportIcs != null)
            OutlinedButton.icon(
              onPressed: busy || calendarTasks.isEmpty
                  ? null
                  : () async {
                      try {
                        await widget
                            .onExportIcs!(Organizer.followupIcs(calendarTasks));
                      } catch (e) {
                        if (mounted) setState(() => error = '無法匯出行事曆：$e');
                      }
                    },
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('匯出回驗行事曆（.ics）'),
            ),
          TextField(
              decoration: const InputDecoration(labelText: '搜尋待辦標題與筆記'),
              onChanged: (v) => setState(() => query = v)),
          Wrap(spacing: 6, children: [
            for (final f in ['待辦', '到期', '已完成', '全部'])
              ChoiceChip(
                  label: Text(f),
                  selected: filter == f,
                  onSelected: (_) => setState(() => filter = f))
          ]),
          if (error != null)
            Text(error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (error != null && retrySection != null && retryTarget != null)
            TextButton(
                onPressed:
                    busy ? null : () => edit(retrySection!, retryTarget!),
                child: const Text('重試編輯（保留未存內容）')),
          if (entries.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24), child: Text('目前沒有符合的回驗待辦。')),
          for (final f in entries) _card(f, data),
        ]));
  }

  Widget _card(OrganizerRow f, LibraryData data) {
    final exists = Organizer.rows(data.toJson(), f['section'])
        .any((r) => r['id'] == f['target']);
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${f['title']}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('${f['due']}・${{
                'open': '待回驗',
                'done': '已完成待辦',
                'dismissed': '已取消'
              }[f['state']]}'),
              if (f['note'] != '') Text('${f['note']}'),
              if (!exists) const Text('原始資料已刪除；復原後可再查看。'),
              Wrap(spacing: 8, children: [
                TextButton(
                    onPressed: busy || !exists
                        ? null
                        : () async {
                            try {
                              await widget.onOpen(f['section'], f['target']);
                            } catch (e) {
                              if (mounted) setState(() => error = '$e');
                            }
                            if (mounted) setState(() {});
                          },
                    child: const Text('開啟原始紀錄')),
                TextButton(
                    onPressed: busy || !exists
                        ? null
                        : () => edit(f['section'], f['target']),
                    child: const Text('編輯日期／筆記')),
                if (exists)
                  TextButton(
                      onPressed: busy
                          ? null
                          : () => save(f['section'], f['target'], {
                                'state': f['state'] == 'done' ? 'open' : 'done'
                              }),
                      child: Text(f['state'] == 'done' ? '重新開啟待辦' : '完成待辦')),
              ]),
            ])));
  }
}

class _FollowupTargetPicker extends StatefulWidget {
  const _FollowupTargetPicker({required this.items});
  final List<OrganizerRow> items;
  @override
  State<_FollowupTargetPicker> createState() => _FollowupTargetPickerState();
}

class _FollowupTargetPickerState extends State<_FollowupTargetPicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final found = query.trim().isEmpty
        ? widget.items
        : Organizer.search(widget.items, query);
    return Scaffold(
        appBar: AppBar(title: const Text('選擇事件或 AI 快照')),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                  decoration: const InputDecoration(labelText: '搜尋事件或問題'),
                  onChanged: (v) => setState(() => query = v))),
          if (found.isEmpty) const Text('請先新增事件或保存 AI 快照。'),
          Expanded(
              child: ListView.builder(
                  itemCount: found.length,
                  itemBuilder: (c, i) => ListTile(
                      title: Text('${found[i]['title']}'),
                      subtitle:
                          Text('${found[i]['kind']}・${found[i]['person']}'),
                      onTap: () => Navigator.pop(context, found[i])))),
        ]));
  }
}

class _FollowupEditor extends StatefulWidget {
  const _FollowupEditor({this.initial});
  final OrganizerRow? initial;
  @override
  State<_FollowupEditor> createState() => _FollowupEditorState();
}

class _FollowupEditorState extends State<_FollowupEditor> {
  late String due = widget.initial?['due'] as String? ??
      Organizer.today(DateTime.now().add(const Duration(days: 7)));
  late String note = widget.initial?['note'] as String? ?? '';
  late String status = widget.initial?['state'] as String? ?? 'open';
  String? error;
  @override
  Widget build(BuildContext context) => AlertDialog(
          title: const Text('安排回驗'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
                key: ValueKey(due),
                initialValue: due,
                decoration: const InputDecoration(labelText: '回驗日期 YYYY-MM-DD'),
                onChanged: (v) => due = v),
            TextButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: DateTime.tryParse(due) ?? DateTime.now(),
                      firstDate: DateTime(1600),
                      lastDate: DateTime(2600, 12, 31));
                  if (d != null && mounted) {
                    setState(() => due = Organizer.today(d));
                  }
                },
                icon: const Icon(Icons.calendar_month),
                label: const Text('選擇日期')),
            TextFormField(
                initialValue: note,
                maxLength: 2000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: '回驗提醒筆記'),
                onChanged: (v) => note = v),
            DropdownButtonFormField<String>(
                initialValue: status,
                items: const [
                  DropdownMenuItem(value: 'open', child: Text('待回驗')),
                  DropdownMenuItem(value: 'done', child: Text('已完成待辦')),
                  DropdownMenuItem(value: 'dismissed', child: Text('取消待辦'))
                ],
                onChanged: (v) => status = v ?? 'open'),
            if (error != null) Text(error!),
          ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消')),
            FilledButton(
                onPressed: () {
                  if (!Organizer.dateOK(due)) {
                    setState(() => error = '請輸入有效日期');
                    return;
                  }
                  Navigator.pop(context, <String, dynamic>{
                    'due': due,
                    'note': note.trim(),
                    'state': status
                  });
                },
                child: const Text('保存待辦'))
          ]);
}
