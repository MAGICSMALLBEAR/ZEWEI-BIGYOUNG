part of 'main.dart';

// 盤面：十二宮格、宮格外觀、中宮（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _BoardUi on _ChartPageState {
  Widget _buildChart(Kb kb) {
    final chart = _chart;
    if (chart == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 宮格寬由螢幕寬決定，高度多 25%，雙主星＋輔星＋流年／大限才放得下；
        // 寬螢幕中欄高度有限時，改以高度為準讓整盤放得進視窗
        var cw = (constraints.maxWidth - 24) / 4;
        if (constraints.hasBoundedHeight) {
          cw = math.min(cw, (constraints.maxHeight - 24) / 5);
        }
        final ch = cw * 1.25;
        final pal = _palette;
        final boardW = cw * 4 + 24, boardH = ch * 4 + 24;
        void zoomTo(double s) {
          s = s.clamp(1.0, 3.0);
          _zoomCtrl.value = Matrix4.identity()
            ..translateByDouble(
                -(s - 1) * boardW / 2, -(s - 1) * boardH / 2, 0, 1)
            ..scaleByDouble(s, s, s, 1);
          _refresh(() => _zoomed = s > 1.01);
        }

        final scale = _zoomCtrl.value.getMaxScaleOnAxis();
        return Stack(children: [
          InteractiveViewer(
            key: const ValueKey('board-zoom'),
            transformationController: _zoomCtrl,
            minScale: 1,
            maxScale: 3,
            panEnabled: _zoomed,
            scaleEnabled: _ChartPageState._touchZoom,
            clipBehavior: Clip.hardEdge,
            onInteractionEnd: (_) {
              final z = _zoomCtrl.value.getMaxScaleOnAxis() > 1.01;
              if (z != _zoomed) _refresh(() => _zoomed = z);
            },
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: RepaintBoundary(
                key: _shareKey,
                child: Container(
                  color: pal.board,
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: cw * 4,
                    height: ch * 4,
                    child: Stack(
                      children: [
                        for (final p in chart.palaces)
                          _palaceTile(kb, p, cw, ch),
                        _centerTile(chart, cw, ch),
                        if (_shownTrace)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: SihuaTracePainter(
                                  chart: chart,
                                  traceResult: _activeTrace!,
                                  activeStep: _activeTraceStep,
                                  grid: _grid,
                                  cellWidth: cw,
                                  cellHeight: ch,
                                  isDark: isDark,
                                ),
                              ),
                            ),
                          )
                        else if (_shownFlying != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: FlyingLinesPainter(
                                  style: arrowNotifier.value,
                                  chart: chart,
                                  sourceIndex: _shownFlying!,
                                  grid: _grid,
                                  cellWidth: cw,
                                  cellHeight: ch,
                                  isDark: isDark,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 縮放鈕（不在分享圖範圍內）
          Positioned(
            right: 2,
            bottom: 2,
            child: Opacity(
              opacity: 0.85,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_zoomed)
                  IconButton(
                    key: const ValueKey('zoom-reset'),
                    visualDensity: VisualDensity.compact,
                    tooltip: '還原大小',
                    icon: const Icon(Icons.fit_screen, size: 18),
                    onPressed: () => zoomTo(1),
                  ),
                IconButton(
                  key: const ValueKey('zoom-out'),
                  visualDensity: VisualDensity.compact,
                  tooltip: '縮小',
                  icon: const Icon(Icons.zoom_out, size: 18),
                  onPressed: _zoomed ? () => zoomTo(scale / 1.25) : null,
                ),
                IconButton(
                  key: const ValueKey('zoom-in'),
                  visualDensity: VisualDensity.compact,
                  tooltip: '放大（手機也可雙指縮放）',
                  icon: const Icon(Icons.zoom_in, size: 18),
                  onPressed: scale < 2.99 ? () => zoomTo(scale * 1.25) : null,
                ),
              ]),
            ),
          ),
        ]);
      },
    );
  }

  Widget _palaceTile(Kb kb, zw.Palace p, double cw, double ch) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pos = _grid[p.index]!;
    final sv = _overlay;
    final stars = p.stars.where(kb.isMain).toList();
    final aux =
        visibleAux(p.stars.where((s) => !kb.isMain(s)).toList(), _density);
    final pal = _palette;
    final shensha = _showShensha
        ? ss.shenshaByPalace(_chart!,
            includeExtended: _showExtendedStars)[p.index]
        : const <String>[];
    final gods = _showTwelveGods ? ss.twelveGodsOf(_chart!) : null;
    final borrowed = stars.isNotEmpty
        ? const <String>[]
        : _chart!.palaces[zw.opposite(p.index)].stars.where(kb.isMain).toList();
    final dim = _shownTrace && !_traceFocus.contains(p.index);

    // 自化計算（自化忌、自化祿、自化權、自化科）
    final pGanIdx = zw.ganChars.indexOf(p.gan);
    final pSihua = zw.sihuaQuad(pGanIdx, _chart!.geng, _chart!.school);
    final selfJi = p.stars.contains(pSihua[3]);
    final selfLu = p.stars.contains(pSihua[0]);
    final selfQuan = p.stars.contains(pSihua[1]);
    final selfKe = p.stars.contains(pSihua[2]);

    return Positioned(
      left: pos[0] * cw,
      top: pos[1] * ch,
      width: cw,
      height: ch,
      child: InkWell(
        onTap: () {
          if (_flyingSource == p.index && !_flyingHidden) {
            _openPalace(kb, p);
          } else {
            _refresh(() {
              _flyingSource = p.index;
              _selected = p.index;
              _showSelfHua = true;
              _flyingHidden = false;
            });
            CompanionController.instance.onPalaceTap(p, _chart, _overlay);
          }
        },
        onDoubleTap: _toggleFlyingHidden,
        onLongPress: () => _openPalace(kb, p),
        child: Container(
          decoration: _tileDecoration(p.index),
          padding: const EdgeInsets.all(4),
          // 由上而下排：宮名列 → 輔星 → 主星（佔剩餘空間、必要時縮小）→ 流年／大限＋干支，彼此不重疊
          child: Opacity(
              opacity: dim ? 0.3 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              p.decade == null
                                  ? ''
                                  : '${p.decade![0]}-${p.decade![1]}',
                              style: const TextStyle(
                                  fontSize: 8, color: Color(0xFFAAAAAA)),
                            ),
                          ),
                        ),
                      ),
                      if (_palaceNote(p.name).isNotEmpty)
                        Padding(
                          key: ValueKey('note-mark-${p.name}'),
                          padding: const EdgeInsets.only(right: 2),
                          child: const Text('✎',
                              style: TextStyle(
                                  fontSize: 9, color: Color(0xFFB3862C))),
                        ),
                      if (selfJi)
                        Container(
                          margin: const EdgeInsets.only(right: 2),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 2.5, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD83B01),
                            borderRadius: BorderRadius.circular(3),
                            boxShadow: const [
                              BoxShadow(color: Colors.redAccent, blurRadius: 2),
                            ],
                          ),
                          child: const Text(
                            '⟲自化忌',
                            style: TextStyle(
                                fontSize: 7.5,
                                color: Colors.white,
                                fontWeight: FontWeight.bold),
                          ),
                        )
                      else if (_shownSelfHua) ...[
                        if (selfLu)
                          Container(
                            margin: const EdgeInsets.only(right: 2),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 2, vertical: 0.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF107C41),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: const Text(
                              '⟲自化祿',
                              style: TextStyle(
                                  fontSize: 7,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        if (selfQuan)
                          Container(
                            margin: const EdgeInsets.only(right: 2),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 2, vertical: 0.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF7A209E),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: const Text(
                              '⟲自化權',
                              style: TextStyle(
                                  fontSize: 7,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        if (selfKe)
                          Container(
                            margin: const EdgeInsets.only(right: 2),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 2, vertical: 0.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0078D4),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: const Text(
                              '⟲自化科',
                              style: TextStyle(
                                  fontSize: 7,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                      Text(
                        '${zw.pn(p.name)}${p.index == _chart!.shenIndex ? '・身' : ''}${p.name == '命宮' && _chart!.school.chartMode != '天盤' ? '(${_chart!.school.chartMode.substring(0, 1)})' : ''}',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: pal.palaceName),
                      ),
                    ],
                  ),
                  // 輔星以「一顆星」為單位換行，星名不會被拆成兩行，限制高度保護主星空間
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: ch * 0.28),
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 2.5,
                        runSpacing: 1,
                        children: [
                          for (final a in aux)
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: a,
                                  style: TextStyle(
                                    color: auspiciousStars.contains(a)
                                        ? _starPalette.auspicious
                                        : inauspiciousStars.contains(a)
                                            ? _starPalette.inauspicious
                                            : _starPalette.auxiliary,
                                    fontWeight: auspiciousStars.contains(a) ||
                                            inauspiciousStars.contains(a)
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                                ..._badges(a, 7),
                                ..._extraStarMarks(p, a, 7)
                              ]),
                              softWrap: false,
                              style: const TextStyle(fontSize: 8),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (_showShensha && shensha.isNotEmpty)
                    Text(
                      shensha.join(' '),
                      textAlign: TextAlign.end,
                      maxLines: stars.isNotEmpty ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 6.5,
                          height: 1.15,
                          color: isDark
                              ? const Color(0xFF8C8C9A)
                              : const Color(0xFF7A7A8C)),
                    ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final s in stars)
                            Text.rich(
                              TextSpan(
                                text: s,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _starPalette.major,
                                ),
                                children: [
                                  if (p.brightness[s] != null)
                                    TextSpan(
                                      text: DisplayNames.name(
                                          'brightness', p.brightness[s]!),
                                      style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w400,
                                          color: Color(0xFF8A8378)),
                                    ),
                                  ..._badges(s, 9),
                                  ..._extraStarMarks(p, s, 8),
                                ],
                              ),
                            ),
                          if (stars.isEmpty)
                            Text(
                                '空宮${borrowed.isEmpty ? '' : '\n（借 ${borrowed.join('、')}）'}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 9, color: Color(0xFFA39C92))),
                        ],
                      ),
                    ),
                  ),
                  if (gods != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        [
                          for (final g in ss.twelveGodGroups)
                            DisplayNames.name(g.key, gods[g.key]![p.index])
                        ].join(' '),
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 6.5,
                            height: 1.15,
                            color: Color(0xFF8A6D3B)),
                      ),
                    ),
                  if (_monthP != null && _activeTrace == null) ...[
                    () {
                      final activeFlow = _hourP ?? _dayP ?? _monthP!;
                      final flowHere = [
                        for (final e in activeFlow.stars.entries)
                          if (e.value == p.index) e.key,
                      ];
                      if (flowHere.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          flowHere.join(' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 7,
                              fontWeight: FontWeight.w600,
                              color: _labelColor[activeFlow.kind] ??
                                  const Color(0xFF7D3C98)),
                        ),
                      );
                    }(),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (sv != null && _activeTrace == null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (layer, per) in _labelLayers)
                              Text('$layer ${zw.pn(per.nameAt(p.index))}',
                                  style: TextStyle(
                                      fontSize: 8, color: _labelColor[layer])),
                          ],
                        ),
                      const Spacer(),
                      Text('${p.gan}${p.zhi}',
                          style: TextStyle(fontSize: 8, color: pal.ganZhi)),
                    ],
                  ),
                ],
              )),
        ),
      ),
    );
  }

  /// 四化小標籤（依層上色）
  List<InlineSpan> _badges(String star, double size) => [
        for (final (layer, mk) in zw.huaInLayers(_chart!, _layers, star))
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.only(left: 1),
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                  color: Color(zw.layerColor[layer]!),
                  borderRadius: BorderRadius.circular(2)),
              child: Text(mk,
                  style: TextStyle(
                      fontSize: size,
                      color: Colors.white,
                      fontWeight: FontWeight.w700)),
            ),
          ),
      ];

  /// 宮格外觀：選取宮位時，本宮金框、三方四正淡黃、夾宮淡藍、暗合宮紫框
  BoxDecoration _tileDecoration(int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roles = _selected == null
        ? const <String>{}
        : {
            for (final (j, role, _) in zw.influence(_selected!))
              if (j == index) role,
          };
    final color = roles.contains('本宮')
        ? (isDark ? const Color(0xFF423315) : const Color(0xFFFBE9C4))
        : roles.contains('對宮') || roles.contains('三方')
            ? (isDark ? const Color(0xFF2C2412) : const Color(0xFFFDF4DF))
            : roles.contains('夾宮')
                ? (isDark ? const Color(0xFF162533) : const Color(0xFFE9F1F8))
                : _palette.tile;
    final borderColor = roles.contains('本宮')
        ? const Color(0xFFC8962E)
        : roles.contains('暗合')
            ? const Color(0xFF9A7CC0)
            : _palette.border;
    final width = roles.contains('本宮') || roles.contains('暗合') ? 2.0 : 0.8;
    final flying = _shownFlying != null &&
        flyingFrom(_chart!, _shownFlying!).any((m) => m.target == index);
    final onCard = _cardHighlightIndices.contains(index);

    final bStyle = _borderStyle;
    BorderRadius? borderRadius;
    List<BoxShadow>? shadows;
    double effectiveWidth = width;

    if (bStyle == 'rounded') {
      borderRadius = BorderRadius.circular(8);
      shadows = [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];
    } else if (bStyle == 'minimal') {
      effectiveWidth = (width == 0.8) ? 0.4 : width;
    } else if (bStyle == 'traditional') {
      borderRadius = BorderRadius.circular(2);
      effectiveWidth = (width == 0.8) ? 1.4 : width;
    }

    return BoxDecoration(
        color: color,
        borderRadius: borderRadius,
        boxShadow: shadows,
        border: Border.all(
            color: onCard
                ? Colors.deepPurple
                : _relativeTarget == index
                    ? Colors.teal
                    : _shownFlying == index
                        ? Colors.deepOrange
                        : flying
                            ? Colors.purple
                            : borderColor,
            width: onCard ||
                    _relativeTarget == index ||
                    _shownFlying == index ||
                    flying
                ? 2.5
                : effectiveWidth));
  }

  Widget _centerTile(zw.Chart chart, double cw, double ch) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Positioned(
      left: cw,
      top: ch,
      width: cw * 2,
      height: ch * 2,
      child: GestureDetector(
        onTap: _openChartInfo,
        child: Container(
          decoration: BoxDecoration(
              color: _palette.center,
              border: Border.all(color: _palette.centerBorder, width: 0.8)),
          padding: const EdgeInsets.all(8),
          // 選了流月／流日／流時會多幾行，放不下就整塊縮小；四化追蹤時變淡，讓連線清楚
          child: Opacity(
              opacity: _shownTrace ? 0.3 : 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: cw * 2 - 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final line in _centerLines(chart))
                        switch (line.kind) {
                          CenterLineKind.title => Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(line.value,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700)),
                            ),
                          CenterLineKind.summary => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(line.value,
                                  style: const TextStyle(
                                      fontSize: 10, color: Color(0xFF666666))),
                            ),
                          CenterLineKind.row => _row(line.label, line.value),
                          CenterLineKind.text => Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(line.value,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 10,
                                      height: 1.35,
                                      color: isDark
                                          ? const Color(0xFFDDD6C8)
                                          : const Color(0xFF5B4A2E))),
                            ),
                          CenterLineKind.layers => Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(spacing: 4, children: [
                                for (final (layer, _) in _layers)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                    decoration: BoxDecoration(
                                        color: Color(zw.layerColor[layer]!),
                                        borderRadius: BorderRadius.circular(2)),
                                    child: Text(layer,
                                        style: const TextStyle(
                                            fontSize: 9,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700)),
                                  ),
                              ]),
                            ),
                          CenterLineKind.hint => Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(line.value,
                                  style: const TextStyle(
                                      fontSize: 8, color: Color(0xFFAAAAAA))),
                            ),
                        },
                    ],
                  ),
                ),
              )),
        ),
      ),
    );
  }

  /// 中宮各行（顯示設定的「中宮顯示」決定項目與順序）
  List<CenterLine> _centerLines(zw.Chart chart) => centerLines(
        CenterContext(
          chart: chart,
          overlay: _overlay,
          privacy: _privacyMode,
          record: _activeRecord,
          sharedText: _library.settings['centerText'] as String? ?? '',
          monthLabel: _monthP?.label,
          dayLabel: _dayP == null
              ? null
              : '${_dayP!.label.split(' ').last}（國曆 $_daySolar）',
          hourLabel: _hourP?.label.split(' ').last,
        ),
        centerLayoutOf(_library.settings),
      );

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          SizedBox(
              width: 30,
              child: Text(k,
                  style:
                      const TextStyle(fontSize: 9, color: Color(0xFF999999)))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 10))),
        ],
      ),
    );
  }
}
