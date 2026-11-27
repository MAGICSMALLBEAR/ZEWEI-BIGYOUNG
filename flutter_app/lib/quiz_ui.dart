// 看盤題庫畫面（與 PWA app.js openQuiz 同版面）：選題目來源與題型 → 看小盤作答 → 對答案看依據；答錯進複習卡、各題型答對率
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'kb.dart';
import 'practice.dart';
import 'quiz.dart';
import 'research_tools.dart';
import 'ziwei.dart' as zw;

/// 小盤：地支位置排 12 宮（巳午未申在上、寅丑子亥在下），只列答題用得到的星
class QuizBoard extends StatelessWidget {
  const QuizBoard({super.key, required this.chart, required this.showHua, this.label});
  final zw.Chart chart;
  final bool showHua;
  final String? label;

  static const _cell = {
    5: (0, 0), 6: (0, 1), 7: (0, 2), 8: (0, 3), 4: (1, 0), 9: (1, 3), //
    3: (2, 0), 10: (2, 3), 2: (3, 0), 1: (3, 1), 0: (3, 2), 11: (3, 3),
  };

  @override
  Widget build(BuildContext context) {
    final line = dk(const Color(0xFFD8CFC0));
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth / 4, h = w * 1.18;
      return SizedBox(
        key: const ValueKey('quiz-board'),
        width: box.maxWidth,
        height: h * 4,
        child: Stack(children: [
          for (final p in chart.palaces)
            Positioned(
              left: _cell[p.index]!.$2 * w,
              top: _cell[p.index]!.$1 * h,
              width: w,
              height: h,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: p.index == chart.mingIndex ? dk(const Color(0xFF6B3FA0)) : line, width: p.index == chart.mingIndex ? 2 : 0.6),
                ),
                padding: const EdgeInsets.all(3),
                child: ClipRect(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${p.name}　${p.gan}${p.zhi}',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: dk(const Color(0xFF6B3FA0)))),
                    Expanded(
                      child: Wrap(spacing: 3, runSpacing: 0, children: [
                        for (final s in p.stars.where(Quiz.boardStars.contains))
                          Text('$s${showHua && p.sihuaMarks[s] != null ? p.sihuaMarks[s] : ''}',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  height: 1.25,
                                  fontWeight: zw.mainStars.contains(s) ? FontWeight.w700 : FontWeight.w400,
                                  color: showHua && p.sihuaMarks[s] == '忌' ? dk(const Color(0xFFB3261E)) : null)),
                      ]),
                    ),
                    if (p.decade != null)
                      Text('${p.decade![0]}-${p.decade![1]}', style: TextStyle(fontSize: 9.5, color: dk(const Color(0xFF8A8378)))),
                  ]),
                ),
              ),
            ),
          Positioned(
            left: w,
            top: h,
            width: w * 2,
            height: h * 2,
            child: Center(
              child: Text(
                '${label == null || label!.isEmpty ? '' : '$label\n'}'
                '${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} ${chart.birthTime}\n'
                '${chart.yearGz}年生　${chart.gender}\n${chart.bureau}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.5),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

class QuizPage extends StatefulWidget {
  const QuizPage({
    super.key,
    required this.current,
    this.currentLabel,
    required this.records,
    required this.chartOf,
    required this.school,
    required this.learning,
    required this.save,
    required this.year,
    this.seed,
    this.quizAssets,
  });

  /// 目前畫面上的命盤（沒有時「目前命盤」不能選）
  final zw.Chart? current;
  final String? currentLabel;
  final List<Map<String, dynamic>> records;
  final zw.Chart? Function(Map<String, dynamic> record) chartOf;
  final zw.School school;
  final Map<String, dynamic> Function() learning;
  final Future<void> Function() save;
  final int year;

  /// 測試用：固定起始種子
  final int? seed;
  final QuizAssets? quizAssets;

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  static const sources = ['目前命盤', '命盤庫隨機', '講義範例盤', '隨機生辰'];
  static const levels = ['全部', '初', '中', '進'];
  late String source = widget.current != null ? '目前命盤' : (widget.records.isNotEmpty ? '命盤庫隨機' : '隨機生辰');
  String levelFilter = '全部';
  final types = {for (final t in Quiz.types) t.id};
  var hideHua = true, autoCard = true;
  late int seed = widget.seed ?? (DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF);
  List<Map<String, dynamic>>? _examples;
  late QuizAssets _assets = widget.quizAssets ?? Quiz.assets;
  QuizQuestion? q;
  zw.Chart? chart;
  String? label, message;
  int? picked;

  @override
  void initState() {
    super.initState();
    _loadAssetsIfNeeded();
  }

  Future<void> _loadAssetsIfNeeded() async {
    if (_assets.patterns != null && _assets.overlayRules != null && _assets.kb != null) return;
    try {
      final p = _assets.patterns ?? jsonDecode(await rootBundle.loadString('assets/patterns.json')) as Map<String, dynamic>;
      final o = _assets.overlayRules ?? jsonDecode(await rootBundle.loadString('assets/overlay_rules.json')) as Map<String, dynamic>;
      final k = _assets.kb ?? Kb.fromJsonString(await rootBundle.loadString('assets/kb.json'));
      if (mounted) setState(() => _assets = QuizAssets(patterns: p, overlayRules: o, kb: k));
    } catch (_) {
      // 獨立元件測試若未掛完整 bundle，維持現有資產不失敗
    }
  }

  bool _available(String s) =>
      s == '隨機生辰' ||
      s == '講義範例盤' ||
      (s == '目前命盤' && widget.current != null) ||
      (s == '命盤庫隨機' && widget.records.isNotEmpty);

  Future<void> _next() async {
    message = null;
    if (source == '講義範例盤' && _examples == null) {
      try {
        _examples = await Practice.load();
      } catch (_) {
        if (!mounted) return;
        setState(() => message = '講義範例盤載入失敗。');
        return;
      }
    }
    for (var tries = 0; tries < 8; tries++) {
      seed = (seed + 1) & 0x7FFFFFFF;
      zw.Chart? c;
      String? l;
      if (source == '目前命盤') {
        c = widget.current;
        l = widget.currentLabel;
      } else if (source == '命盤庫隨機') {
        final r = widget.records[(Quiz.rng(seed)() * widget.records.length).floor()];
        c = widget.chartOf(r);
        l = (r['name'] as String?) ?? '';
      } else if (source == '講義範例盤') {
        final exs = _examples ?? const [];
        if (exs.isEmpty) continue;
        final ex = exs[(Quiz.rng(seed)() * exs.length).floor()];
        c = Practice.chartOf(ex);
        l = '講義 ${ex['book']} p${ex['page']}｜${ex['title']}';
      } else {
        final b = Quiz.randomBirth(seed);
        c = zw.chartFromSolar(b.y, b.m, b.d, b.h, b.mi, b.gender, school: widget.school);
        l = '隨機生辰';
      }
      if (c == null) continue;
      final next = Quiz.next(c, [for (final t in Quiz.types) if (types.contains(t.id)) t.id], seed,
          year: widget.year, quizAssets: _assets);
      if (next == null) continue;
      if (!mounted) return;
      setState(() {
        q = next;
        chart = c;
        label = l;
        picked = null;
      });
      return;
    }
    if (!mounted) return;
    setState(() => message = '這個來源出不了選到的題型，換個來源或多選幾種題型。');
  }

  Future<void> _answer(int i) async {
    final question = q!;
    final ok = i == question.answer;
    final l = widget.learning();
    l['${Quiz.statPrefix}${question.type}'] = Quiz.recorded(l['${Quiz.statPrefix}${question.type}'], ok);
    String? note;
    if (!ok && autoCard) {
      l['${ResearchTools.cardPrefix}quiz-${question.type}-${question.seed}'] = Quiz.cardOf(question, label);
      note = '已加入複習卡（教材複習卡與錯題本）';
    }
    setState(() {
      picked = i;
      message = note;
    });
    await widget.save();
  }

  @override
  Widget build(BuildContext context) {
    final question = q;
    final stats = Quiz.stats(widget.learning());
    final weak = Quiz.weakest(widget.learning());
    return Scaffold(
      appBar: AppBar(title: const Text('看盤題庫')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Text('從命盤自動出選擇題，答案由排盤程式算出並附依據；定義以宮位四面（簡少年 ch11-1）為準。', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          for (final s in sources)
            ChoiceChip(
              key: ValueKey('quiz-source-$s'),
              label: Text(s),
              selected: source == s,
              onSelected: _available(s) ? (_) => setState(() => source = s) : null,
            ),
        ]),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Switch(key: const ValueKey('quiz-hide-hua'), value: hideHua, onChanged: (v) => setState(() => hideHua = v)),
            const Text('小盤隱藏四化'),
          ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Switch(key: const ValueKey('quiz-auto-card'), value: autoCard, onChanged: (v) => setState(() => autoCard = v)),
            const Text('答錯加入複習卡'),
          ]),
        ]),
        FilledButton.icon(
          key: const ValueKey('quiz-next'),
          onPressed: _next,
          icon: const Icon(Icons.quiz_outlined),
          label: Text(question == null ? '開始出題' : '下一題'),
        ),
        if (message != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(message!, key: const ValueKey('quiz-message'))),
        if (question != null && chart != null) ...[
          const SizedBox(height: 10),
          QuizBoard(chart: chart!, showHua: !hideHua, label: label),
          const SizedBox(height: 10),
          Text('${question.typeName}（${question.level}）', style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
          Text(question.prompt, key: const ValueKey('quiz-prompt'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          for (var i = 0; i < question.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton(
                key: ValueKey('quiz-opt-$i'),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  backgroundColor: picked == null
                      ? null
                      : i == question.answer
                          ? dk(const Color(0xFFDDF2DF))
                          : i == picked
                              ? dk(const Color(0xFFF9DEDC))
                              : null,
                ),
                onPressed: picked == null ? () => _answer(i) : null,
                child: Text('${'ABCD'[i]}. ${question.options[i]}', style: const TextStyle(fontSize: 15)),
              ),
            ),
          if (picked != null) ...[
            Text(picked == question.answer ? '答對了' : '答錯了，正解是 ${'ABCD'[question.answer]}',
                key: const ValueKey('quiz-result'),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: picked == question.answer ? dk(const Color(0xFF1E6B2E)) : dk(const Color(0xFFB3261E)))),
            Text('依據：${question.basis}', key: const ValueKey('quiz-basis'), style: const TextStyle(height: 1.5)),
            Text('出處：${question.source}', style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
          ],
        ],
        const Divider(height: 24),
        Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('題型篩選（已選 ${types.length}/${Quiz.types.length}）', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          for (final lv in levels)
            ChoiceChip(
              key: ValueKey('quiz-level-$lv'),
              label: Text(lv),
              selected: levelFilter == lv,
              onSelected: (_) => setState(() => levelFilter = lv),
            ),
          ActionChip(
            key: const ValueKey('quiz-select-level'),
            label: Text(levelFilter == '全部' ? '全選全部' : '只選$levelFilter級'),
            onPressed: () => setState(() {
              final ids = [
                for (final t in Quiz.types)
                  if (levelFilter == '全部' || t.level == levelFilter) t.id,
              ];
              if (ids.isNotEmpty) types..clear()..addAll(ids);
            }),
          ),
        ]),
        const SizedBox(height: 4),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (final t in Quiz.types)
            if (levelFilter == '全部' || t.level == levelFilter)
              FilterChip(
                key: ValueKey('quiz-type-${t.id}'),
                visualDensity: const VisualDensity(horizontal: -2, vertical: -4),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                label: Text('${t.name}（${t.level}）', style: const TextStyle(fontSize: 12)),
                selected: types.contains(t.id),
                onSelected: (on) => setState(() {
                  if (on) {
                    types.add(t.id);
                  } else if (types.length > 1) {
                    types.remove(t.id);
                  }
                }),
              ),
        ]),
        const Divider(height: 28),
        const Text('各題型答對率', style: TextStyle(fontWeight: FontWeight.w600)),
        if (weak != null)
          Text('最常錯：${weak.name}（${weak.rate}%，${weak.attempts} 題）',
              key: const ValueKey('quiz-weakest'), style: TextStyle(color: dk(const Color(0xFFB3261E)))),
        for (final s in stats)
          Text('${s.name}：${s.attempts == 0 ? '還沒答過' : '${s.correct}/${s.attempts}（${s.rate}%）'}', style: const TextStyle(fontSize: 13)),
      ]),
    );
  }
}
