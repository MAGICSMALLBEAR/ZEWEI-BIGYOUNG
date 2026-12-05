import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'study_marks.dart';

/// 講義逐頁 OCR 文字（assets/lecture_pages.json，由 tools/build_lecture_pages.py 產生）。
/// 第一次點「講義 pN」時才載入。
class LecturePages {
  LecturePages._(this._books);
  final Map<String, dynamic> _books;

  static Future<LecturePages>? _loading;

  static Future<LecturePages> load([AssetBundle? bundle]) =>
      _loading ??= (bundle ?? rootBundle).loadString('assets/lecture_pages.json').then(
          (s) => LecturePages._((jsonDecode(s) as Map<String, dynamic>)['books'] as Map<String, dynamic>));

  /// 測試用：清掉快取
  @visibleForTesting
  static void reset() => _loading = null;

  Map<String, dynamic>? _book(String book) => _books[book] as Map<String, dynamic>?;

  String teacher(String book) => (_book(book)?['teacher'] ?? '') as String;

  /// 有文字的頁碼（遞增）
  List<int> pagesOf(String book) => [
        for (final k in ((_book(book)?['pages'] as Map?)?.keys ?? const <String>[]))
          int.parse(k as String)
      ]..sort();

  String? text(String book, int page) => (_book(book)?['pages'] as Map?)?['$page'] as String?;
}

/// 講義書籤與劃線要讀寫學習資料；主畫面啟動時設定（沒設定時不顯示書籤、劃線）
class LectureMarkHost {
  LectureMarkHost({required this.learning, required this.save});
  final Map<String, dynamic> Function() learning;
  final Future<void> Function() save;
  static LectureMarkHost? current;
}

const markColors = {'yellow': Color(0xFFFFE58A), 'green': Color(0xFFBDE8C0), 'pink': Color(0xFFF7C6D9)};

/// 劃線（或改附註）的對話框；check 回傳錯誤訊息時不關閉；回傳 null 表示取消
Future<({String quote, String color, String note})?> showHighlightDialog(BuildContext context,
    {required String quote,
    String color = 'yellow',
    String note = '',
    bool editQuote = true,
    String? Function(String quote)? check}) {
  final q = TextEditingController(text: quote), n = TextEditingController(text: note);
  var c = color;
  String? error;
  return showDialog<({String quote, String color, String note})>(
    context: context,
    builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
              title: Text(editQuote ? '劃線' : '劃線附註'),
              content: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextField(
                    key: const ValueKey('lecture-hl-quote'),
                    controller: q,
                    enabled: editQuote,
                    maxLines: 3,
                    minLines: 1,
                    maxLength: StudyMarks.maxQuote,
                    decoration: const InputDecoration(labelText: '劃線文字（先在講義上選取，或輸入本頁的一段字）'),
                  ),
                  Wrap(spacing: 6, children: [
                    for (final e in markColors.entries)
                      ChoiceChip(
                        key: ValueKey('lecture-hl-color-${e.key}'),
                        avatar: CircleAvatar(backgroundColor: e.value, radius: 8),
                        label: Text(StudyMarks.colorNames[e.key]!),
                        selected: c == e.key,
                        onSelected: (_) => setState(() => c = e.key),
                      ),
                  ]),
                  TextField(
                    key: const ValueKey('lecture-hl-note'),
                    controller: n,
                    maxLines: 4,
                    minLines: 1,
                    maxLength: StudyMarks.maxNote,
                    decoration: const InputDecoration(labelText: '附註（可留空）'),
                  ),
                  if (error != null) Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ]),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
                FilledButton(
                  key: const ValueKey('lecture-hl-save'),
                  onPressed: () {
                    final problem = check?.call(q.text);
                    if (problem != null) return setState(() => error = problem);
                    Navigator.pop(ctx, (quote: q.text, color: c, note: n.text));
                  },
                  child: const Text('儲存'),
                ),
              ],
            )),
  );
}

Future<String?> _askBookmarkNote(BuildContext context, String note) {
  final n = TextEditingController(text: note);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('書籤附註'),
      content: TextField(
          key: const ValueKey('lecture-bm-note'),
          controller: n,
          maxLines: 3,
          minLines: 1,
          maxLength: StudyMarks.maxNote,
          decoration: const InputDecoration(labelText: '為什麼要回來看這頁（可留空）')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(
            key: const ValueKey('lecture-bm-save'), onPressed: () => Navigator.pop(ctx, n.text), child: const Text('儲存')),
      ],
    ),
  );
}

/// 講義頁檢視：可翻上一頁、下一頁（只跳有文字的頁）；有 LectureMarkHost 時可加書籤、劃線
Future<void> showLecturePage(BuildContext context, String book, int page) async {
  final LecturePages lp;
  try {
    lp = await LecturePages.load(DefaultAssetBundle.of(context));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('講義文字載入失敗：$e')));
    }
    return;
  }
  if (!context.mounted) return;
  final pages = lp.pagesOf(book);
  var current = page;
  TextSelection? selection;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final i = pages.indexOf(current);
      final body = lp.text(book, current);
      final host = LectureMarkHost.current;
      final marks = host == null ? const <MarkEntry>[] : StudyMarks.marksOf(host.learning(), book, current);
      final bm = marks.where((e) => e.value['kind'] == 'bookmark').firstOrNull;
      final highlights = marks.where((e) => e.value['kind'] == 'highlight').toList();
      Future<void> put(String key, Map<String, dynamic> value) async {
        host!.learning()[key] = value;
        await host.save();
        setState(() {});
      }

      Future<void> addHighlight() async {
        final sel = selection;
        final text = body ?? '';
        final hint = sel?.start ?? 0;
        final picked = sel != null && sel.isValid && !sel.isCollapsed && sel.end <= text.length
            ? text.substring(sel.start, sel.end)
            : '';
        final r = await showHighlightDialog(ctx, quote: picked, check: (q) {
          try {
            StudyMarks.highlight(text, book, current, q, hint, 'yellow', null);
            return null;
          } on FormatException catch (e) {
            return e.message;
          }
        });
        if (r == null) return;
        final e = StudyMarks.highlight(text, book, current, r.quote, hint, r.color, r.note);
        selection = null;
        await put(e.key, e.value);
      }

      Future<void> editMark(MarkEntry e) async {
        if (e.value['kind'] == 'bookmark') {
          final note = await _askBookmarkNote(ctx, (e.value['note'] as String?) ?? '');
          if (note != null) await put(e.key, StudyMarks.bookmark(book, current, note).value);
          return;
        }
        final r = await showHighlightDialog(ctx,
            quote: e.value['quote'] as String,
            color: e.value['color'] as String,
            note: (e.value['note'] as String?) ?? '',
            editQuote: false);
        if (r == null) return;
        final note = r.note.trim();
        await put(e.key, {
          for (final kv in e.value.entries)
            if (kv.key != 'note') kv.key: kv.value,
          'color': r.color,
          if (note.isNotEmpty) 'note': note,
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
        });
      }

      final dark = Theme.of(ctx).brightness == Brightness.dark;
      final spans = [
        for (final s in StudyMarks.segments(body ?? '', highlights.map((e) => e.value)))
          TextSpan(
              text: s.text,
              style: s.color == null
                  ? null
                  : TextStyle(backgroundColor: markColors[s.color], color: dark ? Colors.black : null)),
      ];
      return AlertDialog(
        title: Row(children: [
          Expanded(child: Text('${lp.teacher(book)}講義 $book　第 $current 頁', style: const TextStyle(fontSize: 16))),
          if (host != null)
            IconButton(
              key: const ValueKey('lecture-bookmark'),
              tooltip: bm == null ? '加書籤' : '移除書籤',
              icon: Icon(bm == null ? Icons.bookmark_border : Icons.bookmark),
              onPressed: () {
                if (bm == null) {
                  final e = StudyMarks.bookmark(book, current, null);
                  put(e.key, e.value);
                } else {
                  put(bm.key, StudyMarks.removed(bm.value));
                }
              },
            ),
        ]),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (body == null)
                const SelectableText('這一頁沒有可辨識的文字（可能是範例盤或插圖）。', style: TextStyle(fontSize: 14, height: 1.6))
              else
                SelectableText.rich(
                  TextSpan(children: spans),
                  key: const ValueKey('lecture-text'),
                  style: const TextStyle(fontSize: 14, height: 1.6),
                  onSelectionChanged: (sel, _) => selection = sel,
                ),
              const SizedBox(height: 10),
              Text('OCR 辨識文字：圖表、命盤與排版可能錯亂，以原講義為準。',
                  style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
              if (marks.isNotEmpty) ...[
                const Divider(),
                Text('本頁書籤與劃線',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: dk(const Color(0xFF6B3FA0)))),
                for (final (n, e) in marks.indexed)
                  Row(key: ValueKey('lecture-mark-$n'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, right: 6),
                      child: e.value['kind'] == 'bookmark'
                          ? const Icon(Icons.bookmark, size: 16)
                          : CircleAvatar(backgroundColor: markColors[e.value['color']], radius: 7),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text.rich(
                            TextSpan(children: [
                              TextSpan(text: e.value['kind'] == 'bookmark' ? '書籤' : '「${e.value['quote']}」'),
                              if (e.value['kind'] == 'highlight' &&
                                  StudyMarks.locate(body ?? '', e.value['quote'] as String, e.value['start'] as int).status ==
                                      'changed')
                                TextSpan(text: '（原文已變動，找不到這段）', style: TextStyle(color: dk(const Color(0xFFB3261E)))),
                              if (e.value['note'] != null)
                                TextSpan(text: '\n${e.value['note']}', style: TextStyle(color: dk(const Color(0xFF14508C)))),
                            ]),
                            style: const TextStyle(fontSize: 12, height: 1.5)),
                      ),
                    ),
                    IconButton(
                      key: ValueKey('lecture-mark-edit-$n'),
                      tooltip: '附註',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_note, size: 18),
                      onPressed: () => editMark(e),
                    ),
                    IconButton(
                      key: ValueKey('lecture-mark-del-$n'),
                      tooltip: '刪除',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () => put(e.key, StudyMarks.removed(e.value)),
                    ),
                  ]),
              ],
            ]),
          ),
        ),
        actions: [
          if (host != null && body != null)
            TextButton.icon(
                key: const ValueKey('lecture-highlight'),
                onPressed: addHighlight,
                icon: const Icon(Icons.border_color, size: 18),
                label: const Text('劃線')),
          TextButton(
              onPressed: i > 0
                  ? () => setState(() {
                        current = pages[i - 1];
                        selection = null;
                      })
                  : null,
              child: const Text('上一頁')),
          TextButton(
              onPressed: i >= 0 && i < pages.length - 1
                  ? () => setState(() {
                        current = pages[i + 1];
                        selection = null;
                      })
                  : null,
              child: const Text('下一頁')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('關閉')),
        ],
      );
    }),
  );
}

/// 教材出處：講義顯示「pN」頁碼鈕（開講義頁），影片顯示「▶ 第 N 集 mm:ss」（跳播）
class SourceLinks extends StatelessWidget {
  const SourceLinks({super.key, required this.source, this.teacher, this.onPlayVideo});

  final Map source;

  /// source 沒寫老師時用（大耕 kb.json 只有 book、page）
  final String? teacher;
  final void Function(int video, String time)? onPlayVideo;

  static TextStyle get _grey => TextStyle(fontSize: 11, color: dk(const Color(0xFF9A9388)));
  static TextStyle get _link => TextStyle(fontSize: 11, color: dk(const Color(0xFF6B3FA0)), fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final who = (source['teacher'] ?? teacher ?? '') as String;
    final book = source['book'] as String?;
    final video = source['video'] as int?;
    final time = source['time'] as String?;
    final pages = <int>[
      ...((source['pages'] as List?)?.cast<int>() ?? [if (source['page'] is int) source['page'] as int])
    ];

    Widget link(String label, VoidCallback onTap, {String? key}) => InkWell(
          key: key == null ? null : ValueKey(key),
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: Text(label, style: _link),
          ),
        );

    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 2, children: [
      if (book != null) ...[
        Text('$who $book', style: _grey),
        for (final p in pages)
          link('講義 p$p', () => showLecturePage(context, book, p), key: 'lecture-$book-$p'),
      ] else if (video != null) ...[
        if (time != null && onPlayVideo != null)
          link('▶ $who 第 $video 集 $time', () => onPlayVideo!(video, time), key: 'video-$video-$time')
        else
          Text('$who 第 $video 集${time == null ? '' : ' $time'}', style: _grey),
      ] else
        Text(who, style: _grey),
    ]);
  }
}
