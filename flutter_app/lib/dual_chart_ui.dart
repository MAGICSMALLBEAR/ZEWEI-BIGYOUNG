// 雙人看盤：兩張完整命盤並排（寬螢幕左右、手機上下），各自點宮位、切換流年；
// 「流運同步」時兩盤看同一個農曆年（大限依各自虛歲自動對上）；可左右對調、各自從命盤庫換人、切換八字資訊。
// 與 PWA mobile/app.js openDual 同一套規則（盤面配色、精簡度與雜曜分組沿用顯示設定）。
// 「飛入對方」：點一邊的宮位（或按「生年」），另一張盤標出地支落點、四化落點與忌沖（relation.dart）。
import 'package:material_ui/material_ui.dart';

import 'annotation.dart';
import 'bazi.dart' as bz;
import 'board_style.dart';
import 'display_names.dart';
import 'relation.dart';
import 'relation_ui.dart';
import 'ziwei.dart' as zw;

/// 一邊的命盤
class DualSide {
  const DualSide(this.name, this.chart, {this.record});
  final String name;
  final zw.Chart chart;
  final Map<String, dynamic>? record;
}

/// 流年疊盤；出生前或超出大限範圍回傳 null
zw.Overlay? dualOverlay(zw.Chart c, int? year) {
  if (year == null || year < c.lunar.year) return null;
  try {
    return zw.overlay(c, year);
  } catch (_) {
    return null;
  }
}

/// 盤面上的層：本命、大限、流年（沒有疊盤時只有本命）
List<(String, zw.Period?)> dualLayers(zw.Chart c, int? year) {
  final ov = dualOverlay(c, year);
  if (ov == null) return const [('本命', null)];
  return [('本命', null), ('大限', ov.decade), ('流年', ov.annual)]; // 童限也以大限色標示
}

/// 流運同步：兩邊同一年；不同步時各自的年份
(int, int) syncedYears(bool sync, int changedSide, int year, (int, int) current) =>
    sync ? (year, year) : (changedSide == 0 ? (year, current.$2) : (current.$1, year));

const _grid = {
  5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0],
  4: [0, 1], 9: [3, 1],
  3: [0, 2], 10: [3, 2],
  2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3],
};

class DualChartPage extends StatefulWidget {
  const DualChartPage({
    super.key,
    required this.left,
    this.right,
    required this.records,
    required this.chartOf,
    required this.settings,
    required this.initialYear,
    this.recordLabel,
  });

  final DualSide left;
  final DualSide? right;

  /// 命盤庫（換人用）
  final List<Map<String, dynamic>> records;
  final zw.Chart? Function(Map<String, dynamic>) chartOf;
  final Map<String, dynamic> settings;
  final int initialYear;
  final String Function(Map<String, dynamic>)? recordLabel;

  @override
  State<DualChartPage> createState() => _DualChartPageState();
}

class _DualChartPageState extends State<DualChartPage> {
  late List<DualSide?> sides = [widget.left, widget.right];
  late (int, int) years = (widget.initialYear, widget.initialYear);
  bool sync = true;
  final selected = <int?>[null, null];
  final bazi = [false, false];

  /// 飛入對方：開啟時以 [flySrc] 那一邊的選取宮位（或 [taisui] 為該邊時用生年）為來源
  bool fly = false;
  int? flySrc;
  int? taisui;

  CrossResult? _cross() {
    final s = flySrc;
    if (!fly || s == null) return null;
    final src = sides[s], dst = sides[1 - s];
    if (src == null || dst == null) return null;
    if (taisui == s) return taisuiInto(src.chart, dst.chart);
    final sel = selected[s];
    if (sel == null) return null;
    return crossFrom(src.chart, dst.chart, palace: src.chart.palaces[sel].name);
  }

  List<BoardMark> _marksFor(int side) {
    final r = _cross();
    if (r == null || flySrc == side) return const [];
    return marksOf(r, flySrc == 0 ? 'A' : 'B');
  }

  /// 來源格在運限層的宮名（流運時附上）
  String _layerNames(int side, int index) {
    final s = sides[side];
    if (s == null) return '';
    final ov = dualOverlay(s.chart, side == 0 ? years.$1 : years.$2);
    if (ov == null) return '';
    return '・大限${zw.pn(ov.decade.nameAt(index))}・流年${zw.pn(ov.annual.nameAt(index))}';
  }

  Widget _flySummary() {
    final r = _cross();
    if (!fly) return const SizedBox.shrink();
    final text = r == null
        ? '點任一張盤的宮位（或按「生年」），另一張盤會標出地支落點（落）、四化落點與忌沖。'
        : crossSummary(r, flySrc == 0 ? 'A' : 'B', flySrc == 0 ? 'B' : 'A') +
            (r.source.isTaisui ? '' : _layerNames(flySrc!, r.source.index));
    return Padding(
      key: const ValueKey('dual-fly-summary'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
      child: Text(text, style: const TextStyle(fontSize: 11.5, height: 1.4)),
    );
  }

  String _label(Map<String, dynamic> r) =>
      widget.recordLabel?.call(r) ??
      (((r['name'] as String?) ?? '').trim().isEmpty ? '${r['date']} ${r['time']}' : r['name'] as String);

  void _setYear(int side, int y) => setState(() => years = syncedYears(sync, side, y, years));

  /// 關係判讀：A 為「你」、B 為「對方」；關係類型依 B 紀錄的「關係」欄位
  void _openReport() {
    final a = sides[0], b = sides[1];
    if (a == null || b == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.85,
        child: ListView(padding: const EdgeInsets.all(8), children: [
          Text('${a.name}（你）↔ ${b.name}（對方）', style: const TextStyle(fontWeight: FontWeight.w700)),
          RelationReportCard(
            me: a.chart,
            other: b.chart,
            otherLabel: b.name,
            settings: widget.settings,
            initialType: relationTypeOf(b.record?['relationship']?.toString()),
            year: years.$1,
          ),
        ]),
      ),
    );
  }

  void _swap() => setState(() {
        sides = [sides[1], sides[0]];
        years = (years.$2, years.$1);
        selected.setAll(0, [selected[1], selected[0]]);
        bazi.setAll(0, [bazi[1], bazi[0]]);
        if (flySrc != null) flySrc = 1 - flySrc!;
        if (taisui != null) taisui = 1 - taisui!;
      });

  Future<void> _pick(int side) async {
    final q = TextEditingController();
    final rec = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final kw = q.text.trim();
          final list = widget.records
              .where((r) => kw.isEmpty || '${_label(r)} ${r['date']} ${r['category'] ?? ''}'.contains(kw))
              .toList();
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.7,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  key: const ValueKey('dual-pick-search'),
                  controller: q,
                  decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search), hintText: '搜尋姓名、日期、分類', isDense: true),
                  onChanged: (_) => setSheet(() {}),
                ),
              ),
              if (list.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Text('命盤庫沒有符合的命盤；先在主畫面儲存命盤。')),
              Expanded(
                child: ListView(children: [
                  for (final r in list)
                    ListTile(
                      dense: true,
                      title: Text(_label(r)),
                      subtitle: Text('${r['date']} ${r['time']} ${r['gender']}'),
                      onTap: () => Navigator.pop(ctx, r),
                    ),
                ]),
              ),
            ]),
          );
        },
      ),
    );
    if (rec == null || !mounted) return;
    final c = widget.chartOf(rec);
    if (c == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('這筆命盤資料不完整，無法排盤')));
      return;
    }
    setState(() {
      sides[side] = DualSide(_label(rec), c, record: rec);
      selected[side] = null;
      if (taisui == side) taisui = null;
    });
  }

  Widget _yearStepper(int side, {Key? key}) {
    final y = side == 0 ? years.$1 : years.$2;
    String gz(int y) => '${zw.ganChars[(y - 4) % 10]}${zw.zhiChars[(y - 4) % 12]}';
    return Row(key: key, mainAxisSize: MainAxisSize.min, children: [
      IconButton(
          key: ValueKey('dual-prev-$side'),
          visualDensity: VisualDensity.compact,
          tooltip: '前一年',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _setYear(side, y - 1)),
      Text('$y ${gz(y)}', key: ValueKey('dual-year-$side'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      IconButton(
          key: ValueKey('dual-next-$side'),
          visualDensity: VisualDensity.compact,
          tooltip: '後一年',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => _setYear(side, y + 1)),
      TextButton(
          onPressed: () => _setYear(side, widget.initialYear),
          child: const Text('今年', style: TextStyle(fontSize: 12))),
    ]);
  }

  Widget _sideHeader(int side) {
    final s = sides[side];
    final ab = side == 0 ? 'A' : 'B';
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 2, children: [
      CircleAvatar(radius: 11, child: Text(ab, style: const TextStyle(fontSize: 12))),
      ActionChip(
        key: ValueKey('dual-pick-$side'),
        avatar: const Icon(Icons.swap_vert, size: 16),
        label: Text(s == null ? '選擇命盤' : s.name, style: const TextStyle(fontSize: 13)),
        onPressed: () => _pick(side),
      ),
      if (s != null) Text('${s.chart.gender}・${s.chart.lunar.year}', style: const TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
      if (s != null && fly)
        FilterChip(
          key: ValueKey('dual-taisui-$side'),
          label: const Text('生年', style: TextStyle(fontSize: 12)),
          tooltip: '把這個人的生年（太歲入卦）飛進另一張盤',
          selected: taisui == side,
          visualDensity: VisualDensity.compact,
          onSelected: (v) => setState(() {
            taisui = v ? side : null;
            flySrc = side;
          }),
        ),
      if (s != null)
        FilterChip(
          key: ValueKey('dual-bazi-$side'),
          label: const Text('八字', style: TextStyle(fontSize: 12)),
          selected: bazi[side],
          visualDensity: VisualDensity.compact,
          onSelected: (v) => setState(() => bazi[side] = v),
        ),
      if (!sync && s != null) _yearStepper(side),
    ]);
  }

  Widget _sidePanel(int side, {double? maxBoardHeight}) {
    final s = sides[side];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      _sideHeader(side),
      const SizedBox(height: 4),
      if (s == null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.person_add_alt),
              label: const Text('從命盤庫選擇對照的命盤'),
              onPressed: () => _pick(side),
            ),
          ),
        )
      else
        DualBoard(
          key: ValueKey('dual-board-$side'),
          side: s,
          year: side == 0 ? years.$1 : years.$2,
          selected: selected[side],
          showBazi: bazi[side],
          settings: widget.settings,
          maxHeight: maxBoardHeight,
          marks: _marksFor(side),
          onTap: (i) => setState(() {
            selected[side] = selected[side] == i ? null : i;
            flySrc = side;
            if (taisui == side) taisui = null;
          }),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('雙人看盤'),
        actions: [
          IconButton(
            key: const ValueKey('dual-report'),
            tooltip: '關係判讀（互動、緣分、官非小人、性格對照）',
            icon: const Icon(Icons.diversity_3_outlined),
            onPressed: sides[0] == null || sides[1] == null ? null : _openReport,
          ),
          IconButton(key: const ValueKey('dual-swap'), tooltip: '左右對調', icon: const Icon(Icons.swap_horiz), onPressed: _swap),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              FilterChip(
                key: const ValueKey('dual-sync'),
                label: const Text('流運同步'),
                selected: sync,
                onSelected: (v) => setState(() {
                  sync = v;
                  if (v) years = (years.$1, years.$1);
                }),
              ),
              if (sync) _yearStepper(0, key: const ValueKey('dual-sync-year')),
              FilterChip(
                key: const ValueKey('dual-fly'),
                label: const Text('飛入對方'),
                tooltip: '點一邊的宮位，另一張盤標出落點與四化',
                selected: fly,
                onSelected: (v) => setState(() {
                  fly = v;
                  if (!v) taisui = null;
                }),
              ),
              Text(sync ? '兩盤看同一年，大限依各自虛歲對上' : '兩盤各自選流年',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
            ]),
          ),
          _flySummary(),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              if (box.maxWidth >= 720) {
                // 寬螢幕：盤面依視窗高度縮放，整盤放得進畫面（扣掉每邊的標題列）
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final side in [0, 1])
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(8),
                        child: _sidePanel(side, maxBoardHeight: box.maxHeight - 72),
                      ),
                    ),
                ]);
              }
              return ListView(padding: const EdgeInsets.all(8), children: [
                _sidePanel(0),
                const Divider(height: 24),
                _sidePanel(1),
              ]);
            }),
          ),
        ]),
      ),
    );
  }
}

/// 雙人看盤的一張盤：十二宮（主星、亮度、本命／大限／流年四化、輔星、流年與大限宮名、干支）＋中宮
class DualBoard extends StatelessWidget {
  const DualBoard({
    super.key,
    required this.side,
    required this.year,
    required this.selected,
    required this.showBazi,
    required this.settings,
    required this.onTap,
    this.maxHeight,
    this.marks = const [],
    this.showYear = true,
    this.title,
  });

  /// 中宮是否顯示流年、大限列（占卦盤只有本命，設為 false）
  final bool showYear;

  /// 中宮標題（預設為命盤名稱）
  final String? title;

  /// 盤面最高高度（寬螢幕依視窗高度縮放）
  final double? maxHeight;

  /// 標記（另一人飛入的落點與四化、人物入盤的人）
  final List<BoardMark> marks;
  final DualSide side;
  final int year;
  final int? selected;
  final bool showBazi;
  final Map<String, dynamic> settings;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final c = side.chart;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pal = boardPalette(themeOf(settings), dark);
    final stars = starPaletteOf(settings, dark);
    // 四化與運限標籤跟著配色頁的四化配色（與主盤相同）
    final hp = huaPaletteOf(settings, dark);
    final hidden = hiddenStarGroupsOf(settings);
    final density = densityOf(settings);
    final layers = dualLayers(c, year);
    final ov = dualOverlay(c, year);
    final roles = selected == null
        ? const <int, String>{}
        : {for (final (j, role, _) in zw.influence(selected!)) j: role};

    List<InlineSpan> badges(String star, double size) => [
          for (final (layer, mk) in zw.huaInLayers(c, layers, star))
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                margin: const EdgeInsets.only(left: 1),
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration:
                    BoxDecoration(color: hp.layer(layer), borderRadius: BorderRadius.circular(2)),
                child: Text(mk, style: TextStyle(fontSize: size, color: hp.onBadge, fontWeight: FontWeight.w700)),
              ),
            ),
        ];

    Widget tile(zw.Palace p, double cw, double ch) {
      final pos = _grid[p.index]!;
      final mains = p.stars.where(zw.mainStars.contains).toList();
      final aux = visibleAux(p.stars.where((s) => !zw.mainStars.contains(s)).toList(), density)
          .where((s) => !starHidden(s, hidden, auxStar: true))
          .toList();
      final role = roles[p.index];
      final pm = [for (final m in marks) if (m.index == p.index) m];
      final landed = pm.any((m) => m.kind == 'land');
      final bg = role == '本宮'
          ? pal.selfBg
          : role == '對宮' || role == '三方'
              ? pal.szzBg
              : pal.tile;
      return Positioned(
        left: pos[0] * cw,
        top: pos[1] * ch,
        width: cw,
        height: ch,
        child: InkWell(
          key: ValueKey('dual-cell-${side.name}-${p.index}'),
          onTap: () => onTap(p.index),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(
                  color: landed ? hp.label('大限') : (role == '本宮' ? pal.selfRing : pal.border),
                  width: role == '本宮' || landed ? 2 : 0.8),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(p.decade == null ? '' : '${p.decade![0]}-${p.decade![1]}',
                      style: TextStyle(fontSize: 7.5, color: pal.muted)),
                ),
                Text('${zw.pn(p.name)}${p.index == c.shenIndex ? '・身' : ''}',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: pal.palaceName)),
              ]),
              Wrap(alignment: WrapAlignment.end, spacing: 2, children: [
                for (final a in aux)
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: a,
                        style: TextStyle(
                            color: auspiciousStars.contains(a)
                                ? stars.auspicious
                                : inauspiciousStars.contains(a)
                                    ? stars.inauspicious
                                    : stars.auxiliary),
                      ),
                      ...badges(a, 6.5),
                    ]),
                    style: const TextStyle(fontSize: 7.5),
                  ),
              ]),
              if (pm.isNotEmpty)
                BoardMarkChips(key: ValueKey('dual-marks-${side.name}-${p.index}'), marks: pm, settings: settings),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final s in mains)
                      Text.rich(TextSpan(
                        text: s,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: stars.major),
                        children: [
                          if (p.brightness[s] != null)
                            TextSpan(
                                text: DisplayNames.name('brightness', p.brightness[s]!),
                                style: TextStyle(fontSize: 8, fontWeight: FontWeight.w400, color: pal.muted)),
                          ...badges(s, 8.5),
                        ],
                      )),
                    if (mains.isEmpty)
                      Text('空宮', style: TextStyle(fontSize: 9, color: pal.muted)),
                  ]),
                ),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (ov != null)
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('流年 ${zw.pn(ov.annual.nameAt(p.index))}',
                            style: TextStyle(fontSize: 7.5, color: hp.label('流年'))),
                        Text('${ov.decade.kind} ${zw.pn(ov.decade.nameAt(p.index))}',
                            style: TextStyle(fontSize: 7.5, color: hp.label('大限'))),
                      ]),
                    ),
                  )
                else
                  const Spacer(),
                Text('${p.gan}${p.zhi}', style: TextStyle(fontSize: 7.5, color: pal.ganZhi)),
              ]),
            ]),
          ),
        ),
      );
    }

    Widget center(double cw, double ch) {
      final lines = <(String, String)>[
        ('命局', '${c.yearGz}年 ${c.gender}命 ${c.bureau}'),
        ('西曆', '${c.birthY}-${c.birthM}-${c.birthD} ${c.birthTime}'),
        if (!showYear)
          ('命宮', zw.zhiChars[c.palaces.indexWhere((p) => p.name == '命宮')])
        else if (ov != null) ...[
          ('流年', '$year ${ov.annual.gz}年 虛歲 ${ov.age}'),
          (ov.decade.kind, '${ov.decade.label} ${ov.decade.gz}'),
        ] else
          ('流年', year < c.lunar.year ? '$year 尚未出生' : '$year 超出大限範圍'),
      ];
      final bp = showBazi ? bz.baziPillars(c) : null;
      final luck = showBazi ? bz.baziLuck(c) : null;
      final step = luck == null || ov == null ? null : luck.stepAtAge(ov.age);
      return Positioned(
        left: cw,
        top: ch,
        width: cw * 2,
        height: ch * 2,
        child: Container(
          decoration: BoxDecoration(color: pal.center, border: Border.all(color: pal.centerBorder, width: 0.8)),
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: cw * 2 - 12,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(title ?? side.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                for (final (k, v) in lines)
                  Row(children: [
                    SizedBox(width: 30, child: Text(k, style: TextStyle(fontSize: 9, color: pal.muted))),
                    Expanded(child: Text(v, style: const TextStyle(fontSize: 10))),
                  ]),
                if (bp != null) ...[
                  const SizedBox(height: 4),
                  Text('八字 ${bz.pillarsText(bp)}', key: const ValueKey('dual-bazi-pillars'), style: const TextStyle(fontSize: 10)),
                  Text('十神 ${bz.stemTenGods(bp).join(' ')}', style: TextStyle(fontSize: 9.5, color: pal.ganZhi)),
                  Text(bz.baziLuckText(c), style: TextStyle(fontSize: 9, color: pal.muted)),
                  Text(
                      step == null
                          ? '大運：尚未起運'
                          : '大運：${bz.gz(luck!.pillars[step])}（${luck.ageAt(step)}–${luck.ageAt(step) + 9} 歲）',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                  Text(bz.dayStrengthText(c), style: const TextStyle(fontSize: 9.5)),
                ],
                const SizedBox(height: 4),
                Wrap(spacing: 4, children: [
                  for (final (layer, _) in layers)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                          color: hp.layer(layer), borderRadius: BorderRadius.circular(2)),
                      child: Text(layer,
                          style: TextStyle(fontSize: 8.5, color: hp.onBadge, fontWeight: FontWeight.w700)),
                    ),
                ]),
              ]),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(builder: (context, box) {
      var cw = box.maxWidth / 4;
      if (maxHeight != null && maxHeight! > 200) cw = cw.clamp(0, maxHeight! / 5).toDouble();
      final ch = cw * 1.25;
      return Center(
        child: Container(
        color: pal.board,
        child: SizedBox(
          width: cw * 4,
          height: ch * 4,
          child: Stack(children: [
            for (final p in c.palaces) tile(p, cw, ch),
            center(cw, ch),
            // 這張盤已存的畫筆標註（唯讀；在主盤用畫筆編輯）
            if (strokesOf(side.record).isNotEmpty)
              Positioned.fill(
                key: const ValueKey('dual-annotations'),
                child: IgnorePointer(
                    child: CustomPaint(
                        painter: AnnotationPainter(docOf(side.record).strokes, layers: docOf(side.record).layers))),
              ),
          ]),
        ),
      ));
    });
  }
}
