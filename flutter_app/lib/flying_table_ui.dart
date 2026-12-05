import 'package:material_ui/material_ui.dart';

import 'arrow_style.dart';
import 'dark_adapt.dart';
import 'palace_tools.dart';
import 'ziwei.dart' as zw;

/// 十二宮飛化總表：飛出（每宮宮干四化去哪裡）與飛入統計（每宮被祿權科忌打到幾次）。
class FlyingTableView extends StatefulWidget {
  const FlyingTableView({super.key, required this.chart, this.onPalaceTap, this.arrow});
  final zw.Chart chart;

  /// 四化顏色（跟著四化配色或自訂）；沒給就用全域箭頭設定
  final ArrowStyle? arrow;

  /// 點宮名：開該宮的飛星細節
  final void Function(int palace)? onPalaceTap;

  @override
  State<FlyingTableView> createState() => _FlyingTableViewState();
}

class _FlyingTableViewState extends State<FlyingTableView> {
  int _tabIndex = 0; // 0=飛入統計, 1=飛出去向, 2=因果忌格與得失

  static Color get _muted => dk(const Color(0xFF8A8378));
  ArrowStyle get _arrow => widget.arrow ?? arrowNotifier.value;

  @override
  Widget build(BuildContext context) {
    final t = FlyingTable(widget.chart);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = dark ? Colors.white24 : const Color(0xFFE0DAD0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('十二宮飛化總表', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      Text('各宮以宮干起四化（庚干：${widget.chart.geng}）。點宮名看該宮飛星細節。',
          style: TextStyle(fontSize: 12, color: _muted)),
      const SizedBox(height: 8),
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 0, label: Text('飛入統計')),
          ButtonSegment(value: 1, label: Text('飛出去向')),
          ButtonSegment(value: 2, label: Text('因果忌格')),
        ],
        selected: {_tabIndex},
        onSelectionChanged: (v) => setState(() => _tabIndex = v.first),
      ),
      const SizedBox(height: 8),
      if (_tabIndex == 2)
        _buildKarmaAndMatrix(context)
      else ...[
        if (_tabIndex == 0) ..._summary(t),
        Table(
          border: TableBorder.all(color: line, width: 0.6),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {0: FixedColumnWidth(58)},
          children: [
            TableRow(
              decoration: BoxDecoration(color: dark ? Colors.white10 : const Color(0xFFF5F0E6)),
              children: [
                _head('宮位'),
                if (_tabIndex == 0) _head('生年'),
                for (final h in huaOrder) _head('化$h', color: _arrow.color(h)),
                if (_tabIndex == 0) _head('忌沖', color: _arrow.color('忌')),
              ],
            ),
            for (final i in t.order) _tabIndex == 0 ? _inRow(t, i) : _outRow(t, i),
          ],
        ),
        const SizedBox(height: 8),
        Text(
            _tabIndex == 0
                ? '數字＝12 個宮干的該化飛入本宮幾次（含本宮自化）。忌入 2 次以上標紅、祿入 2 次以上標綠。'
                : '格內為化入的宮位與星曜；「自化」＝本宮宮干化本宮的星。',
            style: TextStyle(fontSize: 11, color: _muted)),
      ],
    ]);
  }

  Widget _buildKarmaAndMatrix(BuildContext context) {
    final chart = widget.chart;
    final matrix = evaluateInternalExternalMatrix(chart);
    final specialJi = scanSpecialJiPatterns(chart);
    final faxiang = faxiangOf(chart);
    final dark = Theme.of(context).brightness == Brightness.dark;

    Widget card(String title, List<Widget> children, {Color? headerColor}) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: dark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFFAF7F2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: dark ? Colors.white12 : const Color(0xFFE8E0D5)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: headerColor)),
          const SizedBox(height: 6),
          ...children,
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      card('六內（我宮）vs 六外（他宮）體用得失', [
        Wrap(spacing: 8, runSpacing: 4, children: [
          Chip(
            label: Text(matrix.archetype, style: const TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: dk(const Color(0xFF6C3483)).withValues(alpha: 0.15),
          ),
          Chip(
            label: Text('淨受益：${matrix.netBenefit >= 0 ? "+" : ""}${matrix.netBenefit}'),
            backgroundColor: (matrix.netBenefit >= 0 ? dk(const Color(0xFF107C41)) : dk(const Color(0xFFD83B01))).withValues(alpha: 0.15),
          ),
          Chip(
            label: Text('外流耗損分：${matrix.lossRisk}'),
            backgroundColor: dk(Colors.grey).withValues(alpha: 0.15),
          ),
        ]),
        const SizedBox(height: 4),
        Text(matrix.archetypeDesc, style: const TextStyle(fontSize: 12.5, height: 1.5)),
        const SizedBox(height: 8),
        Text('・我宮化入我宮（內飛內）：${matrix.inToIn.total}（祿${matrix.inToIn.lu} 權${matrix.inToIn.quan} 科${matrix.inToIn.ke} 忌${matrix.inToIn.ji}）· 自得自受、能力累積', style: const TextStyle(fontSize: 12)),
        Text('・我宮化入他宮（內飛外）：${matrix.inToOut.total}（祿${matrix.inToOut.lu} 權${matrix.inToOut.quan} 科${matrix.inToOut.ke} 忌${matrix.inToOut.ji}）· 資源外溢、布施牽掛', style: const TextStyle(fontSize: 12)),
        Text('・他宮化入我宮（外飛內）：${matrix.outToIn.total}（祿${matrix.outToIn.lu} 權${matrix.outToIn.quan} 科${matrix.outToIn.ke} 忌${matrix.outToIn.ji}）· 外界滋養、貴人利益', style: const TextStyle(fontSize: 12)),
        Text('・他宮化入他宮（外飛外）：${matrix.outToOut.total}（祿${matrix.outToOut.lu} 權${matrix.outToOut.quan} 科${matrix.outToOut.ke} 忌${matrix.outToOut.ji}）· 外事自轉、隨緣隨境', style: const TextStyle(fontSize: 12)),
      ], headerColor: dk(const Color(0xFF6C3483))),

      card('飛星特殊忌格（十二忌論）', [
        if (specialJi.isEmpty)
          Text('全盤無逆水忌、順水忌、拆馬忌、絕命忌等極端凶忌格，氣機流轉平和。', style: TextStyle(fontSize: 12.5, color: _muted))
        else
          for (final sj in specialJi)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  margin: const EdgeInsets.only(right: 6, top: 2),
                  decoration: BoxDecoration(
                    color: sj.isAuspicious ? dk(const Color(0xFF107C41)) : dk(const Color(0xFFD83B01)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(sj.isAuspicious ? '反發吉格' : '凶格警報', style: TextStyle(color: dk(Colors.white), fontSize: 10, fontWeight: FontWeight.bold)),
                ),
                Expanded(
                  child: Text(sj.summary, style: const TextStyle(fontSize: 12.5, height: 1.4)),
                ),
              ]),
            ),
      ], headerColor: dk(const Color(0xFFB3121B))),

      card('欽天自化法象生年（自化尋根·體用因果）', [
        Text('「自化為用，生年為體；自化必法象生年」。透過後天自化回溯先天定業因由：', style: TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(height: 6),
        if (faxiang.isEmpty)
          Text('本盤無向心或離心自化，無須法象生年。', style: TextStyle(fontSize: 12.5, color: _muted))
        else
          for (final fx in faxiang)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text('【${zw.pn(fx.palaceName)}】${fx.selfHua.kind}自化${fx.selfHua.hua} ➔ 法象生年${fx.selfHua.hua}【${zw.pn(fx.birthPalaceName)}】', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: dk(Colors.purple).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(fx.relationType, style: TextStyle(fontSize: 10.5, color: dk(Colors.purple), fontWeight: FontWeight.w600)),
                  ),
                ]),
                Text(fx.summary, style: TextStyle(fontSize: 11.5, color: _muted, height: 1.4)),
              ]),
            ),
      ], headerColor: dk(const Color(0xFF14508C))),
    ]);
  }

  List<Widget> _summary(FlyingTable t) {
    String names(List<int> ps) => ps.map((i) => zw.pn(t.chart.palaces[i].name)).join('、');
    final ji = t.mostHit('忌'), lu = t.mostHit('祿'), clash = t.mostClashed();
    return [
      if (ji.isNotEmpty)
        Text('忌入最多：${names(ji)}（${t.count(ji.first, '忌')} 次）',
            style: TextStyle(fontSize: 13, color: _arrow.color('忌'))),
      if (clash.isNotEmpty)
        Text('被忌沖最多：${names(clash)}（${t.clashCount(clash.first)} 次）',
            style: TextStyle(fontSize: 13, color: _arrow.color('忌'))),
      if (lu.isNotEmpty)
        Text('祿入最多：${names(lu)}（${t.count(lu.first, '祿')} 次）',
            style: TextStyle(fontSize: 13, color: _arrow.color('祿'))),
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
          Text('${p.gan}${p.zhi}', style: TextStyle(fontSize: 10, color: _muted)),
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
                  ? dk(const Color(0x33D83B01))
                  : dk(const Color(0x33107C41));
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
            color: strong ? dk(const Color(0x33D83B01)) : null,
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
                      color: m.self ? _arrow.color(m.hua) : null)),
              Text(m.star, style: TextStyle(fontSize: 10, color: _muted)),
            ]),
          ),
      ]);
}
