import 'package:material_ui/material_ui.dart';

import 'library_data.dart';
import 'organizer.dart';
import 'research_tools.dart';
import 'ziwei.dart' as zw;

typedef LoadResearchChart = Future<zw.Chart> Function(OrganizerRow);

String researchPeriod(zw.Chart chart, int year) {
  final annual = zw.yearPeriod(year, geng: chart.geng, school: chart.school);
  try {
    final decade = zw.decadeOf(chart, year - chart.lunar.year + 1);
    return '${annual.label}・${decade.kind} ${decade.label}';
  } on StateError {
    return '${annual.label}・大限超出排盤範圍';
  }
}

class ResearchTimelinePage extends StatefulWidget {
  const ResearchTimelinePage(
      {super.key,
      required this.library,
      required this.loadChart,
      required this.openRecord});
  final LibraryData Function() library;
  final LoadResearchChart loadChart;
  final Future<void> Function(String section, String id) openRecord;

  @override
  State<ResearchTimelinePage> createState() => _ResearchTimelinePageState();
}

class _ResearchTimelinePageState extends State<ResearchTimelinePage> {
  String? selected;
  String palace = '', group = '模型';
  bool showStats = false;
  final charts = <String, Future<zw.Chart?>>{};

  Future<zw.Chart?> load(OrganizerRow record) async {
    try {
      return record['hourUnknown'] == true
          ? null
          : await widget.loadChart(record);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.library();
    final record = data.records
            .where((r) => LibraryData.identity(r) == selected)
            .firstOrNull ??
        data.records.firstOrNull;
    if (record == null) {
      return Scaffold(
          appBar: AppBar(title: const Text('跨年度回驗時間軸')),
          body: const Center(child: Text('先儲存一張命盤。')));
    }
    final id = LibraryData.identity(record);
    final rows = ResearchTools.timeline(data.toJson(), record, palace: palace);
    final summaries = ResearchTools.reviewCounts(
      rows
          .where((r) => (r['label'] as String).startsWith('AI 快照'))
          .map((r) => r['row'] as Map),
      group,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('跨年度回驗時間軸')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          _ProfileChoice(
              records: data.records,
              selected: id,
              onChanged: (value) => setState(() => selected = value)),
          Wrap(
              spacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: palace,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('全部主題')),
                    for (final p in zw.palaceNames)
                      DropdownMenuItem(value: p, child: Text(zw.pn(p))),
                  ],
                  onChanged: (value) => setState(() => palace = value ?? ''),
                ),
                FilterChip(
                    label: const Text('人工回驗統計'),
                    selected: showStats,
                    onSelected: (v) => setState(() => showStats = v)),
              ]),
          const Text('事件月份為農曆。AI 快照依保存日期，待辦依到期日排列。'),
          const SizedBox(height: 8),
          Expanded(
              child: showStats
                  ? ListView(children: [
                      DropdownButton<String>(
                        value: group,
                        items: [
                          for (final label in ['模型', '門派設定', '問答類型'])
                            DropdownMenuItem(
                                value: label, child: Text('依$label統計'))
                        ],
                        onChanged: (v) => setState(() => group = v!),
                      ),
                      const Text('依使用者標記計數，包含待驗證樣本。'),
                      if (summaries.isEmpty)
                        const ListTile(title: Text('目前沒有符合條件的 AI 快照')),
                      for (final e in summaries.entries)
                        ListTile(
                            title: Text(e.key),
                            subtitle: Text(
                                '樣本 ${e.value.values.fold(0, (a, b) => a + b)} 筆\n'
                                '${e.value.entries.map((x) => '${x.key} ${x.value}').join('・')}')),
                    ])
                  : FutureBuilder<zw.Chart?>(
                      future: charts.putIfAbsent(
                          Organizer.canonical(record), () => load(record)),
                      builder: (context, snapshot) => rows.isEmpty
                          ? const Center(child: Text('目前沒有符合條件的事件、快照或待辦。'))
                          : ListView.builder(
                              key: ValueKey((id, palace)),
                              itemCount: rows.length,
                              itemBuilder: (context, index) {
                                final row = rows[index],
                                    date = row['date'] as String;
                                final year = date.substring(0, 4);
                                final firstOfYear = index == 0 ||
                                    !(rows[index - 1]['date'] as String)
                                        .startsWith(year);
                                final chart = snapshot.data;
                                final numericYear = int.parse(year);
                                return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (firstOfYear)
                                        ListTile(
                                          title: Text('$year 年',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium),
                                          subtitle: Text(chart == null ||
                                                  numericYear < 1599 ||
                                                  numericYear > 2600
                                              ? '$year 流年・大限待確認'
                                              : researchPeriod(
                                                  chart, numericYear)),
                                        ),
                                      ListTile(
                                        title: Text('${row['title']}'),
                                        subtitle: Text(
                                            '${row['dateLabel'] ?? date}・${row['label']}'),
                                        trailing:
                                            const Icon(Icons.chevron_right),
                                        onTap: () async {
                                          try {
                                            await widget.openRecord(
                                                row['section'], row['id']);
                                            if (mounted) setState(() {});
                                          } catch (e) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(SnackBar(
                                                      content:
                                                          Text('無法開啟：$e')));
                                            }
                                          }
                                        },
                                      ),
                                    ]);
                              }),
                    )),
        ]),
      ),
    );
  }
}

class _ProfileChoice extends StatelessWidget {
  const _ProfileChoice(
      {required this.records, required this.selected, required this.onChanged});
  final List<OrganizerRow> records;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButton<String>(
        isExpanded: true,
        value: selected,
        items: [
          for (final row in records)
            DropdownMenuItem(
                value: LibraryData.identity(row),
                child: Text(
                  '${row['name']?.toString().trim().isNotEmpty == true ? row['name'] : '未命名'}・${row['date']}',
                  overflow: TextOverflow.ellipsis,
                )),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );
}

class IntegratedReportPage extends StatefulWidget {
  const IntegratedReportPage({
    super.key,
    required this.library,
    required this.topics,
    required this.chartChapters,
    required this.export,
    required this.initialYear,
    required this.supportsPdf,
    this.saveTemplates,
    this.initialRecord,
    this.allTopics = false,
  });
  final LibraryData Function() library;
  final Map<String, String> topics;
  final Future<List<String>> Function(OrganizerRow record, int year,
      bool summary, Set<String> topics, bool sources) chartChapters;
  final Future<void> Function(String text, bool pdf) export;
  final Future<void> Function(List<OrganizerRow> templates)? saveTemplates;
  final int initialYear;
  final bool supportsPdf;

  /// 預選的命盤（LibraryData.identity）；找不到時用第一筆
  final String? initialRecord;

  /// 「完整報告匯出」：預先勾選全部主題與命盤筆記
  final bool allTopics;

  @override
  State<IntegratedReportPage> createState() => _IntegratedReportPageState();
}

class _IntegratedReportPageState extends State<IntegratedReportPage> {
  late final year = TextEditingController(text: '${widget.initialYear}');
  final templateName = TextEditingController();
  String? selected;
  bool summary = true, sources = true, mask = true, notes = false, busy = false;
  final topicIds = <String>{}, events = <String>{}, snapshots = <String>{};

  @override
  void initState() {
    super.initState();
    selected = widget.initialRecord;
    if (widget.allTopics) {
      topicIds.addAll(widget.topics.keys);
      notes = true;
    }
  }

  @override
  void dispose() {
    year.dispose();
    templateName.dispose();
    super.dispose();
  }

  void _applyTemplate(OrganizerRow tpl) {
    setState(() {
      mask = tpl['mask'] == true;
      summary = tpl['summary'] == true;
      sources = tpl['sources'] == true;
      notes = tpl['notes'] == true;
      topicIds
        ..clear()
        ..addAll(((tpl['topics'] as List?) ?? const [])
            .cast<String>()
            .where(widget.topics.containsKey));
    });
  }

  Future<void> _saveCurrentTemplate() async {
    final saver = widget.saveTemplates;
    if (saver == null || busy) return;
    final name = templateName.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('請先輸入範本名稱')));
      return;
    }
    setState(() => busy = true);
    try {
      final next = ResearchTools.upsertReportTemplate(
        widget.library().settings,
        {
          'name': name,
          'mask': mask,
          'summary': summary,
          'sources': sources,
          'notes': notes,
          'topics': topicIds.toList(),
        },
      );
      await saver(next);
      templateName.clear();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已儲存章節範本「$name」')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('範本未儲存：$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _deleteTemplate(String name) async {
    final saver = widget.saveTemplates;
    if (saver == null || busy) return;
    setState(() => busy = true);
    try {
      final next = ResearchTools.deleteReportTemplate(
          widget.library().settings, name);
      await saver(next);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('無法刪除範本：$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> preview(OrganizerRow record, List<OrganizerRow> eventRows,
      List<OrganizerRow> snapshotRows) async {
    final y = int.tryParse(year.text.trim());
    if (y == null || y < 1600 || y > 2600) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('請輸入 1600–2600 的分析年度')));
      return;
    }
    setState(() => busy = true);
    try {
      final known = record['hourUnknown'] != true;
      final chapters = await widget.chartChapters(
        record,
        y,
        summary && known,
        known ? topicIds : const {},
        sources,
      );
      if (notes) {
        final palace = record['palaceNotes'] as Map? ?? {};
        chapters.add([
          '【個人筆記】',
          for (final k in ['notes', 'centerNote'])
            if ('${record[k] ?? ''}'.trim().isNotEmpty) '${record[k]}',
          for (final e in palace.entries) '${e.key}：${e.value}'
        ].join('\n'));
      }
      final pickedEvents = eventRows.where((e) => events.contains(e['id']));
      if (pickedEvents.isNotEmpty) {
        chapters.add([
          '【人生事件】',
          for (final e in pickedEvents)
            '${ResearchTools.eventDateLabel(e)}・${e['title']}\n${e['notes'] ?? ''}'
        ].join('\n\n'));
      }
      for (final s in snapshotRows.where((s) => snapshots.contains(s['id']))) {
        final refs = s['refs'] as List? ?? const [];
        final cited = (s['cited'] as List? ?? const []).toSet();
        chapters.add([
          '【AI 解讀快照】${s['question']}',
          '模型 ${s['model']}・${ResearchTools.snapshotDate(s) ?? ''}',
          '${s['answer']}',
          if (sources)
            for (final Map r in refs)
              if (cited.contains(r['id']))
                '〔${r['id']}〕${r['teacher']}・${r['title']} ${_referencePlace(r['source'])}',
        ].join('\n'));
      }
      final text =
          ResearchTools.report(record, y, chapters, maskIdentity: mask);
      if (!mounted) return;
      final output = await showDialog<String>(
          context: context,
          builder: (c) => AlertDialog(
                title: const Text('整合報告預覽'),
                content: SizedBox(
                    width: 680,
                    child: SingleChildScrollView(child: SelectableText(text))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('返回編輯')),
                  TextButton(
                      onPressed: () => Navigator.pop(c, 'txt'),
                      child: const Text('匯出 TXT')),
                  if (widget.supportsPdf)
                    FilledButton(
                        onPressed: () => Navigator.pop(c, 'pdf'),
                        child: const Text('匯出 PDF')),
                ],
              ));
      if (output != null && mounted) await widget.export(text, output == 'pdf');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('報告未產生：$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _referencePlace(Object? source) {
    if (source is! Map) return '';
    final page = source['page'] ?? (source['pages'] as List?)?.join('、') ?? '';
    if (source['book'] != null) return '${source['book']} p$page';
    if (source['video'] != null) {
      return '影片 ${source['video']} ${source['time'] ?? ''}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.library();
    final record = data.records
            .where((r) => LibraryData.identity(r) == selected)
            .firstOrNull ??
        data.records.firstOrNull;
    if (record == null) {
      return Scaffold(
          appBar: AppBar(title: const Text('自選章節整合報告')),
          body: const Center(child: Text('先儲存一張命盤。')));
    }
    final known = record['hourUnknown'] != true;
    final ownerKeys = ResearchTools.owners(record, data.records);
    final y = int.tryParse(year.text.trim());
    final eventRows = data.events
        .where((r) => ownerKeys.contains(r['profile']) && r['year'] == y)
        .toList();
    final snapshotRows = data.snapshots
        .where((r) =>
            ownerKeys.contains(r['profile']) &&
            (r['overlayYear']?.toString() ??
                    ResearchTools.snapshotDate(r)?.substring(0, 4)) ==
                '$y')
        .toList();
    void toggle(Set<String> set, String id, bool? value) => setState(() {
          if (value == true) {
            set.add(id);
          } else {
            set.remove(id);
          }
        });
    final savedTemplates = ResearchTools.reportTemplates(data.settings);
    return Scaffold(
      appBar: AppBar(title: const Text('自選章節整合報告')),
      body: AbsorbPointer(
        absorbing: busy,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.saveTemplates != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('常用章節範本',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    if (savedTemplates.isEmpty)
                      const Text('可將目前勾選的主題與項目存成常用範本，之後一鍵套用。',
                          style: TextStyle(fontSize: 12))
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final tpl in savedTemplates)
                            InputChip(
                              label: Text(
                                  '${tpl['name']}（${(tpl['topics'] as List).length}主題）'),
                              onPressed: () => _applyTemplate(tpl),
                              onDeleted: () =>
                                  _deleteTemplate(tpl['name'] as String),
                            ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: templateName,
                          maxLength: 40,
                          decoration: const InputDecoration(
                            labelText: '範本名稱（例如：年度感情財運）',
                            isDense: true,
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: busy ? null : _saveCurrentTemplate,
                        child: const Text('存為範本'),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          _ProfileChoice(
              records: data.records,
              selected: LibraryData.identity(record),
              onChanged: (v) => setState(() {
                    selected = v;
                    events.clear();
                    snapshots.clear();
                    notes = false;
                  })),
          TextField(
              controller: year,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '分析年度'),
              onChanged: (_) => setState(() {
                    events.clear();
                    snapshots.clear();
                  })),
          CheckboxListTile(
              value: mask,
              title: const Text('遮蔽抬頭的姓名與生辰'),
              onChanged: (v) => setState(() => mask = v!)),
          CheckboxListTile(
              value: known && summary,
              title: const Text('命盤摘要及流年大限'),
              onChanged: known ? (v) => setState(() => summary = v!) : null),
          if (!known) const Text('這張命盤的時辰尚待確認，可匯出已選事件與快照。'),
          if (known)
            ExpansionTile(
              title: Text('流年主題（已選 ${topicIds.length} 項）'),
              children: [
                for (final topic in widget.topics.entries)
                  CheckboxListTile(
                      value: topicIds.contains(topic.key),
                      title: Text(topic.value),
                      onChanged: (v) => toggle(topicIds, topic.key, v))
              ],
            ),
          CheckboxListTile(
              value: sources,
              title: const Text('附主題與快照的教材出處'),
              onChanged: (v) => setState(() => sources = v!)),
          CheckboxListTile(
              value: notes,
              title: const Text('納入個人筆記'),
              onChanged: (v) => setState(() => notes = v!)),
          ExpansionTile(
              title: Text('事件（${eventRows.length} 筆，已選 ${events.length}）'),
              children: [
                for (final e in eventRows)
                  CheckboxListTile(
                      title: Text('${e['title']}'),
                      subtitle: Text(ResearchTools.eventDateLabel(e)),
                      value: events.contains(e['id']),
                      onChanged: (v) => toggle(events, e['id'], v)),
              ]),
          ExpansionTile(
              title: Text(
                  'AI 快照（${snapshotRows.length} 筆，已選 ${snapshots.length}）'),
              children: [
                for (final s in snapshotRows)
                  CheckboxListTile(
                      title: Text('${s['question']}'),
                      subtitle: Text('${s['model']}'),
                      value: snapshots.contains(s['id']),
                      onChanged: (v) => toggle(snapshots, s['id'], v)),
              ]),
          const Text('選用的筆記、事件與 AI 回答會保留原文，分享前可在預覽核對。'),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed:
                  busy ? null : () => preview(record, eventRows, snapshotRows),
              icon: const Icon(Icons.visibility_outlined),
              label: Text(busy ? '處理中…' : '生成預覽')),
        ]),
      ),
    );
  }
}
