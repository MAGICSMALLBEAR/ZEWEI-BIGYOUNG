import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'almanac.dart' as alm;
import 'dark_adapt.dart';
import 'perpetual_calendar.dart' as pc;
import 'ziwei.dart' as zw;

/// 1600–2600 年離線萬年曆獨立頁面（一般／命理師雙模式）。
class PerpetualCalendarPage extends StatefulWidget {
  const PerpetualCalendarPage({
    super.key,
    required this.initialProMode,
    required this.onProModeChanged,
    required this.records,
    required this.events,
    required this.hasChart,
    this.almanac,
    this.onCreateChart,
    this.onOpenDailyChart,
    this.onOpenDivination,
    this.onOpenZeri,
    this.onExportIcs,
  });

  final bool initialProMode;
  final Future<void> Function(bool pro) onProModeChanged;
  final List<Map<String, dynamic>> records;
  final List<Map<String, dynamic>> events;
  final bool hasChart;
  final alm.AlmanacTable? almanac;
  final void Function(int y, int m, int d, int hour, int minute)? onCreateChart;
  final void Function(zw.LunarDate lunar)? onOpenDailyChart;
  final VoidCallback? onOpenDivination;
  final VoidCallback? onOpenZeri;
  final Future<void> Function(int year, String ics)? onExportIcs;

  @override
  State<PerpetualCalendarPage> createState() => _PerpetualCalendarPageState();
}

class _PerpetualCalendarPageState extends State<PerpetualCalendarPage> {
  late bool _proMode;
  late int _year;
  late int _month;
  late int _selectedDay;
  int _tab = 0; // 0: 月曆, 1: 節氣, 2: 工具 / (命理師) 2: 找吉日, 3: 命理工具
  String _monthFilter = 'none'; // none | tianshe | huangdao | term | gz
  String _monthGzQuery = '';
  bool _showBirthdays = true;
  bool _showEvents = true;

  // 換算與推算狀態
  late int _convSolarY, _convSolarM, _convSolarD;
  late int _convLunarY, _convLunarM, _convLunarD;
  bool _convLunarLeap = false;
  String _convResult = '';

  late DateTime _diffA, _diffB;
  int _offsetDays = 100;
  late int _ageBaseYear;
  String _ageZodiacFilter = '';

  // 找吉日狀態
  String _yiKeyword = '';
  String _avoidZodiac = '';
  bool _avoidTaboo = true;
  bool _huangDaoOnly = false;
  bool _weekendOnly = false;
  int _auspiciousSpan = 90;
  List<pc.PerpetualDayInfo> _auspiciousHits = const [];

  // 干支反查狀態
  String _gzDay = '甲子';
  String _gzMonth = '';
  String _gzYear = '';
  int _gzStartYear = 1950;
  int _gzEndYear = 2050;
  List<pc.PerpetualDayInfo> _gzHits = const [];

  @override
  void initState() {
    super.initState();
    _proMode = widget.initialProMode;
    final now = DateTime.now();
    _year = now.year.clamp(1600, 2600);
    _month = now.month;
    _selectedDay = now.day;
    _convSolarY = _year;
    _convSolarM = _month;
    _convSolarD = _selectedDay;
    final l = zw.toLunar(_year, _month, _selectedDay);
    _convLunarY = l.year;
    _convLunarM = l.month;
    _convLunarD = l.day;
    _convLunarLeap = l.isLeap;
    _diffA = DateTime(_year, _month, _selectedDay);
    _diffB = _diffA.add(const Duration(days: 100));
    _ageBaseYear = _year;
    _runAuspiciousSearch(initial: true);
  }

  void _setProMode(bool pro) {
    if (_proMode == pro) return;
    setState(() {
      _proMode = pro;
      if (!pro && _tab > 2) _tab = 2;
    });
    widget.onProModeChanged(pro);
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _year = now.year.clamp(1600, 2600);
      _month = now.month;
      _selectedDay = now.day;
      _tab = 0;
    });
  }

  void _stepMonth(int delta) {
    var y = _year;
    var m = _month + delta;
    while (m < 1) {
      y--;
      m += 12;
    }
    while (m > 12) {
      y++;
      m -= 12;
    }
    if (y < 1600 || y > 2600) return;
    final maxD = DateTime(y, m + 1, 0).day;
    setState(() {
      _year = y;
      _month = m;
      if (_selectedDay > maxD) _selectedDay = maxD;
    });
  }

  void _stepSelectedDay(int delta) {
    final next = DateTime(_year, _month, _selectedDay).add(Duration(days: delta));
    if (next.year < 1600 || next.year > 2600) return;
    setState(() {
      _year = next.year;
      _month = next.month;
      _selectedDay = next.day;
    });
  }

  void _jumpToDate(int y, int m, int d) {
    setState(() {
      _year = y.clamp(1600, 2600);
      _month = m;
      _selectedDay = d;
      _tab = 0;
    });
  }

  Future<void> _pickYearMonth() async {
    var y = _year;
    var m = _month;
    final yCtrl = TextEditingController(text: '$y');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('跳轉年月（1600–2600）'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: yCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '西元年',
                helperText: pc.minguoYearLabel(int.tryParse(yCtrl.text) ?? y),
              ),
              onChanged: (v) {
                final parsed = int.tryParse(v);
                if (parsed != null) update(() => y = parsed);
              },
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var mm = 1; mm <= 12; mm++)
                ChoiceChip(
                  label: Text('$mm月'),
                  selected: m == mm,
                  onSelected: (_) => update(() => m = mm),
                ),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('前往')),
          ],
        ),
      ),
    );
    yCtrl.dispose();
    if (ok == true) {
      final targetY = y.clamp(1600, 2600);
      final maxD = DateTime(targetY, m + 1, 0).day;
      setState(() {
        _year = targetY;
        _month = m;
        if (_selectedDay > maxD) _selectedDay = maxD;
      });
    }
  }

  Future<void> _createChartFromDay(pc.PerpetualDayInfo info) async {
    if (widget.onCreateChart == null) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('以 ${info.dateText} 排命盤'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('請選取出生時辰：', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              for (final h in info.hours)
                ListTile(
                  dense: true,
                  title: Text('${zw.zhiChars[h.zhiIndex]}時（${h.range}）'),
                  subtitle: Text('${h.ganZhi} · ${h.tianShen}${h.isHuangDao ? '黃道' : '黑道'}'),
                  onTap: () => Navigator.pop(ctx, h.zhiIndex),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final hour = picked == 0 ? 0 : picked * 2;
    Navigator.of(context).pop();
    widget.onCreateChart!(info.y, info.m, info.d, hour, 0);
  }

  void _runAuspiciousSearch({bool initial = false}) {
    final almTable = widget.almanac;
    if (almTable == null) return;
    final now = DateTime.now();
    final hits = pc.searchAuspiciousDays(
      startY: now.year.clamp(1600, 2600),
      startM: now.month,
      startD: now.day,
      spanDays: _auspiciousSpan,
      almanac: almTable,
      yiKeyword: _yiKeyword,
      avoidZodiac: _avoidZodiac,
      avoidTaboo: _avoidTaboo,
      huangDaoOnly: _huangDaoOnly,
      weekendOnly: _weekendOnly,
    );
    if (initial) {
      _auspiciousHits = hits;
    } else {
      setState(() => _auspiciousHits = hits);
    }
  }

  void _runGanzhiSearch() {
    final hits = pc.searchByGanzhi(
      startYear: _gzStartYear,
      endYear: _gzEndYear,
      dayGz: _gzDay,
      monthGz: _gzMonth,
      yearGz: _gzYear,
      almanac: widget.almanac,
    );
    setState(() => _gzHits = hits);
  }

  bool _matchesMonthFilter(pc.PerpetualDayInfo info) {
    switch (_monthFilter) {
      case 'tianshe':
        return info.isTianShe;
      case 'huangdao':
        return info.isHuangDao;
      case 'term':
        return info.termToday != null;
      case 'gz':
        final q = _monthGzQuery.trim();
        return q.isNotEmpty && info.dayGz.contains(q);
      default:
        return false;
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final primary = FocusManager.instance.primaryFocus;
    if (primary?.context?.widget is EditableText) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft) {
      _stepSelectedDay(-1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight) {
      _stepSelectedDay(1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp) {
      _stepSelectedDay(-7);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown) {
      _stepSelectedDay(7);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.pageUp) {
      _stepMonth(-1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.pageDown) {
      _stepMonth(1);
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && k == LogicalKeyboardKey.keyT) {
      _goToday();
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && k == LogicalKeyboardKey.keyM) {
      _setProMode(!_proMode);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final grid = pc.monthGrid(_year, _month, almanac: widget.almanac);
    final selected = grid.whereType<pc.PerpetualDayInfo>().firstWhere(
          (e) => e.d == _selectedDay,
          orElse: () => pc.dayInfo(_year, _month, _selectedDay, almanac: widget.almanac),
        );
    final marks = pc.monthPersonalMarkers(
      _year,
      _month,
      records: _showBirthdays ? widget.records : const [],
      events: _showEvents ? widget.events : const [],
    );
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final tabs = _proMode
        ? const ['月曆', '24 節氣', '黃曆找吉日', '命理工具']
        : const ['月曆', '24 節氣', '常用工具'];

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('萬年曆'),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SegmentedButton<bool>(
                key: const ValueKey('pcal-mode-toggle'),
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: const [
                  ButtonSegment(value: false, label: Text('一般')),
                  ButtonSegment(value: true, label: Text('命理師')),
                ],
                selected: {_proMode},
                onSelectionChanged: (v) => _setProMode(v.first),
              ),
            ),
            TextButton(
              key: const ValueKey('pcal-today-btn'),
              onPressed: _goToday,
              child: const Text('今天'),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var i = 0; i < tabs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: ValueKey('pcal-tab-$i'),
                      label: Text(tabs[i]),
                      selected: _tab == i,
                      onSelected: (_) => setState(() => _tab = i),
                    ),
                  ),
              ]),
            ),
          ),
          Expanded(
            child: _buildBody(isWide: isWide, grid: grid, selected: selected, marks: marks),
          ),
        ]),
      ),
    );
  }

  Widget _buildBody({
    required bool isWide,
    required List<pc.PerpetualDayInfo?> grid,
    required pc.PerpetualDayInfo selected,
    required Map<int, List<pc.PersonalCalMark>> marks,
  }) {
    if (_tab == 1) return _buildSolarTermsTab();
    if (_proMode && _tab == 2) return _buildAuspiciousTab();
    if ((_proMode && _tab == 3) || (!_proMode && _tab == 2)) return _buildToolsTab();

    if (isWide) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 24),
            child: _buildCalendarPanel(grid, marks),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 14, 24),
            child: _buildDayDetail(selected, marks[selected.d] ?? const []),
          ),
        ),
      ]);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _buildCalendarPanel(grid, marks),
        const SizedBox(height: 10),
        _buildDayDetail(selected, marks[selected.d] ?? const []),
      ]),
    );
  }

  Widget _buildCalendarPanel(
      List<pc.PerpetualDayInfo?> grid, Map<int, List<pc.PersonalCalMark>> marks) {
    final now = DateTime.now();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final firstDay = grid.whereType<pc.PerpetualDayInfo>().first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: '上個月',
              onPressed: () => _stepMonth(-1),
            ),
            Expanded(
              child: InkWell(
                key: const ValueKey('pcal-ym-picker'),
                onTap: _pickYearMonth,
                child: Column(children: [
                  Text('$_year 年 $_month 月（${pc.minguoYearLabel(_year)}）',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text('${firstDay.baziYearGz}年・${firstDay.zodiac}年　點此跳轉年月',
                      style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
                ]),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: '下個月',
              onPressed: () => _stepMonth(1),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        FilterChip(
          visualDensity: VisualDensity.compact,
          label: const Text('親友生日', style: TextStyle(fontSize: 11.5)),
          selected: _showBirthdays,
          onSelected: (v) => setState(() => _showBirthdays = v),
        ),
        FilterChip(
          visualDensity: VisualDensity.compact,
          label: const Text('事件日誌', style: TextStyle(fontSize: 11.5)),
          selected: _showEvents,
          onSelected: (v) => setState(() => _showEvents = v),
        ),
        if (_proMode) ...[
          for (final (k, lbl) in [
            ('tianshe', '天赦日'),
            ('huangdao', '黃道日'),
            ('term', '節氣日'),
            ('gz', '指定日干支'),
          ])
            ChoiceChip(
              visualDensity: VisualDensity.compact,
              label: Text(lbl, style: const TextStyle(fontSize: 11.5)),
              selected: _monthFilter == k,
              onSelected: (s) => setState(() => _monthFilter = s ? k : 'none'),
            ),
        ],
      ]),
      if (_proMode && _monthFilter == 'gz')
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: TextField(
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              labelText: '篩選當月日干支（例：甲子、戊）',
            ),
            onChanged: (v) => setState(() => _monthGzQuery = v),
          ),
        ),
      const SizedBox(height: 6),
      const Row(children: [
        Expanded(child: Center(child: Text('日', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)))),
        Expanded(child: Center(child: Text('一', style: TextStyle(fontWeight: FontWeight.bold)))),
        Expanded(child: Center(child: Text('二', style: TextStyle(fontWeight: FontWeight.bold)))),
        Expanded(child: Center(child: Text('三', style: TextStyle(fontWeight: FontWeight.bold)))),
        Expanded(child: Center(child: Text('四', style: TextStyle(fontWeight: FontWeight.bold)))),
        Expanded(child: Center(child: Text('五', style: TextStyle(fontWeight: FontWeight.bold)))),
        Expanded(child: Center(child: Text('六', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)))),
      ]),
      const SizedBox(height: 4),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: grid.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          childAspectRatio: _proMode ? 0.80 : 0.92,
          crossAxisSpacing: 3,
          mainAxisSpacing: 3,
        ),
        itemBuilder: (context, i) {
          final item = grid[i];
          if (item == null) return const SizedBox.shrink();
          final isSel = item.d == _selectedDay;
          final isToday = item.y == now.year && item.m == now.month && item.d == now.day;
          final hitFilter = _proMode && _matchesMonthFilter(item);
          final dayMarks = marks[item.d] ?? const [];
          final term = item.termToday;
          final subText = term != null
              ? term.name
              : (item.festivals.isNotEmpty ? item.festivals.first : item.lunarShort);
          final subColor = term != null
              ? (term.isJie ? dk(const Color(0xFFB3121B)) : dk(const Color(0xFF14508C)))
              : (item.festivals.isNotEmpty ? dk(const Color(0xFF9C5B10)) : dk(const Color(0xFF6B655D)));

          return InkWell(
            key: ValueKey('pcal-day-${item.d}'),
            onTap: () => setState(() => _selectedDay = item.d),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              decoration: BoxDecoration(
                color: isSel
                    ? (isDark ? const Color(0xFF3E3122) : const Color(0xFFF3E4C8))
                    : hitFilter
                        ? (isDark ? const Color(0xFF1E3727) : const Color(0xFFE3F5E8))
                        : (isDark ? const Color(0xFF1D1D24) : const Color(0xFFFBF8F3)),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSel
                      ? dk(const Color(0xFFB8860B))
                      : isToday
                          ? dk(const Color(0xFF14508C))
                          : (isDark ? const Color(0xFF2D2D36) : const Color(0xFFE6E1D8)),
                  width: isSel || isToday ? 1.5 : 0.8,
                ),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('${item.d}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: item.isWeekend ? dk(const Color(0xFFB3121B)) : null,
                      )),
                  if (item.isTianShe)
                    const Text('★', style: TextStyle(fontSize: 9, color: Color(0xFF107C41))),
                  if (dayMarks.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(left: 2),
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: dayMarks.any((m) => m.isBirthday)
                            ? const Color(0xFFD83B01)
                            : const Color(0xFF14508C),
                        shape: BoxShape.circle,
                      ),
                    ),
                ]),
                Text(subText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: subColor)),
                if (_proMode) ...[
                  Text(item.dayGz,
                      style: TextStyle(fontSize: 9, color: dk(const Color(0xFF6B655D)))),
                  if (item.almanac != null)
                    Text(
                      item.tabooTags.isNotEmpty
                          ? item.tabooTags.first
                          : '${item.almanac!.zhiXing}${item.isHuangDao ? '・黃' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 8.5,
                        color: item.tabooTags.isNotEmpty
                            ? dk(const Color(0xFFB3121B))
                            : (item.isHuangDao
                                ? dk(const Color(0xFF107C41))
                                : dk(const Color(0xFF8A8378))),
                      ),
                    ),
                ],
              ]),
            ),
          );
        },
      ),
    ]);
  }

  Widget _buildDayDetail(pc.PerpetualDayInfo info, List<pc.PersonalCalMark> marks) {
    final a = info.almanac;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                '${info.y}年${info.m}月${info.d}日 星期${info.weekdayName}',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            if (info.moonPhase.isNotEmpty)
              Text(info.moonPhase, style: const TextStyle(fontSize: 12)),
          ]),
          const SizedBox(height: 2),
          Text(
            '${info.minguoText} · 第${info.weekOfYear}週（全年第${info.dayOfYear}天）· ${info.constellation}',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378))),
          ),
          Text(
            '農曆 ${info.lunarFull}（屬${info.zodiac}・${info.lunarMonthDays == 30 ? '大月' : '小月'}）',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: dk(const Color(0xFFF6F1E9)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(info.termProgressText, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          if (info.festivals.isNotEmpty ||
              info.auspiciousTags.isNotEmpty ||
              info.tabooTags.isNotEmpty ||
              info.seasonTag.isNotEmpty ||
              (_proMode && info.baiBaiTags.isNotEmpty)) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final f in info.festivals) _tagChip(f, dk(const Color(0xFF9C5B10))),
              if (_proMode)
                for (final b in info.baiBaiTags) _tagChip(b, dk(const Color(0xFF6B655D))),
              if (info.seasonTag.isNotEmpty) _tagChip(info.seasonTag, dk(const Color(0xFF14508C))),
              for (final g in info.auspiciousTags) _tagChip(g, dk(const Color(0xFF107C41))),
              if (_proMode)
                for (final t in info.tabooTags) _tagChip(t, dk(const Color(0xFFB3121B))),
            ]),
          ],
          if (marks.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final m in marks)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('${m.isBirthday ? '🎂' : '📌'} ${m.label}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: dk(const Color(0xFF14508C)))),
              ),
          ],
          const Divider(height: 18),
          if (!_proMode) ...[
            _kv('今日干支', '${info.baziYearGz}年 ${info.baziMonthGz}月 ${info.dayGz}日'),
            if (a != null) ...[
              _kv('黃曆值日', '${a.zhiXing}日 · ${a.tianShen}${a.isHuangDao ? '黃道' : '黑道'} · ${a.chong} ${a.sha}'),
              _kv('宜', a.yi.join('、'), color: dk(const Color(0xFF107C41))),
              _kv('忌', a.ji.join('、'), color: dk(const Color(0xFFB3121B))),
            ],
            _kv('吉神方位', '財神${info.caiDir} · 喜神${info.xiDir} · 福神${info.fuDir}'),
          ] else ...[
            _kv('八字軌干支', '${info.baziYearGz}年 ${info.baziMonthGz}月 ${info.dayGz}日（立春／交節換）'),
            _kv('農曆軌干支', '${info.lunarYearGz}年 ${info.lunarMonthGz}月 ${info.dayGz}日（正月初一換）'),
            _kv('納音・旬空', '${info.dayNayin} · 日空亡：${info.xunKong}'),
            _kv('二十八宿', '${info.mansionName}（${info.mansionGroup}・${info.mansionLucky ? '吉' : '凶'}）'),
            if (a != null) ...[
              _kv('黃曆值日', '${a.zhiXing}日 · ${a.tianShen}${a.isHuangDao ? '黃道' : '黑道'} · ${a.chong} ${a.sha}'),
              _kv('宜', a.yi.join('、'), color: dk(const Color(0xFF107C41))),
              _kv('忌', a.ji.join('、'), color: dk(const Color(0xFFB3121B))),
            ],
            _kv('吉神方位', '財神${info.caiDir} · 喜神${info.xiDir} · 福神${info.fuDir}'),
            _kv('貴人／太歲', '陽貴${info.yangGui} · 陰貴${info.yinGui} · 太歲${info.taisuiDir}（歲破${info.suipoDir}）'),
            _kv('胎神占方', info.taishen),
            _kv('彭祖百忌', info.pengzu),
            const SizedBox(height: 8),
            const Text('五鼠遁十二時辰', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: info.hours.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 1.95,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemBuilder: (_, idx) {
                final h = info.hours[idx];
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: h.hasSolarTerm
                          ? dk(const Color(0xFFB3121B))
                          : (h.isHuangDao ? dk(const Color(0xFF107C41)) : dk(const Color(0xFFD6D0C4))),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${zw.zhiChars[h.zhiIndex]}時 ${h.ganZhi}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      Text('${h.range}・${h.tianShen}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            color: h.isHuangDao ? dk(const Color(0xFF107C41)) : dk(const Color(0xFF8A8378)),
                          )),
                      if (h.hasSolarTerm)
                        Text('★${h.solarTermText}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 9, color: dk(const Color(0xFFB3121B)))),
                    ],
                  ),
                );
              },
            ),
          ],
          const Divider(height: 18),
          Wrap(spacing: 8, runSpacing: 6, children: [
            if (widget.onCreateChart != null)
              FilledButton.icon(
                key: const ValueKey('pcal-create-chart'),
                icon: const Icon(Icons.auto_fix_high, size: 16),
                label: const Text('以此日排新盤'),
                onPressed: () => _createChartFromDay(info),
              ),
            if (widget.hasChart && widget.onOpenDailyChart != null)
              OutlinedButton.icon(
                key: const ValueKey('pcal-open-daily'),
                icon: const Icon(Icons.today, size: 16),
                label: const Text('看此日流日'),
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onOpenDailyChart!(info.lunar);
                },
              ),
            if (widget.onOpenDivination != null)
              OutlinedButton.icon(
                icon: const Icon(Icons.auto_awesome, size: 16),
                label: const Text('紫微占卦'),
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onOpenDivination!();
                },
              ),
            if (widget.hasChart && widget.onOpenZeri != null)
              OutlinedButton.icon(
                icon: const Icon(Icons.event_available, size: 16),
                label: const Text('開擇日'),
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onOpenZeri!();
                },
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _buildSolarTermsTab() {
    final rows = pc.yearSolarTerms(_year);
    final now = DateTime.now();
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        IconButton(icon: const Icon(Icons.chevron_left), onPressed: _year > 1600 ? () => setState(() => _year--) : null),
        Expanded(
          child: Text('$_year 年（${pc.minguoYearLabel(_year)}）二十四節氣',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        IconButton(icon: const Icon(Icons.chevron_right), onPressed: _year < 2600 ? () => setState(() => _year++) : null),
        if (_proMode && widget.onExportIcs != null)
          OutlinedButton.icon(
            key: const ValueKey('pcal-export-ics'),
            icon: const Icon(Icons.calendar_month_outlined, size: 16),
            label: const Text('匯出 .ics'),
            onPressed: () => widget.onExportIcs!(_year, pc.buildTermsIcs(_year)),
          ),
      ]),
      const SizedBox(height: 4),
      Text('時區為東八區（UTC+8），點擊任一節氣可直接跳至該月月曆。紅色標記為八字換月「節」。',
          style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
      const SizedBox(height: 8),
      for (final r in rows)
        Card(
          child: ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: r.term.isJie ? dk(const Color(0xFFB3121B)) : dk(const Color(0xFF14508C)),
              child: Text(r.term.isJie ? '節' : '氣',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
            title: Text('${r.term.name}　${r.dateText} ${r.timeText}',
                style: TextStyle(
                  fontWeight: r.term.at.year == now.year && r.term.at.isAfter(now) ? FontWeight.w800 : FontWeight.w600,
                )),
            subtitle: Text('農曆 ${r.lunarText} · 黃經 ${r.term.longitude}°'),
            onTap: () => _jumpToDate(r.term.at.year, r.term.at.month, r.term.at.day),
          ),
        ),
    ]);
  }

  Widget _buildAuspiciousTab() => ListView(padding: const EdgeInsets.all(14), children: [
        const Text('純黃曆條件找吉日（不綁命盤）', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final kw in ['', '嫁娶', '入宅', '開市', '交易', '簽約', '出行', '動土', '求醫', '天赦日'])
            ChoiceChip(
              label: Text(kw.isEmpty ? '全部吉日' : kw),
              selected: _yiKeyword == kw,
              onSelected: (_) {
                setState(() => _yiKeyword = kw);
                _runAuspiciousSearch();
              },
            ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _avoidZodiac,
              decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), labelText: '避沖生肖'),
              items: [
                const DropdownMenuItem(value: '', child: Text('不限生肖')),
                for (final z in pc.zodiacAgeTable(_year, maxAge: 12))
                  DropdownMenuItem(value: z.zodiac, child: Text('避沖屬${z.zodiac}')),
              ],
              onChanged: (v) {
                setState(() => _avoidZodiac = v ?? '');
                _runAuspiciousSearch();
              },
            ),
          ),
          const SizedBox(width: 8),
          DropdownButton<int>(
            value: _auspiciousSpan,
            items: const [
              DropdownMenuItem(value: 30, child: Text('未來 30 天')),
              DropdownMenuItem(value: 90, child: Text('未來 90 天')),
              DropdownMenuItem(value: 180, child: Text('未來 180 天')),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _auspiciousSpan = v);
              _runAuspiciousSearch();
            },
          ),
        ]),
        Wrap(spacing: 8, children: [
          FilterChip(
            label: const Text('避開四離四絕／楊公／三娘等忌日'),
            selected: _avoidTaboo,
            onSelected: (v) {
              setState(() => _avoidTaboo = v);
              _runAuspiciousSearch();
            },
          ),
          FilterChip(
            label: const Text('僅限黃道日'),
            selected: _huangDaoOnly,
            onSelected: (v) {
              setState(() => _huangDaoOnly = v);
              _runAuspiciousSearch();
            },
          ),
          FilterChip(
            label: const Text('僅限週末'),
            selected: _weekendOnly,
            onSelected: (v) {
              setState(() => _weekendOnly = v);
              _runAuspiciousSearch();
            },
          ),
        ]),
        const SizedBox(height: 8),
        Text('找到 ${_auspiciousHits.length} 天（點選前往該日詳情）：',
            style: TextStyle(fontSize: 12.5, color: dk(const Color(0xFF8A8378)))),
        const SizedBox(height: 6),
        for (final h in _auspiciousHits)
          Card(
            child: ListTile(
              dense: true,
              title: Text('${h.dateText}（週${h.weekdayName}）· ${h.lunarFull} · ${h.dayGz}日'),
              subtitle: Text(
                  '${h.almanac?.summary ?? ''}${h.isTianShe ? ' ★天赦日' : ''}\n宜：${h.almanac?.yi.take(8).join('、') ?? ''}'),
              onTap: () => _jumpToDate(h.y, h.m, h.d),
            ),
          ),
      ]);

  Widget _buildToolsTab() {
    final diff = pc.daysBetween(_diffA, _diffB);
    final shifted = pc.offsetDate(_diffA.year, _diffA.month, _diffA.day, _offsetDays);
    final shiftedInfo = pc.dayInfo(shifted.year, shifted.month, shifted.day, almanac: widget.almanac);
    final ages = pc.zodiacAgeTable(_ageBaseYear, maxAge: 90)
        .where((r) => _ageZodiacFilter.isEmpty || r.zodiac == _ageZodiacFilter)
        .toList();

    return ListView(padding: const EdgeInsets.all(14), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('國曆 ⇄ 農曆雙向換算', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextFormField(
                  initialValue: '$_convSolarY',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(isDense: true, labelText: '國曆年'),
                  onChanged: (v) => _convSolarY = int.tryParse(v) ?? _convSolarY,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  initialValue: '$_convSolarM',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(isDense: true, labelText: '月'),
                  onChanged: (v) => _convSolarM = int.tryParse(v) ?? _convSolarM,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  initialValue: '$_convSolarD',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(isDense: true, labelText: '日'),
                  onChanged: (v) => _convSolarD = int.tryParse(v) ?? _convSolarD,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  try {
                    final l = zw.toLunar(_convSolarY, _convSolarM, _convSolarD);
                    setState(() {
                      _convLunarY = l.year;
                      _convLunarM = l.month;
                      _convLunarD = l.day;
                      _convLunarLeap = l.isLeap;
                      _convResult =
                          '國曆 $_convSolarY-${_convSolarM.toString().padLeft(2, '0')}-${_convSolarD.toString().padLeft(2, '0')} ＝ 農曆 ${l.year}年${pc.lunarMonthText(l.month, l.isLeap)}${pc.lunarDayText(l.day)}';
                    });
                  } catch (e) {
                    setState(() => _convResult = '國曆日期無效：$e');
                  }
                },
                child: const Text('轉農曆'),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextFormField(
                  initialValue: '$_convLunarY',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(isDense: true, labelText: '農曆年'),
                  onChanged: (v) => _convLunarY = int.tryParse(v) ?? _convLunarY,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  initialValue: '$_convLunarM',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(isDense: true, labelText: '月'),
                  onChanged: (v) => _convLunarM = int.tryParse(v) ?? _convLunarM,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  initialValue: '$_convLunarD',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(isDense: true, labelText: '日'),
                  onChanged: (v) => _convLunarD = int.tryParse(v) ?? _convLunarD,
                ),
              ),
              FilterChip(
                label: const Text('閏月'),
                selected: _convLunarLeap,
                onSelected: (v) => setState(() => _convLunarLeap = v),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: () {
                  try {
                    final s = zw.solarFromLunar(_convLunarY, _convLunarM, _convLunarD, leap: _convLunarLeap);
                    setState(() {
                      _convSolarY = s.year;
                      _convSolarM = s.month;
                      _convSolarD = s.day;
                      _convResult =
                          '農曆 $_convLunarY年${pc.lunarMonthText(_convLunarM, _convLunarLeap)}${pc.lunarDayText(_convLunarD)} ＝ 國曆 ${s.year}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}';
                    });
                  } catch (e) {
                    setState(() => _convResult = '此農曆日期不存在（請檢查是否該年無此閏月或小月無三十）');
                  }
                },
                child: const Text('轉國曆'),
              ),
            ]),
            if (_convResult.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: Text(_convResult, style: const TextStyle(fontWeight: FontWeight.w600))),
                TextButton(
                  onPressed: () => _jumpToDate(_convSolarY, _convSolarM, _convSolarD),
                  child: const Text('看該日'),
                ),
              ]),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('日期間隔與天數推算', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              OutlinedButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _diffA,
                    firstDate: DateTime(1600),
                    lastDate: DateTime(2600),
                  );
                  if (d != null) setState(() => _diffA = d);
                },
                child: Text('基準日 ${_diffA.year}-${_diffA.month}-${_diffA.day}'),
              ),
              OutlinedButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _diffB,
                    firstDate: DateTime(1600),
                    lastDate: DateTime(2600),
                  );
                  if (d != null) setState(() => _diffB = d);
                },
                child: Text('目標日 ${_diffB.year}-${_diffB.month}-${_diffB.day}'),
              ),
              Text('相差 $diff 天', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              SizedBox(
                width: 120,
                child: TextFormField(
                  initialValue: '$_offsetDays',
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  decoration: const InputDecoration(isDense: true, labelText: '前後推算天數'),
                  onChanged: (v) => setState(() => _offsetDays = int.tryParse(v) ?? _offsetDays),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${shiftedInfo.dateText}（週${shiftedInfo.weekdayName}）· ${shiftedInfo.lunarFull} · ${shiftedInfo.dayGz}日'),
              ),
              TextButton(
                onPressed: () => _jumpToDate(shiftedInfo.y, shiftedInfo.m, shiftedInfo.d),
                child: const Text('前往'),
              ),
            ]),
          ]),
        ),
      ),
      if (_proMode) ...[
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('干支反查日期（1600–2600）', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _gzYear,
                    decoration: const InputDecoration(isDense: true, labelText: '年柱（可空）', hintText: '丙午'),
                    onChanged: (v) => _gzYear = v,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextFormField(
                    initialValue: _gzMonth,
                    decoration: const InputDecoration(isDense: true, labelText: '月柱（可空）', hintText: '己亥'),
                    onChanged: (v) => _gzMonth = v,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextFormField(
                    initialValue: _gzDay,
                    decoration: const InputDecoration(isDense: true, labelText: '日柱（例 甲子）'),
                    onChanged: (v) => _gzDay = v,
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    initialValue: '$_gzStartYear',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true, labelText: '起始年'),
                    onChanged: (v) => _gzStartYear = int.tryParse(v) ?? _gzStartYear,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextFormField(
                    initialValue: '$_gzEndYear',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true, labelText: '結束年'),
                    onChanged: (v) => _gzEndYear = int.tryParse(v) ?? _gzEndYear,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _runGanzhiSearch, child: const Text('反查')),
              ]),
              if (_gzHits.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('符合 ${_gzHits.length} 筆（最多顯示 50 筆）：', style: const TextStyle(fontSize: 12)),
                for (final h in _gzHits.take(20))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${h.dateText}（${h.lunarFull}）'),
                    subtitle: Text('${h.baziYearGz}年 ${h.baziMonthGz}月 ${h.dayGz}日'),
                    onTap: () => _jumpToDate(h.y, h.m, h.d),
                  ),
              ],
            ]),
          ),
        ),
      ],
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('生肖／虛歲／實歲／民國速查表（基準 $_ageBaseYear 年）',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              DropdownButton<String>(
                value: _ageZodiacFilter,
                items: [
                  const DropdownMenuItem(value: '', child: Text('全部生肖')),
                  for (final z in pc.zodiacAgeTable(_year, maxAge: 12))
                    DropdownMenuItem(value: z.zodiac, child: Text('屬${z.zodiac}')),
                ],
                onChanged: (v) => setState(() => _ageZodiacFilter = v ?? ''),
              ),
            ]),
            const SizedBox(height: 6),
            for (final r in ages.take(36))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '虛歲 ${r.xuAge.toString().padLeft(2)} 歲（實歲 ${r.realAge}）｜${r.year} 年・${r.minguo}・${r.ganZhi}年・屬${r.zodiac}',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
          ]),
        ),
      ),
    ]);
  }

  Widget _kv(String label, String value, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 78,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: dk(const Color(0xFF8A8378)))),
          ),
          Expanded(
            child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: color)),
          ),
        ]),
      );

  Widget _tagChip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      );
}
