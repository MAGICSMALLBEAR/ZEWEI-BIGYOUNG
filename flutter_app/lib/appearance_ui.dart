/// 配色與深淺色：明暗、盤面主題、四化與運限配色、星曜顏色，附淺色／深色即時預覽。
///
/// 色票在 knowledge/board_themes.json（board_themes_data.dart 由 tools/build_board_themes.py 產生），
/// 每個主題都有淺色、深色兩組；PWA 的配色頁（app.js openAppearance）用同一份色票。
library;

import 'package:material_ui/material_ui.dart';

import 'board_style.dart';
import 'board_themes_data.dart';

/// 星曜顏色：跟隨主題，或淺色模式下另選配色盤
const Map<String, String> starPresetNames = {
  'theme': '跟隨主題',
  'classic': '經典雅致',
  'imperial': '皇家紫金',
  'vibrant': '活力鮮明',
  'darkGold': '黑金曜石',
};

/// 主題簡介（配色頁卡片下方小字）
const Map<String, String> boardThemeNotes = {
  'default': '白底黑字，最接近一般排盤軟體',
  'traditional': '紙本命盤的紅框紅主星',
  'paper': '米色紙張、咖啡色字',
  'purple': '淡紫底、深紫字',
  'celadon': '天青淡綠底、墨綠字',
  'indigo': '淡藍底、藏青字',
  'darkGold': '深色為曜石黑金，淺色為象牙金',
  'contrast': '純黑白底、加深的吉煞色，戶外或看不清時用',
  'eyecare': '暖色低藍光，晚上看盤不刺眼',
  'ink': '黑白灰，列印與黑白分享用',
};

class AppearanceSheet extends StatefulWidget {
  const AppearanceSheet({super.key, required this.settings, required this.onSave});

  /// 目前設定（每次取最新）
  final Map<String, dynamic> Function() settings;

  /// 存一組變更；呼叫端負責寫入、套用到 App 並重畫盤面
  final Future<void> Function(Map<String, dynamic> patch) onSave;

  @override
  State<AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends State<AppearanceSheet> {
  Future<void> _save(Map<String, dynamic> patch) async {
    await widget.onSave(patch);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings();
    final theme = themeOf(s);
    final huaKey = s['huaScheme'] is String && huaSchemeNames.containsKey(s['huaScheme']) ? s['huaScheme'] as String : 'theme';
    final star = starPresets.containsKey(s['starPreset'])
        ? s['starPreset'] as String
        : (customStarPalette(s) != null ? 'custom' : 'theme');
    // 逐類自訂：從目前淺色的星曜色起改（同 PWA 配色頁的色票）
    final cur = starPaletteOf(s, false);
    final curOf = {
      'major': cur.major,
      'auspicious': cur.auspicious,
      'inauspicious': cur.inauspicious,
      'auxiliary': cur.auxiliary,
    };
    const note = TextStyle(fontSize: 11, height: 1.5, color: Color(0xFF8A8378));
    const head = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    return Column(
      key: const ValueKey('appearance-sheet'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('配色與深淺色', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: BoardPreview(settings: s, dark: false, key: const ValueKey('preview-light'))),
          const SizedBox(width: 8),
          Expanded(child: BoardPreview(settings: s, dark: true, key: const ValueKey('preview-dark'))),
        ]),
        const Text('左淺色、右深色；每個主題都有兩套，手機切深色模式時自動換。', style: note),
        const SizedBox(height: 12),
        const Text('明暗', style: head),
        const SizedBox(height: 6),
        SegmentedButton<String>(
          key: const ValueKey('appearance-mode'),
          segments: [
            for (final e in themeModes.entries) ButtonSegment(value: e.key, label: Text(e.value)),
          ],
          selected: {themeModeOf(s)},
          onSelectionChanged: (v) => _save({'themeMode': v.first}),
        ),
        const SizedBox(height: 14),
        const Text('盤面主題', style: head),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, c) {
          final w = ((c.maxWidth - 16) / 3).clamp(90.0, 160.0);
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in boardThemes.keys)
              _ThemeCard(
                key: ValueKey('appearance-theme-$k'),
                themeKey: k,
                width: w,
                selected: k == theme,
                dark: Theme.of(context).brightness == Brightness.dark,
                onTap: () => _save({'boardTheme': k}),
              ),
          ]);
        }),
        const SizedBox(height: 4),
        Text(boardThemeNotes[theme] ?? '', style: note),
        const SizedBox(height: 14),
        const Text('四化與運限顏色', style: head),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final e in huaSchemes.entries)
            ChoiceChip(
              key: ValueKey('appearance-hua-${e.key}'),
              label: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(e.key == 'theme' ? '${e.value}（${huaSchemeNames[boardThemeHua[theme]]}）' : e.value,
                    style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
                for (final m in const ['祿', '權', '科', '忌'])
                  _Dot(huaPaletteOf({...s, 'huaScheme': e.key}, Theme.of(context).brightness == Brightness.dark).hua(m)),
              ]),
              selected: huaKey == e.key,
              onSelected: (_) => _save({'huaScheme': e.key}),
            ),
        ]),
        const Text('色弱友善：祿權科忌與本命／大限／流年改用藍、橘、紫等不靠紅綠分辨的顏色；徽章上的字照樣標示。', style: note),
        const SizedBox(height: 14),
        const Text('星曜顏色', style: head),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final e in starPresetNames.entries)
            ChoiceChip(
              key: ValueKey('appearance-star-${e.key}'),
              label: Text(e.value, style: const TextStyle(fontSize: 12)),
              selected: star == e.key,
              onSelected: (_) => _save(e.key == 'theme'
                  ? {'starPreset': null, 'starColors': null}
                  : {
                      'starPreset': e.key,
                      'starColors': {
                        'major': colorHex(starPresets[e.key]!.major),
                        'auspicious': colorHex(starPresets[e.key]!.auspicious),
                        'inauspicious': colorHex(starPresets[e.key]!.inauspicious),
                        'auxiliary': colorHex(starPresets[e.key]!.auxiliary),
                      },
                    }),
            ),
          if (star == 'custom')
            ChoiceChip(
              key: const ValueKey('appearance-star-custom'),
              label: const Text('自訂', style: TextStyle(fontSize: 12)),
              selected: true,
              onSelected: (_) {},
            ),
        ]),
        const SizedBox(height: 6),
        for (final cat in starCategories.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 64,
                child: Text(cat.value,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: curOf[cat.key])),
              ),
              Expanded(
                child: Wrap(spacing: 5, runSpacing: 5, children: [
                  for (final v in starColorChoices)
                    InkWell(
                      key: ValueKey('appearance-starcolor-${cat.key}-${colorHex(Color(v)).substring(1)}'),
                      customBorder: const CircleBorder(),
                      onTap: () => _save({
                        'starPreset': null,
                        'starColors': {
                          for (final e in curOf.entries) e.key: colorHex(e.value),
                          cat.key: colorHex(Color(v)),
                        },
                      }),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Color(v),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: curOf[cat.key]!.toARGB32() == v ? Colors.black87 : Colors.transparent,
                              width: 2.2),
                        ),
                        child: curOf[cat.key]!.toARGB32() == v
                            ? const Icon(Icons.check, size: 12, color: Colors.white)
                            : null,
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        const Text('點色票逐類自訂（從目前的顏色起改）。配色盤與自訂色只用在淺色模式；深色時一律用主題的深色星曜色，免得深色字落在深底上。',
            style: note),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: 9,
        height: 9,
        margin: const EdgeInsets.only(left: 2),
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

/// 主題卡：迷你三宮＋名稱
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    super.key,
    required this.themeKey,
    required this.width,
    required this.selected,
    required this.dark,
    required this.onTap,
  });
  final String themeKey;
  final double width;
  final bool selected;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = boardPalette(themeKey, dark);
    Widget tile(Color bg, String star, Color fg, {Color? ring}) => Expanded(
          child: Container(
            height: 34,
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(color: ring ?? p.border, width: ring == null ? 0.6 : 1.6),
            ),
            alignment: Alignment.center,
            child: Text(star, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
          ),
        );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: width,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: p.board,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selected ? Theme.of(context).colorScheme.primary : p.border.withValues(alpha: 0.4),
              width: selected ? 2.5 : 1),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            tile(p.selfBg, '紫微', p.mainStar, ring: p.selfRing),
            tile(p.tile, '文昌', p.good),
            tile(p.flankBg, '擎羊', p.bad),
          ]),
          const SizedBox(height: 4),
          Text(boardThemes[themeKey]!,
              style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: p.text)),
        ]),
      ),
    );
  }
}

/// 盤面預覽：四宮（選取、三方、夾宮、暗合）與四化、運限標籤，用指定的明暗畫
class BoardPreview extends StatelessWidget {
  const BoardPreview({super.key, required this.settings, required this.dark});
  final Map<String, dynamic> settings;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final p = boardPalette(themeOf(settings), dark);
    final sp = starPaletteOf(settings, dark);
    final h = huaPaletteOf(settings, dark);
    Widget badge(String t, Color c) => Container(
          margin: const EdgeInsets.only(left: 1),
          padding: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
          child: Text(t, style: TextStyle(fontSize: 7, color: h.onBadge, fontWeight: FontWeight.w700)),
        );
    Widget cell(String name, Color bg, Color ring, double rw, List<Widget> stars, String aux1, String aux2, String label) =>
        Expanded(
          child: Container(
            height: 70,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: bg, border: Border.all(color: ring, width: rw)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(name,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: p.palaceName)),
              Wrap(alignment: WrapAlignment.end, spacing: 2, children: [
                Text(aux1, style: TextStyle(fontSize: 7, fontWeight: FontWeight.w600, color: sp.auspicious)),
                Text(aux2, style: TextStyle(fontSize: 7, fontWeight: FontWeight.w600, color: sp.inauspicious)),
              ]),
              Expanded(child: Center(child: Wrap(alignment: WrapAlignment.center, children: stars))),
              Row(children: [
                Expanded(child: Text(label, style: TextStyle(fontSize: 6.5, color: h.label('流年')))),
                Text('甲子', style: TextStyle(fontSize: 6.5, color: p.ganZhi)),
              ]),
            ]),
          ),
        );
    Widget star(String s, [String? mk, String? layer]) => Row(mainAxisSize: MainAxisSize.min, children: [
          Text(s, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: sp.major)),
          if (mk != null) badge(mk, h.layer(layer!)),
        ]);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.board, borderRadius: BorderRadius.circular(6)),
      child: Column(children: [
        Row(children: [
          cell('命宮', p.selfBg, p.selfRing, 1.6, [star('紫微', '祿', '本命')], '文昌', '擎羊', '流年 財'),
          cell('財帛', p.szzBg, p.border, 0.6, [star('武曲', '忌', '流年')], '左輔', '地劫', '流年 官'),
        ]),
        Row(children: [
          cell('兄弟', p.flankBg, p.border, 0.6, [star('天機', '權', '大限')], '天魁', '火星', '流年 田'),
          cell('交友', p.tile, p.anheRing, 1.6, [star('太陽', '科', '本命')], '天鉞', '鈴星', '流年 福'),
        ]),
        const SizedBox(height: 3),
        Wrap(spacing: 2, runSpacing: 2, alignment: WrapAlignment.center, children: [
          for (final m in const ['祿', '權', '科', '忌']) badge('自化$m', h.hua(m)),
          for (final l in const ['本命', '大限', '流年']) badge(l, h.layer(l)),
        ]),
        Text(dark ? '深色' : '淺色', style: TextStyle(fontSize: 9, color: p.muted)),
      ]),
    );
  }
}
