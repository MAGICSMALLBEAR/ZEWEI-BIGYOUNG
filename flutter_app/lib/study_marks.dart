// 講義書籤與劃線、影片時間筆記（與 mobile/study_marks.js 同規則，app/fixtures/study_marks.json 對跑）
// 存在學習資料（LibraryData.learning）：
//   lecture-mark:<冊>:<頁>:<編號>  { kind:'bookmark'|'highlight', book, page, note?, quote?, start?, color?, updatedAt, deleted? }
//   video-note:<集>:<編號>          { episode, seconds, note, updatedAt, deleted? }
// 刪除留下 deleted:true（較新者勝的合併才不會把刪掉的又帶回來）。
import 'dart:math' as math;

typedef MarkEntry = MapEntry<String, Map<String, dynamic>>;

class MarkSpan {
  const MarkSpan(this.text, this.color);
  final String text;
  final String? color;
}

class MarkLocation {
  const MarkLocation(this.status, [this.start = 0, this.end = 0]);
  final String status; // ok／moved／changed
  final int start, end;
}

class StudyMarks {
  static const markPrefix = 'lecture-mark:';
  static const videoNotePrefix = 'video-note:';
  static const colors = ['yellow', 'green', 'pink'];
  static const colorNames = {'yellow': '黃', 'green': '綠', 'pink': '粉'};
  static const maxNote = 1000, maxQuote = 300, maxSeconds = 36000;

  static bool _okTime(Object? v) => v is String && DateTime.tryParse(v) != null;
  static bool _okInt(Object? v, int lo, int hi) => v is int && v >= lo && v <= hi;
  static bool _okNote(Object? v, bool required) => v == null
      ? !required
      : v is String && v.length <= maxNote && (!required || v.trim().isNotEmpty);

  static bool validMark(Object? v) {
    if (v is! Map || !_okTime(v['updatedAt'])) return false;
    final book = v['book'];
    if (book is! String || book.isEmpty || book.length > 40 || !_okInt(v['page'], 0, 100000)) return false;
    if (v['deleted'] != null && v['deleted'] != true) return false;
    if (v['kind'] == 'bookmark') return _okNote(v['note'], false);
    if (v['kind'] != 'highlight') return false;
    final quote = v['quote'];
    return quote is String &&
        quote.isNotEmpty &&
        quote.length <= maxQuote &&
        _okInt(v['start'], 0, 10000000) &&
        colors.contains(v['color']) &&
        _okNote(v['note'], false);
  }

  static bool validVideoNote(Object? v) {
    if (v is! Map || !_okTime(v['updatedAt']) || !_okInt(v['episode'], 1, 999) || !_okInt(v['seconds'], 0, maxSeconds)) {
      return false;
    }
    if (v['deleted'] != null && v['deleted'] != true) return false;
    return _okNote(v['note'], v['deleted'] != true);
  }

  /// 這個鍵是否需要檢查格式；回傳 null 表示不是書籤／影片筆記
  static bool? validEntry(String key, Object? v) {
    if (key.startsWith(markPrefix)) return validMark(v);
    if (key.startsWith(videoNotePrefix)) return validVideoNote(v);
    return null;
  }

  /// 從 hint 附近找 quote：位置吻合 ok、找到別處 moved（取最近的）、找不到 changed
  static MarkLocation locate(String text, String quote, int hint) {
    if (quote.isEmpty) return const MarkLocation('changed');
    if (hint >= 0 && hint + quote.length <= text.length && text.substring(hint, hint + quote.length) == quote) {
      return MarkLocation('ok', hint, hint + quote.length);
    }
    var best = -1;
    for (var i = text.indexOf(quote); i >= 0; i = text.indexOf(quote, i + 1)) {
      if (best < 0 || (i - hint).abs() < (best - hint).abs()) best = i;
    }
    return best < 0 ? const MarkLocation('changed') : MarkLocation('moved', best, best + quote.length);
  }

  /// 畫出劃線用的分段；color 為 null 是沒劃線。重疊時先開始的優先，後面的從前一段結尾接著畫
  static List<MarkSpan> segments(String text, Iterable<Map> marks) {
    final spans = <({int start, int end, String color})>[];
    for (final m in marks) {
      if (m['kind'] != 'highlight' || m['deleted'] == true) continue;
      final at = locate(text, m['quote'] as String, m['start'] as int);
      if (at.status != 'changed') spans.add((start: at.start, end: at.end, color: m['color'] as String));
    }
    spans.sort((a, b) => a.start != b.start ? a.start - b.start : b.end - a.end);
    final out = <MarkSpan>[];
    var pos = 0;
    for (final s in spans) {
      final start = math.max(s.start, pos);
      if (start >= s.end) continue;
      if (start > pos) out.add(MarkSpan(text.substring(pos, start), null));
      out.add(MarkSpan(text.substring(start, s.end), s.color));
      pos = s.end;
    }
    if (pos < text.length || out.isEmpty) out.add(MarkSpan(text.substring(pos), null));
    return out;
  }

  static final _time = RegExp(r'^\s*(?:(\d{1,2}):)?(\d{1,3}):(\d{2})\s*$');

  /// 'm:ss'、'mm:ss'、'h:mm:ss' → 秒；格式不對回傳 null
  static int? parseTime(String? s) {
    final m = _time.firstMatch(s ?? '');
    if (m == null) return null;
    final h = m[1] == null ? 0 : int.parse(m[1]!), mm = int.parse(m[2]!), ss = int.parse(m[3]!);
    if (ss > 59 || (m[1] != null && mm > 59)) return null;
    final total = h * 3600 + mm * 60 + ss;
    return total <= maxSeconds ? total : null;
  }

  static String _p2(int n) => n.toString().padLeft(2, '0');
  static String formatTime(int sec) {
    final h = sec ~/ 3600, m = sec % 3600 ~/ 60, s = sec % 60;
    return h > 0 ? '$h:${_p2(m)}:${_p2(s)}' : '${_p2(m)}:${_p2(s)}';
  }

  static List<MarkEntry> _live(Map learning, String prefix, bool Function(Object?) valid) => [
        for (final e in learning.entries)
          if (e.key is String && (e.key as String).startsWith(prefix) && valid(e.value) && (e.value as Map)['deleted'] != true)
            MapEntry(e.key as String, Map<String, dynamic>.from(e.value as Map))
      ];

  static int _kindOrder(Map a, Map b) => a['kind'] == b['kind'] ? 0 : (a['kind'] == 'bookmark' ? -1 : 1);

  /// 某一頁的書籤與劃線（書籤在前，劃線依位置排序）
  static List<MarkEntry> marksOf(Map learning, String book, int page) =>
      _live(learning, markPrefix, validMark).where((e) => e.value['book'] == book && e.value['page'] == page).toList()
        ..sort((a, b) {
          final k = _kindOrder(a.value, b.value);
          if (k != 0) return k;
          final s = ((a.value['start'] ?? 0) as int) - ((b.value['start'] ?? 0) as int);
          return s != 0 ? s : a.key.compareTo(b.key);
        });

  static List<MarkEntry> allMarks(Map learning) => _live(learning, markPrefix, validMark)
    ..sort((a, b) {
      final bk = (a.value['book'] as String).compareTo(b.value['book'] as String);
      if (bk != 0) return bk;
      final p = (a.value['page'] as int) - (b.value['page'] as int);
      if (p != 0) return p;
      final k = _kindOrder(a.value, b.value);
      if (k != 0) return k;
      final s = ((a.value['start'] ?? 0) as int) - ((b.value['start'] ?? 0) as int);
      return s != 0 ? s : a.key.compareTo(b.key);
    });

  static List<MarkEntry> videoNotes(Map learning, [int? episode]) =>
      _live(learning, videoNotePrefix, validVideoNote).where((e) => episode == null || e.value['episode'] == episode).toList()
        ..sort((a, b) {
          final ep = (a.value['episode'] as int) - (b.value['episode'] as int);
          if (ep != 0) return ep;
          final s = (a.value['seconds'] as int) - (b.value['seconds'] as int);
          return s != 0 ? s : a.key.compareTo(b.key);
        });

  static String _iso(DateTime? now) => (now ?? DateTime.now()).toUtc().toIso8601String();
  static final _rand = math.Random();
  static String _newId(DateTime? now) =>
      (now ?? DateTime.now()).millisecondsSinceEpoch.toRadixString(36) + _rand.nextInt(1679616).toRadixString(36).padLeft(4, '0');

  static String bookmarkKey(String book, int page) => '$markPrefix$book:$page:bm';

  static MarkEntry bookmark(String book, int page, String? note, {DateTime? now}) => MapEntry(bookmarkKey(book, page), {
        'kind': 'bookmark',
        'book': book,
        'page': page,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        'updatedAt': _iso(now),
      });

  /// 新劃線：quote 必須在這一頁的文字裡（取最接近 hint 的位置）
  static MarkEntry highlight(String text, String book, int page, String quote, int hint, String color, String? note,
      {DateTime? now, String? id}) {
    quote = quote.trim();
    if (quote.isEmpty) throw const FormatException('請選取或輸入要劃線的文字');
    if (quote.length > maxQuote) throw const FormatException('劃線文字最多 $maxQuote 字');
    final at = locate(text, quote, hint);
    if (at.status == 'changed') throw const FormatException('這一頁找不到這段文字');
    final n = note?.trim() ?? '';
    return MapEntry('$markPrefix$book:$page:${id ?? _newId(now)}', {
      'kind': 'highlight',
      'book': book,
      'page': page,
      'quote': quote,
      'start': at.start,
      'color': colors.contains(color) ? color : 'yellow',
      if (n.isNotEmpty) 'note': n.length > maxNote ? n.substring(0, maxNote) : n,
      'updatedAt': _iso(now),
    });
  }

  static MarkEntry videoNote(int episode, int seconds, String note, {DateTime? now, String? id}) {
    note = note.trim();
    if (note.isEmpty) throw const FormatException('請輸入筆記');
    if (seconds < 0 || seconds > maxSeconds) throw const FormatException('時間格式不正確');
    return MapEntry('$videoNotePrefix$episode:${id ?? _newId(now)}', {
      'episode': episode,
      'seconds': seconds,
      'note': note.length > maxNote ? note.substring(0, maxNote) : note,
      'updatedAt': _iso(now),
    });
  }

  /// 刪除：留下墓碑（只保留定位欄位）
  static Map<String, dynamic> removed(Map v, {DateTime? now}) => {
        if (v['kind'] != null) ...{'kind': v['kind'], 'book': v['book'], 'page': v['page']} else ...{
          'episode': v['episode'],
          'seconds': v['seconds']
        },
        if (v['kind'] == 'highlight') ...{'quote': v['quote'], 'start': v['start'], 'color': v['color']},
        'deleted': true,
        'updatedAt': _iso(now),
      };

  /// 整理頁「複製成文字」：只有自己的筆記與劃到的短句
  static String asText(Map learning) {
    String line(MarkEntry e) {
      final s = searchEntry(e.key, e.value)!;
      return '・${s.title}：${s.text.replaceAll('\n', '　')}';
    }

    return ['我的書籤與筆記', ...allMarks(learning).map(line), ...videoNotes(learning).map(line)].join('\n');
  }

  /// 跨資料搜尋用的標題、內文與出處；墓碑或其他鍵回傳 null
  static ({String title, String text, Map<String, dynamic> source})? searchEntry(String key, Object? v) {
    if (validEntry(key, v) != true) return null;
    final m = v as Map;
    if (m['deleted'] == true) return null;
    if (key.startsWith(videoNotePrefix)) {
      final t = formatTime(m['seconds'] as int);
      return (title: '影片 第 ${m['episode']} 集 $t', text: m['note'] as String, source: {'video': m['episode'], 'time': t});
    }
    final where = '講義 ${m['book']} p${m['page']}';
    final source = <String, dynamic>{'book': m['book'], 'page': m['page']};
    if (m['kind'] == 'bookmark') return (title: '$where　書籤', text: (m['note'] as String?) ?? where, source: source);
    return (title: '$where　劃線', text: '${m['quote']}${m['note'] == null ? '' : '\n${m['note']}'}', source: source);
  }
}
