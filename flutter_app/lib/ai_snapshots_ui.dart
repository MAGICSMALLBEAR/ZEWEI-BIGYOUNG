import 'dark_adapt.dart';
import 'package:material_ui/material_ui.dart';
import 'library_data.dart';
import 'personal_data.dart';
import 'chart_comparison_tools.dart';
import 'report_export.dart' show sourceText;

class AiSnapshotsPage extends StatefulWidget {
  const AiSnapshotsPage(
      {super.key,
      required this.library,
      required this.save,
      required this.onOpenEvents,
      this.initialId,
      this.onSchedule});
  final String? initialId;
  final void Function(String id)? onSchedule;
  final LibraryData Function() library;
  final Future<bool> Function(LibraryData) save;
  final Future<void> Function(Map<String, dynamic>) onOpenEvents;
  @override
  State<AiSnapshotsPage> createState() => _AiSnapshotsPageState();
}

class _AiSnapshotsPageState extends State<AiSnapshotsPage> {
  String query = '';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = widget
          .library()
          .snapshots
          .where((s) => s['id'] == widget.initialId)
          .firstOrNull;
      if (mounted && s != null) open(s);
    });
  }

  Future<void> open(Map<String, dynamic> snapshot) async {
    final review = snapshot['review'] as Map? ?? {};
    var outcome = '${review['status'] ?? '待驗證'}';
    const outcomes = ['待驗證', '應驗', '部分應驗', '未應驗'];
    if (!outcomes.contains(outcome)) outcome = '待驗證';
    final note = TextEditingController(text: '${review['note'] ?? ''}');
    final selected = {...(review['eventIds'] as List? ?? []).cast<String>()};
    var saving = false;
    String? error;
    try {
      final route = DialogRoute<void>(
          context: context,
          builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
                final input = snapshot['input'] as Map;
                final aliases = {
                  snapshot['profile'],
                  input['id'],
                  '${input['date']}|${input['time']}|${input['gender']}',
                  '${input['date']}|${input['gender']}|${input['place'] ?? ''}'
                };
                final events = widget
                    .library()
                    .events
                    .where((e) => aliases.contains(e['profile']))
                    .toList();
                return AlertDialog(
                    title: const Text('AI 解讀快照與回驗'),
                    content: SizedBox(
                        width: 600,
                        child: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              SelectableText(
                                  '${snapshot['createdAt']}・${snapshot['model']}\n${snapshot['mode']}\n問題：${snapshot['question']}\n\n${snapshot['answer']}'),
                              ExpansionTile(
                                  title: const Text('當時設定與引用'),
                                  children: [
                                    for (final e
                                        in (snapshot['school'] as Map).entries)
                                      Text(
                                          '${schoolComparisonOptions[e.key]?.$1 ?? e.key}：${e.value}'),
                                    SelectableText(
                                        '運限：${snapshot['overlayYear'] ?? '本命'}\n${snapshot['chartDoc'] ?? ''}'),
                                    for (final r in snapshot['refs'] as List)
                                      SelectableText(
                                          '[${r['id']}] ${r['teacher']}・${r['title']}\n${r['text']}\n出處：${sourceText({
                                            'source': r['source']
                                          })}'),
                                  ]),
                              if ((snapshot['reviewHistory'] as List? ?? [])
                                  .isNotEmpty)
                                ExpansionTile(
                                    title: const Text('歷次回驗紀錄'),
                                    children: [
                                      for (final r
                                          in snapshot['reviewHistory'] as List)
                                        ListTile(
                                            title: Text(
                                                '${r['at']}・${r['status']}'),
                                            subtitle: Text('${r['note']}'))
                                    ]),
                              DropdownButtonFormField<String>(
                                  initialValue: outcome,
                                  items: [
                                    for (final s in outcomes)
                                      DropdownMenuItem(value: s, child: Text(s))
                                  ],
                                  onChanged: (v) => update(() => outcome = v!)),
                              TextField(
                                  controller: note,
                                  maxLength: 2000,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                      labelText: '人工回驗筆記（原始回答保留）')),
                              const Text('連結事件日誌中的事件：'),
                              if (error != null)
                                Text(error!,
                                    style: TextStyle(color: dk(Colors.red))),
                              if (events.isEmpty)
                                const Text('本命盤尚無事件，可先開啟事件日誌新增。'),
                              for (final e in events)
                                CheckboxListTile(
                                    title: Text('${e['year']}・${e['title']}'),
                                    value: selected.contains('${e['id']}'),
                                    onChanged: (v) => update(() {
                                          if (v == true) {
                                            selected.add('${e['id']}');
                                          } else {
                                            selected.remove('${e['id']}');
                                          }
                                        })),
                              TextButton(
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    try {
                                      await widget.onOpenEvents(snapshot);
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(SnackBar(
                                                content: Text('事件日誌暫不可用：$e')));
                                      }
                                    }
                                    if (mounted) setState(() {});
                                  },
                                  child: const Text('開啟此命盤事件日誌')),
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('關閉')),
                      FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (saving) return;
                                  update(() {
                                    saving = true;
                                    error = null;
                                  });
                                  try {
                                    final next =
                                        PersonalData.copy(widget.library());
                                    final index = next.snapshots.indexWhere(
                                        (s) => s['id'] == snapshot['id']);
                                    if (index < 0) throw StateError('這份快照已不存在');
                                    final old = next.snapshots[index];
                                    final revised = {
                                      'status': outcome,
                                      'note': note.text,
                                      'eventIds': selected.toList(),
                                      'at': DateTime.now()
                                          .toUtc()
                                          .toIso8601String()
                                    };
                                    next.snapshots[index] = {
                                      ...old,
                                      'review': revised,
                                      'reviewHistory': [
                                        ...(old['reviewHistory'] as List? ??
                                            []),
                                        revised
                                      ]
                                    };
                                    final ok = await widget.save(next);
                                    if (!ctx.mounted) return;
                                    if (ok) {
                                      Navigator.pop(ctx);
                                    } else {
                                      update(() {
                                        saving = false;
                                        error = '回驗未保存，請重試';
                                      });
                                    }
                                  } catch (e) {
                                    if (ctx.mounted) {
                                      update(() {
                                        saving = false;
                                        error = '回驗未保存：$e';
                                      });
                                    }
                                  }
                                },
                          child: Text(saving ? '保存中…' : '保存回驗')),
                      if (widget.onSchedule != null)
                        TextButton(
                            onPressed: saving
                                ? null
                                : () => widget.onSchedule!(snapshot['id']),
                            child: const Text('安排回驗'))
                    ]);
              }));
      await Navigator.of(context).push(route);
      await route.completed;
    } finally {
      note.dispose();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget
        .library()
        .snapshots
        .where((s) => '${s['question']} ${s['answer']}'
            .toLowerCase()
            .contains(query.toLowerCase()))
        .toList();
    return Scaffold(
        appBar: AppBar(title: const Text('AI 解讀快照')),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                  decoration: const InputDecoration(labelText: '搜尋問題或回答'),
                  onChanged: (v) => setState(() => query = v))),
          if (rows.isEmpty)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Text('尚無符合的快照；可在 AI 回答下方保存。')),
          Expanded(
              child: ListView(children: [
            for (final s in rows)
              ListTile(
                  title: Text('${s['question']}'),
                  subtitle: Text(
                      '${s['createdAt']}・${(s['review'] as Map?)?['status'] ?? '待驗證'}'),
                  onTap: () => open(s))
          ])),
        ]));
  }
}
