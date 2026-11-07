import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SearchItem {
  SearchItem(this.title, this.text, this.source, this.kinds,
      {this.video, this.time});
  final String title, text, source;
  final Set<String> kinds;
  final int? video;
  final String? time;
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

Future<List<SearchItem>> buildSearchIndex() async {
  final result = <SearchItem>[];
  for (final name in ['kb', 'teachers']) {
    final data =
        jsonDecode(await rootBundle.loadString('assets/$name.json')) as Map;
    for (final raw in data['entries'] as List) {
      final e = raw as Map;
      final title =
          '${e['teacher'] ?? '大耕'}・${e['title'] ?? e['star'] ?? (e['stars'] as List?)?.join('') ?? e['id']} ${e['palace'] ?? e['field'] ?? ''}';
      final body = [
        e['summary'],
        ...(e['text'] is List ? e['text'] as List : []),
        ...(e['notes'] is List ? e['notes'] as List : []),
        e['detail']
      ].whereType<String>().where((s) => s.isNotEmpty).join('\n');
      result.add(SearchItem(
          title, body, sourceText(e), {'星曜', if (e['detail'] != null) '逐字稿'}));
    }
  }
  final patterns =
      jsonDecode(await rootBundle.loadString('assets/patterns.json')) as Map;
  for (final raw in patterns['patterns'] as List) {
    final e = raw as Map;
    result.add(SearchItem('${e['name']}',
        '${e['reading']}\n類型：${e['kind']}', sourceText(e), {'格局'}));
  }
  final lectures =
      jsonDecode(await rootBundle.loadString('assets/lectures.json')) as Map;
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

class ContentSearchPage extends StatefulWidget {
  const ContentSearchPage(
      {super.key, required this.items, required this.onOpen});
  final List<SearchItem> items;
  final void Function(SearchItem) onOpen;
  @override
  State<ContentSearchPage> createState() => _ContentSearchPageState();
}

class _ContentSearchPageState extends State<ContentSearchPage> {
  String query = '', kind = '全部';
  @override
  Widget build(BuildContext context) {
    final found = query.trim().isEmpty
        ? <SearchItem>[]
        : widget.items
            .where((e) =>
                (kind == '全部' || e.kinds.contains(kind)) && e.matches(query))
            .toList();
    return Scaffold(
        appBar: AppBar(title: const Text('教材全文搜尋')),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                      labelText: '搜尋星曜、宮位、課程或逐字稿',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder()),
                  onChanged: (v) => setState(() => query = v))),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final k in ['全部', '課程', '星曜', '格局', '逐字稿'])
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                          label: Text(k),
                          selected: k == kind,
                          onSelected: (_) => setState(() => kind = k))),
              ])),
          Text(query.isEmpty ? '輸入關鍵字；可用空格同時搜尋多個詞。' : '找到 ${found.length} 筆'),
          Expanded(
              child: ListView.builder(
                  itemCount: found.length,
                  itemBuilder: (_, i) {
                    final e = found[i];
                    final token =
                        query.trim().split(RegExp(r'\s+')).first.toLowerCase();
                    final at = e.text.toLowerCase().indexOf(token);
                    final start = at < 40 ? 0 : at - 40;
                    final end = (start + 160).clamp(0, e.text.length);
                    return ListTile(
                        title: Text(e.title),
                        subtitle: Text(
                            '${e.source}\n${e.text.substring(start, end)}${end < e.text.length ? '…' : ''}'),
                        isThreeLine: false,
                        onTap: () => widget.onOpen(e));
                  })),
        ]));
  }
}
