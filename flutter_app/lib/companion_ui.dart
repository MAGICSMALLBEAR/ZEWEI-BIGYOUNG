/// 紫微斗數導覽伴侶與浮動氣泡錦囊 UI 元件 (Flutter)
library;

import 'package:material_ui/material_ui.dart';
import 'companion.dart';
import 'ziwei.dart' as zw;

/// 浮動導覽伴侶懸浮掛件 (固定於右下角)
class CompanionFloatingWidget extends StatefulWidget {
  final zw.Chart? chart;
  const CompanionFloatingWidget({super.key, this.chart});

  @override
  State<CompanionFloatingWidget> createState() => _CompanionFloatingWidgetState();
}

class _CompanionFloatingWidgetState extends State<CompanionFloatingWidget> with SingleTickerProviderStateMixin {
  final controller = CompanionController.instance;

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
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!controller.enabled) return const SizedBox.shrink();

    final char = controller.active;

    return Positioned(
      right: 14,
      bottom: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 氣泡錦囊
          if (controller.bubbleOpen)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              constraints: const BoxConstraints(maxWidth: 290),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Theme.of(context).dividerColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.14),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              char.name,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: char.themeColor,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '· ${char.title}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context).textTheme.bodySmall?.color,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            InkWell(
                              onTap: () => showCompanionPickerSheet(context, widget.chart),
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                child: Text(
                                  '換人',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: char.themeColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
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
                    Text(
                      controller.currentTip,
                      style: const TextStyle(fontSize: 12.5, height: 1.45),
                    ),
                  ],
                ),
              ),
            ),

          // 圓形伴侶頭像按鈕
          Material(
            elevation: 6,
            shape: const CircleBorder(),
            color: char.badgeBg,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => controller.toggleBubble(),
              onLongPress: () => showCompanionPickerSheet(context, widget.chart),
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: char.themeColor, width: 2),
                ),
                child: Center(
                  child: _buildAvatarIcon(char.id, controller.state),
                ),
              ),
            ),
          ),
        ],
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
      return Icon(iconData, color: controller.active.themeColor, size: size * 0.6);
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
                    '🌟 選擇你的命理導覽伴侶',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.auto_awesome, color: Color(0xFFB3862C)),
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
                constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.55),
                child: ListView(
                  shrinkWrap: true,
                  children: CompanionController.characters.values.map((char) {
                    final isCur = char.id == controller.activeId;
                    return Card(
                      elevation: 0,
                      color: isCur ? char.badgeBg : Theme.of(ctx).cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: isCur ? char.themeColor : Theme.of(ctx).dividerColor,
                          width: isCur ? 1.5 : 1,
                        ),
                      ),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: char.badgeBg,
                          child: ClipOval(
                            child: Image.asset(
                              'assets/companions/${char.id}_idle.png',
                              width: 38,
                              height: 38,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Icon(Icons.person, color: char.themeColor),
                            ),
                          ),
                        ),
                        title: Row(
                          children: [
                            Text(char.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: char.badgeBg,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                char.star,
                                style: TextStyle(fontSize: 10, color: char.themeColor, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text('${char.title} · ${char.intro}', maxLines: 2, overflow: TextOverflow.ellipsis),
                        trailing: isCur
                            ? const Text('陪伴中', style: TextStyle(color: Color(0xFFB3862C), fontWeight: FontWeight.bold))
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
    final steps = CompanionController.onboardingSteps;
    final step = steps[_currentStep];
    final isLast = _currentStep == steps.length - 1;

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
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFE8F5E9),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/companions/xiaogeng_${step.state.name}.png',
                      width: 52,
                      height: 52,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(Icons.school, color: Color(0xFF2E7D32)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '🎓 小耕導覽 · 第 ${_currentStep + 1} / ${steps.length} 步',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2E7D32),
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
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: Colors.black87,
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
                  child: const Text('跳過導覽', style: TextStyle(color: Colors.grey)),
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
