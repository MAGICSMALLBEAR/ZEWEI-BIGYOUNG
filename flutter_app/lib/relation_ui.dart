// 合盤與關係擴充的畫面：文字與盤面標記元件、宮位飛入頁（正查／反查）、人物入盤頁、關係判讀卡（0.58.0）。
// 與 PWA mobile/app.js openCrossFly／openPeopleBoard 同一套規則（規劃：docs/新功能規劃_合盤與關係_2026-11-27.md）。
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'board_style.dart';
import 'dual_chart_ui.dart';
import 'kb.dart';
import 'relation.dart';
import 'ziwei.dart' as zw;

/// 合盤前提（簡少年 Ch21、吳明光第 21 與 25 節）
const String relationPremise = '合盤前提：彼此有密切互動才成立（簡少年 Ch21、吳明光第 21 與 25 節）。';

/// 「化祿(天梁)→福德」，忌加「（沖X）」；星不在盤上為「—」
String hitText(FlyHit h) =>
    '化${h.hua}(${h.star})→${h.toPalace.isEmpty ? '—' : zw.pn(h.toPalace)}${h.clashPalace.isEmpty ? '' : '（沖${zw.pn(h.clashPalace)}）'}';

/// 來源說明：「生年（年柱 壬申）」「本命夫妻（庚午）」「大限命宮＝本命田宅（癸巳）」
String flySourceText(FlySource s) {
  if (s.isTaisui) return '生年（${s.level}柱 ${s.gan}${s.zhi}）';
  final name = zw.pn(s.palace);
  if (s.layer == '本命') return '本命$name（${s.gan}${s.zhi}）';
  return '${s.year ?? ''}${s.layer}$name＝本命${zw.pn(s.natalPalace)}（${s.gan}${s.zhi}）';
}

/// 一句話摘要：「A 本命夫妻（庚午）→ B：地支落 B 田宅（天府）；化祿(太陽)→命宮、…」
String crossSummary(CrossResult r, String src, String dst) {
  final land = '地支落$dst${zw.pn(r.landPalace)}${r.landStars.isEmpty ? '（空宮）' : '（${r.landStars.join('')}）'}';
  final flies = [for (final h in r.hits) hitText(h)].join('、');
  final period = r.periodHits.isEmpty ? '' : '；流年四化：${[for (final h in r.periodHits) hitText(h)].join('、')}';
  return '$src ${flySourceText(r.source)} → $dst：$land；$flies$period';
}

/// 盤面上的標記小牌（雙人看盤、人物入盤共用）
class BoardMarkChips extends StatelessWidget {
  const BoardMarkChips({super.key, required this.marks, required this.settings, this.maxPeople = 3});

  final List<BoardMark> marks;
  final Map<String, dynamic> settings;
  final int maxPeople;

  @override
  Widget build(BuildContext context) {
    if (marks.isEmpty) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hp = huaPaletteOf(settings, dark);
    final pal = boardPalette(themeOf(settings), dark);
    Widget chip(String text, Color bg, Color fg, {Color? border}) => Container(
          margin: const EdgeInsets.only(left: 1, top: 1),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(2),
            border: border == null ? null : Border.all(color: border, width: 0.8),
          ),
          child: Text(text, style: TextStyle(fontSize: 7, color: fg, fontWeight: FontWeight.w700)),
        );
    final people = marks.where((m) => m.kind == 'person').toList();
    return Wrap(alignment: WrapAlignment.start, children: [
      for (final m in marks)
        if (m.kind == 'land')
          chip('${m.text}落', pal.tile, hp.label('大限'), border: hp.label('大限'))
        else if (m.kind == 'hua')
          chip('${m.who}${m.hua}', hp.hua(m.hua), hp.onBadge)
        else if (m.kind == 'clash')
          chip('${m.who}沖', pal.tile, hp.hua('忌'), border: hp.hua('忌')),
      for (final m in people.take(people.length > maxPeople + 1 ? maxPeople : people.length))
        chip(m.text.characters.take(3).toString(), pal.selfBg, pal.palaceName, border: pal.selfRing),
      if (people.length > maxPeople + 1) chip('+${people.length - maxPeople}', pal.tile, pal.muted, border: pal.border),
    ]);
  }
}

/// 從命盤庫多選（搜尋姓名、日期、分類、關係；可全選搜尋結果）
Future<List<Map<String, dynamic>>?> pickRecords(
  BuildContext context,
  List<Map<String, dynamic>> records,
  String Function(Map<String, dynamic>) label, {
  String title = '選擇命盤',
  Set<String> exclude = const {},
  int? max,
}) {
  final q = TextEditingController();
  final chosen = <String>{};
  return showModalBottomSheet<List<Map<String, dynamic>>>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
      final kw = q.text.trim();
      final list = records
          .where((r) => !exclude.contains(memberKey(r)))
          .where((r) =>
              kw.isEmpty || '${label(r)} ${r['date']} ${r['category'] ?? ''} ${r['relationship'] ?? ''}'.contains(kw))
          .toList();
      final full = max != null && chosen.length >= max;
      return SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(children: [
                Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                TextButton(
                  key: const ValueKey('rel-pick-all'),
                  onPressed: list.isEmpty
                      ? null
                      : () => setSheet(() {
                            for (final r in list) {
                              if (max != null && chosen.length >= max) break;
                              chosen.add(memberKey(r));
                            }
                          }),
                  child: const Text('全選結果'),
                ),
                FilledButton(
                  key: const ValueKey('rel-pick-done'),
                  onPressed: chosen.isEmpty
                      ? null
                      : () => Navigator.pop(ctx, [
                            for (final r in records)
                              if (chosen.contains(memberKey(r))) r
                          ]),
                  child: Text('加入 ${chosen.length}'),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const ValueKey('rel-pick-search'),
                controller: q,
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search), hintText: '搜尋姓名、日期、分類、關係', isDense: true),
                onChanged: (_) => setSheet(() {}),
              ),
            ),
            if (max != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('最多 $max 人', style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
              ),
            if (list.isEmpty)
              const Padding(padding: EdgeInsets.all(24), child: Text('命盤庫沒有符合的命盤；先在主畫面儲存命盤。')),
            Expanded(
              child: ListView(children: [
                for (final r in list)
                  CheckboxListTile(
                    key: ValueKey('rel-pick-${memberKey(r)}'),
                    dense: true,
                    value: chosen.contains(memberKey(r)),
                    title: Text(label(r)),
                    subtitle: Text('${r['date']} ${r['time']} ${r['gender']}'
                        '${(r['relationship'] ?? '').toString().isEmpty ? '' : '・${r['relationship']}'}'),
                    onChanged: (v) => setSheet(() {
                      final k = memberKey(r);
                      if (v == true && !full) {
                        chosen.add(k);
                      } else {
                        chosen.remove(k);
                      }
                    }),
                  ),
              ]),
            ),
          ]),
        ),
      );
    }),
  );
}

/// 命盤庫紀錄 → 成員（排不出盤回傳 null）；關係類型依紀錄的「關係」欄位
RelMember? memberOfRecord(Map<String, dynamic> r, zw.Chart? Function(Map<String, dynamic>) chartOf,
    String Function(Map<String, dynamic>) label) {
  final c = chartOf(r);
  if (c == null) return null;
  return RelMember(memberKey(r), label(r), c, type: relationTypeOf(r['relationship']?.toString()));
}

const List<String> _sourcePalaces = ['生年', ...zw.palaceNames];
const Color _muted = Color(0xFF8A8378);

/// 宮位飛入：某人的某一宮（或生年）對多位對象；反查誰飛入某人的某一宮
class CrossFlyPage extends StatefulWidget {
  const CrossFlyPage({
    super.key,
    required this.me,
    required this.records,
    required this.chartOf,
    required this.settings,
    required this.initialYear,
    required this.recordLabel,
    this.onSettings,
  });

  final RelMember me;
  final List<Map<String, dynamic>> records;
  final zw.Chart? Function(Map<String, dynamic>) chartOf;
  final Map<String, dynamic> settings;
  final int initialYear;
  final String Function(Map<String, dynamic>) recordLabel;
  final void Function(Map<String, dynamic> patch)? onSettings;

  @override
  State<CrossFlyPage> createState() => _CrossFlyPageState();
}

class _CrossFlyPageState extends State<CrossFlyPage> {
  late RelMember source = widget.me;
  String palace = '命宮';
  String layer = '本命';
  late int year = widget.initialYear;
  final targets = <RelMember>[];
  // 反查
  late String target = widget.me.id;
  String inPalace = '命宮';
  final huas = <String>{'祿', '忌'};

  @override
  void initState() {
    super.initState();
    final keys = (widget.settings['relationCrossTargets'] as List?)?.map((e) => '$e').toList() ?? const <String>[];
    for (final k in keys) {
      final r = widget.records.where((x) => memberKey(x) == k).firstOrNull;
      final m = r == null ? null : memberOfRecord(r, widget.chartOf, widget.recordLabel);
      if (m != null && m.id != widget.me.id) targets.add(m);
    }
  }

  void _saveTargets() => widget.onSettings?.call({
        'relationCrossTargets': [for (final t in targets) t.id]
      });

  Future<void> _addTargets() async {
    final picked = await pickRecords(context, widget.records, widget.recordLabel,
        title: '加入對象', exclude: {widget.me.id, for (final t in targets) t.id});
    if (picked == null || !mounted) return;
    setState(() {
      for (final r in picked) {
        final m = memberOfRecord(r, widget.chartOf, widget.recordLabel);
        if (m != null) targets.add(m);
      }
    });
    _saveTargets();
  }

  Future<void> _changeSource() async {
    final picked = await pickRecords(context, widget.records, widget.recordLabel, title: '換來源（選一人）', max: 1);
    if (picked == null || picked.isEmpty || !mounted) return;
    final m = memberOfRecord(picked.first, widget.chartOf, widget.recordLabel);
    if (m != null) setState(() => source = m);
  }

  /// 成員：來源（換過人時）、目前命盤、對象
  List<RelMember> get _all => [
        if (source.id != widget.me.id) source,
        widget.me,
        for (final t in targets)
          if (t.id != source.id) t,
      ];

  Widget _choice<T>(String label, T value, List<T> items, String Function(T) text, void Function(T) on, {Key? key}) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(width: 4),
        DropdownButton<T>(
          key: key,
          value: value,
          isDense: true,
          items: [for (final x in items) DropdownMenuItem(value: x, child: Text(text(x)))],
          onChanged: (v) {
            if (v != null) setState(() => on(v));
          },
        ),
      ]);

  Widget _yearPicker() => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: '前一年',
            key: const ValueKey('cross-year-prev'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => year--)),
        Text('$year', key: const ValueKey('cross-year')),
        IconButton(
            tooltip: '後一年',
            key: const ValueKey('cross-year-next'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() => year++)),
      ]);

  Widget _hitLine(FlyHit h) => Text(hitText(h),
      style: TextStyle(fontSize: 12.5, height: 1.45, fontWeight: h.key ? FontWeight.w700 : FontWeight.w400));

  Widget _row(CrossRow row) {
    final r = row.result;
    final type = relationTypeById(row.type);
    return Card(
      key: ValueKey('cross-row-${row.id}'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${row.label}（${type.label}）', style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('看重：${type.palaces.map(zw.pn).join('、')}', style: const TextStyle(fontSize: 11, color: _muted)),
          ]),
          if (r == null)
            Text(layer == '本命' ? '找不到這一宮' : '$year 年不在${source.label}的大限範圍內（或尚未出生）',
                style: const TextStyle(fontSize: 12))
          else ...[
            Text('地支落對方${zw.pn(r.landPalace)}${r.landStars.isEmpty ? '（空宮）' : '（${r.landStars.join('')}）'}',
                style: TextStyle(fontSize: 12.5, fontWeight: r.landKey ? FontWeight.w700 : FontWeight.w400)),
            for (final h in r.hits) _hitLine(h),
            if (r.periodHits.isNotEmpty) ...[
              const Text('流年四化：', style: TextStyle(fontSize: 12, color: _muted)),
              for (final h in r.periodHits) _hitLine(h),
            ],
          ],
        ]),
      ),
    );
  }

  Widget _forward() {
    final rows = crossTable(source.chart, [
      for (final m in _all)
        if (m.id != source.id) m
    ], palace: palace, layer: layer, year: year);
    return ListView(padding: const EdgeInsets.all(12), children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
        ActionChip(
          key: const ValueKey('cross-source'),
          avatar: const Icon(Icons.person_outline, size: 16),
          label: Text('來源：${source.label}'),
          onPressed: _changeSource,
        ),
        if (source.id != widget.me.id)
          TextButton(onPressed: () => setState(() => source = widget.me), child: const Text('改回目前命盤')),
        _choice('宮位', palace, _sourcePalaces, (x) => x == '生年' ? '生年（太歲入卦）' : zw.pn(x), (v) => palace = v,
            key: const ValueKey('cross-palace')),
        if (palace != '生年') _choice('層', layer, relLayers, (x) => x, (v) => layer = v, key: const ValueKey('cross-layer')),
        if (palace != '生年' && layer != '本命') _yearPicker(),
      ]),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Text('對象：', style: TextStyle(fontSize: 12, color: _muted)),
        for (final t in targets)
          InputChip(
            key: ValueKey('cross-target-${t.id}'),
            label: Text(t.label, style: const TextStyle(fontSize: 12)),
            deleteIcon: Icon(Icons.close, size: 16, key: ValueKey('cross-target-del-${t.id}')),
            onDeleted: () {
              setState(() => targets.remove(t));
              _saveTargets();
            },
          ),
        ActionChip(
            key: const ValueKey('cross-add'),
            avatar: const Icon(Icons.add, size: 16),
            label: const Text('加入對象'),
            onPressed: _addTargets),
      ]),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Text('$relationPremise粗體＝落在該對象關係類型看重的宮位（關係類型依命盤庫的「關係」欄位）。',
            style: TextStyle(fontSize: 11, color: _muted)),
      ),
      if (rows.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Text('先加入對象（從命盤庫選，可多選）。'))
      else
        for (final row in rows) _row(row),
    ]);
  }

  Widget _backward() {
    final members = _all;
    if (!members.any((m) => m.id == target)) target = widget.me.id;
    final list = incoming(members, target, inPalace,
        huas: [
          for (final h in relHua)
            if (huas.contains(h)) h
        ],
        layer: layer,
        year: year);
    final byPerson = <String, List<IncomingHit>>{};
    for (final x in list) {
      byPerson.putIfAbsent(x.label, () => []).add(x);
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
        _choice('誰的', target, [for (final m in members) m.id], (id) => members.firstWhere((m) => m.id == id).label,
            (v) => target = v,
            key: const ValueKey('back-target')),
        _choice('宮位', inPalace, zw.palaceNames, zw.pn, (v) => inPalace = v, key: const ValueKey('back-palace')),
        _choice('來源層', layer, relLayers, (x) => x, (v) => layer = v, key: const ValueKey('back-layer')),
        if (layer != '本命') _yearPicker(),
      ]),
      Wrap(spacing: 6, children: [
        for (final h in relHua)
          FilterChip(
            key: ValueKey('back-hua-$h'),
            label: Text('化$h'),
            selected: huas.contains(h),
            onSelected: (v) => setState(() => v ? huas.add(h) : huas.remove(h)),
          ),
      ]),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Text('列出其他人的生年與十二宮宮干，化星進入（或化忌沖）這一宮的情形。成員＝目前命盤與正查頁的對象。',
            style: TextStyle(fontSize: 11, color: _muted)),
      ),
      if (members.length < 2)
        const Padding(padding: EdgeInsets.all(24), child: Text('先在「正查」加入對象。'))
      else if (list.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Text('沒有人的化星進入或沖這一宮。'))
      else
        for (final e in byPerson.entries)
          Card(
            key: ValueKey('back-person-${e.key}'),
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                for (final x in e.value)
                  Text('${flySourceText(x.source)}：${hitText(x.hit)}${x.via == 'clash' ? '　← 沖' : ''}',
                      style: const TextStyle(fontSize: 12.5, height: 1.45)),
              ]),
            ),
          ),
    ]);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('宮位飛入'),
            bottom: const TabBar(tabs: [
              Tab(key: ValueKey('cross-tab-forward'), text: '正查：飛入誰'),
              Tab(key: ValueKey('cross-tab-back'), text: '反查：誰飛入'),
            ]),
          ),
          body: SafeArea(child: TabBarView(children: [_forward(), _backward()])),
        ),
      );
}

const int peopleBoardMax = 12;

/// 人物入盤：命盤庫裡的人依太歲入卦（年→月→日→時）落在中心盤的哪一宮
class PeopleBoardPage extends StatefulWidget {
  const PeopleBoardPage({
    super.key,
    required this.center,
    required this.centerKey,
    required this.records,
    required this.chartOf,
    required this.settings,
    required this.initialYear,
    required this.recordLabel,
    this.onSettings,
  });

  final DualSide center;
  final String centerKey;
  final List<Map<String, dynamic>> records;
  final zw.Chart? Function(Map<String, dynamic>) chartOf;
  final Map<String, dynamic> settings;
  final int initialYear;
  final String Function(Map<String, dynamic>) recordLabel;
  final void Function(Map<String, dynamic> patch)? onSettings;

  @override
  State<PeopleBoardPage> createState() => _PeopleBoardPageState();
}

class _PeopleBoardPageState extends State<PeopleBoardPage> {
  final people = <RelMember>[];
  String? picked;
  bool reverse = false;

  @override
  void initState() {
    super.initState();
    final all = widget.settings['relationPeople'];
    final keys = all is Map ? ((all[widget.centerKey] as List?)?.map((e) => '$e').toList() ?? const <String>[]) : const <String>[];
    for (final k in keys) {
      final r = widget.records.where((x) => memberKey(x) == k).firstOrNull;
      final m = r == null ? null : memberOfRecord(r, widget.chartOf, widget.recordLabel);
      if (m != null && people.length < peopleBoardMax) people.add(m);
    }
  }

  void _save() {
    final all = widget.settings['relationPeople'];
    final next = <String, dynamic>{if (all is Map) ...all.map((k, v) => MapEntry('$k', v))};
    next[widget.centerKey] = [for (final p in people) p.id];
    widget.onSettings?.call({'relationPeople': next});
  }

  Future<void> _add() async {
    final left = peopleBoardMax - people.length;
    if (left <= 0) return;
    final list = await pickRecords(context, widget.records, widget.recordLabel,
        title: '加入人物', exclude: {widget.centerKey, for (final p in people) p.id}, max: left);
    if (list == null || !mounted) return;
    setState(() {
      for (final r in list) {
        final m = memberOfRecord(r, widget.chartOf, widget.recordLabel);
        if (m != null && people.length < peopleBoardMax) people.add(m);
      }
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.center.chart;
    final onBoard = peopleOnBoard(c, people);
    final sel = onBoard.where((p) => p.id == picked).firstOrNull;
    final marks = [
      ...personMarks(onBoard),
      if (sel != null) ...marksOf(sel.result).where((m) => m.kind != 'land'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('人物入盤')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(8), children: [
          DualBoard(
            key: const ValueKey('people-board'),
            side: widget.center,
            year: widget.initialYear,
            selected: sel?.result.land,
            showBazi: false,
            settings: widget.settings,
            marks: marks,
            onTap: (i) {
              final here = onBoard.where((p) => p.result.land == i).toList();
              if (here.isEmpty) return;
              final at = here.indexWhere((p) => p.id == picked);
              setState(() => picked = here[(at + 1) % here.length].id);
            },
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Text('$relationPremise依簡少年 Ch21：先帶生肖（地支落在你的哪一宮），再帶天干（四化飛入你的盤）。點宮位或名字看細節。',
                style: TextStyle(fontSize: 11, color: _muted)),
          ),
          Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final p in onBoard)
              InputChip(
                key: ValueKey('people-chip-${p.id}'),
                label: Text('${p.label}・${zw.pn(p.result.landPalace)}', style: const TextStyle(fontSize: 12)),
                deleteIcon: Icon(Icons.close, size: 16, key: ValueKey('people-del-${p.id}')),
                selected: picked == p.id,
                onSelected: (v) => setState(() => picked = v ? p.id : null),
                onDeleted: () {
                  setState(() {
                    people.removeWhere((m) => m.id == p.id);
                    if (picked == p.id) picked = null;
                  });
                  _save();
                },
              ),
            if (people.length < peopleBoardMax)
              ActionChip(
                  key: const ValueKey('people-add'),
                  avatar: const Icon(Icons.person_add_alt, size: 16),
                  label: Text('加入人物（${people.length}/$peopleBoardMax）'),
                  onPressed: _add),
            FilterChip(
              key: const ValueKey('people-reverse'),
              label: const Text('我在他們盤上'),
              selected: reverse,
              onSelected: (v) => setState(() => reverse = v),
            ),
          ]),
          const SizedBox(height: 6),
          if (sel != null && !reverse)
            Card(
              key: const ValueKey('people-detail'),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(crossSummary(sel.result, sel.label, '你'), style: const TextStyle(fontSize: 12.5, height: 1.5)),
              ),
            ),
          if (reverse)
            for (final m in people)
              Card(
                key: ValueKey('people-reverse-${m.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(crossSummary(taisuiInto(c, m.chart), widget.center.name, m.label),
                      style: const TextStyle(fontSize: 12.5, height: 1.5)),
                ),
              ),
          if (people.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Text('從命盤庫加入家人、伴侶或同事（最多 12 人）。')),
        ]),
      ),
    );
  }
}


// ================================================================ 關係判讀卡（0.58.0）
String _fmt(Object? v) {
  final d = (v as num).toDouble();
  return d == d.roundToDouble() ? '${d.toInt()}' : '$d';
}

Color _verdictColor(String v, HuaPalette hp) => switch (v) {
      '良好互動' || '略偏良好' || '互相成就' => hp.hua('祿'),
      '負面互動' || '略偏負面' || '互相消耗' => hp.hua('忌'),
      _ => hp.hua('科'),
    };

/// 兩人的關係判讀：可切換關係類型；對方→你、你→對方的互動，官非與小人提醒，緣分判斷，細節檢查，性格對照與期待對照
class RelationReportCard extends StatefulWidget {
  const RelationReportCard({
    super.key,
    required this.me,
    required this.other,
    required this.settings,
    this.otherLabel = '對方',
    this.initialType = 'general',
    this.year,
    this.kbFuture,
    this.onTypeChanged,
  });

  final zw.Chart me, other;
  final Map<String, dynamic> settings;
  final String otherLabel;
  final String initialType;
  final int? year;
  final Future<Kb>? kbFuture;
  final void Function(String type)? onTypeChanged;

  @override
  State<RelationReportCard> createState() => _RelationReportCardState();
}

class _RelationReportCardState extends State<RelationReportCard> {
  late String type = widget.initialType;
  Map<String, dynamic>? _cache;
  String? _cacheType;

  /// 只在關係類型或命盤改變時重算
  Map<String, dynamic> get _report {
    if (_cache == null || _cacheType != type) {
      _cache = relationReport(widget.me, widget.other, type, year: widget.year);
      _cacheType = type;
    }
    return _cache!;
  }

  @override
  void didUpdateWidget(covariant RelationReportCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.me, widget.me) || !identical(old.other, widget.other) || old.year != widget.year) _cache = null;
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 2),
        child: Text(t, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      );

  Widget _muted(String t) => Text(t, style: const TextStyle(fontSize: 11, color: _muted2, height: 1.4));

  Widget _chip(String text, Color c) => Container(
        margin: const EdgeInsets.only(left: 4),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(border: Border.all(color: c), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
      );

  String _itemText(Map it) {
    final w = (it['weight'] as num).toDouble();
    final star = (it['star'] as String).isEmpty ? '' : '(${it['star']})';
    return '${it['what']}$star ${it['rel']}（${w > 0 ? '+' : ''}${_fmt(w)}）';
  }

  Widget _direction(Map dir, String title, String key, HuaPalette hp) {
    final sources = (dir['sources'] as List).cast<Map>();
    return ExpansionTile(
      key: ValueKey(key),
      tilePadding: EdgeInsets.zero,
      title: Row(children: [
        Expanded(child: Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
        _chip('${dir['verdict']}', _verdictColor(dir['verdict'] as String, hp)),
      ]),
      subtitle: _muted('良好 ${dir['good']}、負面 ${dir['bad']}／共 ${dir['total']} 宮。點開看每個來源與目標宮的依據。'),
      children: [
        for (final src in sources) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(flySourceText(FlySourceView.from(src['source'] as Map)),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          ),
          for (final g in (src['targets'] as List).cast<Map>())
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(border: Border.all(color: const Color(0x22000000)), borderRadius: BorderRadius.circular(6)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(zw.pn(g['target'] as String), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  _chip('${g['verdict']}', _verdictColor(g['verdict'] as String, hp)),
                  const Spacer(),
                  Text('底子${(g['base'] as Map)['level']}', style: const TextStyle(fontSize: 11, color: _muted2)),
                ]),
                Text(
                    (g['items'] as List).isEmpty
                        ? '沒有項目落入、沖照、暗合、三合或夾這一宮'
                        : (g['items'] as List).cast<Map>().map(_itemText).join('、'),
                    style: const TextStyle(fontSize: 12, height: 1.45)),
                _muted([
                  ...((g['base'] as Map)['info'] as List),
                  if (((g['base'] as Map)['good'] as List).isNotEmpty) '吉：${((g['base'] as Map)['good'] as List).join('、')}',
                  if (((g['base'] as Map)['bad'] as List).isNotEmpty) '凶：${((g['base'] as Map)['bad'] as List).join('、')}',
                ].join('；')),
              ]),
            ),
        ],
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _expect(Map<String, dynamic> r, Kb? kb) {
    final t = relationTypeById(type);
    if (t.expect.isEmpty) return const SizedBox.shrink();
    List<String> mains(zw.Chart c, int i) {
      final own = c.palaces[i].stars.where(zw.mainStars.contains).toList();
      return own.isNotEmpty ? own : c.palaces[zw.opposite(i)].stars.where(zw.mainStars.contains).toList();
    }

    final ei = widget.me.palaces.indexWhere((p) => p.name == t.expect);
    final mine = mains(widget.me, ei), theirs = mains(widget.other, widget.other.mingIndex);
    final hit = ((r['affinity'] as Map)['checks'] as List)
        .cast<Map>()
        .where((c) => c['method'] == '星系合婚' && c['dir'] == 'me→other')
        .firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionTitle('期待對照：你的${zw.pn(t.expect)}宮 ↔ ${widget.otherLabel}的命宮'),
      for (final st in mine)
        Text('你期待（$st在${zw.pn(t.expect)}宮）：${kb?.starPalace(st, t.expect)?.summary ?? '—'}',
            style: const TextStyle(fontSize: 12, height: 1.45)),
      for (final st in theirs)
        Text('${widget.otherLabel}實際（命宮$st）：${kb?.starNature(st)?.summary ?? '—'}',
            style: const TextStyle(fontSize: 12, height: 1.45)),
      if (hit != null)
        Text(hit['hit'] == true ? '星系合婚：${hit['label']}（${hit['source']}${hit['extended'] == true ? '，延伸' : ''}）' : '星系合婚：沒有對上（${hit['detail']}）',
            style: const TextStyle(fontSize: 12, height: 1.45, fontWeight: FontWeight.w600)),
      _muted('原句：大耕入門班主星入十二宮（p71–84）與星性（p38–55）。'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hp = huaPaletteOf(widget.settings, dark);
    final r = _report;
    final sys = r['systems'] as Map;
    final aff = r['affinity'] as Map;
    final alerts = (r['alerts'] as List).cast<Map>();
    final traits = r['traits'] as Map;
    final checks = (aff['checks'] as List).cast<Map>();
    return Card(
      key: const ValueKey('relation-report'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('關係判讀', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            IconButton(
              key: const ValueKey('rr-copy'),
              tooltip: '複製判讀文字',
              icon: const Icon(Icons.copy, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: zw.PalaceNaming.text(reportLines(r).join('\n'))));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已複製關係判讀')));
                }
              },
            ),
          ]),
          Text('${widget.otherLabel}是你的：', style: const TextStyle(fontSize: 12, color: _muted2)),
          Wrap(spacing: 4, runSpacing: 2, children: [
            for (final t in relationTypes)
              ChoiceChip(
                key: ValueKey('rr-type-${t.id}'),
                label: Text(t.label, style: const TextStyle(fontSize: 12)),
                selected: type == t.id,
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  setState(() => type = t.id);
                  widget.onTypeChanged?.call(t.id);
                },
              ),
          ]),
          _muted('看重的宮位：${relationTypeById(type).palaces.map(zw.pn).join('、')}（${relationTypeById(type).source}）'),
          _sectionTitle('星系格'),
          Text('你 ${(sys['me'] as Map)['name']}（${(sys['me'] as Map)['family']}）↔ ${widget.otherLabel} ${(sys['other'] as Map)['name']}（${(sys['other'] as Map)['family']}）',
              key: const ValueKey('rr-systems'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          Text('${sys['note']}', style: const TextStyle(fontSize: 12, height: 1.45)),
          _sectionTitle('互動判斷'),
          Row(children: [
            const Text('整體：', style: TextStyle(fontSize: 12.5)),
            Text('${r['balance']}', key: const ValueKey('rr-balance'),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _verdictColor(r['balance'] as String, hp))),
          ]),
          _direction(r['toMe'] as Map, '${widget.otherLabel}帶給你', 'rr-toMe', hp),
          _direction(r['toOther'] as Map, '你帶給${widget.otherLabel}', 'rr-toOther', hp),
          _muted('看對方的生年與宮干帶來的四化、祿存、羊陀、魁鉞，和你的目標宮位是入、沖、照、暗合、三合還是夾，再加上目標宮本身的底子。權重為程式整理。'),
          _sectionTitle('官非與小人提醒（${alerts.length}）'),
          if (alerts.isEmpty) _muted('沒有疊加到需要提醒的跡象。'),
          for (final a in alerts)
            Padding(
              key: ValueKey('rr-alert-${a['dir']}-${a['kind']}-${a['at']}'),
              padding: const EdgeInsets.only(top: 3),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '[${a['kind']}｜${a['cause']}] ', style: TextStyle(fontWeight: FontWeight.w700, color: hp.hua('忌'))),
                TextSpan(text: zw.PalaceNaming.text('${a['text']}')),
                TextSpan(text: '　${a['source']}', style: const TextStyle(fontSize: 10.5, color: _muted2)),
              ]), style: const TextStyle(fontSize: 12, height: 1.45)),
            ),
          if (alerts.isNotEmpty) _muted('官非指約定的破壞，不一定是訴訟（大耕初階班 p75）；小人判斷很主觀，帶災講的是結果，不一定是對方有意（大耕進階班 p28、吳明光第 25 節）。'),
          _sectionTitle('緣分判斷：${aff['pattern']}'),
          for (final c in checks.where((c) => c['hit'] == true))
            Text('・${c['label']}（${c['detail']}；${c['source']}${c['extended'] == true ? '，延伸' : ''}）',
                style: const TextStyle(fontSize: 12, height: 1.45)),
          if (!checks.any((c) => c['hit'] == true)) _muted('各項檢查都沒有命中。'),
          for (final l in (aff['links'] as List).cast<Map<String, dynamic>>())
            Text('・${crossSummary(CrossResultView.from(l), widget.otherLabel, '你')}', style: const TextStyle(fontSize: 11.5, height: 1.45)),
          _muted('${aff['note']}'),
          for (final d in (r['details'] as List).cast<Map>()) ...[
            _sectionTitle('${d['title']}'),
            for (final x in (d['lines'] as List)) Text(zw.PalaceNaming.text('・$x'), style: const TextStyle(fontSize: 12, height: 1.45)),
            _muted('${d['source']}'),
          ],
          _sectionTitle('性格對照（五軸）'),
          Center(
            child: SizedBox(
              key: const ValueKey('rr-radar'),
              width: 220,
              height: 200,
              child: CustomPaint(painter: TraitRadarPainter(traits, hp.layer('大限'), hp.layer('流年'), Theme.of(context).dividerColor)),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 10, height: 10, color: hp.layer('大限')),
            const Text(' 你　', style: TextStyle(fontSize: 11)),
            Container(width: 10, height: 10, color: hp.layer('流年')),
            Text(' ${widget.otherLabel}', style: const TextStyle(fontSize: 11)),
          ]),
          for (final d in (traits['diffs'] as List).cast<Map>())
            Text(
                '${traitAxes.firstWhere((a) => a.id == d['axis']).label}：你 ${_fmt(d['a'])}／${widget.otherLabel} ${_fmt(d['b'])}（${d['level']}）${(d['tip'] as String).isEmpty ? '' : ' ${d['tip']}'}',
                style: TextStyle(fontSize: 12, height: 1.45, fontWeight: (d['tip'] as String).isEmpty ? FontWeight.w400 : FontWeight.w600)),
          _muted('依據：你 ${((traits['a'] as Map)['basis'] as List).join('、')}；${widget.otherLabel} ${((traits['b'] as Map)['basis'] as List).join('、')}。'
              '五軸分數是程式依大耕入門班星性關鍵詞整理的傾向，不是老師的定義；沒有算入四化、煞星與亮度。'),
          if (widget.kbFuture == null)
            _expect(r, null)
          else
            FutureBuilder<Kb>(future: widget.kbFuture, builder: (_, snap) => _expect(r, snap.data)),
          const SizedBox(height: 8),
          _muted('${r['premise']}'),
        ]),
      ),
    );
  }
}

const Color _muted2 = Color(0xFF8A8378);

/// 從 JSON 還原 FlySource（關係判讀的輸出是 Map）
extension FlySourceView on FlySource {
  static FlySource from(Map m) => FlySource(
        kind: m['kind'] as String,
        layer: m['layer'] as String,
        palace: m['palace'] as String,
        natalPalace: m['natalPalace'] as String,
        index: m['index'] as int,
        level: m['level'] as String,
        gan: m['gan'] as String,
        zhi: m['zhi'] as String,
        year: m['year'] as int?,
      );
}

extension CrossResultView on CrossResult {
  static CrossResult from(Map m) {
    FlyHit hit(Map h) => FlyHit(h['hua'] as String, h['star'] as String, h['to'] as int, h['toPalace'] as String,
        h['clash'] as int, h['clashPalace'] as String, h['key'] as bool);
    return CrossResult(
      source: FlySourceView.from(m['source'] as Map),
      land: m['land'] as int,
      landPalace: m['landPalace'] as String,
      landStars: (m['landStars'] as List).cast<String>(),
      landKey: m['landKey'] as bool,
      hits: [for (final h in (m['hits'] as List).cast<Map>()) hit(h)],
      periodHits: [for (final h in (m['periodHits'] as List).cast<Map>()) hit(h)],
    );
  }
}

/// 性格五軸雷達（−2 在中心、+2 在外圈）
class TraitRadarPainter extends CustomPainter {
  TraitRadarPainter(this.traits, this.colorA, this.colorB, this.grid);
  final Map traits;
  final Color colorA, colorB, grid;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 + 6);
    final rad = math.min(size.width, size.height) / 2 - 22;
    Offset pt(int k, double v) {
      final ang = -math.pi / 2 + k * 2 * math.pi / 5;
      final rr = rad * (v + 2) / 4;
      return c + Offset(math.cos(ang) * rr, math.sin(ang) * rr);
    }

    final gp = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (final lv in [-2.0, 0.0, 2.0]) {
      canvas.drawPath(Path()..addPolygon([for (var k = 0; k < 5; k++) pt(k, lv)], true), gp);
    }
    for (var k = 0; k < 5; k++) {
      canvas.drawLine(c, pt(k, 2), gp);
      final ax = traitAxes[k];
      final tp = TextPainter(
          text: TextSpan(text: '${ax.label}\n${ax.neg}↔${ax.pos}', style: TextStyle(fontSize: 9, color: grid.withValues(alpha: 1))),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr)
        ..layout(maxWidth: 70);
      final at = pt(k, 2.9);
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }
    void poly(Map values, Color col) {
      final ps = [for (var k = 0; k < 5; k++) pt(k, (values[traitAxes[k].id] as num).toDouble())];
      canvas.drawPath(Path()..addPolygon(ps, true), Paint()..color = col.withValues(alpha: 0.18));
      canvas.drawPath(
          Path()..addPolygon(ps, true),
          Paint()
            ..color = col
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6);
    }

    poly((traits['a'] as Map)['values'] as Map, colorA);
    poly((traits['b'] as Map)['values'] as Map, colorB);
  }

  @override
  bool shouldRepaint(covariant TraitRadarPainter old) => old.traits != traits;
}

// ================================================================ 雙人時間軸（0.59.0）
/// 雙人時間軸：疊合兩張命盤流年運勢曲線、標記重點年份，點選某年可直接開啟雙人看盤。
class PairTimelinePage extends StatefulWidget {
  const PairTimelinePage({
    super.key,
    required this.left,
    this.right,
    required this.records,
    required this.chartOf,
    required this.settings,
    required this.initialYear,
    required this.recordLabel,
  });

  final DualSide left;
  final DualSide? right;
  final List<Map<String, dynamic>> records;
  final zw.Chart? Function(Map<String, dynamic>) chartOf;
  final Map<String, dynamic> settings;
  final int initialYear;
  final String Function(Map<String, dynamic>) recordLabel;

  @override
  State<PairTimelinePage> createState() => _PairTimelinePageState();
}

class _PairTimelinePageState extends State<PairTimelinePage> {
  late DualSide left = widget.left;
  late DualSide? right = widget.right;
  late String type = relationTypeOf(widget.right?.record?['relationship']?.toString());
  late int startYear = widget.initialYear - 5;
  late int endYear = widget.initialYear + 15;
  late int selectedYear = widget.initialYear;

  Future<void> _pickSide(bool isLeft) async {
    final picked = await pickRecords(context, widget.records, widget.recordLabel,
        title: isLeft ? '選擇左側命盤' : '選擇對象命盤', max: 1);
    if (picked == null || picked.isEmpty || !mounted) return;
    final rec = picked.first;
    final c = widget.chartOf(rec);
    if (c == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('這筆命盤資料不完整，無法排盤')));
      return;
    }
    setState(() {
      final side = DualSide(widget.recordLabel(rec), c, record: rec);
      if (isLeft) {
        left = side;
      } else {
        right = side;
        type = relationTypeOf(rec['relationship']?.toString());
      }
    });
  }

  void _shift(int delta) => setState(() {
        startYear += delta;
        endYear += delta;
        selectedYear = selectedYear.clamp(startYear, endYear);
      });

  void _openDualAt(int year) {
    if (right == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DualChartPage(
        left: left,
        right: right,
        records: widget.records,
        chartOf: widget.chartOf,
        settings: widget.settings,
        initialYear: year,
        recordLabel: widget.recordLabel,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hp = huaPaletteOf(widget.settings, dark);
    final colorA = hp.layer('大限');
    final colorB = hp.layer('流年');
    final rSide = right;
    final timeline = rSide == null ? null : pairTimeline(left.chart, rSide.chart, startYear, endYear, type: type);
    final years = timeline == null ? const <Map<String, dynamic>>[] : (timeline['years'] as List).cast<Map<String, dynamic>>();
    final selRow = years.where((y) => y['year'] == selectedYear).firstOrNull ?? (years.isNotEmpty ? years.first : null);
    final marked = years.where((y) => (y['marks'] as List).isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('雙人時間軸')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ActionChip(
                  key: const ValueKey('pt-pick-left'),
                  avatar: const Icon(Icons.person_outline, size: 16),
                  label: Text('A：${left.name}'),
                  onPressed: () => _pickSide(true),
                ),
                const Text('↔'),
                ActionChip(
                  key: const ValueKey('pt-pick-right'),
                  avatar: const Icon(Icons.person_add_alt, size: 16),
                  label: Text(rSide == null ? '選擇對象…' : 'B：${rSide.name}'),
                  onPressed: () => _pickSide(false),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                const Text('關係類型：', style: TextStyle(fontSize: 12, color: _muted)),
                for (final t in relationTypes)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      key: ValueKey('pt-type-${t.id}'),
                      label: Text(t.label, style: const TextStyle(fontSize: 12)),
                      selected: type == t.id,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => type = t.id),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  key: const ValueKey('pt-prev10'),
                  onPressed: () => _shift(-10),
                  child: const Text('◀ 前 10 年'),
                ),
                Text('$startYear – $endYear 年', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                OutlinedButton(
                  key: const ValueKey('pt-next10'),
                  onPressed: () => _shift(10),
                  child: const Text('後 10 年 ▶'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    startYear = widget.initialYear - 5;
                    endYear = widget.initialYear + 15;
                    selectedYear = widget.initialYear;
                  }),
                  child: const Text('今年前後'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (rSide == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('請先點上方「選擇對象…」，從命盤庫挑選一位比對對象。'),
              )
            else ...[
              Container(
                height: 220,
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF1A1A22) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: LayoutBuilder(builder: (_, box) {
                  return GestureDetector(
                    onTapDown: (d) {
                      if (years.isEmpty) return;
                      final idx = ((d.localPosition.dx / box.maxWidth) * (years.length - 1))
                          .round()
                          .clamp(0, years.length - 1);
                      setState(() => selectedYear = years[idx]['year'] as int);
                    },
                    child: CustomPaint(
                      key: const ValueKey('pt-chart'),
                      size: Size(box.maxWidth, box.maxHeight),
                      painter: _PairTimelinePainter(
                        years: years,
                        selectedYear: selectedYear,
                        colorA: colorA,
                        colorB: colorB,
                        markColor: hp.hua('忌'),
                        textColor: Theme.of(context).textTheme.bodySmall?.color ?? _muted,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 12, height: 3, color: colorA),
                Text(' ${left.name}　', style: const TextStyle(fontSize: 12)),
                Container(width: 12, height: 3, color: colorB),
                Text(' ${rSide.name}　', style: const TextStyle(fontSize: 12)),
                Text('● 有重要標記年份', style: TextStyle(fontSize: 11.5, color: hp.hua('忌'))),
              ]),
              if (selRow != null) ...[
                const SizedBox(height: 8),
                Card(
                  key: const ValueKey('pt-selected'),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(
                              '${selRow['year']} 年（${zw.ganChars[((selRow['year'] as int) - 4) % 10]}${zw.zhiChars[((selRow['year'] as int) - 4) % 12]}）',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                          ),
                          FilledButton.icon(
                            key: const ValueKey('pt-open-dual'),
                            icon: const Icon(Icons.view_column_outlined, size: 16),
                            label: Text('在雙人看盤打開 ${selRow['year']} 年'),
                            onPressed: () => _openDualAt(selRow['year'] as int),
                          ),
                        ]),
                        const SizedBox(height: 6),
                        Text(
                          '${left.name}：${selRow['scoreA'] == null ? '尚未出生／超出範圍' : '${_fmt(selRow['scoreA'])} 分・流年命宮在${zw.pn(selRow['annualA'] as String)}'}',
                          style: TextStyle(fontSize: 12.5, color: colorA, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${rSide.name}：${selRow['scoreB'] == null ? '尚未出生／超出範圍' : '${_fmt(selRow['scoreB'])} 分・流年命宮在${zw.pn(selRow['annualB'] as String)}'}',
                          style: TextStyle(fontSize: 12.5, color: colorB, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        if ((selRow['marks'] as List).isEmpty)
                          const Text('這一年沒有觸發特定疊併標記。', style: TextStyle(fontSize: 12, color: _muted))
                        else
                          for (final m in (selRow['marks'] as List).cast<String>())
                            Text('・${zw.PalaceNaming.text(m)}', style: const TextStyle(fontSize: 12.5, height: 1.45)),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text('區間重點年份（${marked.length} 年）', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
              if (marked.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('此區間沒有觸發特定標記年份，可切換關係類型或年份區間。', style: TextStyle(fontSize: 12, color: _muted)),
                )
              else
                for (final row in marked)
                  ListTile(
                    key: ValueKey('pt-mark-${row['year']}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    selected: row['year'] == selectedYear,
                    title: Text('${row['year']} 年（${left.name} ${_fmtScoreOrDash(row['scoreA'])}／${rSide.name} ${_fmtScoreOrDash(row['scoreB'])}）',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text((row['marks'] as List).cast<String>().map(zw.PalaceNaming.text).join('；'),
                        style: const TextStyle(fontSize: 12)),
                    trailing: TextButton(
                      onPressed: () => _openDualAt(row['year'] as int),
                      child: const Text('雙人看盤'),
                    ),
                    onTap: () => setState(() => selectedYear = row['year'] as int),
                  ),
              const SizedBox(height: 6),
              Text('${timeline!['note']}', style: const TextStyle(fontSize: 11, color: _muted)),
            ],
          ],
        ),
      ),
    );
  }

  String _fmtScoreOrDash(Object? v) => v == null ? '—' : '${_fmt(v)}分';
}

class _PairTimelinePainter extends CustomPainter {
  const _PairTimelinePainter({
    required this.years,
    required this.selectedYear,
    required this.colorA,
    required this.colorB,
    required this.markColor,
    required this.textColor,
  });

  final List<Map<String, dynamic>> years;
  final int selectedYear;
  final Color colorA, colorB, markColor, textColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (years.isEmpty) return;
    const padL = 26.0, padR = 10.0, padT = 10.0, padB = 24.0;
    final w = math.max(1.0, size.width - padL - padR);
    final h = math.max(1.0, size.height - padT - padB);
    double xAt(int i) => padL + (years.length == 1 ? w / 2 : w * i / (years.length - 1));
    double yAt(num score) => padT + h * (1 - ((score.toDouble() - 35.0) / 60.0).clamp(0.0, 1.0));

    final grid = Paint()
      ..color = textColor.withValues(alpha: 0.16)
      ..strokeWidth = 0.8;
    for (final s in [40, 60, 80]) {
      final y = yAt(s);
      canvas.drawLine(Offset(padL, y), Offset(padL + w, y), grid);
      final tp = TextPainter(
          text: TextSpan(text: '$s', style: TextStyle(fontSize: 9, color: textColor)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, Offset(2, y - tp.height / 2));
    }

    final selIdx = years.indexWhere((r) => r['year'] == selectedYear);
    if (selIdx >= 0) {
      final sx = xAt(selIdx);
      canvas.drawLine(
          Offset(sx, padT),
          Offset(sx, padT + h),
          Paint()
            ..color = textColor.withValues(alpha: 0.35)
            ..strokeWidth = 1.2);
    }

    void drawLine(String key, Color color) {
      final path = Path();
      var started = false;
      for (var i = 0; i < years.length; i++) {
        final v = years[i][key] as num?;
        if (v == null) {
          started = false;
          continue;
        }
        final pt = Offset(xAt(i), yAt(v));
        if (!started) {
          path.moveTo(pt.dx, pt.dy);
          started = true;
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0);
    }

    drawLine('scoreA', colorA);
    drawLine('scoreB', colorB);

    for (var i = 0; i < years.length; i++) {
      final row = years[i];
      final x = xAt(i);
      if ((row['marks'] as List).isNotEmpty) {
        canvas.drawCircle(Offset(x, padT + h - 4), 3.2, Paint()..color = markColor);
      }
      if (i % 5 == 0 || i == years.length - 1) {
        final tp = TextPainter(
            text: TextSpan(text: '${row['year']}', style: TextStyle(fontSize: 9, color: textColor)),
            textDirection: TextDirection.ltr)
          ..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, padT + h + 5));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PairTimelinePainter old) =>
      old.years != years || old.selectedYear != selectedYear;
}
