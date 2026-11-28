part of 'main.dart';

/// 寬螢幕（Windows 桌面、平板橫向）三欄排版：
/// 左欄命盤輸入與工具 → 中欄大尺寸十二宮 → 右欄所選宮位的解讀。
/// 鍵盤：方向鍵切換宮位、PageUp／PageDown 切換流年、Esc 取消選取。
const double wideBreakpoint = 1100;

/// 盤面格座標 → 宮位地支序（_grid 的反查）
final Map<(int, int), int> _gridIndex = {
  for (final e in _grid.entries) (e.value[0], e.value[1]): e.key,
};

extension _WideLayout on _ChartPageState {
  bool get _wide => MediaQuery.sizeOf(context).width >= wideBreakpoint;

  /// 方向鍵移動：沿 4×4 外圈找下一格，中間四格跳過
  int? _moveSelection(int from, int dx, int dy) {
    final pos = _grid[from]!;
    var x = pos[0], y = pos[1];
    for (var step = 0; step < 3; step++) {
      x += dx;
      y += dy;
      if (x < 0 || x > 3 || y < 0 || y > 3) return null;
      final hit = _gridIndex[(x, y)];
      if (hit != null) return hit;
    }
    return null;
  }

  KeyEventResult _onWideKey(FocusNode node, KeyEvent e, Kb kb) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    if (k == LogicalKeyboardKey.f11) {
      if (e is KeyDownEvent && _chart != null) {
        _setBoardFullscreen(!_boardFullscreen);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (ctrl && e is KeyDownEvent) {
      if (k == LogicalKeyboardKey.keyK) {
        _openToolGroup(kb, null);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.keyF) {
        if (_userDataReady) _openSearch();
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.keyS) {
        if (_userDataReady && _chart != null) _saveCurrentChart();
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.keyO) {
        if (_userDataReady) _openRecords();
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.keyB) {
        _refresh(() => _showLeftPane = !_showLeftPane);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.keyI) {
        _refresh(() => _showRightPane = !_showRightPane);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.equal ||
          k == LogicalKeyboardKey.add ||
          k == LogicalKeyboardKey.numpadAdd) {
        final cur = _zoomCtrl.value.getMaxScaleOnAxis();
        _setBoardZoom(cur + 0.25);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.minus ||
          k == LogicalKeyboardKey.numpadSubtract) {
        final cur = _zoomCtrl.value.getMaxScaleOnAxis();
        _setBoardZoom(cur - 0.25);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.digit0 ||
          k == LogicalKeyboardKey.numpad0) {
        _setBoardZoom(1.0);
        return KeyEventResult.handled;
      }
    }
    // 正在輸入文字時不攔截一般方向鍵／Esc
    final primary = FocusManager.instance.primaryFocus;
    if (primary?.context?.widget is EditableText) return KeyEventResult.ignored;
    final chart = _chart;
    if (chart == null) return KeyEventResult.ignored;
    final cur = _selected ?? chart.mingIndex;
    (int, int)? dir;
    if (k == LogicalKeyboardKey.arrowLeft) dir = (-1, 0);
    if (k == LogicalKeyboardKey.arrowRight) dir = (1, 0);
    if (k == LogicalKeyboardKey.arrowUp) dir = (0, -1);
    if (k == LogicalKeyboardKey.arrowDown) dir = (0, 1);
    if (dir != null) {
      final next = _selected == null ? cur : _moveSelection(cur, dir.$1, dir.$2);
      if (next != null) _refresh(() => _selected = next);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.pageUp || k == LogicalKeyboardKey.pageDown) {
      final y = _year ?? DateTime.now().year;
      _refresh(() => _setYear(y + (k == LogicalKeyboardKey.pageUp ? -1 : 1)));
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape) {
      _refresh(() {
        _selected = null;
        _flyingSource = null;
        _showSelfHua = false;
      });
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _wideResizeHandle({
    required Color divider,
    required void Function(double delta) onDrag,
    required VoidCallback onReset,
  }) =>
      MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
          onDoubleTap: onReset,
          child: SizedBox(
            width: 7,
            child: Center(child: Container(width: 1, color: divider)),
          ),
        ),
      );

  Widget _buildWideLayout(Kb kb) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final divider = isDark ? const Color(0xFF2A2A30) : const Color(0xFFE6E1D8);
    final winW = MediaQuery.sizeOf(context).width;
    final defaultLeft = winW < 1320 ? 320.0 : (winW < 1600 ? 360.0 : 390.0);
    final defaultRight = winW < 1320 ? 340.0 : (winW < 1600 ? 380.0 : 420.0);
    final leftW = (_leftPaneWidth ?? defaultLeft).clamp(260.0, 520.0);
    final rightW = (_rightPaneWidth ?? defaultRight).clamp(260.0, 520.0);
    final chart = _chart;
    final shown = chart == null ? null : chart.palaces[_selected ?? chart.mingIndex];
    return Focus(
      autofocus: true,
      onKeyEvent: (node, e) => _onWideKey(node, e, kb),
      child: Stack(
        children: [
          Column(children: [
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_showLeftPane) ...[
              // 左欄：輸入表單、運限、工具
              SizedBox(
                width: leftW,
                child: Scrollbar(
                  controller: _leftPaneScroll,
                  interactive: true,
                  child: SingleChildScrollView(
                    controller: _leftPaneScroll,
                    child: Column(children: [
                      _buildForm(kb),
                      _hintText(),
                      _calendarBanner(),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(_error!, style: TextStyle(color: dk(Colors.red))),
                        ),
                      _buildPeriodBar(),
                      _toolsStatus(),
                      _quickBar(kb),
                      _traceStepsPanel(),
                      const Divider(height: 16),
                      _buildToolGroupsInline(kb),
                    ]),
                  ),
                ),
              ),
              _wideResizeHandle(
                divider: divider,
                onDrag: (dx) => _refresh(
                    () => _leftPaneWidth = (leftW + dx).clamp(260.0, 520.0)),
                onReset: () => _refresh(() => _leftPaneWidth = null),
              ),
            ],
            // 中欄：盤面，依視窗高度縮放
            Expanded(
              child: Column(children: [
                _boardModeBar(),
                _annotationBar(),
                Expanded(child: Center(child: _buildChart(kb))),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('方向鍵切換宮位　PageUp／PageDown 換流年　Ctrl+K 找功能　Ctrl+S 儲存　F11 全螢幕　Esc 取消',
                      style: TextStyle(
                          fontSize: 11,
                          color: isDark ? const Color(0xFF8C8C9A) : const Color(0xFF8A8378))),
                ),
              ]),
            ),
            if (_showRightPane) ...[
              _wideResizeHandle(
                divider: divider,
                onDrag: (dx) => _refresh(
                    () => _rightPaneWidth = (rightW - dx).clamp(260.0, 520.0)),
                onReset: () => _refresh(() => _rightPaneWidth = null),
              ),
              // 右欄：所選宮位解讀（未選時顯示命宮）
              SizedBox(
                width: rightW,
                child: shown == null
                    ? const Center(child: Text('請先排盤'))
                    : Scrollbar(
                        controller: _rightPaneScroll,
                        interactive: true,
                        child: ListView(
                          key: ValueKey('wide-detail-${shown.index}'),
                          controller: _rightPaneScroll,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          children: [
                            if (_selected == null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text('點選宮位或用方向鍵切換；目前顯示命宮',
                                    style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
                              ),
                            ..._palaceDetail(kb, shown, (action) => action()),
                          ],
                        ),
                      ),
              ),
            ],
          ]),
        ),
        _buildTopicBar(kb),
      ]),
      CompanionFloatingWidget(
        chart: _chart,
        onAskAi: (prompt) => _openAiAssistant(
          kb,
          initialTab: 1,
          initialPrompt: prompt,
        ),
      ),
    ],
  ),
);
  }
}
