import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ai_providers.dart';
import 'chart_list_parser.dart';
import 'dark_adapt.dart';
import 'device_services.dart';
import 'image_prep.dart';
import 'network_request.dart';

/// 命例清單整批辨識：選一張或多張命例列表截圖交給 AI 照抄（或貼上文字），
/// 逐筆確認生辰、選分類後，回傳批次匯入用的 CSV 文字（pop 的值）。
class ChartListImportPage extends StatefulWidget {
  const ChartListImportPage({
    super.key,
    this.ai,
    this.categories = const [ChartListRow.defaultCategory],
    this.pickImage,
    this.clipboardImage,
  });

  /// 目前在「AI 助教」設定的 AI 服務；null 或未設定時只能貼文字
  final AiSettings? ai;

  /// 可選的分類（內建＋自建）
  final List<String> categories;

  /// 測試用：取代原生選圖與剪貼簿圖片
  final Future<Uint8List?> Function()? pickImage, clipboardImage;

  @override
  State<ChartListImportPage> createState() => _ChartListImportPageState();
}

class _ListImage {
  _ListImage(this.image);
  final PreparedImage image;
  bool done = false;
}

class _ChartListImportPageState extends State<ChartListImportPage> {
  final _text = TextEditingController();
  final _images = <_ListImage>[];
  var _rows = <ChartListRow>[];
  bool _aiBusy = false;
  String? _message;
  bool _messageIsError = false;
  RequestCancellation? _aiRequest;
  String _bulkCategory = ChartListRow.defaultCategory;

  List<String> get _categories => {ChartListRow.defaultCategory, ...widget.categories}.toList();

  bool get _hasClipboardImage =>
      widget.clipboardImage != null || (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows);

  @override
  void dispose() {
    _aiRequest?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _say(String msg, {bool error = false}) => setState(() {
        _message = msg;
        _messageIsError = error;
      });

  void _addRows(List<ChartListRow> added, String from) {
    final (rows, dropped) = ChartListParser.merge(_rows, added);
    final count = rows.length - _rows.length;
    setState(() => _rows = rows);
    _say('$from讀到 ${added.length} 筆，新增 $count 筆${dropped > 0 ? '（$dropped 筆與前面重複，已略過）' : ''}。請逐筆核對。');
  }

  Future<void> _loadImage(Future<Uint8List?> Function() source) async {
    Uint8List? bytes;
    try {
      bytes = await source();
    } on MissingPluginException {
      _say('這個平台不支援選取圖片，請改貼文字', error: true);
      return;
    } on PlatformException catch (e) {
      _say(e.message ?? '無法讀取圖片', error: true);
      return;
    }
    if (!mounted) return;
    if (bytes == null || bytes.isEmpty) {
      _say('沒有選取圖片', error: true);
      return;
    }
    try {
      final img = await prepareImageForAi(bytes);
      if (!mounted) return;
      setState(() {
        _images.add(_ListImage(img));
        _message = null;
      });
    } on FormatException catch (e) {
      _say(e.message, error: true);
    }
  }

  /// 依序把還沒辨識的截圖交給 AI；每張的結果併入確認表
  Future<void> _recognize() async {
    final ai = widget.ai;
    final problem = ai == null ? '請先到「AI 助教 → AI 智能問答」設定 AI 服務與金鑰' : ai.problem;
    if (problem != null) {
      _say(problem, error: true);
      return;
    }
    final pending = _images.where((i) => !i.done).toList();
    if (pending.isEmpty || _aiBusy) return;
    final request = RequestCancellation();
    setState(() {
      _aiBusy = true;
      _aiRequest = request;
      _message = null;
    });
    final errors = <String>[];
    final unreadable = <String>[];
    var read = 0, added = 0, dropped = 0;
    for (final img in pending) {
      final n = _images.indexOf(img) + 1;
      final reply = await AiProviders.chat(ai!, [AiMessage('user', chartListAiPrompt, images: [img.image.aiImage])],
          json: true, temperature: 0, maxTokens: 8192, cancellation: request, timeout: const Duration(seconds: 120));
      if (!mounted || _aiRequest != request) return;
      if (reply.error) {
        errors.add('第 $n 張：${reply.text}');
        continue;
      }
      try {
        final a = ChartListParser.parseAiJson(reply.text);
        if (a.unreadable.isNotEmpty) unreadable.add('第 $n 張：${a.unreadable}');
        if (a.rows.isEmpty && a.unreadable.isEmpty) errors.add('第 $n 張沒有讀到命例');
        final (rows, d) = ChartListParser.merge(_rows, a.rows);
        read += a.rows.length;
        added += rows.length - _rows.length;
        dropped += d;
        setState(() {
          _rows = rows;
          img.done = true;
        });
      } on FormatException catch (e) {
        errors.add('第 $n 張：${e.message}');
      }
    }
    setState(() {
      _aiBusy = false;
      _aiRequest = null;
    });
    _say(
      [
        if (read > 0) 'AI 讀到 $read 筆，新增 $added 筆${dropped > 0 ? '（$dropped 筆與前面重複，已略過）' : ''}。請逐筆核對。',
        if (unreadable.isNotEmpty) 'AI 標示看不清楚：${unreadable.join('；')}',
        ...errors,
      ].join('\n'),
      error: errors.isNotEmpty,
    );
  }

  void _cancel() {
    _aiRequest?.cancel();
    setState(() {
      _aiBusy = false;
      _aiRequest = null;
    });
  }

  void _parseText() {
    final rows = ChartListParser.parseText(_text.text);
    if (rows.isEmpty) {
      _say('沒有讀到資料：請一行一人，例如「王小明 男 1990年7月12日 8:30」', error: true);
      return;
    }
    _addRows(rows, '文字');
  }

  void _applyBulkCategory() {
    final n = _rows.where((r) => r.selected).length;
    setState(() {
      for (final r in _rows) {
        if (r.selected) r.category = _bulkCategory;
      }
    });
    _say('已把勾選的 $n 筆設為「$_bulkCategory」。');
  }

  void _submit() {
    Navigator.of(context).pop(ChartListParser.toCsv(_rows));
  }

  Widget _imageSection(ThemeData theme) {
    final ai = widget.ai;
    final label = ai?.provider.label ?? 'AI 服務';
    final noVision = ai != null && !ai.provider.supportsVision;
    final pending = _images.where((i) => !i.done).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        OutlinedButton.icon(
          key: const ValueKey('list-pick-image'),
          onPressed: _aiBusy ? null : () => _loadImage(widget.pickImage ?? DeviceServices.readImage),
          icon: const Icon(Icons.image_outlined, size: 18),
          label: const Text('選擇截圖'),
        ),
        if (_hasClipboardImage)
          OutlinedButton.icon(
            key: const ValueKey('list-paste-image'),
            onPressed: _aiBusy ? null : () => _loadImage(widget.clipboardImage ?? DeviceServices.readClipboardImage),
            icon: const Icon(Icons.content_paste_go, size: 18),
            label: const Text('貼上截圖'),
          ),
      ]),
      if (_images.isNotEmpty) ...[
        const SizedBox(height: 8),
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _images.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final img = _images[i];
              return Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.memory(img.image.png,
                      key: ValueKey('list-thumb-$i'), height: 128, fit: BoxFit.contain, gaplessPlayback: true),
                ),
                Positioned(
                  left: 2,
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    color: img.done ? dk(Colors.green.shade700) : Colors.black54,
                    child: Text(img.done ? '第 ${i + 1} 張・已辨識' : '第 ${i + 1} 張',
                        style: const TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton.filledTonal(
                    visualDensity: VisualDensity.compact,
                    tooltip: '移除這張',
                    onPressed: _aiBusy ? null : () => setState(() => _images.removeAt(i)),
                    icon: const Icon(Icons.close, size: 16),
                  ),
                ),
              ]);
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          ai == null || ai.problem != null
              ? '還沒設定 AI 服務：請先到「AI 助教 → AI 智能問答」填好金鑰，或改用下方貼上文字。'
              : noVision
                  ? '目前選的 $label 不收圖片，請到 AI 助教改選支援看圖的服務（如 OpenAI、Claude、Gemini、OpenRouter 等）。'
                  : '按下後截圖會送到 $label（${ai.resolvedModel}）照抄文字，清單上所有人的姓名與生辰都會送出；'
                      '不想送出的列請先裁掉。送出前已縮小並去除拍攝位置等中繼資料。',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          FilledButton.tonalIcon(
            key: const ValueKey('list-ai'),
            onPressed: _aiBusy || noVision || pending == 0 ? null : _recognize,
            icon: _aiBusy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome, size: 18),
            label: Text(_aiBusy ? '辨識中…' : (pending == 0 ? '截圖都已辨識' : '用 AI 辨識 $pending 張')),
          ),
          if (_aiBusy) TextButton(onPressed: _cancel, child: const Text('停止')),
        ]),
      ],
    ]);
  }

  Widget _textSection() => ExpansionTile(
        key: const ValueKey('list-text-section'),
        tilePadding: EdgeInsets.zero,
        title: const Text('或貼上文字（一行一人）'),
        subtitle: const Text('Windows 剪取工具「文字動作」、iPhone 原況文字等抄出來的字，不必送給 AI'),
        children: [
          TextField(
            key: const ValueKey('list-text'),
            controller: _text,
            minLines: 4,
            maxLines: 10,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '王小明 男 1990年7月12日 8:30 無\n陳小華 女 1985/3/1 22:05',
            ),
          ),
          Row(children: [
            TextButton.icon(
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (data?.text != null) _text.text = data!.text!;
              },
              icon: const Icon(Icons.content_paste, size: 18),
              label: const Text('貼上剪貼簿'),
            ),
            const Spacer(),
            FilledButton.tonal(key: const ValueKey('list-parse-text'), onPressed: _parseText, child: const Text('解析文字')),
          ]),
        ],
      );

  Widget _bulkBar(ThemeData theme) {
    final selected = _rows.where((r) => r.selected).length;
    final bad = _rows.where((r) => r.selected && !r.ok).length;
    final allSelected = _rows.isNotEmpty && selected == _rows.length;
    return Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text('共 ${_rows.length} 筆，勾選 $selected 筆${bad > 0 ? '，其中 $bad 筆需修正' : ''}',
          style: TextStyle(fontWeight: FontWeight.bold, color: bad > 0 ? dk(Colors.red.shade700) : null)),
      TextButton(
        onPressed: () => setState(() {
          for (final r in _rows) {
            r.selected = !allSelected;
          }
        }),
        child: Text(allSelected ? '全不選' : '全選'),
      ),
      const Text('勾選的設為'),
      DropdownButton<String>(
        key: const ValueKey('list-bulk-category'),
        value: _bulkCategory,
        items: [for (final c in _categories) DropdownMenuItem(value: c, child: Text(c))],
        onChanged: (v) => setState(() => _bulkCategory = v ?? ChartListRow.defaultCategory),
      ),
      OutlinedButton(
          key: const ValueKey('list-bulk-apply'), onPressed: selected == 0 ? null : _applyBulkCategory, child: const Text('套用分類')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = _rows.where((r) => r.selected && r.ok).length;
    final bad = _rows.where((r) => r.selected && !r.ok).length;
    return Scaffold(
      appBar: AppBar(title: const Text('從截圖整批辨識命例')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(
          '選擇其他排盤軟體「命例列表」的截圖（清單較長可截多張，重疊的列會自動略過），交給 AI 逐列照抄；也可以貼上文字。'
          '生辰當國曆、鐘錶時間，不校正真太陽時；明寫「農曆」的列會換算成國曆。逐筆核對、選好分類後帶入批次匯入，沒選的歸「其他」。',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        _imageSection(theme),
        _textSection(),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(_message!,
                key: const ValueKey('list-message'),
                style: TextStyle(color: _messageIsError ? dk(Colors.red.shade700) : dk(Colors.green.shade800))),
          ),
        if (_rows.isNotEmpty) ...[
          const Divider(),
          _bulkBar(theme),
          for (final row in _rows)
            _RowEditor(
              key: ObjectKey(row),
              row: row,
              categories: _categories,
              onChanged: () => setState(() {}),
              onRemove: () => setState(() => _rows.remove(row)),
            ),
        ],
      ]),
      bottomNavigationBar: _rows.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      bad > 0 ? '勾選的列有 $bad 筆需修正，或取消勾選後再帶入' : '帶入後會在批次匯入頁預覽，確認後才寫入命例庫',
                      style: TextStyle(fontSize: 12, color: bad > 0 ? dk(Colors.red.shade700) : null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('list-submit'),
                    onPressed: bad > 0 || ready == 0 ? null : _submit,
                    child: Text('帶入批次匯入（$ready 筆）'),
                  ),
                ]),
              ),
            ),
    );
  }
}

/// 確認表的一列：勾選、姓名、性別、國曆日期、時間、分類，以及問題與原文
class _RowEditor extends StatefulWidget {
  const _RowEditor({super.key, required this.row, required this.categories, required this.onChanged, required this.onRemove});
  final ChartListRow row;
  final List<String> categories;
  final VoidCallback onChanged, onRemove;

  @override
  State<_RowEditor> createState() => _RowEditorState();
}

class _RowEditorState extends State<_RowEditor> {
  late final _name = TextEditingController(text: widget.row.name);
  late final _date =
      TextEditingController(text: widget.row.date == null ? '' : ChartListParser.ymd(widget.row.date!));
  late final _time = TextEditingController(text: widget.row.timeText);

  @override
  void dispose() {
    _name.dispose();
    _date.dispose();
    _time.dispose();
    super.dispose();
  }

  void _edit(void Function(ChartListRow r) change) {
    change(widget.row);
    widget.onChanged();
  }

  Widget _field(String label, TextEditingController c, double width, ValueChanged<String> onChanged,
          {String? hint, bool warn = false, Key? key}) =>
      SizedBox(
        width: width,
        child: TextField(
          key: key,
          controller: c,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            isDense: true,
            border: const OutlineInputBorder(),
            enabledBorder: warn ? OutlineInputBorder(borderSide: BorderSide(color: dk(Colors.orange.shade700))) : null,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final problems = r.problems;
    final theme = Theme.of(context);
    final idx = widget.categories.contains(r.category) ? r.category : ChartListRow.defaultCategory;
    final birthUnsure = r.unsure.contains('birth');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: r.selected && problems.isNotEmpty ? dk(Colors.red.shade400) : theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Checkbox(value: r.selected, onChanged: (v) => _edit((r) => r.selected = v ?? false)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _field('姓名', _name, 130, (v) => _edit((r) => r.name = v.trim()), warn: r.unsure.contains('name')),
                SegmentedButton<String>(
                  segments: const [ButtonSegment(value: '男', label: Text('男')), ButtonSegment(value: '女', label: Text('女'))],
                  selected: {if (r.gender != null) r.gender!},
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  style: r.unsure.contains('gender')
                      ? SegmentedButton.styleFrom(side: BorderSide(color: dk(Colors.orange.shade700)))
                      : null,
                  onSelectionChanged: (s) => _edit((r) => r.gender = s.isEmpty ? null : s.first),
                ),
                _field('國曆日期', _date, 130, (v) {
                  _edit((r) {
                    final d = ChartListParser.parseYmd(v);
                    r.date = d;
                    r.badDate = v.trim().isNotEmpty && d == null;
                  });
                }, hint: 'YYYY-MM-DD', warn: birthUnsure),
                _field('時間', _time, 90, (v) {
                  _edit((r) {
                    final t = ChartListParser.parseHm(v);
                    r.hour = t?.$1;
                    r.minute = t?.$2;
                    r.badTime = v.trim().isNotEmpty && t == null;
                  });
                }, hint: '不詳留空', warn: birthUnsure),
                DropdownButton<String>(
                  value: idx,
                  items: [for (final c in widget.categories) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => _edit((r) => r.category = v ?? ChartListRow.defaultCategory),
                ),
              ]),
              const SizedBox(height: 4),
              if (problems.isNotEmpty)
                Text(problems.join('、'), style: TextStyle(fontSize: 12, color: dk(Colors.red.shade700))),
              if (r.unsure.isNotEmpty)
                Text(
                    'AI 看不清楚：${r.unsure.map((u) => const {'name': '姓名', 'gender': '性別', 'birth': '生辰'}[u]).join('、')}，請對照截圖',
                    style: TextStyle(fontSize: 12, color: dk(Colors.orange.shade800))),
              for (final n in r.notes) Text(n, style: TextStyle(fontSize: 12, color: dk(Colors.orange.shade800))),
              if (r.timeText.isEmpty && !r.badTime)
                Text('沒有時間，會匯入為時辰不詳', style: TextStyle(fontSize: 12, color: theme.hintColor)),
              Text('原文：${r.source}${r.note.isNotEmpty ? '　備註：${r.note}' : ''}',
                  style: TextStyle(fontSize: 12, color: theme.hintColor)),
            ]),
          ),
          IconButton(tooltip: '刪除這筆', onPressed: widget.onRemove, icon: const Icon(Icons.delete_outline)),
        ]),
      ),
    );
  }
}
