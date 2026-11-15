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
};

BoardPalette boardPalette(String theme, bool dark) =>
    dark ? _dark : (_light[theme] ?? _light['default']!);
