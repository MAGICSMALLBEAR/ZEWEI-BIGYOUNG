import 'package:material_ui/material_ui.dart';

import 'chart_import.dart';
import 'library_data.dart';
import 'organizer.dart';
import 'research_tools.dart';
import 'search_index.dart';

class StudyCardsPage extends StatefulWidget {
  const StudyCardsPage(
      {super.key,
      required this.library,
      required this.materials,
      required this.write,
      required this.openSource});
  final LibraryData Function() library;
  final Future<List<SearchItem>> Function() materials;
  final Future<void> Function(String id, OrganizerRow? value, {bool? correct})
      write;
  final void Function(Map source) openSource;

  @override
  State<StudyCardsPage> createState() => _StudyCardsPageState();
}

class _StudyCardsPageState extends State<StudyCardsPage> {
  String filter = '到期';
  String? revealed;
  bool busy = false;

  Future<void> add() async {
    setState(() => busy = true);
    try {
      final items = await widget.materials();
      if (!mounted) return;
      final source = await Navigator.push<SearchItem>(context,
          MaterialPageRoute(builder: (_) => _StudySourcePicker(items: items)));
      if (source == null || !mounted) return;
      final row = await showDialog<OrganizerRow>(
          context: context, builder: (_) => _CardEditor(source: source));
      if (row != null) await widget.write('', row);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('複習卡未儲存：$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> mark(String id, bool correct) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.write(id, null, correct: correct);
      revealed = null;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('複習結果未儲存：$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ResearchTools.cards(widget.library().learning).entries.toList();
    final today = Organizer.today();
    final rows = all
        .where((e) => switch (filter) {
              '到期' => (e.value['due'] as String).compareTo(today) <= 0,
              '錯題本' => e.value['lastResult'] == 'wrong',
              _ => true,
            })
        .toList()
      ..sort((a, b) =>
          (a.value['due'] as String).compareTo(b.value['due'] as String));
    return Scaffold(
      appBar: AppBar(title: const Text('教材複習卡與錯題本')),
      body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            FilledButton.icon(
                onPressed: busy ? null : add,
                icon: const Icon(Icons.add),
                label: const Text('從教材建立複習卡')),
            Wrap(spacing: 8, children: [
              for (final label in ['到期', '錯題本', '全部'])
                ChoiceChip(
                    label: Text(label),
                    selected: label == filter,
                    onSelected: (_) => setState(() {
                          filter = label;
                          revealed = null;
                        })),
            ]),
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('這個篩選下沒有複習卡。'))
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, i) {
                        final entry = rows[i], card = entry.value;
                        final visible = revealed == entry.key;
                        return Card(
                            child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${card['question']}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                Text(
                                    '出處 ${card['source']}\n下次 ${card['due']}・已答 ${card['attempts']} 次・錯 ${card['mistakes']} 次'),
                                if (visible) SelectableText(card['answer']),
                                Wrap(spacing: 8, children: [
                                  if (!visible)
                                    TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => setState(
                                                () => revealed = entry.key),
                                        child: const Text('看答案')),
                                  if (visible) ...[
                                    TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => mark(entry.key, false),
                                        child: const Text('答錯')),
                                    FilledButton.tonal(
                                        onPressed: busy
                                            ? null
                                            : () => mark(entry.key, true),
                                        child: const Text('答對')),
                                  ],
                                  if ((card['book'] is String &&
                                          card['page'] is int) ||
                                      card['video'] is int)
                                    TextButton(
                                        onPressed: () =>
                                            widget.openSource(card),
                                        child: const Text('開啟原教材')),
                                ]),
                              ]),
                        ));
                      }),
            ),
          ])),
    );
  }
}

class _StudySourcePicker extends StatefulWidget {
  const _StudySourcePicker({required this.items});
  final List<SearchItem> items;

  @override
  State<_StudySourcePicker> createState() => _StudySourcePickerState();
}

class _StudySourcePickerState extends State<_StudySourcePicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final matches = widget.items
        .where((item) => item.source.trim().isNotEmpty && item.matches(query))
        .toList();
    return Scaffold(
        appBar: AppBar(title: const Text('選擇教材出處')),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(
                    labelText: '搜尋教材', prefixIcon: Icon(Icons.search)),
              )),
          Expanded(
              child: ListView.builder(
                  itemCount: matches.length,
                  itemBuilder: (context, i) {
                    final item = matches[i];
                    return ListTile(
                        title: Text(item.title),
                        subtitle: Text(item.source),
                        onTap: () => Navigator.pop(context, item));
                  })),
        ]));
  }
}

class _CardEditor extends StatefulWidget {
  const _CardEditor({required this.source});
  final SearchItem source;
  @override
  State<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<_CardEditor> {
  late final question =
      TextEditingController(text: '${widget.source.title.trim()}的重點是什麼？');
  late final answer = TextEditingController(
      text: String.fromCharCodes(widget.source.text.runes.take(1200)));
  @override
  void dispose() {
    question.dispose();
    answer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('確認問答卡'),
        content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
                child: Column(children: [
              Text(widget.source.source),
              TextField(
                  controller: question,
                  maxLength: 300,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: '問題'),
                  onChanged: (_) => setState(() {})),
              TextField(
                  controller: answer,
                  maxLength: 3000,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: '答案'),
                  onChanged: (_) => setState(() {})),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
            onPressed:
                question.text.trim().isEmpty || answer.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(context, {
                          'question': question.text.trim(),
                          'answer': answer.text.trim(),
                          'source': widget.source.source,
                          'book': widget.source.book,
                          'page': widget.source.page,
                          'video': widget.source.video,
                          'time': widget.source.time,
                          'streak': 0,
                          'attempts': 0,
                          'mistakes': 0,
                          'lastResult': 'new',
                          'due': Organizer.today(),
                          'updatedAt': DateTime.now().toUtc().toIso8601String(),
                        }),
            child: const Text('儲存複習卡'),
          ),
        ],
      );
}

class ChartDataToolsPage extends StatefulWidget {
  const ChartDataToolsPage(
      {super.key,
      required this.library,
      required this.resolvePlace,
      required this.saveCsv,
      required this.merge,
      required this.exportTemplate,
      this.readCsv});
  final LibraryData Function() library;
  final CsvPlace? Function(String) resolvePlace;
  final Future<void> Function(List<CsvEntry>) saveCsv;
  final Future<void> Function(OrganizerRow keep, OrganizerRow other) merge;
  final Future<void> Function() exportTemplate;
  final Future<String?> Function()? readCsv;
  @override
  State<ChartDataToolsPage> createState() => _ChartDataToolsPageState();
}

class _ChartDataToolsPageState extends State<ChartDataToolsPage> {
  final text = TextEditingController();
  List<CsvEntry>? plan;
  String? message;
  bool busy = false;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void preview() {
    setState(() {
      try {
        plan = ChartImport.preview(
            text.text, widget.library().records, widget.resolvePlace);
        message = null;
      } catch (e) {
        plan = null;
        message = '無法預覽：$e';
      }
    });
  }

  Future<void> perform(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await action();
    } catch (e) {
      message = e.toString();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> compare(List<OrganizerRow> group) async {
    final selection = await showDialog<(OrganizerRow, OrganizerRow)>(
        context: context, builder: (_) => _CompareCharts(group: group));
    if (selection == null || !mounted) return;
    await perform(() async {
      await widget.merge(selection.$1, selection.$2);
      message = '已合併，次要命盤已移至回收桶。';
    });
  }

  @override
  Widget build(BuildContext context) {
    final valid = plan?.where((row) => row.record != null).length ?? 0;
    final duplicates = ChartImport.duplicates(widget.library().records);
    return Scaffold(
        appBar: AppBar(title: const Text('命盤資料管理')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('CSV 批次匯入', style: Theme.of(context).textTheme.titleLarge),
          const Text('支援 UTF-8 CSV 與中英文欄名。未填出生時間的列會標記時辰不詳。'),
          Wrap(spacing: 8, children: [
            TextButton(
                onPressed: busy ? null : () => perform(widget.exportTemplate),
                child: const Text('匯出 CSV 範本')),
            if (widget.readCsv != null)
              TextButton(
                  onPressed: busy
                      ? null
                      : () => perform(() async {
                            final input = await widget.readCsv!();
                            if (input != null && mounted) {
                              text.text = input;
                              preview();
                            }
                          }),
                  child: const Text('選擇 CSV 檔')),
          ]),
          TextField(
              controller: text,
              maxLines: 6,
              enabled: !busy,
              decoration: const InputDecoration(
                  labelText: '貼上 CSV（含欄名）', border: OutlineInputBorder()),
              onChanged: (_) => setState(() {
                    plan = null;
                    message = null;
                  })),
          const SizedBox(height: 8),
          FilledButton.tonal(
              onPressed: busy ? null : preview, child: const Text('逐列預覽')),
          if (plan != null) ...[
            Text('可匯入 $valid 筆，略過 ${plan!.length - valid} 筆。'),
            for (final entry in plan!)
              ListTile(
                title: Text(
                    '第 ${entry.line} 行・${entry.error ?? entry.record?['name'] ?? '未命名'}'),
                subtitle: entry.record == null
                    ? null
                    : Text('${entry.record!['date']} '
                        '${entry.record!['hourUnknown'] == true ? '時辰不詳' : entry.record!['time']}・${entry.record!['gender']}'
                        '・${entry.record!['placeName'] == '' ? '未校正' : entry.record!['placeName']}'),
              ),
            FilledButton(
                onPressed: busy || valid == 0
                    ? null
                    : () => perform(() async {
                          await widget.saveCsv(plan!);
                          message = '已匯入 $valid 筆命盤。';
                          plan = null;
                        }),
                child: Text('確認匯入 $valid 筆')),
          ],
          const Divider(),
          Text('疑似重複命盤', style: Theme.of(context).textTheme.titleLarge),
          const Text('同名同生日或出生資料相同會列為候選。確認是同一人後再合併。'),
          if (message != null)
            Text(message!, key: const ValueKey('data-tools-message')),
          if (duplicates.isEmpty) const ListTile(title: Text('目前沒有疑似重複資料')),
          for (final group in duplicates)
            ListTile(
                title: Text('${group.first['name']}・${group.first['date']}'),
                subtitle: Text('${group.length} 筆候選'),
                trailing: const Icon(Icons.compare_arrows),
                onTap: busy ? null : () => compare(group)),
        ]));
  }
}

class _CompareCharts extends StatefulWidget {
  const _CompareCharts({required this.group});
  final List<OrganizerRow> group;
  @override
  State<_CompareCharts> createState() => _CompareChartsState();
}

class _CompareChartsState extends State<_CompareCharts> {
  int keep = 0, other = 1;
  bool confirmed = false;
  String summary(Map row) => [
        '${row['name']}・${row['date']}',
        '${row['hourUnknown'] == true ? '時辰不詳' : row['time']}・${row['gender']}・${row['placeName'] ?? row['place'] ?? ''}',
        '分類 ${row['category'] ?? '未分類'}・關係 ${row['relationship'] ?? ''}',
        '標籤 ${(row['tags'] as List? ?? []).join('、')}',
        if (row['notes']?.toString().isNotEmpty == true) '備註 ${row['notes']}',
        if (row['palaceNotes'] is Map)
          '宮位筆記 ${(row['palaceNotes'] as Map).length} 則',
      ].join('\n');

  Widget candidate(String label, int index, ValueChanged<int> select) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          DropdownButton<int>(
              isExpanded: true,
              value: index,
              items: [
                for (var i = 0; i < widget.group.length; i++)
                  DropdownMenuItem(
                      value: i,
                      child: Text('${i + 1}・${widget.group[i]['name']}'))
              ],
              onChanged: (v) => setState(() {
                    select(v!);
                    confirmed = false;
                  })),
          SelectableText(summary(widget.group[index])),
        ],
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('比較並合併命盤'),
        content: SizedBox(
            width: 620,
            child: SingleChildScrollView(
                child: Column(children: [
              LayoutBuilder(builder: (context, constraints) {
                final primary = candidate('主檔（採用此筆資料）', keep, (v) => keep = v);
                final secondary = candidate('併入來源', other, (v) => other = v);
                return constraints.maxWidth < 430
                    ? Column(children: [primary, const Divider(), secondary])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Expanded(child: primary),
                            const SizedBox(width: 16),
                            Expanded(child: secondary)
                          ]);
              }),
              const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                      '採用主檔生辰，合併兩筆的標籤和筆記，並把可確認歸屬的事件與快照移到主檔。次要命盤進回收桶，可單獨復原。')),
              CheckboxListTile(
                  value: confirmed,
                  title: const Text('確認這兩筆是同一人'),
                  onChanged: (v) => setState(() => confirmed = v ?? false)),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
              onPressed: confirmed && keep != other
                  ? () => Navigator.pop(
                      context, (widget.group[keep], widget.group[other]))
                  : null,
              child: const Text('確認合併')),
        ],
      );
}
