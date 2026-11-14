/// AI 助教的教材上下文：依提問挑出相關宮位，把三師條目與本盤命中的格局編號後一起送給 Gemini，
/// 要求回答時以 [T編號] 標註依據；回答回來後列出被引用的條目（可點講義頁、影片）。
///
/// 挑宮位：命宮必選，再依提問關鍵字加（感情→夫妻、工作→官祿、錢→財帛田宅…），最多 4 宮。
/// 每宮依序取：大耕「星入宮」→ 簡少年、吳明光星入宮 → 雙星組合 → 生年四化入宮 → 簡少年宮位規則（前 2 條）。
/// 條目最多 24 條、格局最多 8 個，文字太長的截短，避免提問過長。
/// PWA 的 mobile/ai_context.js 逐條對應（app/fixtures/ai_context.json 對跑）。
library;

import 'patterns.dart' as pt;
import 'report_export.dart' show sourceText;
import 'ziwei.dart' as zw;

class AiRef {
  const AiRef(this.id, this.teacher, this.title, this.text, this.source);
  final String id, teacher, title, text;
  final Map<String, dynamic> source;

  String get line {
    final src = sourceText({'source': source, 'teacher': teacher});
    return '[$id] $teacher・$title：$text${src.isEmpty ? '' : '（$src）'}';
  }

  Map<String, dynamic> toJson() => {'id': id, 'teacher': teacher, 'title': title, 'text': text, 'source': source};
}

class AiContext {
  const AiContext(this.palaces, this.refs, this.patterns);
  final List<String> palaces;
  final List<AiRef> refs;
  final List<String> patterns;

  String get block => [
        '【相關教材條目】（回答時請在依據的句子後標註編號，例如 [T1]；教材沒有提到、屬於你自己推論的部分請標註「（推論）」）',
        for (final r in refs) r.line,
        if (patterns.isNotEmpty) ...['', '【本盤命中的格局】', for (final p in patterns) '- $p'],
      ].join('\n');

  Map<String, dynamic> toJson() =>
      {'palaces': palaces, 'refs': [for (final r in refs) r.toJson()], 'patterns': patterns, 'block': block};

  /// 回答裡引用到的條目（依編號順序）
  List<AiRef> cited(String answer) {
    final ids = {
      for (final m in RegExp(r'(?<![A-Za-z])T(\d{1,2})(?!\d)').allMatches(answer)) 'T${m.group(1)}',
    };
    return [for (final r in refs) if (ids.contains(r.id)) r];
  }
}

/// 提問關鍵字 → 相關宮位
const List<(List<String>, List<String>)> focusRules = [
  (['感情', '婚', '戀', '桃花', '另一半', '對象', '老公', '老婆', '先生', '太太', '伴侶', '告白', '分手', '夫妻'], ['夫妻']),
  (['工作', '事業', '職', '創業', '升遷', '老闆', '上班', '轉職', '官祿', '面試', '考試', '學業', '讀書'], ['官祿']),
  (['錢', '財', '投資', '收入', '賺', '存款', '理財', '股票', '負債', '買房'], ['財帛', '田宅']),
  (['健康', '病', '身體', '手術', '疾厄', '失眠', '開刀'], ['疾厄']),
  (['父母', '爸', '媽', '長輩', '上司'], ['父母']),
  (['小孩', '子女', '兒子', '女兒', '懷孕', '生育', '學生'], ['子女']),
  (['兄弟', '姊妹', '姐妹', '手足', '合夥'], ['兄弟']),
  (['朋友', '同事', '人際', '貴人', '小人', '部屬', '客戶'], ['交友']),
  (['搬家', '房子', '家裡', '家庭', '田宅', '住'], ['田宅']),
  (['出國', '外地', '旅行', '遷移', '移民', '出外'], ['遷移']),
  (['心情', '情緒', '壓力', '快樂', '精神', '福德', '興趣'], ['福德']),
];

List<String> focusPalaces(String question) {
  final out = <String>['命宮'];
  void add(String p) {
    if (!out.contains(p) && out.length < 4) out.add(p);
  }

  for (final name in zw.palaceNames) {
    if (name != '命宮' && (question.contains(name) || question.contains(zw.pn(name)))) add(name);
  }
  for (final (words, palaces) in focusRules) {
    if (words.any(question.contains)) palaces.forEach(add);
  }
  return out;
}

String _cut(String s, int n) {
  final r = s.runes.toList();
  return r.length <= n ? s : '${String.fromCharCodes(r.take(n))}…';
}

String _full(String p) => p.endsWith('宮') ? p : '$p宮';

AiContext buildAiContext(
  zw.Chart chart,
  String question, {
  required Map<String, Map<String, dynamic>> kb,
  required List<Map<String, dynamic>> teachers,
  Map<String, dynamic>? patterns,
}) {
  final palaces = focusPalaces(question);
  final raw = <(String, String, String, Map<String, dynamic>)>[];
  String text(Map<String, dynamic> e) => (e['text'] as List).cast<String>().join('；');
  Map<String, dynamic> src(Map<String, dynamic> e) =>
      e['source'] is Map ? Map<String, dynamic>.from(e['source'] as Map) : const {};
  bool sameStars(Map<String, dynamic> e, List<String> stars) {
    final a = [...((e['stars'] as List?)?.cast<String>() ?? [e['star'] as String? ?? ''])]..sort();
    final b = [...stars]..sort();
    return a.join('+') == b.join('+');
  }

  for (final name in palaces) {
    final i = chart.palaces.indexWhere((p) => p.name == name);
    final p = chart.palaces[i];
    var mains = p.stars.where(zw.mainStars.contains).toList();
    var borrowed = '';
    if (mains.isEmpty) {
      mains = chart.palaces[zw.opposite(i)].stars.where(zw.mainStars.contains).toList();
      borrowed = '（空宮借對宮）';
    }
    final where = _full(zw.pn(name));
    for (final s in mains) {
      final e = kb['star.$s.${name == '交友' ? '僕役宮' : _full(name)}'];
      if (e != null) raw.add(('大耕', '$s在$where$borrowed', '${e['summary']}', src(e)));
      for (final t in teachers) {
        if (t['type'] == 'star_palace' && t['palace'] == name && sameStars(t, [s])) {
          raw.add(('${t['teacher']}', '$s在$where$borrowed', text(t), src(t)));
        }
      }
    }
    if (mains.length == 2) {
      for (final t in teachers) {
        if (t['type'] == 'star_palace' && t['palace'] == name && sameStars(t, mains)) {
          raw.add(('${t['teacher']}', '${mains.join('')}在$where$borrowed', text(t), src(t)));
        }
      }
    }
    for (final e in p.sihuaMarks.entries) {
      for (final t in teachers) {
        if (t['type'] == 'sihua_palace' && t['palace'] == name && sameStars(t, ['化${e.value}'])) {
          raw.add(('${t['teacher']}', '生年${e.key}化${e.value}在$where', text(t), src(t)));
        }
      }
    }
    var rules = 0;
    for (final t in teachers) {
      if (rules >= 2) break;
      if (t['type'] == 'palace_rule' && t['palace'] == name) {
        raw.add(('${t['teacher']}', '$where規則：${t['title']}', text(t), src(t)));
        rules++;
      }
    }
  }
  final refs = <AiRef>[];
  final seen = <String>{};
  for (final r in raw) {
    if (refs.length >= 24) break;
    final key = '${r.$1}|${r.$3}';
    if (!seen.add(key)) continue;
    refs.add(AiRef('T${refs.length + 1}', r.$1, r.$2, _cut(r.$3, 120), r.$4));
  }
  final hits = patterns == null ? const <pt.PatternHit>[] : pt.findPatterns(chart, patterns);
  final pats = [
    for (final h in hits.take(8))
      '${h.name}（${h.kind}，在${_full(zw.pn(h.palace))}）：${_cut(zw.PalaceNaming.text(h.reading), 60)}',
  ];
  return AiContext(palaces, refs, pats);
}
