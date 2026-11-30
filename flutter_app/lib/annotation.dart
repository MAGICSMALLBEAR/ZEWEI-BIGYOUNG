// 畫筆標註：在盤面上畫線、箭頭、圈框、寫字。筆跡存在命盤紀錄 annotations（隨備份、與 PWA 互通）。
// 座標以盤面十二宮區域的比例存（0–1），筆寬以盤面寬度比例存，所以換螢幕大小、App／PWA 互看都不會跑位。
// 資料格式與規則同 PWA mobile/annotate.js。
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const annotationTools = <String, String>{
  'pen': '筆',
  'hl': '螢光筆',
  'arrow': '箭頭',
  'line': '直線',
  'rect': '方框',
  'oval': '圓圈',
  'text': '文字',
  'erase': '橡皮擦',
};

const annotationColors = <int>[0xFFD32F2F, 0xFF1565C0, 0xFF2E7D32, 0xFFEF6C00, 0xFF6A1B9A, 0xFF212121];
const annotationWidths = <(String, double)>[('細', 0.004), ('中', 0.007), ('粗', 0.012)];

/// 上限：一張盤 400 筆、每筆 2000 點、文字 200 字
const maxStrokes = 400, maxPoints = 2000, maxTextLength = 200;

/// 一張盤的總點數上限（約 300 KB），避免備份與 WebDAV 變大；筆與螢光筆收筆時先抽稀（同 PWA annotate.js）
const maxTotalPoints = 20000, simplifyEps = 0.0008;

double _r4(double v) => (v * 10000).roundToDouble() / 10000;

class Stroke {
  const Stroke(this.kind, this.color, this.width, this.points, [this.text = '']);

  /// pen／hl／arrow／line／rect／oval／text
  final String kind;
  final int color;

  /// 盤面寬度的比例
  final double width;

  /// 盤面比例座標（0–1）
  final List<Offset> points;
  final String text;

  Map<String, dynamic> toJson() => {
        'k': kind,
        'c': '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        'w': _r4(width),
        'p': [
          for (final p in points) [_r4(p.dx), _r4(p.dy)]
        ],
        if (text.isNotEmpty) 't': text,
      };

  static Stroke? fromJson(dynamic j) {
    if (j is! Map) return null;
    final k = j['k'], c = j['c'], w = j['w'], p = j['p'];
    if (k is! String || !annotationTools.containsKey(k) || k == 'erase') return null;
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
    if (k == 'text' && text.trim().isEmpty) return null;
    return Stroke(k, 0xFF000000 | int.parse(c.substring(1), radix: 16), w.toDouble(), pts, text);
  }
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

Map<String, dynamic> annotationsJson(List<Stroke> strokes) => {
      'v': 1,
      'strokes': [for (final s in strokes.take(maxStrokes)) s.toJson()],
    };

/// 把筆跡寫進「當下最新」的命盤清單（在存檔佇列裡才套用，不拿呼叫當時的舊快照，
/// 以免蓋掉這段期間其他地方存進去的變更，例如宮位筆記）；找不到該盤回傳 false
bool applyRecordAnnotations(List<Map<String, dynamic>> records, String id, List<Stroke> strokes,
    String Function(Map<String, dynamic>) identityOf) {
  final i = records.indexWhere((r) => identityOf(r) == id);
  if (i < 0) return false;
  final r = {...records[i]};
  if (strokes.isEmpty) {
    r.remove('annotations');
  } else {
    r['annotations'] = annotationsJson(strokes);
  }
  records[i] = r;
  return true;
}

/// 筆跡存檔排隊：同一時間只寫一次；寫入期間又有變更時只保留最後一次，
/// 快速連續復原／重做不會互相覆蓋，也不會每按一下就整份資料寫一次。
class AnnotationSaver {
  AnnotationSaver(this.write);

  /// 實際寫入（命盤識別碼、筆跡）；錯誤由呼叫端自行處理，這裡只保證排隊順序
  final Future<void> Function(String id, List<Stroke> strokes) write;
  (String, List<Stroke>)? _queued;
  Future<void>? _running;

  /// 排入一次存檔；回傳的 Future 在這次（或合併後更新的）筆跡寫完時完成
  Future<void> save(String id, List<Stroke> strokes) {
    _queued = (id, List.unmodifiable(strokes));
    return _running ??= _drain();
  }

  bool get busy => _running != null;

  Future<void> _drain() async {
    try {
      while (_queued != null) {
        final (id, strokes) = _queued!;
        _queued = null;
        try {
          await write(id, strokes);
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
  return null;
}

double _segDist(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 == 0) return (p - a).distance;
  final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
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
  return p.length == s.points.length ? s : Stroke(s.kind, s.color, s.width, p, s.text);
}

/// 橡皮擦：點 [p]（盤面比例）最上層碰到的筆；[aspect]＝高／寬（換算成同一尺度量距離）
int? hitStroke(List<Stroke> strokes, Offset p, double aspect, {double tolerance = 0.02}) {
  Offset sc(Offset o) => Offset(o.dx, o.dy * aspect);
  final q = sc(p);
  for (var i = strokes.length - 1; i >= 0; i--) {
    final s = strokes[i];
    final pts = s.points.map(sc).toList();
    final tol = tolerance + s.width * (s.kind == 'hl' ? 1.5 : 0.5);
    double d;
    switch (s.kind) {
      case 'rect':
        final r = Rect.fromPoints(pts.first, pts.last);
        d = [
          _segDist(q, r.topLeft, r.topRight),
          _segDist(q, r.topRight, r.bottomRight),
          _segDist(q, r.bottomRight, r.bottomLeft),
          _segDist(q, r.bottomLeft, r.topLeft),
        ].reduce(math.min);
      case 'oval':
        final r = Rect.fromPoints(pts.first, pts.last);
        final rx = math.max(r.width / 2, 1e-6), ry = math.max(r.height / 2, 1e-6);
        final v = q - r.center;
        final k = math.sqrt(v.dx * v.dx / (rx * rx) + v.dy * v.dy / (ry * ry));
        d = (k - 1).abs() * math.min(rx, ry);
      case 'text':
        final size = 0.035 * (s.width / 0.007);
        final box = Rect.fromLTWH(pts.first.dx, pts.first.dy, size * s.text.length, size * 1.3);
        d = box.inflate(tolerance).contains(q) ? 0 : double.infinity;
      default:
        d = pts.length == 1
            ? (q - pts.first).distance
            : [for (var k = 1; k < pts.length; k++) _segDist(q, pts[k - 1], pts[k])].reduce(math.min);
    }
    if (d <= tol) return i;
  }
  return null;
}

/// 畫筆跡（[preview] 為正在畫的那一筆）
class AnnotationPainter extends CustomPainter {
  AnnotationPainter(this.strokes, {this.preview});
  final List<Stroke> strokes;
  final Stroke? preview;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in [...strokes, if (preview != null) preview!]) {
      _paintStroke(canvas, size, s);
    }
  }

  static void _paintStroke(Canvas canvas, Size size, Stroke s) {
    Offset at(Offset o) => Offset(o.dx * size.width, o.dy * size.height);
    final w = math.max(1.0, s.width * size.width);
    final hl = s.kind == 'hl';
    final paint = Paint()
      ..color = Color(s.color).withValues(alpha: hl ? 0.35 : 1)
      ..strokeWidth = hl ? w * 3 : w
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final pts = s.points.map(at).toList();
    switch (s.kind) {
      case 'text':
        final tp = TextPainter(
          text: TextSpan(
              text: s.text,
              style: TextStyle(
                  fontSize: math.max(9, 0.035 * size.width * (s.width / 0.007)),
                  color: Color(s.color),
                  fontWeight: FontWeight.w600)),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: size.width);
        tp.paint(canvas, pts.first);
      case 'rect':
        canvas.drawRect(Rect.fromPoints(pts.first, pts.last), paint);
      case 'oval':
        canvas.drawOval(Rect.fromPoints(pts.first, pts.last), paint);
      case 'line':
      case 'arrow':
        canvas.drawLine(pts.first, pts.last, paint);
        if (s.kind == 'arrow' && (pts.last - pts.first).distance > 1) {
          final d = pts.last - pts.first;
          final u = d / d.distance, n = Offset(-u.dy, u.dx);
          final h = math.max(8.0, w * 4);
          final head = Path()
            ..moveTo(pts.last.dx, pts.last.dy)
            ..lineTo(pts.last.dx - u.dx * h + n.dx * h * 0.5, pts.last.dy - u.dy * h + n.dy * h * 0.5)
            ..lineTo(pts.last.dx - u.dx * h - n.dx * h * 0.5, pts.last.dy - u.dy * h - n.dy * h * 0.5)
            ..close();
          canvas.drawPath(head, Paint()..color = Color(s.color));
        }
      default:
        if (pts.length == 1) {
          canvas.drawCircle(pts.first, paint.strokeWidth / 2, Paint()..color = paint.color);
        } else {
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final p in pts.skip(1)) {
            path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path, paint);
        }
    }
  }

  @override
  bool shouldRepaint(AnnotationPainter old) => true;
}

/// 畫筆狀態：筆跡、復原／重做、目前工具、顏色、粗細、是否在畫、是否顯示
class AnnotationController extends ChangeNotifier {
  List<Stroke> strokes = const [];
  final _undo = <List<Stroke>>[], _redo = <List<Stroke>>[];
  String tool = 'pen';
  int color = annotationColors.first;
  double width = annotationWidths[1].$2;
  bool editing = false, visible = true;
  Stroke? preview;

  /// 筆跡改變時（存檔用）
  void Function(List<Stroke>)? onChanged;

  /// 換盤時載入，不通知（由畫面重建時一併畫出）
  void loadSilently(List<Stroke> s) {
    strokes = List.of(s);
    _undo.clear();
    _redo.clear();
    preview = null;
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// 上一筆因筆數或總點數上限沒加上（工具列顯示提示；之後有任何變動就清掉）
  bool limitHit = false;

  void _commit(List<Stroke> next) {
    _undo.add(strokes);
    _redo.clear();
    strokes = next;
    preview = null;
    limitHit = false;
    notifyListeners();
    onChanged?.call(strokes);
  }

  void add(Stroke s) {
    final f = finishStroke(s);
    if (!canAddStroke(strokes, f)) {
      limitHit = true;
      preview = null;
      notifyListeners();
      return;
    }
    _commit([...strokes, f]);
  }

  void removeAt(int i) => _commit([...strokes]..removeAt(i));
  void clear() {
    if (strokes.isNotEmpty) _commit(const []);
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(strokes);
    strokes = _undo.removeLast();
    limitHit = false;
    notifyListeners();
    onChanged?.call(strokes);
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(strokes);
    strokes = _redo.removeLast();
    limitHit = false;
    notifyListeners();
    onChanged?.call(strokes);
  }

  void set({String? tool, int? color, double? width, bool? editing, bool? visible}) {
    this.tool = tool ?? this.tool;
    this.color = color ?? this.color;
    this.width = width ?? this.width;
    this.editing = editing ?? this.editing;
    this.visible = visible ?? this.visible;
    if (this.editing) this.visible = true;
    preview = null;
    notifyListeners();
  }

  void setPreview(Stroke? s) {
    preview = s;
    notifyListeners();
  }
}

/// 疊在盤面十二宮區域上的筆跡層；畫筆模式時接手觸控（用原始指標事件，不和盤面縮放手勢搶）
class AnnotationLayer extends StatefulWidget {
  const AnnotationLayer({super.key, required this.controller, this.askText});
  final AnnotationController controller;
  final Future<String?> Function()? askText;

  @override
  State<AnnotationLayer> createState() => _AnnotationLayerState();
}

class _AnnotationLayerState extends State<AnnotationLayer> {
  Offset? _start;
  final _pts = <Offset>[];
  bool _moved = false;

  AnnotationController get c => widget.controller;

  Stroke _make(Offset a, Offset b) =>
      Stroke(c.tool, c.color, c.width, c.tool == 'pen' || c.tool == 'hl' ? List.of(_pts) : [a, b]);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        if (!c.visible && !c.editing) return const SizedBox.shrink();
        return LayoutBuilder(builder: (context, box) {
          final size = Size(box.maxWidth, box.maxHeight);
          Offset norm(Offset p) => Offset(p.dx / size.width, p.dy / size.height);
          final paint = CustomPaint(
            size: size,
            painter: AnnotationPainter(c.strokes, preview: c.preview),
          );
          if (!c.editing) return IgnorePointer(child: paint);
          return Listener(
            key: const ValueKey('annotation-input'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              _start = norm(e.localPosition);
              _pts
                ..clear()
                ..add(_start!);
              _moved = false;
            },
            onPointerMove: (e) {
              if (_start == null) return;
              final p = norm(e.localPosition);
              if ((p - _start!).distance > 0.005) _moved = true;
              if (c.tool == 'erase') {
                final i = hitStroke(c.strokes, p, size.height / size.width);
                if (i != null) c.removeAt(i);
                return;
              }
              if (c.tool == 'text') return;
              if (_pts.length < maxPoints) _pts.add(p);
              c.setPreview(_make(_start!, p));
            },
            onPointerUp: (e) async {
              final a = _start;
              _start = null;
              if (a == null) return;
              final p = norm(e.localPosition);
              if (c.tool == 'erase') {
                final i = hitStroke(c.strokes, p, size.height / size.width);
                if (i != null) c.removeAt(i);
                return;
              }
              if (c.tool == 'text') {
                final t = (await widget.askText?.call())?.trim() ?? '';
                if (t.isNotEmpty) {
                  c.add(Stroke('text', c.color, c.width, [a],
                      t.length > maxTextLength ? t.substring(0, maxTextLength) : t));
                }
                return;
              }
              if (c.tool == 'pen' || c.tool == 'hl') {
                // 和 PWA 一樣補上放開時的位置，避免少畫最後一小段
                if (_pts.length < maxPoints) _pts.add(p);
              } else if (!_moved) {
                c.setPreview(null);
                return;
              }
              c.add(_make(a, p));
            },
            onPointerCancel: (_) {
              _start = null;
              c.setPreview(null);
            },
            child: paint,
          );
        });
      },
    );
  }
}

/// 畫筆工具列：工具、顏色、粗細、復原／重做／清除、完成
class AnnotationToolbar extends StatelessWidget {
  const AnnotationToolbar({super.key, required this.controller, this.hint});
  final AnnotationController controller;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => Container(
        key: const ValueKey('annotation-toolbar'),
        margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final e in annotationTools.entries)
              ChoiceChip(
                key: ValueKey('anno-tool-${e.key}'),
                label: Text(e.value, style: const TextStyle(fontSize: 12)),
                selected: c.tool == e.key,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => c.set(tool: e.key),
              ),
          ]),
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
                    border: Border.all(color: c.color == col ? Colors.amber : Colors.white, width: c.color == col ? 3 : 1),
                  ),
                ),
              ),
            const SizedBox(width: 4),
            for (final (label, w) in annotationWidths)
              ChoiceChip(
                key: ValueKey('anno-width-$label'),
                label: Text(label, style: const TextStyle(fontSize: 12)),
                selected: c.width == w,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => c.set(width: w),
              ),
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
                            content: const Text('清除後仍可按「復原」找回。'),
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
              child: Text(hint!, style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
            ),
        ]),
      ),
    );
  }
}

String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
