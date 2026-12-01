/// 盤面精簡度與配色主題（App 與 PWA 共用同一套鍵與規則）。
///
/// 精簡度 settings['boardDensity']：
///   compact  精簡：主星、四化與六吉六煞＋祿存天馬；不顯示神煞雜曜、十二神，運限宮名一層
///   standard 標準：所有輔星；神煞雜曜、十二神不顯示，運限宮名一層（原本的預設）
///   full     完整：所有輔星＋神煞雜曜＋十二神，運限宮名兩層
/// 選精簡度時順便把三個個別開關設好；之後仍可個別調整。
///
/// 配色 settings['boardTheme']：色票在 knowledge/board_themes.json（產生 board_themes_data.dart），
/// 每個主題都有淺色、深色兩組；settings['huaScheme'] 選四化與運限配色（theme 跟隨主題）。
library;

import 'package:material_ui/material_ui.dart';

import 'board_themes_data.dart';
import 'ziwei.dart' show influence;

export 'self_hua_geometry.dart' show hiddenHuaOf, selfHuaLongOf;

const Map<String, String> boardDensities = {
  'compact': '精簡',
  'standard': '標準',
  'full': '完整',
};

const Map<String, String> boardDensityDesc = {
  'compact': '只留主星、四化與六吉六煞（左右昌曲魁鉞、羊陀火鈴空劫）及祿存天馬',
  'standard': '所有輔星，不列神煞雜曜與十二神',
  'full': '所有輔星＋神煞雜曜＋十二神，運限宮名兩層',
};

/// 精簡盤保留的輔星
const Set<String> compactAuxStars = {
  '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞',
  '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫',
  '祿存', '天馬',
};

String densityOf(Map<String, dynamic> settings) {
  final v = settings['boardDensity'];
  return boardDensities.containsKey(v) ? v as String : 'standard';
}

/// 選精簡度時一起寫入的設定（每宮歲數與外圍方位只在完整盤開啟）
Map<String, dynamic> densityPreset(String key) => {
      'boardDensity': key,
      'showShensha': key == 'full',
      'showTwelveGods': key == 'full',
      'palaceLabelLayers': key == 'full' ? 2 : 1,
      'showPalaceAges': key == 'full',
      'showDirections': key == 'full',
    };

/// 十二宮方位（依地支，子宮起；盤面上南下北、左東右西）
const List<String> palaceDirections = [
  '正北方', '北偏東', '東偏北', '正東方', '東偏南', '南偏東',
  '正南方', '南偏西', '西偏南', '正西方', '西偏北', '北偏西',
];

/// 方位字標在盤外哪一側：依主方向（「正」字取第二字）——南上、北下、東左、西右
String directionSide(int zhi) {
  final d = palaceDirections[zhi];
  final main = d.startsWith('正') ? d[1] : d[0];
  return const {'南': 'top', '北': 'bottom', '東': 'left', '西': 'right'}[main]!;
}

/// 宮格要列的輔星
List<String> visibleAux(List<String> aux, String density) =>
    density == 'compact' ? aux.where(compactAuxStars.contains).toList() : aux;

const Map<String, String> boardThemes = boardThemeNames;

String themeOf(Map<String, dynamic> settings) {
  final v = settings['boardTheme'];
  return boardThemes.containsKey(v) ? v as String : 'default';
}

/// 四化與運限配色：theme 跟隨主題，其餘見 huaSchemeNames
const Map<String, String> huaSchemes = {'theme': '跟隨主題', ...huaSchemeNames};

String huaSchemeOf(Map<String, dynamic> settings) {
  final v = settings['huaScheme'];
  return huaSchemeNames.containsKey(v) ? v as String : boardThemeHua[themeOf(settings)]!;
}

/// 深淺色：system 跟隨系統、light、dark
const Map<String, String> themeModes = {'system': '跟隨系統', 'light': '淺色', 'dark': '深色'};

String themeModeOf(Map<String, dynamic> settings) {
  final v = settings['themeMode'];
  return themeModes.containsKey(v) ? v as String : 'system';
}

class BoardPalette {
  const BoardPalette({
    required this.page,
    required this.board,
    required this.tile,
    required this.border,
    required this.center,
    required this.centerBorder,
    required this.text,
    required this.mainStar,
    required this.good,
    required this.bad,
    required this.auxStar,
    required this.palaceName,
    required this.ganZhi,
    required this.muted,
    required this.shensha,
    required this.gods,
    required this.selfBg,
    required this.selfRing,
    required this.szzBg,
    required this.flankBg,
    required this.anheRing,
    required this.accent,
  });

  factory BoardPalette.of(Map<String, int> c) => BoardPalette(
        page: Color(c['page']!),
        board: Color(c['board']!),
        tile: Color(c['tile']!),
        border: Color(c['border']!),
        center: Color(c['center']!),
        centerBorder: Color(c['centerBorder']!),
        text: Color(c['text']!),
        mainStar: Color(c['main']!),
        good: Color(c['good']!),
        bad: Color(c['bad']!),
        auxStar: Color(c['minor']!),
        palaceName: Color(c['palaceName']!),
        ganZhi: Color(c['ganZhi']!),
        muted: Color(c['muted']!),
        shensha: Color(c['shensha']!),
        gods: Color(c['gods']!),
        selfBg: Color(c['selfBg']!),
        selfRing: Color(c['selfRing']!),
        szzBg: Color(c['szzBg']!),
        flankBg: Color(c['flankBg']!),
        anheRing: Color(c['anheRing']!),
        accent: Color(c['accent']!),
      );

  /// App 頁面底色
  final Color page;

  /// 整盤底色（分享圖也是這個顏色）
  final Color board;
  final Color tile;
  final Color border;
  final Color center;
  final Color centerBorder;

  /// 中宮與一般文字
  final Color text;
  final Color mainStar;
  final Color good;
  final Color bad;
  final Color auxStar;
  final Color palaceName;
  final Color ganZhi;

  /// 大限歲數、亮度、空宮等次要文字
  final Color muted;
  final Color shensha;
  final Color gods;

  /// 選取宮位、三方四正、夾宮、暗合宮的標示
  final Color selfBg;
  final Color selfRing;
  final Color szzBg;
  final Color flankBg;
  final Color anheRing;

  /// App 主色
  final Color accent;
}

BoardPalette boardPalette(String theme, bool dark) =>
    BoardPalette.of(boardThemeColors[boardThemeColors.containsKey(theme) ? theme : 'default']![dark ? 'dark' : 'light']!);

/// 四化與運限配色：自化徽章（祿權科忌）、星曜旁的層色標籤、宮格底部運限宮名
class HuaPalette {
  const HuaPalette(this._c);
  final Map<String, int> _c;

  Color hua(String mark) => Color(_c['hua.$mark'] ?? 0xFF888888);
  Color layer(String layer) => Color(_c['layer.$layer'] ?? 0xFF888888);
  Color label(String layer) => Color(_c['label.$layer'] ?? _c['layer.$layer'] ?? 0xFF888888);
  Color get onBadge => Color(_c['onBadge']!);
}

HuaPalette huaPaletteOf(Map<String, dynamic> settings, bool dark) =>
    HuaPalette(huaSchemeColors[huaSchemeOf(settings)]![dark ? 'dark' : 'light']!);

// ---------------------------------------------------------------- 宮位邊框樣式與星曜色彩
const Map<String, String> boardBorderStyles = {
  'classic': '經典實線',
  'rounded': '圓角卡片',
  'traditional': '古典雙線',
  'minimal': '簡約無框',
};

String borderStyleOf(Map<String, dynamic> settings) {
  final v = settings['boardBorderStyle'];
  return boardBorderStyles.containsKey(v) ? v as String : 'classic';
}

class StarPalette {
  final Color major;
  final Color auspicious;
  final Color inauspicious;
  final Color auxiliary;

  const StarPalette({
    required this.major,
    required this.auspicious,
    required this.inauspicious,
    required this.auxiliary,
  });
}

const Map<String, StarPalette> starPresets = {
  'classic': StarPalette(
    major: Color(0xFF212121),
    auspicious: Color(0xFF1976D2),
    inauspicious: Color(0xFFC62828),
    auxiliary: Color(0xFF616161),
  ),
  'imperial': StarPalette(
    major: Color(0xFF6A1B9A),
    auspicious: Color(0xFFD48806),
    inauspicious: Color(0xFFCF1322),
    auxiliary: Color(0xFF595959),
  ),
  'vibrant': StarPalette(
    major: Color(0xFF0958D9),
    auspicious: Color(0xFF389E0D),
    inauspicious: Color(0xFFD4380D),
    auxiliary: Color(0xFF722ED1),
  ),
  'darkGold': StarPalette(
    major: Color(0xFFFFD700),
    auspicious: Color(0xFFE6A23C),
    inauspicious: Color(0xFFF56C6C),
    auxiliary: Color(0xFF909399),
  ),
};

/// 星曜分類（同 prefs.js STAR_CATEGORIES；settings['starColors'] 的鍵）
const Map<String, String> starCategories = {
  'major': '14 主星',
  'auspicious': '六吉星',
  'inauspicious': '六煞星',
  'auxiliary': '雜曜神煞',
};

/// 自訂星曜色可選的顏色（含四組配色盤用到的色）
const List<int> starColorChoices = [
  0xFF212121, 0xFF616161, 0xFF795548, 0xFF6A1B9A, 0xFF8E44AD, 0xFF722ED1, 0xFF14508C, 0xFF1976D2,
  0xFF0958D9, 0xFF0F766E, 0xFF2E7D32, 0xFF389E0D, 0xFFD48806, 0xFFE65100, 0xFFD4380D, 0xFFC62828,
];

Color? _hexColor(Object? v) =>
    v is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v) ? Color(0xFF000000 | int.parse(v.substring(1), radix: 16)) : null;

/// 顏色 → #rrggbb（與 PWA 的 starColors 同格式）
String colorHex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// 自訂星曜色：沒選配色盤（starPreset 為空）且有 settings['starColors'] 時，缺的類別用經典雅致（同 prefs.js starColorsOf）
StarPalette? customStarPalette(Map<String, dynamic> settings) {
  final raw = settings['starColors'];
  if (starPresets.containsKey(settings['starPreset']) || raw is! Map) return null;
  final b = starPresets['classic']!;
  return StarPalette(
    major: _hexColor(raw['major']) ?? b.major,
    auspicious: _hexColor(raw['auspicious']) ?? b.auspicious,
    inauspicious: _hexColor(raw['inauspicious']) ?? b.inauspicious,
    auxiliary: _hexColor(raw['auxiliary']) ?? b.auxiliary,
  );
}

/// 星曜顏色：預設跟隨盤面主題（淺深各一組）；淺色模式可另選星曜配色盤或逐類自訂
/// （深色模式一律用主題的深色星曜色，免得淺色配色盤的深色字落在深底上）。
StarPalette starPaletteOf(Map<String, dynamic> settings, bool dark) {
  final presetKey = settings['starPreset'];
  if (!dark && starPresets.containsKey(presetKey)) {
    return starPresets[presetKey]!;
  }
  final custom = dark ? null : customStarPalette(settings);
  if (custom != null) return custom;
  final pal = boardPalette(themeOf(settings), dark);
  return StarPalette(
    major: pal.mainStar,
    auspicious: pal.good,
    inauspicious: pal.bad,
    auxiliary: pal.auxStar,
  );
}

const Set<String> auspiciousStars = {
  '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬'
};

const Set<String> inauspiciousStars = {
  '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'
};

// ---------------------------------------------------------------- 盤面字級分項（settings['boardFont']）
/// 盤面各部分：主星、輔星與雜曜、宮名與干支、運限文字（大限歲數、運限宮名、每宮歲數、流曜）、十二神與神煞
const Map<String, String> boardFontParts = {
  'main': '主星',
  'aux': '輔星與雜曜',
  'name': '宮名與干支',
  'period': '大限、運限與歲數',
  'gods': '十二神與神煞',
};

/// 各部分可選的倍率（再乘上全 App 字級）
const List<(String, double)> boardFontSteps = [('小', 0.85), ('標準', 1.0), ('大', 1.15), ('特大', 1.3)];

/// 讀盤面字級：不認得的部分或倍率一律當「標準」
Map<String, double> boardFontOf(Map<String, dynamic> settings) {
  final raw = settings['boardFont'];
  return {
    for (final k in boardFontParts.keys)
      k: () {
        final v = raw is Map ? raw[k] : null;
        return v is num && boardFontSteps.any((e) => (e.$2 - v).abs() < 0.001) ? v.toDouble() : 1.0;
      }(),
  };
}

// ---------------------------------------------------------------- 雜曜分組開關（settings['hiddenStarGroups']）
/// 可個別隱藏的星曜組；名稱組在宮格輔星、神煞雜曜與十二神列一律略去
const Map<String, String> starGroupLabels = {
  'jiangqian': '華蓋、劫煞、咸池',
  'tiande': '天德、月德、龍德',
  'misc': '其他乙級雜曜（紅鸞、天喜、天姚、天刑等）',
  'periodHua': '運限四化與流曜',
  'birthHua': '生年四化標記',
  'zuoyou': '左輔、右弼',
  'changqu': '文昌、文曲',
};

const Map<String, String> starGroupNotes = {
  'jiangqian': '與將前十二神同名同宮，開十二神時可隱藏避免重複',
  'tiande': '與歲前十二神的天德、龍德同類，開十二神時可隱藏',
  'misc': '六吉六煞、祿存天馬以外的宮格輔星',
  'periodHua': '關閉後只標本命四化，不標大限、流年等運限四化與流月以下的流曜',
  'birthHua': '關閉後不標本命（生年）祿權科忌，只看運限四化與自化（盤旁圖層「生年」）',
  'zuoyou': '依生月安星；生月不確定時可先隱藏（盤旁圖層「左右」）',
  'changqu': '依生時安星；時辰不確定時可先隱藏（盤旁圖層「昌曲」）',
};

const Map<String, Set<String>> starGroupNames = {
  'jiangqian': {'華蓋', '劫煞', '咸池'},
  'tiande': {'天德', '月德', '龍德'},
  'zuoyou': {'左輔', '右弼'},
  'changqu': {'文昌', '文曲'},
};

// ---------------------------------------------------------------- 逐步揭露盤面（同 PWA prefs.js REVEAL_STEPS）
/// 依序打開：宮名 → 主星 → 四化 → 輔星煞星 → 運限（最後一步＝完整盤）
const List<String> revealSteps = ['宮名', '主星', '四化', '輔煞', '運限'];
const List<String> revealStepDesc = [
  '只留宮名與宮干支，讓學員先猜',
  '加上十四主星（空宮標借對宮）',
  '加上生年、運限四化與自化、飛星',
  '加上六吉六煞、雜曜、神煞與十二神',
  '加上大限歲數、運限宮名與流曜（完整盤）',
];

// ---------------------------------------------------------------- 投影／上課模式（同 PWA prefs.js projectorFont／projectorAgeOnlyOf）
/// 投影時盤面字級：主星、宮名放大 1.2 倍，其餘 1.1 倍（放不下的照常收進 +N）
Map<String, double> projectorFont(Map<String, double> f) => {
      for (final e in f.entries) e.key: e.value * (e.key == 'main' || e.key == 'name' ? 1.2 : 1.1),
    };

/// 投影時中宮只顯示虛歲（settings['projectorAgeOnly']，隨備份）
bool projectorAgeOnlyOf(Map<String, dynamic> settings) => settings['projectorAgeOnly'] == true;

// ---------------------------------------------------------------- 聚焦遮罩（settings['focusMask']；同 PWA prefs.js focusMaskOf／focusSet）
bool focusMaskOf(Map<String, dynamic> settings) => settings['focusMask'] == true;

/// 聚焦時保持明亮的宮：本宮、對宮、三方、夾宮、暗合（其餘調暗）
Set<int> focusSet(int selected) => {for (final (j, _, _) in influence(selected)) j};

Set<String> hiddenStarGroupsOf(Map<String, dynamic> settings) {
  final raw = settings['hiddenStarGroups'];
  return {
    if (raw is List)
      for (final v in raw)
        if (starGroupLabels.containsKey(v)) v as String,
  };
}

/// 星名是否因分組開關而隱藏；[auxStar] 為宮格輔星（「其他乙級雜曜」只管這一類）
bool starHidden(String name, Set<String> hidden, {bool auxStar = false}) {
  for (final e in starGroupNames.entries) {
    if (e.value.contains(name)) return hidden.contains(e.key);
  }
  return auxStar &&
      hidden.contains('misc') &&
      !compactAuxStars.contains(name);
}

// ---------------------------------------------------------------- 盤面模式（盤旁一鍵切換；settings['boardMode']）
const Map<String, String> boardModes = {
  'sanhe': '三合',
  'zihua': '自化',
  'teach': '教學',
};

const Map<String, String> boardModeDesc = {
  'sanhe': '三方四正與雜曜：完整盤（神煞雜曜、十二神、兩層運限宮名、每宮歲數與方位）',
  'zihua': '看宮干自化：宮格邊緣畫自化箭頭（往外離心、往內向心），淡化雜曜與十二神',
  'teach': '上課講解：主星與宮名放大，只留六吉六煞與四化，不列雜曜、歲數與方位',
};

String? boardModeOf(Map<String, dynamic> settings) {
  final v = settings['boardMode'];
  return boardModes.containsKey(v) ? v as String : null;
}

/// 切換盤面模式時一起寫入的設定（之後仍可個別調整）
Map<String, dynamic> boardModePreset(String mode) => switch (mode) {
      'zihua' => {
          ...densityPreset('standard'),
          'boardMode': 'zihua',
          'selfHuaDisplay': 'arrow',
          'hiddenStarGroups': <String>['misc'],
          'boardFont': <String, double>{},
        },
      'teach' => {
          ...densityPreset('compact'),
          'boardMode': 'teach',
          'selfHuaDisplay': 'badge',
          'hiddenStarGroups': <String>['misc'],
          'boardFont': <String, double>{'main': 1.3, 'name': 1.15},
        },
      _ => {
          ...densityPreset('full'),
          'boardMode': 'sanhe',
          'selfHuaDisplay': 'badge',
          'hiddenStarGroups': <String>[],
          'boardFont': <String, double>{},
        },
    };

// ---------------------------------------------------------------- 自化顯示方式（settings['selfHuaDisplay']）
const Map<String, String> selfHuaDisplays = {
  'badge': '宮名旁徽章',
  'arrow': '宮格邊緣箭頭',
};

/// 自化微徽章符號（同 PWA prefs.js SELF_HUA_BADGE_STYLES）
const Map<String, String> selfHuaBadgeStyles = {
  'classic': '經典符號（向／↻）',
  'circle': '微光環（⇥／↺）',
  'arrow': '動態箭頭（➔／⟳）',
  'badge': '精緻徽章（向心／離心）',
};

/// badge：宮名旁的「自化X」徽章（點宮位後才標星曜）；arrow：宮格邊緣常駐自化箭頭
String selfHuaDisplayOf(Map<String, dynamic> settings) =>
    settings['selfHuaDisplay'] == 'arrow' ? 'arrow' : 'badge';

// ---------------------------------------------------------------- 盤面版型（現代卡片／傳統直書；settings['boardLayout']）
const Map<String, String> boardLayouts = {
  'classic': '現代卡片',
  'traditional': '傳統直書',
};

const Map<String, String> boardLayoutDesc = {
  'classic': '現代卡片：橫排星曜、圓角標籤與自動收合（+N），手機單手好讀',
  'traditional': '傳統直書：星曜由上而下直排配正下方亮度與實底四化、居中歲數列、底邊宮名干支分置及中宮四柱直書',
};

String boardLayoutOf(Map<String, dynamic> settings) {
  final v = settings['boardLayout'];
  return boardLayouts.containsKey(v) ? v as String : 'classic';
}
