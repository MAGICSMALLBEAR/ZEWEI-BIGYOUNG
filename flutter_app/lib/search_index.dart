// 教材全文搜尋的索引與比對（純 Dart，可在 tool/ 匯出對照資料）
class SearchItem {
  SearchItem(this.title, this.text, this.source, this.kinds,
      {this.video, this.time, this.book, this.page});
  final String title, text, source;
  final Set<String> kinds;
  final int? video;
  final String? time;
  final String? book;
  final int? page;
  bool matches(String query) => query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .every((w) => '$title $text $source'.toLowerCase().contains(w));
}

String sourceText(Map raw) {
  final s = raw['source'] is Map ? raw['source'] as Map : raw;
  if (s['book'] != null) {
    return '${s['teacher'] ?? raw['teacher'] ?? ''} ${s['book']} p${s['page'] ?? (s['pages'] as List?)?.join('、') ?? ''}'
        .trim();
  }
  return '${s['teacher'] ?? raw['teacher'] ?? ''}${s['video'] == null ? '' : ' 影片 ${s['video']} ${s['time'] ?? ''}'}'
      .trim();
}

/// 由教材資料建搜尋索引（kb、teachers、patterns、lectures 四份 JSON）；PWA 的 learn.js 與此對跑
List<SearchItem> searchIndexFrom(
    Map kb, Map teachers, Map patterns, Map lectures) {
  final result = <SearchItem>[];
  for (final data in [kb, teachers]) {
    for (final raw in data['entries'] as List) {
      final e = raw as Map;
      final citation = e['source'] is Map ? e['source'] as Map : e;
      final title =
          '${e['teacher'] ?? '大耕'}・${e['title'] ?? e['star'] ?? (e['stars'] as List?)?.join('') ?? e['id']} ${e['palace'] ?? e['field'] ?? ''}';
      final body = [
        e['summary'],
        ...(e['text'] is List ? e['text'] as List : []),
        ...(e['notes'] is List ? e['notes'] as List : []),
        e['detail']
      ].whereType<String>().where((s) => s.isNotEmpty).join('\n');
      result.add(SearchItem(
          title, body, sourceText(e), {'星曜', if (e['detail'] != null) '逐字稿'},
          video: citation['video'] as int?,
          time: citation['time'] as String?,
          book: citation['book'] as String?,
          page: citation['page'] as int? ??
              (citation['pages'] as List?)?.whereType<int>().firstOrNull));
    }
  }
  for (final raw in patterns['patterns'] as List) {
    final e = raw as Map;
    result.add(SearchItem('${e['name']}', '${e['reading']}\n類型：${e['kind']}',
        sourceText(e), {'格局'}));
  }
  for (final raw in lectures['episodes'] as List) {
    final e = raw as Map;
    for (final rawSection in e['sections'] as List) {
      final s = rawSection as Map;
      result.add(SearchItem(
          '第 ${e['lesson']} 節 ${e['title']}・${s['title']}',
          '${e['summary']}\n${(s['points'] as List).join('\n')}',
          '吳明光 影片 ${e['video']} ${s['time']}',
          {'課程'},
          video: e['video'] as int,
          time: s['time'] as String));
    }
  }
  return result;
}
