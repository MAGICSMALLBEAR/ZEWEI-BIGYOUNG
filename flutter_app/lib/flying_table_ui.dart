import 'package:material_ui/material_ui.dart';

import 'arrow_style.dart';
import 'palace_tools.dart';
import 'ziwei.dart' as zw;

/// 十二宮飛化總表：飛出（每宮宮干四化去哪裡）與飛入統計（每宮被祿權科忌打到幾次）。
class FlyingTableView extends StatefulWidget {
  const FlyingTableView({super.key, required this.chart, this.onPalaceTap});
  final zw.Chart chart;

  /// 點宮名：開該宮的飛星細節
  final void Function(int palace)? onPalaceTap;

  @override
  State<FlyingTableView> createState() => _FlyingTableViewState();
}

class _FlyingTableViewState extends State<FlyingTableView> {
  bool _incoming = true;

  static const _muted = Color(0xFF8A8378);

  @override
  Widget build(BuildContext context) {
    final t = FlyingTable(widget.chart);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = dark ? Colors.white24 : const Color(0xFFE0DAD0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('十二宮飛化總表', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      Text('各宮以宮干起四化（庚干：${widget.chart.geng}）。點宮名看該宮飛星細節。',
          style: const TextStyle(fontSize: 12, color: _muted)),
      const SizedBox(height: 8),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('飛入統計')),
          ButtonSegment(value: false, label: Text('飛出去向')),
        ],
        selected: {_incoming},
        onSelectionChanged: (v) => setState(() => _incoming = v.first),
      ),
      const SizedBox(height: 8),
      if (_incoming) ..._summary(t),
      Table(
        border: TableBorder.all(color: line, width: 0.6),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: const {0: FixedColumnWidth(58)},
        children: [
          TableRow(
            decoration: BoxDecoration(color: dark ? Colors.white10 : const Color(0xFFF5F0E6)),
            children: [
              _head('宮位'),
              if (_incoming) _head('生年'),
              for (final h in huaOrder) _head('化$h', color: arrowNotifier.value.color(h)),
              if (_incoming) _head('忌沖', color: arrowNotifier.value.color('忌')),
            ],
          ),
          for (final i in t.order) _incoming ? _inRow(t, i) : _outRow(t, i),
        ],
      ),
      const SizedBox(height: 8),
      Text(
          _incoming
              ? '數字＝12 個宮干的該化飛入本宮幾次（含本宮自化）。忌入 2 次以上標紅、祿入 2 次以上標綠。'
              : '格內為化入的宮位與星曜；「自化」＝本宮宮干化本宮的星。',
          style: const TextStyle(fontSize: 11, color: _muted)),
    ]);
  }

  List<Widget> _summary(FlyingTable t) {
    String names(List<int> ps) => ps.map((i) => zw.pn(t.chart.palaces[i].name)).join('、');
    final ji = t.mostHit('忌'), lu = t.mostHit('祿'), clash = t.mostClashed();
    return [
      if (ji.isNotEmpty)
        Text('忌入最多：${names(ji)}（${t.count(ji.first, '忌')} 次）',
            style: TextStyle(fontSize: 13, color: arrowNotifier.value.color('忌'))),
      if (clash.isNotEmpty)
        Text('被忌沖最多：${names(clash)}（${t.clashCount(clash.first)} 次）',
            style: TextStyle(fontSize: 13, color: arrowNotifier.value.color('忌'))),
      if (lu.isNotEmpty)
        Text('祿入最多：${names(lu)}（${t.count(lu.first, '祿')} 次）',
            style: TextStyle(fontSize: 13, color: arrowNotifier.value.color('祿'))),
      const SizedBox(height: 6),
    ];
  }

  Widget _head(String s, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(s,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
      );

  Widget _palaceCell(int i) {
    final p = widget.chart.palaces[i];
    return InkWell(
      onTap: widget.onPalaceTap == null ? null : () => widget.onPalaceTap!(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(children: [
          Text(zw.pn(p.name), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          Text('${p.gan}${p.zhi}', style: const TextStyle(fontSize: 10, color: _muted)),
        ]),
      ),
    );
  }

  TableRow _inRow(FlyingTable t, int i) {
    final birth = t.birthHua(i);
    return TableRow(children: [
      _palaceCell(i),
      Text(birth.join(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
      for (final h in huaOrder)
        () {
          final n = t.count(i, h);
          final strong = n >= 2 && (h == '忌' || h == '祿');
          final bg = !strong
              ? null
              : h == '忌'
                  ? const Color(0x33D83B01)
                  : const Color(0x33107C41);
          return Tooltip(
            message: [
              for (final m in t.into(i, h))
                '${zw.pn(t.chart.palaces[m.source].name)}干 ${m.star}化$h${m.self ? '（自化）' : ''}'
            ].join('\n'),
            child: Container(
              color: bg,
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(n == 0 ? '·' : '$n',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: strong ? FontWeight.w700 : FontWeight.normal,
                      color: n == 0 ? _muted : null)),
            ),
          );
        }(),
      () {
        final cn = t.clashCount(i);
        final strong = cn >= 2;
        return Tooltip(
          message: [
            for (final m in t.clashInto(i))
              '${zw.pn(t.chart.palaces[m.source].name)}干 ${m.star}化忌入對宮（${zw.pn(t.chart.palaces[m.target].name)}）沖本宮'
          ].join('\n'),
          child: Container(
            color: strong ? const Color(0x33D83B01) : null,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(cn == 0 ? '·' : '$cn',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: strong ? FontWeight.w700 : FontWeight.normal,
                    color: cn == 0 ? _muted : null)),
          ),
        );
      }(),
    ]);
  }

  TableRow _outRow(FlyingTable t, int i) => TableRow(children: [
        _palaceCell(i),
        for (final m in t.out[i])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(children: [
              Text(m.self ? '自化' : zw.pn(t.chart.palaces[m.target].name),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: m.self ? FontWeight.w700 : FontWeight.normal,
                      color: m.self ? arrowNotifier.value.color(m.hua) : null)),
              Text(m.star, style: const TextStyle(fontSize: 10, color: _muted)),
            ]),
          ),
      ]);
}
