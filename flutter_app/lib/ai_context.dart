/// AI 助教的教材上下文：依提問挑出相關宮位，把三師條目與本盤命中的格局編號後一起送給 Gemini，
/// 要求回答時以 [T編號] 標註依據；回答回來後列出被引用的條目（可點講義頁、影片）。
///
/// 挑宮位：命宮必選，再依提問關鍵字加（感情→夫妻、工作→官祿、錢→財帛田宅…），最多 4 宮。
/// 每宮依序取：大耕「星入宮」→ 簡少年、吳明光星入宮 → 雙星組合 → 生年四化入宮 → 簡少年宮位規則（前 2 條）。
/// 條目最多 24 條、格局最多 8 個，文字太長的截短，避免提問過長。
/// PWA 的 mobile/ai_context.js 逐條對應（app/fixtures/ai_context.json 對跑）。
library;

import 'chart_text.dart' as ctext;
import 'extra.dart' as ex;
import 'overlay_rules.dart' as orl;
import 'palace_tools.dart' as pt_tools;
import 'patterns.dart' as pt;
import 'relations.dart' as rl;
import 'star_system.dart' as ss;
import 'report_export.dart' show sourceText;
import 'time_stack.dart' as tst;
import 'yindong.dart' as yd;
import 'relation.dart' as rel;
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

/// 流年命宮與提問相關宮位（最多再 2 宮）的三方四正加權、夾宮、暗合與時間疊盤（流年尺度）摘要；
/// 同 mobile/ai_context.js relationStackLines
List<String> relationStackLines(zw.Chart chart, zw.Overlay ov, String? question) {
  final want = [
    '命宮',
    if (question != null && question.trim().isNotEmpty) ...focusPalaces(question).where((p) => p != '命宮').take(2),
  ];
  final layers = rl.relationLayers(chart, ov);
  final ts = tst.timeStack(chart, '流年', {'大限': ov.decade, '流年': ov.annual, '小限': ov.small});
  String n(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  final out = <String>[];
  for (final name in want) {
    final i = [for (var k = 0; k < 12; k++) k].firstWhere((k) => ov.annual.nameAt(k) == name, orElse: () => -1);
    if (i < 0) continue;
    final r = rl.palaceRelations(chart, i, layers);
    final c = ts.cells[i];
    final t = r.tally;
    out.add('- 流年${zw.pn(name)}（${zw.zhiChars[i]}宮，疊大限${zw.pn(ov.decade.nameAt(i))}、本命${zw.pn(chart.palaces[i].name)}）：'
        '三方四正加權 祿${n(t['祿']!)} 權${n(t['權']!)} 科${n(t['科']!)} 忌${n(t['忌']!)}｜吉星 ${n(t['吉']!)}・煞星 ${n(t['煞']!)}');
    final fl = r.flank.map((f) => '${f.name}${f.ok ? '' : '（不成立）'}').join('、');
    out.add('  夾宮：${fl.isEmpty ? '無成對相夾' : fl}');
    final an = r.anheHua
        .map((h) => '${h.$1}${h.$2}${const {'祿存', '大祿', '年祿'}.contains(h.$2) ? '' : '化${h.$3}'}')
        .join('、');
    out.add('  暗合${zw.zhiChars[r.anheIndex]}宮・本命${zw.pn(chart.palaces[r.anheIndex].name)}：${an.isEmpty ? '無四化或祿' : an}');
    final tags = [
      if (c.reverse) '逆反',
      if (c.weak.isNotEmpty) '影響較小',
      for (final (k, ls) in c.stack) '$k（${ls.join('、')}）',
    ];
    out.add('  時間疊盤：凶 ${c.badLayers} 層・吉 ${c.goodLayers} 層${tags.isEmpty ? '' : '；${tags.join('；')}'}');
  }
  return out;
}

/// 命宮（身宮、流年命宮）的中州派 60 星系原型，與本命＋大限＋流年的立體碰撞警訊；
/// 同 mobile/ai_context.js archetypeCollisionLines（app/fixtures/ai_archetype_lines.json 對跑）
List<String> archetypeCollisionLines(zw.Chart chart, zw.Overlay? ov) {
  final out = <String>[];
  final m = ss.identifyStarSystem(chart, chart.mingIndex);
  out.add('- 命宮星系：${m.systemName}（${m.archetype}）：${m.essence}');
  out.add('  吉化條件：${m.auspiciousTraits}');
  out.add('  忌煞風險：${m.inauspiciousTraits}');
  if (chart.shenIndex != chart.mingIndex) {
    final s = ss.identifyStarSystem(chart, chart.shenIndex);
    out.add('- 身宮星系（${_full(zw.pn(chart.palaces[chart.shenIndex].name))}）：${s.systemName}（${s.archetype}）');
  }
  if (ov != null) {
    final i = ov.annual.mingIndex;
    final a = ss.identifyStarSystem(chart, i);
    out.add('- 流年命宮星系（本命${_full(zw.pn(chart.palaces[i].name))}）：${a.systemName}（${a.archetype}）');
  }
  final r = pt_tools.scanCollisionRadar(chart, decade: ov?.decade, annual: ov?.annual);
  final items = [...r.items.where((x) => x.isDanger), ...r.items.where((x) => !x.isDanger)];
  final scope = ov != null ? '本命＋大限＋流年' : '本命';
  if (items.isEmpty) {
    out.add('- 運限碰撞（$scope）：無雙忌、疊祿、羊陀重逢等重疊碰撞');
  } else {
    out.add('- 運限碰撞（$scope，凶 ${r.dangerCount}・吉 ${r.auspiciousCount}）：');
    for (final x in items.take(6)) {
      out.add('  ${x.isDanger ? '⚠ ' : '✓ '}${x.summary}');
    }
  }
  return out;
}

String _palaceListText(zw.Chart chart, List<int> indices) =>
    indices.isEmpty ? '無' : indices.map((i) => zw.pn(chart.palaces[i].name)).join('、');

/// 整理已算出的進階命理分析與個人筆記／事件（來因體用、飛化忌沖、生年×自化交感、疊宮規則、筆記、事件），供 AI 助教一併參照。
String buildAiInsights(
  zw.Chart chart, {
  zw.Overlay? overlay,
  Map<String, dynamic>? overlayRules,
  Map<String, dynamic>? palaceNotes,
  List<Map<String, dynamic>> events = const [],
  String? question,
}) {
  final lines = <String>[];

  // 1. 來因宮體用與十二宮飛化焦點
  final laiyin = pt_tools.laiyinDetail(chart);
  final table = pt_tools.FlyingTable(chart);
  final reactions = pt_tools.birthSelfReactions(chart);
  final chains = pt_tools.selfHuaChains(chart);
  lines.add('【來因宮與飛星結構】');
  lines.add(
      '- 來因宮：${_full(zw.pn(laiyin.palaceName))}（${chart.palaces[laiyin.palace].gan}${chart.palaces[laiyin.palace].zhi}）｜對宮用位：${_full(zw.pn(chart.palaces[laiyin.oppositePalace].name))}｜氣數位：${_full(zw.pn(chart.palaces[laiyin.qishuPalace].name))}');
  lines.add(
      '- 飛化焦點：飛忌最多「${_palaceListText(chart, table.mostHit('忌'))}」｜被忌沖最多「${_palaceListText(chart, table.mostClashed())}」｜飛祿最多「${_palaceListText(chart, table.mostHit('祿'))}」');
  for (final r in reactions.take(6)) {
    lines.add('- 生年×自化交感（${_full(zw.pn(chart.palaces[r.palace].name))}）：${r.summary}');
  }
  for (final c in chains.take(4)) {
    lines.add('- ${c.summary}');
  }

  // 2. 疊宮與三代引動重點（有疊流年時）
  if (overlay != null) {
    final ovLines = <String>[];
    if (overlayRules != null) {
      for (final (idx, rule) in orl.overlayRuleHits(chart, overlay, overlayRules)) {
        final pName = zw.pn(chart.palaces[idx].name);
        final aName = zw.pn(overlay.annual.nameAt(idx));
        final dName = zw.pn(overlay.decade.nameAt(idx));
        ovLines.add('- ${zw.zhiChars[idx]}宮（流年$aName疊大限$dName／本命$pName）：${rule['reading']}');
      }
    }
    if (question != null && question.trim().isNotEmpty) {
      final targets = focusPalaces(question).where((p) => p != '命宮').take(2);
      for (final tp in targets) {
        final good = yd.topicCheck(chart, overlay.year, tp, '吉');
        final bad = yd.topicCheck(chart, overlay.year, tp, '凶');
        ovLines.add('- ${zw.pn(tp)}三代引動計分：吉 ${good.score}/4（${good.rules.where((r) => r.ok).map((r) => r.rule).join('、').ifEmpty('無')}）、凶 ${bad.score}/4（${bad.rules.where((r) => r.ok).map((r) => r.rule).join('、').ifEmpty('無')}）');
      }
    }
    if (ovLines.isNotEmpty) {
      lines.add('');
      lines.add('【${overlay.year}年疊宮與引動重點】');
      lines.addAll(ovLines);
    }
    final rel = relationStackLines(chart, overlay, question);
    if (rel.isNotEmpty) {
      lines.add('');
      lines.add('【${overlay.year}年宮位四面與時間疊盤】');
      lines.addAll(rel);
    }
  }
  final ac = archetypeCollisionLines(chart, overlay);
  if (ac.isNotEmpty) {
    lines.add('');
    lines.add('【命宮星系原型與${overlay != null ? '${overlay.year}年' : ''}運限碰撞】');
    lines.addAll(ac);
  }

  // 3. 使用者宮位筆記與歷史事件紀錄
  final userLines = <String>[];
  if (palaceNotes != null && palaceNotes.isNotEmpty) {
    for (final name in zw.palaceNames) {
      final raw = palaceNotes[name];
      if (raw is String && raw.trim().isNotEmpty) {
        userLines.add('- ${_full(zw.pn(name))}筆記：${_cut(raw.trim(), 120)}');
      }
    }
  }
  if (events.isNotEmpty) {
    final sorted = [...events]
      ..sort((a, b) {
        final ya = (a['year'] as num?)?.toInt() ?? 0;
        final yb = (b['year'] as num?)?.toInt() ?? 0;
        if (yb != ya) return yb.compareTo(ya);
        final ma = (a['month'] as num?)?.toInt() ?? 0;
        final mb = (b['month'] as num?)?.toInt() ?? 0;
        return mb.compareTo(ma);
      });
    for (final e in sorted.take(8)) {
      final y = e['year'];
      final m = e['month'];
      final ym = (m is int && m >= 1 && m <= 12) ? '$y年農曆$m月' : '$y年';
      final pal = zw.pn((e['palace'] ?? '').toString());
      final dir = (e['direction'] ?? '').toString();
      final title = _cut((e['title'] ?? '').toString(), 40);
      final out = (e['outcome'] ?? '待驗證').toString();
      final note = (e['notes'] ?? '').toString().trim();
      userLines.add('- 事件 $ym [$dir·$pal] $title（$out）${note.isEmpty ? '' : '：${_cut(note, 60)}'}');
    }
  }
  if (userLines.isNotEmpty) {
    lines.add('');
    lines.add('【命主個人筆記與事件紀錄】');
    lines.addAll(userLines);
  }

  return zw.PalaceNaming.text(lines.join('\n'));
}

/// 產生合盤雙盤＋太歲入卦與交叉飛星的 AI 提問文本
String buildSynastryAiDoc({
  required zw.Chart me,
  required zw.Chart other,
  required ex.Synastry synastry,
  required ex.SynastryDeepResult deep,
  String meName = '我方',
  String otherName = '對方',
  Map<String, dynamic>? relation,
}) {
  final lines = <String>[
    '【雙人合盤核心分析】',
    '- 太歲入卦：對方${synastry.level}柱 ${synastry.gan}${synastry.zhi} 落我方「${_full(zw.pn(synastry.palace))}」${synastry.palaceStars.isEmpty ? '' : '（${synastry.palaceStars.join('、')}）'}',
    '- 對方入卦四化（${synastry.gan}干）：${synastry.sihua.map((s) => '${s.$2}化${s.$1}→我方${s.$3.isEmpty ? '（不在盤上）' : _full(zw.pn(s.$3))}').join('、')}',
    '- 進階合盤綜合評分：${deep.compositeScore} 分',
    '- 主星與五行配對：我方 ${deep.starMatch.meStars.join('、').ifEmpty('空宮')}${deep.starMatch.meBorrowed ? '(借)' : ''} [${deep.starMatch.meGroup}] ↔ 對方 ${deep.starMatch.otherStars.join('、').ifEmpty('空宮')}${deep.starMatch.otherBorrowed ? '(借)' : ''} [${deep.starMatch.otherGroup}]（${deep.starMatch.summary}）',
    '- 大限同步對照（${deep.decadeSync.year} 年）：${deep.decadeSync.note}',
    if (deep.decadeSync.me.crossHits.isNotEmpty)
      '  ・我方大限（${deep.decadeSync.me.decadeLabel}）：${deep.decadeSync.me.crossHits.join('、')}',
    if (deep.decadeSync.other.crossHits.isNotEmpty)
      '  ・對方大限（${deep.decadeSync.other.decadeLabel}）：${deep.decadeSync.other.crossHits.join('、')}',
    if (deep.aCrossHighlights.isNotEmpty || deep.bCrossHighlights.isNotEmpty) ...[
      '- 宮干交叉飛星重點（含忌沖）：',
      for (final h in [...deep.aCrossHighlights.take(6), ...deep.bCrossHighlights.take(6)])
        '  ・$h',
    ],
    if (relation != null) ...['', ...rel.reportLines(relation)],
    '',
    '【$meName 命盤】',
    ctext.chartText(me, footer: false),
    '',
    '【$otherName 命盤】',
    ctext.chartText(other, footer: false),
  ];
  return zw.PalaceNaming.text(lines.join('\n'));
}

extension _AiStrExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
