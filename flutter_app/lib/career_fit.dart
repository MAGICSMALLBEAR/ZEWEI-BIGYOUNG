/// 「適合什麼工作」：本命盤的工作方向（問題導向首頁的一個按鈕）。
///
/// 從現有教材整理，不另外編造：
///   1. 工作舞台：官祿宮主星（空宮借對宮夫妻宮）——大耕入門班「星曜入官祿宮」＋簡少年、吳明光的星入官祿說法；
///      官祿宮內的六吉六煞若教材有說法也列出
///   2. 做事風格：命宮主星（空宮借遷移宮）——大耕星性＋簡少年「事件形象」
///   3. 生年四化落在命、財、官、遷時，各老師對該四化入宮的說法
///   關鍵字取官祿宮主星在大耕講義的標籤。
/// 直接吃 kb.json、teachers.json 的原始資料，PWA 的 mobile/career.js 逐條對應（app/fixtures/career.json 對跑）。
library;

import 'ziwei.dart' as zw;

class CareerItem {
  const CareerItem(this.teacher, this.title, this.text, this.source);
  final String teacher, title, text;
  final Map<String, dynamic> source;

  Map<String, dynamic> toJson() => {'teacher': teacher, 'title': title, 'text': text, 'source': source};
}

class CareerSection {
  const CareerSection(this.title, this.lead, this.items);
  final String title, lead;
  final List<CareerItem> items;

  Map<String, dynamic> toJson() =>
      {'title': title, 'lead': lead, 'items': [for (final i in items) i.toJson()]};
}

class CareerFit {
  const CareerFit(this.sections, this.keywords);
  final List<CareerSection> sections;
  final List<String> keywords;

  Map<String, dynamic> toJson() =>
      {'sections': [for (final s in sections) s.toJson()], 'keywords': keywords};
}

const Set<String> _luckySha = {
  '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '祿存',
};

String _full(String p) => p.endsWith('宮') ? p : '$p宮';

CareerFit careerFit(zw.Chart chart, Map<String, Map<String, dynamic>> kb, List<Map<String, dynamic>> teachers) {
  int idxOf(String name) => chart.palaces.indexWhere((p) => p.name == name);
  List<String> mains(int i) => chart.palaces[i].stars.where(zw.mainStars.contains).toList();
  String text(Map<String, dynamic> e) => (e['text'] as List).cast<String>().join('；');
  Map<String, dynamic> src(Map<String, dynamic> e) =>
      e['source'] is Map ? Map<String, dynamic>.from(e['source'] as Map) : const {};
  bool sameStars(Map<String, dynamic> e, List<String> stars) {
    final a = [...((e['stars'] as List?)?.cast<String>() ?? [e['star'] as String? ?? ''])]..sort();
    final b = [...stars]..sort();
    return a.join('+') == b.join('+');
  }

  Iterable<Map<String, dynamic>> teach(String type, List<String> stars, String palace) => teachers.where(
      (e) => e['type'] == type && (e['palace'] ?? e['field']) == palace && sameStars(e, stars));

  // 1. 工作舞台：官祿宮
  final guan = idxOf('官祿');
  var guanStars = mains(guan);
  var lead1 = '${zw.pn('官祿')}宮在${zw.zhiChars[guan]}，主星 ${guanStars.join('、')}';
  if (guanStars.isEmpty) {
    guanStars = mains(zw.opposite(guan));
    lead1 = '${zw.pn('官祿')}宮在${zw.zhiChars[guan]}為空宮，借對宮（夫妻宮）${guanStars.join('、')}來看';
  }
  final items1 = <CareerItem>[];
  final keywords = <String>[];
  for (final s in guanStars) {
    final e = kb['star.$s.官祿宮'];
    if (e != null) {
      items1.add(CareerItem('大耕', '$s在${zw.pn('官祿')}宮', '${e['summary']}', src(e)));
      for (final t in (e['tags'] as List? ?? const []).cast<String>()) {
        if (!keywords.contains(t)) keywords.add(t);
      }
    }
    for (final t in teach('star_palace', [s], '官祿')) {
      items1.add(CareerItem('${t['teacher']}', '$s在${zw.pn('官祿')}宮', text(t), src(t)));
    }
  }
  if (guanStars.length == 2) {
    for (final t in teach('star_palace', guanStars, '官祿')) {
      items1.add(CareerItem('${t['teacher']}', '${guanStars.join('')}在${zw.pn('官祿')}宮', text(t), src(t)));
    }
  }
  for (final s in chart.palaces[guan].stars.where(_luckySha.contains)) {
    for (final t in teach('star_palace', [s], '官祿')) {
      items1.add(CareerItem('${t['teacher']}', '$s在${zw.pn('官祿')}宮', text(t), src(t)));
    }
  }

  // 2. 做事風格：命宮主星
  final ming = chart.mingIndex;
  var mingStars = mains(ming);
  var lead2 = '命宮在${zw.zhiChars[ming]}，主星 ${mingStars.join('、')}';
  if (mingStars.isEmpty) {
    mingStars = mains(zw.opposite(ming));
    lead2 = '命宮在${zw.zhiChars[ming]}為空宮，借對宮（遷移宮）${mingStars.join('、')}來看';
  }
  final items2 = <CareerItem>[];
  for (final s in mingStars) {
    final n = kb['nature.$s'];
    if (n != null) items2.add(CareerItem('大耕', '$s 星性', '${n['summary']}', src(n)));
    for (final t in teach('star_nature', [s], '事件形象')) {
      items2.add(CareerItem('${t['teacher']}', '$s 事件形象', text(t), src(t)));
    }
  }

  // 3. 生年四化落在命、財、官、遷
  final items3 = <CareerItem>[];
  final hits = <String>[];
  for (final name in const ['官祿', '財帛', '命宮', '遷移']) {
    final p = chart.palaces[idxOf(name)];
    for (final e in p.sihuaMarks.entries) {
      hits.add('${e.key}化${e.value}在${_full(zw.pn(name))}');
      for (final t in teach('sihua_palace', ['化${e.value}'], name)) {
        items3.add(CareerItem('${t['teacher']}', '化${e.value}在${_full(zw.pn(name))}（${e.key}）', text(t), src(t)));
      }
    }
  }
  final lead3 = hits.isEmpty ? '生年四化都不在命、財、官、遷四宮。' : '生年四化：${hits.join('、')}';

  return CareerFit([
    CareerSection('工作舞台', lead1, items1),
    CareerSection('做事風格', lead2, items2),
    CareerSection('生年四化與工作', lead3, items3),
  ], keywords.take(8).toList());
}
