// 合盤與關係擴充（規劃：docs/新功能規劃_合盤與關係_2026-11-27.md；與 PWA mobile/relation.js 逐欄相同，app/fixtures/relation.json 對跑）
// 宮位飛入：任一人的任一宮（本命／大限／流年）或生年（太歲入卦），先看地支落對方哪一宮，再看宮干四化飛入對方盤（含忌沖）。
// 依據：簡少年 Ch21（合盤順序年→月→日→時、先帶生肖再帶天干）、大耕進階班 p16（對方本命／運限命宮、夫妻宮與命主的連結）。
// 第二批（0.58.0）：互動判斷（四化、宮干祿存羊陀、魁鉞貴人與目標宮的入沖照暗合三合夾，加目標宮底子）、官非與小人提醒、
// 緣分判斷（吳明光第 21、25 節）、關係類型細節檢查（大耕進階班）、命宮三方星系格與性格五軸。
// 關係判讀的輸出是與 JS 相同欄位的 Map（toJson 結構），畫面直接讀。
library;

import 'extra.dart' as ex;
import 'palace_tools.dart' as pt;
import 'relations.dart' as rl;
import 'ziwei.dart' as zw;

const List<String> relHua = ['祿', '權', '科', '忌'];
const List<String> relLayers = ['本命', '大限', '流年'];

/// 關係類型：看重的宮位與「期待宮」（星系對照用）
class RelationType {
  const RelationType(this.id, this.label, this.palaces, this.expect, this.source, this.sources);
  final String id, label;
  final List<String> palaces;
  final String expect;
  final String source;

  /// 關係判讀預設看對方的哪些來源（生年＝太歲入卦）
  final List<String> sources;

  Map<String, dynamic> toJson() =>
      {'id': id, 'label': label, 'palaces': palaces, 'expect': expect, 'source': source, 'sources': sources};
}

const List<RelationType> relationTypes = [
  RelationType('general', '一般', ['命宮', '夫妻', '財帛', '官祿'], '', '現行合盤看重宮位', ['生年', '命宮']),
  RelationType('partner', '伴侶', ['命宮', '夫妻', '子女'], '夫妻', '吳明光第 21 節；大耕進階班 p16', ['生年', '命宮', '夫妻']),
  RelationType('business', '合夥／金錢往來', ['命宮', '財帛', '官祿', '田宅', '福德'], '交友', '吳明光第 25 節；大耕進階班 p28、p41、p42',
      ['生年', '命宮', '財帛', '官祿']),
  RelationType('boss', '上司', ['官祿', '父母'], '父母', '大耕進階班 p29', ['生年', '命宮', '官祿']),
  RelationType('colleague', '同事／下屬／客戶', ['交友', '官祿'], '交友', '大耕進階班 p29–30、p57', ['生年', '命宮', '官祿', '交友']),
  RelationType('friend', '朋友', ['交友', '遷移'], '交友', '大耕進階班 p57', ['生年', '命宮', '交友']),
  RelationType('sibling', '手足', ['兄弟', '田宅'], '兄弟', '大耕進階班 p59', ['生年', '命宮', '兄弟']),
  RelationType('child', '子女', ['子女', '田宅'], '子女', '大耕進階班 p50（子田線、親子關係與孩子性格）、p54–55（小孩命盤、本命子女宮、太歲入卦）', ['生年', '命宮']),
  RelationType('parent', '父母', ['父母', '兄弟', '田宅'], '父母', '大耕入門班 p16（父母宮＝父親與上位者、兄弟宮＝母親、田宅宮＝家人關係）、進階班 p58–59', ['生年', '命宮']),
];

/// 方向不對稱的類型反過來看：對方是我的上司＝我是對方的下屬；子女↔父母
String inverseType(String id) => const {'boss': 'colleague', 'child': 'parent', 'parent': 'child'}[id] ?? id;

/// 紀錄「關係」欄位的關鍵字 → 類型（依序比對，先比對到的為準）
const List<(String, List<String>)> relationTypeKeywords = [
  ('partner', ['配偶', '老公', '老婆', '先生', '太太', '男友', '女友', '男朋友', '女朋友', '伴侶', '對象', '另一半', '丈夫', '妻子']),
  ('business', ['合夥', '股東', '投資']),
  ('boss', ['主管', '老闆', '上司', '長官']),
  ('colleague', ['同事', '下屬', '部屬', '客戶', '員工']),
  ('child', ['兒子', '女兒', '孩子', '小孩', '子女']),
  ('parent', ['爸', '媽', '父', '母']),
  ('sibling', ['哥', '弟', '姊', '姐', '妹', '兄', '手足']),
  ('friend', ['朋友', '同學', '好友']),
];

/// 跨端一致的成員鍵：紀錄有 id 用 id，否則用生日｜時間｜性別
String memberKey(Map<String, dynamic>? rec) {
  if (rec == null) return '';
  final id = rec['id'];
  if (id != null && '$id'.isNotEmpty) return '$id';
  return '${rec['date'] ?? ''}|${rec['time'] ?? ''}|${rec['gender'] ?? ''}';
}

RelationType relationTypeById(String? id) =>
    relationTypes.firstWhere((t) => t.id == id, orElse: () => relationTypes.first);

/// 依紀錄的關係文字猜類型；猜不到回 general
String relationTypeOf(String? text) {
  final t = (text ?? '').trim();
  if (t.isEmpty) return 'general';
  for (final (id, words) in relationTypeKeywords) {
    if (words.any(t.contains)) return id;
  }
  return 'general';
}

/// 飛入的來源：某人的生年（太歲入卦）或某一宮的宮干
class FlySource {
  const FlySource({
    required this.kind,
    required this.layer,
    required this.palace,
    required this.natalPalace,
    required this.index,
    required this.level,
    required this.gan,
    required this.zhi,
    this.year,
  });

  final String kind; // 'taisui' | 'palace'
  final String layer; // 本命 | 大限 | 流年
  final String palace; // 依 layer 的宮名；taisui 為 ''
  final String natalPalace; // 來源格的本命宮名；taisui 為 ''
  final int index; // 來源格的地支序；taisui 為該柱地支
  final String level; // taisui：年月日時；palace 為 ''
  final String gan, zhi;
  final int? year;

  bool get isTaisui => kind == 'taisui';

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'layer': layer,
        'palace': palace,
        'natalPalace': natalPalace,
        'index': index,
        'level': level,
        'gan': gan,
        'zhi': zhi,
        'year': year,
      };
}

/// 一顆化星落在對方盤上的位置
class FlyHit {
  const FlyHit(this.hua, this.star, this.to, this.toPalace, this.clash, this.clashPalace, this.key);
  final String hua, star;
  final int to; // 找不到為 -1
  final String toPalace;
  final int clash; // 忌沖的對宮；非忌為 -1
  final String clashPalace;
  final bool key; // 命中看重宮位（忌另看沖的宮）

  Map<String, dynamic> toJson() => {
        'hua': hua,
        'star': star,
        'to': to,
        'toPalace': toPalace,
        'clash': clash,
        'clashPalace': clashPalace,
        'key': key,
      };
}

/// A 的某個來源飛進 B 盤的結果
class CrossResult {
  const CrossResult({
    required this.source,
    required this.land,
    required this.landPalace,
    required this.landStars,
    required this.landKey,
    required this.hits,
    required this.periodHits,
  });

  final FlySource source;
  final int land; // 地支落點（先帶生肖）
  final String landPalace;
  final List<String> landStars;
  final bool landKey;
  final List<FlyHit> hits; // 四化飛入（再帶天干）
  final List<FlyHit> periodHits; // 流年層另列流年干四化

  Map<String, dynamic> toJson() => {
        'source': source.toJson(),
        'land': land,
        'landPalace': landPalace,
        'landStars': landStars,
        'landKey': landKey,
        'hits': [for (final h in hits) h.toJson()],
        'periodHits': [for (final h in periodHits) h.toJson()],
      };
}

/// 盤面標記（雙人看盤、人物入盤共用）
class BoardMark {
  const BoardMark(this.index, this.kind, this.text, this.hua, this.who);
  final int index;
  final String kind; // land | hua | clash | person
  final String text;
  final String hua;
  final String who;

  Map<String, dynamic> toJson() => {'index': index, 'kind': kind, 'text': text, 'hua': hua, 'who': who};
}

/// 參與比對的一個人
class RelMember {
  const RelMember(this.id, this.label, this.chart, {this.type});
  final String id, label;
  final zw.Chart chart;
  final String? type;
}

class CrossRow {
  const CrossRow(this.id, this.label, this.type, this.result);
  final String id, label, type;
  final CrossResult? result;

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'type': type, 'result': result?.toJson()};
}

class IncomingHit {
  const IncomingHit(this.id, this.label, this.source, this.hit, this.via);
  final String id, label;
  final FlySource source;
  final FlyHit hit;
  final String via; // in：進入該宮；clash：忌沖該宮

  Map<String, dynamic> toJson() =>
      {'id': id, 'label': label, 'source': source.toJson(), 'hit': hit.toJson(), 'via': via};
}

class BoardPerson {
  const BoardPerson(this.id, this.label, this.result);
  final String id, label;
  final CrossResult result;

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'result': result.toJson()};
}

List<String> _mainsAt(zw.Chart c, int i) => c.palaces[i].stars.where(zw.mainStars.contains).toList();

FlyHit _hitOf(zw.Chart dst, String hua, String star, Set<String> keySet) {
  final to = dst.palaces.indexWhere((p) => p.stars.contains(star));
  final toPalace = to >= 0 ? dst.palaces[to].name : '';
  final clash = hua == '忌' && to >= 0 ? zw.opposite(to) : -1;
  final clashPalace = clash >= 0 ? dst.palaces[clash].name : '';
  final key = toPalace.isNotEmpty && (keySet.contains(toPalace) || (clashPalace.isNotEmpty && keySet.contains(clashPalace)));
  return FlyHit(hua, star, to, toPalace, clash, clashPalace, key);
}

CrossResult _resultOf(FlySource source, zw.Chart dst, Set<String> keySet, List<String> stars,
    Map<String, String>? periodSihua) {
  final land = source.index;
  return CrossResult(
    source: source,
    land: land,
    landPalace: dst.palaces[land].name,
    landStars: _mainsAt(dst, land),
    landKey: keySet.contains(dst.palaces[land].name),
    hits: [for (var i = 0; i < 4; i++) _hitOf(dst, relHua[i], stars[i], keySet)],
    periodHits: periodSihua == null ? const [] : [for (final h in relHua) _hitOf(dst, h, periodSihua[h]!, keySet)],
  );
}

zw.Overlay? _safeOverlay(zw.Chart c, int? year) {
  if (year == null || year < c.lunar.year) return null;
  try {
    return zw.overlay(c, year);
  } catch (_) {
    return null;
  }
}

/// src 的某宮（某層）飛入 dst；運限層該年不存在回傳 null
CrossResult? crossFrom(zw.Chart src, zw.Chart dst,
    {String palace = '命宮', String layer = '本命', int? year, String? type}) {
  final keySet = relationTypeById(type).palaces.toSet();
  var index = -1;
  zw.Period? period;
  if (layer == '本命') {
    index = src.palaces.indexWhere((p) => p.name == palace);
  } else {
    final ov = _safeOverlay(src, year);
    if (ov == null) return null;
    period = layer == '大限' ? ov.decade : ov.annual;
    for (var i = 0; i < 12; i++) {
      if (period.names[i] == palace) index = i;
    }
  }
  if (index < 0) return null;
  final p = src.palaces[index];
  final stars = zw.sihuaQuad(zw.ganChars.indexOf(p.gan), src.geng, src.school);
  final source = FlySource(
    kind: 'palace',
    layer: layer,
    palace: palace,
    natalPalace: p.name,
    index: index,
    level: '',
    gan: p.gan,
    zhi: p.zhi,
    year: layer == '本命' ? null : year,
  );
  // 流年另列流年干四化（大限四化即大限命宮宮干，與宮干四化重複，不另列）
  return _resultOf(source, dst, keySet, stars, layer == '流年' ? period!.sihuaMap : null);
}

/// src 的生年（太歲入卦，年→月→日→時取第一個不同的柱）飛入 dst
CrossResult taisuiInto(zw.Chart src, zw.Chart dst, {String? type}) {
  final keySet = relationTypeById(type).palaces.toSet();
  final s = ex.synastry(dst, src);
  final index = zw.zhiChars.indexOf(s.zhi);
  final source = FlySource(
    kind: 'taisui',
    layer: '本命',
    palace: '',
    natalPalace: '',
    index: index,
    level: s.level,
    gan: s.gan,
    zhi: s.zhi,
  );
  return _resultOf(source, dst, keySet, [for (final x in s.sihua) x.$2], null);
}

/// 來源：'生年' 為太歲入卦，其餘為宮名
CrossResult? crossAny(zw.Chart src, zw.Chart dst,
        {String palace = '命宮', String layer = '本命', int? year, String? type}) =>
    palace == '生年'
        ? taisuiInto(src, dst, type: type)
        : crossFrom(src, dst, palace: palace, layer: layer, year: year, type: type);

/// 一對多：每位對象依自己的關係類型（沒給就用 [type]）判斷看重宮位
List<CrossRow> crossTable(zw.Chart src, List<RelMember> targets,
    {String palace = '命宮', String layer = '本命', int? year, String? type}) => [
      for (final t in targets)
        () {
          final ty = t.type ?? type ?? 'general';
          return CrossRow(t.id, t.label, ty,
              crossAny(src, t.chart, palace: palace, layer: layer, year: year, type: ty));
        }(),
    ];

/// 反查：members 中，誰的生年或哪一宮的化星進入（或忌沖）target 的某宮
List<IncomingHit> incoming(List<RelMember> members, String targetId, String palace,
    {List<String> huas = const ['祿', '忌'], String layer = '本命', int? year}) {
  final target = members.where((m) => m.id == targetId).firstOrNull;
  if (target == null) return const [];
  final hs = huas.toSet();
  final out = <IncomingHit>[];
  void take(RelMember m, CrossResult? r) {
    if (r == null) return;
    for (final h in r.hits) {
      if (!hs.contains(h.hua)) continue;
      final via = h.toPalace == palace ? 'in' : (h.hua == '忌' && h.clashPalace == palace ? 'clash' : '');
      if (via.isNotEmpty) out.add(IncomingHit(m.id, m.label, r.source, h, via));
    }
  }

  for (final m in members) {
    if (m.id == targetId) continue;
    take(m, taisuiInto(m.chart, target.chart));
    for (final pName in zw.palaceNames) {
      take(m, crossFrom(m.chart, target.chart, palace: pName, layer: layer, year: year));
    }
  }
  return out;
}

/// 人物入盤：others 依太歲入卦落在 center 盤
List<BoardPerson> peopleOnBoard(zw.Chart center, List<RelMember> others, {String? type}) => [
      for (final m in others) BoardPerson(m.id, m.label, taisuiInto(m.chart, center, type: m.type ?? type)),
    ];

/// CrossResult → 盤面標記（畫在 dst 盤上）：地支落點、四化落點、忌沖
List<BoardMark> marksOf(CrossResult? r, [String who = '']) {
  if (r == null) return const [];
  final out = <BoardMark>[BoardMark(r.land, 'land', who, '', who)];
  for (final h in r.hits) {
    if (h.to < 0) continue;
    out.add(BoardMark(h.to, 'hua', h.hua, h.hua, who));
    if (h.clash >= 0) out.add(BoardMark(h.clash, 'clash', '沖', '忌', who));
  }
  return out;
}

/// 人物入盤的標記：每人一個 person 標記
List<BoardMark> personMarks(List<BoardPerson> people) =>
    [for (final p in people) BoardMark(p.result.land, 'person', p.label, '', p.id)];


// ================================================================ 第二批（0.58.0）
class TraitAxis {
  const TraitAxis(this.id, this.label, this.neg, this.pos);
  final String id, label, neg, pos;
}

/// 性格五軸（大耕入門班 p38–55 星性關鍵詞；程式整理，非老師定義）
const List<TraitAxis> traitAxes = [
  TraitAxis('pace', '行動節奏', '慢', '快'),
  TraitAxis('lead', '主導性', '配合', '主導'),
  TraitAxis('mind', '決策方式', '重感受', '重分析'),
  TraitAxis('change', '變動', '求穩', '求變'),
  TraitAxis('express', '表達', '內斂', '外放'),
];
const Map<String, List<int>> starTraits = {
  '紫微': [0, 2, 0, 0, 1], '天機': [1, 0, 2, 1, 0], '太陽': [1, 2, 0, 0, 2], '武曲': [1, 1, 1, -1, -1],
  '天同': [-2, -1, -1, -1, 1], '廉貞': [1, 1, 1, 0, 1], '天府': [-1, 1, 1, -2, 0], '太陰': [-1, -1, -2, -1, -1],
  '貪狼': [1, 0, -1, 1, 2], '巨門': [0, 0, 2, 0, 1], '天相': [0, -2, 0, -1, 0], '天梁': [-1, 1, 1, -1, 1],
  '七殺': [2, 1, 0, 1, -1], '破軍': [2, 1, -1, 2, 1],
};
const Map<String, String> _traitTips = {
  'pace': '一方想馬上動、一方要想清楚再動。重要決定先約好「最晚哪天決定」。',
  'lead': '一主一從時，主導的一方記得先問意見。',
  'leadBoth': '兩人都很強，先分好各自負責的範圍，避免爭主控權。',
  'mind': '一方講道理、一方講感受。起爭執時先處理情緒，再談對錯。',
  'change': '一方想換想試、一方想守。換工作、搬家、投資這類大事，先約好試行期和停損點。',
  'express': '一方說得多、一方放心裡。外放的一方多問，內斂的一方可以用文字，或約固定的時間說。',
};
const String relationPremiseFull =
    '合盤前提：彼此有密切互動才成立（簡少年 Ch21、吳明光第 21 與 25 節）。關係類型照實際的互動來選，不照名義上的稱呼（大耕進階班 p13、p57）。';

/// 四捨五入到 0.1／0.01（正負對稱，與 JS 一致；不出現 -0）
double _r1(num x) {
  final v = (x < 0 ? -1 : 1) * (x.abs() * 10).round() / 10;
  return v == 0 ? 0.0 : v;
}

double _r2(num x) {
  final v = (x < 0 ? -1 : 1) * (x.abs() * 100).round() / 100;
  return v == 0 ? 0.0 : v;
}

// 權重以祿、忌為主（程式整理）：化忌比化祿重，讓正負項目大致平衡
const Map<String, double> _polar = {'祿': 1, '權': 0.5, '科': 0.5, '忌': -1.5};
const List<(String, String, double)> _flowItems = [
  ('祿存', '祿', 1),
  ('擎羊', '羊', -0.5),
  ('陀羅', '陀', -0.5),
  ('天魁', '魁', 0.5),
  ('天鉞', '鉞', 0.5),
];
// 小人提醒只用在工作與一般人際（大耕進階班 p28：先假設父母、孩子不是工作上的小人）
const Set<String> _xiaorenTypes = {'general', 'business', 'boss', 'colleague', 'friend'};
const List<(String, String, String)> _lines = [
  ('命遷', '命宮', '遷移'),
  ('兄僕', '兄弟', '交友'),
  ('夫官', '夫妻', '官祿'),
  ('財福', '財帛', '福德'),
  ('子田', '子女', '田宅'),
];
const List<String> _bad = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
// 官非（規劃文件 6.2.2）：大耕初階班 p90；簡少年天刑；吳明光第 19 節官非四化
const Map<String, String> _guanfeiJi = {'廉貞': '外來', '巨門': '自己引起', '天相': '組合', '文昌': '組合'};
const List<String> _guanfeiStars = ['廉貞', '天相', '破軍', '天刑'];
const Map<String, String> _xiaorenJi = {
  '太陽': '人際出錯、被騙，男性較容易是小人（吳明光第 19 節）',
  '文曲': '被騙、身邊多小人、口頭跳票（吳明光第 19 節）',
  '巨門': '背面衝擊、人事問題（簡少年 ch7-8 p115）',
};
const List<(String, String, String)> _xiaorenStarLines = [
  ('交友', '陀羅', '遇到有問題的朋友、被朋友背叛（簡少年 ch1-6 p725）'),
  ('交友', '鈴星', '朋友心機重、記仇，小人落交友（吳明光第 4 節）'),
  ('交友', '地空', '朋友下屬無助力，注意暗中的小人（吳明光第 4 節）'),
  ('交友', '巨門', '小人多、嚼舌根（吳明光第 8 節）'),
  ('遷移', '巨門', '出外易遇小人、口舌是非（吳明光第 8 節）'),
];
const String yinShaNote = '陰煞：傳統為小人暗害；偏向靈性、業力上的欠債關係所引發（使用者補充）';
const List<String> _peachActive = ['貪狼', '破軍', '廉貞'], _peachPassive = ['太陰', '天相', '天同'];
const List<String> _guke = ['紫微', '破軍', '七殺', '武曲', '天機', '巨門'];
const List<String> _wealth = ['武曲', '太陰', '天府'];
const String _zodiac = '鼠牛虎兔龍蛇馬羊猴雞狗豬';
const List<String> _wealthPalaces = ['命宮', '財帛', '福德', '田宅'];

int _idxOf(zw.Chart c, String name) => c.palaces.indexWhere((p) => p.name == name);
int _starIndex(zw.Chart c, String star) => c.palaces.indexWhere((p) => p.stars.contains(star));
(List<String>, bool) _mainsOrBorrow(zw.Chart c, int i) {
  final own = _mainsAt(c, i);
  return own.isNotEmpty ? (own, false) : (_mainsAt(c, zw.opposite(i)), true);
}

List<String> _natalQuad(zw.Chart c) => zw.sihuaQuad(c.yearGan, c.geng, c.school);

/// 陰煞位置（同 shensha.dart：依生月）
int _yinShaOf(zw.Chart c) => const [2, 0, 10, 8, 6, 4][(c.month - 1) % 6];

/// 來源說明（不套宮名稱呼；畫面上的版本見 relation_ui.dart flySourceText）
String sourceLabel(FlySource s) {
  if (s.isTaisui) return '生年（${s.level}柱 ${s.gan}${s.zhi}）';
  if (s.layer == '本命') return '本命${s.palace}（${s.gan}${s.zhi}）';
  return '${s.year ?? ''}${s.layer}${s.palace}（${s.gan}${s.zhi}）';
}

// ---- 星系格與性格五軸
Map<String, dynamic> mingSystemJson(zw.Chart c) => ex.mingSystem(c).toJson();

Map<String, dynamic> traitProfile(zw.Chart c) {
  final parts = <(String, int, int)>[('命宮', c.mingIndex, 2), ('福德', _idxOf(c, '福德'), 1)];
  if (c.shenIndex != c.mingIndex) parts.add(('身宮', c.shenIndex, 1));
  final sum = List<double>.filled(5, 0);
  var w = 0;
  final basis = <String>[];
  for (final (label, i, wt) in parts) {
    final (stars, borrowed) = _mainsOrBorrow(c, i);
    if (stars.isEmpty) continue;
    final v = List<double>.filled(5, 0);
    for (final st in stars) {
      final t = starTraits[st]!;
      for (var k = 0; k < 5; k++) {
        v[k] += t[k] / stars.length;
      }
    }
    for (var k = 0; k < 5; k++) {
      sum[k] += v[k] * wt;
    }
    w += wt;
    basis.add('$label ${borrowed ? '借 ' : ''}${stars.join('')}（×$wt）');
  }
  return {
    'values': {for (var k = 0; k < 5; k++) traitAxes[k].id: w == 0 ? 0.0 : _r1(sum[k] / w)},
    'basis': basis,
    'system': ex.mingSystem(c).name,
  };
}

Map<String, dynamic> traitCompare(zw.Chart a, zw.Chart b) {
  final pa = traitProfile(a), pb = traitProfile(b);
  final diffs = [
    for (final ax in traitAxes)
      () {
        final va = (pa['values'] as Map)[ax.id] as double, vb = (pb['values'] as Map)[ax.id] as double;
        final gap = _r1((va - vb).abs());
        var level = '', tip = '';
        if (ax.id == 'lead' && va >= 1.5 && vb >= 1.5) {
          level = '都很強';
          tip = _traitTips['leadBoth']!;
        } else if (gap < 1) {
          level = '接近';
        } else if (gap < 2) {
          level = '有差';
        } else {
          level = '差距大';
          tip = _traitTips[ax.id]!;
        }
        return {'axis': ax.id, 'a': va, 'b': vb, 'gap': gap, 'level': level, 'tip': tip};
      }(),
  ];
  return {'a': pa, 'b': pb, 'diffs': diffs};
}

// ---- 目標宮位底子（宮位四面＋自化＋陰煞）；同一張盤同一宮只算一次（命盤排好後不會再變）
final Expando<Map<int, Map<String, dynamic>>> _baseMemo = Expando();
Map<String, dynamic> palaceBase(zw.Chart c, int t) => (_baseMemo[c] ??= {})[t] ??= _palaceBaseRaw(c, t);

Map<String, dynamic> _palaceBaseRaw(zw.Chart c, int t) {
  final pr = rl.palaceRelations(c, t);
  final self = pr.szz[0], opp = pr.szz[1];
  final info = <String>[], good = <String>[], bad = <String>[];
  final br = c.palaces[t].brightness;
  info.add(self.main.isNotEmpty
      ? '主星 ${self.main.map((x) => '$x${br[x] != null ? '（${br[x]}）' : ''}').join('、')}'
      : '空宮（借對宮 ${opp.main.join('').isEmpty ? '—' : opp.main.join('')}）');
  if (self.good.isNotEmpty) good.add('吉星 ${self.good.join('、')}');
  if (self.bad.isNotEmpty) bad.add('煞星 ${self.bad.join('、')}');
  for (final h in self.hua) {
    (h.$3 == '忌' ? bad : good).add('本命${h.$2}化${h.$3}');
  }
  for (final x in pt.selfHuaOf(c).where((x) => x.palace == t)) {
    final txt = '${x.kind}自化${x.hua}（${x.star}）';
    if (x.hua == '忌' || !x.centripetal) {
      bad.add('$txt${x.centripetal ? '' : '：力量外洩'}');
    } else {
      good.add(txt);
    }
  }
  for (final h in opp.hua.where((h) => h.$3 == '忌')) {
    bad.add('對宮本命${h.$2}化忌沖');
  }
  for (final f in pr.flank.where((f) => f.ok)) {
    (f.kind == '凶' ? bad : f.kind == '吉' ? good : info).add(f.name);
  }
  for (final g in pr.gong) {
    (g.kind == '凶' ? bad : g.kind == '吉' ? good : info).add(g.name);
  }
  for (final h in pr.anheHua) {
    (h.$3 == '忌' ? bad : good).add('暗合宮 ${h.$2}化${h.$3}');
  }
  if (_yinShaOf(c) == t) bad.add(yinShaNote);
  final level = good.length > bad.length ? '穩' : bad.length > good.length ? '弱' : '普通';
  return {'info': info, 'good': good, 'bad': bad, 'level': level};
}

// ---- 互動判斷
(String, double)? _relOf(int pos, int t) {
  if (pos == t) return ('入', 1);
  if (pos == zw.opposite(t)) return ('對', 0.6);
  if (pos == zw.anhe(t)) return ('暗合', 0.6);
  if (zw.sanhe(t).contains(pos)) return ('三合', 0.5);
  return null;
}

String _verdictOf(double plus, double minus) {
  final net = _r2(plus - minus);
  if (net >= 1) return '良好互動';
  if (net <= -1) return '負面互動';
  if (plus >= 0.5 && minus >= 0.5) return '吉凶並見';
  return '無明顯互動';
}

/// 一個來源對 dst 的互動判斷
class RelInteraction {
  RelInteraction(this.cross, this.brought, this.targets) : label = sourceLabel(cross.source);
  final CrossResult cross;
  final String label;

  /// 來源帶來的項目：what（化祿…、祿存、擎羊、陀羅、天魁、天鉞）、star、at、palace、polar
  final List<Map<String, dynamic>> brought;
  final List<Map<String, dynamic>> targets;

  Map<String, dynamic> toJson() => {
        'source': cross.source.toJson(),
        'label': label,
        'cross': cross.toJson(),
        'brought': brought,
        'targets': targets,
      };
}

Map<String, dynamic> _evalTarget(zw.Chart dst, int t, List<Map<String, dynamic>> items, Map<String, int> flow) {
  final list = <Map<String, dynamic>>[];
  for (final it in items) {
    final r = _relOf(it['at'] as int, t);
    if (r == null) continue;
    var (rel, w) = r;
    if (rel == '對') {
      if (it['what'] == '化忌') {
        rel = '沖';
        w = 1;
      } else {
        rel = '照';
      }
    }
    list.add({'what': it['what'], 'star': it['star'], 'at': it['at'], 'rel': rel, 'weight': _r2((it['polar'] as double) * w)});
  }
  final fl = zw.flanking(t);
  final l = fl[0], r = fl[1];
  bool pairAt(String a, String b) => (flow[a] == l && flow[b] == r) || (flow[a] == r && flow[b] == l);
  if (pairAt('魁', '鉞')) list.add({'what': '魁鉞夾', 'star': '', 'at': t, 'rel': '夾', 'weight': 0.5});
  if (pairAt('羊', '陀')) list.add({'what': '羊陀夾', 'star': '', 'at': t, 'rel': '夾', 'weight': -0.5});
  var plus = 0.0, minus = 0.0;
  for (final x in list) {
    final w = x['weight'] as double;
    if (w > 0) {
      plus += w;
    } else {
      minus -= w;
    }
  }
  plus = _r2(plus);
  minus = _r2(minus);
  return {
    'target': dst.palaces[t].name,
    'index': t,
    'items': list,
    'base': palaceBase(dst, t),
    'plus': plus,
    'minus': minus,
    'verdict': _verdictOf(plus, minus),
  };
}

/// src 的某個來源（'生年' 或宮名）對 dst 的看重宮位（[targets] 或關係類型）做互動判斷
RelInteraction? interaction(zw.Chart src, zw.Chart dst,
    {String palace = '命宮', String layer = '本命', int? year, String? type, List<String>? targets}) {
  final cross = crossAny(src, dst, palace: palace, layer: layer, year: year, type: type);
  if (cross == null) return null;
  final flow = zw.flowStars(zw.ganChars.indexOf(cross.source.gan), zw.zhiChars.indexOf(cross.source.zhi), '', src.school.kuiyue);
  final items = <Map<String, dynamic>>[
    for (final h in cross.hits)
      if (h.to >= 0) {'what': '化${h.hua}', 'star': h.star, 'at': h.to, 'polar': _polar[h.hua]!},
    for (final (what, k, polar) in _flowItems) {'what': what, 'star': '', 'at': flow[k]!, 'polar': polar},
  ];
  for (final it in items) {
    it['palace'] = dst.palaces[it['at'] as int].name;
  }
  final names = targets ?? relationTypeById(type).palaces;
  final res = [
    for (final n in names)
      if (_idxOf(dst, n) >= 0) _evalTarget(dst, _idxOf(dst, n), items, flow),
  ];
  return RelInteraction(cross, items, res);
}

// ---- 官非與小人提醒（規劃文件 6.2.2；合盤規則為程式整理）
class _AlertItem {
  _AlertItem(this.kind, this.at, this.item, this.reasons, this.cause, {this.strong = false, this.src = '', this.ji = false});
  final String kind, item, cause, src;
  final int at;
  final List<String> reasons;
  final bool strong, ji;
}

List<_AlertItem> _alertItems(RelInteraction inter, zw.Chart dst, String typeId, String recv) {
  final out = <_AlertItem>[];
  final gfScope = {...relationTypeById(typeId).palaces, '父母', '疾厄', '官祿'};
  final xrOn = _xiaorenTypes.contains(typeId);
  final natalJiAt = _starIndex(dst, _natalQuad(dst)[3]);
  final negs = <(String, String, int, String)>[];
  for (final h in inter.cross.hits) {
    if (h.hua != '忌' || h.to < 0) continue;
    negs.add(('化忌', h.star, h.to, '入'));
    negs.add(('化忌', h.star, h.clash, '沖'));
  }
  for (final b in inter.brought) {
    if (b['what'] == '擎羊' || b['what'] == '陀羅') negs.add((b['what'] as String, '', b['at'] as int, '入'));
  }
  for (final (what, star, at, how) in negs) {
    final p = dst.palaces[at];
    final item = '${inter.label}的$star$what$how';
    if (gfScope.contains(p.name)) {
      final reasons = <String>[];
      var cause = '組合';
      if (what == '化忌' && _guanfeiJi.containsKey(star)) {
        reasons.add('$star化忌本身帶官非性質');
        cause = _guanfeiJi[star]!;
      }
      final gs = _guanfeiStars.where(p.stars.contains).toList();
      // 羊陀進入有官非星的宮：要同時有化忌才算（大耕：遇煞、忌；同時存在）
      final jiHere = natalJiAt == at || inter.cross.hits.any((h) => h.hua == '忌' && (h.to == at || h.clash == at));
      if (gs.isNotEmpty && ((what == '化忌' && how == '入') || (what != '化忌' && jiHere))) {
        reasons.add('$recv${p.name}有${gs.join('、')}');
        if (what != '化忌') reasons.add('$what與化忌同時在這一宮');
      }
      if (what == '擎羊' && (p.stars.contains('武曲') || p.stars.contains('七殺'))) reasons.add('擎羊入武曲／七殺：因財持刀');
      if (reasons.isNotEmpty) out.add(_AlertItem('官非', at, item, reasons, cause, src: inter.label, ji: what == '化忌'));
    }
    if (xrOn && (p.name == '交友' || p.name == '官祿' || p.name == '遷移') && (what == '化忌' || how == '入')) {
      final own = _bad.any(p.stars.contains) || natalJiAt == at;
      final reasons = [own ? '這一宮本身就有煞忌' : '這一宮本身沒有煞忌'];
      final strong = what == '化忌' && how == '入' && _xiaorenJi.containsKey(star);
      if (strong) reasons.add('$star化忌：${_xiaorenJi[star]}');
      out.add(_AlertItem('小人', at, item, reasons, own ? '自己也有份' : '環境造成',
          strong: strong, src: inter.label, ji: what == '化忌'));
    }
  }
  if (!xrOn) return out;
  // 天相被夾：刑忌夾印、羊陀夾（至少一邊由對方引動）
  for (var h = 0; h < 12; h++) {
    final p = dst.palaces[h];
    if (!p.stars.contains('天相')) continue;
    final fl = zw.flanking(h);
    Map<String, bool> side(int i) {
      final mine = dst.palaces[i].stars;
      final theirs = <String>[
        for (final x in inter.cross.hits)
          if (x.hua == '忌' && x.to == i) '化忌',
        for (final b in inter.brought)
          if ((b['what'] == '擎羊' || b['what'] == '陀羅') && b['at'] == i) b['what'] as String,
      ];
      return {
        'xing': mine.contains('天梁') || mine.contains('天刑'),
        'jiT': theirs.contains('化忌') || theirs.contains('陀羅'),
        'yang': mine.contains('擎羊'),
        'yangT': theirs.contains('擎羊'),
        'tuo': mine.contains('陀羅'),
        'tuoT': theirs.contains('陀羅'),
      };
    }

    final lft = side(fl[0]), rgt = side(fl[1]);
    bool xj(Map<String, bool> a, Map<String, bool> b) => a['xing']! && b['jiT']!;
    if (xj(lft, rgt) || xj(rgt, lft)) {
      out.add(_AlertItem('小人', h, '${inter.label}引動',
          ['$recv${p.name}的天相形成刑忌夾印：被人連累、小人多；常見於合作夥伴（帶災小人；簡少年 ch11-26 p25、吳明光第 25 節）'], '組合',
          strong: true));
    }
    bool yt(Map<String, bool> a, Map<String, bool> b) =>
        (a['yang']! || a['yangT']!) && (b['tuo']! || b['tuoT']!) && (a['yangT']! || b['tuoT']!);
    if (yt(lft, rgt) || yt(rgt, lft)) {
      out.add(_AlertItem('小人', h, '${inter.label}引動', ['$recv${p.name}的天相被羊陀夾：身邊有人算計使絆（吳明光第 18 節）'], '組合',
          strong: true));
    }
  }
  return out;
}

const Map<String, int> _causeRank = {'外來': 3, '自己引起': 2, '自己也有份': 2, '組合': 1, '環境造成': 1};

/// 一個方向所有來源的提醒，依（種類、宮位）合併成一句
List<Map<String, dynamic>> alertsOf(
    List<RelInteraction> sources, zw.Chart dst, String typeId, String actor, String recv, String dir) {
  final groups = <Map<String, dynamic>>[];
  for (final inter in sources) {
    for (final a in _alertItems(inter, dst, typeId, recv)) {
      var g = groups.where((x) => x['kind'] == a.kind && x['at'] == a.at).firstOrNull;
      if (g == null) {
        g = {
          'dir': dir, 'kind': a.kind, 'at': a.at, 'palace': dst.palaces[a.at].name,
          'items': <String>[], 'reasons': <String>[], 'cause': a.cause,
          '_strong': false, '_srcs': <String>[], '_ji': false,
        };
        groups.add(g);
      }
      if (a.strong) g['_strong'] = true;
      if (a.ji) g['_ji'] = true;
      final srcs = g['_srcs'] as List<String>;
      if (a.src.isNotEmpty && !srcs.contains(a.src)) srcs.add(a.src);
      final items = g['items'] as List<String>;
      if (!items.contains(a.item)) items.add(a.item);
      final reasons = g['reasons'] as List<String>;
      for (final r in a.reasons) {
        if (!reasons.contains(r)) reasons.add(r);
      }
      if ((_causeRank[a.cause] ?? 0) > (_causeRank[g['cause']] ?? 0)) g['cause'] = a.cause;
    }
  }
  // 小人：同一宮至少兩個來源疊加（含化忌），或有小人四化、天相被夾；官非：至少兩個跡象或因財持刀（大耕進階班 p13 同時堆疊）
  final kept = groups.where((g) {
    final reasons = g['reasons'] as List<String>, srcs = g['_srcs'] as List<String>;
    return g['kind'] == '小人'
        ? (g['_strong'] as bool) || (srcs.length >= 2 && (g['_ji'] as bool))
        : reasons.length >= 2 || srcs.length >= 2 || reasons.any((r) => r.contains('因財持刀'));
  }).toList();
  for (final g in kept) {
    g.remove('_strong');
    g.remove('_srcs');
    g.remove('_ji');
    final tail = g['kind'] == '官非' ? '，組合起來的官非風險' : '，可能成為阻力';
    g['text'] =
        '$actor${(g['items'] as List).join('、')}$recv${g['palace']}：${(g['reasons'] as List).join('；')}$tail';
    g['source'] = g['kind'] == '官非'
        ? '大耕進階班 p41；大耕初階班 p33、p90；吳明光第 19 節；簡少年 ch1-6 天刑'
        : '大耕進階班 p28；吳明光第 4、18、19 節';
  }
  return kept;
}

// ---- 緣分判斷（吳明光第 21、25 節；大耕進階班 p16）
Map<String, dynamic> affinity(zw.Chart me, zw.Chart other, String typeId, {int? year}) {
  final t = relationTypeById(typeId);
  final checks = <Map<String, dynamic>>[];
  for (final (a, b, dir, aa, bb) in [(other, me, 'other→me', '對方', '你'), (me, other, 'me→other', '你', '對方')]) {
    // 1. 星系合婚
    if (t.expect.isNotEmpty) {
      final ei = _idxOf(a, t.expect);
      final szz = <String>[];
      for (final (j, role, _) in zw.influence(ei)) {
        if (role == '本宮' || role == '對宮' || role == '三方') {
          for (final x in _mainsAt(a, j)) {
            if (!szz.contains(x)) szz.add(x);
          }
        }
      }
      final (bm, _) = _mainsOrBorrow(b, b.mingIndex);
      final hit = bm.any(szz.contains);
      checks.add({
        'method': '星系合婚', 'dir': dir, 'hit': hit,
        'label': hit ? '$bb是$aa${t.expect}宮喜歡的類型' : '',
        'detail': '$aa的${t.expect}宮三方四正主星：${szz.isEmpty ? '無' : szz.join('、')}；$bb的命宮主星：${bm.isEmpty ? '無' : bm.join('、')}',
        'source': '吳明光第 21 節', 'extended': t.id != 'partner',
      });
    }
    final q = _natalQuad(a);
    final luAt = _starIndex(a, q[0]), jiAt = _starIndex(a, q[3]), lcAt = _starIndex(a, '祿存');
    String zh(int x) => x >= 0 ? zw.zhiChars[x] : '—';
    // 2. 生肖正緣／孽緣（伴侶）
    if (t.id == 'partner') {
      final goodZ = <int>[];
      for (final x in [luAt, lcAt]) {
        if (x >= 0 && !goodZ.contains(x)) goodZ.add(x);
      }
      final gh = goodZ.contains(b.yearZhi);
      checks.add({
        'method': '生肖正緣', 'dir': dir, 'hit': gh,
        'label': gh ? '$bb屬${_zodiac[b.yearZhi]}，是$aa的正緣生肖' : '',
        'detail': '$aa的生年化祿（${q[0]}）在${zh(luAt)}、祿存在${zh(lcAt)} → 正緣生肖：${goodZ.map((x) => _zodiac[x]).join('、')}',
        'source': '吳明光第 21 節', 'extended': false,
      });
      final badZ = <int>[if (jiAt >= 0) jiAt];
      var decNote = '';
      if (year != null) {
        try {
          final dec = zw.decadeOf(a, year - a.lunar.year + 1);
          final dstar = dec.sihuaMap['忌'];
          final dj = dstar == null ? -1 : _starIndex(a, dstar);
          if (dj >= 0 && !badZ.contains(dj)) {
            badZ.add(dj);
            decNote = '、$year 年大限化忌（$dstar）在${zw.zhiChars[dj]}';
          }
        } catch (_) {
          // 超出大限範圍
        }
      }
      final bh = badZ.contains(b.yearZhi);
      checks.add({
        'method': '生肖孽緣', 'dir': dir, 'hit': bh,
        'label': bh ? '$bb屬${_zodiac[b.yearZhi]}，是$aa的孽緣生肖' : '',
        'detail': '$aa的生年化忌（${q[3]}）在${zh(jiAt)}$decNote → 孽緣生肖：${badZ.map((x) => _zodiac[x]).join('、')}',
        'source': '吳明光第 21 節', 'extended': false,
      });
    }
    // 3. 地支疊盤旺剋：b 看重的宮位依 b 的角度；伴侶照吳明光看命、夫
    final keys = t.id == 'partner' ? const ['命宮', '夫妻'] : relationTypeById(identical(b, me) ? t.id : inverseType(t.id)).palaces;
    final luHits = [
      for (final (x, w) in [(luAt, '生年化祿（${q[0]}）'), (lcAt, '祿存')])
        if (x >= 0 && keys.contains(b.palaces[x].name)) (x, w),
    ];
    checks.add({
      'method': '地支疊盤', 'dir': dir, 'hit': luHits.isNotEmpty, 'label': luHits.isNotEmpty ? '$aa旺$bb' : '',
      'detail': luHits.isNotEmpty
          ? luHits.map((e) => '$aa的${e.$2}在${zw.zhiChars[e.$1]}，${zw.zhiChars[e.$1]}在$bb盤是${b.palaces[e.$1].name}').join('；')
          : '$aa的生年化祿、祿存所在地支，在$bb盤不是${keys.join('、')}',
      'source': '吳明光第 21 節', 'extended': t.id != 'partner', 'polar': 1,
    });
    final jiHit = jiAt >= 0 && keys.contains(b.palaces[jiAt].name);
    checks.add({
      'method': '地支疊盤', 'dir': dir, 'hit': jiHit,
      'label': jiHit ? (t.id == 'partner' ? '有緣無分（孽緣局）：$aa剋$bb' : '$aa剋$bb') : '',
      'detail': jiAt >= 0 ? '$aa的生年化忌（${q[3]}）在${zw.zhiChars[jiAt]}，${zw.zhiChars[jiAt]}在$bb盤是${b.palaces[jiAt].name}' : '',
      'source': '吳明光第 21 節', 'extended': t.id != 'partner', 'polar': -1,
    });
    // 4. 帶財／帶災（合夥）
    if (t.id == 'business') {
      final tz = taisuiInto(a, b);
      final lu = tz.hits[0], ji = tz.hits[3];
      final luOk = _wealthPalaces.contains(lu.toPalace), jiOk = _wealthPalaces.contains(ji.toPalace);
      checks.add({
        'method': '帶財帶災', 'dir': dir, 'hit': luOk, 'label': luOk ? '$aa帶財給$bb' : '',
        'detail': '$aa的${tz.source.gan}干化祿（${lu.star}）落$bb${lu.toPalace.isEmpty ? '—' : lu.toPalace}',
        'source': '吳明光第 25 節', 'extended': false, 'polar': 1,
      });
      checks.add({
        'method': '帶財帶災', 'dir': dir, 'hit': jiOk, 'label': jiOk ? '$aa帶災給$bb' : '',
        'detail': '$aa的${tz.source.gan}干化忌（${ji.star}）落$bb${ji.toPalace.isEmpty ? '—' : ji.toPalace}',
        'source': '吳明光第 25 節', 'extended': false, 'polar': -1,
      });
    }
  }
  // 5. 對方命夫與我的連結（大耕進階班 p16）
  final links = <CrossResult>[];
  if (t.id == 'partner') {
    for (final palace in ['命宮', '夫妻']) {
      final r = crossFrom(other, me, palace: palace, type: t.id);
      if (r != null) links.add(r);
    }
    if (year != null) {
      for (final palace in ['命宮', '夫妻']) {
        final r = crossFrom(other, me, palace: palace, layer: '大限', year: year, type: t.id);
        if (r != null) links.add(r);
      }
    }
  }
  bool has(String dir, int polar) => checks.any((c) => c['dir'] == dir && c['hit'] == true && c['polar'] == polar);
  final gO = has('other→me', 1), gM = has('me→other', 1), bO = has('other→me', -1), bM = has('me→other', -1);
  final String pattern;
  if ((gO || gM) && (bO || bM)) {
    pattern = '旺中帶剋';
  } else if (gO && gM) {
    pattern = '互旺';
  } else if (gO) {
    pattern = '單向旺（他旺你）';
  } else if (gM) {
    pattern = '單向旺（你旺他）';
  } else if (bO && bM) {
    pattern = '互剋';
  } else if (bO || bM) {
    pattern = t.id == 'partner' ? '有緣無分（孽緣局）' : (bO ? '單向剋（他剋你）' : '單向剋（你剋他）');
  } else {
    pattern = '無明顯連結';
  }
  return {
    'type': t.id,
    'checks': checks,
    'links': [for (final l in links) l.toJson()],
    'pattern': pattern,
    'note': '前提：彼此熟識、有密切互動才成立；帶財、帶災講的是合作結果，不代表對方的人品（吳明光第 25 節）。',
  };
}

// ---- 關係類型的細節檢查（規劃文件 6.2.1）
List<String> _lineCheck(zw.Chart c) {
  final q = _natalQuad(c);
  return [
    for (final (name, p1, p2) in _lines)
      () {
        final lu = <String>[], sha = <String>[], ji = <String>[];
        for (final pn in [p1, p2]) {
          final p = c.palaces[_idxOf(c, pn)];
          if (p.stars.contains('祿存')) lu.add('祿存（$pn）');
          if (p.stars.contains(q[0])) lu.add('${q[0]}化祿（$pn）');
          for (final x in _bad.where(p.stars.contains)) {
            sha.add('$x（$pn）');
          }
          if (p.stars.contains(q[3])) ji.add('${q[3]}化忌（$pn）');
        }
        final parts = [
          if (lu.isNotEmpty) '祿 ${lu.join('、')}',
          if (sha.isNotEmpty) '煞 ${sha.join('、')}',
          if (ji.isNotEmpty) '忌 ${ji.join('、')}',
        ];
        return '$name線：${parts.isEmpty ? '無祿、無煞忌' : parts.join('；')}';
      }(),
  ];
}

String _wealthStars(zw.Chart c) {
  final q = _natalQuad(c);
  final out = <String>[];
  for (final (label, i) in [('命宮', c.mingIndex), ('身宮', c.shenIndex), ('財帛', _idxOf(c, '財帛'))]) {
    final st = c.palaces[i].stars;
    final hits = [
      ..._wealth.where(st.contains),
      if (st.contains(q[0])) '${q[0]}化祿',
      if (st.contains('祿存')) '祿存',
    ];
    if (hits.isNotEmpty) out.add('$label ${hits.join('、')}');
  }
  return out.isNotEmpty ? '財星：${out.join('；')}（與財有緣）' : '命、身、財沒有財星';
}

List<String> _peachLine(zw.Chart c, String who) => [
      for (final pn in ['命宮', '交友'])
        () {
          final st = c.palaces[_idxOf(c, pn)].stars;
          final a = _peachActive.where(st.contains).toList(),
              p = _peachPassive.where(st.contains).toList(),
              g = _guke.where(st.contains).toList();
          final parts = [
            if (a.isNotEmpty) '主動桃花 ${a.join('、')}',
            if (p.isNotEmpty) '被動桃花 ${p.join('、')}',
            if (g.isNotEmpty) '孤剋 ${g.join('、')}',
          ];
          return '$who$pn：${parts.isEmpty ? '沒有桃花星或孤剋星' : parts.join('；')}';
        }(),
    ];

List<String> _xiaorenLines(zw.Chart c) {
  final q = _natalQuad(c);
  final out = <String>[];
  for (final pn in ['交友', '官祿', '遷移']) {
    final i = _idxOf(c, pn), st = c.palaces[i].stars;
    final sj = [..._bad.where(st.contains), if (st.contains(q[3])) '${q[3]}化忌'];
    final xr = [if (st.contains('巨門')) '巨門', if (_yinShaOf(c) == i) '陰煞'];
    if (sj.isNotEmpty) {
      out.add('你的$pn有${sj.join('、')}：屬自己造成');
    } else if (xr.isNotEmpty) {
      out.add('你的$pn沒有煞忌，但有${xr.join('、')}：屬環境造成');
    }
    for (final (p, s, text) in _xiaorenStarLines) {
      if (p == pn && st.contains(s)) out.add('$s在$pn：$text');
    }
    if (_yinShaOf(c) == i) out.add('$yinShaNote（在$pn）');
  }
  return out.isNotEmpty ? out : ['你的交友、官祿、遷移沒有煞忌或小人星曜'];
}

List<Map<String, dynamic>> detailsOf(zw.Chart me, zw.Chart other, String typeId, RelDirection toMe) {
  final t = relationTypeById(typeId);
  final out = <Map<String, dynamic>>[];
  if (t.id == 'business') {
    out.add({'title': '五條線（你的財務體質）', 'lines': _lineCheck(me), 'source': '大耕進階班 p31、p41'});
    out.add({'title': '五條線（對方的財務體質）', 'lines': _lineCheck(other), 'source': '大耕進階班 p31、p41'});
    out.add({'title': '財星', 'lines': ['你：${_wealthStars(me)}', '對方：${_wealthStars(other)}'], 'source': '吳明光第 8 節'});
    final yin = [
      for (final pn in ['命宮', '財帛', '官祿', '田宅'])
        for (final x in ['太陽', '太陰'])
          if (me.palaces[_idxOf(me, pn)].stars.contains(x)) '$x在$pn',
    ];
    out.add({
      'title': '蔭星',
      'lines': [yin.isNotEmpty ? '你的${yin.join('、')}' : '你的命、財、官、田沒有太陽、太陰'],
      'source': '大耕進階班 p42',
    });
  }
  if (t.id == 'boss' || t.id == 'colleague') {
    final lines = [
      for (final x in toMe.sources)
        for (final b in x.brought)
          if ((b['what'] == '化忌' || b['what'] == '擎羊') && (b['palace'] == '交友' || b['palace'] == '官祿'))
            '對方${x.label}的${b['star']}${b['what']}入你${b['palace']}',
    ];
    out.add({
      'title': t.id == 'boss' ? '權力被架空' : '工作上的壓力',
      'lines': lines.isNotEmpty ? lines : ['對方的化忌、擎羊沒有進入你的交友、官祿'],
      'source': '大耕進階班 p30',
    });
  }
  if (t.id == 'colleague' || t.id == 'friend' || t.id == 'boss') {
    out.add({'title': '人緣溫度', 'lines': [..._peachLine(me, '你的'), ..._peachLine(other, '對方的')], 'source': '吳明光第 8 節'});
    final jy = palaceBase(me, _idxOf(me, '交友'))['level'], qy = palaceBase(me, _idxOf(me, '遷移'))['level'];
    final guke = [me.mingIndex, _idxOf(me, '遷移')].any((i) => _mainsAt(me, i).any(_guke.contains));
    final lines = [
      if (qy == '穩' && jy == '弱') '你的遷移好、交友差：注意酒肉朋友',
      if (guke && jy == '穩') '你的命遷有孤剋星，但交友好：朋友是助力',
    ];
    if (lines.isEmpty) lines.add('你的交友（$jy）與遷移（$qy）沒有明顯落差');
    out.add({'title': '交友與遷移連動', 'lines': lines, 'source': '大耕進階班 p57'});
    out.add({'title': '小人（你的交友、官祿、遷移）', 'lines': _xiaorenLines(me), 'source': '大耕進階班 p28；吳明光第 4、8 節；簡少年 ch1-6 p725'});
  }
  return out;
}

// ---- 整合報告
class RelDirection {
  RelDirection(this.type, this.sources, this.good, this.bad, this.total, this.verdict);
  final String type;
  final List<RelInteraction> sources;
  final int good, bad, total;
  final String verdict;

  Map<String, dynamic> toJson() => {
        'type': type,
        'sources': [for (final s in sources) s.toJson()],
        'good': good,
        'bad': bad,
        'total': total,
        'verdict': verdict,
      };
}

RelDirection _directionOf(zw.Chart src, zw.Chart dst, String typeId, int? year) {
  final t = relationTypeById(typeId);
  final sources = [
    for (final palace in t.sources) interaction(src, dst, palace: palace, type: t.id, year: year),
  ].whereType<RelInteraction>().toList();
  var good = 0, bad = 0, total = 0;
  for (final x in sources) {
    for (final g in x.targets) {
      total++;
      if (g['verdict'] == '良好互動') good++;
      if (g['verdict'] == '負面互動') bad++;
    }
  }
  final need = total <= 4 ? 1 : (total + 3) ~/ 4; // 與 JS Math.max(1, Math.ceil(total / 4)) 相同
  final String verdict;
  if (good - bad >= need) {
    verdict = '良好互動';
  } else if (bad - good >= need) {
    verdict = '負面互動';
  } else if (good > 0 && bad > 0) {
    verdict = '吉凶並見';
  } else if (good > 0 || bad > 0) {
    verdict = good > bad ? '略偏良好' : '略偏負面';
  } else {
    verdict = '無明顯互動';
  }
  return RelDirection(t.id, sources, good, bad, total, verdict);
}

String _balanceOf(String toMe, String toOther) {
  bool g(String v) => v == '良好互動';
  bool b(String v) => v == '負面互動';
  if (g(toMe) && g(toOther)) return '互相成就';
  if (b(toMe) && b(toOther)) return '互相消耗';
  if ((g(toMe) && b(toOther)) || (b(toMe) && g(toOther))) return '不對等';
  if (g(toMe)) return '對方助你較多';
  if (g(toOther)) return '你助對方較多';
  if (b(toMe)) return '對方給你的壓力較多';
  if (b(toOther)) return '你給對方的壓力較多';
  return '有好有壞或不明顯';
}

/// 兩人的關係判讀：[typeId] 是「對方是我的什麼人」。回傳與 JS relationReport 相同欄位的 Map。
Map<String, dynamic> relationReport(zw.Chart me, zw.Chart other, String typeId, {int? year}) {
  final t = relationTypeById(typeId), inv = inverseType(t.id);
  final toMe = _directionOf(other, me, t.id, year), toOther = _directionOf(me, other, inv, year);
  final alerts = [
    ...alertsOf(toMe.sources, me, t.id, '對方', '你', 'other→me'),
    ...alertsOf(toOther.sources, other, inv, '你', '對方', 'me→other'),
  ];
  final sm = ex.mingSystem(me), so = ex.mingSystem(other);
  return {
    'type': t.id,
    'inverse': inv,
    'systems': {'me': sm.toJson(), 'other': so.toJson(), 'note': ex.systemMatch(sm, so)},
    'toMe': toMe.toJson(),
    'toOther': toOther.toJson(),
    'balance': _balanceOf(toMe.verdict, toOther.verdict),
    'affinity': affinity(me, other, t.id, year: year),
    'alerts': alerts,
    'details': detailsOf(me, other, t.id, toMe),
    'traits': traitCompare(me, other),
    'premise': relationPremiseFull,
  };
}


/// 判讀摘要文字（AI 提問、複製用；宮名用內部名稱，呼叫端再套使用者的宮名稱呼）
List<String> reportLines(Map<String, dynamic> r) {
  final t = relationTypeById(r['type'] as String);
  String ax(String id) => traitAxes.firstWhere((a) => a.id == id).label;
  final s = r['systems'] as Map;
  final me = s['me'] as Map, ot = s['other'] as Map;
  final toMe = r['toMe'] as Map, toOther = r['toOther'] as Map;
  final aff = r['affinity'] as Map;
  final lines = <String>[
    '【關係判讀（對方是你的${t.label}）】',
    '- 星系格：你 ${me['name']}（${me['family']}）↔ 對方 ${ot['name']}（${ot['family']}）：${s['note']}',
    '- 互動判斷：對方→你 ${toMe['verdict']}（良好 ${toMe['good']}、負面 ${toMe['bad']}／共 ${toMe['total']} 宮）；你→對方 ${toOther['verdict']}'
        '（良好 ${toOther['good']}、負面 ${toOther['bad']}／共 ${toOther['total']} 宮）；整體：${r['balance']}',
    '- 緣分結構：${aff['pattern']}',
    for (final c in (aff['checks'] as List).cast<Map>())
      if (c['hit'] == true) '  ・${c['label']}（${c['detail']}；${c['source']}${c['extended'] == true ? '，延伸' : ''}）',
  ];
  final alerts = (r['alerts'] as List).cast<Map>();
  if (alerts.isNotEmpty) {
    lines.add('- 官非與小人提醒（程式整理，僅供參考）：');
    for (final a in alerts) {
      lines.add('  ・[${a['kind']}｜${a['cause']}] ${a['text']}');
    }
  }
  final gaps = ((r['traits'] as Map)['diffs'] as List).cast<Map>().where((d) => d['level'] == '差距大' || d['level'] == '都很強').toList();
  String fmtNum(Object? v) {
    final d = (v as num).toDouble();
    return d == d.roundToDouble() ? '${d.toInt()}' : '$d';
  }

  if (gaps.isNotEmpty) {
    lines.add('- 性格五軸差距（程式依大耕入門班星性整理）：');
    for (final d in gaps) {
      lines.add('  ・${ax(d['axis'] as String)}：你 ${fmtNum(d['a'])}／對方 ${fmtNum(d['b'])}（${d['level']}）${d['tip']}');
    }
  }
  for (final d in (r['details'] as List).cast<Map>()) {
    lines.add('- ${d['title']}：');
    for (final x in (d['lines'] as List)) {
      lines.add('  ・$x');
    }
  }
  lines.add('- ${r['premise']}');
  return lines;
}

// ================================================================ 第三批（0.59.0）：多人祿忌流向圖與雙人時間軸
String _fmtScore(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// 多人祿忌流向圖＋團隊組成（預設生年／太歲入卦；可指定宮位與層，依 [type] 的看重宮位）
Map<String, dynamic> groupNetwork(
  List<RelMember> members, {
  String type = 'general',
  String palace = '生年',
  String layer = '本命',
  int? year,
}) {
  final t = relationTypeById(type);
  final keySet = t.palaces.toSet();
  final edges = <Map<String, dynamic>>[];
  final n = members.length;
  final luOut = List<int>.filled(n, 0);
  final luIn = List<int>.filled(n, 0);
  final jiOut = List<int>.filled(n, 0);
  final jiIn = List<int>.filled(n, 0);

  for (var i = 0; i < n; i++) {
    for (var j = 0; j < n; j++) {
      if (i == j) continue;
      final res = crossAny(members[i].chart, members[j].chart, palace: palace, layer: layer, year: year, type: t.id);
      if (res == null) continue;
      for (final h in res.hits) {
        if (h.hua == '祿' && h.toPalace.isNotEmpty && keySet.contains(h.toPalace)) {
          edges.add({'from': i, 'to': j, 'hua': '祿', 'star': h.star, 'toPalace': h.toPalace, 'clash': false});
          luOut[i]++;
          luIn[j]++;
        } else if (h.hua == '忌') {
          if (h.toPalace.isNotEmpty && keySet.contains(h.toPalace)) {
            edges.add({'from': i, 'to': j, 'hua': '忌', 'star': h.star, 'toPalace': h.toPalace, 'clash': false});
            jiOut[i]++;
            jiIn[j]++;
          }
          if (h.clashPalace.isNotEmpty && keySet.contains(h.clashPalace)) {
            edges.add({'from': i, 'to': j, 'hua': '忌', 'star': h.star, 'toPalace': h.clashPalace, 'clash': true});
            jiOut[i]++;
            jiIn[j]++;
          }
        }
      }
    }
  }

  final stats = [
    for (var i = 0; i < n; i++)
      {
        'id': members[i].id,
        'label': members[i].label,
        'luOut': luOut[i],
        'luIn': luIn[i],
        'jiOut': jiOut[i],
        'jiIn': jiIn[i],
      }
  ];

  final notes = <String>[];
  List<String> topNames(int Function(int) score) {
    var best = 0;
    for (var i = 0; i < n; i++) {
      final s = score(i);
      if (s > best) best = s;
    }
    if (best <= 0) return const [];
    return [for (var i = 0; i < n; i++) if (score(i) == best) members[i].label];
  }

  final topJi = topNames((i) => jiIn[i]);
  if (topJi.isNotEmpty) {
    final maxV = jiIn[members.indexWhere((m) => m.label == topJi.first)];
    notes.add('收到最多忌：${topJi.join('、')}（$maxV 筆）— 承受較多壓力');
  }
  final topLu = topNames((i) => luOut[i]);
  if (topLu.isNotEmpty) {
    final maxV = luOut[members.indexWhere((m) => m.label == topLu.first)];
    notes.add('給出最多祿：${topLu.join('、')}（$maxV 筆）— 團隊支撐者');
  }
  final topBoth = topNames((i) => (luOut[i] + luIn[i] > 0 && jiOut[i] + jiIn[i] > 0) ? luOut[i] + luIn[i] + jiOut[i] + jiIn[i] : 0);
  if (topBoth.isNotEmpty) {
    final idx = members.indexWhere((m) => m.label == topBoth.first);
    final total = luOut[idx] + luIn[idx] + jiOut[idx] + jiIn[idx];
    notes.add('祿忌都多：${topBoth.join('、')}（共 $total 筆）— 關係中心');
  }

  final counts = <String, int>{'開創型': 0, '經營型': 0, '穩定型': 0, '混合型': 0};
  final teamMembers = <Map<String, dynamic>>[];
  for (final m in members) {
    final sm = ex.mingSystem(m.chart);
    counts[sm.family] = (counts[sm.family] ?? 0) + 1;
    teamMembers.add({
      'id': m.id,
      'label': m.label,
      'system': sm.name,
      'family': sm.family,
      'traits': traitProfile(m.chart)['values'],
    });
  }
  final missing = [for (final f in ['開創型', '經營型', '穩定型']) if ((counts[f] ?? 0) == 0) f];
  final teamSummary = missing.isEmpty
      ? '開創型、經營型、穩定型三類皆有成員（僅供分工參考，程式整理）'
      : '團隊缺少：${missing.map((f) => '沒有$f').join('、')}（僅供分工參考，程式整理）';

  return {
    'type': t.id,
    'palace': palace,
    'layer': layer,
    'year': year,
    'edges': edges,
    'stats': stats,
    'notes': notes,
    'team': {
      'members': teamMembers,
      'counts': counts,
      'missing': missing,
      'summary': teamSummary,
    },
    'premise': relationPremiseFull,
  };
}

/// 單人流年分數（與 FortuneCurveEngine 流年走勢同一套規則，僅供趨勢參考）
double _annualScore(zw.Chart c, int yr) {
  final gzIdx = ((yr - 4) % 10 + 10) % 10;
  final zhiIdx = ((yr - 4) % 12 + 12) % 12;
  final aSihua = zw.sihuaQuad(gzIdx, c.geng, c.school);
  final aLu = aSihua[0], aJi = aSihua[3];
  final p = c.palaces[zhiIdx];
  var score = 58.0;
  final (tsStrength, _) = zw.palaceStrengthSummary(c, zhiIdx);
  score += tsStrength * 0.9;
  if (p.stars.contains(aLu)) {
    score += 12;
    final b = p.brightness[aLu] ?? '';
    if (b == '廟' || b == '旺') score += 2;
  }
  if (p.stars.contains(aJi)) {
    score -= 14;
    final b = p.brightness[aJi] ?? '';
    if (b == '陷' || b == '不' || b == '閒') score -= 2;
  }
  if (p.sihuaMarks.values.contains('祿')) score += 8;
  if (p.sihuaMarks.values.contains('忌')) score -= 10;
  return _r1(score.clamp(35.0, 92.0));
}

/// 雙人時間軸：逐年列出兩人的流年走勢分數、流年命宮落點與客觀標記
Map<String, dynamic> pairTimeline(zw.Chart a, zw.Chart b, int from, int to, {String type = 'general'}) {
  final t = relationTypeById(type);
  final keySet = t.palaces.toSet();
  final lo = from <= to ? from : to;
  final hi = from <= to ? to : from;
  final years = <Map<String, dynamic>>[];

  for (var yr = lo; yr <= hi; yr++) {
    final ovA = _safeOverlay(a, yr), ovB = _safeOverlay(b, yr);
    final scoreA = ovA == null ? null : _annualScore(a, yr);
    final scoreB = ovB == null ? null : _annualScore(b, yr);
    final annualA = ovA == null ? '' : a.palaces[ovA.annual.mingIndex].name;
    final annualB = ovB == null ? '' : b.palaces[ovB.annual.mingIndex].name;
    final marks = <String>[];

    if (ovA != null && ovB != null) {
      final aFu = annualA == '夫妻' || ovA.decade.nameAt(ovA.annual.mingIndex) == '夫妻';
      final bFu = annualB == '夫妻' || ovB.decade.nameAt(ovB.annual.mingIndex) == '夫妻';
      if (aFu && bFu) {
        marks.add('雙方流年命宮走到夫妻宮（吳明光第 21 節結婚判斷條件之一）');
      }
      final aLuIdx = _starIndex(a, ovA.annual.sihuaMap['祿']!);
      final bLuIdx = _starIndex(b, ovB.annual.sihuaMap['祿']!);
      final aLuP = aLuIdx >= 0 ? a.palaces[aLuIdx].name : '';
      final bLuP = bLuIdx >= 0 ? b.palaces[bLuIdx].name : '';
      if (keySet.contains(aLuP) && keySet.contains(bLuP)) {
        marks.add('流年化祿同時落看重宮位（你$aLuP・對方$bLuP）：共同好年候選');
      }
      final aJiIdx = _starIndex(a, ovA.annual.sihuaMap['忌']!);
      final bJiIdx = _starIndex(b, ovB.annual.sihuaMap['忌']!);
      final aJiP = aJiIdx >= 0 ? a.palaces[aJiIdx].name : '';
      final bJiP = bJiIdx >= 0 ? b.palaces[bJiIdx].name : '';
      if (keySet.contains(aJiP) && keySet.contains(bJiP)) {
        marks.add('流年化忌同時落看重宮位（你$aJiP・對方$bJiP）：互相留意的一年');
      }
      final aDecJi = ovA.decade.sihuaMap['忌']!;
      final aIntoB = _starIndex(b, aDecJi);
      if (aIntoB >= 0) {
        final pName = b.palaces[aIntoB].name;
        final cName = b.palaces[zw.opposite(aIntoB)].name;
        if (keySet.contains(pName)) {
          marks.add('你的大限化忌（$aDecJi）飛入對方$pName');
        } else if (keySet.contains(cName)) {
          marks.add('你的大限化忌（$aDecJi）飛入對方$pName沖$cName');
        }
      }
      final bDecJi = ovB.decade.sihuaMap['忌']!;
      final bIntoA = _starIndex(a, bDecJi);
      if (bIntoA >= 0) {
        final pName = a.palaces[bIntoA].name;
        final cName = a.palaces[zw.opposite(bIntoA)].name;
        if (keySet.contains(pName)) {
          marks.add('對方大限化忌（$bDecJi）飛入你的$pName');
        } else if (keySet.contains(cName)) {
          marks.add('對方大限化忌（$bDecJi）飛入你的$pName沖$cName');
        }
      }
      if (scoreA != null && scoreB != null && ((scoreA >= 65 && scoreB <= 52) || (scoreB >= 65 && scoreA <= 52))) {
        marks.add('一高一低（你 ${_fmtScore(scoreA)}／對方 ${_fmtScore(scoreB)}）：互相扶持的年份');
      }
    }

    years.add({
      'year': yr,
      'scoreA': scoreA,
      'scoreB': scoreB,
      'annualA': annualA,
      'annualB': annualB,
      'marks': marks,
    });
  }

  return {
    'from': lo,
    'to': hi,
    'type': t.id,
    'years': years,
    'note': '年分數沿用「一生大運走勢」的流年加權計算，僅供趨勢參考；年份標記為客觀排盤條件。',
  };
}
