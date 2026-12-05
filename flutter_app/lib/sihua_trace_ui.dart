import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'sihua_trace.dart';
import 'sihua_trace_meanings.dart';
import 'sihua_trace_painter.dart';
import 'ziwei.dart' as zw;

/// 四化追蹤鏈互動分析面板（故事播放器、生活主題診斷、避坑錦囊）
class SihuaTraceSheet extends StatefulWidget {
  final zw.Chart chart;
  final int initialPalace;
  final String initialHua;
  final Function(SihuaTraceResult result, int activeStep) onTraceChanged;
  final VoidCallback onClearTrace;

  const SihuaTraceSheet({
    super.key,
    required this.chart,
    this.initialPalace = 0,
    this.initialHua = '忌',
    required this.onTraceChanged,
    required this.onClearTrace,
  });

  static Future<void> show(
    BuildContext context, {
    required zw.Chart chart,
    int initialPalace = 0,
    String initialHua = '忌',
    required Function(SihuaTraceResult result, int activeStep) onTraceChanged,
    required VoidCallback onClearTrace,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      barrierColor: dk(Colors.black26),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.95,
        minChildSize: 0.45,
        builder: (ctx, scroll) => SihuaTraceSheet(
          chart: chart,
          initialPalace: initialPalace,
          initialHua: initialHua,
          onTraceChanged: onTraceChanged,
          onClearTrace: onClearTrace,
        ),
      ),
    );
  }

  @override
  State<SihuaTraceSheet> createState() => _SihuaTraceSheetState();
}

class _SihuaTraceSheetState extends State<SihuaTraceSheet> {
  late int _selectedPalace;
  late String _selectedHua;
  late SihuaTraceResult _currentResult;
  int _activeStep = 0; // 0 = 全覽, 1..N = 單步聚焦
  bool _isPlaying = false;
  Timer? _playTimer;

  final List<Map<String, String>> _topicPresets = [
    {'key': 'wealth', 'icon': '💰', 'label': '錢財漏哪', 'hua': '忌'},
    {'key': 'career', 'icon': '💼', 'label': '職場雷區', 'hua': '忌'},
    {'key': 'romance', 'icon': '❤️', 'label': '感情卡關', 'hua': '忌'},
    {'key': 'opportunity', 'icon': '🍀', 'label': '貴人機遇', 'hua': '祿'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedPalace = widget.initialPalace;
    _selectedHua = widget.initialHua;
    _recomputeTrace();
  }

  @override
  void dispose() {
    _playTimer?.cancel();
    super.dispose();
  }

  void _recomputeTrace() {
    _currentResult = SihuaTraceEngine.trace(
      chart: widget.chart,
      startPalace: _selectedPalace,
      hua: _selectedHua,
    );
    _activeStep = 0;
    _notifyParent();
  }

  // 面板建構途中（initState）不能直接觸發主畫面 setState：排到這一幀畫完之後
  void _notifyParent() {
    final result = _currentResult, step = _activeStep;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onTraceChanged(result, step);
    });
  }

  void _applyTopic(String topicKey) {
    final preset = _topicPresets.firstWhere((p) => p['key'] == topicKey);
    setState(() {
      _selectedHua = preset['hua']!;
      _currentResult = SihuaTraceEngine.traceTopic(
        chart: widget.chart,
        topicKey: topicKey,
      );
      _selectedPalace = _currentResult.initialPalace;
      _activeStep = 0;
    });
    _notifyParent();
  }

  void _stepTo(int step) {
    setState(() {
      _activeStep = step;
    });
    _notifyParent();
  }

  void _toggleAutoPlay() {
    if (_isPlaying) {
      _playTimer?.cancel();
      setState(() => _isPlaying = false);
    } else {
      setState(() => _isPlaying = true);
      _playTimer?.cancel();
      _playTimer = Timer.periodic(const Duration(milliseconds: 1800), (t) {
        if (!mounted) return;
        setState(() {
          if (_activeStep >= _currentResult.steps.length) {
            _activeStep = 0;
            _isPlaying = false;
            t.cancel();
          } else {
            _activeStep++;
          }
        });
        _notifyParent();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final res = _currentResult;
    final totalSteps = res.steps.length;

    final themeColor = res.hua == '忌'
        ? dk(const Color(0xFFD83B01))
        : (res.hua == '祿'
            ? dk(const Color(0xFF107C41))
            : (res.hua == '權' ? dk(const Color(0xFF7A209E)) : dk(const Color(0xFF0078D4))));

    final luJiComparison = SihuaTraceEngine.compareLuJiIntersection(
      chart: widget.chart,
      startPalace: _selectedPalace,
    );

    final remedyTips = res.hasClashWarning
        ? SihuaTraceMeanings.getRemedyTips(res.finalClashPalaceName)
        : const <String>[];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 頂部標題與快速關閉
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.hub, color: themeColor, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '四化追蹤鏈（${res.mode}）',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '大耕進階飛星：白話因果劇本與避坑錦囊',
                      style: TextStyle(fontSize: 11, color: dk(Colors.black54)),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  widget.onClearTrace();
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.clear, size: 16),
                label: const Text('清除連線', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 四大生活情境一鍵切換 Chips
          Text('生活痛點一鍵診斷：', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: dk(Colors.black54))),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _topicPresets.map((t) {
                final isSelected = t['hua'] == _selectedHua &&
                    ((t['key'] == 'wealth' && res.initialPalaceName == '財帛') ||
                     (t['key'] == 'career' && res.initialPalaceName == '官祿') ||
                     (t['key'] == 'romance' && res.initialPalaceName == '夫妻') ||
                     (t['key'] == 'opportunity' && res.initialPalaceName == '命宮'));
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    avatar: Text(t['icon']!),
                    label: Text(t['label']!, style: const TextStyle(fontSize: 12)),
                    selected: isSelected,
                    onSelected: (_) => _applyTopic(t['key']!),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),

          // 手動自訂起點宮位與模式（窄螢幕自動換行）
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('起點：', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              DropdownButton<int>(
                value: _selectedPalace,
                isDense: true,
                items: [
                  for (final p in widget.chart.palaces)
                    DropdownMenuItem(
                      value: p.index,
                      child: Text('${zw.pn(p.name)}（${p.gan}${p.zhi}）', style: const TextStyle(fontSize: 12)),
                    )
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _selectedPalace = v);
                    _recomputeTrace();
                  }
                },
              ),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: '忌', label: Text('追忌')),
                  ButtonSegment(value: '祿', label: Text('追祿')),
                  ButtonSegment(value: '權', label: Text('追權')),
                  ButtonSegment(value: '科', label: Text('追科')),
                ],
                selected: {_selectedHua},
                onSelectionChanged: (set) {
                  setState(() => _selectedHua = set.first);
                  _recomputeTrace();
                },
              ),
            ],
          ),
          const Divider(height: 16),

          // 故事播放器控制條
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: dk(Colors.grey.shade100),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: '上一步',
                  icon: const Icon(Icons.skip_previous, size: 20),
                  onPressed: _activeStep > 0 ? () => _stepTo(_activeStep - 1) : null,
                ),
                IconButton(
                  tooltip: _isPlaying ? '暫停播放' : '自動演繹播放',
                  icon: Icon(_isPlaying ? Icons.pause_circle : Icons.play_circle, color: theme.colorScheme.primary, size: 28),
                  onPressed: _toggleAutoPlay,
                ),
                IconButton(
                  tooltip: '下一步',
                  icon: const Icon(Icons.skip_next, size: 20),
                  onPressed: _activeStep < totalSteps ? () => _stepTo(_activeStep + 1) : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _activeStep == 0
                        ? '全鏈條總覽（共 $totalSteps 步）'
                        : '第 $_activeStep / $totalSteps 步：${zw.pn(res.steps[_activeStep - 1].sourceName)} ──► ${zw.pn(res.steps[_activeStep - 1].targetName)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: _activeStep == 0 ? dk(Colors.black87) : themeColor,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _activeStep == 0 ? null : () => _stepTo(0),
                  child: const Text('全覽', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 可滾動內容主體（時間軸卡片、白話故事、大耕錦囊）
          Expanded(
            child: ListView(
              children: [
                // 1. 時間軸步驟清單卡片
                for (final step in res.steps) ...[
                  Builder(builder: (ctx) {
                    final stepBaseColor = SihuaTracePainter.getStepColor(step.stepIndex);
                    final isStepActive = _activeStep == step.stepIndex;
                    return InkWell(
                      onTap: () => _stepTo(step.stepIndex),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isStepActive
                              ? stepBaseColor.withValues(alpha: 0.12)
                              : dk(Colors.white),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isStepActive
                                ? stepBaseColor
                                : dk(Colors.grey.shade300),
                            width: isStepActive ? 2.0 : 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: stepBaseColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${step.stepIndex}',
                                    style: TextStyle(
                                        color: dk(Colors.white),
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${zw.pn(step.sourceName)}（${step.sourceGanZhi}）化${step.hua}【${step.star}】──► ${zw.pn(step.targetName)}（${step.targetGanZhi}）',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: isStepActive ? stepBaseColor : dk(Colors.black87),
                                    ),
                                  ),
                                ),
                                if (step.isSelf)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: dk(Colors.purple.shade50),
                                      borderRadius: BorderRadius.circular(4),
                                      border:
                                          Border.all(color: dk(Colors.purple.shade300)),
                                    ),
                                    child: Text('同宮自化',
                                        style: TextStyle(
                                            fontSize: 9,
                                            color: dk(Colors.purple),
                                            fontWeight: FontWeight.bold)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              SihuaTraceMeanings.getStepAction(
                                sourceName: step.sourceName,
                                targetName: step.targetName,
                                hua: step.hua,
                                star: step.star,
                              ),
                              style: TextStyle(
                                  fontSize: 11.5, color: dk(Colors.black87), height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],

                // 2. 最終衝擊與受害者警告
                if (res.hasClashWarning)
                  Container(
                    margin: const EdgeInsets.only(top: 4, bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: dk(Colors.red.shade50),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: dk(Colors.red.shade300)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          SihuaTraceMeanings.getClashImpact(res.finalClashPalaceName),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: dk(Colors.red.shade900),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                // 3. 大耕老師「祿隨忌走」進階比對
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: dk(Colors.amber.shade50),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: dk(Colors.amber.shade300)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.compare_arrows, size: 16, color: dk(Colors.brown)),
                          const SizedBox(width: 6),
                          Text('大耕老師獨門精髓：祿隨忌走', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: dk(Colors.brown))),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        luJiComparison,
                        style: TextStyle(fontSize: 11.5, color: dk(Colors.black87), height: 1.4),
                      ),
                    ],
                  ),
                ),

                // 4. 大耕老師避坑與化解錦囊
                if (remedyTips.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: dk(Colors.teal.shade50),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: dk(Colors.teal.shade300)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.shield, size: 16, color: dk(Colors.teal.shade800)),
                            const SizedBox(width: 6),
                            Text('大耕老師避坑化解錦囊（針對沖${res.finalClashPalaceName}）',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: dk(Colors.teal.shade900))),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final tip in remedyTips)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• $tip',
                              style: TextStyle(fontSize: 11.5, color: dk(Colors.black87), height: 1.4),
                            ),
                          ),
                      ],
                    ),
                  ),

                // 5. 完整白話劇本總覽
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: dk(Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('【白話人生劇本總結】', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(
                        SihuaTraceMeanings.buildNarrativeStory(res),
                        style: TextStyle(fontSize: 11.5, height: 1.5, color: dk(Colors.black87)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
