/// 應期查詢介面：掃描未來 10 年流年與 120 個流月，列出最強祿忌引動年月與判斷式依據。
library;

import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'yingqi.dart';
import 'ziwei.dart' as zw;

class YingqiPage extends StatefulWidget {
  const YingqiPage({
    super.key,
    required this.chart,
    required this.initialStartYear,
    this.onSelectPeriod,
  });

  final zw.Chart chart;
  final int initialStartYear;
  final void Function(int year, int month)? onSelectPeriod;

  @override
  State<YingqiPage> createState() => _YingqiPageState();
}

class _YingqiPageState extends State<YingqiPage> {
  String _selectedTargetId = defaultYingqiTargets.first.id;
  String? _customPalace;
  String _customDir = '吉';
  late int _startYear;

  @override
  void initState() {
    super.initState();
    _startYear = widget.initialStartYear.clamp(widget.chart.birthY, 2590);
  }

  YingqiReport _buildReport() {
    if (_selectedTargetId == 'custom') {
      return scanYingqi(
        widget.chart,
        startYear: _startYear,
        customPalace: _customPalace ?? '夫妻',
        customDirection: _customDir,
      );
    }
    final target = defaultYingqiTargets.firstWhere(
      (t) => t.id == _selectedTargetId,
      orElse: () => defaultYingqiTargets.first,
    );
    return scanYingqi(widget.chart, startYear: _startYear, target: target);
  }

  @override
  Widget build(BuildContext context) {
    final rep = _buildReport();
    final isBad = rep.direction == '凶';

    return Scaffold(
      appBar: AppBar(title: const Text('應期查詢（未來 10 年掃描）')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Row(
            children: [
              const Text('起始年：', style: TextStyle(fontWeight: FontWeight.w600)),
              IconButton(
                tooltip: '前一年',
                icon: const Icon(Icons.chevron_left),
                onPressed: _startYear > widget.chart.birthY
                    ? () => setState(() => _startYear--)
                    : null,
              ),
              Text('$_startYear – ${_startYear + 9}（10 年 120 月）',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              IconButton(
                tooltip: '後一年',
                icon: const Icon(Icons.chevron_right),
                onPressed: _startYear < 2590
                    ? () => setState(() => _startYear++)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in defaultYingqiTargets)
                ChoiceChip(
                  label: Text(t.label, style: const TextStyle(fontSize: 12)),
                  selected: _selectedTargetId == t.id,
                  onSelected: (_) => setState(() => _selectedTargetId = t.id),
                ),
              ChoiceChip(
                label: const Text('自訂宮位', style: TextStyle(fontSize: 12)),
                selected: _selectedTargetId == 'custom',
                onSelected: (_) => setState(() {
                  _selectedTargetId = 'custom';
                  _customPalace ??= '夫妻';
                }),
              ),
            ],
          ),
          if (_selectedTargetId == 'custom') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _customPalace ?? '夫妻',
                    decoration:
                        const InputDecoration(labelText: '目標宮位', isDense: true),
                    items: [
                      for (final p in zw.palaceNames)
                        DropdownMenuItem(value: p, child: Text(zw.pn(p))),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _customPalace = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _customDir,
                    decoration:
                        const InputDecoration(labelText: '搜尋引動方向', isDense: true),
                    items: const [
                      DropdownMenuItem(value: '吉', child: Text('吉（祿／權／科）')),
                      DropdownMenuItem(value: '凶', child: Text('凶（忌／雙忌沖）')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _customDir = v);
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Card(
            color: isBad ? dk(const Color(0xFFFFF3E0)) : dk(const Color(0xFFE8F5E9)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '【${rep.targetLabel}】主看【${zw.pn(rep.primaryPalace)}】（搜尋${rep.direction}引動）。'
                '下方依「流年三代判斷式＋流月命宮／四化疊宮深度」由強到弱排序：',
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text('各年度最強月分速覽',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final h in rep.yearlyBest)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      label: Text('${h.year} 農${h.month}月（${h.score}分）',
                          style: const TextStyle(fontSize: 11.5)),
                      onPressed: widget.onSelectPeriod == null
                          ? null
                          : () {
                              widget.onSelectPeriod!(h.year, h.month);
                              Navigator.of(context).pop();
                            },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text('引動最強排行前 ${rep.topMonths.length} 名年月',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (var i = 0; i < rep.topMonths.length; i++) ...[
            () {
              final h = rep.topMonths[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 13,
                            backgroundColor: isBad
                                ? dk(const Color(0xFFC62828))
                                : dk(const Color(0xFF2E7D32)),
                            child: Text('${i + 1}',
                                style: TextStyle(
                                    color: dk(Colors.white), fontSize: 11)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${h.monthLabel}（虛歲 ${h.age}）',
                              style: const TextStyle(
                                  fontSize: 14.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('強度 ${h.score}',
                                style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (final reason in h.evidence)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text('✓ $reason',
                              style: const TextStyle(fontSize: 12.5)),
                        ),
                      if (h.caution != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('⚠ ${h.caution}',
                              style: TextStyle(
                                  fontSize: 12, color: dk(const Color(0xFFBF360C)))),
                        ),
                      if (widget.onSelectPeriod != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 15),
                            label: const Text('切換盤面至此年月',
                                style: TextStyle(fontSize: 12)),
                            onPressed: () {
                              widget.onSelectPeriod!(h.year, h.month);
                              Navigator.of(context).pop();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }(),
          ],
        ],
      ),
    );
  }
}
