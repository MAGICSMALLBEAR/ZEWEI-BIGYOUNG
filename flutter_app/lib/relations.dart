/// 看一個宮位的四面：三方四正（含三合拱）、夾宮、暗合宮。
///
/// 簡少年 ch11-1 p14–19「看一個宮位的順序」與權重：本宮、對宮、夾宮、暗合宮 100%，三方 50%；
/// 三方與暗合宮看有四化的主星和輔星，夾宮要星星成對才有效果。
/// 拱＝三方四正同時拱一個宮位（大耕入門班 p034–036「坐照沖夾拱會」）。
/// 暗合宮的四化（簡少年 ch10 p131）：暗祿不為人知的錢、暗權實際權力大但沒人知道、
/// 暗科專業圈小圈子出名、暗忌不為人知的痛苦。
///
/// 與 app/relations.py、mobile/relations.js 逐條對應，由 app/fixtures/expected.json 三語言對跑。
library;

import 'ziwei.dart' as zw;

const goodStars = ['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬'];
const badStars = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
const _flowKind = {
  '祿': '祿存', '羊': '擎羊', '陀': '陀羅', '魁': '天魁', '鉞': '天鉞',
  '昌': '文昌', '曲': '文曲', '馬': '天馬',
};
const _luStars = ['祿存'];
const _starPairs = [
  ('紫府夾', '吉', '紫微', '天府'),
  ('日月夾', '吉', '太陽', '太陰'),
  ('昌曲夾', '吉', '文昌', '文曲'),
  ('左右夾', '吉', '左輔', '右弼'),
  ('魁鉞夾', '吉', '天魁', '天鉞'),
  ('火鈴夾', '凶', '火星', '鈴星'),
  ('空劫夾', '凶', '地空', '地劫'),
  ('羊陀夾', '凶', '擎羊', '陀羅'),
];
const _huaPairs = {
  '祿祿': '雙祿夾', '權權': '雙權夾', '科科': '雙科夾',
  '祿權': '祿權夾', '權科': '科權夾', '祿科': '祿科夾',
};
const _huaRank = {'祿': 0, '權': 1, '科': 2, '忌': 3};
const _gongPairs = [('左右拱', '左輔', '右弼'), ('昌曲拱', '文昌', '文曲'), ('魁鉞拱', '天魁', '天鉞')];
const _roleWeight = {'本宮': 1.0, '對宮': 1.0, '三方': 0.5};

/// 暗合宮的四化（簡少年 ch10 p131）
const anheMeaning = {
  '祿': '不為人知的錢',
  '權': '實際上權力很大但沒人知道',
  '科': '專業圈、小圈子出名',
  '忌': '不為人知的痛苦',
};
const _anheNotes = [
  (['疾厄', '遷移'], '疾厄暗合遷移：身體狀況受外出影響，遷移宮好則外出身體也爽快', 126),
  (['福德', '兄弟'], '福德暗合兄弟：精神狀況與手足、母親的相處有關，兄弟宮有祿則手足、母親帶來快樂', 129),
];

/// 夾宮、三合拱、明暗組合的講義說明（簡少年 ch11 p11–13、ch2 p60、ch10 p127–128；大耕入門班 p036）
const relationReading = {
  '紫府夾': '尊貴', '日月夾': '太陽太陰相夾，主名聲', '昌曲夾': '文藝、藝術類',
  '左右夾': '左輔右弼相夾，貴人幫襯', '魁鉞夾': '天魁天鉞相夾，長輩幫忙',
  '火鈴夾': '爆發式憤怒、瞬間、燒起來', '火鈴夾忌': '化忌被火鈴所夾，突發變故',
  '空劫夾': '虛無、反潮流、異於平常',
  '羊陀夾': '被夾的宮位負面化才成立', '羊陀夾忌': '化忌被羊陀所夾，進退兩難',
  '雙祿夾': '吉利的夾', '雙權夾': '吉利的夾', '雙科夾': '吉利的夾',
  '祿權夾': '吉利的夾', '科權夾': '吉利的夾', '祿科夾': '吉利的夾',
  '雙忌夾': '被夾的宮位有雙化忌特質', '雙忌夾忌': '等同被夾的宮位有三個忌',
  '左右拱': '左輔右弼在三方四正同拱本宮', '昌曲拱': '文昌文曲在三方四正同拱本宮',
  '魁鉞拱': '天魁天鉞在三方四正同拱本宮', '祿馬拱': '祿與天馬在三方四正會合',
  '三奇拱': '同一層的祿權科都在三方四正', '煞忌沖': '對宮或三方有煞星、化忌來沖',
  '明祿暗祿': '三方四正有祿、暗合宮也有祿（財帛宮最好的格局）',
  '明祿暗忌': '表面賺錢、私下賠錢', '明科暗祿': '表面有名聲、私下有錢',
};

/// 一層：名稱、星→祿權科忌、流曜→宮位
typedef RelLayer = (String label, Map<String, String> sihua, Map<String, int> flow);

/// 要疊的層：本命一定有；給 overlay 時加大限、流年
List<RelLayer> relationLayers(zw.Chart chart, [zw.Overlay? ov]) {
  final natal = <String, String>{};
  for (final p in chart.palaces) {
    natal.addAll(p.sihuaMarks);
  }
  Map<String, String> flip(zw.Period per) => {for (final e in per.sihuaMap.entries) e.value: e.key};
  return [
    ('本命', natal, const {}),
    if (ov != null) ...[
      ('大限', flip(ov.decade), {...ov.decade.stars}),
      ('流年', flip(ov.annual), {...ov.annual.stars}),
    ],
  ];
}

/// 一個四化：(層, 星, 祿權科忌)
typedef RelHua = (String layer, String star, String mark);

class RelPalace {
  const RelPalace(this.role, this.index, this.weight, this.main, this.good, this.bad, this.hua);
  final String role;
  final int index;
  final double weight;
  final List<String> main, good, bad;
  final List<RelHua> hua;
  Map<String, Object?> toJson() => {
        'role': role, 'index': index, 'weight': weight, 'main': main, 'good': good, 'bad': bad,
        'hua': [for (final h in hua) [h.$1, h.$2, h.$3]],
      };
}

/// 三合拱：名稱、吉凶、成員（星或「流年天同化祿」, 宮位）
class RelGong {
  const RelGong(this.name, this.kind, this.members);
  final String name, kind;
  final List<(String, int)> members;
}

/// 夾：名稱、吉凶（未成立為「中」）、左右兩邊的星或四化、是否成立
class RelFlank {
  const RelFlank(this.name, this.kind, this.pair, this.ok);
  final String name, kind;
  final List<String> pair;
  final bool ok;
}

class PalaceRelations {
  const PalaceRelations({
    required this.index,
    required this.layers,
    required this.szz,
    required this.gong,
    required this.flankIndex,
    required this.flank,
    required this.anheIndex,
    required this.anheHua,
    required this.anheCombos,
    required this.anheNotes,
    required this.tally,
  });
  final int index;
  final List<String> layers;
  final List<RelPalace> szz;
  final List<RelGong> gong;
  final List<int> flankIndex;
  final List<RelFlank> flank;
  final int anheIndex;
  final List<RelHua> anheHua;
  final List<(String, String)> anheCombos;
  final List<(String, int)> anheNotes;

  /// 加權計數：祿權科忌、吉星、煞星
  final Map<String, double> tally;

  /// 與 Python palace_relations 相同的 JSON 結構（對跑用）
  Map<String, Object?> toJson() => {
        'index': index,
        'layers': layers,
        'szz': [for (final x in szz) x.toJson()],
        'gong': [
          for (final g in gong) [g.name, g.kind, [for (final m in g.members) [m.$1, m.$2]]]
        ],
        'flank': {
          'index': flankIndex,
          'pairs': [for (final f in flank) [f.name, f.kind, f.pair, f.ok]],
        },
        'anhe': {
          'index': anheIndex,
          'hua': [for (final h in anheHua) [h.$1, h.$2, h.$3]],
          'combos': [for (final c in anheCombos) [c.$1, c.$2]],
          'notes': [for (final n in anheNotes) [n.$1, n.$2]],
        },
        'tally': tally,
      };
}

String? _kindOf(String name) {
  if (goodStars.contains(name) || badStars.contains(name) || zw.mainStars.contains(name)) return name;
  if (name.length == 2 && '大年'.contains(name[0])) return _flowKind[name[1]];
  return null;
}

List<String> _starsAt(zw.Chart chart, List<RelLayer> layers, int j) {
  final out = [...chart.palaces[j].stars]..sort();
  for (final (_, _, flow) in layers) {
    out.addAll([for (final e in flow.entries) if (e.value == j && _kindOf(e.key) != null) e.key]..sort());
  }
  return out;
}

List<RelHua> _huaAt(zw.Chart chart, List<RelLayer> layers, int j) {
  final stars = [...chart.palaces[j].stars]..sort();
  return [
    for (final (label, sh, _) in layers)
      for (final s in stars)
        if (sh[s] != null) (label, s, sh[s]!)
  ];
}

bool _hasLu(List<String> stars, List<RelHua> hua) =>
    stars.any((s) => _luStars.contains(_kindOf(s))) || hua.any((h) => h.$3 == '祿');

/// 依祿權科忌排序（同級維持原順序）
List<RelHua> _byRank(List<RelHua> hs) {
  final idx = [for (var n = 0; n < hs.length; n++) n];
  idx.sort((a, b) {
    final d = _huaRank[hs[a].$3]! - _huaRank[hs[b].$3]!;
    return d != 0 ? d : a - b;
  });
  return [for (final n in idx) hs[n]];
}

PalaceRelations palaceRelations(zw.Chart chart, int i, [List<RelLayer>? layers]) {
  final ly = (layers == null || layers.isEmpty) ? relationLayers(chart) : layers;
  final opp = zw.opposite(i);
  final s3 = zw.sanhe(i);
  final fl = zw.flanking(i);
  final left = fl[0], right = fl[1];
  final k = zw.anhe(i);
  final tally = <String, double>{'祿': 0.0, '權': 0.0, '科': 0.0, '忌': 0.0, '吉': 0.0, '煞': 0.0};

  // 1. 三方四正
  final szz = <RelPalace>[];
  for (final (role, j) in [('本宮', i), ('對宮', opp), ('三方', s3[0]), ('三方', s3[1])]) {
    final stars = _starsAt(chart, ly, j);
    final hua = _huaAt(chart, ly, j);
    final w = _roleWeight[role]!;
    final good = stars.where((s) => goodStars.contains(_kindOf(s))).toList();
    final bad = stars.where((s) => badStars.contains(_kindOf(s))).toList();
    tally['吉'] = tally['吉']! + w * good.length;
    tally['煞'] = tally['煞']! + w * bad.length;
    for (final h in hua) {
      tally[h.$3] = tally[h.$3]! + w;
    }
    szz.add(RelPalace(role, j, w, stars.where(zw.mainStars.contains).toList(), good, bad, hua));
  }

  // 三合拱
  final gong = <RelGong>[];
  final where = [
    for (final x in szz)
      for (final s in [...x.main, ...x.good, ...x.bad]) (s, x.index)
  ];
  bool notAllSelf(List<(String, int)> ms) => !ms.every((m) => m.$2 == i);
  for (final (name, a, b) in _gongPairs) {
    final ma = where.where((m) => _kindOf(m.$1) == a).toList();
    final mb = where.where((m) => _kindOf(m.$1) == b).toList();
    if (ma.isNotEmpty && mb.isNotEmpty && notAllSelf([...ma, ...mb])) {
      gong.add(RelGong(name, '吉', [...ma, ...mb]));
    }
  }
  final lu = [
    ...where.where((m) => _luStars.contains(_kindOf(m.$1))),
    for (final x in szz)
      for (final h in x.hua)
        if (h.$3 == '祿') ('${h.$1}${h.$2}化祿', x.index)
  ];
  final ma = where.where((m) => _kindOf(m.$1) == '天馬').toList();
  if (lu.isNotEmpty && ma.isNotEmpty && notAllSelf([...lu, ...ma])) {
    gong.add(RelGong('祿馬拱', '吉', [...lu, ...ma]));
  }
  for (final (label, _, _) in ly) {
    final hits = [
      for (final x in szz)
        for (final h in x.hua)
          if (h.$1 == label && '祿權科'.contains(h.$3)) ('$label${h.$2}化${h.$3}', x.index)
    ];
    final got = {for (final m in hits) m.$1[m.$1.length - 1]};
    if (got.length == 3) gong.add(RelGong('三奇拱（$label）', '吉', hits));
  }
  final chong = [
    for (final x in szz)
      if (x.role != '本宮')
        for (final s in x.bad) (s, x.index),
    for (final x in szz)
      if (x.role != '本宮')
        for (final h in x.hua)
          if (h.$3 == '忌') ('${h.$1}${h.$2}化忌', x.index),
  ];
  if (chong.isNotEmpty) gong.add(RelGong('煞忌沖', '凶', chong));

  // 2. 夾宮：成對才算
  final self = szz[0];
  final selfStars = [...self.main, ...self.good, ...self.bad];
  final selfJi = self.hua.any((h) => h.$3 == '忌');
  final selfBad = selfJi || self.bad.isNotEmpty;
  final ls = _starsAt(chart, ly, left), rs = _starsAt(chart, ly, right);
  final flank = <RelFlank>[];
  for (final (name0, kind, a, b) in _starPairs) {
    var name = name0;
    final la = ls.where((s) => _kindOf(s) == a).toList(), lb = ls.where((s) => _kindOf(s) == b).toList();
    final ra = rs.where((s) => _kindOf(s) == a).toList(), rb = rs.where((s) => _kindOf(s) == b).toList();
    List<String> pair;
    if (la.isNotEmpty && rb.isNotEmpty) {
      pair = [la[0], rb[0]];
    } else if (lb.isNotEmpty && ra.isNotEmpty) {
      pair = [ra[0], lb[0]];
    } else {
      continue;
    }
    var ok = true;
    if ((name == '羊陀夾' || name == '火鈴夾') && selfJi) {
      name += '忌';
    } else if (name == '羊陀夾') {
      ok = selfBad;
    }
    flank.add(RelFlank(name, ok ? kind : '中', pair, ok));
    if (ok) {
      final key = kind == '吉' ? '吉' : '煞';
      tally[key] = tally[key]! + 1.0;
    }
  }
  final lh = _byRank(_huaAt(chart, ly, left)), rh = _byRank(_huaAt(chart, ly, right));
  final used = <String>{};
  final seen = <String>{};
  for (final x in lh) {
    for (final y in rh) {
      String name, kind;
      if (x.$3 == '忌' && y.$3 == '忌') {
        name = selfJi ? '雙忌夾忌' : '雙忌夾';
        kind = '凶';
      } else {
        final ms = [x.$3, y.$3]..sort((p, q) => _huaRank[p]! - _huaRank[q]!);
        final n = _huaPairs[ms.join()];
        if (n == null) continue;
        name = n;
        kind = '吉';
      }
      if (!seen.add(name)) continue;
      flank.add(RelFlank(name, kind, ['${x.$1}${x.$2}化${x.$3}', '${y.$1}${y.$2}化${y.$3}'], true));
      for (final (side, h) in [(left, x), (right, y)]) {
        if (used.add('${h.$1}${h.$2}${h.$3}|$side')) tally[h.$3] = tally[h.$3]! + 1.0;
      }
    }
  }

  // 3. 暗合宮：看有四化的主星和輔星；祿存與流祿也算暗祿
  final ks = _starsAt(chart, ly, k);
  const labelOf = {'大': '大限', '年': '流年'};
  final an = <RelHua>[
    ..._huaAt(chart, ly, k),
    for (final s in ks)
      if (_luStars.contains(_kindOf(s))) (_luStars.contains(s) ? '本命' : labelOf[s[0]]!, s, '祿'),
  ];
  for (final h in an) {
    tally[h.$3] = tally[h.$3]! + 1.0;
  }
  final anMarks = {for (final h in an) h.$3};
  final combos = <(String, String)>[
    if (anMarks.contains('祿') && szz.any((x) => _hasLu([...x.main, ...x.good], x.hua))) ('明祿暗祿', '吉'),
    if (anMarks.contains('忌') && _hasLu(selfStars, self.hua)) ('明祿暗忌', '凶'),
    if (anMarks.contains('祿') && self.hua.any((h) => h.$3 == '科')) ('明科暗祿', '吉'),
  ];
  final names = {chart.palaces[i].name, chart.palaces[k].name};
  final notes = [
    for (final (pair, text, page) in _anheNotes)
      if (names.length == 2 && pair.every(names.contains)) (text, page)
  ];

  return PalaceRelations(
    index: i,
    layers: [for (final l in ly) l.$1],
    szz: szz,
    gong: gong,
    flankIndex: [left, right],
    flank: flank,
    anheIndex: k,
    anheHua: an,
    anheCombos: combos,
    anheNotes: notes,
    tally: tally,
  );
}
