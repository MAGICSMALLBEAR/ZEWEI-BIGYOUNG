import 'dark_adapt.dart';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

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

/// 講義頁檢視：可翻上一頁、下一頁（只跳有文字的頁）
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
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final i = pages.indexOf(current);
      final body = lp.text(book, current);
      return AlertDialog(
        title: Text('${lp.teacher(book)}講義 $book　第 $current 頁', style: const TextStyle(fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SelectableText(body ?? '這一頁沒有可辨識的文字（可能是範例盤或插圖）。',
                  style: const TextStyle(fontSize: 14, height: 1.6)),
              const SizedBox(height: 10),
              Text('OCR 辨識文字：圖表、命盤與排版可能錯亂，以原講義為準。',
                  style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: i > 0 ? () => setState(() => current = pages[i - 1]) : null,
              child: const Text('上一頁')),
          TextButton(
              onPressed: i >= 0 && i < pages.length - 1
                  ? () => setState(() => current = pages[i + 1])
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
