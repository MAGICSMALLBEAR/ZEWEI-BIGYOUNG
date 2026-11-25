/// 多人關係圖介面：三人以上（家庭／團隊）兩兩合盤評分矩陣，點擊格子查看雙向太歲入卦。
library;

import 'dark_adapt.dart';
import 'package:material_ui/material_ui.dart';

import 'extra.dart' as ex;
import 'group_synastry.dart';
import 'ziwei.dart' as zw;

class GroupSynastryPage extends StatefulWidget {
  const GroupSynastryPage({
    super.key,
    required this.savedRecords,
    this.currentMember,
    this.initialMembers,
    this.school = const zw.School(),
  });

  final List<Map<String, dynamic>> savedRecords;
  final GroupMember? currentMember;
  final List<GroupMember>? initialMembers;
  final zw.School school;

  @override
  State<GroupSynastryPage> createState() => _GroupSynastryPageState();
}

class _GroupSynastryPageState extends State<GroupSynastryPage> {
  final List<GroupMember> _members = [];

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

  @override
  Widget build(BuildContext context) {
    final ready = _members.length >= 3;
    final matrix = _members.length >= 2 ? buildGroupMatrix(_members) : null;

    return Scaffold(
      appBar: AppBar(title: const Text('多人關係圖（合盤矩陣）')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var i = 0; i < _members.length; i++)
                InputChip(
                  label: Text('${i + 1}. ${_members[i].label}'),
                  onDeleted: _members.length > 1
                      ? () => setState(() => _members.removeAt(i))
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
          ),
          const SizedBox(height: 12),
          if (!ready)
            Card(
              color: dk(const Color(0xFFFFF8E1)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '目前已選 ${_members.length} 位成員；請至少加入 3 位成員（如夫妻＋父母、或專案三人以上團隊），即可產生完整兩兩合盤關係矩陣。',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            )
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
      ),
    );
  }
}
