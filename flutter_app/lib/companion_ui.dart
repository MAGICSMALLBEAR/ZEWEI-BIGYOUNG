/// 紫微斗數導覽伴侶與浮動氣泡錦囊 UI 元件 (Flutter)
library;

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'companion.dart';
import 'tts_service.dart';
import 'ziwei.dart' as zw;

/// 浮動導覽伴侶懸浮掛件 (固定於右下角，支援靠邊磁吸與一鍵直通 AI 助教)
class CompanionFloatingWidget extends StatefulWidget {
  final zw.Chart? chart;
  final void Function(String prompt)? onAskAi;
  const CompanionFloatingWidget({super.key, this.chart, this.onAskAi});

  @override
  State<CompanionFloatingWidget> createState() =>
      _CompanionFloatingWidgetState();
}

class _CompanionFloatingWidgetState extends State<CompanionFloatingWidget>
    with SingleTickerProviderStateMixin {
  final controller = CompanionController.instance;
  double? _dragLeft;
  double _bottom = 54; // 避開右下角縮放鈕與地支標籤
  bool _snappedLeft = false;
  bool _isGhost = false;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onUpdate);
  }

  @override
  void dispose() {
    controller.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (!mounted) return;
    if (controller.bubbleOpen && _isGhost) {
      _isGhost = false;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!controller.enabled) return const SizedBox.shrink();

    final char = controller.active;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final areaW = constraints.maxWidth;
          final areaH = constraints.maxHeight;
          const avatarSize = 52.0;
          const margin = 12.0;
          const gap = 8.0;
          final maxLeft = math.max(margin, areaW - avatarSize - margin);
          final maxBottom = math.max(margin, areaH - avatarSize - margin);

          final avatarLeft = (_isDragging && _dragLeft != null
                  ? _dragLeft!
                  : (_snappedLeft ? margin : maxLeft))
              .clamp(margin, maxLeft);
          final avatarBottom = _bottom.clamp(margin, maxBottom);

          final bubbleWidth =
              math.min(290.0, math.max(180.0, areaW - margin * 2));
          final maxBubbleLeft = math.max(margin, areaW - bubbleWidth - margin);
          final bubbleLeft =
              (_snappedLeft ? margin : maxBubbleLeft).clamp(margin, maxBubbleLeft);

          final avatarTop = areaH - avatarBottom - avatarSize;
          final spaceAbove = avatarTop - gap - margin;
          final spaceBelow = avatarBottom - gap - margin;
          final showAbove = spaceAbove >= 190.0 || spaceAbove >= spaceBelow;
          final bubbleMaxHeight = math.max(
              110.0, math.min(340.0, showAbove ? spaceAbove : spaceBelow));

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // 獨立定位氣泡錦囊：不影響人物頭像座標，並依可用空間自動上下翻轉
              if (controller.bubbleOpen)
                Positioned(
                  key: const ValueKey('companion-bubble'),
                  left: bubbleLeft,
                  bottom: showAbove ? avatarBottom + avatarSize + gap : null,
                  top: showAbove ? null : avatarTop + avatarSize + gap,
                  width: bubbleWidth,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: bubbleMaxHeight),
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF3A3A48)
                                : Theme.of(context).dividerColor,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: isDark ? 0.35 : 0.14),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          char.name,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isDark
                                                ? const Color(0xFFFFD54F)
                                                : char.themeColor,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            '· ${char.title}',
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.color,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ValueListenableBuilder<bool>(
                                        valueListenable:
                                            TtsService.instance.speaking,
                                        builder: (context, speaking, _) {
                                          return InkWell(
                                            onTap: () async {
                                              if (speaking) {
                                                await TtsService.instance
                                                    .stop();
                                              } else {
                                                final err = await TtsService
                                                    .instance
                                                    .speak(
                                                  controller.currentTip,
                                                  pitch: char.voicePitch,
                                                  rate: char.voiceRate,
                                                );
                                                if (err != null &&
                                                    context.mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(SnackBar(
                                                          content: Text(err)));
                                                }
                                              }
                                            },
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                              child: Icon(
                                                speaking
                                                    ? Icons.stop_circle_outlined
                                                    : Icons.volume_up_outlined,
                                                size: 17,
                                                color: speaking
                                                    ? Colors.redAccent
                                                    : (isDark
                                                        ? const Color(
                                                            0xFFFFD54F)
                                                        : char.themeColor),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 4),
                                      InkWell(
                                        onTap: () => showCompanionPickerSheet(
                                            context, widget.chart),
                                        borderRadius: BorderRadius.circular(4),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 2),
                                          child: Text(
                                            '換人',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: isDark
                                                  ? const Color(0xFFFFD54F)
                                                  : char.themeColor,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      InkWell(
                                        onTap: () {
                                          controller.toggleEnabled();
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                  '已隱藏導覽伴侶，可由選單「學習 ➔ 導覽伴侶工坊」重新啟用。'),
                                              duration: Duration(seconds: 3),
                                            ),
                                          );
                                        },
                                        borderRadius: BorderRadius.circular(4),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 2),
                                          child: Text(
                                            '隱藏',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: isDark
                                                  ? Colors.white60
                                                  : Colors.black54,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      InkWell(
                                        key: const ValueKey(
                                            'companion-bubble-close'),
                                        onTap: () => controller.closeBubble(),
                                        borderRadius: BorderRadius.circular(12),
                                        child: const Padding(
                                          padding: EdgeInsets.all(2),
                                          child: Icon(Icons.close, size: 16),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Divider(height: 12),
                              Flexible(
                                child: SingleChildScrollView(
                                  child: Text(
                                    controller.currentTip,
                                    style: const TextStyle(
                                        fontSize: 12.5, height: 1.45),
                                  ),
                                ),
                              ),
                              if (widget.onAskAi != null) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: _snappedLeft
                                      ? Alignment.centerLeft
                                      : Alignment.centerRight,
                                  child: InkWell(
                                    onTap: () {
                                      final palace =
                                          controller.lastPalaceName ?? '命宮';
                                      final prompt =
                                          '請${char.name}結合三師講義，為我深入推演【$palace】的格局因果、星曜吉凶與破局策略。';
                                      controller.closeBubble();
                                      widget.onAskAi!(prompt);
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF382E47)
                                            : const Color(0xFFF3E5F5),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: isDark
                                              ? const Color(0xFF9C27B0)
                                              : const Color(0xFFCE93D8),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.auto_awesome,
                                            size: 13,
                                            color: isDark
                                                ? const Color(0xFFE1BEE7)
                                                : const Color(0xFF6A1B9A),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '✨ 深入請教 AI 助教',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.bold,
                                              color: isDark
                                                  ? const Color(0xFFE1BEE7)
                                                  : const Color(0xFF6A1B9A),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 圓形伴侶頭像按鈕（獨立定位，永遠不超出可視區）
              AnimatedPositioned(
                key: const ValueKey('companion-avatar'),
                left: avatarLeft,
                bottom: avatarBottom,
                width: avatarSize,
                height: avatarSize,
                duration: _isDragging
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                child: AnimatedOpacity(
                  opacity: _isGhost ? 0.25 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: GestureDetector(
                    onPanStart: (_) {
                      setState(() {
                        _isDragging = true;
                        _dragLeft = avatarLeft;
                        _bottom = avatarBottom;
                      });
                    },
                    onPanUpdate: (details) {
                      setState(() {
                        _dragLeft = ((_dragLeft ?? avatarLeft) +
                                details.delta.dx)
                            .clamp(margin, maxLeft);
                        _bottom =
                            (_bottom - details.delta.dy).clamp(margin, maxBottom);
                      });
                    },
                    onPanEnd: (_) {
                      final curLeft = _dragLeft ?? avatarLeft;
                      setState(() {
                        _isDragging = false;
                        _snappedLeft = (curLeft + avatarSize / 2) < areaW / 2;
                        _dragLeft = null;
                      });
                    },
                    child: Material(
                      elevation: 6,
                      shape: const CircleBorder(),
                      color: isDark ? const Color(0xFF2A2A34) : char.badgeBg,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          if (_isGhost) {
                            setState(() => _isGhost = false);
                          } else {
                            controller.toggleBubble();
                          }
                        },
                        onDoubleTap: () {
                          setState(() => _isGhost = !_isGhost);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_isGhost
                                  ? '伴侶已切換為半透明看盤模式（點擊或再雙擊恢復）'
                                  : '已恢復正常顯示模式'),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        onLongPress: () =>
                            showCompanionPickerSheet(context, widget.chart),
                        child: Container(
                          width: avatarSize,
                          height: avatarSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFFD4B160)
                                  : char.themeColor,
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: _buildAvatarIcon(char.id, controller.state),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAvatarIcon(String id, CompanionState state, {double size = 44}) {
    final stateStr = state.name;
    final assetPath = 'assets/companions/${id}_$stateStr.png';

    Widget fallbackIcon() {
      IconData iconData = Icons.person;
      if (id == 'xiaogeng') iconData = Icons.school;
      if (id == 'wenqu_cat') iconData = Icons.pets;
      if (id == 'xuanjia_turtle') iconData = Icons.shield;
      if (id == 'golden_crow') iconData = Icons.wb_sunny;
      if (id == 'moon_rabbit') iconData = Icons.nightlight_round;
      if (id == 'master_gengyun') iconData = Icons.psychology;
      if (id == 'fortune_fox') iconData = Icons.monetization_on;
      return Icon(iconData,
          color: controller.active.themeColor, size: size * 0.6);
    }

    return ClipOval(
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallbackIcon(),
      ),
    );
  }
}

/// 伴侶選擇面板 BottomSheet
void showCompanionPickerSheet(BuildContext context, zw.Chart? chart) {
  final controller = CompanionController.instance;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '🌟 命理導覽伴侶工坊',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        tooltip: '關閉',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // 啟用開關
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF22222A) : const Color(0xFFF5F2EB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? const Color(0xFF33333E) : const Color(0xFFE5DFC9),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '啟用盤面導覽伴侶懸浮掛件',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        Switch(
                          value: controller.enabled,
                          onChanged: (val) {
                            controller.toggleEnabled();
                            setSheetState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon:
                          const Icon(Icons.auto_awesome, color: Color(0xFFB3862C)),
                      label: const Text('依目前命盤主星智能推薦'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB3862C),
                        side: const BorderSide(color: Color(0xFFB3862C)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: () {
                        final recId = controller.recommendCompanion(chart);
                        controller.setCompanion(recId);
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.school, color: Color(0xFF2E7D32)),
                      label: const Text('🎓 體驗小耕童子新手村導覽'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2E7D32),
                        side: const BorderSide(color: Color(0xFF81C784)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        showCompanionOnboardingTour(context, force: true);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(ctx).size.height * 0.52),
                    child: ListView(
                      shrinkWrap: true,
                      children: CompanionController.characters.values.map((char) {
                        final isCur = char.id == controller.activeId;
                        final cardBg = isCur
                            ? (isDark ? const Color(0xFF352D1D) : char.badgeBg)
                            : Theme.of(ctx).cardColor;
                        final cardBorder = isCur
                            ? (isDark ? const Color(0xFFC5A059) : char.themeColor)
                            : Theme.of(ctx).dividerColor;
                        return Card(
                          elevation: 0,
                          color: cardBg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: cardBorder,
                              width: isCur ? 1.5 : 1,
                            ),
                          ),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isDark ? const Color(0xFF2A2A34) : char.badgeBg,
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/companions/${char.id}_idle.png',
                                  width: 38,
                                  height: 38,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) =>
                                      Icon(Icons.person, color: isDark ? const Color(0xFFFFD54F) : char.themeColor),
                                ),
                              ),
                            ),
                            title: Row(
                              children: [
                                Text(char.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF2C2518) : char.badgeBg,
                                    borderRadius: BorderRadius.circular(4),
                                    border: isDark ? Border.all(color: const Color(0xFF8C6E26), width: 0.8) : null,
                                  ),
                                  child: Text(
                                    char.star,
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: isDark ? const Color(0xFFFFD54F) : char.themeColor,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text('${char.title} · ${char.intro}',
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                            trailing: isCur
                                ? Text('陪伴中',
                                    style: TextStyle(
                                        color: isDark ? const Color(0xFFFFD54F) : const Color(0xFFB3862C),
                                        fontWeight: FontWeight.bold))
                                : FilledButton.tonal(
                                    onPressed: () {
                                      controller.setCompanion(char.id);
                                      Navigator.pop(ctx);
                                    },
                                    child: const Text('選擇'),
                                  ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// 小耕童子新手村導覽對話框
void showCompanionOnboardingTour(BuildContext context, {bool force = false}) {
  final controller = CompanionController.instance;
  if (!force && controller.hasOnboarded) return;

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return const _CompanionTourDialog();
    },
  );
}

class _CompanionTourDialog extends StatefulWidget {
  const _CompanionTourDialog();

  @override
  State<_CompanionTourDialog> createState() => _CompanionTourDialogState();
}

class _CompanionTourDialogState extends State<_CompanionTourDialog> {
  int _currentStep = 0;

  @override
  Widget build(BuildContext context) {
    const steps = CompanionController.onboardingSteps;
    final step = steps[_currentStep];
    final isLast = _currentStep == steps.length - 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? const Color(0xFF1B3824) : const Color(0xFFE8F5E9),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/companions/xiaogeng_${step.state.name}.png',
                      width: 52,
                      height: 52,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.school, color: isDark ? Colors.greenAccent : const Color(0xFF2E7D32)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1B3824) : const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '🎓 小耕導覽 · 第 ${_currentStep + 1} / ${steps.length} 步',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.greenAccent : const Color(0xFF2E7D32),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step.title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              step.content,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () {
                    CompanionController.instance.completeOnboarding();
                    Navigator.pop(context);
                  },
                  child:
                      Text('跳過導覽', style: TextStyle(color: isDark ? Colors.white54 : Colors.grey)),
                ),
                Row(
                  children: [
                    if (_currentStep > 0)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _currentStep--;
                          });
                        },
                        child: const Text('上一步'),
                      ),
                    const SizedBox(width: 6),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        if (isLast) {
                          CompanionController.instance.completeOnboarding();
                          Navigator.pop(context);
                        } else {
                          setState(() {
                            _currentStep++;
                          });
                        }
                      },
                      child: Text(step.buttonText),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
