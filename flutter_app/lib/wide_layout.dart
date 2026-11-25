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

  KeyEventResult _onWideKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    // 正在輸入文字時不攔截
    final primary = FocusManager.instance.primaryFocus;
    if (primary?.context?.widget is EditableText) return KeyEventResult.ignored;
    final chart = _chart;
    if (chart == null) return KeyEventResult.ignored;
    final k = e.logicalKey;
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

  Widget _buildWideLayout(Kb kb) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final divider = isDark ? const Color(0xFF2A2A30) : const Color(0xFFE6E1D8);
    final chart = _chart;
    final shown = chart == null ? null : chart.palaces[_selected ?? chart.mingIndex];
    return Focus(
      autofocus: true,
      onKeyEvent: _onWideKey,
      child: Stack(
        children: [
          Column(children: [
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // 左欄：輸入表單、運限、工具
            SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(children: [
                  _buildForm(kb),
                  _hintText(),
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
            VerticalDivider(width: 1, color: divider),
            // 中欄：盤面，依視窗高度縮放
            Expanded(
              child: Column(children: [
                _boardModeBar(),
                _annotationBar(),
                Expanded(child: Center(child: _buildChart(kb))),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('方向鍵切換宮位　PageUp／PageDown 切換流年　Esc 取消選取',
                      style: TextStyle(
                          fontSize: 11,
                          color: isDark ? const Color(0xFF8C8C9A) : const Color(0xFF8A8378))),
                ),
              ]),
            ),
            VerticalDivider(width: 1, color: divider),
            // 右欄：所選宮位解讀（未選時顯示命宮）
            SizedBox(
              width: 420,
              child: shown == null
                  ? const Center(child: Text('請先排盤'))
                  : ListView(
                      key: ValueKey('wide-detail-${shown.index}'),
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
