/// 本命版主題（個性與天賦、婚姻型態、財富格局、健康體質、六親緣分）：看一生的傾向。
///
/// 設定在 assets/natal_topics.json（knowledge/natal_topics.json）：每個主題幾段，每段指定宮位與要取的教材種類。
/// 只整理大耕、簡少年、吳明光的原文與本盤命中的格局，不另寫解讀。「工作方向」沿用 career_fit.dart。
/// PWA 的 mobile/natal_topics.js 逐條對應（app/fixtures/natal_topics.json 對跑）。
library;

import 'career_fit.dart' show CareerItem, CareerSection, CareerFit;
import 'patterns.dart' as pt;
import 'ziwei.dart' as zw;

class NatalTopic {
  const NatalTopic(this.id, this.title, this.question, this.intro, this.fit);
  final String id, title, question, intro;
  final CareerFit fit;

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'question': question, 'intro': intro, ...fit.toJson()};
}

const Set<String> _auxStars = {
  '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '祿存',
};

String _full(String p) => p.endsWith('宮') ? p : '$p宮';

/// kb.json 的宮名（交友在大耕講義寫作僕役宮）
String _kbPalace(String name) => name == '交友' ? '僕役宮' : _full(name);

/// 主題清單（設定檔的順序）
List<Map<String, dynamic>> natalTopicList(Map<String, dynamic> config) =>
    (config['topics'] as List).cast<Map<String, dynamic>>();

NatalTopic natalTopic(
  zw.Chart chart,
  String id, {
  required Map<String, dynamic> config,
  required Map<String, Map<String, dynamic>> kb,
  required List<Map<String, dynamic>> teachers,
  Map<String, dynamic>? patterns,
}) {
  final t = natalTopicList(config).firstWhere((x) => x['id'] == id);
  String text(Map<String, dynamic> e) => (e['text'] as List).cast<String>().join('；');
  Map<String, dynamic> src(Map<String, dynamic> e) =>
      e['source'] is Map ? Map<String, dynamic>.from(e['source'] as Map) : const {};
  bool sameStars(Map<String, dynamic> e, List<String> stars) {
    final a = [...((e['stars'] as List?)?.cast<String>() ?? [e['star'] as String? ?? ''])]..sort();
    final b = [...stars]..sort();
    return a.join('+') == b.join('+');
  }

  List<String> mainsAt(int i) => chart.palaces[i].stars.where(zw.mainStars.contains).toList();
  int? markAt(String mark) {
    for (final p in chart.palaces) {
      if (p.sihuaMarks.containsValue(mark)) return p.index;
    }
    return null;
  }

  final hits = patterns == null ? const <pt.PatternHit>[] : pt.findPatterns(chart, patterns);
  final sections = <CareerSection>[];
  for (final s in (t['sections'] as List).cast<Map<String, dynamic>>()) {
    final key = s['palace'] as String;
    final idx = switch (key) {
      '身宮' => chart.shenIndex,
      '生年忌' => markAt('忌'),
      '生年祿' => markAt('祿'),
      _ => chart.palaces.indexWhere((p) => p.name == key),
    };
    if (idx == null || idx < 0) {
      sections.add(CareerSection('${s['title']}', '本盤沒有可看的宮位。', const []));
      continue;
    }
    final p = chart.palaces[idx];
    final name = p.name;
    final where = _full(zw.pn(name));
    var stars = mainsAt(idx);
    final borrowed = stars.isEmpty;
    if (borrowed) stars = mainsAt(zw.opposite(idx));
    final starText = borrowed
        ? '為空宮，借對宮（${_full(zw.pn(chart.palaces[zw.opposite(idx)].name))}）${stars.join('、')}來看'
        : '，主星 ${stars.join('、')}';
    final lead = switch (key) {
      '身宮' => '身宮在$where（${zw.zhiChars[idx]}）$starText',
      '生年忌' || '生年祿' => () {
          final mark = key == '生年忌' ? '忌' : '祿';
          final star = p.sihuaMarks.entries.firstWhere((e) => e.value == mark).key;
          return '生年$star化$mark在$where（${zw.zhiChars[idx]}）';
        }(),
      _ => '$where在${zw.zhiChars[idx]}$starText',
    };
    final limit = (s['limit'] as int?) ?? 3;
    final raw = <CareerItem>[];
    for (final source in (s['sources'] as List).cast<String>()) {
      if (source == 'kb_star_palace') {
        for (final st in stars) {
          final e = kb['star.$st.${_kbPalace(name)}'];
          if (e != null) raw.add(CareerItem('大耕', '$st在$where', '${e['summary']}', src(e)));
        }
      } else if (source == 'kb_nature') {
        for (final st in stars) {
          final e = kb['nature.$st'];
          if (e != null) raw.add(CareerItem('大耕', '$st 星性', '${e['summary']}', src(e)));
        }
      } else if (source.startsWith('teach_nature:')) {
        var field = source.substring('teach_nature:'.length);
        if (field == '命別') field = '${chart.gender}命';
        for (final st in stars) {
          for (final e in teachers) {
            if (e['type'] == 'star_nature' && e['field'] == field && sameStars(e, [st])) {
              raw.add(CareerItem('${e['teacher']}', '$st $field', text(e), src(e)));
            }
          }
        }
      } else if (source == 'teach_star_palace') {
        for (final st in stars) {
          for (final e in teachers) {
            if (e['type'] == 'star_palace' && e['palace'] == name && sameStars(e, [st])) {
              raw.add(CareerItem('${e['teacher']}', '$st在$where', text(e), src(e)));
            }
          }
        }
        if (stars.length == 2) {
          for (final e in teachers) {
            if (e['type'] == 'star_palace' && e['palace'] == name && sameStars(e, stars)) {
              raw.add(CareerItem('${e['teacher']}', '${stars.join('')}在$where', text(e), src(e)));
            }
          }
        }
      } else if (source == 'aux') {
        for (final st in p.stars.where(_auxStars.contains)) {
          for (final e in teachers) {
            if (e['type'] == 'star_palace' && e['palace'] == name && sameStars(e, [st])) {
              raw.add(CareerItem('${e['teacher']}', '$st在$where', text(e), src(e)));
            }
          }
        }
      } else if (source == 'teach_sihua') {
        for (final m in p.sihuaMarks.entries) {
          for (final e in teachers) {
            if (e['type'] == 'sihua_palace' && e['palace'] == name && sameStars(e, ['化${m.value}'])) {
              raw.add(CareerItem('${e['teacher']}', '化${m.value}在$where（${m.key}）', text(e), src(e)));
            }
          }
        }
      } else if (source == 'teach_rules') {
        var n = 0;
        for (final e in teachers) {
          if (n >= limit) break;
          if (e['type'] == 'palace_rule' && e['palace'] == name) {
            raw.add(CareerItem('${e['teacher']}', '${e['title']}', text(e), src(e)));
            n++;
          }
        }
      } else if (source == 'patterns') {
        for (final h in hits) {
          if (h.index == idx) {
            raw.add(CareerItem('格局', '${h.name}（${h.kind}）', zw.PalaceNaming.text(h.reading), h.source));
          }
        }
      }
    }
    final seen = <String>{};
    final items = [
      for (final it in raw)
        if (seen.add('${it.teacher}|${it.text}')) it,
    ].take(14).toList();
    sections.add(CareerSection('${s['title']}', lead, items));
  }

  // 關鍵字：設定檔指定宮位的主星在大耕講義的標籤
  final kp = t['keywords'] as String?;
  final keywords = <String>[];
  if (kp != null) {
    final i = chart.palaces.indexWhere((p) => p.name == kp);
    var stars = mainsAt(i);
    if (stars.isEmpty) stars = mainsAt(zw.opposite(i));
    for (final st in stars) {
      for (final tag in ((kb['star.$st.${_kbPalace(kp)}']?['tags'] as List?) ?? const []).cast<String>()) {
        if (!keywords.contains(tag)) keywords.add(tag);
      }
    }
  }
  return NatalTopic('${t['id']}', '${t['title']}', '${t['question']}', '${t['intro']}',
      CareerFit(sections, keywords.take(8).toList()));
}
