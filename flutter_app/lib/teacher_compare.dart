/// 三師說法對照（F8）：同一個盤面現象（某星／某化在某宮）並列大耕、簡少年、吳明光的說法，
/// 標出「一致／分歧／各有側重」、共同提到的面向與詞。資料由 tools/build_teacher_compare.py 產生
/// （assets/teacher_compare.json，PWA 用同一份 mobile/teacher_compare.json），吉凶傾向是依關鍵詞自動判讀。
///
/// 選取規則與 mobile/teacher_compare.js 相同（teacher_compare_test 兩端各自核對同一份資料）。
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'teacher_compare_data.dart';
import 'ziwei.dart' as zw;

export 'teacher_compare_data.dart';

TeacherCompare? _teacherCompareCache;

/// 讀取並快取 assets/teacher_compare.json
Future<TeacherCompare> loadTeacherCompare() async {
  if (_teacherCompareCache != null) return _teacherCompareCache!;
  final raw = await rootBundle.loadString('assets/teacher_compare.json');
  return _teacherCompareCache = TeacherCompare(jsonDecode(raw) as Map<String, dynamic>);
}

Color _verdictColor(String v) => switch (v) {
      '分歧' => const Color(0xFFB3261E),
      '一致' => const Color(0xFF2E7D32),
      _ => const Color(0xFF6D5D4B),
    };

Color _toneColor(String t) => switch (t) {
      '吉' => const Color(0xFF2E7D32),
      '凶' => const Color(0xFFB3261E),
      _ => const Color(0xFF8A8378),
    };

Widget teacherCompareBadge(String verdict) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: dk(_verdictColor(verdict))),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(verdict, style: TextStyle(fontSize: 11, color: dk(_verdictColor(verdict)))),
    );

String teacherCompareTitle(Map<String, dynamic> it) => '${it['subject']}在${zw.pn(it['palace'] as String)}';

String _sourceText(Map src) {
  final parts = <String>[
    if (src['book'] != null) '${src['book']}',
    if (src['page'] != null) 'p${src['page']}',
    if (src['pages'] is List && (src['pages'] as List).isNotEmpty) 'p${(src['pages'] as List).join('、')}',
    if (src['video'] != null) '第 ${src['video']} 集',
    if (src['time'] != null) '${src['time']}',
  ];
  return parts.join(' ');
}

/// 一項對照的完整內容：每位老師一段，附吉凶傾向、依據的詞與出處
class TeacherCompareCard extends StatelessWidget {
  const TeacherCompareCard({super.key, required this.item, this.showTitle = true});
  final Map<String, dynamic> item;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)));
    final themes = (item['sharedThemes'] as List).cast<String>();
    final words = (item['sharedWords'] as List).cast<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTitle)
          Row(children: [
            Expanded(
                child: Text(teacherCompareTitle(item),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
            teacherCompareBadge(item['verdict'] as String),
          ]),
        if (themes.isNotEmpty || words.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
                [
                  if (themes.isNotEmpty) '都談到：${themes.join('、')}',
                  if (words.isNotEmpty) '共同用詞：${words.join('、')}',
                ].join('　'),
                style: muted),
          ),
        for (final v in (item['views'] as List).cast<Map<String, dynamic>>())
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('${v['teacher']}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dk(const Color(0xFF6B3FA0)))),
                const SizedBox(width: 6),
                Text(v['tone'] == '中' ? '中性描述' : '偏${v['tone']}',
                    style: TextStyle(fontSize: 11, color: dk(_toneColor(v['tone'] as String)))),
              ]),
              Text(zw.PalaceNaming.text(v['text'] as String), style: const TextStyle(fontSize: 13, height: 1.6)),
              Text(
                  [
                    if ((v['pos'] as List).isNotEmpty) '吉詞：${(v['pos'] as List).join('、')}',
                    if ((v['neg'] as List).isNotEmpty) '凶詞：${(v['neg'] as List).join('、')}',
                    if (_sourceText(v['source'] as Map).isNotEmpty) '出處：${_sourceText(v['source'] as Map)}',
                  ].join('　'),
                  style: muted),
            ]),
          ),
      ],
    );
  }
}

/// 宮位面板裡的「三師對照」：本宮有對照資料的星與四化，點開看完整並列
class TeacherCompareSection extends StatelessWidget {
  const TeacherCompareSection({super.key, required this.palace, required this.stars, required this.sihuaMarks});
  final String palace;
  final List<String> stars;
  final Map<String, String> sihuaMarks;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TeacherCompare>(
      future: loadTeacherCompare(),
      builder: (context, snap) {
        final tc = snap.data;
        if (tc == null) return const SizedBox.shrink();
        final list = tc.forPalace(palace, stars, sihuaMarks);
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          key: const ValueKey('teacher-compare-section'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(),
            Text('三師對照（${list.length} 項）',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: dk(const Color(0xFF6B3FA0)))),
            for (final it in list)
              ExpansionTile(
                key: ValueKey('tc-${it['key']}'),
                tilePadding: EdgeInsets.zero,
                dense: true,
                title: Row(children: [
                  Expanded(child: Text(teacherCompareTitle(it), style: const TextStyle(fontSize: 13))),
                  teacherCompareBadge(it['verdict'] as String),
                ]),
                children: [TeacherCompareCard(item: it, showTitle: false)],
              ),
            Text('吉凶傾向依關鍵詞自動判讀，只用來找值得對照原文的地方。',
                style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
          ],
        );
      },
    );
  }
}

/// 瀏覽全部對照：依「分歧／各有側重／一致」篩選，搜尋星名、宮名或說法
class TeacherComparePage extends StatefulWidget {
  const TeacherComparePage({super.key, this.initialVerdict = '分歧'});
  final String? initialVerdict;

  @override
  State<TeacherComparePage> createState() => _TeacherComparePageState();
}

class _TeacherComparePageState extends State<TeacherComparePage> {
  late String? _verdict = widget.initialVerdict;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('三師說法對照')),
      body: FutureBuilder<TeacherCompare>(
        future: loadTeacherCompare(),
        builder: (context, snap) {
          final tc = snap.data;
          if (tc == null) {
            return Center(child: snap.hasError ? Text('載入失敗：${snap.error}') : const CircularProgressIndicator());
          }
          final counts = {for (final v in teacherCompareVerdicts) v: tc.filter(verdict: v).length};
          final list = tc.filter(verdict: _verdict, query: _query);
          return ListView(
            key: const ValueKey('teacher-compare-page'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text('同一顆星（或四化）在同一宮，三位老師怎麼說：分歧＝有人偏吉、有人偏凶；'
                  '各有側重＝沒有衝突但重點不同；一致＝吉凶傾向相同。${tc.note}',
                  style: TextStyle(fontSize: 12, height: 1.5, color: dk(const Color(0xFF8A8378)))),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final v in teacherCompareVerdicts)
                  ChoiceChip(
                    key: ValueKey('tc-filter-$v'),
                    label: Text('$v ${counts[v]}'),
                    selected: _verdict == v,
                    onSelected: (_) => setState(() => _verdict = v),
                  ),
                ChoiceChip(
                  label: Text('全部 ${tc.items.length}'),
                  selected: _verdict == null,
                  onSelected: (_) => setState(() => _verdict = null),
                ),
              ]),
              TextField(
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search), hintText: '星名、宮名或說法（例如 天機、夫妻、固執）'),
                onChanged: (s) => setState(() => _query = s),
              ),
              const SizedBox(height: 8),
              Text('${list.length} 項', style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
              for (final it in list.take(200))
                Card(child: Padding(padding: const EdgeInsets.all(12), child: TeacherCompareCard(item: it))),
              if (list.length > 200) const Text('只列前 200 項，請用搜尋縮小範圍'),
            ],
          );
        },
      ),
    );
  }
}
