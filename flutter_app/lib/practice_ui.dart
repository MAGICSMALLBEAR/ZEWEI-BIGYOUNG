// 講義範例盤練習畫面（與 PWA app.js openPractice 同版面）：清單（依章節）→ 看小盤答檢核題、寫結論 → 翻開對照（結論提示、講義原文、實戰提示）→ 自評
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'lecture_pages.dart';
import 'practice.dart';
import 'quiz.dart' show QuizQuestion;
import 'quiz_ui.dart';
import 'ziwei.dart' as zw;

String _statusText(Map<String, Object?> s) => s['done'] != true
    ? '還沒做'
    : '做過 ${s['attempts']} 次・檢核 ${s['score']}/${s['total']}${s['self'] == null ? '' : '・自評 ${s['self']}'}';

class PracticeListPage extends StatefulWidget {
  const PracticeListPage({super.key, required this.learning, required this.save});
  final Map<String, dynamic> Function() learning;
  final Future<void> Function() save;

  @override
  State<PracticeListPage> createState() => _PracticeListPageState();
}

class _PracticeListPageState extends State<PracticeListPage> {
  List<Map<String, dynamic>>? examples;
  String chapter = '全部';
  Object? error;

  @override
  void initState() {
    super.initState();
    Practice.load().then((v) {
      if (mounted) setState(() => examples = v);
    }, onError: (Object e) {
      if (mounted) setState(() => error = e);
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = examples;
    final chapters = ['全部', ...{for (final e in list ?? const <Map>[]) e['chapter'] as String}];
    final rows = (list ?? const <Map<String, dynamic>>[]).where((e) => chapter == '全部' || e['chapter'] == chapter).toList();
    final done = (list ?? const <Map>[]).where((e) => Practice.status(widget.learning(), e)['done'] == true).length;
    return Scaffold(
      appBar: AppBar(title: const Text('講義範例盤練習')),
      body: error != null
          ? Center(child: Text('範例盤載入失敗：$error'))
          : list == null
              ? const Center(child: Text('範例盤載入中…'))
              : ListView(padding: const EdgeInsets.all(12), children: [
                  Text('簡少年講義 ${list.length} 張範例盤（已做 $done 張）。講義只有題目與命盤、完整解法在課程影音，'
                      '這裡對照的是排盤事實、講義原字與同章節實戰提示，不是老師的解答。',
                      style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 0, children: [
                    for (final c in chapters)
                      ChoiceChip(
                          key: ValueKey('pr-ch-$c'),
                          label: Text(c, style: const TextStyle(fontSize: 12)),
                          selected: chapter == c,
                          onSelected: (_) => setState(() => chapter = c)),
                  ]),
                  for (final e in rows)
                    ListTile(
                      key: ValueKey('pr-ex-${e['id']}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text('${e['book']} p${e['page']}　${e['title']}${e['check'] == true ? '（題目待確認）' : ''}',
                          style: const TextStyle(fontSize: 14)),
                      subtitle: Text('${e['chapter']}・重點看${e['focus']}・${_statusText(Practice.status(widget.learning(), e))}',
                          style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(context,
                            MaterialPageRoute<void>(builder: (_) => PracticePage(example: e, learning: widget.learning, save: widget.save)));
                        if (mounted) setState(() {});
                      },
                    ),
                ]),
    );
  }
}

class PracticePage extends StatefulWidget {
  const PracticePage({super.key, required this.example, required this.learning, required this.save});
  final Map<String, dynamic> example;
  final Map<String, dynamic> Function() learning;
  final Future<void> Function() save;

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  late final Map<String, dynamic> ex = widget.example;
  late final zw.Chart chart = Practice.chartOf(ex);
  late final List<QuizQuestion> checks = Practice.checkpoints(chart, ex);
  late final List<PracticePoint> points = Practice.keyPoints(chart, Practice.focusIndex(chart, ex));
  late final List<int?> answers = List.filled(checks.length, null);
  late final Map? previous = widget.learning()[Practice.keyOf(ex)] as Map?;
  late final conclusion = TextEditingController(text: Practice.validRecord(previous) ? previous!['conclusion'] as String : '');
  late final after = TextEditingController(text: Practice.validRecord(previous) ? (previous!['after'] as String?) ?? '' : '');
  late String? self = Practice.validRecord(previous) ? previous!['self'] as String? : null;
  var revealed = false, hideHua = true;
  String? message;

  int get score => [for (var k = 0; k < checks.length; k++) if (answers[k] == checks[k].answer) 1].length;

  Future<void> _save({required bool newAttempt}) async {
    final l = widget.learning();
    final rec = Practice.record(l[Practice.keyOf(ex)],
        conclusion: conclusion.text,
        answers: answers,
        score: score,
        total: checks.length,
        self: self,
        after: after.text,
        newAttempt: newAttempt);
    l[Practice.keyOf(ex)] = rec;
    String? note;
    if (!newAttempt && self == '不會') {
      l[Practice.cardKey(ex)] = Practice.cardOf(ex, points, rec);
      note = '已存檔，並加入複習卡（教材複習卡與錯題本）';
    } else if (!newAttempt) {
      note = '已存檔';
    }
    await widget.save();
    if (mounted) setState(() => message = note);
  }

  @override
  void dispose() {
    conclusion.dispose();
    after.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diffs = Practice.diffs(chart);
    final grey = TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)));
    final m = Practice.match(points, conclusion.text);
    return Scaffold(
      appBar: AppBar(title: Text('${ex['book']} p${ex['page']}')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Text('${ex['title']}', key: const ValueKey('pr-title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text('${ex['chapter']}・重點看${ex['focus']}${ex['check'] == true ? '・題目待對照原講義確認' : ''}', style: grey),
        if (diffs.isNotEmpty)
          Text('與講義不同：${diffs.join('；')}。', style: TextStyle(fontSize: 12, color: dk(const Color(0xFF9A5B00)))),
        Row(children: [
          Switch(key: const ValueKey('pr-hide-hua'), value: hideHua, onChanged: (v) => setState(() => hideHua = v)),
          const Text('小盤隱藏四化'),
        ]),
        QuizBoard(chart: chart, showHua: !hideHua, label: '講義 ${ex['book']} p${ex['page']}'),
        const SizedBox(height: 10),
        const Text('檢核題（答了馬上看對錯）', style: TextStyle(fontWeight: FontWeight.w600)),
        for (var k = 0; k < checks.length; k++) ...[
          const SizedBox(height: 6),
          Text('${k + 1}. ${checks[k].prompt}', key: ValueKey('pr-q$k'), style: const TextStyle(fontWeight: FontWeight.w500)),
          Wrap(spacing: 6, runSpacing: 0, children: [
            for (var i = 0; i < checks[k].options.length; i++)
              OutlinedButton(
                key: ValueKey('pr-q$k-opt$i'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: answers[k] == null
                      ? null
                      : i == checks[k].answer
                          ? dk(const Color(0xFFDDF2DF))
                          : i == answers[k]
                              ? dk(const Color(0xFFF9DEDC))
                              : null,
                ),
                onPressed: answers[k] == null ? () => setState(() => answers[k] = i) : null,
                child: Text('${'ABCD'[i]}. ${checks[k].options[i]}'),
              ),
          ]),
          if (answers[k] != null) Text('${answers[k] == checks[k].answer ? '✓' : '✗'} ${checks[k].basis}', style: const TextStyle(fontSize: 12, height: 1.5)),
        ],
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('pr-conclusion'),
          controller: conclusion,
          minLines: 3,
          maxLines: 8,
          maxLength: 5000,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: '我的結論（寫下怎麼判斷這一題）', border: OutlineInputBorder()),
        ),
        FilledButton.icon(
          key: const ValueKey('pr-reveal'),
          onPressed: revealed
              ? null
              : () async {
                  setState(() => revealed = true);
                  await _save(newAttempt: true);
                },
          icon: const Icon(Icons.visibility),
          label: const Text('翻開對照'),
        ),
        if (revealed) ...[
          const Divider(height: 24),
          Text('檢核題 $score/${checks.length}', key: const ValueKey('pr-score'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('結論提示（比對你寫的字，只當提示、不計分）', style: TextStyle(fontWeight: FontWeight.w600)),
          if (m.hit.isNotEmpty)
            Text('你有提到：\n${m.hit.map((s) => '・$s').join('\n')}', key: const ValueKey('pr-hit'), style: TextStyle(height: 1.5, color: dk(const Color(0xFF1E6B2E)))),
          if (m.miss.isNotEmpty)
            Text('可以再看看：\n${m.miss.map((s) => '・$s').join('\n')}', key: const ValueKey('pr-miss'), style: TextStyle(height: 1.5, color: dk(const Color(0xFF9A5B00)))),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('pr-lecture'),
            onPressed: () => showLecturePage(context, ex['book'] as String, ex['page'] as int),
            icon: const Icon(Icons.menu_book, size: 18),
            label: Text('看講義原文 ${ex['book']} p${ex['page']}'),
          ),
          if ((ex['hints'] as List).isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('同章節實戰提示（簡少年講義）', style: TextStyle(fontWeight: FontWeight.w600)),
            for (final h in (ex['hints'] as List).cast<Map>())
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('${h['title']}（p${(h['pages'] as List).join('、p')}）\n${(h['text'] as List).join('\n')}',
                    style: const TextStyle(fontSize: 12, height: 1.5)),
              ),
          ],
          const SizedBox(height: 10),
          const Text('自評（「不會」會加入複習卡）', style: TextStyle(fontWeight: FontWeight.w600)),
          Wrap(spacing: 6, children: [
            for (final s in Practice.selfRatings)
              ChoiceChip(key: ValueKey('pr-self-$s'), label: Text(s), selected: self == s, onSelected: (_) => setState(() => self = s)),
          ]),
          TextField(
            key: const ValueKey('pr-after'),
            controller: after,
            minLines: 2,
            maxLines: 6,
            maxLength: 3000,
            decoration: const InputDecoration(labelText: '看完課程後的正解（可留空，之後再補）'),
          ),
          FilledButton(key: const ValueKey('pr-save'), onPressed: () => _save(newAttempt: false), child: const Text('儲存')),
          if (message != null) Text(message!, key: const ValueKey('pr-message')),
          Text('排盤用講義的庚干四化「陽武陰同」。', style: grey),
        ],
      ]),
    );
  }
}
