import 'display_names.dart';
import 'topics.dart' as tp;
import 'kb.dart';
import 'shensha.dart' as ss;
import 'ziwei.dart' as zw;

String sourceText(Map raw) {
  final s = raw['source'] is Map ? raw['source'] as Map : raw;
  if (s['book'] != null) {
    return '${s['teacher'] ?? raw['teacher'] ?? ''} ${s['book']} p${s['page'] ?? (s['pages'] as List?)?.join('、') ?? ''}'
        .trim();
  }
  return '${s['teacher'] ?? raw['teacher'] ?? ''}${s['video'] == null ? '' : ' 影片 ${s['video']} ${s['time'] ?? ''}'}'
      .trim();
}

/// 命盤紀錄裡的宮位筆記（宮名 → 文字，空白的不列）
Map<String, String> palaceNotesOf(Map<String, dynamic> record) {
  final raw = record['palaceNotes'];
  if (raw is! Map) return const {};
  return {
    for (final e in raw.entries)
      if (e.value is String && (e.value as String).trim().isNotEmpty) '${e.key}': (e.value as String).trim(),
  };
}

/// 報告最後的「我的宮位筆記」段落（依十二宮順序）
List<String> palaceNotesLines(Map<String, String> notes) => notes.isEmpty
    ? const []
    : [
        '【我的宮位筆記】',
        for (final name in zw.palaceNames)
          if (notes[name] != null) '${zw.pn(name)}：${notes[name]}',
        '',
      ];

String topicReportText(
    tp.TopicReport report, Kb? kb, zw.Chart chart, Map<String, dynamic> input,
    {bool privacy = false}) {
  final notes = palaceNotesOf(input);
  final nameStr = privacy
      ? ((input['name'] ?? '') != '' ? '命盤：某君（隱私模式）' : null)
      : ((input['name'] ?? '') != '' ? '命盤：${input['name']}' : null);
  final birthStr = privacy
      ? '輸入生日：****-**-** ${input['time']} ${input['gender']}〔隱私遮罩〕　出生地：${input['placeName'] ?? input['place'] ?? '不校正'}'
      : '輸入生日：${input['date']} ${input['time']} ${input['gender']}　出生地：${input['placeName'] ?? input['place'] ?? '不校正'}';
  final lunarStr = privacy
      ? '排盤農曆：${chart.yearGz}年〔生辰隱匿〕　${chart.bureau}　命主${ss.mingZhu(chart)}　身主${ss.shenZhu(chart)}'
      : '排盤農曆：${chart.lunar}　${chart.bureau}　命主${ss.mingZhu(chart)}　身主${ss.shenZhu(chart)}';

  final lines = <String>[
    '紫微斗數｜${report.title} ${report.scope == '流年' ? report.year : '${report.scope} ${report.label}'}',
    if (report.scope != '流年') '（${tp.scopeHeading(report)}）',
    if (nameStr != null) nameStr,
    birthStr,
    lunarStr,
    '門派：庚干 ${chart.school.geng}；晚子 ${chart.school.lateZi}；閏月 ${chart.school.leap}',
    '',
    tp.scopeQuestion(report),
    report.verdict,
    '',
  ];
  for (final palace in report.palaces) {
    lines.addAll(
        ['【${zw.pn(palace.name)}】凶 ${palace.bad.score}/4　吉 ${palace.good.score}/4']);
    for (final step in palace.steps) {
      lines.add(
          '${step.layer}${zw.pn(palace.name)}（${step.zhi}）：${step.mainStars.isEmpty ? '空宮借 ${step.borrowed.join('、')}' : step.mainStars.map((s) => '$s${DisplayNames.annotated('brightness', step.brightness[s] ?? '')}').join('、')}');
      if (step.hua.isNotEmpty) lines.add('四化：${step.hua.join('、')}');
      lines.add('吉：${step.good.join('、')}　凶：${step.bad.join('、')}');
      if (step.patterns.isNotEmpty) {
        lines.add(
            '格局：${step.patterns.map((p) => '${p.$1}（${p.$2}）').join('、')}');
      }
      for (final star
          in step.mainStars.isEmpty ? step.borrowed : step.mainStars) {
        final e = kb?.starPalace(star, palace.name);
        if (e != null) lines.add('$star：${e.summary}〔${sourceText(e.raw)}〕');
      }
    }
    for (final (check, label) in [(palace.bad, '凶'), (palace.good, '吉')]) {
      if (!report.directions.contains(label)) continue;
      lines.add('$label 向判斷式：');
      for (final rule in check.rules) {
        lines.add('${rule.ok ? '✓' : '—'} ${rule.rule}：${rule.detail}');
      }
    }
    for (final f in palace.factors) {
      if (f.found.isNotEmpty) lines.add('${f.label}：${f.found.join('、')}');
    }
    if (notes[palace.name] != null) lines.add('我的筆記：${notes[palace.name]}');
    for (final remedy in palace.remedies) {
      lines.add('建議（${remedy.layer}${remedy.star}化忌）：');
      for (final e in remedy.entries) {
        lines.add(
            '${e['teacher']}：${(e['text'] as List).join('；')}〔${sourceText(e)}〕');
      }
    }
    lines.add('');
  }
  lines.addAll(palaceNotesLines(notes));
  for (final related in report.related) {
    lines.add(
        '聯動：${report.scope}${zw.pn(related.name)}（${zw.zhiChars[related.index]}）凶 ${related.bad}/4 吉 ${related.good}/4');
  }
  lines.addAll([
    '',
    ...report.notes,
    report.teaching,
    '來源：${sourceText(report.source)}'
  ]);
  return zw.PalaceNaming.text(lines.join('\n'));
}
