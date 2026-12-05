import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'search_index.dart';

export 'search_index.dart';

Future<List<SearchItem>> buildSearchIndex() async {
  Future<Map> load(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/$name.json')) as Map;
  return searchIndexFrom(await load('kb'), await load('teachers'), await load('patterns'), await load('lectures'));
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
