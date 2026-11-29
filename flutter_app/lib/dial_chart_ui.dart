// 撥盤面板：以年干、年支、性別、紫微、命宮、月、時直接組盤（同 PWA mobile/app.js renderDialPanel）。
// 純畫面；盤型推算在 chart_type.dart，排盤與還原由 main.dart 的撥盤狀態處理。
import 'package:material_ui/material_ui.dart';

import 'chart_type.dart';
import 'ziwei.dart' as zw;

/// 小方盤上的地支位置（同盤面：巳午未申在上、寅丑子亥在下）
const Map<int, (int, int)> dialGridPos = {
  5: (0, 0), 6: (1, 0), 7: (2, 0), 8: (3, 0),
  4: (0, 1), 9: (3, 1),
  3: (0, 2), 10: (3, 2),
  2: (0, 3), 1: (1, 3), 0: (2, 3), 11: (3, 3),
};

class DialPanel extends StatelessWidget {
  const DialPanel({
    super.key,
    required this.type,
    required this.onChanged,
    required this.onFindSame,
    required this.onRestore,
    required this.onClose,
    this.birthText,
    this.sharedCount = 0,
    this.onShared,
  });

  final ChartType type;
  final ValueChanged<ChartType> onChanged;
  final VoidCallback onFindSame, onRestore, onClose;

  /// 目前代表生辰（顯示用）
  final String? birthText;

  /// 命盤庫裡同盤型的人數（不含目前這筆命例）與開啟名單
  final int sharedCount;
  final VoidCallback? onShared;

  void _set(ChartType t) {
    final n = t.normalized();
    if (n != type) onChanged(n);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant);
    final t = type;
    final ming = t.mingIndex;
    final ziweiDays = ChartType.ziweiDays(t.bureau);
    Widget chip(String key, String text, bool sel, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.only(right: 3, bottom: 3),
          child: ChoiceChip(
            key: ValueKey('dial-$key'),
            label: Text(text, style: const TextStyle(fontSize: 12.5)),
            selected: sel,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            labelPadding: const EdgeInsets.symmetric(horizontal: 3),
            onSelected: onTap == null ? null : (_) => onTap(),
          ),
        );
    Widget row(String title, List<Widget> chips) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 34, child: Padding(padding: const EdgeInsets.only(top: 6), child: Text(title, style: muted))),
          Expanded(child: Wrap(children: chips)),
        ]);
    Widget grid(String key, String title, String sub, int sel, bool Function(int) enabled, void Function(int) onTap) {
      const c = 26.0;
      return SizedBox(
        key: ValueKey('dial-grid-$key'),
        width: c * 4 + 6,
        height: c * 4 + 6,
        child: Stack(children: [
          for (final e in dialGridPos.entries)
            Positioned(
              left: e.value.$1 * (c + 2),
              top: e.value.$2 * (c + 2),
              width: c,
              height: c,
              child: Material(
                color: e.key == sel ? cs.primary : (enabled(e.key) ? cs.surfaceContainerHighest : cs.surface),
                borderRadius: BorderRadius.circular(5),
                child: InkWell(
                  key: ValueKey('dial-$key-${e.key}'),
                  borderRadius: BorderRadius.circular(5),
                  onTap: enabled(e.key) && e.key != sel ? () => onTap(e.key) : null,
                  child: Center(
                    child: Text(zw.zhiChars[e.key],
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: e.key == sel ? FontWeight.w700 : null,
                            color: e.key == sel
                                ? cs.onPrimary
                                : enabled(e.key)
                                    ? cs.onSurface
                                    : cs.onSurface.withValues(alpha: 0.3))),
                  ),
                ),
              ),
            ),
          Positioned(
            left: c + 2,
            top: c + 2,
            width: c * 2 + 2,
            height: c * 2 + 2,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(title, style: muted),
              Text(zw.zhiChars[sel], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(sub, style: muted.copyWith(fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      );
    }

    final days = ziweiDays[t.ziweiIndex] ?? const <int>[];
    return Card(
      key: const ValueKey('dial-panel'),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('撥盤', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Expanded(child: Text(t.label, style: muted, maxLines: 2)),
            TextButton(key: const ValueKey('dial-restore'), onPressed: onRestore, child: const Text('還原原盤')),
            IconButton(
                key: const ValueKey('dial-close'),
                tooltip: '關閉撥盤（保留目前的盤）',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18),
                onPressed: onClose),
          ]),
          row('年干', [
            for (var g = 0; g < 10; g++) chip('gan-$g', zw.ganChars[g], g == t.yearGan, () => _set(t.copyWith(yearGan: g))),
            const SizedBox(width: 8),
            for (final s in const ['男', '女']) chip('gender-$s', s, s == t.gender, () => _set(t.copyWith(gender: s))),
          ]),
          row('年支', [
            for (final z in ChartType.yearZhiOptions(t.yearGan))
              chip('zhi-$z', zw.zhiChars[z], z == t.yearZhi, () => _set(t.copyWith(yearZhi: z))),
          ]),
          const SizedBox(height: 4),
          Wrap(spacing: 14, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.start, children: [
            grid('ziwei', '紫微', days.isEmpty ? '' : '初${days.first}等日', t.ziweiIndex, ziweiDays.containsKey,
                (z) => _set(t.copyWith(ziweiIndex: z))),
            grid('ming', '命宮', t.bureau, ming, (_) => true,
                (m) => _set(t.copyWith(hourZhi: ChartType.hourFor(m, t.month)))),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                row('月', [
                  for (var m = 1; m <= 12; m++)
                    chip('month-$m', monthNames[m - 1], m == t.month,
                        () => _set(t.copyWith(month: m, hourZhi: ChartType.hourFor(ming, m)))),
                ]),
                row('時', [
                  for (var h = 0; h < 12; h++)
                    chip('hour-$h', zw.zhiChars[h], h == t.hourZhi,
                        () => _set(t.copyWith(hourZhi: h, month: ChartType.monthFor(ming, h)))),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            FilledButton.tonalIcon(
              key: const ValueKey('dial-find-same'),
              onPressed: onFindSame,
              icon: const Icon(Icons.manage_search, size: 18),
              label: const Text('找同盤型'),
            ),
            if (onShared != null) ...[
              const SizedBox(width: 6),
              OutlinedButton(
                key: const ValueKey('dial-shared'),
                onPressed: sharedCount > 0 ? onShared : null,
                child: Text('命盤庫共盤 $sharedCount 人'),
              ),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${birthText == null ? '' : '代表生辰 $birthText。'}換月或換時，命宮不動；'
                '同盤型的人只有三台、八座、恩光、天貴（依生日）可能不同。',
                style: muted.copyWith(fontSize: 10.5),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
