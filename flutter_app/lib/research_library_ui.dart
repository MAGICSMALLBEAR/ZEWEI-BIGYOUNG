import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'ai_providers.dart';
import 'chart_import.dart';
import 'chart_list_ui.dart';
import 'dark_adapt.dart';
import 'library_data.dart';
import 'organizer.dart';
import 'research_tools.dart';
import 'search_index.dart';
import 'xlsx_reader.dart';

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

  Future<void> editCard(String id, OrganizerRow existing) async {
    if (busy) return;
    final updated = await showDialog<OrganizerRow>(
        context: context, builder: (_) => _CardEditor(existing: existing));
    if (updated == null || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.write(id, updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('複習卡未更新：$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> toggleArchive(String id, OrganizerRow existing) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final archived = existing['archived'] == true;
      await widget.write(
          id, ResearchTools.updateCard(existing, archived: !archived));
      revealed = null;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('狀態未更新：$e')));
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
        .where((e) {
          final isArchived = e.value['archived'] == true;
          if (filter == '已封存') return isArchived;
          if (isArchived) return false;
          return switch (filter) {
            '到期' => (e.value['due'] as String).compareTo(today) <= 0,
            '錯題本' => e.value['lastResult'] == 'wrong',
            _ => true,
          };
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
              for (final label in ['到期', '錯題本', '全部', '已封存'])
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
                        final isArchived = card['archived'] == true;
                        final intervals = card['customIntervals'] is List
                            ? '・間隔 ${(card['customIntervals'] as List).join('/')}天'
                            : '';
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
                                    '出處 ${card['source']}\n下次 ${card['due']}・已答 ${card['attempts']} 次・錯 ${card['mistakes']} 次$intervals'),
                                if (visible) SelectableText(card['answer']),
                                Wrap(spacing: 8, children: [
                                  if (!visible)
                                    TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => setState(
                                                () => revealed = entry.key),
                                        child: const Text('看答案')),
                                  if (visible && !isArchived) ...[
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
                                  TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => editCard(entry.key, card),
                                      child: const Text('編輯／排程')),
                                  TextButton(
                                      onPressed: busy
                                          ? null
                                          : () =>
                                              toggleArchive(entry.key, card),
                                      child: Text(isArchived ? '解除封存' : '封存')),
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
  const _CardEditor({this.source, this.existing});
  final SearchItem? source;
  final OrganizerRow? existing;
  @override
  State<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<_CardEditor> {
  late final question = TextEditingController(
      text: widget.existing != null
          ? '${widget.existing!['question']}'
          : '${widget.source!.title.trim()}的重點是什麼？');
  late final answer = TextEditingController(
      text: widget.existing != null
          ? '${widget.existing!['answer']}'
          : String.fromCharCodes(widget.source!.text.runes.take(1200)));
  late final due = TextEditingController(
      text: widget.existing != null
          ? '${widget.existing!['due']}'
          : Organizer.today());
  late final intervals = TextEditingController(
      text: widget.existing?['customIntervals'] is List
          ? (widget.existing!['customIntervals'] as List).join(',')
          : '');
  String? errorText;

  @override
  void dispose() {
    question.dispose();
    answer.dispose();
    due.dispose();
    intervals.dispose();
    super.dispose();
  }

  void _shiftDue(int days) {
    final now = DateTime.now();
    due.text =
        Organizer.today(DateTime.utc(now.year, now.month, now.day + days));
    setState(() => errorText = null);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final srcLabel =
        isEdit ? '${widget.existing!['source']}' : widget.source!.source;
    return AlertDialog(
      title: Text(isEdit ? '編輯複習卡與排程' : '確認問答卡'),
      content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(srcLabel),
                TextField(
                    controller: question,
                    maxLength: 300,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: '問題'),
                    onChanged: (_) => setState(() => errorText = null)),
                TextField(
                    controller: answer,
                    maxLength: 3000,
                    maxLines: 5,
                    decoration: const InputDecoration(labelText: '答案'),
                    onChanged: (_) => setState(() => errorText = null)),
                TextField(
                    controller: due,
                    decoration: const InputDecoration(
                        labelText: '下次複習日期（YYYY-MM-DD）'),
                    onChanged: (_) => setState(() => errorText = null)),
                Wrap(spacing: 6, children: [
                  for (final (lbl, d) in [
                    ('今天', 0),
                    ('+3 天', 3),
                    ('+7 天', 7),
                    ('+30 天', 30)
                  ])
                    ActionChip(label: Text(lbl), onPressed: () => _shiftDue(d)),
                ]),
                TextField(
                    controller: intervals,
                    decoration: const InputDecoration(
                        labelText: '自訂複習間隔天數（選填，預設 1,3,7,14,30）',
                        hintText: '例如：1,2,5,10,21'),
                    onChanged: (_) => setState(() => errorText = null)),
                if (errorText != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(errorText!,
                          style: TextStyle(
                              color: dk(const Color(0xFFB3121B)), fontSize: 12))),
              ]))),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: question.text.trim().isEmpty || answer.text.trim().isEmpty
              ? null
              : () {
                  try {
                    final parsedDue = due.text.trim();
                    if (!Organizer.dateOK(parsedDue)) {
                      throw const FormatException('下次複習日期須為有效 YYYY-MM-DD');
                    }
                    final custom =
                        ResearchTools.parseIntervals(intervals.text);
                    if (isEdit) {
                      Navigator.pop(
                        context,
                        ResearchTools.updateCard(
                          widget.existing!,
                          question: question.text,
                          answer: answer.text,
                          due: parsedDue,
                          customIntervals: custom,
                          clearCustomIntervals: custom == null,
                        ),
                      );
                    } else {
                      Navigator.pop(context, {
                        'question': question.text.trim(),
                        'answer': answer.text.trim(),
                        'source': widget.source!.source,
                        'book': widget.source!.book,
                        'page': widget.source!.page,
                        'video': widget.source!.video,
                        'time': widget.source!.time,
                        'streak': 0,
                        'attempts': 0,
                        'mistakes': 0,
                        'lastResult': 'new',
                        'due': parsedDue,
                        if (custom != null) 'customIntervals': custom,
                        'updatedAt': DateTime.now().toUtc().toIso8601String(),
                      });
                    }
                  } catch (e) {
                    setState(() => errorText = e.toString());
                  }
                },
          child: Text(isEdit ? '更新複習卡' : '儲存複習卡'),
        ),
      ],
    );
  }
}

class ChartDataToolsPage extends StatefulWidget {
  const ChartDataToolsPage(
      {super.key,
      required this.library,
      required this.resolvePlace,
      required this.saveCsv,
      required this.merge,
      required this.exportTemplate,
      this.readCsv,
      this.readXlsx,
      this.ai,
      this.categories = const ['其他']});
  final LibraryData Function() library;
  final CsvPlace? Function(String) resolvePlace;
  final Future<void> Function(List<CsvEntry>) saveCsv;
  final Future<void> Function(OrganizerRow keep, OrganizerRow other) merge;
  final Future<void> Function() exportTemplate;
  final Future<String?> Function()? readCsv;
  final Future<Uint8List?> Function()? readXlsx;

  /// 「從截圖辨識」用的 AI 服務（AI 助教設定）；null 時只能貼文字
  final AiSettings? ai;

  /// 「從截圖辨識」確認表可選的分類（內建＋自建）
  final List<String> categories;
  @override
  State<ChartDataToolsPage> createState() => _ChartDataToolsPageState();
}

class _ChartDataToolsPageState extends State<ChartDataToolsPage> {
  final text = TextEditingController();
  List<CsvEntry>? plan;
  XlsxWorkbook? workbook;
  int sheetIndex = 0;
  Map<String, int> columnMap = {};
  String? message;
  bool busy = false;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void _selectSheet(int index) {
    final wb = workbook;
    if (wb == null || index < 0 || index >= wb.sheets.length) return;
    sheetIndex = index;
    final rows = wb.sheets[index].rows;
    columnMap = rows.isEmpty
        ? {}
        : ChartImport.autoMapColumns(rows.first.cells, throwOnDuplicate: false);
    _previewXlsx();
  }

  void _previewXlsx() {
    final wb = workbook;
    if (wb == null) return;
    final sheet = wb.sheets[sheetIndex];
    try {
      plan = ChartImport.previewRows(
        sheet.rows,
        widget.library().records,
        widget.resolvePlace,
        columnMap: columnMap,
        date1904: wb.date1904,
      );
      message = null;
    } catch (e) {
      plan = null;
      message = '無法預覽工作表「${sheet.name}」：$e';
    }
  }

  void preview() {
    setState(() {
      if (workbook != null) {
        _previewXlsx();
        return;
      }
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

  /// 命例清單截圖整批辨識：逐筆確認後帶回 CSV，交給下方預覽
  Future<void> _openListImport() async {
    final csv = await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => ChartListImportPage(ai: widget.ai, categories: widget.categories)));
    if (csv == null || !mounted) return;
    workbook = null;
    text.text = csv;
    preview();
    setState(() => message = '已帶入辨識結果，請檢查下方預覽後按「確認匯入」。');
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
          Text('CSV／Excel（.xlsx）批次匯入',
              style: Theme.of(context).textTheme.titleLarge),
          const Text(
              '支援 UTF-8 CSV 與標準 .xlsx（可選工作表、自動換算 Excel 日期序號與調整欄位對應）。未填出生時間的列會標記時辰不詳。'),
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
                              workbook = null;
                              text.text = input;
                              preview();
                            }
                          }),
                  child: const Text('選擇 CSV 檔')),
            if (widget.readXlsx != null)
              TextButton(
                  onPressed: busy
                      ? null
                      : () => perform(() async {
                            final raw = await widget.readXlsx!();
                            if (raw != null && mounted) {
                              final wb = XlsxReader.parse(raw);
                              final firstNonEmpty = wb.sheets
                                  .indexWhere((s) => s.rows.length >= 2);
                              setState(() {
                                workbook = wb;
                                _selectSheet(
                                    firstNonEmpty >= 0 ? firstNonEmpty : 0);
                              });
                            }
                          }),
                  child: const Text('選擇 Excel (.xlsx)')),
            TextButton.icon(
                key: const ValueKey('data-tools-list-ocr'),
                onPressed: busy ? null : _openListImport,
                icon: const Icon(Icons.document_scanner_outlined, size: 18),
                label: const Text('從截圖／文字辨識')),
          ]),
          if (workbook != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          '已載入 Excel 工作簿（${workbook!.sheets.length} 個工作表${workbook!.date1904 ? '・1904 日期制' : ''}）',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                  workbook = null;
                                  plan = null;
                                  message = null;
                                }),
                        child: const Text('改回 CSV'),
                      ),
                    ]),
                    DropdownButtonFormField<int>(
                      initialValue: sheetIndex,
                      decoration: const InputDecoration(labelText: '選擇工作表'),
                      items: [
                        for (var i = 0; i < workbook!.sheets.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                                '${workbook!.sheets[i].name}（${workbook!.sheets[i].rows.length} 列）'),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (v) => setState(() => _selectSheet(v ?? 0)),
                    ),
                    if (workbook!.sheets[sheetIndex].rows.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text('欄位對應（已自動依標題列配對，可手動調整）',
                          style: TextStyle(fontSize: 12)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final entry in ChartImport.fieldLabels.entries)
                            SizedBox(
                              width: 156,
                              child: DropdownButtonFormField<int?>(
                                key: ValueKey(
                                    'xlsx-col-$sheetIndex-${entry.key}-${columnMap[entry.key]}'),
                                initialValue: columnMap[entry.key],
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: entry.value,
                                  isDense: true,
                                ),
                                items: [
                                  const DropdownMenuItem<int?>(
                                      value: null, child: Text('（未對應）')),
                                  for (var ci = 0;
                                      ci <
                                          workbook!.sheets[sheetIndex].rows
                                              .first.cells.length;
                                      ci++)
                                    DropdownMenuItem<int?>(
                                      value: ci,
                                      child: Text(
                                        '欄${ci + 1}：${workbook!.sheets[sheetIndex].rows.first.cells[ci]}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: busy
                                    ? null
                                    : (v) => setState(() {
                                          if (v == null) {
                                            columnMap.remove(entry.key);
                                          } else {
                                            columnMap[entry.key] = v;
                                          }
                                          _previewXlsx();
                                        }),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ] else ...[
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
          ],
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
