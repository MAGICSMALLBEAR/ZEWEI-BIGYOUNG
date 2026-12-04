part of 'main.dart';

// 盤面：十二宮格、宮格外觀、中宮（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _BoardUi on _ChartPageState {
  void _setBoardZoom(double s) {
    s = s.clamp(1.0, 3.0);
    if (s <= 1.01) {
      _zoomCtrl.value = Matrix4.identity();
      _refresh(() => _zoomed = false);
      return;
    }
    final w = _boardW > 0 ? _boardW : 520.0;
    final h = _boardH > 0 ? _boardH : 650.0;
    _zoomCtrl.value = Matrix4.identity()
      ..translateByDouble(-(s - 1) * w / 2, -(s - 1) * h / 2, 0, 1)
      ..scaleByDouble(s, s, s, 1);
    _refresh(() => _zoomed = true);
  }

  Widget _buildChart(Kb kb) {
    final chart = _chart;
    if (chart == null) return const SizedBox.shrink();
    _syncAnnotations();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 宮格寬由螢幕寬決定，高度多 25%，雙主星＋輔星＋流年／大限才放得下；
        // 寬螢幕中欄高度有限時，改以高度為準讓整盤放得進視窗
        // 外圍標方位時留寬一點的邊，方位字放在邊上
        final pad = _showDirections ? 18.0 : 12.0;
        // 畫筆／縮放列放在盤面下方（不壓在宮格上），高度先扣掉；逐步揭露與錄音列在盤面上方
        final barH = 44.0 +
            (_recActive || _recPlayingSession != null ? 52.0 : 0.0) +
            (_lessonAt != null ? 72.0 : _reveal != null ? 40.0 : 0);
        var cw = (constraints.maxWidth - pad * 2) / 4;
        if (constraints.hasBoundedHeight) {
          cw = math.min(cw, (constraints.maxHeight - pad * 2 - barH) / 5);
        }
        final ch = cw * 1.25;
        final pal = _palette;
        final boardW = cw * 4 + pad * 2, boardH = ch * 4 + pad * 2;
        _boardW = boardW;
        _boardH = boardH;
        void zoomTo(double s) => _setBoardZoom(s);

        final scale = _zoomCtrl.value.getMaxScaleOnAxis();
        return Column(mainAxisSize: MainAxisSize.min, children: [
          if (_recActive || _recPlayingSession != null) _recordingBar(boardW),
          // 講解中由步驟控制揭露，不另顯示揭露列
          if (_lessonAt != null)
            _lessonBar(boardW)
          else if (_reveal != null)
            _revealBar(boardW),
          SizedBox(
            width: boardW,
            height: boardH,
            child: InteractiveViewer(
            key: const ValueKey('board-zoom'),
            transformationController: _zoomCtrl,
            minScale: 1,
            maxScale: 3,
            // 畫筆模式時停用縮放與拖曳，觸控交給筆跡層
            // 只用觸控筆畫時，手指照常拖曳與縮放（觸控筆由筆跡層先搶下）
            panEnabled: _zoomed && (!_annot.editing || _annot.stylusOnly),
            scaleEnabled: _ChartPageState._touchZoom && (!_annot.editing || _annot.stylusOnly),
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
                  child: SizedBox(
                    width: boardW,
                    height: boardH,
                    child: Stack(children: [
                  if (_showDirections) ..._directionLabels(pad, cw, ch, pal),
                  Positioned(
                    left: pad,
                    top: pad,
                    width: cw * 4,
                    height: ch * 4,
                    child: Stack(
                      // 自化箭頭會伸出宮格外緣到盤邊
                      clipBehavior: Clip.none,
                      children: [
                        for (final p in chart.palaces)
                          _palaceTile(kb, p, cw, ch),
                        _centerTile(chart, cw, ch),
                        Positioned.fill(
                          key: const ValueKey('annotation-layer'),
                          child: AnnotationLayer(controller: _annot, askText: _askAnnotationText),
                        ),
                        if (_selfHuaArrows && !_shownTrace && _revealAt(2))
                          Positioned.fill(
                            key: const ValueKey('self-hua-arrows'),
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: SelfHuaArrowPainter(
                                  chart: chart,
                                  grid: _grid,
                                  cellWidth: cw,
                                  cellHeight: ch,
                                  style: _arrow,
                                  longCentripetal: _selfHuaLong,
                                  hiddenHua: _hiddenHua,
                                ),
                              ),
                            ),
                          ),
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
                        else if (_shownFlying != null && _revealAt(2))
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: FlyingLinesPainter(
                                  style: _arrow,
                                  hiddenHua: _hiddenHua,
                                  avoid: palaceNameZones(_grid, cw, ch,
                                      traditional: _boardLayout == 'traditional',
                                      fontScale: _boardFont['name'] ?? 1),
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
                    ]),
                  ),
                ),
              ),
            ),
          ),
          ),
          // 畫筆／縮放鈕（不在分享圖範圍內）：放在盤面正下方靠右，不遮宮格文字
          SizedBox(
            key: const ValueKey('board-tool-row'),
            width: boardW,
            height: 44,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
            fit: BoxFit.scaleDown,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 4)],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_annot.strokes.isNotEmpty && !_annot.editing) ...[
                  IconButton(
                    key: const ValueKey('board-anno-replay'),
                    visualDensity: VisualDensity.compact,
                    tooltip: _annot.replaying ? '結束回放' : '回放筆跡',
                    icon: Icon(_annot.replaying ? Icons.stop_circle_outlined : Icons.play_circle_outline, size: 18),
                    onPressed: _annot.canReplay || _annot.replaying
                        ? () => _refresh(() => _annot.replaying ? _annot.stopReplay() : _annot.startReplay())
                        : null,
                  ),
                  IconButton(
                    key: const ValueKey('board-anno-visible'),
                    visualDensity: VisualDensity.compact,
                    tooltip: _annot.visible ? '隱藏筆跡（分享圖也不帶）' : '顯示筆跡',
                    icon: Icon(_annot.visible ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                    onPressed: () => _refresh(() => _annot.set(visible: !_annot.visible)),
                  ),
                ],
                // 畫筆鍵帶文字與底色，畫筆模式中改實心，壓在宮格文字上也看得到（同 PWA「✎ 畫筆」）
                Tooltip(
                  message: _annot.editing ? '結束畫筆' : '畫筆標註',
                  child: (_annot.editing ? FilledButton.icon : FilledButton.tonalIcon)(
                    key: const ValueKey('board-draw-btn'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 32),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    icon: Icon(_annot.editing ? Icons.edit_off : Icons.draw, size: 20),
                    label: Text(_annot.editing ? '結束畫筆' : '畫筆'),
                    onPressed: () => _refresh(() => _annot.set(editing: !_annot.editing)),
                  ),
                ),
                IconButton(
                  key: const ValueKey('board-fullscreen-btn'),
                  visualDensity: VisualDensity.compact,
                  tooltip: _boardFullscreen ? '離開全螢幕' : '全螢幕看盤',
                  icon: Icon(
                      _boardFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                      size: 18),
                  onPressed: () => _setBoardFullscreen(!_boardFullscreen),
                ),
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
            ),
          ),
        ]);
      },
    );
  }

  Widget _palaceTile(Kb kb, zw.Palace p, double cw, double ch) {
    final sv = _overlay;
    // 逐步揭露（N6）：0 宮名 → 1 主星 → 2 四化 → 3 輔煞 → 4 運限；未開啟時全部顯示
    final stars = _revealAt(1) ? p.stars.where(kb.isMain).toList() : <String>[];
    final hidden = _hiddenStars;
    final aux = !_revealAt(3)
        ? <String>[]
        : visibleAux(p.stars.where((s) => !kb.isMain(s)).toList(), _density)
            .where((s) => !starHidden(s, hidden, auxStar: true))
            .toList();
    final shensha = _showShensha && _revealAt(3)
        ? ss
            .shenshaByPalace(_chart!,
                includeExtended: _showExtendedStars)[p.index]
            .where((s) => !starHidden(s, hidden))
            .toList()
        : const <String>[];
    final gods = _showTwelveGods && _revealAt(3) ? ss.twelveGodsOf(_chart!) : null;
    final arrows = _selfHuaArrows;
    final borrowed = stars.isNotEmpty || !_revealAt(1)
        ? const <String>[]
        : _chart!.palaces[zw.opposite(p.index)].stars.where(kb.isMain).toList();
    final dim = (_shownTrace && !_traceFocus.contains(p.index)) ||
        (!_shownTrace && _focusMask && _selected != null && !focusSet(_selected!).contains(p.index));

    // 自化計算（自化忌、自化祿、自化權、自化科）
    final pGanIdx = zw.ganChars.indexOf(p.gan);
    final pSihua = zw.sihuaQuad(pGanIdx, _chart!.geng, _chart!.school);
    final hh = _hiddenHua;
    final huaOn = _revealAt(2);
    final selfJi = huaOn && !arrows && !hh.contains('忌') && p.stars.contains(pSihua[3]);
    final selfLu = huaOn && !hh.contains('祿') && p.stars.contains(pSihua[0]);
    final selfQuan = huaOn && !hh.contains('權') && p.stars.contains(pSihua[1]);
    final selfKe = huaOn && !hh.contains('科') && p.stars.contains(pSihua[2]);

    // 流運星（流月／流日／流時）
    final activeFlow = (_monthP != null &&
            _activeTrace == null &&
            _revealAt(4) &&
            !hidden.contains('periodHua'))
        ? (_hourP ?? _dayP ?? _monthP!)
        : null;
    final flowHere = activeFlow == null
        ? const <String>[]
        : [
            for (final e in activeFlow.stars.entries)
              if (e.value == p.index) e.key,
          ];
    final godNames = gods == null
        ? const <String>[]
        : [
            for (final g in ss.twelveGodGroups)
              if (!starHidden(gods[g.key]![p.index], hidden))
                DisplayNames.name(g.key, gods[g.key]![p.index])
          ];
    final ageRows = _showPalaceAges && _revealAt(4)
        ? [
            ('流年', zw.annualAgesByPalace(_chart!)[p.index]),
            ('小限', zw.xiaoxianAgesByPalace(_chart!)[p.index]),
          ]
        : const <(String, List<int>)>[];
    final labelCount =
        (sv != null && _activeTrace == null && _revealAt(4)) ? _labelLayers.length : 0;

    final plan = _palacePlan(context, p, stars, borrowed, aux, shensha, flowHere, godNames, ageRows, labelCount, cw, ch);
    if (_boardLayout == 'traditional') {
      return _palaceTileTraditional(
        kb, p, cw, ch, stars, borrowed, aux, shensha, flowHere, godNames, activeFlow, dim, plan,
      );
    }
    return _palaceTileClassic(
      kb, p, cw, ch, stars, borrowed, aux, shensha, flowHere, godNames, activeFlow, ageRows, labelCount, dim, plan,
      selfLu: selfLu, selfQuan: selfQuan, selfKe: selfKe, selfJi: selfJi, arrows: arrows,
    );
  }

  /// 宮格內文字取捨（經典與傳統版型共用溢位清單）
  ({
    CellPlan plan,
    List<String> shownAux,
    List<String> shownShensha,
    Map<String, List<String>> hiddenGroups,
  }) _palacePlan(
    BuildContext context,
    zw.Palace p,
    List<String> stars,
    List<String> borrowed,
    List<String> aux,
    List<String> shensha,
    List<String> flowHere,
    List<String> godNames,
    List<(String, List<int>)> ageRows,
    int labelCount,
    double cw,
    double ch,
  ) {
    final f = _boardFont;
    // 格子放不下時依重要性取捨（cell_fit.dart），放不下的計入 +N
    final m = _CellMeasure(context);
    final innerW = cw - 8;
    final auxLineH = math.max(
        m.lineH(8 * f['aux']!), m.lineH(7 * f['aux']!, w: FontWeight.w700) + 1);
    final labelsH = labelCount * m.lineH(8 * f['period']!);
    final gzH = m.lineH(8 * f['name']!);
    final chipH = m.lineH(7.5 * f['name']!, w: FontWeight.w700) + 1;
    CellPlan fit(double bottomH) => planCell(
          avail: ch - 8 - 2,
          fixed: m.lineH(11 * f['name']!, w: FontWeight.w600) + bottomH,
          mainMin: 0.8 *
              (stars.isNotEmpty
                  ? stars.length * m.lineH(14 * f['main']!, w: FontWeight.w600)
                  : (borrowed.isEmpty ? 1 : 2) * m.lineH(9 * f['main']!)),
          width: innerW,
          auxWidths: [for (final a in aux) _auxChipWidth(m, p, a, f['aux']!)],
          auxRanks: [
            for (final a in aux) auxRank(a, hasHua: _huaList(a).isNotEmpty)
          ],
          auxLineHeight: auxLineH,
          shenshaWidths: [
            for (final s in shensha) m.width(s, 6.5 * f['gods']!) + 0.5
          ],
          shenshaLineHeight: m.lineH(6.5 * f['gods']!, h: 1.15),
          shenshaMaxLines: stars.isNotEmpty ? 1 : 2,
          rows: [
            if (flowHere.isNotEmpty)
              CellRow('flow', m.lineH(7 * f['period']!, w: FontWeight.w600) + 1,
                  flowHere.length),
            if (godNames.isNotEmpty)
              CellRow(
                  'gods', m.lineH(6.5 * f['gods']!, h: 1.15), godNames.length),
            for (final (layer, _) in ageRows)
              CellRow('ages-$layer', m.lineH(7 * f['period']!, h: 1.2), 1),
          ],
        );
    var plan = fit(math.max(labelsH, gzH));
    // 有 +N 時它疊在干支上方；運限宮名不到兩行就要多留這一點高度
    if (plan.overflow && gzH + chipH > labelsH) plan = fit(gzH + chipH);
    final shownAux = [for (final i in plan.auxKeep) aux[i]];
    final shownShensha = [for (final i in plan.shenshaKeep) shensha[i]];
    final hiddenGroups = <String, List<String>>{
      if (shownAux.length < aux.length)
        '輔星': [
          for (final a in aux)
            if (!shownAux.contains(a)) a
        ],
      if (shownShensha.length < shensha.length)
        '神煞雜曜': [
          for (final s in shensha)
            if (!shownShensha.contains(s)) s
        ],
      if (flowHere.isNotEmpty && !plan.rows.contains('flow'))
        '${_hourP?.kind ?? _dayP?.kind ?? _monthP?.kind ?? '流'}星': flowHere,
      if (godNames.isNotEmpty && !plan.rows.contains('gods')) '十二神': godNames,
      for (final (layer, ages) in ageRows)
        if (!plan.rows.contains('ages-$layer')) '$layer歲數': [ages.join('、')],
    };
    return (plan: plan, shownAux: shownAux, shownShensha: shownShensha, hiddenGroups: hiddenGroups);
  }

  void _onPalaceTap(Kb kb, zw.Palace p) {
    if (_flyingSource == p.index && !_flyingHidden) {
      _openPalace(kb, p);
    } else {
      _refresh(() {
        _flyingSource = p.index;
        _selected = p.index;
        _showSelfHua = true;
        _flyingHidden = false;
      });
      if (_recActive) {
        _recordEvent('palace_select', {'palace': p.index});
      }
      CompanionController.instance.onPalaceTap(p, _chart, _overlay);
    }
  }

  Widget _palaceTileTraditional(
    Kb kb,
    zw.Palace p,
    double cw,
    double ch,
    List<String> stars,
    List<String> borrowed,
    List<String> aux,
    List<String> shensha,
    List<String> flowHere,
    List<String> godNames,
    zw.Period? activeFlow,
    bool dim,
    ({
      CellPlan plan,
      List<String> shownAux,
      List<String> shownShensha,
      Map<String, List<String>> hiddenGroups,
    }) packed,
  ) {
    final pos = _grid[p.index]!;
    final sv = _overlay;
    final pal = _palette;
    final f = _boardFont;
    final activeDecade =
        sv != null && p.decade != null && sv.age >= p.decade![0] && sv.age <= p.decade![1];
    final annualAges = zw.annualAgesByPalace(_chart!)[p.index];
    final smallAges = zw.xiaoxianAgesByPalace(_chart!)[p.index];
    final laiyin = laiyinIndex(_chart!) == p.index;

    Widget vStar(String name, {required Color color, required double size, FontWeight weight = FontWeight.w500, bool withBrightness = true}) {
      final br = withBrightness ? p.brightness[name] : null;
      final huas = _huaList(name);
      return Padding(
        padding: const EdgeInsets.only(right: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final ch0 in name.split(''))
              Text(ch0, style: TextStyle(fontSize: size, height: 1.04, fontWeight: weight, color: color)),
            if (br != null)
              Text(DisplayNames.name('brightness', br),
                  style: TextStyle(fontSize: size * 0.66, height: 1.1, color: pal.muted)),
            for (final (layer, mk) in huas)
              Container(
                margin: const EdgeInsets.only(top: 1),
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0.5),
                decoration: BoxDecoration(color: _huaPal.layer(layer), borderRadius: BorderRadius.circular(1.5)),
                child: Text(mk,
                    style: TextStyle(fontSize: size * 0.68, fontWeight: FontWeight.w700, height: 1.05, color: _huaPal.onBadge)),
              ),
          ],
        ),
      );
    }

    return Positioned(
      key: ValueKey('trad-cell-${p.index}'),
      left: pos[0] * cw,
      top: pos[1] * ch,
      width: cw,
      height: ch,
      child: InkWell(
        onTap: () => _onPalaceTap(kb, p),
        onDoubleTap: _toggleFlyingHidden,
        onLongPress: () => _openPalace(kb, p),
        child: Container(
          decoration: _tileDecoration(p.index),
          padding: const EdgeInsets.fromLTRB(3.5, 3, 3.5, 2.5),
          child: Opacity(
            opacity: dim ? 0.3 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (stars.isNotEmpty)
                            for (final s in stars)
                              vStar(s, color: _starPalette.major, size: 11 * f['main']!, weight: FontWeight.w700)
                          else if (_revealAt(1))
                            Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                for (final ch0 in '空宮'.split(''))
                                  Text(ch0, style: TextStyle(fontSize: 9.5 * f['main']!, height: 1.05, color: pal.muted)),
                                if (borrowed.isNotEmpty)
                                  Text('借${borrowed.join('')}',
                                      style: TextStyle(fontSize: 6.5 * f['main']!, color: pal.muted, height: 1.1)),
                              ]),
                            ),
                          for (final a in aux)
                            vStar(
                              a,
                              color: auspiciousStars.contains(a)
                                  ? _starPalette.auspicious
                                  : inauspiciousStars.contains(a)
                                      ? _starPalette.inauspicious
                                      : _starPalette.auxiliary,
                              size: 8.5 * f['aux']!,
                              weight: (auspiciousStars.contains(a) || inauspiciousStars.contains(a)) ? FontWeight.w600 : FontWeight.w400,
                            ),
                          if (_showShensha)
                            for (final s in shensha.take(5))
                              vStar(s, color: pal.shensha, size: 7.5 * f['gods']!, withBrightness: false),
                          for (final fl in flowHere)
                            vStar(fl, color: _huaPal.label(activeFlow!.kind), size: 7.5 * f['period']!, weight: FontWeight.w600, withBrightness: false),
                        ],
                      ),
                    ),
                  ),
                ),
                // 中間居中行運歲數區：大限 + 流年 + 小限
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (p.decade != null && _revealAt(4))
                        Text(
                          '${p.decade![0]}~${p.decade![1]}',
                          style: TextStyle(
                            fontSize: 8.5 * f['period']!,
                            height: 1.1,
                            fontWeight: activeDecade ? FontWeight.w700 : FontWeight.w500,
                            color: activeDecade ? pal.palaceName : pal.muted,
                          ),
                        ),
                      if (_revealAt(4) && (_showPalaceAges || !(_hiddenStars.contains('misc') && _library.settings['showPalaceAges'] == false))) ...[
                        Text(
                          '流年:${annualAges.take(6).join(',')}',
                          style: TextStyle(fontSize: 6.5 * f['period']!, height: 1.1, color: pal.muted),
                        ),
                        Text(
                          '小限:${smallAges.take(6).join(',')}',
                          style: TextStyle(fontSize: 6.5 * f['period']!, height: 1.1, color: pal.muted),
                        ),
                      ],
                      if (godNames.isNotEmpty)
                        Text(
                          godNames.join(' '),
                          style: TextStyle(fontSize: 6 * f['gods']!, height: 1.1, color: pal.gods),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 1.5),
                // 底部四角對稱：左（運限＋[身宮]＋本命宮名＋地支），右（宮干＋筆記/來因）
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (sv != null && _activeTrace == null && _revealAt(4))
                              for (final (layer, per) in _labelLayers)
                                Padding(
                                  padding: const EdgeInsets.only(right: 2.5),
                                  child: Text('${layer[0]}${zw.pn(per.nameAt(p.index))}',
                                      style: TextStyle(fontSize: 7.5 * f['period']!, color: _huaPal.label(layer))),
                                ),
                            if (p.index == _chart!.shenIndex)
                              Container(
                                margin: const EdgeInsets.only(right: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(
                                  border: Border.all(color: pal.palaceName, width: 0.7),
                                  borderRadius: BorderRadius.circular(1.5),
                                ),
                                child: Text('身宮',
                                    style: TextStyle(
                                        fontSize: 7 * f['name']!, fontWeight: FontWeight.w700, color: pal.palaceName)),
                              ),
                            Text('${zw.pn(p.name)} ${p.zhi}',
                                style: TextStyle(
                                    fontSize: 10 * f['name']!, fontWeight: FontWeight.w700, color: pal.palaceName)),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_palaceNote(p.name).isNotEmpty)
                          const Text('✎', style: TextStyle(fontSize: 8.5, color: Color(0xFFB3862C))),
                        if (laiyin)
                          Text('因', style: TextStyle(fontSize: 7.5 * f['name']!, fontWeight: FontWeight.w700, color: _huaPal.hua('祿'))),
                        const SizedBox(width: 1.5),
                        Text(p.gan,
                            style: TextStyle(fontSize: 9.5 * f['name']!, fontWeight: FontWeight.w600, color: pal.ganZhi)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _palaceTileClassic(
    Kb kb,
    zw.Palace p,
    double cw,
    double ch,
    List<String> stars,
    List<String> borrowed,
    List<String> aux,
    List<String> shensha,
    List<String> flowHere,
    List<String> godNames,
    zw.Period? activeFlow,
    List<(String, List<int>)> ageRows,
    int labelCount,
    bool dim,
    ({
      CellPlan plan,
      List<String> shownAux,
      List<String> shownShensha,
      Map<String, List<String>> hiddenGroups,
    }) packed, {
    required bool selfLu,
    required bool selfQuan,
    required bool selfKe,
    required bool selfJi,
    required bool arrows,
  }) {
    final pos = _grid[p.index]!;
    final pal = _palette;
    final f = _boardFont;
    final innerW = cw - 8;
    final plan = packed.plan;
    final shownAux = packed.shownAux;
    final shownShensha = packed.shownShensha;
    final hiddenGroups = packed.hiddenGroups;

    return Positioned(
      key: ValueKey('cell-${p.index}'),
      left: pos[0] * cw,
      top: pos[1] * ch,
      width: cw,
      height: ch,
      child: InkWell(
        onTap: () => _onPalaceTap(kb, p),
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
                              p.decade == null || !_revealAt(4)
                                  ? ''
                                  : '${p.decade![0]}-${p.decade![1]}',
                              style: TextStyle(
                                  fontSize: 8 * f['period']!,
                                  color: pal.muted),
                            ),
                          ),
                        ),
                      ),
                      // 自化徽章多時整組縮小，宮名不再被擠出格外
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: innerW * 0.82),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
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
                                  color: _huaPal.hua('忌'),
                                  borderRadius: BorderRadius.circular(3),
                                  boxShadow: [
                                    BoxShadow(
                                        color: _huaPal.hua('忌'), blurRadius: 2),
                                  ],
                                ),
                                child: Text(
                                  '⟲自化忌',
                                  style: TextStyle(
                                      fontSize: 7.5,
                                      color: _huaPal.onBadge,
                                      fontWeight: FontWeight.bold),
                                ),
                              )
                            else if (_shownSelfHua && !arrows) ...[
                              if (selfLu)
                                Container(
                                  margin: const EdgeInsets.only(right: 2),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 2, vertical: 0.5),
                                  decoration: BoxDecoration(
                                    color: _huaPal.hua('祿'),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    '⟲自化祿',
                                    style: TextStyle(
                                        fontSize: 7,
                                        color: _huaPal.onBadge,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              if (selfQuan)
                                Container(
                                  margin: const EdgeInsets.only(right: 2),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 2, vertical: 0.5),
                                  decoration: BoxDecoration(
                                    color: _huaPal.hua('權'),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    '⟲自化權',
                                    style: TextStyle(
                                        fontSize: 7,
                                        color: _huaPal.onBadge,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              if (selfKe)
                                Container(
                                  margin: const EdgeInsets.only(right: 2),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 2, vertical: 0.5),
                                  decoration: BoxDecoration(
                                    color: _huaPal.hua('科'),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    '⟲自化科',
                                    style: TextStyle(
                                        fontSize: 7,
                                        color: _huaPal.onBadge,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                            Text(
                              '${zw.pn(p.name)}${p.index == _chart!.shenIndex ? '・身' : ''}${p.name == '命宮' && _chart!.school.chartMode != '天盤' ? '(${_chart!.school.chartMode.substring(0, 1)})' : ''}',
                              style: TextStyle(
                                  fontSize: 11 * f['name']!,
                                  fontWeight: FontWeight.w600,
                                  color: pal.palaceName),
                            ),
                          ]),
                        ),
                      ),
                    ],
                  ),
                  // 輔星以「一顆星」為單位換行，星名不會被拆成兩行；放不下的依重要性收進 +N
                  if (shownAux.isNotEmpty)
                    Wrap(
                      key: ValueKey('aux-${p.index}'),
                      alignment: WrapAlignment.end,
                      spacing: 2.5,
                      runSpacing: 1,
                      children: [
                        for (final a in shownAux)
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
                              ..._badges(a, 7 * f['aux']!),
                              ..._extraStarMarks(p, a, 7 * f['aux']!)
                            ]),
                            softWrap: false,
                            style: TextStyle(fontSize: 8 * f['aux']!),
                          ),
                      ],
                    ),
                  if (_showShensha && shownShensha.isNotEmpty)
                    Wrap(
                      key: ValueKey('shensha-${p.index}'),
                      alignment: WrapAlignment.end,
                      spacing: 3,
                      children: [
                        for (final s in shownShensha)
                          Text(s,
                              softWrap: false,
                              style: TextStyle(
                                  fontSize: 6.5 * f['gods']!,
                                  height: 1.15,
                                  color: pal.shensha)),
                      ],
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
                                  fontSize: 14 * f['main']!,
                                  fontWeight: FontWeight.w600,
                                  color: _starPalette.major,
                                ),
                                children: [
                                  if (p.brightness[s] != null)
                                    TextSpan(
                                      text: DisplayNames.name(
                                          'brightness', p.brightness[s]!),
                                      style: TextStyle(
                                          fontSize: 9 * f['main']!,
                                          fontWeight: FontWeight.w400,
                                          color: pal.muted),
                                    ),
                                  ..._badges(s, 9 * f['main']!),
                                  ..._extraStarMarks(p, s, 8 * f['main']!),
                                ],
                              ),
                            ),
                          if (stars.isEmpty && _revealAt(1))
                            Text(
                                '空宮${borrowed.isEmpty ? '' : '\n（借 ${borrowed.join('、')}）'}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 9 * f['main']!,
                                    color: pal.muted)),
                        ],
                      ),
                    ),
                  ),
                  if (plan.rows.contains('gods'))
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        godNames.join(' '),
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 6.5 * f['gods']!,
                            height: 1.15,
                            color: pal.gods),
                      ),
                    ),
                  if (plan.rows.contains('flow'))
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(
                        flowHere.join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 7 * f['period']!,
                            fontWeight: FontWeight.w600,
                            color: _huaPal.label(activeFlow!.kind)),
                      ),
                    ),
                  for (final (layer, ages) in ageRows)
                    if (plan.rows.contains('ages-$layer'))
                      FittedBox(
                        key: ValueKey('ages-$layer-${p.index}'),
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text('$layer ${ages.join(',')}',
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 7 * f['period']!,
                                height: 1.2,
                                color: _huaPal.label(layer)
                                    .withValues(alpha: 0.85))),
                      ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: labelCount == 0
                            ? const SizedBox.shrink()
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.bottomLeft,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (final (layer, per) in _labelLayers)
                                      Text(
                                          '$layer ${zw.pn(per.nameAt(p.index))}',
                                          style: TextStyle(
                                              fontSize: 8 * f['period']!,
                                              color: _huaPal.label(layer))),
                                  ],
                                ),
                              ),
                      ),
                      // +N 疊在干支上方，不和左邊的運限宮名搶寬度
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (plan.overflow)
                            GestureDetector(
                              key: ValueKey('cell-more-${p.index}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _showCellOverflow(
                                  kb, p, plan.hidden, hiddenGroups),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 1),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 2.5),
                                decoration: BoxDecoration(
                                  color: pal.palaceName
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text('+${plan.hidden}',
                                    style: TextStyle(
                                        fontSize: 7.5 * f['name']!,
                                        fontWeight: FontWeight.w700,
                                        color: pal.palaceName)),
                              ),
                            ),
                          Text('${p.gan}${p.zhi}',
                              style: TextStyle(
                                  fontSize: 8 * f['name']!, color: pal.ganZhi)),
                        ],
                      ),
                    ],
                  ),
                ],
              )),
        ),
      ),
    );
  }

  /// 盤面模式一鍵切換（三合／自化／教學）＋ 版型切換（現代卡片／傳統直書）
  Widget _boardModeBar(Kb kb) {
    final mode = boardModeOf(_library.settings);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _chartMenuButton(kb),
        _dialButton(),
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Text('盤面', style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
          const SizedBox(width: 6),
          SegmentedButton<String>(
            key: const ValueKey('board-mode'),
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            segments: [
              for (final e in boardModes.entries)
                ButtonSegment(
                  value: e.key,
                  label: Text(e.value, style: const TextStyle(fontSize: 12)),
                  tooltip: boardModeDesc[e.key],
                ),
            ],
            selected: {if (mode != null) mode},
            onSelectionChanged: (v) {
              if (v.isEmpty) return;
              _applyBoardSettings(boardModePreset(v.first));
            },
          ),
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          const Text('版型', style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
          const SizedBox(width: 6),
          SegmentedButton<String>(
            key: const ValueKey('board-layout-bar'),
            showSelectedIcon: false,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            segments: [
              for (final e in boardLayouts.entries)
                ButtonSegment(
                  value: e.key,
                  label: Text(e.value.substring(0, 2), style: const TextStyle(fontSize: 12)),
                  tooltip: boardLayoutDesc[e.key],
                ),
            ],
            selected: {_boardLayout},
            onSelectionChanged: (v) {
              if (v.isEmpty) return;
              _setBoardLayout(v.first);
            },
          ),
        ]),
        _layerChips(),
        _huaFilterChips(),
      ]),
    );
  }

  /// 盤外圍的方位字（南上北下、東左西右；角落宮依主方向標在上下或左右）
  List<Widget> _directionLabels(double pad, double cw, double ch, BoardPalette pal) {
    final style = TextStyle(fontSize: 8, height: 1.05, color: pal.ganZhi);
    return [
      for (var z = 0; z < 12; z++)
        () {
          final pos = _grid[z]!;
          final side = directionSide(z);
          final label = palaceDirections[z];
          final vertical = side == 'left' || side == 'right';
          final text = Text(vertical ? label.split('').join('\n') : label,
              key: ValueKey('dir-$z'), textAlign: TextAlign.center, style: style);
          return switch (side) {
            'top' => Positioned(left: pad + pos[0] * cw, top: 0, width: cw, height: pad, child: Center(child: text)),
            'bottom' => Positioned(left: pad + pos[0] * cw, top: pad + ch * 4, width: cw, height: pad, child: Center(child: text)),
            'left' => Positioned(left: 0, top: pad + pos[1] * ch, width: pad, height: ch, child: Center(child: text)),
            _ => Positioned(left: pad + cw * 4, top: pad + pos[1] * ch, width: pad, height: ch, child: Center(child: text)),
          };
        }(),
    ];
  }

  /// 這顆星在各層的四化（盤面小標籤用）
  List<(String, String)> _huaList(String star) => [
        if (_revealAt(2))
        for (final h in zw.huaInLayers(
            _chart!,
            _hiddenStars.contains('periodHua') ? const [('本命', null)] : _layers,
            star))
          if ((h.$1 != '本命' || !_hiddenStars.contains('birthHua')) && !_hiddenHua.contains(h.$2)) h,
      ];

  /// 一顆輔星在宮格裡佔的寬度：星名＋四化小標籤＋自化／飛化標記
  double _auxChipWidth(_CellMeasure m, zw.Palace p, String star, double f) {
    final bold =
        auspiciousStars.contains(star) || inauspiciousStars.contains(star);
    var w = m.width(star, 8 * f, w: bold ? FontWeight.w600 : null);
    for (final (_, mk) in _huaList(star)) {
      w += m.width(mk, 7 * f, w: FontWeight.w700) + 4; // 小標籤左距 1、左右內距 1.5
    }
    for (final span in _extraStarMarks(p, star, 7 * f)) {
      if (span is TextSpan && span.text != null) {
        w += m.width(span.text!, 7 * f, w: FontWeight.bold);
      }
    }
    return w + 1;
  }

  /// 點宮格的「+N」：列出這格放不下的內容
  void _showCellOverflow(
      Kb kb, zw.Palace p, int total, Map<String, List<String>> groups) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          key: const ValueKey('cell-overflow-sheet'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('${zw.pn(p.name)}・格內放不下的 $total 項',
                style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('全螢幕、橫放手機或在顯示設定調小盤面字級，可以多放一些。',
                style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 8),
            for (final e in groups.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          width: 72,
                          child: Text(e.key,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600))),
                      Expanded(child: Text(e.value.join('　'))),
                    ]),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: () {
                  Navigator.pop(ctx);
                  _openPalace(kb, p);
                },
                child: const Text('開啟宮位詳情'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 四化小標籤（依層上色）
  List<InlineSpan> _badges(String star, double size) => [
        for (final (layer, mk) in _huaList(star))
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.only(left: 1),
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                  color: _huaPal.layer(layer),
                  borderRadius: BorderRadius.circular(2)),
              child: Text(mk,
                  style: TextStyle(
                      fontSize: size,
                      color: _huaPal.onBadge,
                      fontWeight: FontWeight.w700)),
            ),
          ),
      ];

  /// 宮格外觀：選取宮位時，本宮金框、三方四正淡黃、夾宮淡藍、暗合宮紫框
  BoxDecoration _tileDecoration(int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pal = _palette;
    final roles = _selected == null
        ? const <String>{}
        : {
            for (final (j, role, _) in zw.influence(_selected!))
              if (j == index) role,
          };
    final color = roles.contains('本宮')
        ? pal.selfBg
        : roles.contains('對宮') || roles.contains('三方')
            ? pal.szzBg
            : roles.contains('夾宮')
                ? pal.flankBg
                : pal.tile;
    final borderColor = roles.contains('本宮')
        ? pal.selfRing
        : roles.contains('暗合')
            ? pal.anheRing
            : pal.border;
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
    final pal = _palette;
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
                      if (_selfHuaArrows)
                        Padding(
                          key: const ValueKey('self-hua-legend'),
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Wrap(spacing: 6, children: [
                            for (final h in const ['祿', '權', '科', '忌'])
                              if (!_hiddenHua.contains(h))
                                Text('● $h',
                                    style: TextStyle(fontSize: 9, color: _arrow.color(h))),
                            Text(_selfHuaLong ? '自化：往外離心；向心由對宮穿過中宮' : '自化：往外離心、往內向心',
                                style: TextStyle(fontSize: 8, color: pal.muted)),
                          ]),
                        ),
                      for (final line in _centerLines(chart))
                        switch (line.kind) {
                          CenterLineKind.title => Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(line.value,
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: pal.text)),
                            ),
                          CenterLineKind.summary => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(line.value,
                                  style: TextStyle(
                                      fontSize: 10, color: pal.muted)),
                            ),
                          CenterLineKind.row => _row(line.label, line.value),
                          CenterLineKind.text => Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(line.value,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 10,
                                      height: 1.35,
                                      color: pal.text)),
                            ),
                          CenterLineKind.layers => Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(spacing: 4, children: [
                                for (final (layer, _) in _layers)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                    decoration: BoxDecoration(
                                        color: _huaPal.layer(layer),
                                        borderRadius: BorderRadius.circular(2)),
                                    child: Text(layer,
                                        style: TextStyle(
                                            fontSize: 9,
                                            color: _huaPal.onBadge,
                                            fontWeight: FontWeight.w700)),
                                  ),
                              ]),
                            ),
                          CenterLineKind.bazi => _baziTable(line.value),
                          CenterLineKind.hint => Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(line.value,
                                  style: TextStyle(
                                      fontSize: 8, color: pal.muted)),
                            ),
                        },
                      if (_boardLayout == 'traditional')
                        Padding(
                          key: const ValueKey('trad-center-legend'),
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
                            for (final h in const ['祿', '權', '科', '忌'])
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                      color: _huaPal.hua(h), borderRadius: BorderRadius.circular(1.5)),
                                ),
                                const SizedBox(width: 2),
                                Text(h, style: TextStyle(fontSize: 8.5, color: pal.text)),
                              ]),
                          ]),
                        ),
                    ],
                  ),
                ),
              )),
        ),
      ),
    );
  }

  /// 中宮各行（傳統直書固定納入命主/來因/起運/日主/四柱表；現代卡片依顯示設定）
  List<CenterLine> _centerLines(zw.Chart chart) {
    final layout = _boardLayout == 'traditional'
        ? const [
            CenterItem('summary', true),
            CenterItem('solar', true),
            CenterItem('lunar', true),
            CenterItem('mingzhu', true),
            CenterItem('laiyin', true),
            CenterItem('qiyun', true),
            CenterItem('strength', true),
            CenterItem('baziTable', true),
            CenterItem('annual', true),
            CenterItem('decade', true),
            CenterItem('custom', true),
          ]
        : centerLayoutOf(_library.settings);
    return centerLines(
      CenterContext(
        chart: chart,
        overlay: _overlay,
        privacy: _privacyMode || _projector,
        ageOnly: _projector && _projectorAgeOnly,
        record: _activeRecord,
        sharedText: _library.settings['centerText'] as String? ?? '',
        monthLabel: _monthP?.label,
        dayLabel: _dayP == null
            ? null
            : '${_dayP!.label.split(' ').last}（國曆 $_daySolar）',
        hourLabel: _hourP?.label.split(' ').last,
      ),
      layout,
    );
  }

  /// 中宮八字表：時、日、月、年由左而右（傳統排法）；天干十神在上、干支依五行上色、藏干十神在下
  Widget _baziTable(String value) {
    final parts = value.split('／');
    if (parts.length != 3) return const SizedBox.shrink();
    final gods = parts[0].split(' '), pillars = parts[1].split(' '), hidden = parts[2].split(' ');
    const colors = [Color(0xFF2E7D32), Color(0xFFC62828), Color(0xFF8D6E63), Color(0xFFB8860B), Color(0xFF1565C0)];
    Text gz(String ch) => Text(ch,
        style: TextStyle(
            fontSize: 15, height: 1.15, fontWeight: FontWeight.w700, color: colors[bz.charElement(ch) ?? 2]));
    final muted = TextStyle(fontSize: 8.5, color: _palette.muted, height: 1.15);
    return Padding(
      key: const ValueKey('center-bazi'),
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final i in const [3, 2, 1, 0])
          SizedBox(
            width: 30,
            child: Column(children: [
              Text(const ['年', '月', '日', '時'][i], style: muted),
              Text(gods[i], style: TextStyle(fontSize: 9, color: _palette.text, height: 1.2)),
              gz(pillars[i][0]),
              gz(pillars[i][1]),
              for (final h in hidden[i].split('')) Text(h, style: muted),
            ]),
          ),
      ]),
    );
  }

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          SizedBox(
              width: 30,
              child: Text(k,
                  style: TextStyle(fontSize: 9, color: _palette.muted))),
          Expanded(child: Text(v, style: TextStyle(fontSize: 10, color: _palette.text))),
        ],
      ),
    );
  }
}

/// 宮格取捨用的字寬／行高量測（同一字串、字級、縮放只量一次）
class _CellMeasure {
  _CellMeasure(BuildContext context)
      // 宮格文字繼承 Material 的 bodyMedium（盤面所在 context 在 Scaffold 外，不能用 DefaultTextStyle）
      : _base = Theme.of(context).textTheme.bodyMedium ??
            DefaultTextStyle.of(context).style,
        _scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);

  final TextStyle _base;
  final TextScaler _scaler;
  static final Map<String, Size> _cache = {};

  Size _size(String text, double size, FontWeight? w, double? h) {
    final key =
        '$text|$size|${_scaler.scale(100)}|${w?.value}|$h|${_base.fontFamily}|${_base.height}';
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 4000) _cache.clear();
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: _base.copyWith(fontSize: size, fontWeight: w, height: h)),
      textDirection: TextDirection.ltr,
      textScaler: _scaler,
    )..layout();
    final s = tp.size;
    tp.dispose();
    return _cache[key] = s;
  }

  double width(String text, double size, {FontWeight? w}) =>
      _size(text, size, w, null).width;

  double lineH(double size, {FontWeight? w, double? h}) =>
      _size('國Ag', size, w, h).height;
}
