import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 宮干飛出箭頭的樣式與四化顏色（設定存在 settings['arrowStyle']）
enum ArrowHead { swallow, triangle, open, dot }

const arrowHeadLabels = {
  ArrowHead.swallow: '燕尾',
  ArrowHead.triangle: '三角',
  ArrowHead.open: '線條',
  ArrowHead.dot: '圓點',
};

const lineWidthOptions = <(String, double)>[('細', 1.4), ('中', 2.2), ('粗', 3.4)];

/// 每種化可選的顏色（第一個為預設）
const huaPalette = <Color>[
  Color(0xFF107C41), // 翠綠
  Color(0xFF7A209E), // 雅紫
  Color(0xFF0078D4), // 湛藍
  Color(0xFFD83B01), // 深紅橙
  Color(0xFFB3121B), // 朱紅
  Color(0xFFE91E63), // 桃紅
  Color(0xFFF59E0B), // 琥珀
  Color(0xFF8D6E63), // 褐
  Color(0xFF0F766E), // 松石綠
  Color(0xFF3F51B5), // 靛藍
  Color(0xFF00ACC1), // 青
  Color(0xFF37474F), // 墨灰
];

const defaultHuaColors = <String, Color>{
  '祿': Color(0xFF107C41),
  '權': Color(0xFF7A209E),
  '科': Color(0xFF0078D4),
  '忌': Color(0xFFD83B01),
};

@immutable
class ArrowStyle {
  const ArrowStyle({
    this.width = 2.2,
    this.head = ArrowHead.swallow,
    this.curved = true,
    this.halo = true,
    this.colors = defaultHuaColors,
  });

  final double width;
  final ArrowHead head;
  final bool curved;
  final bool halo;
  final Map<String, Color> colors;

  /// 預設樣式組
  static const presets = <String, ArrowStyle>{
    '經典': ArrowStyle(),
    '簡約': ArrowStyle(width: 1.4, head: ArrowHead.open, curved: false, halo: false),
    '醒目': ArrowStyle(width: 3.4, head: ArrowHead.triangle, curved: true, halo: true),
  };

  Color color(String hua) => colors[hua] ?? defaultHuaColors[hua] ?? Colors.black87;

  /// 四種化的顏色是否自訂過（沒自訂時跟著配色頁的四化配色）
  bool get customColors => defaultHuaColors.keys.any((h) => color(h) != defaultHuaColors[h]);

  /// 沒自訂顏色時改用四化配色（經典、色弱友善、單色，淺深各一組）；自訂過就照自訂
  ArrowStyle followHua(Color Function(String hua) hua) =>
      customColors ? this : copyWith(colors: {for (final h in defaultHuaColors.keys) h: hua(h)});

  /// 線條、箭頭、光暈與預設樣式組一致（不比較顏色）時回傳樣式組名
  String? get presetName {
    for (final e in presets.entries) {
      final p = e.value;
      if (p.width == width && p.head == head && p.curved == curved && p.halo == halo) return e.key;
    }
    return null;
  }

  ArrowStyle copyWith({double? width, ArrowHead? head, bool? curved, bool? halo, Map<String, Color>? colors}) =>
      ArrowStyle(
        width: width ?? this.width,
        head: head ?? this.head,
        curved: curved ?? this.curved,
        halo: halo ?? this.halo,
        colors: colors ?? this.colors,
      );

  /// 換樣式組但保留自選顏色
  ArrowStyle withPreset(String name) => presets[name]!.copyWith(colors: colors);

  Map<String, dynamic> toJson() => {
        'width': width,
        'head': head.name,
        'curved': curved,
        'halo': halo,
        'colors': {for (final e in colors.entries) e.key: e.value.toARGB32()},
      };

  static ArrowStyle fromJson(Object? raw) {
    if (raw is! Map) return const ArrowStyle();
    final w = raw['width'];
    final rawColors = raw['colors'];
    return ArrowStyle(
      width: w is num && lineWidthOptions.any((o) => o.$2 == w) ? w.toDouble() : 2.2,
      head: ArrowHead.values.firstWhere((h) => h.name == raw['head'], orElse: () => ArrowHead.swallow),
      curved: raw['curved'] is bool ? raw['curved'] as bool : true,
      halo: raw['halo'] is bool ? raw['halo'] as bool : true,
      colors: {
        for (final h in defaultHuaColors.keys)
          h: rawColors is Map && rawColors[h] is int ? Color(rawColors[h] as int) : defaultHuaColors[h]!,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArrowStyle &&
      other.width == width &&
      other.head == head &&
      other.curved == curved &&
      other.halo == halo &&
      defaultHuaColors.keys.every((h) => other.color(h) == color(h));

  @override
  int get hashCode => Object.hash(width, head, curved, halo, Object.hashAll(defaultHuaColors.keys.map(color)));
}

final ValueNotifier<ArrowStyle> arrowNotifier = ValueNotifier(const ArrowStyle());

/// 箭頭頭部（命盤飛星與設定預覽共用）
void drawArrowHead(Canvas canvas, Offset point, double angle, Color color, ArrowStyle style) {
  // 箭頭大小跟著線寬
  final arrowSize = 7.0 + style.width * 1.0;
  switch (style.head) {
    case ArrowHead.dot:
      canvas.drawCircle(point - Offset(math.cos(angle), math.sin(angle)) * (arrowSize * 0.35),
          arrowSize * 0.38, Paint()..color = color);
      return;
    case ArrowHead.open:
      canvas.drawPath(
          Path()
            ..moveTo(point.dx - arrowSize * math.cos(angle - 0.5), point.dy - arrowSize * math.sin(angle - 0.5))
            ..lineTo(point.dx, point.dy)
            ..lineTo(point.dx - arrowSize * math.cos(angle + 0.5), point.dy - arrowSize * math.sin(angle + 0.5)),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.4, style.width)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
      return;
    case ArrowHead.triangle:
      canvas.drawPath(
          Path()
            ..moveTo(point.dx, point.dy)
            ..lineTo(point.dx - arrowSize * math.cos(angle - 0.42), point.dy - arrowSize * math.sin(angle - 0.42))
            ..lineTo(point.dx - arrowSize * math.cos(angle + 0.42), point.dy - arrowSize * math.sin(angle + 0.42))
            ..close(),
          Paint()..color = color);
      return;
    case ArrowHead.swallow:
      break;
  }
  final path = Path();
  path.moveTo(point.dx, point.dy);
  path.lineTo(
    point.dx - arrowSize * math.cos(angle - 0.5),
    point.dy - arrowSize * math.sin(angle - 0.5),
  );
  path.lineTo(
    point.dx - (arrowSize * 0.6) * math.cos(angle),
    point.dy - (arrowSize * 0.6) * math.sin(angle),
  );
  path.lineTo(
    point.dx - arrowSize * math.cos(angle + 0.5),
    point.dy - arrowSize * math.sin(angle + 0.5),
  );
  path.close();

  final arrowPaint = Paint()
    ..color = color
    ..style = PaintingStyle.fill;
  canvas.drawPath(path, arrowPaint);
}
