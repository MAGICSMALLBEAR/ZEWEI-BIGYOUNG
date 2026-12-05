/// 多人關係圖介面：三人以上（家庭／團隊）兩兩合盤評分矩陣，與多人祿忌流向圖＋團隊組成（0.59.0）。
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'board_style.dart';
import 'dark_adapt.dart';
import 'extra.dart' as ex;
import 'group_synastry.dart';
import 'relation.dart';
import 'ziwei.dart' as zw;

class GroupSynastryPage extends StatefulWidget {
  const GroupSynastryPage({
    super.key,
    required this.savedRecords,
    this.currentMember,
    this.initialMembers,
    this.school = const zw.School(),
    this.initialYear,
    this.settings = const {},
  });

  final List<Map<String, dynamic>> savedRecords;
  final GroupMember? currentMember;
  final List<GroupMember>? initialMembers;
  final zw.School school;
  final int? initialYear;
  final Map<String, dynamic> settings;

  @override
  State<GroupSynastryPage> createState() => _GroupSynastryPageState();
}

class _GroupSynastryPageState extends State<GroupSynastryPage> {
  final List<GroupMember> _members = [];
  String _type = 'general';
  String _palace = '生年';
  String _layer = '本命';
  late int _year = widget.initialYear ?? DateTime.now().year;
  int? _focusNode;

  @override
  void initState() {
    super.initState();
    if (widget.initialMembers != null && widget.initialMembers!.isNotEmpty) {
      _members.addAll(widget.initialMembers!);
      return;
    }
    if (widget.currentMember != null) {
      _members.add(widget.currentMember!);
    }
    for (final rec in widget.savedRecords) {
      if (_members.length >= 4) break;
      final m = GroupMember.fromRecord(rec, fallbackSchool: widget.school);
      if (m != null && !_members.any((x) => x.id == m.id)) {
        _members.add(m);
      }
    }
  }

  void _addSavedRecord(Map<String, dynamic> rec) {
    final m = GroupMember.fromRecord(rec, fallbackSchool: widget.school);
    if (m == null) return;
    if (_members.any((x) => x.id == m.id)) return;
    setState(() => _members.add(m));
  }

  Future<void> _showAddManualDialog() async {
    final nameCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: '1992-06-15');
    final timeCtrl = TextEditingController(text: '10:00');
    var gender = '女';
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('新增成員命盤'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    labelText: '姓名／稱謂（如：配偶、夥伴）', isDense: true),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: dateCtrl,
                decoration: const InputDecoration(
                    labelText: '西曆生日 YYYY-MM-DD', isDense: true),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: timeCtrl,
                decoration: const InputDecoration(
                    labelText: '時間 HH:MM', isDense: true),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('性別：'),
                  ChoiceChip(
                    label: const Text('男'),
                    selected: gender == '男',
                    onSelected: (_) => setDlg(() => gender = '男'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('女'),
                    selected: gender == '女',
                    onSelected: (_) => setDlg(() => gender = '女'),
                  ),
                ],
              ),
              if (err != null) ...[
                const SizedBox(height: 6),
                Text(err!, style: TextStyle(color: dk(Colors.red), fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final m = GroupMember.fromRecord({
                  'id': 'manual-${DateTime.now().microsecondsSinceEpoch}',
                  'name': nameCtrl.text.trim(),
                  'date': dateCtrl.text.trim(),
                  'time': timeCtrl.text.trim(),
                  'gender': gender,
                }, fallbackSchool: widget.school);
                if (m == null) {
                  setDlg(() => err = '日期或時間格式錯誤，請輸入 YYYY-MM-DD 與 HH:MM');
                  return;
                }
                setState(() => _members.add(m));
                Navigator.of(ctx).pop();
              },
              child: const Text('加入矩陣'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPickSavedDialog() async {
    final candidates = widget.savedRecords.where((rec) {
      final m = GroupMember.fromRecord(rec, fallbackSchool: widget.school);
      return m != null && !_members.any((x) => x.id == m.id);
    }).toList();
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('命盤庫中沒有可再加入的新成員（或均已在名單中）。')),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('從命盤庫挑選成員',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final rec in candidates)
            ListTile(
              title: Text(
                (rec['name'] ?? '').toString().trim().isNotEmpty
                    ? rec['name'].toString()
                    : '${rec['date']} ${rec['time']}',
              ),
              subtitle: Text(
                  '${rec['date']} ${rec['time']}（${rec['gender']}）${rec['category'] != null ? '· ${rec['category']}' : ''}'),
              trailing: const Icon(Icons.add_circle_outline),
              onTap: () {
                _addSavedRecord(rec);
                Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  Color _scoreBg(int score) {
    if (score >= 80) return dk(const Color(0xFFE8F5E9));
    if (score >= 68) return dk(const Color(0xFFE3F2FD));
    if (score >= 55) return dk(const Color(0xFFFFF8E1));
    return dk(const Color(0xFFFFEBEE));
  }

  Color _scoreFg(int score) {
    if (score >= 80) return dk(const Color(0xFF1B5E20));
    if (score >= 68) return dk(const Color(0xFF0D47A1));
    if (score >= 55) return dk(const Color(0xFF8D6E00));
    return dk(const Color(0xFFB71C1C));
  }

  void _openPairDetail(PairSynastryScore aToB, PairSynastryScore bToA) {
    final mutual = ((aToB.score + bToA.score) / 2).round();
    Widget sideCard(PairSynastryScore p) {
      final s = p.synastry;
      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${p.to.label} 入 ${p.from.label} 盤（${p.score} 分｜${p.tier}）',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _scoreFg(p.score),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '以對方【${s.level}柱 ${s.gan}${s.zhi}】入我方【${zw.pn(s.palace)}】'
                '（主星：${s.palaceStars.isEmpty ? '空宮' : s.palaceStars.join('、')}）',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final (hua, star, palace) in s.sihua)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '化$hua($star)→${palace.isEmpty ? '—' : zw.pn(palace)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        builder: (_, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '雙向太歲入卦：${aToB.from.label} ↔ ${aToB.to.label}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text('雙向綜合契合度：$mutual 分',
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: _scoreFg(mutual))),
            const SizedBox(height: 12),
            sideCard(aToB),
            sideCard(bToA),
            Builder(builder: (_) {
              final deep = ex.synastryDeep(aToB.from.chart, bToA.from.chart);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('進階合盤（綜合 ${deep.compositeScore} 分）',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('主星配對：${deep.starMatch.summary}',
                          style: const TextStyle(fontSize: 12.5)),
                      Text('大限同步：${deep.decadeSync.note}',
                          style: const TextStyle(fontSize: 12.5)),
                      if (deep.aCrossHighlights.isNotEmpty || deep.bCrossHighlights.isNotEmpty)
                        for (final h in [
                          ...deep.aCrossHighlights.take(4),
                          ...deep.bCrossHighlights.take(4),
                        ])
                          Text('・$h', style: const TextStyle(fontSize: 12, height: 1.5)),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _memberBar() => Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < _members.length; i++)
            InputChip(
              label: Text('${i + 1}. ${_members[i].label}'),
              onDeleted: _members.length > 1
                  ? () => setState(() {
                        _members.removeAt(i);
                        _focusNode = null;
                      })
                  : null,
            ),
          ActionChip(
            avatar: const Icon(Icons.folder_open, size: 16),
            label: const Text('從命盤庫加入'),
            onPressed: _showPickSavedDialog,
          ),
          ActionChip(
            avatar: const Icon(Icons.person_add_alt, size: 16),
            label: const Text('手動新增'),
            onPressed: _showAddManualDialog,
          ),
        ],
      );

  Widget _typeBar() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Text('關係類型：', style: TextStyle(fontSize: 12)),
            for (final t in relationTypes)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ChoiceChip(
                  key: ValueKey('grp-type-${t.id}'),
                  label: Text(t.label, style: const TextStyle(fontSize: 12)),
                  selected: _type == t.id,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _type = t.id),
                ),
              ),
          ],
        ),
      );

  Widget _needMoreCard() => Card(
        color: dk(const Color(0xFFFFF8E1)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            '目前已選 ${_members.length} 位成員；請至少加入 3 位成員（如夫妻＋父母、或專案三人以上團隊），即可產生完整兩兩合盤關係矩陣與祿忌流向圖。',
            style: const TextStyle(fontSize: 13),
          ),
        ),
      );

  Widget _matrixTab(BuildContext context, GroupSynastryMatrix? matrix) {
    final ready = _members.length >= 3;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _memberBar(),
        const SizedBox(height: 8),
        _typeBar(),
        const SizedBox(height: 12),
        if (!ready)
          _needMoreCard()
        else if (matrix != null) ...[
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '團體平均契合度：${matrix.averageScore} 分（${_members.length} 人・${_members.length * (_members.length - 1) ~/ 2} 組對照）',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  if (matrix.bestPair != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '最佳默契：${_members[matrix.bestPair!.i].label} ↔ ${_members[matrix.bestPair!.j].label}（雙向 ${matrix.bestPair!.mutualScore} 分）',
                      style: TextStyle(
                          fontSize: 12.5, color: dk(const Color(0xFF1B5E20))),
                    ),
                  ],
                  if (matrix.cautionPair != null &&
                      matrix.cautionPair != matrix.bestPair) ...[
                    const SizedBox(height: 2),
                    Text(
                      '最需磨合：${_members[matrix.cautionPair!.i].label} ↔ ${_members[matrix.cautionPair!.j].label}（雙向 ${matrix.cautionPair!.mutualScore} 分）',
                      style: TextStyle(
                          fontSize: 12.5, color: dk(const Color(0xFFBF360C))),
                    ),
                  ],
                  const SizedBox(height: 6),
                  const Text(
                    '說明：橫列為主（我方），直欄為客（對方入我方盤）；點擊任意格子即可檢視「雙向太歲入卦」四化細節。',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const FixedColumnWidth(104),
              border: TableBorder.all(color: dk(Colors.black12)),
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('主 ＼ 客',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                    for (final col in _members)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          col.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                  ],
                ),
                for (var i = 0; i < _members.length; i++)
                  TableRow(
                    children: [
                      Container(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        padding: const EdgeInsets.all(8),
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _members[i].label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                      for (var j = 0; j < _members.length; j++)
                        if (i == j)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Text('—',
                                  style: TextStyle(color: dk(Colors.grey))),
                            ),
                          )
                        else
                          () {
                            final cell = matrix.cells[i][j]!;
                            final rev = matrix.cells[j][i]!;
                            return InkWell(
                              onTap: () => _openPairDetail(cell, rev),
                              child: Container(
                                color: _scoreBg(cell.score),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${cell.score} 分',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: _scoreFg(cell.score),
                                      ),
                                    ),
                                    Text(
                                      cell.tier,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _scoreFg(cell.score),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '入${zw.pn(cell.synastry.palace)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 10.5),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }(),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _networkTab(BuildContext context) {
    final ready = _members.length >= 2;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hp = huaPaletteOf(widget.settings, dark);
    final luColor = hp.hua('祿');
    final jiColor = hp.hua('忌');
    final relMembers = [for (final m in _members) RelMember(m.id, m.label, m.chart)];
    final net = ready
        ? groupNetwork(relMembers, type: _type, palace: _palace, layer: _layer, year: _year)
        : null;
    final edges = net == null ? const <Map<String, dynamic>>[] : (net['edges'] as List).cast<Map<String, dynamic>>();
    final stats = net == null ? const <Map<String, dynamic>>[] : (net['stats'] as List).cast<Map<String, dynamic>>();
    final notes = net == null ? const <String>[] : (net['notes'] as List).cast<String>();
    final team = net?['team'] as Map<String, dynamic>?;
    final focusedEdges = _focusNode == null
        ? edges
        : edges.where((e) => e['from'] == _focusNode || e['to'] == _focusNode).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _memberBar(),
        const SizedBox(height: 8),
        _typeBar(),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Text('來源：', style: TextStyle(fontSize: 12)),
              DropdownButton<String>(
                key: const ValueKey('grp-net-palace'),
                value: _palace,
                isDense: true,
                items: [
                  const DropdownMenuItem(value: '生年', child: Text('生年（太歲入卦）')),
                  for (final p in zw.palaceNames) DropdownMenuItem(value: p, child: Text(zw.pn(p))),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _palace = v);
                },
              ),
            ]),
            if (_palace != '生年') ...[
              DropdownButton<String>(
                key: const ValueKey('grp-net-layer'),
                value: _layer,
                isDense: true,
                items: [for (final l in relLayers) DropdownMenuItem(value: l, child: Text(l))],
                onChanged: (v) {
                  if (v != null) setState(() => _layer = v);
                },
              ),
              if (_layer != '本命')
                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: '前一年',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => setState(() => _year--)),
                  Text('$_year', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  IconButton(
                      tooltip: '後一年',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () => setState(() => _year++)),
                ]),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (!ready)
          _needMoreCard()
        else ...[
          Text(
            '看重宮位：${relationTypeById(_type).palaces.map(zw.pn).join('、')}。點圓點或名字可篩選該成員的流向。',
            style: TextStyle(fontSize: 11.5, color: dk(const Color(0xFF8A8378))),
          ),
          const SizedBox(height: 8),
          Center(
            child: LayoutBuilder(builder: (_, box) {
              final side = math.min(box.maxWidth, 340.0);
              return GestureDetector(
                onTapDown: (d) {
                  final center = Offset(side / 2, side / 2);
                  final rad = side / 2 - 44;
                  for (var i = 0; i < _members.length; i++) {
                    final ang = -math.pi / 2 + i * 2 * math.pi / _members.length;
                    final pos = center + Offset(math.cos(ang) * rad, math.sin(ang) * rad);
                    if ((d.localPosition - pos).distance <= 24) {
                      setState(() => _focusNode = _focusNode == i ? null : i);
                      return;
                    }
                  }
                  if (_focusNode != null) setState(() => _focusNode = null);
                },
                child: SizedBox(
                  key: const ValueKey('grp-net-graph'),
                  width: side,
                  height: side,
                  child: CustomPaint(
                    painter: _GroupNetworkPainter(
                      members: _members,
                      edges: edges,
                      focusNode: _focusNode,
                      luColor: luColor,
                      jiColor: jiColor,
                      nodeBg: Theme.of(context).colorScheme.primaryContainer,
                      nodeFg: Theme.of(context).colorScheme.onPrimaryContainer,
                      borderColor: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            children: [
              Text('━ 化祿', style: TextStyle(fontSize: 11.5, color: luColor, fontWeight: FontWeight.w700)),
              Text('━ 化忌', style: TextStyle(fontSize: 11.5, color: jiColor, fontWeight: FontWeight.w700)),
              Text('┄ 忌沖', style: TextStyle(fontSize: 11.5, color: jiColor, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          if (notes.isNotEmpty)
            Card(
              key: const ValueKey('grp-net-notes'),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('流向重點', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    for (final n in notes) Text('・$n', style: const TextStyle(fontSize: 12.5, height: 1.45)),
                  ],
                ),
              ),
            ),
          Card(
            key: const ValueKey('grp-net-stats'),
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('個人祿忌收支統計', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (var i = 0; i < stats.length; i++)
                    InkWell(
                      onTap: () => setState(() => _focusNode = _focusNode == i ? null : i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        color: _focusNode == i ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35) : null,
                        child: Row(children: [
                          Expanded(child: Text('${stats[i]['label']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                          Text('出祿 ${stats[i]['luOut']} · 入祿 ${stats[i]['luIn']}　', style: TextStyle(fontSize: 12, color: luColor)),
                          Text('出忌 ${stats[i]['jiOut']} · 入忌 ${stats[i]['jiIn']}', style: TextStyle(fontSize: 12, color: jiColor)),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (team != null)
            Card(
              key: const ValueKey('grp-net-team'),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('團隊組成（星系格分布）', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('${team['summary']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Wrap(spacing: 8, children: [
                      for (final e in (team['counts'] as Map).entries)
                        Text('${e.key} ${e.value} 人', style: const TextStyle(fontSize: 12)),
                    ]),
                    const SizedBox(height: 6),
                    for (final m in (team['members'] as List).cast<Map>())
                      Text('・${m['label']}：${m['system']}（${m['family']}）', style: const TextStyle(fontSize: 12, height: 1.4)),
                  ],
                ),
              ),
            ),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _focusNode == null
                        ? '全部流向（${focusedEdges.length} 條）'
                        : '${_members[_focusNode!].label} 相關流向（${focusedEdges.length} 條）',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  if (focusedEdges.isEmpty)
                    const Text('沒有符合條件的祿忌流向。', style: TextStyle(fontSize: 12))
                  else
                    for (final e in focusedEdges)
                      Text(
                        '${_members[e['from'] as int].label} → ${_members[e['to'] as int].label}：'
                        '化${e['hua']}（${e['star']}）${e['clash'] == true ? '沖' : '入'}${zw.pn(e['toPalace'] as String)}',
                        style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color: e['hua'] == '祿' ? luColor : jiColor),
                      ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final matrix = _members.length >= 2 ? buildGroupMatrix(_members, type: _type) : null;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('多人關係圖'),
          bottom: const TabBar(tabs: [
            Tab(key: ValueKey('grp-tab-matrix'), text: '評分矩陣'),
            Tab(key: ValueKey('grp-tab-network'), text: '祿忌流向圖'),
          ]),
        ),
        body: TabBarView(children: [
          _matrixTab(context, matrix),
          _networkTab(context),
        ]),
      ),
    );
  }
}

class _GroupNetworkPainter extends CustomPainter {
  const _GroupNetworkPainter({
    required this.members,
    required this.edges,
    required this.focusNode,
    required this.luColor,
    required this.jiColor,
    required this.nodeBg,
    required this.nodeFg,
    required this.borderColor,
  });

  final List<GroupMember> members;
  final List<Map<String, dynamic>> edges;
  final int? focusNode;
  final Color luColor, jiColor, nodeBg, nodeFg, borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final n = members.length;
    if (n == 0) return;
    final c = Offset(size.width / 2, size.height / 2);
    final rad = math.min(size.width, size.height) / 2 - 44;
    const nodeR = 18.0;
    final pts = [
      for (var i = 0; i < n; i++)
        c + Offset(math.cos(-math.pi / 2 + i * 2 * math.pi / n) * rad, math.sin(-math.pi / 2 + i * 2 * math.pi / n) * rad)
    ];

    final pairCount = <(int, int), int>{};
    for (final e in edges) {
      final f = e['from'] as int, t = e['to'] as int;
      final active = focusNode == null || f == focusNode || t == focusNode;
      final k = (f, t);
      final seq = pairCount[k] ?? 0;
      pairCount[k] = seq + 1;

      final p1 = pts[f], p2 = pts[t];
      final diff = p2 - p1;
      final dist = diff.distance;
      if (dist < 1) continue;
      final dir = diff / dist;
      final perp = Offset(-dir.dy, dir.dx);
      final curve = (12.0 + seq * 8.0);
      final start = p1 + dir * nodeR;
      final end = p2 - dir * nodeR;
      final ctrl = (start + end) / 2 + perp * curve;

      final col = (e['hua'] == '祿' ? luColor : jiColor).withValues(alpha: active ? 0.88 : 0.16);
      final paint = Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 1.8 : 1.0;

      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);

      if (e['clash'] == true) {
        for (final metric in path.computeMetrics()) {
          var d = 0.0;
          while (d < metric.length) {
            final next = math.min(d + 5, metric.length);
            canvas.drawPath(metric.extractPath(d, next), paint);
            d += 9;
          }
        }
      } else {
        canvas.drawPath(path, paint);
      }

      // 箭頭
      final tipDir = (end - ctrl);
      final td = tipDir.distance < 0.01 ? dir : tipDir / tipDir.distance;
      final tipPerp = Offset(-td.dy, td.dx);
      final arrow = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(end.dx - td.dx * 7 + tipPerp.dx * 3.5, end.dy - td.dy * 7 + tipPerp.dy * 3.5)
        ..lineTo(end.dx - td.dx * 7 - tipPerp.dx * 3.5, end.dy - td.dy * 7 - tipPerp.dy * 3.5)
        ..close();
      canvas.drawPath(arrow, Paint()..color = col);
    }

    for (var i = 0; i < n; i++) {
      final p = pts[i];
      final selected = focusNode == i;
      canvas.drawCircle(p, nodeR, Paint()..color = selected ? borderColor : nodeBg);
      canvas.drawCircle(
          p,
          nodeR,
          Paint()
            ..color = borderColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = selected ? 2.6 : 1.3);
      final label = members[i].label.characters.take(3).toString();
      final tp = TextPainter(
          text: TextSpan(
              text: label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: selected ? Colors.white : nodeFg)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _GroupNetworkPainter old) =>
      old.members != members || old.edges != edges || old.focusNode != focusNode;
}
