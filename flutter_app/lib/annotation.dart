// 畫筆標註：在盤面上畫線、箭頭、飛化箭頭、圈框、寫字、蓋印章，可分圖層。筆跡存在命盤紀錄 annotations（隨備份、與 PWA 互通）。
// 座標以盤面十二宮區域的比例存（0–1），筆寬與字級以盤面寬度比例存，所以換螢幕大小、App／PWA 互看都不會跑位。
// 資料格式、繪圖指令與規則同 PWA mobile/annotate.js，兩端以 app/fixtures/annotate.json 對跑。
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show EagerGestureRecognizer, PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

/// 工具列順序（select／erase／laser 不是筆跡種類）
const annotationTools = <String, String>{
  'pen': '筆',
  'hl': '螢光筆',
  'laser': '雷射筆',
  'arrow': '箭頭',
  'fly': '飛化',
  'line': '直線',
  'rect': '方框',
  'oval': '圓圈',
  'text': '文字',
  'stamp': '印章',
  'select': '選取',
  'erase': '橡皮擦',
};

/// 會存檔的筆跡種類
const annotationKinds = {'pen', 'hl', 'arrow', 'line', 'rect', 'oval', 'text', 'fly', 'stamp'};

const annotationColors = <int>[0xFFD32F2F, 0xFF1565C0, 0xFF2E7D32, 0xFFEF6C00, 0xFF6A1B9A, 0xFF212121];
const annotationWidths = <(String, double)>[('細', 0.004), ('中', 0.007), ('粗', 0.012)];

/// 文字與印章字級（盤面寬度比例）
const annotationTextSizes = <(String, double)>[('小', 0.025), ('中', 0.035), ('大', 0.05), ('特大', 0.07)];
const annotationHua = ['祿', '權', '科', '忌'];

/// 飛化箭頭與四化印章的顏色（同 arrow_style.dart defaultHuaColors）
const annotationHuaColors = <String, int>{'祿': 0xFF107C41, '權': 0xFF7A209E, '科': 0xFF0078D4, '忌': 0xFFD83B01};

/// 印章：# 為自動序號
const annotationStamps = <(String, String)>[
  ('#', '序號'), ('✓', '✓'), ('✗', '✗'), ('？', '？'), ('！', '！'), ('★', '★'), ('祿', '祿'), ('權', '權'), ('科', '科'), ('忌', '忌'),
];

/// 上限：一張盤 400 筆、每筆 2000 點、文字 200 字、印章 4 字
const maxStrokes = 400, maxPoints = 2000, maxTextLength = 200, maxStampLength = 4;

/// 一張盤的總點數上限（約 300 KB），避免備份與 WebDAV 變大；筆與螢光筆收筆時先抽稀（同 PWA annotate.js）
const maxTotalPoints = 20000, simplifyEps = 0.0008;

/// 圖層：最多 6 層、名稱 10 字
const maxLayers = 6, maxLayerName = 10, defaultLayerName = '圖層 1';
const layerSuggestions = ['本命', '大限', '流年', '流月', '流日', '補充'];

/// 雷射筆：放開後停留 1.2 秒，再 0.6 秒淡出
const laserHoldMs = 1200, laserFadeMs = 600;

/// 筆跡回放：兩筆間最長停頓、無時間戳舊筆跡預設間隔與倍速選項
const replayMaxGapMs = 1500, replayDefaultGapMs = 200;
const replaySpeeds = <double>[0.5, 1.0, 2.0, 4.0];

double _r4(double v) => (v * 10000).roundToDouble() / 10000;
double _len(double x, double y) => math.sqrt(x * x + y * y);
String _hex(int c) => '#${(c & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

class Stroke {
  const Stroke(this.kind, this.color, this.width, this.points,
      [this.text = '', this.layer = 0, this.size, this.bg = false, this.at, this.du]);

  /// pen／hl／arrow／line／rect／oval／text／fly／stamp（雷射筆 laser 只在畫面上，不存檔）
  final String kind;
  final int color;

  /// 盤面寬度的比例
  final double width;

  /// 盤面比例座標（0–1）
  final List<Offset> points;

  /// 文字、印章符號、飛化的祿權科忌
  final String text;

  /// 圖層序號（0 起）
  final int layer;

  /// 字級（盤面寬度比例，文字與印章；null 時依筆寬換算，同舊版）
  final double? size;

  /// 文字加底色
  final bool bg;

  /// 起筆時間偏移（毫秒，選填；舊筆跡為 null）
  final int? at;

  /// 繪製持續時間（毫秒，選填；text／stamp 可為 0）
  final int? du;

  String get hex => _hex(color);

  Stroke copyWith({
    int? color,
    double? width,
    List<Offset>? points,
    String? text,
    int? layer,
    double? size,
    bool? bg,
    int? at,
    int? du,
  }) =>
      Stroke(
        kind,
        color ?? this.color,
        width ?? this.width,
        points ?? this.points,
        text ?? this.text,
        layer ?? this.layer,
        size ?? this.size,
        bg ?? this.bg,
        at ?? this.at,
        du ?? this.du,
      );

  Map<String, dynamic> toJson() => {
        'k': kind,
        'c': hex,
        'w': _r4(width),
        'p': [
          for (final p in points) [_r4(p.dx), _r4(p.dy)]
        ],
        if (text.isNotEmpty) 't': text,
        if (layer > 0) 'l': layer,
        if (size != null) 'f': _r4(size!),
        if (bg) 'b': true,
        if (at != null) 'at': at,
        if (du != null) 'du': du,
      };

  static Stroke? fromJson(dynamic j) {
    if (j is! Map) return null;
    final k = j['k'], c = j['c'], w = j['w'], p = j['p'];
    if (k is! String || !annotationKinds.contains(k)) return null;
    if (c is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c)) return null;
    if (w is! num || w <= 0 || w > 0.1) return null;
    if (p is! List || p.isEmpty || p.length > maxPoints) return null;
    final pts = <Offset>[];
    for (final e in p) {
      if (e is! List || e.length != 2 || e[0] is! num || e[1] is! num) return null;
      pts.add(Offset((e[0] as num).toDouble().clamp(-0.2, 1.2), (e[1] as num).toDouble().clamp(-0.2, 1.2)));
    }
    final t = j['t'];
    final text = t is String ? (t.length > maxTextLength ? t.substring(0, maxTextLength) : t) : '';
    if ((k == 'text' || k == 'stamp') && text.trim().isEmpty) return null;
    if (k == 'stamp' && text.runes.length > maxStampLength) return null;
    if (k == 'fly' && (pts.length != 2 || !annotationHua.contains(text))) return null;
    final l = j['l'], f = j['f'], rawAt = j['at'], rawDu = j['du'];
    return Stroke(
      k,
      0xFF000000 | int.parse(c.substring(1), radix: 16),
      w.toDouble(),
      pts,
      text,
      l is int && l >= 0 && l < maxLayers ? l : 0,
      f is num && f >= 0.01 && f <= 0.2 ? f.toDouble() : null,
      j['b'] == true,
      rawAt is int && rawAt >= 0 && rawAt <= 86400000 ? rawAt : null,
      rawDu is int && rawDu >= 0 && rawDu <= 60000 ? rawDu : null,
    );
  }
}

/// 圖層：名稱與是否隱藏
@immutable
class AnnoLayer {
  const AnnoLayer(this.name, [this.hidden = false]);
  final String name;
  final bool hidden;

  Map<String, dynamic> toJson() => {'n': name, if (hidden) 'h': true};

  @override
  bool operator ==(Object other) => other is AnnoLayer && other.name == name && other.hidden == hidden;

  @override
  int get hashCode => Object.hash(name, hidden);
}

const defaultAnnoLayers = [AnnoLayer(defaultLayerName)];

bool isDefaultLayers(List<AnnoLayer> ls) =>
    ls.isEmpty || (ls.length == 1 && ls.first.name == defaultLayerName && !ls.first.hidden);

/// 一張盤的筆跡與圖層
@immutable
class AnnoDoc {
  const AnnoDoc(this.strokes, [this.layers = defaultAnnoLayers]);
  final List<Stroke> strokes;
  final List<AnnoLayer> layers;

  /// 沒有筆跡、圖層也是預設時不必存
  bool get isEmpty => strokes.isEmpty && isDefaultLayers(layers);
}

String _cleanName(dynamic n, int i) {
  final s = n is String ? String.fromCharCodes(n.trim().runes.take(maxLayerName)).trim() : '';
  return s.isEmpty ? '圖層 ${i + 1}' : s;
}

/// 圖層清單（沒有就是預設單一圖層）
List<AnnoLayer> layersOf(dynamic annotations) {
  final raw = annotations is Map && annotations['layers'] is List ? (annotations['layers'] as List).take(maxLayers).toList() : const [];
  final out = [
    for (var i = 0; i < raw.length; i++)
      AnnoLayer(_cleanName(raw[i] is Map ? raw[i]['n'] : null, i), raw[i] is Map && raw[i]['h'] == true)
  ];
  return out.isEmpty ? defaultAnnoLayers : out;
}

/// 從命盤紀錄讀筆跡（格式不對的筆略過）
List<Stroke> strokesOf(Map? record) {
  final a = record?['annotations'];
  final list = a is Map ? a['strokes'] : null;
  if (list is! List) return const [];
  return [
    for (final e in list.take(maxStrokes))
      if (Stroke.fromJson(e) case final s?) s
  ];
}

/// 命盤紀錄 → 筆跡與圖層（圖層序號超出的筆歸到第一層）
AnnoDoc docOf(Map? record) {
  final layers = layersOf(record?['annotations']);
  return AnnoDoc([
    for (final s in strokesOf(record)) s.layer < layers.length ? s : s.copyWith(layer: 0)
  ], layers);
}

Map<String, dynamic> annotationsJson(List<Stroke> strokes, [List<AnnoLayer> layers = defaultAnnoLayers]) => {
      'v': 1,
      'strokes': [for (final s in strokes.take(maxStrokes)) s.toJson()],
      if (!isDefaultLayers(layers)) 'layers': [for (final l in layers.take(maxLayers)) l.toJson()],
    };

bool _hiddenIn(List<AnnoLayer>? layers, Stroke s) => layers != null && s.layer < layers.length && layers[s.layer].hidden;

/// 只留顯示中圖層的筆跡（分享圖、雙人看盤用）
List<Stroke> visibleStrokes(List<Stroke> strokes, List<AnnoLayer> layers) =>
    [for (final s in strokes) if (!_hiddenIn(layers, s)) s];

// ------------------------------------------------------------ 圖層操作
AnnoDoc addAnnoLayer(AnnoDoc d, String name) => d.layers.length >= maxLayers
    ? d
    : AnnoDoc(d.strokes, [...d.layers, AnnoLayer(_cleanName(name, d.layers.length))]);

AnnoDoc renameAnnoLayer(AnnoDoc d, int i, String name) => i < 0 || i >= d.layers.length
    ? d
    : AnnoDoc(d.strokes, [
        for (var k = 0; k < d.layers.length; k++) k == i ? AnnoLayer(_cleanName(name, i), d.layers[k].hidden) : d.layers[k]
      ]);

AnnoDoc setAnnoLayerHidden(AnnoDoc d, int i, bool hidden) => i < 0 || i >= d.layers.length
    ? d
    : AnnoDoc(d.strokes, [
        for (var k = 0; k < d.layers.length; k++) k == i ? AnnoLayer(d.layers[k].name, hidden) : d.layers[k]
      ]);

/// 刪除圖層與該層筆跡，後面的圖層往前補；只剩一層時不刪
AnnoDoc deleteAnnoLayer(AnnoDoc d, int i) {
  if (d.layers.length <= 1 || i < 0 || i >= d.layers.length) return d;
  return AnnoDoc([
    for (final s in d.strokes)
      if (s.layer != i) s.layer > i ? s.copyWith(layer: s.layer - 1) : s
  ], [
    for (var k = 0; k < d.layers.length; k++) if (k != i) d.layers[k]
  ]);
}

String suggestLayerName(List<AnnoLayer> layers) {
  final used = {for (final l in layers) l.name};
  return layerSuggestions.firstWhere((n) => !used.contains(n), orElse: () => '圖層 ${layers.length + 1}');
}

/// 把筆跡寫進「當下最新」的命盤清單（在存檔佇列裡才套用，不拿呼叫當時的舊快照，
/// 以免蓋掉這段期間其他地方存進去的變更，例如宮位筆記）；找不到該盤回傳 false
bool applyRecordAnnotations(List<Map<String, dynamic>> records, String id, AnnoDoc doc,
    String Function(Map<String, dynamic>) identityOf) {
  final i = records.indexWhere((r) => identityOf(r) == id);
  if (i < 0) return false;
  final r = {...records[i]};
  if (doc.isEmpty) {
    r.remove('annotations');
  } else {
    r['annotations'] = annotationsJson(doc.strokes, doc.layers);
  }
  records[i] = r;
  return true;
}

/// 筆跡存檔排隊：同一時間只寫一次；寫入期間又有變更時只保留最後一次，
/// 快速連續復原／重做不會互相覆蓋，也不會每按一下就整份資料寫一次。
class AnnotationSaver {
  AnnotationSaver(this.write);

  /// 實際寫入（命盤識別碼、筆跡與圖層）；錯誤由呼叫端自行處理，這裡只保證排隊順序
  final Future<void> Function(String id, AnnoDoc doc) write;
  (String, AnnoDoc)? _queued;
  Future<void>? _running;

  /// 排入一次存檔；回傳的 Future 在這次（或合併後更新的）筆跡寫完時完成
  Future<void> save(String id, AnnoDoc doc) {
    _queued = (id, AnnoDoc(List.unmodifiable(doc.strokes), List.unmodifiable(doc.layers)));
    return _running ??= _drain();
  }

  bool get busy => _running != null;

  Future<void> _drain() async {
    try {
      while (_queued != null) {
        final (id, doc) = _queued!;
        _queued = null;
        try {
          await write(id, doc);
        } catch (_) {
          // 寫入失敗由 write 自己提示；繼續寫排隊中較新的筆跡
        }
      }
    } finally {
      _running = null;
    }
  }
}

/// 備份與匯入檢查（null＝格式正確）
String? annotationsError(dynamic raw) {
  if (raw == null) return null;
  if (raw is! Map || raw['strokes'] is! List) return '筆跡格式不正確';
  final list = raw['strokes'] as List;
  if (list.length > maxStrokes) return '筆跡最多 $maxStrokes 筆';
  for (final e in list) {
    if (Stroke.fromJson(e) == null) return '筆跡格式不正確';
  }
  if (raw['layers'] != null && (raw['layers'] is! List || (raw['layers'] as List).length > maxLayers)) {
    return '圖層最多 $maxLayers 層';
  }
  return null;
}

double _segDist(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 == 0) return _len(p.dx - a.dx, p.dy - a.dy);
  final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
  return _len(p.dx - (a.dx + ab.dx * t), p.dy - (a.dy + ab.dy * t));
}

/// Douglas–Peucker 抽稀：離首尾連線不到 [eps]（盤面比例）的點去掉，保留首尾（同 annotate.js simplify）
List<Offset> simplifyPoints(List<Offset> p, [double eps = simplifyEps]) {
  if (p.length <= 2) return List.of(p);
  final keep = List<bool>.filled(p.length, false);
  keep[0] = keep[p.length - 1] = true;
  final stack = <(int, int)>[(0, p.length - 1)];
  while (stack.isNotEmpty) {
    final (a, b) = stack.removeLast();
    var far = -1;
    var dmax = 0.0;
    for (var i = a + 1; i < b; i++) {
      final d = _segDist(p[i], p[a], p[b]);
      if (d > dmax) {
        dmax = d;
        far = i;
      }
    }
    if (far >= 0 && dmax > eps) {
      keep[far] = true;
      stack
        ..add((a, far))
        ..add((far, b));
    }
  }
  return [for (var i = 0; i < p.length; i++) if (keep[i]) p[i]];
}

int totalPoints(List<Stroke> strokes) => strokes.fold(0, (n, s) => n + s.points.length);

/// 還能不能加這一筆（筆數與總點數上限）
bool canAddStroke(List<Stroke> strokes, Stroke s) =>
    strokes.length < maxStrokes && totalPoints(strokes) + s.points.length <= maxTotalPoints;

/// 收筆：筆與螢光筆抽稀，其他工具原樣（沒有點被去掉時回傳同一筆）
Stroke finishStroke(Stroke s) {
  if (s.kind != 'pen' && s.kind != 'hl') return s;
  final p = simplifyPoints(s.points);
  return p.length == s.points.length ? s : s.copyWith(points: p);
}

// ------------------------------------------------------------ 幾何（同 annotate.js）
/// 估字寬：中日韓與全形字 1 個字寬，其他 0.56（同 share.js）
double textEm(String t) => t.runes.fold(0.0, (n, c) => n + (c >= 0x2E80 || (c >= 0xFF00 && c <= 0xFFEF) ? 1 : 0.56));

/// 字級（盤面寬度比例）：有 size 用 size；文字沒有時依筆寬換算（舊版筆跡），印章預設 0.035
double fontRatio(Stroke s) => s.size ?? (s.kind == 'stamp' ? 0.035 : 0.035 * (s.width / 0.007));

bool _solidStamp(String t) => RegExp(r'^\d{1,2}$').hasMatch(t) || annotationHua.contains(t);

/// 盤面比例座標所在的宮格（外圈 12 宮，(欄, 列)；中宮或盤外回 null）
(int, int)? palaceCell(Offset p) {
  final c = (p.dx * 4).floor(), r = (p.dy * 4).floor();
  if (c < 0 || c > 3 || r < 0 || r > 3) return null;
  if (c >= 1 && c <= 2 && r >= 1 && r <= 2) return null;
  return (c, r);
}

Offset cellCenter((int, int) cr) => Offset((cr.$1 + 0.5) / 4, (cr.$2 + 0.5) / 4);

/// 飛化箭頭吸附到兩宮中心；起點或終點不在外圈 12 宮時回 null（同一宮＝自化）
List<Offset>? snapFly(Offset a, Offset b) {
  final ca = palaceCell(a), cb = palaceCell(b);
  return ca != null && cb != null ? [cellCenter(ca), cellCenter(cb)] : null;
}

typedef FlyGeom = ({double x1, double y1, double x2, double y2, double mx, double my, double r});

/// 飛化箭頭的像素位置：兩宮中心連線，頭尾各內縮、往右偏一點（來回兩條不重疊）；同一宮畫成往盤外的自化箭頭
FlyGeom flyGeom(Stroke s, double W, double H) {
  final ax = s.points[0].dx * W, ay = s.points[0].dy * H, bx = s.points[1].dx * W, by = s.points[1].dy * H;
  final dx = bx - ax, dy = by - ay, d = _len(dx, dy);
  double x1, y1, x2, y2;
  if (d < W * 0.002) {
    var vx = ax - W / 2, vy = ay - H / 2;
    final vl = _len(vx, vy);
    if (vl < 1e-6) {
      vx = 0;
      vy = -1;
    } else {
      vx /= vl;
      vy /= vl;
    }
    x1 = ax + vx * 0.06 * W;
    y1 = ay + vy * 0.06 * W;
    x2 = ax + vx * 0.17 * W;
    y2 = ay + vy * 0.17 * W;
  } else {
    final ux = dx / d, uy = dy / d, nx = -uy, ny = ux, off = 0.012 * W, tr = math.min(0.07 * W, d * 0.3);
    x1 = ax + ux * tr + nx * off;
    y1 = ay + uy * tr + ny * off;
    x2 = bx - ux * tr + nx * off;
    y2 = by - uy * tr + ny * off;
  }
  return (x1: x1, y1: y1, x2: x2, y2: y2, mx: (x1 + x2) / 2, my: (y1 + y2) / 2, r: math.max(7.0, 0.02 * W));
}

List<List<double>>? _arrowHead(double x1, double y1, double x2, double y2, double hs) {
  final dx = x2 - x1, dy = y2 - y1, d = _len(dx, dy);
  if (d <= 1) return null;
  final ux = dx / d, uy = dy / d, nx = -uy, ny = ux;
  return [
    [x2, y2],
    [x2 - ux * hs + nx * hs * 0.5, y2 - uy * hs + ny * hs * 0.5],
    [x2 - ux * hs - nx * hs * 0.5, y2 - uy * hs - ny * hs * 0.5],
  ];
}

/// 雷射筆透明度（放開後經過 ms 毫秒）
double laserAlpha(int ms) => ms <= laserHoldMs
    ? 1
    : ms >= laserHoldMs + laserFadeMs
        ? 0
        : 1 - (ms - laserHoldMs) / laserFadeMs;

/// 序號印章的下一個號碼（同一圖層最大號 + 1，最多 99）
String nextStampNumber(List<Stroke> strokes, int layer) {
  var n = 0;
  final re = RegExp(r'^\d{1,2}$');
  for (final s in strokes) {
    if (s.kind == 'stamp' && s.layer == layer && re.hasMatch(s.text)) n = math.max(n, int.parse(s.text));
  }
  return '${math.min(99, n + 1)}';
}

/// 平移一筆（盤面比例），座標夾在 -0.2–1.2；飛化箭頭吸附在宮位上，不移動
Stroke translateStroke(Stroke s, double dx, double dy) => s.kind == 'fly'
    ? s
    : s.copyWith(points: [
        for (final p in s.points) Offset((p.dx + dx).clamp(-0.2, 1.2), (p.dy + dy).clamp(-0.2, 1.2))
      ]);

/// 橡皮擦與選取：點 [p]（盤面比例）最上層碰到的筆；[aspect]＝高／寬（換算成同一尺度量距離）；
/// 給了 [layers] 就略過隱藏圖層（同 annotate.js hitStroke）
int? hitStroke(List<Stroke> strokes, Offset p, double aspect, {double tolerance = 0.02, List<AnnoLayer>? layers}) {
  Offset sc(Offset o) => Offset(o.dx, o.dy * aspect);
  final q = sc(p);
  for (var i = strokes.length - 1; i >= 0; i--) {
    final s = strokes[i];
    if (_hiddenIn(layers, s)) continue;
    final pts = s.points.map(sc).toList();
    final tol = tolerance + s.width * (s.kind == 'hl' ? 1.5 : 0.5);
    final a = pts.first, b = pts.last;
    double d;
    switch (s.kind) {
      case 'rect':
        final l = math.min(a.dx, b.dx), r = math.max(a.dx, b.dx), t = math.min(a.dy, b.dy), bt = math.max(a.dy, b.dy);
        d = [
          _segDist(q, Offset(l, t), Offset(r, t)),
          _segDist(q, Offset(r, t), Offset(r, bt)),
          _segDist(q, Offset(r, bt), Offset(l, bt)),
          _segDist(q, Offset(l, bt), Offset(l, t)),
        ].reduce(math.min);
      case 'oval':
        final cx = (a.dx + b.dx) / 2, cy = (a.dy + b.dy) / 2;
        final rx = math.max((b.dx - a.dx).abs() / 2, 1e-6), ry = math.max((b.dy - a.dy).abs() / 2, 1e-6);
        final k = math.sqrt((q.dx - cx) * (q.dx - cx) / (rx * rx) + (q.dy - cy) * (q.dy - cy) / (ry * ry));
        d = (k - 1).abs() * math.min(rx, ry);
      case 'text':
        final size = fontRatio(s);
        final inside = q.dx >= a.dx - tolerance &&
            q.dx <= a.dx + size * textEm(s.text) + tolerance &&
            q.dy >= a.dy - tolerance &&
            q.dy <= a.dy + size * 1.3 + tolerance;
        d = inside ? 0 : double.infinity;
      case 'stamp':
        d = _len(q.dx - a.dx, q.dy - a.dy) <= fontRatio(s) * 0.62 + tolerance ? 0 : double.infinity;
      case 'fly':
        // 換算成「寬＝1、高＝aspect」的空間，和畫出來的位置相同
        final g = flyGeom(s, 1, aspect);
        d = math.min(_segDist(q, Offset(g.x1, g.y1), Offset(g.x2, g.y2)),
            math.max(0.0, _len(q.dx - g.mx, q.dy - g.my) - 0.02));
      default:
        if (pts.length == 1) {
          d = _len(q.dx - a.dx, q.dy - a.dy);
        } else {
          d = double.infinity;
          for (var k = 1; k < pts.length; k++) {
            d = math.min(d, _segDist(q, pts[k - 1], pts[k]));
          }
        }
    }
    if (d <= tol) return i;
  }
  return null;
}

// ------------------------------------------------------------ 繪圖指令（同 annotate.js renderOps）
typedef AnnoOp = Map<String, dynamic>;

void _strokeOps(Stroke s, double W, double H, List<AnnoOp> out) {
  double X(Offset o) => o.dx * W;
  double Y(Offset o) => o.dy * H;
  final sw = math.max(1.0, s.width * W), hl = s.kind == 'hl';
  final lw = hl ? sw * 3 : sw;
  final double alpha = hl ? 0.35 : 1;
  final a = s.points.first, b = s.points.last, c = s.hex;
  switch (s.kind) {
    case 'text':
      final size = math.max(9.0, fontRatio(s) * W);
      if (s.bg) {
        out.add({'t': 'rect', 'x': X(a) - size * 0.15, 'y': Y(a) - size * 0.05, 'w': size * textEm(s.text) + size * 0.3, 'h': size * 1.4, 'color': '#ffffff', 'alpha': 0.82});
      }
      out.add({'t': 'text', 'x': X(a), 'y': Y(a), 'text': s.text, 'size': size, 'color': c, 'weight': 'bold', 'align': 'left', 'baseline': 'top'});
    case 'stamp':
      final size = math.max(9.0, fontRatio(s) * W), r = size * 0.62, solid = _solidStamp(s.text);
      if (solid) {
        out.add({'t': 'circle', 'x': X(a), 'y': Y(a), 'r': r, 'color': c, 'alpha': 1});
      } else {
        out.add({'t': 'circle', 'x': X(a), 'y': Y(a), 'r': r, 'color': '#ffffff', 'alpha': 0.88});
        out.add({'t': 'ring', 'x': X(a), 'y': Y(a), 'r': r, 'color': c, 'width': math.max(1.2, r * 0.12), 'alpha': 1});
      }
      out.add({'t': 'text', 'x': X(a), 'y': Y(a), 'text': s.text, 'size': s.text.runes.length > 1 ? r * 1.0 : r * 1.25,
          'color': solid ? '#ffffff' : c, 'weight': 'bold', 'align': 'center', 'baseline': 'middle'});
    case 'fly':
      final g = flyGeom(s, W, H);
      out.add({'t': 'polyline', 'points': [[g.x1, g.y1], [g.x2, g.y2]], 'color': c, 'width': sw, 'alpha': 1});
      final head = _arrowHead(g.x1, g.y1, g.x2, g.y2, math.max(8.0, sw * 4));
      if (head != null) out.add({'t': 'poly', 'points': head, 'color': c, 'alpha': 1});
      out.add({'t': 'circle', 'x': g.mx, 'y': g.my, 'r': g.r, 'color': c, 'alpha': 1});
      out.add({'t': 'text', 'x': g.mx, 'y': g.my, 'text': s.text, 'size': g.r * 1.3, 'color': '#ffffff', 'weight': 'bold', 'align': 'center', 'baseline': 'middle'});
    case 'rect':
      out.add({'t': 'strokeRect', 'x': math.min(X(a), X(b)), 'y': math.min(Y(a), Y(b)), 'w': (X(b) - X(a)).abs(), 'h': (Y(b) - Y(a)).abs(), 'color': c, 'width': lw, 'alpha': alpha});
    case 'oval':
      out.add({'t': 'strokeOval', 'cx': (X(a) + X(b)) / 2, 'cy': (Y(a) + Y(b)) / 2, 'rx': (X(b) - X(a)).abs() / 2, 'ry': (Y(b) - Y(a)).abs() / 2, 'color': c, 'width': lw, 'alpha': alpha});
    case 'line':
    case 'arrow':
      out.add({'t': 'polyline', 'points': [[X(a), Y(a)], [X(b), Y(b)]], 'color': c, 'width': lw, 'alpha': alpha});
      if (s.kind == 'arrow') {
        final head = _arrowHead(X(a), Y(a), X(b), Y(b), math.max(8.0, sw * 4));
        if (head != null) out.add({'t': 'poly', 'points': head, 'color': c, 'alpha': 1});
      }
    default:
      if (s.points.length == 1) {
        out.add({'t': 'circle', 'x': X(a), 'y': Y(a), 'r': lw / 2, 'color': c, 'alpha': alpha});
      } else {
        out.add({'t': 'polyline', 'points': [for (final o in s.points) [X(o), Y(o)]], 'color': c, 'width': lw, 'alpha': alpha});
      }
  }
}

/// 雷射筆：外圈淡光＋實線，整組依 [la] 淡出
void _laserOps(List<Stroke> list, double W, double H, double la, List<AnnoOp> out) {
  if (!(la > 0)) return;
  for (final s in list) {
    final sw = math.max(1.0, s.width * W), c = s.hex;
    if (s.points.length == 1) {
      final p = s.points.first;
      out.add({'t': 'circle', 'x': p.dx * W, 'y': p.dy * H, 'r': sw * 1.75, 'color': c, 'alpha': 0.28 * la});
      out.add({'t': 'circle', 'x': p.dx * W, 'y': p.dy * H, 'r': sw * 0.6, 'color': c, 'alpha': la});
      continue;
    }
    final pts = [for (final o in s.points) [o.dx * W, o.dy * H]];
    out.add({'t': 'polyline', 'points': pts, 'color': c, 'width': sw * 3.5, 'alpha': 0.28 * la});
    out.add({'t': 'polyline', 'points': pts, 'color': c, 'width': sw * 1.2, 'alpha': la});
  }
}

/// 一組繪圖指令的外框（像素）
Rect? opsBounds(List<AnnoOp> ops) {
  var l = double.infinity, t = double.infinity, r = double.negativeInfinity, b = double.negativeInfinity;
  void add(double x, double y) {
    l = math.min(l, x);
    t = math.min(t, y);
    r = math.max(r, x);
    b = math.max(b, y);
  }

  double n(String k, AnnoOp o) => (o[k] as num).toDouble();
  for (final o in ops) {
    final pts = o['points'];
    if (pts is List) {
      for (final p in pts) {
        add((p[0] as num).toDouble(), (p[1] as num).toDouble());
      }
      continue;
    }
    switch (o['t']) {
      case 'circle':
      case 'ring':
        add(n('x', o) - n('r', o), n('y', o) - n('r', o));
        add(n('x', o) + n('r', o), n('y', o) + n('r', o));
      case 'strokeOval':
        add(n('cx', o) - n('rx', o), n('cy', o) - n('ry', o));
        add(n('cx', o) + n('rx', o), n('cy', o) + n('ry', o));
      case 'rect':
      case 'strokeRect':
        add(n('x', o), n('y', o));
        add(n('x', o) + n('w', o), n('y', o) + n('h', o));
      case 'text':
        final size = n('size', o), w = size * textEm(o['text'] as String);
        final x0 = o['align'] == 'center' ? n('x', o) - w / 2 : n('x', o);
        final y0 = o['baseline'] == 'middle' ? n('y', o) - size * 0.65 : n('y', o);
        add(x0, y0);
        add(x0 + w, y0 + size * 1.3);
    }
  }
  return l == double.infinity ? null : Rect.fromLTRB(l, t, r, b);
}

/// 整張盤的繪圖指令（[W]、[H] 為盤面十二宮區域的像素大小）
/// [layers] 隱藏的圖層不畫；[preview] 正在畫的一筆（雷射筆照雷射畫）；[laser] 雷射筆跡；[selected] 選取的筆（畫虛線框）
List<AnnoOp> annotationOps(List<Stroke> strokes, double W, double H,
    {List<AnnoLayer>? layers, Stroke? preview, List<Stroke> laser = const [], double laserAlpha = 1, int? selected}) {
  final out = <AnnoOp>[];
  for (final s in strokes) {
    if (!_hiddenIn(layers, s)) _strokeOps(s, W, H, out);
  }
  if (preview != null && preview.kind != 'laser') _strokeOps(preview, W, H, out);
  final ls = [...laser, if (preview != null && preview.kind == 'laser') preview];
  if (ls.isNotEmpty) _laserOps(ls, W, H, laserAlpha, out);
  final sel = selected != null && selected >= 0 && selected < strokes.length ? strokes[selected] : null;
  if (sel != null && !_hiddenIn(layers, sel)) {
    final tmp = <AnnoOp>[];
    _strokeOps(sel, W, H, tmp);
    final bx = opsBounds(tmp);
    if (bx != null) {
      out.add({'t': 'dash', 'x': bx.left - 4, 'y': bx.top - 4, 'w': bx.width + 8, 'h': bx.height + 8, 'color': '#f5b400'});
    }
  }
  return out;
}

// ------------------------------------------------------------ 筆跡回放（同 annotate.js）
class ReplayItem {
  const ReplayItem(this.stroke, this.startMs, this.endMs);
  final Stroke stroke;
  final int startMs, endMs;
}

class ReplayTimeline {
  const ReplayTimeline(this.items, this.staticStrokes, this.totalMs);
  final List<ReplayItem> items;
  final List<Stroke> staticStrokes;
  final int totalMs;
}

int replayDurationMs(Stroke s) {
  if (s.kind == 'text' || s.kind == 'stamp') return 220;
  if (s.du != null) return s.du!.clamp(120, 60000);
  return (s.kind == 'pen' || s.kind == 'hl') ? 450 : 350;
}

/// 計算下一筆的相對起筆時間與繪製時長（相鄰停頓夾在 0..1500ms）
({int at, int du}) nextStrokeTiming(List<Stroke> existing, String kind, int downMs, int upMs, {int? prevUpMs}) {
  final last = existing.isEmpty ? null : existing.last;
  final baseAt = last != null && last.at != null ? last.at! + (last.du ?? 0) : 0;
  final gap = prevUpMs != null
      ? (downMs - prevUpMs).clamp(0, replayMaxGapMs)
      : (last != null && last.at != null ? replayDefaultGapMs : 0);
  final at = (baseAt + gap).clamp(0, 86400000);
  final du = (kind == 'text' || kind == 'stamp') ? 0 : (upMs - downMs).clamp(0, 60000);
  return (at: at, du: du);
}

ReplayTimeline buildReplayTimeline(List<Stroke> strokes, {List<AnnoLayer>? layers, Set<int>? onlyLayers}) {
  final visible = visibleStrokes(strokes, layers ?? defaultAnnoLayers);
  final useFilter = onlyLayers != null && onlyLayers.isNotEmpty;
  final animated = <Stroke>[];
  final staticStrokes = <Stroke>[];
  for (final s in visible) {
    if (!useFilter || onlyLayers.contains(s.layer)) {
      animated.add(s);
    } else {
      staticStrokes.add(s);
    }
  }
  final items = <ReplayItem>[];
  for (var i = 0; i < animated.length; i++) {
    final s = animated[i];
    final dur = replayDurationMs(s);
    int startMs;
    if (i == 0) {
      startMs = 0;
    } else {
      final prevS = animated[i - 1];
      final prevItem = items[i - 1];
      final gap = (prevS.at != null && s.at != null)
          ? (s.at! - (prevS.at! + (prevS.du ?? replayDurationMs(prevS)))).clamp(0, replayMaxGapMs)
          : replayDefaultGapMs;
      startMs = prevItem.endMs + gap;
    }
    items.add(ReplayItem(s, startMs, startMs + dur));
  }
  return ReplayTimeline(items, staticStrokes, items.isEmpty ? 0 : items.last.endMs);
}

List<Offset> _truncatePolyline(List<Offset> pts, double p) {
  if (pts.length <= 1 || p >= 1) return pts;
  if (p <= 0) return [pts.first];
  var total = 0.0;
  final segs = <double>[];
  for (var i = 1; i < pts.length; i++) {
    final d = _len(pts[i].dx - pts[i - 1].dx, pts[i].dy - pts[i - 1].dy);
    segs.add(d);
    total += d;
  }
  if (total <= 1e-9) return pts;
  final target = total * p;
  var acc = 0.0;
  final out = <Offset>[pts.first];
  for (var i = 1; i < pts.length; i++) {
    final seg = segs[i - 1];
    if (acc + seg >= target) {
      final t = seg > 0 ? (target - acc) / seg : 0.0;
      final a = pts[i - 1], b = pts[i];
      out.add(Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t));
      break;
    }
    out.add(pts[i]);
    acc += seg;
  }
  return out;
}

void replayStrokeOps(Stroke s, double W, double H, double progress, List<AnnoOp> out) {
  final p = progress.clamp(0.0, 1.0);
  if (p <= 0) return;
  if (p >= 1) {
    _strokeOps(s, W, H, out);
    return;
  }
  double X(Offset o) => o.dx * W;
  double Y(Offset o) => o.dy * H;
  final sw = math.max(1.0, s.width * W), hl = s.kind == 'hl';
  final lw = hl ? sw * 3 : sw;
  final double alpha = hl ? 0.35 : 1;
  final a = s.points.first, b = s.points.last, c = s.hex;
  switch (s.kind) {
    case 'text':
    case 'stamp':
      final tmp = <AnnoOp>[];
      _strokeOps(s, W, H, tmp);
      for (final op in tmp) {
        final baseA = (op['alpha'] as num?)?.toDouble() ?? 1.0;
        out.add({...op, 'alpha': baseA * p});
      }
    case 'fly':
      final g = flyGeom(s, W, H);
      final cx = g.x1 + (g.x2 - g.x1) * p, cy = g.y1 + (g.y2 - g.y1) * p;
      out.add({'t': 'polyline', 'points': [[g.x1, g.y1], [cx, cy]], 'color': c, 'width': sw, 'alpha': 1});
      if (p >= 0.85) {
        final ha = ((p - 0.85) / 0.15).clamp(0.0, 1.0);
        final head = _arrowHead(g.x1, g.y1, cx, cy, math.max(8.0, sw * 4));
        if (head != null) out.add({'t': 'poly', 'points': head, 'color': c, 'alpha': ha});
        out.add({'t': 'circle', 'x': g.mx, 'y': g.my, 'r': g.r, 'color': c, 'alpha': ha});
        out.add({'t': 'text', 'x': g.mx, 'y': g.my, 'text': s.text, 'size': g.r * 1.3, 'color': '#ffffff', 'weight': 'bold', 'align': 'center', 'baseline': 'middle', 'alpha': ha});
      }
    case 'line':
    case 'arrow':
      final cur = Offset(a.dx + (b.dx - a.dx) * p, a.dy + (b.dy - a.dy) * p);
      out.add({'t': 'polyline', 'points': [[X(a), Y(a)], [X(cur), Y(cur)]], 'color': c, 'width': lw, 'alpha': alpha});
      if (s.kind == 'arrow' && p >= 0.85) {
        final ha = ((p - 0.85) / 0.15).clamp(0.0, 1.0);
        final head = _arrowHead(X(a), Y(a), X(cur), Y(cur), math.max(8.0, sw * 4));
        if (head != null) out.add({'t': 'poly', 'points': head, 'color': c, 'alpha': ha});
      }
    case 'rect':
      final cur = Offset(a.dx + (b.dx - a.dx) * p, a.dy + (b.dy - a.dy) * p);
      out.add({'t': 'strokeRect', 'x': math.min(X(a), X(cur)), 'y': math.min(Y(a), Y(cur)), 'w': (X(cur) - X(a)).abs(), 'h': (Y(cur) - Y(a)).abs(), 'color': c, 'width': lw, 'alpha': alpha});
    case 'oval':
      final cur = Offset(a.dx + (b.dx - a.dx) * p, a.dy + (b.dy - a.dy) * p);
      out.add({'t': 'strokeOval', 'cx': (X(a) + X(cur)) / 2, 'cy': (Y(a) + Y(cur)) / 2, 'rx': (X(cur) - X(a)).abs() / 2, 'ry': (Y(cur) - Y(a)).abs() / 2, 'color': c, 'width': lw, 'alpha': alpha});
    default:
      if (s.points.length == 1) {
        out.add({'t': 'circle', 'x': X(a), 'y': Y(a), 'r': math.max(0.5, (lw / 2) * p), 'color': c, 'alpha': alpha});
      } else {
        final pts = _truncatePolyline(s.points, p);
        if (pts.length >= 2) {
          out.add({'t': 'polyline', 'points': [for (final o in pts) [X(o), Y(o)]], 'color': c, 'width': lw, 'alpha': alpha});
        }
      }
  }
}

List<AnnoOp> replayOps(List<Stroke> strokes, double W, double H, int atMs,
    {List<AnnoLayer>? layers, Set<int>? onlyLayers}) {
  final tl = buildReplayTimeline(strokes, layers: layers, onlyLayers: onlyLayers);
  final out = <AnnoOp>[];
  for (final s in tl.staticStrokes) {
    _strokeOps(s, W, H, out);
  }
  for (final it in tl.items) {
    if (atMs <= it.startMs) continue;
    if (atMs >= it.endMs) {
      _strokeOps(it.stroke, W, H, out);
    } else {
      final p = (atMs - it.startMs) / (it.endMs - it.startMs);
      replayStrokeOps(it.stroke, W, H, p, out);
    }
  }
  return out;
}

Color _opColor(dynamic hex, [dynamic alpha]) {
  final c = Color(0xFF000000 | int.parse((hex as String).substring(1), radix: 16));
  final a = (alpha as num?)?.toDouble() ?? 1;
  return a >= 1 ? c : c.withValues(alpha: a.clamp(0.0, 1.0));
}

/// 畫筆跡（[preview] 為正在畫的那一筆）
class AnnotationPainter extends CustomPainter {
  AnnotationPainter(this.strokes,
      {this.preview,
      this.layers,
      this.selected,
      this.laser = const [],
      this.laserAlpha = 1,
      this.replaying = false,
      this.replayMs = 0,
      this.replayOnlyLayers});
  final List<Stroke> strokes;
  final Stroke? preview;
  final List<AnnoLayer>? layers;
  final int? selected;
  final List<Stroke> laser;
  final double laserAlpha;
  final bool replaying;
  final int replayMs;
  final Set<int>? replayOnlyLayers;

  @override
  void paint(Canvas canvas, Size size) {
    paintOps(
      canvas,
      replaying
          ? replayOps(strokes, size.width, size.height, replayMs,
              layers: layers, onlyLayers: replayOnlyLayers)
          : annotationOps(strokes, size.width, size.height,
              layers: layers,
              preview: preview,
              laser: laser,
              laserAlpha: laserAlpha,
              selected: selected),
    );
  }

  static void paintOps(Canvas canvas, List<AnnoOp> ops) {
    double n(AnnoOp o, String k) => (o[k] as num).toDouble();
    Path poly(List pts) {
      final path = Path()..moveTo((pts[0][0] as num).toDouble(), (pts[0][1] as num).toDouble());
      for (final p in pts.skip(1)) {
        path.lineTo((p[0] as num).toDouble(), (p[1] as num).toDouble());
      }
      return path;
    }

    Paint stroke(AnnoOp o) => Paint()
      ..color = _opColor(o['color'], o['alpha'])
      ..strokeWidth = n(o, 'width')
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Paint fill(AnnoOp o) => Paint()..color = _opColor(o['color'], o['alpha']);

    for (final o in ops) {
      switch (o['t']) {
        case 'polyline':
          final pts = o['points'] as List;
          if (pts.length >= 2) canvas.drawPath(poly(pts), stroke(o));
        case 'poly':
          canvas.drawPath(poly(o['points'] as List)..close(), fill(o));
        case 'circle':
          canvas.drawCircle(Offset(n(o, 'x'), n(o, 'y')), n(o, 'r'), fill(o));
        case 'ring':
          canvas.drawCircle(Offset(n(o, 'x'), n(o, 'y')), n(o, 'r'), stroke(o));
        case 'strokeRect':
          canvas.drawRect(Rect.fromLTWH(n(o, 'x'), n(o, 'y'), n(o, 'w'), n(o, 'h')), stroke(o));
        case 'strokeOval':
          canvas.drawOval(
              Rect.fromCenter(center: Offset(n(o, 'cx'), n(o, 'cy')), width: n(o, 'rx') * 2, height: n(o, 'ry') * 2),
              stroke(o));
        case 'rect':
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromLTWH(n(o, 'x'), n(o, 'y'), n(o, 'w'), n(o, 'h')), const Radius.circular(3)),
              fill(o));
        case 'text':
          final tp = TextPainter(
            text: TextSpan(
                text: o['text'] as String,
                style: TextStyle(fontSize: n(o, 'size'), color: _opColor(o['color'], o['alpha']), fontWeight: FontWeight.w700, height: 1.2)),
            textDirection: TextDirection.ltr,
          )..layout();
          final x = o['align'] == 'center' ? n(o, 'x') - tp.width / 2 : n(o, 'x');
          final y = o['baseline'] == 'middle' ? n(o, 'y') - tp.height / 2 : n(o, 'y');
          tp.paint(canvas, Offset(x, y));
        case 'dash':
          final r = Rect.fromLTWH(n(o, 'x'), n(o, 'y'), n(o, 'w'), n(o, 'h'));
          final p = Paint()
            ..color = _opColor(o['color'])
            ..strokeWidth = 1.5;
          void dashed(Offset a, Offset b) {
            final d = b - a, len = d.distance;
            if (len == 0) return;
            final u = d / len;
            for (var s = 0.0; s < len; s += 9) {
              canvas.drawLine(a + u * s, a + u * math.min(len, s + 5), p);
            }
          }
          dashed(r.topLeft, r.topRight);
          dashed(r.topRight, r.bottomRight);
          dashed(r.bottomRight, r.bottomLeft);
          dashed(r.bottomLeft, r.topLeft);
      }
    }
  }

  @override
  bool shouldRepaint(AnnotationPainter old) => true;
}

/// 畫筆狀態：筆跡與圖層、復原／重做、目前工具與樣式、選取、雷射筆、是否在畫、是否顯示
class AnnotationController extends ChangeNotifier {
  List<Stroke> strokes = const [];
  List<AnnoLayer> layers = defaultAnnoLayers;

  /// 新筆跡畫在哪一層
  int active = 0;
  final _undo = <AnnoDoc>[], _redo = <AnnoDoc>[];
  String tool = 'pen';
  int color = annotationColors.first;
  double width = annotationWidths[1].$2;

  /// 文字與印章字級、文字底色
  double textSize = 0.035;
  bool textBg = true;

  /// 印章（# 自動序號）與飛化箭頭的四化
  String stamp = '#';
  String flyHua = '祿';

  /// 只用觸控筆（與滑鼠）畫，手指拿來捲動與縮放
  bool stylusOnly = false;
  bool editing = false, visible = true;
  Stroke? preview;

  /// 選取的筆（選取工具）與拖曳中的位移
  int? selected;
  (int, Offset)? moving;

  /// 雷射筆跡（不存檔）與放開後經過的毫秒（由筆跡層的計時器累加；null＝還在畫，不淡出）
  List<Stroke> laser = const [];
  int? laserMs;

  /// 筆跡或圖層改變時（存檔用）
  void Function(AnnoDoc)? onChanged;

  /// 切換「只用觸控筆」時（存設定用）
  void Function(bool)? onStylusOnlyChanged;

  /// 講解錄音進行中：回報時間軸事件（stroke_start / stroke_end / erase / undo / layer_toggle / laser）
  void Function(String type, Map<String, dynamic> payload)? onRecordEvent;

  int _recStrokeSeq = 0;
  String? _activeRecStrokeId;

  String beginRecordStroke() {
    _recStrokeSeq++;
    final id = 'st_$_recStrokeSeq';
    _activeRecStrokeId = id;
    onRecordEvent?.call('stroke_start', {'strokeId': id});
    return id;
  }

  // ---------------------------------------------------------- 錄音回放外部影格（不改動實際筆跡）
  bool _externalActive = false;
  List<Stroke> _externalStrokes = const [];
  List<AnnoLayer> _externalLayers = defaultAnnoLayers;
  Stroke? _externalLaser;
  double _externalLaserAlpha = 0;

  bool get externalActive => _externalActive;

  void setExternalFrame({
    required List<Stroke> strokes,
    required List<AnnoLayer> layers,
    Stroke? laser,
    double laserAlpha = 0,
  }) {
    _externalStrokes = strokes;
    _externalLayers = layers;
    _externalLaser = laser;
    _externalLaserAlpha = laserAlpha;
    _externalActive = true;
    notifyListeners();
  }

  void clearExternalFrame() {
    if (!_externalActive) return;
    _externalActive = false;
    _externalStrokes = const [];
    _externalLayers = defaultAnnoLayers;
    _externalLaser = null;
    _externalLaserAlpha = 0;
    notifyListeners();
  }

  // ---------------------------------------------------------- 筆跡回放
  bool replaying = false, replayPlaying = false;
  int replayMs = 0, replayTotalMs = 0;
  double replaySpeed = 1.0;
  Set<int>? replayOnlyLayers;
  ReplayTimeline? _replayTimeline;

  ReplayTimeline get replayTimeline => _replayTimeline ?? const ReplayTimeline([], [], 0);
  int get replayCount => replayTimeline.items.length;
  int get replayIndex {
    if (!replaying) return 0;
    var count = 0;
    for (final it in replayTimeline.items) {
      if (replayMs > it.startMs) count++;
    }
    return count;
  }

  bool get canReplay => visibleStrokes(strokes, layers).isNotEmpty;

  void _clearReplayFields() {
    replaying = false;
    replayPlaying = false;
    replayMs = 0;
    replayTotalMs = 0;
    replayOnlyLayers = null;
    _replayTimeline = null;
  }

  void startReplay({Set<int>? onlyLayers}) {
    final tl = buildReplayTimeline(strokes, layers: layers, onlyLayers: onlyLayers);
    if (tl.items.isEmpty) {
      stopReplay();
      return;
    }
    editing = false;
    visible = true;
    selected = null;
    moving = null;
    preview = null;
    laser = const [];
    laserMs = null;
    replaying = true;
    replayPlaying = true;
    replayMs = 0;
    replayTotalMs = tl.totalMs;
    replayOnlyLayers = onlyLayers;
    _replayTimeline = tl;
    notifyListeners();
  }

  void toggleReplayPlay() {
    if (!replaying) return;
    if (!replayPlaying && replayMs >= replayTotalMs) replayMs = 0;
    replayPlaying = !replayPlaying;
    notifyListeners();
  }

  void restartReplay() {
    if (!replaying) return;
    replayMs = 0;
    replayPlaying = true;
    notifyListeners();
  }

  void seekReplay(int ms) {
    if (!replaying) return;
    replayMs = ms.clamp(0, replayTotalMs);
    notifyListeners();
  }

  void stepReplay(int delta) {
    final items = replayTimeline.items;
    if (!replaying || items.isEmpty) return;
    replayPlaying = false;
    if (delta > 0) {
      final hit = items.where((it) => it.endMs > replayMs).firstOrNull;
      replayMs = hit?.endMs ?? replayTotalMs;
    } else if (delta < 0) {
      final hit = items.where((it) => it.endMs < replayMs).lastOrNull;
      replayMs = hit?.endMs ?? 0;
    }
    notifyListeners();
  }

  void setReplaySpeed(double s) {
    replaySpeed = s;
    notifyListeners();
  }

  void stopReplay() {
    if (!replaying) return;
    _clearReplayFields();
    notifyListeners();
  }

  void tickReplay(int dtMs) {
    if (!replaying || !replayPlaying) return;
    final adv = math.max(1, (dtMs * replaySpeed).round());
    replayMs = (replayMs + adv).clamp(0, replayTotalMs);
    if (replayMs >= replayTotalMs) replayPlaying = false;
    notifyListeners();
  }

  AnnoDoc get doc => AnnoDoc(strokes, layers);

  /// 換盤時載入，不通知（由畫面重建時一併畫出）
  void loadSilently(List<Stroke> s, [List<AnnoLayer> l = defaultAnnoLayers]) {
    strokes = List.of(s);
    layers = List.of(l.isEmpty ? defaultAnnoLayers : l);
    active = 0;
    _undo.clear();
    _redo.clear();
    preview = null;
    selected = null;
    moving = null;
    laser = const [];
    laserMs = null;
    limitHit = false;
    _clearReplayFields();
    _externalActive = false;
    _externalStrokes = const [];
    _externalLayers = defaultAnnoLayers;
    _externalLaser = null;
    _externalLaserAlpha = 0;
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// 上一筆因筆數或總點數上限沒加上（工具列顯示提示；之後有任何變動就清掉）
  bool limitHit = false;

  Stroke? get selectedStroke => selected != null && selected! < strokes.length ? strokes[selected!] : null;

  void _fix() {
    if (active >= layers.length) active = layers.length - 1;
    if (active < 0) active = 0;
    if (selected != null && (selected! >= strokes.length || _hiddenIn(layers, strokes[selected!]))) selected = null;
  }

  void _commit(List<Stroke> next, [List<AnnoLayer>? nextLayers]) {
    _undo.add(doc);
    _redo.clear();
    strokes = next;
    layers = nextLayers ?? layers;
    preview = null;
    moving = null;
    limitHit = false;
    _clearReplayFields();
    _fix();
    notifyListeners();
    onChanged?.call(doc);
  }

  void _restore(AnnoDoc d) {
    strokes = d.strokes;
    layers = d.layers;
    selected = null;
    moving = null;
    limitHit = false;
    _clearReplayFields();
    _fix();
    notifyListeners();
    onChanged?.call(doc);
  }

  /// 加一筆：畫在目前圖層（該層隱藏時一併顯示）；筆與螢光筆先抽稀；超過上限不加
  void add(Stroke s) {
    final f = finishStroke(s);
    if (!canAddStroke(strokes, f)) {
      limitHit = true;
      preview = null;
      notifyListeners();
      return;
    }
    final unhide = f.layer < layers.length && layers[f.layer].hidden;
    _commit([...strokes, f], unhide ? setAnnoLayerHidden(doc, f.layer, false).layers : null);
    final sid = _activeRecStrokeId ?? 'st_${++_recStrokeSeq}';
    _activeRecStrokeId = null;
    onRecordEvent?.call('stroke_end', {'strokeId': sid, 'stroke': f.toJson()});
  }

  void removeAt(int i) {
    if (selected == i) selected = null;
    if (selected != null && selected! > i) selected = selected! - 1;
    _commit([...strokes]..removeAt(i));
    onRecordEvent?.call('erase', {'index': i});
  }

  void clear() {
    if (strokes.isEmpty) return;
    selected = null;
    _commit(const []);
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(doc);
    _restore(_undo.removeLast());
    onRecordEvent?.call('undo', const {});
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(doc);
    _restore(_redo.removeLast());
  }

  /// 切換工具與樣式；選取工具有選到筆時，顏色、粗細、字級、底色會套到那一筆
  void set(
      {String? tool,
      int? color,
      double? width,
      bool? editing,
      bool? visible,
      double? textSize,
      bool? textBg,
      String? stamp}) {
    final sel = this.tool == 'select' && (tool == null || tool == 'select') ? selectedStroke : null;
    if (tool != null && tool != this.tool) {
      selected = null;
      moving = null;
    }
    this.tool = tool ?? this.tool;
    this.color = color ?? this.color;
    this.width = width ?? this.width;
    this.textSize = textSize ?? this.textSize;
    this.textBg = textBg ?? this.textBg;
    this.stamp = stamp ?? this.stamp;
    this.editing = editing ?? this.editing;
    this.visible = visible ?? this.visible;
    if (this.editing) {
      this.visible = true;
      _clearReplayFields();
    }
    if (!this.editing) {
      selected = null;
      moving = null;
      laser = const [];
      laserMs = null;
    }
    preview = null;
    if (sel != null && selected != null) {
      var n = sel;
      if (color != null && sel.kind != 'fly') n = n.copyWith(color: color);
      if (width != null && sel.kind != 'text' && sel.kind != 'stamp') n = n.copyWith(width: width);
      if (textSize != null && (sel.kind == 'text' || sel.kind == 'stamp')) n = n.copyWith(size: textSize);
      if (textBg != null && sel.kind == 'text') n = n.copyWith(bg: textBg);
      if (!identical(n, sel)) {
        _replaceSelected(n);
        return;
      }
    }
    notifyListeners();
  }

  void _replaceSelected(Stroke n) {
    final i = selected;
    if (i == null || i >= strokes.length) return;
    _commit([...strokes]..[i] = n);
  }

  /// 飛化箭頭的四化；選取到飛化箭頭時直接改那一筆
  void setFlyHua(String h) {
    flyHua = h;
    final s = selectedStroke;
    if (tool == 'select' && s != null && s.kind == 'fly') {
      _replaceSelected(s.copyWith(text: h, color: annotationHuaColors[h]));
      return;
    }
    notifyListeners();
  }

  void select(int? i) {
    selected = i != null && i >= 0 && i < strokes.length ? i : null;
    moving = null;
    notifyListeners();
  }

  void setMoving(Offset d) {
    if (selected == null) return;
    moving = (selected!, d);
    notifyListeners();
  }

  /// 放開時把拖曳的位移存成一步（可復原）
  void commitMove() {
    final m = moving;
    moving = null;
    if (m == null || m.$1 >= strokes.length || (m.$2.dx == 0 && m.$2.dy == 0)) {
      notifyListeners();
      return;
    }
    _replaceSelected(translateStroke(strokes[m.$1], m.$2.dx, m.$2.dy));
  }

  void deleteSelected() {
    final i = selected;
    if (i == null || i >= strokes.length) return;
    selected = null;
    _commit([...strokes]..removeAt(i));
    onRecordEvent?.call('erase', {'index': i});
  }

  void setSelectedText(String t) {
    final s = selectedStroke;
    final v = t.trim();
    if (s == null || s.kind != 'text' || v.isEmpty) return;
    _replaceSelected(s.copyWith(text: v.length > maxTextLength ? v.substring(0, maxTextLength) : v));
  }

  /// 把選取的筆移到目前圖層
  void moveSelectedToActive() {
    final s = selectedStroke;
    if (s == null || s.layer == active) return;
    _replaceSelected(s.copyWith(layer: active));
  }

  // ---------------------------------------------------------- 圖層
  /// 切換目前圖層（隱藏中的層一併顯示）
  void setActive(int i) {
    if (i < 0 || i >= layers.length) return;
    active = i;
    if (layers[i].hidden) {
      _commit(strokes, setAnnoLayerHidden(doc, i, false).layers);
      return;
    }
    notifyListeners();
  }

  void addLayer(String name) {
    if (layers.length >= maxLayers) return;
    final d = addAnnoLayer(doc, name);
    active = d.layers.length - 1;
    _commit(d.strokes, d.layers);
  }

  void renameLayer(int i, String name) {
    final d = renameAnnoLayer(doc, i, name);
    if (!identical(d, doc)) _commit(d.strokes, d.layers);
  }

  /// 一次設定哪些圖層隱藏（講解步驟切換時用）；超出現有層數的索引略過，沒變就不存檔
  void setHiddenLayers(Set<int> hidden) {
    final next = [for (var k = 0; k < layers.length; k++) AnnoLayer(layers[k].name, hidden.contains(k))];
    var same = true;
    for (var k = 0; k < layers.length; k++) {
      if (next[k] != layers[k]) same = false;
    }
    if (same) return;
    if (layers[active].hidden != next[active].hidden && next[active].hidden) {
      final shown = [for (var k = 0; k < next.length; k++) if (!next[k].hidden) k];
      if (shown.isNotEmpty) active = shown.first;
    }
    _commit(strokes, next);
  }

  void toggleLayer(int i) {
    if (i < 0 || i >= layers.length) return;
    final d = setAnnoLayerHidden(doc, i, !layers[i].hidden);
    _commit(d.strokes, d.layers);
    onRecordEvent?.call('layer_toggle', {'layer': i, 'hidden': d.layers[i].hidden});
  }

  void deleteLayer(int i) {
    if (layers.length <= 1 || i < 0 || i >= layers.length) return;
    final d = deleteAnnoLayer(doc, i);
    if (active > i) active--;
    selected = null;
    _commit(d.strokes, d.layers);
  }

  // ---------------------------------------------------------- 雷射筆
  /// 開始畫新的雷射筆：先前的雷射筆跡停止淡出，跟新的一起留著
  void laserBegin() {
    laserMs = null;
  }

  void addLaser(Stroke s) {
    laser = [...laser, s];
    laserMs = 0;
    preview = null;
    notifyListeners();
    onRecordEvent?.call('laser', {'stroke': s.toJson()});
  }

  double get laserAlphaNow => laserMs == null ? 1 : laserAlpha(laserMs!);

  /// 淡出計時（[ms] 為這次經過的毫秒）：淡完就清掉
  void tickLaser(int ms) {
    if (laser.isEmpty || laserMs == null) return;
    laserMs = laserMs! + ms;
    if (laserAlphaNow <= 0) {
      laser = const [];
      laserMs = null;
    }
    notifyListeners();
  }

  void setStylusOnly(bool v) {
    stylusOnly = v;
    notifyListeners();
    onStylusOnlyChanged?.call(v);
  }

  /// 分享截圖前：清掉選取框與雷射筆
  void clearTransient() {
    selected = null;
    moving = null;
    laser = const [];
    laserMs = null;
    preview = null;
    notifyListeners();
  }

  void setPreview(Stroke? s) {
    preview = s;
    notifyListeners();
  }
}

/// 文字輸入（[initial] 為修改時的原文）
typedef AskAnnotationText = Future<String?> Function([String initial]);

/// 觸控筆模式時可以畫的裝置（滑鼠也算，桌機才能畫）
const _penKinds = {PointerDeviceKind.stylus, PointerDeviceKind.invertedStylus, PointerDeviceKind.mouse};

/// 疊在盤面十二宮區域上的筆跡層；畫筆模式時接手觸控（用原始指標事件，並先搶下手勢，不讓盤面捲動或縮放）
class AnnotationLayer extends StatefulWidget {
  const AnnotationLayer({super.key, required this.controller, this.askText});
  final AnnotationController controller;
  final AskAnnotationText? askText;

  @override
  State<AnnotationLayer> createState() => _AnnotationLayerState();
}

class _AnnotationLayerState extends State<AnnotationLayer> {
  Offset? _start;
  final _pts = <Offset>[];
  bool _moved = false, _dragSel = false;
  int? _pointer, _downMs, _lastUpMs;
  Timer? _laserTimer, _replayTimer;

  AnnotationController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_onController);
  }

  @override
  void dispose() {
    c.removeListener(_onController);
    _laserTimer?.cancel();
    _replayTimer?.cancel();
    super.dispose();
  }

  void _onController() {
    if (c.replaying && c.replayPlaying) {
      _replayTimer ??= Timer.periodic(const Duration(milliseconds: 25), (_) {
        if (!c.replaying || !c.replayPlaying) {
          _replayTimer?.cancel();
          _replayTimer = null;
          return;
        }
        c.tickReplay(25);
      });
    } else if (_replayTimer != null) {
      _replayTimer?.cancel();
      _replayTimer = null;
    }
  }

  void _ensureLaserTimer() {
    _laserTimer ??= Timer.periodic(const Duration(milliseconds: 40), (_) {
      c.tickLaser(40);
      if (c.laser.isEmpty) {
        _laserTimer?.cancel();
        _laserTimer = null;
      }
    });
  }

  Stroke _timed(String kind, int color, double width, List<Offset> pts,
      [String text = '', int layer = 0, double? size, bool bg = false]) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final t = nextStrokeTiming(c.strokes, kind, _downMs ?? now, now, prevUpMs: _lastUpMs);
    _lastUpMs = now;
    return Stroke(kind, color, width, pts, text, layer, size, bg, t.at, t.du);
  }

  Stroke _make(Offset a, Offset b, {bool timed = false}) {
    final pts = c.tool == 'pen' || c.tool == 'hl' ? List.of(_pts) : [a, b];
    return timed ? _timed(c.tool, c.color, c.width, pts, '', c.active) : Stroke(c.tool, c.color, c.width, pts, '', c.active);
  }

  Stroke _flyPreview(Offset a, Offset p) {
    final ca = palaceCell(a)!;
    final cb = palaceCell(p);
    return Stroke('fly', annotationHuaColors[c.flyHua]!, c.width, [cellCenter(ca), cb != null ? cellCenter(cb) : p],
        c.flyHua, c.active);
  }

  bool _skip(PointerEvent e) => c.stylusOnly && !_penKinds.contains(e.kind);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        if (c.externalActive) {
          return LayoutBuilder(builder: (context, box) {
            final size = Size(box.maxWidth, box.maxHeight);
            return IgnorePointer(
              child: CustomPaint(
                size: size,
                painter: AnnotationPainter(
                  c._externalStrokes,
                  layers: c._externalLayers,
                  laser: c._externalLaser != null ? [c._externalLaser!] : const [],
                  laserAlpha: c._externalLaserAlpha,
                ),
              ),
            );
          });
        }
        if (!c.visible && !c.editing) return const SizedBox.shrink();
        return LayoutBuilder(builder: (context, box) {
          final size = Size(box.maxWidth, box.maxHeight);
          final aspect = size.height / size.width;
          Offset norm(Offset p) => Offset(p.dx / size.width, p.dy / size.height);
          var draw = c.strokes;
          final m = c.moving;
          if (m != null && m.$1 < draw.length) {
            draw = [...draw]..[m.$1] = translateStroke(draw[m.$1], m.$2.dx, m.$2.dy);
          }
          final paint = CustomPaint(
            size: size,
            painter: AnnotationPainter(draw,
                preview: c.preview,
                layers: c.layers,
                selected: c.editing ? c.selected : null,
                laser: c.laser,
                laserAlpha: c.laserAlphaNow,
                replaying: c.replaying,
                replayMs: c.replayMs,
                replayOnlyLayers: c.replayOnlyLayers),
          );
          if (!c.editing) return IgnorePointer(child: paint);
          void erase(Offset p) {
            final i = hitStroke(c.strokes, p, aspect, layers: c.layers);
            if (i != null) c.removeAt(i);
          }

          final listener = Listener(
            key: const ValueKey('annotation-input'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (_skip(e) || _pointer != null) return;
              final a = norm(e.localPosition);
              if (c.tool == 'fly' && palaceCell(a) == null) return; // 飛化要從宮位開始拉
              _pointer = e.pointer;
              _start = a;
              _downMs = DateTime.now().millisecondsSinceEpoch;
              _pts
                ..clear()
                ..add(a);
              _moved = false;
              _dragSel = false;
              if (c.tool == 'select') {
                final i = hitStroke(c.strokes, a, aspect, layers: c.layers);
                c.select(i);
                _dragSel = i != null && c.strokes[i].kind != 'fly';
              } else if (c.tool == 'laser') {
                c.laserBegin();
              } else if (c.tool == 'pen' || c.tool == 'hl' || c.tool == 'line' || c.tool == 'arrow' || c.tool == 'fly' || c.tool == 'rect' || c.tool == 'oval') {
                c.beginRecordStroke();
              }
            },
            onPointerMove: (e) {
              if (e.pointer != _pointer || _start == null) return;
              final p = norm(e.localPosition);
              if ((p - _start!).distance > 0.005) _moved = true;
              switch (c.tool) {
                case 'erase':
                  erase(p);
                case 'text':
                case 'stamp':
                  break;
                case 'select':
                  if (_dragSel) c.setMoving(p - _start!);
                case 'fly':
                  c.setPreview(_flyPreview(_start!, p));
                case 'laser':
                  if (_pts.length < maxPoints) _pts.add(p);
                  c.setPreview(Stroke('laser', c.color, c.width, List.of(_pts)));
                default:
                  if (_pts.length < maxPoints) _pts.add(p);
                  c.setPreview(_make(_start!, p));
              }
            },
            onPointerUp: (e) async {
              if (e.pointer != _pointer) return;
              _pointer = null;
              final a = _start;
              _start = null;
              if (a == null) return;
              final p = norm(e.localPosition);
              switch (c.tool) {
                case 'erase':
                  erase(p);
                case 'select':
                  if (_dragSel && _moved) {
                    c.setMoving(p - a);
                    c.commitMove();
                  } else if (c.moving != null) {
                    c.select(c.selected);
                  }
                  _dragSel = false;
                case 'text':
                  final t = (await widget.askText?.call())?.trim() ?? '';
                  if (t.isNotEmpty) {
                    c.add(_timed('text', c.color, c.width, [a],
                        t.length > maxTextLength ? t.substring(0, maxTextLength) : t, c.active, c.textSize, c.textBg));
                  }
                case 'stamp':
                  final t = c.stamp == '#' ? nextStampNumber(c.strokes, c.active) : c.stamp;
                  c.add(_timed('stamp', annotationHuaColors[t] ?? c.color, c.width, [a], t, c.active, c.textSize));
                case 'fly':
                  final snap = snapFly(a, p);
                  if (snap == null) {
                    c.setPreview(null);
                  } else {
                    c.add(_timed('fly', annotationHuaColors[c.flyHua]!, c.width, snap, c.flyHua, c.active));
                  }
                case 'laser':
                  if (_pts.length < maxPoints) _pts.add(p);
                  c.addLaser(Stroke('laser', c.color, c.width, List.of(_pts)));
                  _ensureLaserTimer();
                case 'pen':
                case 'hl':
                  // 和 PWA 一樣補上放開時的位置，避免少畫最後一小段
                  if (_pts.length < maxPoints) _pts.add(p);
                  c.add(_make(a, p, timed: true));
                default:
                  if (!_moved) {
                    c.setPreview(null);
                  } else {
                    c.add(_make(a, p, timed: true));
                  }
              }
            },
            onPointerCancel: (e) {
              if (e.pointer != _pointer) return;
              _pointer = null;
              _start = null;
              _dragSel = false;
              if (c.moving != null) c.select(c.selected);
              c.setPreview(null);
            },
            child: paint,
          );
          // 先搶下畫筆用的指標，盤面縮放與頁面捲動就不會跟著動；只用觸控筆時手指不搶，照常捲動、縮放
          return RawGestureDetector(
            gestures: {
              EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                () => EagerGestureRecognizer(supportedDevices: c.stylusOnly ? _penKinds : null),
                (_) {},
              ),
            },
            child: listener,
          );
        });
      },
    );
  }
}

/// 畫筆工具列：工具、各工具選項、顏色、粗細、復原／重做／清除、完成、圖層、只用觸控筆
class AnnotationToolbar extends StatelessWidget {
  const AnnotationToolbar({super.key, required this.controller, this.hint, this.askText});
  final AnnotationController controller;
  final String? hint;
  final AskAnnotationText? askText;

  static Widget _chip(String key, String label, bool on, VoidCallback onTap, {Color? color}) => ChoiceChip(
        key: ValueKey(key),
        label: Text(label,
            style: TextStyle(fontSize: 12, color: color, fontWeight: color != null ? FontWeight.w700 : null)),
        selected: on,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => onTap(),
      );

  static const _note = TextStyle(fontSize: 11, color: Color(0xFF8A8378));

  Future<String?> _askName(BuildContext context, String title, String initial) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          key: const ValueKey('anno-layer-name'),
          controller: ctrl,
          autofocus: true,
          maxLength: maxLayerName,
          decoration: const InputDecoration(hintText: '例如：大限、流年'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              key: const ValueKey('anno-layer-name-ok'),
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('確定')),
        ],
      ),
    );
  }

  List<Widget> _options(BuildContext context, AnnotationController c) {
    final sel = c.tool == 'select' ? c.selectedStroke : null;
    final kind = sel?.kind ?? c.tool;
    final out = <Widget>[];
    void sizes(double? cur) {
      out.add(const Text('字級', style: _note));
      for (final (label, v) in annotationTextSizes) {
        out.add(_chip('anno-size-$label', label, cur == v, () => c.set(textSize: v)));
      }
    }

    switch (kind) {
      case 'fly':
        for (final h in annotationHua) {
          out.add(_chip('anno-hua-$h', h, (sel?.text ?? c.flyHua) == h, () => c.setFlyHua(h),
              color: Color(annotationHuaColors[h]!)));
        }
        if (sel == null) out.add(const Text('從一宮拖到另一宮；點同一宮是自化', style: _note));
      case 'stamp':
        if (sel == null) {
          for (final (v, label) in annotationStamps) {
            out.add(_chip('anno-stamp-$v', label, c.stamp == v, () => c.set(stamp: v),
                color: annotationHuaColors[v] != null ? Color(annotationHuaColors[v]!) : null));
          }
        }
        sizes(sel != null ? fontRatio(sel) : c.textSize);
      case 'text':
        sizes(sel != null ? sel.size : c.textSize);
        out.add(FilterChip(
          key: const ValueKey('anno-bg'),
          label: const Text('底色', style: TextStyle(fontSize: 12)),
          selected: sel?.bg ?? c.textBg,
          visualDensity: VisualDensity.compact,
          onSelected: (v) => c.set(textBg: v),
        ));
        if (sel != null) {
          out.add(TextButton.icon(
            key: const ValueKey('anno-sel-text'),
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('改文字'),
            onPressed: () async {
              final t = await askText?.call(sel.text);
              if (t != null) c.setSelectedText(t);
            },
          ));
        }
      case 'laser':
        out.add(const Text('放開後約 2 秒自動消失，不會存檔', style: _note));
      case 'select':
        out.add(const Text('點一下筆跡選取，拖曳可移動（飛化箭頭固定在宮位）', style: _note));
    }
    if (sel != null) {
      if (sel.layer != c.active && c.active < c.layers.length) {
        out.add(TextButton(
          key: const ValueKey('anno-sel-move-layer'),
          onPressed: c.moveSelectedToActive,
          child: Text('移到「${c.layers[c.active].name}」'),
        ));
      }
      out.add(TextButton.icon(
        key: const ValueKey('anno-sel-delete'),
        icon: const Icon(Icons.delete_outline, size: 16),
        label: const Text('刪除'),
        onPressed: c.deleteSelected,
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final sel = c.tool == 'select' ? c.selectedStroke : null;
        final options = _options(context, c);
        final curColor = sel?.color ?? c.color, curWidth = sel?.width ?? c.width;
        return Container(
          key: const ValueKey('annotation-toolbar'),
          margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final e in annotationTools.entries) _chip('anno-tool-${e.key}', e.value, c.tool == e.key, () => c.set(tool: e.key)),
            ]),
            if (options.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(
                  key: const ValueKey('anno-options'),
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: options),
            ],
            const SizedBox(height: 4),
            Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final col in annotationColors)
                InkWell(
                  key: ValueKey('anno-color-${col.toRadixString(16)}'),
                  onTap: () => c.set(color: col),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Color(col),
                      shape: BoxShape.circle,
                      border: Border.all(color: curColor == col ? Colors.amber : Colors.white, width: curColor == col ? 3 : 1),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              for (final (label, w) in annotationWidths)
                _chip('anno-width-$label', label, curWidth == w, () => c.set(width: w)),
              IconButton(
                  key: const ValueKey('anno-undo'),
                  tooltip: '復原',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.undo, size: 20),
                  onPressed: c.canUndo ? c.undo : null),
              IconButton(
                  key: const ValueKey('anno-redo'),
                  tooltip: '重做',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.redo, size: 20),
                  onPressed: c.canRedo ? c.redo : null),
              IconButton(
                  key: const ValueKey('anno-replay'),
                  tooltip: '回放筆跡',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.play_circle_outline, size: 20),
                  onPressed: c.canReplay ? () => c.startReplay() : null),
              IconButton(
                  key: const ValueKey('anno-clear'),
                  tooltip: '全部清除',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                  onPressed: c.strokes.isEmpty
                      ? null
                      : () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('清除這張盤的全部筆跡？'),
                              content: const Text('所有圖層的筆跡都會清除，仍可按「復原」找回。'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
                                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('清除')),
                              ],
                            ),
                          );
                          if (ok == true) c.clear();
                        }),
              FilledButton.tonal(
                key: const ValueKey('anno-done'),
                onPressed: () => c.set(editing: false),
                child: const Text('完成'),
              ),
            ]),
            const SizedBox(height: 2),
            Wrap(
                key: const ValueKey('anno-layers'),
                spacing: 2,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('圖層', style: _note),
                  for (var i = 0; i < c.layers.length; i++) ...[
                    _chip('anno-layer-$i', c.layers[i].name, c.active == i, () => c.setActive(i)),
                    IconButton(
                      key: ValueKey('anno-layer-eye-$i'),
                      tooltip: c.layers[i].hidden ? '顯示「${c.layers[i].name}」' : '隱藏「${c.layers[i].name}」',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(c.layers[i].hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                      onPressed: () => c.toggleLayer(i),
                    ),
                  ],
                  if (c.layers.length < maxLayers)
                    IconButton(
                      key: const ValueKey('anno-layer-add'),
                      tooltip: '新增圖層',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add, size: 18),
                      onPressed: () async {
                        final n = await _askName(context, '新增圖層', suggestLayerName(c.layers));
                        if (n != null) c.addLayer(n);
                      },
                    ),
                  IconButton(
                    key: const ValueKey('anno-layer-rename'),
                    tooltip: '目前圖層改名',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.drive_file_rename_outline, size: 18),
                    onPressed: () async {
                      final i = c.active;
                      final n = await _askName(context, '圖層改名', c.layers[i].name);
                      if (n != null) c.renameLayer(i, n);
                    },
                  ),
                  if (c.layers.length > 1)
                    IconButton(
                      key: const ValueKey('anno-layer-delete'),
                      tooltip: '刪除目前圖層',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.layers_clear_outlined, size: 18),
                      onPressed: () async {
                        final i = c.active;
                        final count = c.strokes.where((s) => s.layer == i).length;
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('刪除圖層「${c.layers[i].name}」？'),
                            content: Text('這一層的 $count 筆筆跡會一起刪除，仍可按「復原」找回。'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
                              FilledButton(
                                  key: const ValueKey('anno-layer-delete-ok'),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('刪除')),
                            ],
                          ),
                        );
                        if (ok == true) c.deleteLayer(i);
                      },
                    ),
                  const SizedBox(width: 6),
                  FilterChip(
                    key: const ValueKey('anno-stylus'),
                    label: const Text('只用觸控筆畫', style: TextStyle(fontSize: 12)),
                    tooltip: '開啟後手指拿來捲動與縮放，只有觸控筆（或滑鼠）會畫線',
                    selected: c.stylusOnly,
                    visualDensity: VisualDensity.compact,
                    onSelected: c.setStylusOnly,
                  ),
                ]),
            if (c.limitHit)
              Padding(
                key: const ValueKey('anno-limit-hint'),
                padding: const EdgeInsets.only(top: 2),
                child: Text('已達筆跡上限（每張盤 $maxStrokes 筆、${_thousands(maxTotalPoints)} 點），請擦掉部分筆跡再畫',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFFB3121B))),
              ),
            if (hint != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(hint!, style: _note),
              ),
          ]),
        );
      },
    );
  }
}

String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// 筆跡回放控制列（唯讀播放／暫停、重播、單步、進度條、倍速、結束）
class AnnotationReplayBar extends StatelessWidget {
  const AnnotationReplayBar({super.key, required this.controller});
  final AnnotationController controller;

  static String _fmtMs(int ms) {
    final s = (ms / 1000).toStringAsFixed(1);
    return '${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final total = c.replayTotalMs;
        final pos = c.replayMs.clamp(0, total);
        return Container(
          key: const ValueKey('anno-replay-bar'),
          margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(
              spacing: 4,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  key: const ValueKey('anno-replay-play'),
                  tooltip: c.replayPlaying ? '暫停' : '播放',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(c.replayPlaying ? Icons.pause : Icons.play_arrow, size: 20),
                  onPressed: c.toggleReplayPlay,
                ),
                IconButton(
                  key: const ValueKey('anno-replay-restart'),
                  tooltip: '從頭重播',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.replay, size: 19),
                  onPressed: c.restartReplay,
                ),
                IconButton(
                  key: const ValueKey('anno-replay-prev'),
                  tooltip: '上一筆',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.skip_previous, size: 19),
                  onPressed: pos > 0 ? () => c.stepReplay(-1) : null,
                ),
                IconButton(
                  key: const ValueKey('anno-replay-next'),
                  tooltip: '下一筆',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.skip_next, size: 19),
                  onPressed: pos < total ? () => c.stepReplay(1) : null,
                ),
                Text(
                  '${c.replayIndex}/${c.replayCount} 筆・${_fmtMs(pos)}/${_fmtMs(total)}',
                  key: const ValueKey('anno-replay-status'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                for (final sp in replaySpeeds)
                  ChoiceChip(
                    key: ValueKey('anno-replay-speed-$sp'),
                    label: Text('${sp == sp.roundToDouble() ? sp.toInt() : sp}×',
                        style: const TextStyle(fontSize: 11)),
                    selected: c.replaySpeed == sp,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => c.setReplaySpeed(sp),
                  ),
                IconButton(
                  key: const ValueKey('anno-replay-close'),
                  tooltip: '結束回放',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 19),
                  onPressed: c.stopReplay,
                ),
              ],
            ),
            if (total > 0)
              Slider(
                key: const ValueKey('anno-replay-slider'),
                min: 0,
                max: total.toDouble(),
                value: pos.toDouble(),
                onChanged: (v) => c.seekReplay(v.round()),
              ),
          ]),
        );
      },
    );
  }
}
