// 我的書籤與筆記：講義書籤、劃線與影片時間筆記的整理頁（與 PWA app.js openStudyMarks 同版面）
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'lecture_pages.dart';
import 'study_marks.dart';

/// 影片筆記：時間預設帶入該節起點，±10 秒、±1 分快速調整；回傳 null 表示取消
Future<({int seconds, String note})?> showVideoNoteDialog(BuildContext context, int episode, int start) {
  final t = TextEditingController(text: StudyMarks.formatTime(start)), n = TextEditingController();
  String? error;
  return showDialog<({int seconds, String note})>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      void shift(int d) {
        final s = ((StudyMarks.parseTime(t.text) ?? start) + d).clamp(0, StudyMarks.maxSeconds);
        setState(() => t.text = StudyMarks.formatTime(s));
      }

      return AlertDialog(
        title: Text('第 $episode 集　記一筆'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              key: const ValueKey('video-note-time'),
              controller: t,
              keyboardType: TextInputType.datetime,
              decoration: const InputDecoration(labelText: '影片時間（分:秒，超過一小時寫 時:分:秒）'),
            ),
            Wrap(spacing: 4, children: [
              for (final (d, label) in const [(-60, '−1 分'), (-10, '−10 秒'), (10, '+10 秒'), (60, '+1 分')])
                OutlinedButton(
                    key: ValueKey('video-note-shift$d'),
                    style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () => shift(d),
                    child: Text(label)),
            ]),
            TextField(
              key: const ValueKey('video-note-text'),
              controller: n,
              maxLines: 4,
              minLines: 2,
              maxLength: StudyMarks.maxNote,
              decoration: const InputDecoration(labelText: '筆記'),
            ),
            if (error != null) Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            key: const ValueKey('video-note-save'),
            onPressed: () {
              final s = StudyMarks.parseTime(t.text);
              if (s == null) return setState(() => error = '時間格式不正確，例如 12:34 或 1:02:03');
              if (n.text.trim().isEmpty) return setState(() => error = '請輸入筆記');
              Navigator.pop(ctx, (seconds: s, note: n.text));
            },
            child: const Text('儲存'),
          ),
        ],
      );
    }),
  );
}

class StudyMarksPage extends StatefulWidget {
  const StudyMarksPage({super.key, required this.learning, required this.save, required this.playVideo});

  final Map<String, dynamic> Function() learning;
  final Future<void> Function() save;
  final void Function(int episode, String time) playVideo;

  @override
  State<StudyMarksPage> createState() => _StudyMarksPageState();
}

class _StudyMarksPageState extends State<StudyMarksPage> {
  static const filters = ['全部', '書籤', '劃線', '影片'];
  var filter = '全部';

  @override
  Widget build(BuildContext context) {
    final l = widget.learning();
    final marks = StudyMarks.allMarks(l), videos = StudyMarks.videoNotes(l);
    final rows = switch (filter) {
      '書籤' => marks.where((e) => e.value['kind'] == 'bookmark').toList(),
      '劃線' => marks.where((e) => e.value['kind'] == 'highlight').toList(),
      '影片' => videos,
      _ => [...marks, ...videos],
    };
    return Scaffold(
      appBar: AppBar(title: const Text('我的書籤與筆記'), actions: [
        IconButton(
          key: const ValueKey('study-marks-copy'),
          tooltip: '複製成文字',
          icon: const Icon(Icons.copy_all),
          onPressed: marks.isEmpty && videos.isEmpty
              ? null
              : () async {
                  await Clipboard.setData(ClipboardData(text: StudyMarks.asText(l)));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已複製書籤與筆記')));
                  }
                },
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Text('講義書籤 ${marks.where((e) => e.value['kind'] == 'bookmark').length}、劃線 ${marks.where((e) => e.value['kind'] == 'highlight').length}、影片筆記 ${videos.length}。'
            '在講義頁按「劃線」或書籤鈕，在課程分節按「記一筆」新增；會包含在完整備份與 WebDAV 同步。',
            style: const TextStyle(fontSize: 12)),
        Wrap(spacing: 6, children: [
          for (final f in filters)
            ChoiceChip(
                key: ValueKey('study-marks-filter-$f'),
                label: Text(f),
                selected: filter == f,
                onSelected: (_) => setState(() => filter = f)),
        ]),
        if (rows.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Text('還沒有符合的書籤或筆記。')),
        for (final e in rows) _tile(e),
      ]),
    );
  }

  Widget _tile(MarkEntry e) {
    final s = StudyMarks.searchEntry(e.key, e.value)!;
    final v = e.value;
    final lead = v['kind'] == 'bookmark'
        ? const Icon(Icons.bookmark)
        : v['kind'] == 'highlight'
            ? CircleAvatar(backgroundColor: markColors[v['color']], radius: 10)
            : const Icon(Icons.play_circle_outline);
    return ListTile(
      key: ValueKey('study-mark-${e.key}'),
      contentPadding: EdgeInsets.zero,
      leading: lead,
      title: Text(s.title, style: const TextStyle(fontSize: 14)),
      subtitle: Text(s.text, style: TextStyle(fontSize: 12, color: dk(const Color(0xFF14508C)))),
      onTap: () async {
        if (v['kind'] == null) {
          widget.playVideo(v['episode'] as int, StudyMarks.formatTime(v['seconds'] as int));
          return;
        }
        await showLecturePage(context, v['book'] as String, v['page'] as int);
        if (mounted) setState(() {});
      },
      trailing: IconButton(
        key: ValueKey('study-mark-del-${e.key}'),
        tooltip: '刪除',
        icon: const Icon(Icons.delete_outline),
        onPressed: () async {
          widget.learning()[e.key] = StudyMarks.removed(v);
          await widget.save();
          if (mounted) setState(() {});
        },
      ),
    );
  }
}
