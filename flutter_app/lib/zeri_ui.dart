part of 'main.dart';

Map<String, Color> get _zeriGradeColor => {
  '大吉': dk(const Color(0xFF107C41)),
  '吉': dk(const Color(0xFF2E7D32)),
  '平': dk(const Color(0xFF8A8378)),
  '凶': dk(const Color(0xFFB3121B)),
};

extension _ZeriUi on _ChartPageState {
  /// 擇日：選事項與天數，列出最適合與最該避開的日子，點選即切到該流日（流時）
  void _openZeri() {
    final chart = _chart!;
    var eventKey = 'contract';
    var span = 30;
    var skipAlmanacJi = false;
    var advancedMode = true;
    final today = DateTime.now();
    final alm = AlmanacTable.instance;
    _sheet<void>((ctx, update) {
      final ev = zr.zeriEventByKey[eventKey]!;
      final allDays = zr.zeriRange(chart, eventKey, today.year, today.month, today.day, span,
          advanced: advancedMode);
      AlmanacDay? almOf(zr.ZeriDay d) => alm == null ? null : almanacDay(alm, d.y, d.m, d.d);
      // 「避開黃曆忌」：最適合的日子排除農民曆當天忌這件事的
      final days = skipAlmanacJi && alm != null
          ? allDays.where((d) => almanacFit(almOf(d)!, eventKey) != '忌').toList()
          : allDays;
      final best = zr.zeriBest(days, 10);
      final worst = ([...days]..sort((a, b) =>
              a.score != b.score ? a.score - b.score : a.dateText.compareTo(b.dateText)))
          .take(5)
          .where((d) => d.score < 0)
          .toList();

      void pick(zr.ZeriDay d, [int? hz]) {
        _refresh(() {
          _year = d.lunar.year;
          _fm = d.lunar.month;
          _fmLeap = d.lunar.isLeap;
          _fd = d.lunar.day;
          _fh = hz;
          _rebuild();
        });
        Navigator.pop(ctx);
      }

      Widget dayTile(zr.ZeriDay d) {
        final a = almOf(d);
        final fit = a == null ? '' : almanacFit(a, eventKey);
        return ExpansionTile(
            key: ValueKey('zeri-${d.dateText}'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(left: 8, bottom: 8),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: Text.rich(TextSpan(children: [
              TextSpan(
                  text: '${d.dateText}　',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              TextSpan(
                  text: '${d.grade} ${d.score > 0 ? '+' : ''}${d.score}',
                  style: TextStyle(
                      color: _zeriGradeColor[d.grade], fontWeight: FontWeight.w700)),
              if (fit.isNotEmpty)
                TextSpan(
                    text: '　黃曆$fit',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: fit == '宜' ? dk(const Color(0xFF107C41)) : dk(const Color(0xFFB3121B)))),
            ])),
            subtitle: Text(
                '農曆${d.lunar.isLeap ? '閏' : ''}${d.lunar.month}月${d.lunar.day}日 ${d.period.label.split(' ').last}日'
                '${d.bestHours.isEmpty ? '' : '　宜 ${d.bestHours.map((h) => h.hourText).join('、')}'}'
                '${a == null ? '' : '\n黃曆 ${a.zhiXing}日 ${a.tianShen}${a.isHuangDao ? '黃道' : '黑道'} ${a.chong} ${a.sha}'}',
                style: const TextStyle(fontSize: 12)),
            children: [
              if (a != null) ...[
                Text('農民曆宜：${a.yi.join('、')}', style: TextStyle(fontSize: 12, height: 1.5, color: dk(const Color(0xFF107C41)))),
                Text('農民曆忌：${a.ji.join('、')}', style: TextStyle(fontSize: 12, height: 1.5, color: dk(const Color(0xFFB3121B)))),
                const SizedBox(height: 4),
              ],
              if (d.reasons.isEmpty)
                const Text('流日四化沒有進入相關宮位（平日）。', style: TextStyle(fontSize: 12)),
              for (final r in d.reasons) Text('・$r', style: const TextStyle(fontSize: 12, height: 1.5)),
              for (final h in d.bestHours) ...[
                const SizedBox(height: 4),
                Text('${h.hourText}　+${h.score}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                for (final r in h.reasons)
                  Text('　・$r', style: const TextStyle(fontSize: 11.5, height: 1.5)),
              ],
              Wrap(spacing: 6, children: [
                TextButton(onPressed: () => pick(d), child: const Text('看這天的流日盤')),
                if (d.bestHours.isNotEmpty)
                  TextButton(
                      onPressed: () => pick(d, d.bestHours.first.hourZhi),
                      child: Text('看${zw.zhiChars[d.bestHours.first.hourZhi]}時流時盤')),
              ]),
            ],
          );
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('擇日', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        DropdownButton<String>(
          value: eventKey,
          isExpanded: true,
          items: [
            for (final e in zr.zeriEvents) DropdownMenuItem(value: e.key, child: Text(e.label)),
          ],
          onChanged: (v) => update(() => eventKey = v!),
        ),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 30, label: Text('30 天')),
            ButtonSegment(value: 60, label: Text('60 天')),
            ButtonSegment(value: 90, label: Text('90 天')),
          ],
          selected: {span},
          onSelectionChanged: (v) => update(() => span = v.first),
        ),
        const SizedBox(height: 6),
        Text('${zw.PalaceNaming.text(ev.note)}相關宮位：${ev.palaces.map(zw.pn).join('、')}（${zw.pn(ev.palaces.first)}為主宮，分數加倍）。',
            style: const TextStyle(fontSize: 12)),
        Text(
            '評分：流日（流時）化祿入 +3、化權／化科入 +2、化忌入 −4、化忌沖 −3、日祿 +1、羊陀 −1。'
            '子時依門派設定：晚子時算隔日者，前一晚 23 點起即屬當日子時。僅供參考，重大決定請配合本命、大限、流年整體判斷。',
            style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
        SwitchListTile(
          key: const ValueKey('zeri-advanced'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: advancedMode,
          onChanged: (v) => update(() => advancedMode = v),
          title: const Text('納入生肖／日柱避沖與大限流年連動', style: TextStyle(fontSize: 13)),
        ),
        if (alm != null) ...[
          Text('黃曆：每一天旁邊列出農民曆的值日（建除）、黃道黑道、沖煞與宜忌；'
              '「黃曆宜／忌」表示農民曆當天宜或忌「${ev.label}」相關的項目（${almanacTerms[eventKey]!.join('、')}）。',
              style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
          SwitchListTile(
            key: const ValueKey('zeri-skip-ji'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: skipAlmanacJi,
            onChanged: (v) => update(() => skipAlmanacJi = v),
            title: const Text('避開黃曆忌的日子', style: TextStyle(fontSize: 13)),
          ),
        ],
        const Divider(),
        Text('最適合的日子（${today.month}/${today.day} 起 $span 天）',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        for (final d in best) dayTile(d),
        if (worst.isNotEmpty) ...[
          const Divider(),
          Text('盡量避開',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: dk(const Color(0xFFB3121B)))),
          for (final d in worst) dayTile(d),
        ],
      ]);
    });
  }
}
