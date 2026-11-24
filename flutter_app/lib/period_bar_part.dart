part of 'main.dart';

// 運限選擇：大限／流年／流月／流日／流時（自 main.dart 拆出；與 _ChartPageState 共用狀態）

const _labelColor = {
  '大限': Color(0xFF14508C),
  '流年': Color(0xFFB3121B),
  '小限': Color(0xFFC2185B),
  '流月': Color(0xFF7D3C98),
  '流日': Color(0xFFB9670E),
  '流時': Color(0xFF117A65),
};

extension _PeriodBarUi on _ChartPageState {
  /// 大限分頁下方的八字大運列：十步大運與起運虛歲，目前所在的高亮；點選跳到該步起始年
  Widget _baziLuckRow(zw.Chart c, TextStyle muted) {
    final l = bz.baziLuck(c);
    final age = _overlay?.age;
    final cur = age == null ? null : l.stepAtAge(age);
    return SingleChildScrollView(
      key: const ValueKey('bazi-luck-row'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(left: 2, top: 4),
      child: Row(children: [
        Tooltip(
          message: '${l.startText}（${l.forward ? '順' : '逆'}行，以${l.term.name}計）',
          child: Text('八字大運', style: muted.copyWith(fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 6),
        for (var i = 0; i < l.pillars.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ChoiceChip(
              key: ValueKey('bazi-luck-$i'),
              label: Text('${bz.gz(l.pillars[i])} ${l.ageAt(i)}', style: const TextStyle(fontSize: 12)),
              selected: i == cur,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (_) {
                _periodTab = '流年';
                _setYear(l.yearAt(i));
              },
            ),
          ),
      ]),
    );
  }

  // ------------------------------------------------------------ 運限選擇：大限／流年／流月／流日／流時
  /// 盤面顯示的層級（大耕進階班 p7「一次最多疊三張盤」預設取最內三層；全層模式全取）
  List<(String, zw.Period?)> get _layers {
    final sv = _overlay;
    if (sv == null) return const [('本命', null)];
    final chain = <(String, zw.Period?)>[
      ('本命', null),
      ('大限', sv.decade),
      if (_showXiaoxian) ('小限', sv.small),
      ('流年', sv.annual),
      if (_monthP != null) ('流月', _monthP),
      if (_dayP != null) ('流日', _dayP),
      if (_hourP != null) ('流時', _hourP),
    ];
    if (_fullLayers) return chain;
    return chain.sublist(math.max(0, chain.length - 3));
  }

  /// 宮格下方標籤：由內而外取 _palaceLabelCount 層（全層展開模式則全顯）
  List<(String, zw.Period)> get _labelLayers {
    final list = [
      for (final (l, p) in _layers.reversed)
        if (p != null) (l, p),
    ];
    if (_fullLayers) return list;
    return list.take(_palaceLabelCount).toList();
  }

  /// 一鍵將大限、流年、流月、流日、流時同步至當前時間
  void _syncToNow() {
    final now = DateTime.now();
    final lDate = zw.toLunar(now.year, now.month, now.day);
    final hz = zw.hourZhi(now.hour);
    _setYear(lDate.year);
    _fm = lDate.month;
    _fmLeap = lDate.isLeap;
    _fd = lDate.day;
    _fh = hz;
    _periodTab = '流時';
    _rebuild();
  }

  void _pickFlow(
      {int? month, bool leap = false, int? day, int? hour, int level = 0}) {
    // level 1＝流月、2＝流日、3＝流時；點已選的同一格＝取消該層（連同更內層）
    switch (level) {
      case 1:
        final same = _fm == month && _fmLeap == leap;
        _fm = same ? null : month;
        _fmLeap = same ? false : leap;
        if (same) _fd = _fh = null;
      case 2:
        final same = _fd == day;
        _fd = same ? null : day;
        if (same) _fh = null;
      case 3:
        _fh = _fh == hour ? null : hour;
    }
    _rebuild();
  }

  /// 運限列：上排五個分頁（大限／流年／流月／流日／流時，顯示目前所選），
  /// 下排只列出目前分頁的選項；選好一層自動跳到下一層。
  Widget _buildPeriodBar() {
    final c = _chart;
    if (c == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final decades = [
      for (final p in c.palaces)
        if (p.decade != null) p
    ]..sort((a, b) => a.decade![0].compareTo(b.decade![0]));
    final age = _year == null ? null : _year! - c.lunar.year + 1;
    final cur = age == null
        ? null
        : decades
            .where((p) => age >= p.decade![0] && age <= p.decade![1])
            .firstOrNull;
    // 童限：起大限前（虛歲 1 到局數減 1），依《紫微斗數全書》安童限訣取宮
    final start = decades.first.decade![0];
    final inTong = age != null && age >= 1 && age < start;
    const muted = TextStyle(fontSize: 11, color: Color(0xFF8A8378));

    Widget chip(String text, bool sel, VoidCallback onTap) {
      final c = Padding(
        padding: const EdgeInsets.only(right: 4),
        child: ChoiceChip(
          label: Text(text, style: const TextStyle(fontSize: 12)),
          selected: sel,
          showCheckmark: false,
          onSelected: (_) => onTap(),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        ),
      );
      // 選中的選項自動捲進畫面（只捲這一列，不動整頁）
      return sel ? _AutoReveal(key: ValueKey('reveal-$text'), child: c) : c;
    }

    String gz(int y) =>
        '${zw.ganChars[(y - 4) % 10]}${zw.zhiChars[(y - 4) % 12]}';

    final thisYear = _thisLunarYear;
    final leapM = _year == null ? null : zw.leapMonthOf(_year!);
    final days = _fm == null || _year == null
        ? 0
        : zw.daysInLunarMonth(_year!, _fm!, leap: _fmLeap);

    final tabs = <(String, String, bool)>[
      (
        '大限',
        inTong
            ? (c.school.childhood == '小限' ? '起運前小限' : '童限')
            : cur == null
                ? '—'
                : '${cur.decade![0]}–${cur.decade![1]}',
        true
      ),
      ('流年', _year == null ? '不疊' : '$_year', true),
      (
        '流月',
        _fm == null
            ? '—'
            : '${_fmLeap ? '閏' : ''}${_lunarMonthNames[_fm! - 1]}',
        _overlay != null
      ),
      ('流日', _fd == null ? '—' : _lunarDayName(_fd!), _monthP != null),
      ('流時', _fh == null ? '—' : '${zw.zhiChars[_fh!]}時', _dayP != null),
    ];

    var tab = _periodTab;
    if (!tabs.any((t) => t.$1 == tab && t.$3)) tab = '流年';

    final List<Widget> options = switch (tab) {
      '大限' => [
          if (start > 1)
            Tooltip(
              message: c.school.childhood == '小限'
                  ? '起運前沿用小限宮位與順逆，不另起大限四化與流曜'
                  : '起大限前的童限（《紫微斗數全書》安童限訣）：一歲命宮、二歲財帛、三歲疾厄、四歲夫妻、五歲福德、六歲官祿',
              child: chip(
                  '${c.school.childhood == '小限' ? '起運前小限' : '童限'} 1-${start - 1}',
                  inTong, () {
                _periodTab = '流年';
                inTong ? _refresh(() {}) : _setYear(c.lunar.year);
              }),
            ),
          for (final p in decades)
            chip('${p.decade![0]}-${p.decade![1]} ${p.gan}${p.zhi}', p == cur,
                () {
              _periodTab = '流年';
              p == cur
                  ? _refresh(() {})
                  : _setYear(c.lunar.year + p.decade![0] - 1);
            }),
        ],
      '流年' => [
          SizedBox(
            width: 84,
            child: TextField(
              decoration: const InputDecoration(
                labelText: '流年',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              controller: _yearCtrl,
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed == _year) return;
                _year = parsed;
                _rebuild();
              },
              onSubmitted: (v) {
                _year = int.tryParse(v.trim());
                _rebuild();
              },
            ),
          ),
          const SizedBox(width: 6),
          // 快捷鍵：今年依農曆年（春節前仍是前一年），可跳出目前大限
          for (final (label, y) in [
            ('去年', thisYear - 1),
            ('今年', thisYear),
            ('明年', thisYear + 1)
          ])
            chip('$label ${gz(y)}', y == _year, () => _setYear(y)),
          chip('📍 此時此刻', false, _syncToNow),
          if (inTong) ...[
            const SizedBox(height: 22, child: VerticalDivider(width: 10)),
            for (var a = 1; a < start; a++)
              chip(
                  '${c.lunar.year + a - 1} ${gz(c.lunar.year + a - 1)}',
                  c.lunar.year + a - 1 == _year,
                  () => _setYear(c.lunar.year + a - 1)),
          ],
          if (cur != null) ...[
            const SizedBox(height: 22, child: VerticalDivider(width: 10)),
            for (var a = cur.decade![0]; a <= cur.decade![1]; a++)
              chip(
                  '${c.lunar.year + a - 1} ${gz(c.lunar.year + a - 1)}',
                  c.lunar.year + a - 1 == _year,
                  () => _setYear(c.lunar.year + a - 1)),
          ],
          chip('不疊', _year == null, () => _setYear(null)),
        ],
      '流月' => [
          for (var m = 1; m <= 12; m++) ...[
            chip('$m月', _fm == m && !_fmLeap, () {
              if (!(_fm == m && !_fmLeap)) _periodTab = '流日';
              _pickFlow(level: 1, month: m);
            }),
            if (leapM == m)
              chip('閏$m月', _fm == m && _fmLeap, () {
                if (!(_fm == m && _fmLeap)) _periodTab = '流日';
                _pickFlow(level: 1, month: m, leap: true);
              }),
          ],
        ],
      '流日' => [
          for (var d = 1; d <= days; d++)
            chip('$d', _fd == d, () {
              if (_fd != d) _periodTab = '流時';
              _pickFlow(level: 2, day: d);
            }),
        ],
      _ => [
          for (var h = 0; h < 12; h++)
            chip(zw.zhiChars[h], _fh == h, () => _pickFlow(level: 3, hour: h)),
        ],
    };

    Widget tabWidget((String, String, bool) t) {
      final sel = t.$1 == tab;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Material(
            key: ValueKey('periodTab-${t.$1}'),
            color: sel
                ? (isDark ? const Color(0xFF423315) : const Color(0xFFFBE9C4))
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                  color: sel
                      ? const Color(0xFFC8962E)
                      : (isDark
                          ? const Color(0xFF2A2A30)
                          : const Color(0xFFE6E1D8))),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: t.$3 ? () => _refresh(() => _periodTab = t.$1) : null,
              child: Opacity(
                opacity: t.$3 ? 1 : 0.35,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Column(children: [
                    Text(t.$1,
                        style: TextStyle(
                            fontSize: 10,
                            color: _labelColor[t.$1],
                            fontWeight: FontWeight.w600)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(t.$2,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [for (final t in tabs) tabWidget(t)]),
        const SizedBox(height: 4),
        SingleChildScrollView(
          key: const ValueKey('periodOptions'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(left: 2, top: 6),
          child: Row(children: options),
        ),
        if (tab == '大限') _baziLuckRow(c, muted),
        if (_monthP != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 2, top: 2),
            child: Text(
              [
                _monthP!.label,
                if (_dayP != null) '${_dayP!.label}（國曆 $_daySolar）',
                if (_hourP != null) _hourP!.label,
                '　盤面：${_layers.map((e) => e.$1).join('／')}',
              ].join('　'),
              style: muted,
            ),
          ),
          () {
            final activeP = _hourP ?? _dayP ?? _monthP!;
            final stemLabel = '${activeP.kind}${zw.ganChars[activeP.gan]}干';
            final sihuaStr = ['祿', '權', '科', '忌']
                .map((mk) => '${activeP.sihuaMap[mk]}$mk')
                .join('・');
            final starsStr = activeP.stars.entries
                .map((e) => '${e.key}${zw.zhiChars[e.value]}')
                .join(' ');
            return Padding(
              padding: const EdgeInsets.only(left: 2, top: 1),
              child: Text(
                '$stemLabel四化：$sihuaStr　流曜：$starsStr',
                style: muted.copyWith(fontSize: 10.5),
              ),
            );
          }(),
        ],
      ]),
    );
  }
}
