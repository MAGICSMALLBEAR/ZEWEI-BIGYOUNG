/// 時間尺度疊併：大限、流年、流月、流日、流時各取三張盤一組，看每一格的宮位、星曜、四化疊併。
///
/// 依據大耕進階班 p7–9「疊宮」：本命是地基、大限是房子、小限是自己今年的想法做法、流年是外界的影響；
/// 上面（時間單位小）的宮位是在乎與追求，下面的宮位是影響的基礎，通常下面影響上面；
/// 上面出現四化或煞忌時也要考量逆反影響；一次最多疊三張盤；大的時間單位沒跡象，小的影響也小。
/// 操作定義（徵兆沿用三代論、逆反、影響較小、視窗外的層不算徵兆）見 app/time_stack.py 檔頭。
///
/// 與 app/time_stack.py、mobile/time_stack.js 逐條對應，由 app/fixtures/expected.json 三語言對跑。
library;

import 'ziwei.dart' as zw;

/// 尺度 → 三張盤（由下而上：時間單位大 → 小）
const stackWindows = <String, List<String>>{
  '大限': ['本命', '大限'],
  '流年': ['本命', '大限', '流年'],
  '流月': ['大限', '流年', '流月'],
  '流日': ['流年', '流月', '流日'],
  '流時': ['流月', '流日', '流時'],
};
const _natalSha = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
const _flowPrefix = '大年月日時';

/// 流曜（大羊、年祿、日陀…）去掉層字頭；不是流曜回傳 null
String? flowKind(String name) =>
    name.length == 2 && _flowPrefix.contains(name[0]) ? name[1] : null;

/// 一格在一層的狀況
class StackLayer {
  StackLayer(this.layer, this.name, this.hua, this.chong, this.flow, this.bad, this.good);
  final String layer;

  /// 這層在這一格的宮名
  final String name;

  /// 本宮星的這層四化、對宮來沖的化忌：(星, 祿權科忌)
  final List<(String, String)> hua, chong;

  /// 這層落在本宮的流曜
  final List<String> flow;

  /// 凶、吉徵兆（說明文字）
  final List<String> bad, good;

  Map<String, Object?> toJson() => {
        'layer': layer, 'name': name,
        'hua': [for (final h in hua) [h.$1, h.$2]],
        'chong': [for (final h in chong) [h.$1, h.$2]],
        'flow': flow, 'bad': bad, 'good': good,
      };
}

class StackCell {
  StackCell({
    required this.index,
    required this.small,
    required this.stars,
    required this.borrowed,
    required this.layers,
    required this.reverse,
    required this.weak,
    required this.stack,
    required this.same,
  });
  final int index;

  /// 流年尺度時，小限在這一格的宮名（自己今年的想法、做法）
  final String? small;
  final List<String> stars, borrowed;

  /// 由下而上
  final List<StackLayer> layers;

  /// 最上層在本宮有四化、羊陀，或其化忌從對宮沖入
  final bool reverse;

  /// 最上層有此向徵兆、較大的層都沒有（影響較小）
  final List<String> weak;

  /// 疊忌、疊祿、煞疊煞：(種類, 哪幾層)
  final List<(String, List<String>)> stack;

  /// 宮名相同的兩層
  final List<(String, String)> same;

  List<String> get names => [for (final l in layers) l.name];
  int get badLayers => layers.where((l) => l.bad.isNotEmpty).length;
  int get goodLayers => layers.where((l) => l.good.isNotEmpty).length;
  StackLayer get top => layers.last;

  Map<String, Object?> toJson() => {
        'index': index, 'names': names, 'small': small, 'stars': stars, 'borrowed': borrowed,
        'layers': [for (final l in layers) l.toJson()],
        'reverse': reverse, 'weak': weak,
        'stack': [for (final s in stack) [s.$1, s.$2]],
        'same': [for (final s in same) [s.$1, s.$2]],
        'bad_layers': badLayers, 'good_layers': goodLayers,
      };
}

class TimeStack {
  TimeStack(this.scale, this.window, this.missing, this.cells, this.highlights);
  final String scale;
  final List<String> window, missing;
  final List<StackCell> cells;

  /// 全盤重點：最上層有徵兆的格，依幾層有凶、幾層有吉排序
  final List<int> highlights;

  Map<String, Object?> toJson() => {
        'scale': scale, 'window': window, 'missing': missing,
        'cells': [for (final c in cells) c.toJson()], 'highlights': highlights,
      };
}

class _View {
  _View(this.label, this.names, this.hua, this.flow);
  final String label;
  final Map<int, String> names;
  final Map<String, String> hua;
  final Map<String, int> flow;
}

_View _view(zw.Chart chart, String label, zw.Period? per) {
  if (per == null) {
    final hua = <String, String>{};
    for (final p in chart.palaces) {
      hua.addAll(p.sihuaMarks);
    }
    return _View(label, {for (final p in chart.palaces) p.index: p.name}, hua, const {});
  }
  // Dart 運限四化為 標記→星
  return _View(label, per.names, {for (final e in per.sihuaMap.entries) e.value: e.key}, per.stars);
}

StackLayer _cellLayer(zw.Chart chart, _View v, int i) {
  final here = [...chart.palaces[i].stars]..sort();
  final there = [...chart.palaces[zw.opposite(i)].stars]..sort();
  final hua = [for (final s in here) if (v.hua[s] != null) (s, v.hua[s]!)];
  final chong = [for (final s in there) if (v.hua[s] == '忌') (s, '忌')];
  final zhao = [for (final s in there) if (const ['祿', '權', '科'].contains(v.hua[s])) (s, v.hua[s]!)];
  final flow = [for (final e in v.flow.entries) if (e.value == i && flowKind(e.key) != null) e.key]..sort();
  final sha = [
    if (v.label == '本命') ...here.where(_natalSha.contains),
    ...flow.where((n) => const ['羊', '陀'].contains(flowKind(n))),
  ];
  final lu = [
    if (v.label == '本命' && here.contains('祿存')) '祿存',
    ...flow.where((n) => flowKind(n) == '祿'),
  ];
  final bad = [
    for (final (s, m) in hua) if (m == '忌') '$s化忌',
    for (final (s, _) in chong) '$s化忌（沖）',
    ...sha,
  ];
  final good = [
    for (final (s, m) in hua) if (m != '忌') '$s化$m',
    for (final (s, m) in zhao) '$s化$m（照）',
    ...lu,
  ];
  return StackLayer(v.label, v.names[i]!, hua, chong, flow, bad, good);
}

/// periods：層名 → 盤（大限、流年、小限、流月、流日、流時）；本命不用給。視窗內缺的層列在 missing。
TimeStack timeStack(zw.Chart chart, String scale, Map<String, zw.Period> periods) {
  final window = stackWindows[scale]!;
  final missing = [for (final w in window) if (w != '本命' && periods[w] == null) w];
  final views = [
    for (final w in window)
      if (!missing.contains(w)) _view(chart, w, w == '本命' ? null : periods[w])
  ];
  final small = scale == '流年' ? periods['小限'] : null;
  final cells = <StackCell>[];
  for (var i = 0; i < 12; i++) {
    final layers = [for (final v in views) _cellLayer(chart, v, i)];
    final mains = chart.palaces[i].stars.where(zw.mainStars.contains).toList()..sort();
    final borrowed = mains.isNotEmpty
        ? <String>[]
        : (chart.palaces[zw.opposite(i)].stars.where(zw.mainStars.contains).toList()..sort());
    final top = layers.last;
    final reverse = top.hua.isNotEmpty ||
        top.chong.isNotEmpty ||
        top.flow.any((n) => const ['羊', '陀'].contains(flowKind(n)));
    final lower = layers.sublist(0, layers.length - 1);
    final weak = [
      if (top.bad.isNotEmpty && layers.length > 1 && !lower.any((x) => x.bad.isNotEmpty)) '凶',
      if (top.good.isNotEmpty && layers.length > 1 && !lower.any((x) => x.good.isNotEmpty)) '吉',
    ];
    final tests = <(String, bool Function(StackLayer))>[
      ('疊忌', (x) => x.hua.any((h) => h.$2 == '忌')),
      ('疊祿', (x) => x.hua.any((h) => h.$2 == '祿') || x.good.any((s) => s == '祿存' || flowKind(s) == '祿')),
      ('煞疊煞', (x) => x.bad.any((s) => !s.endsWith('）') && !s.contains('化'))),
    ];
    final stack = <(String, List<String>)>[
      for (final (kind, test) in tests)
        if (layers.where(test).length >= 2) (kind, [for (final x in layers.where(test)) x.layer])
    ];
    final same = <(String, String)>[
      for (var n = 0; n < layers.length; n++)
        for (final b in layers.sublist(n + 1))
          if (layers[n].name == b.name) (layers[n].layer, b.layer)
    ];
    cells.add(StackCell(
      index: i,
      small: small?.names[i],
      stars: mains,
      borrowed: borrowed,
      layers: layers,
      reverse: reverse,
      weak: weak,
      stack: stack,
      same: same,
    ));
  }
  final ranked = cells.where((c) => c.layers.isNotEmpty && (c.top.bad.isNotEmpty || c.top.good.isNotEmpty)).toList()
    ..sort((a, b) {
      final d = b.badLayers - a.badLayers;
      if (d != 0) return d;
      final g = b.goodLayers - a.goodLayers;
      return g != 0 ? g : a.index - b.index;
    });
  return TimeStack(scale, [for (final v in views) v.label], missing, cells, [for (final c in ranked) c.index]);
}

/// 依年（與選填的農曆月、日、時支）取各層盤；介面直接用運限列選好的盤
Map<String, zw.Period> stackPeriods(zw.Chart chart, int year,
    {int? month, int? day, int? hourZhi, bool leap = false}) {
  final ov = zw.overlay(chart, year);
  final out = <String, zw.Period>{'大限': ov.decade, '流年': ov.annual, '小限': ov.small};
  if (month != null) {
    out['流月'] = zw.monthPeriod(chart, year, month, leap: leap);
    if (day != null) {
      final dp = zw.dayPeriod(chart, year, month, day, leap: leap).$1;
      out['流日'] = dp;
      if (hourZhi != null) out['流時'] = zw.hourPeriod(chart, dp, hourZhi);
    }
  }
  return out;
}

/// 解析的一行：種類（head 標題、pair 宮位疊併、small 小限、star 星曜、sign 四化煞忌、note 提示、src 依據）與文字
typedef StackLine = (String kind, String text);

/// 一格的參考解析。meaning(宮名) 給宮義（入門班 p16 起），starPalace(星, 宮名) 給星曜在該宮的解讀，pn 換顯示宮名。
/// 輔星（六吉、祿存、六煞）：解析裡看最上層宮名的老師說法
const stackAuxStars = ['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];

/// 老師的星曜在宮條目（teachers.json 的 star_palace）→ 一行：簡少年、吳明光各取前兩點
String? stackAuxText(List<Map<String, dynamic>> entries) {
  final parts = <String>[];
  for (final t in const ['簡少年', '吳明光']) {
    for (final e in entries) {
      if (e['teacher'] != t) continue;
      final raw = e['text'];
      final text = raw is List ? raw.take(2).join('、') : '${raw ?? ''}';
      if (text.isNotEmpty) parts.add('$t：$text');
      break;
    }
  }
  return parts.isEmpty ? null : parts.join('；');
}

/// 一格的參考解析。[natalStars] 是這一格的本命星曜（挑輔星用），[auxPalace] 給輔星在宮的老師說法，
/// [rules] 是 overlay_rules.json（列出這一格符合的進階班疊宮原句）
List<StackLine> stackReading(
  TimeStack ts,
  int index, {
  required String Function(String palace) meaning,
  required String? Function(String star, String palace) starPalace,
  String Function(String palace) pn = _same,
  List<String> natalStars = const [],
  String? Function(String star, String palace)? auxPalace,
  Map<String, dynamic>? rules,
}) {
  final c = ts.cells[index];
  if (c.layers.isEmpty) return const [];
  String lab(StackLayer x) => '${x.layer}${pn(x.name)}';
  // 宮義去掉「講義以…為主」這類編注，只留宮位本身的意思
  String mean(String name) => meaning(name)
      .replaceAll(RegExp(r'[。．]+$'), '')
      .split('；')
      .where((x) => !x.contains('講義'))
      .join('；');
  final top = c.top;
  final down = c.layers.reversed.toList();
  final out = <StackLine>[
    ('head', '${lab(top)}（${zw.zhiChars[index]}）${down.length > 1 ? '疊 ${down.skip(1).map(lab).join('、')}' : ''}'),
  ];
  for (var k = 0; k < down.length - 1; k++) {
    final u = down[k], d = down[k + 1];
    out.add(('pair', u.name == d.name
        ? '${lab(u)}與${lab(d)}同名相疊：這個主題在兩層時間都被凸顯。'
        : '${lab(u)}疊${lab(d)}：在乎的是「${mean(u.name)}」，以「${mean(d.name)}」的狀況為基礎（下面影響上面）。'));
  }
  if (c.small != null) {
    out.add(('small', '小限${pn(c.small!)}：自己今年的想法、做法落在這一格（小限與流年同層，流年是外界給的影響）。'));
  }
  final stars = c.stars.isNotEmpty ? c.stars : c.borrowed;
  if (stars.isEmpty) {
    out.add(('star', '空宮，對宮也沒有主星，看輔星與四化。'));
  } else if (c.stars.isEmpty) {
    out.add(('star', '空宮，借對宮 ${stars.join('、')} 來看。'));
  }
  final seen = <String>{};
  for (final x in down) {
    if (!seen.add(x.name)) continue;
    for (final s in stars) {
      final t = starPalace(s, x.name);
      if (t != null && t.isNotEmpty) out.add(('star', '$s在${pn(x.name)}（${x.layer}）：$t'));
    }
  }
  if (auxPalace != null) {
    for (final s in stackAuxStars) {
      if (!natalStars.contains(s)) continue;
      final t = auxPalace(s, top.name);
      if (t != null && t.isNotEmpty) out.add(('aux', '$s在${pn(top.name)}（${top.layer}）：$t'));
    }
  }
  // 進階班疊宮原句：各層宮名都對上（視窗外的層不算），有指定主星時本宮要有其中一顆
  const keyOf = {'本命': 'natal', '大限': 'decade', '流年': 'annual'};
  final named = <String, String>{
    for (final x in c.layers)
      if (keyOf[x.layer] != null) keyOf[x.layer]!: x.name,
    if (c.small != null) 'small': c.small!,
  };
  for (final r in (rules?['stack'] as List?) ?? const []) {
    final when = (r['when'] as Map).cast<String, dynamic>();
    if (when.entries.any((e) => named[e.key] != e.value)) continue;
    final need = ((r['stars'] as List?) ?? const []).cast<String>();
    if (need.isNotEmpty && !need.any(c.stars.contains)) continue;
    final lt = [
      for (final (k, label) in const [('annual', '流年'), ('small', '小限'), ('decade', '大限'), ('natal', '本命')])
        if (when[k] != null) '$label${pn(when[k] as String)}'
    ].join('疊');
    final src = (r['source'] as Map?) ?? const {};
    final pages = ((src['pages'] as List?) ?? [src['page']]).where((p) => p != null).map((p) => 'p$p').join('、');
    out.add(('rule', '進階班疊宮（$lt）：${r['reading']}（${src['book'] ?? '進階班'} $pages）'));
  }
  for (final x in down) {
    final parts = [
      if (x.bad.isNotEmpty) '凶 ${x.bad.join('、')}',
      if (x.good.isNotEmpty) '吉 ${x.good.join('、')}',
    ];
    out.add(('sign', '${lab(x)}：${parts.isEmpty ? '沒有四化、煞忌' : parts.join('；')}'));
  }
  if (c.reverse) out.add(('note', '最上層（${top.layer}）在本宮有四化或煞忌：也要考量上方逆反影響下方。'));
  for (final k in c.weak) {
    out.add(('note', '${top.layer}的$k徵兆在較大的時間層都沒有出現：大的時間單位沒有跡象，小的時間區段影響也小。'));
  }
  if (c.layers.length >= 3 && c.badLayers == c.layers.length) {
    out.add(('note', '三層都有凶徵兆：三代都有徵兆，事件才會發生（三代論）。'));
  }
  if (c.layers.length >= 3 && c.goodLayers == c.layers.length) {
    out.add(('note', '三層都有吉徵兆：好事三代都有好徵兆（三代論）。'));
  }
  for (final (kind, ls) in c.stack) {
    out.add(('note', '$kind：${ls.join('、')}同在這一格。'));
  }
  out.add(('src', '依據：大耕進階班 p7–9 疊宮（宮位疊併、逆反、大小時間單位）；徵兆判定沿用三代論的簡化規則。以上是參考整理，不是斷語。'));
  return out;
}

String _same(String s) => s;
