// 紫微牌卡的牌面、牌背與翻牌動畫（0.67.0）。
// 有插畫（assets/cards/<檔名>.webp，檔名見 cards_data.dart cardArtFile）就用插畫並疊上名牌；
// 沒有或載入失敗時，依 cardFaceSpec 程式繪製牌面。PWA 對應 mobile/cards.js faceSvg／backSvg。
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'cards_data.dart';

Color _hex(String s) => Color(int.parse('FF${s.substring(1)}', radix: 16));

const double cardAspect = 2 / 3;

/// 插畫路徑
String cardArtAsset(String file) => 'assets/cards/$file.webp';

/// 一張牌的正面；[upright] 為 false 時整張轉 180 度（倒位）
class ZiweiCardFace extends StatelessWidget {
  const ZiweiCardFace({super.key, required this.card, this.upright = true, this.width = 120});
  final ZiweiCard card;
  final bool upright;
  final double width;

  @override
  Widget build(BuildContext context) {
    final spec = cardFaceSpec(card);
    final face = SizedBox(
      width: width,
      height: width / cardAspect,
      child: FittedBox(
        child: SizedBox(
          width: 200,
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              cardArtAsset(spec['art'] as String),
              key: ValueKey('card-art-${card.id}'),
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, sync) =>
                  frame == null && !sync ? _PaintedFace(spec: spec) : Stack(fit: StackFit.expand, children: [child, _NamePlate(spec: spec)]),
              errorBuilder: (_, e, s) => _PaintedFace(spec: spec),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      label: '${card.name}${upright ? '正位' : '倒位'}',
      child: upright ? face : Transform.rotate(angle: math.pi, child: face),
    );
  }
}

/// 插畫上的名牌（牌名、組別、長生數字）
class _NamePlate extends StatelessWidget {
  const _NamePlate({required this.spec});
  final Map<String, dynamic> spec;

  @override
  Widget build(BuildContext context) {
    final p = (spec['palette'] as List).cast<String>();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, _hex(p[0]).withValues(alpha: 0.92)],
          ),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text((spec['title'] as List).join(''),
              style: TextStyle(fontFamily: 'Iansui', fontSize: 30, fontWeight: FontWeight.w700, color: _hex(p[2]))),
          Text('${spec['seal']}・${spec['category']}${spec['number'] == null ? '' : '・${spec['number']}'}',
              style: TextStyle(fontSize: 12, color: _hex(p[3]), fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// 程式繪製的牌面（200×300 設計尺寸，外層 FittedBox 縮放）
class _PaintedFace extends StatelessWidget {
  const _PaintedFace({required this.spec});
  final Map<String, dynamic> spec;

  @override
  Widget build(BuildContext context) {
    final p = (spec['palette'] as List).cast<String>();
    final dark = _hex(p[0]), light = _hex(p[1]), ink = _hex(p[2]), acc = _hex(p[3]);
    final title = (spec['title'] as List).cast<String>();
    final big = title.length == 1 && title.first.length >= 3 ? 40.0 : 46.0;
    return Container(
      key: const ValueKey('card-painted'),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: const Alignment(0.2, 1), colors: [light, dark]),
      ),
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: acc, width: 2),
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: acc.withValues(alpha: 0.45)),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Column(children: [
            const SizedBox(height: 14),
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: acc, width: 2)),
              child: Text('${spec['mark']}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: acc)),
            ),
            const Spacer(),
            for (final t in title)
              Text(t,
                  style: TextStyle(fontFamily: 'Iansui', fontSize: big, height: 1.15, fontWeight: FontWeight.w700, color: ink)),
            const Spacer(),
            Text((spec['keywords'] as List).join('・'),
                style: TextStyle(fontSize: 12, color: ink.withValues(alpha: 0.85))),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: acc, borderRadius: BorderRadius.circular(4)),
              child: Text('${spec['seal']}・${spec['category']}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: dark)),
            ),
            const SizedBox(height: 10),
          ]),
        ),
      ),
    );
  }
}

/// 牌背（有 assets/cards/back.webp 就用）
class ZiweiCardBack extends StatelessWidget {
  const ZiweiCardBack({super.key, this.width = 120});
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = (cardBackSpec['palette'] as List).cast<String>();
    final dark = _hex(p[0]), light = _hex(p[1]), ink = _hex(p[2]), acc = _hex(p[3]);
    final painted = Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(center: const Alignment(0, -0.1), radius: 0.9, colors: [light, dark]),
      ),
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: acc, width: 2), borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          const Spacer(flex: 3),
          Container(
            width: 116,
            height: 116,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: acc, width: 1.5)),
            child: Icon(Icons.auto_awesome, size: 64, color: acc),
          ),
          const Spacer(flex: 2),
          Text('${cardBackSpec['title']}',
              style: TextStyle(fontFamily: 'Iansui', fontSize: 22, letterSpacing: 6, color: ink)),
          const Spacer(),
        ]),
      ),
    );
    return SizedBox(
      width: width,
      height: width / cardAspect,
      child: FittedBox(
        child: SizedBox(
          width: 200,
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              cardArtAsset(cardBackArtFile),
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, sync) => frame == null && !sync ? painted : child,
              errorBuilder: (_, e, s) => painted,
            ),
          ),
        ),
      ),
    );
  }
}

/// 翻牌：出現時從牌背翻到正面
class FlipCardReveal extends StatefulWidget {
  const FlipCardReveal({super.key, required this.card, required this.upright, this.width = 120});
  final ZiweiCard card;
  final bool upright;
  final double width;

  @override
  State<FlipCardReveal> createState() => _FlipCardRevealState();
}

class _FlipCardRevealState extends State<FlipCardReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = Curves.easeInOut.transform(_c.value);
          final angle = t * math.pi;
          final showFace = angle > math.pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(showFace ? angle - math.pi : angle),
            child: showFace
                ? ZiweiCardFace(card: widget.card, upright: widget.upright, width: widget.width)
                : ZiweiCardBack(width: widget.width),
          );
        },
      );
}
