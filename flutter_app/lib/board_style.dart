/// 盤面精簡度與配色主題（App 與 PWA 共用同一套鍵與規則）。
///
/// 精簡度 settings['boardDensity']：
///   compact  精簡：主星、四化與六吉六煞＋祿存天馬；不顯示神煞雜曜、十二神，運限宮名一層
///   standard 標準：所有輔星；神煞雜曜、十二神不顯示，運限宮名一層（原本的預設）
///   full     完整：所有輔星＋神煞雜曜＋十二神，運限宮名兩層
/// 選精簡度時順便把三個個別開關設好；之後仍可個別調整。
///
/// 配色 settings['boardTheme']：default 預設、traditional 傳統紅黑、paper 紙色。
/// 深色模式一律用深色配色。
library;

import 'package:material_ui/material_ui.dart';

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

/// 選精簡度時一起寫入的設定
Map<String, dynamic> densityPreset(String key) => {
      'boardDensity': key,
      'showShensha': key == 'full',
      'showTwelveGods': key == 'full',
      'palaceLabelLayers': key == 'full' ? 2 : 1,
    };

/// 宮格要列的輔星
List<String> visibleAux(List<String> aux, String density) =>
    density == 'compact' ? aux.where(compactAuxStars.contains).toList() : aux;

const Map<String, String> boardThemes = {
  'default': '預設',
  'traditional': '傳統紅黑',
  'paper': '紙色',
  'purple': '紫微帝闕',
  'celadon': '青竹幽蘭',
  'indigo': '滄海藍溟',
  'darkGold': '曜石金闕',
};

String themeOf(Map<String, dynamic> settings) {
  final v = settings['boardTheme'];
  return boardThemes.containsKey(v) ? v as String : 'default';
}

class BoardPalette {
  const BoardPalette({
    required this.board,
    required this.tile,
    required this.border,
    required this.mainStar,
    required this.auxStar,
    required this.palaceName,
    required this.ganZhi,
    required this.center,
    required this.centerBorder,
  });

  /// 整盤底色（分享圖也是這個顏色）
  final Color board;

  /// 宮格底色（未選取時；null＝透明）
  final Color? tile;
  final Color border;
  final Color mainStar;
  final Color auxStar;
  final Color? palaceName;
  final Color ganZhi;
  final Color? center;
  final Color centerBorder;
}

const _dark = BoardPalette(
  board: Color(0xFF141418),
  tile: Color(0xFF1C1C22),
  border: Color(0xFF444450),
  mainStar: Color(0xFFE8E8E8),
  auxStar: Color(0xFFB0B0B0),
  palaceName: null,
  ganZhi: Color(0xFF999999),
  center: Color(0xFF1A1A20),
  centerBorder: Color(0xFF555562),
);

const _darkGold = BoardPalette(
  board: Color(0xFF141418),
  tile: Color(0xFF1C1C22),
  border: Color(0xFFC5A059),
  mainStar: Color(0xFFFFDF7A),
  auxStar: Color(0xFFE5C158),
  palaceName: Color(0xFFFFDF7A),
  ganZhi: Color(0xFFC5A059),
  center: Color(0xFF1A1A20),
  centerBorder: Color(0xFFC5A059),
);

const Map<String, BoardPalette> _light = {
  'default': BoardPalette(
    board: Colors.white,
    tile: null,
    border: Color(0xFF333333),
    mainStar: Colors.black,
    auxStar: Color(0xFF444444),
    palaceName: null,
    ganZhi: Color(0xFF999999),
    center: null,
    centerBorder: Color(0xFF333333),
  ),
  // 傳統紙本命盤：白底、紅框、主星朱紅、輔星墨黑
  'traditional': BoardPalette(
    board: Colors.white,
    tile: Colors.white,
    border: Color(0xFF9C1C1C),
    mainStar: Color(0xFFB3121B),
    auxStar: Color(0xFF1A1A1A),
    palaceName: Color(0xFF1A1A1A),
    ganZhi: Color(0xFF9C1C1C),
    center: Color(0xFFFFFBF7),
    centerBorder: Color(0xFF9C1C1C),
  ),
  // 米色紙張：暖色底、咖啡色框與字
  'paper': BoardPalette(
    board: Color(0xFFF3EAD7),
    tile: Color(0xFFFBF5E6),
    border: Color(0xFF8B6B3E),
    mainStar: Color(0xFF3B2A1A),
    auxStar: Color(0xFF5A4630),
    palaceName: Color(0xFF5A3E1B),
    ganZhi: Color(0xFF8B6B3E),
    center: Color(0xFFF7EEDB),
    centerBorder: Color(0xFF8B6B3E),
  ),
  // 紫微帝闕：象牙淡紫底、紫金框、皇家深紫字
  'purple': BoardPalette(
    board: Color(0xFFF8F4FA),
    tile: Color(0xFFFCF9FD),
    border: Color(0xFF6B2D82),
    mainStar: Color(0xFF4A154B),
    auxStar: Color(0xFF5C2D66),
    palaceName: Color(0xFF6B2D82),
    ganZhi: Color(0xFF8B4D9E),
    center: Color(0xFFFAF5FC),
    centerBorder: Color(0xFF6B2D82),
  ),
  // 青竹幽蘭：宋瓷天青淡綠底、深竹墨綠框
  'celadon': BoardPalette(
    board: Color(0xFFF0F5F2),
    tile: Color(0xFFF7FAF8),
    border: Color(0xFF2D5A43),
    mainStar: Color(0xFF1B3D2C),
    auxStar: Color(0xFF355E49),
    palaceName: Color(0xFF2D5A43),
    ganZhi: Color(0xFF4C7862),
    center: Color(0xFFF4F8F5),
    centerBorder: Color(0xFF2D5A43),
  ),
  // 滄海藍溟：天水碧淡藍底、黛藍藏青框
  'indigo': BoardPalette(
    board: Color(0xFFF0F4F8),
    tile: Color(0xFFF6F9FC),
    border: Color(0xFF1F4E79),
    mainStar: Color(0xFF102A45),
    auxStar: Color(0xFF2B4C6F),
    palaceName: Color(0xFF1F4E79),
    ganZhi: Color(0xFF416B95),
    center: Color(0xFFF5F8FB),
    centerBorder: Color(0xFF1F4E79),
  ),
  // 曜石金闕：曜石玄黑底、暗金邊框與流光金星
  'darkGold': _darkGold,
};

BoardPalette boardPalette(String theme, bool dark) {
  if (dark) {
    if (theme == 'darkGold') return _darkGold;
    return _dark;
  }
  return _light[theme] ?? _light['default']!;
}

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

const _darkStarPalette = StarPalette(
  major: Color(0xFFE8E8E8),
  auspicious: Color(0xFF4FC3F7),
  inauspicious: Color(0xFFFF5252),
  auxiliary: Color(0xFFB0B0B0),
);

StarPalette starPaletteOf(Map<String, dynamic> settings, bool dark) {
  final presetKey = settings['starPreset'];
  if (starPresets.containsKey(presetKey)) {
    return starPresets[presetKey]!;
  }
  if (dark) {
    if (themeOf(settings) == 'darkGold') return starPresets['darkGold']!;
    return _darkStarPalette;
  }
  return starPresets['classic']!;
}

const Set<String> auspiciousStars = {
  '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬'
};

const Set<String> inauspiciousStars = {
  '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'
};
