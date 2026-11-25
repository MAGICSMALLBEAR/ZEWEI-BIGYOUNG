// 由 tools/build_board_themes.py 從 knowledge/board_themes.json 產生，請勿手改
// ignore_for_file: lines_longer_than_80_chars

/// 盤面主題名稱（順序即設定頁的排列）
const boardThemeNames = <String, String>{
  'default': '預設',
  'traditional': '傳統紅黑',
  'paper': '紙色',
  'purple': '紫微帝闕',
  'celadon': '青竹幽蘭',
  'indigo': '滄海藍溟',
  'darkGold': '曜石金闕',
  'contrast': '高對比',
  'eyecare': '夜間護眼',
  'ink': '墨色',
};

/// 主題預設的四化配色
const boardThemeHua = <String, String>{
  'default': 'classic',
  'traditional': 'classic',
  'paper': 'classic',
  'purple': 'classic',
  'celadon': 'classic',
  'indigo': 'classic',
  'darkGold': 'classic',
  'contrast': 'classic',
  'eyecare': 'classic',
  'ink': 'mono',
};

/// 主題色票：主題 → light／dark → 角色 → ARGB
const boardThemeColors = <String, Map<String, Map<String, int>>>{
  'default': {
    'light': {'page': 0xFFFAF8F4, 'board': 0xFFFFFFFF, 'tile': 0xFFFFFFFF, 'border': 0xFF333333, 'center': 0xFFFFFFFF, 'centerBorder': 0xFF333333, 'text': 0xFF2B2B2B, 'main': 0xFF111111, 'good': 0xFF1565C0, 'bad': 0xFFC62828, 'minor': 0xFF4A4A4A, 'palaceName': 0xFF2B2B2B, 'ganZhi': 0xFF6E6E6E, 'muted': 0xFF7A746B, 'shensha': 0xFF66667A, 'gods': 0xFF7A5C2E, 'selfBg': 0xFFFBE9C4, 'selfRing': 0xFFC8962E, 'szzBg': 0xFFFDF4DF, 'flankBg': 0xFFE9F1F8, 'anheRing': 0xFF9A7CC0, 'accent': 0xFF9C2B23},
    'dark': {'page': 0xFF141418, 'board': 0xFF141418, 'tile': 0xFF1C1C22, 'border': 0xFF444450, 'center': 0xFF1A1A20, 'centerBorder': 0xFF555562, 'text': 0xFFE8E2D6, 'main': 0xFFECECEC, 'good': 0xFF64B5F6, 'bad': 0xFFFF6B6B, 'minor': 0xFFB4B4B4, 'palaceName': 0xFFE0D8C8, 'ganZhi': 0xFF9A9A9A, 'muted': 0xFF9A938A, 'shensha': 0xFF9A9AAA, 'gods': 0xFFC9A66B, 'selfBg': 0xFF423315, 'selfRing': 0xFFD7A84A, 'szzBg': 0xFF2C2618, 'flankBg': 0xFF162533, 'anheRing': 0xFFA98BD0, 'accent': 0xFFE57373},
  },
  'traditional': {
    'light': {'page': 0xFFFAF7F2, 'board': 0xFFFFFFFF, 'tile': 0xFFFFFFFF, 'border': 0xFF9C1C1C, 'center': 0xFFFFFBF7, 'centerBorder': 0xFF9C1C1C, 'text': 0xFF1A1A1A, 'main': 0xFFB3121B, 'good': 0xFF1A1A1A, 'bad': 0xFFB3121B, 'minor': 0xFF4F4F4F, 'palaceName': 0xFF1A1A1A, 'ganZhi': 0xFF9C1C1C, 'muted': 0xFF7A6A62, 'shensha': 0xFF6B5B55, 'gods': 0xFF8A3B2E, 'selfBg': 0xFFFBE3DC, 'selfRing': 0xFF9C1C1C, 'szzBg': 0xFFFDF1EC, 'flankBg': 0xFFEEF2F6, 'anheRing': 0xFF7B5EA7, 'accent': 0xFF9C1C1C},
    'dark': {'page': 0xFF120E0E, 'board': 0xFF120E0E, 'tile': 0xFF1E1716, 'border': 0xFF8E2A2A, 'center': 0xFF1A1413, 'centerBorder': 0xFF8E2A2A, 'text': 0xFFEDE3DC, 'main': 0xFFFF7A70, 'good': 0xFFEDE3DC, 'bad': 0xFFFF8A80, 'minor': 0xFFBFB2AB, 'palaceName': 0xFFEDE3DC, 'ganZhi': 0xFFD98880, 'muted': 0xFFA3958E, 'shensha': 0xFFA89A94, 'gods': 0xFFD9A08F, 'selfBg': 0xFF44201C, 'selfRing': 0xFFE57373, 'szzBg': 0xFF2E1A17, 'flankBg': 0xFF1A2330, 'anheRing': 0xFFA98BD0, 'accent': 0xFFE57373},
  },
  'paper': {
    'light': {'page': 0xFFEFE6D2, 'board': 0xFFF3EAD7, 'tile': 0xFFFBF5E6, 'border': 0xFF8B6B3E, 'center': 0xFFF7EEDB, 'centerBorder': 0xFF8B6B3E, 'text': 0xFF3B2A1A, 'main': 0xFF3B2A1A, 'good': 0xFF1F4E79, 'bad': 0xFFA4161A, 'minor': 0xFF5A4630, 'palaceName': 0xFF5A3E1B, 'ganZhi': 0xFF74572F, 'muted': 0xFF76634A, 'shensha': 0xFF6E5F4B, 'gods': 0xFF7A5C2E, 'selfBg': 0xFFF1DDB0, 'selfRing': 0xFFA0782E, 'szzBg': 0xFFF6EBCF, 'flankBg': 0xFFE6ECEA, 'anheRing': 0xFF8A6FAF, 'accent': 0xFF8B5A2B},
    'dark': {'page': 0xFF1A1510, 'board': 0xFF1A1510, 'tile': 0xFF241D15, 'border': 0xFF7A6142, 'center': 0xFF211A13, 'centerBorder': 0xFF7A6142, 'text': 0xFFE9DCC3, 'main': 0xFFF0E2C4, 'good': 0xFF8FB8DE, 'bad': 0xFFF08A7E, 'minor': 0xFFC2B092, 'palaceName': 0xFFE2C893, 'ganZhi': 0xFFB8A07A, 'muted': 0xFFA08E72, 'shensha': 0xFFA49478, 'gods': 0xFFD1A86A, 'selfBg': 0xFF46351A, 'selfRing': 0xFFD7A84A, 'szzBg': 0xFF2F2618, 'flankBg': 0xFF1E2629, 'anheRing': 0xFFA98BD0, 'accent': 0xFFD1A86A},
  },
  'purple': {
    'light': {'page': 0xFFF5F0F8, 'board': 0xFFF8F4FA, 'tile': 0xFFFCF9FD, 'border': 0xFF6B2D82, 'center': 0xFFFAF5FC, 'centerBorder': 0xFF6B2D82, 'text': 0xFF2E1033, 'main': 0xFF4A154B, 'good': 0xFF1F5FA8, 'bad': 0xFFB3121B, 'minor': 0xFF5C2D66, 'palaceName': 0xFF6B2D82, 'ganZhi': 0xFF7E4592, 'muted': 0xFF7A6782, 'shensha': 0xFF6E5A78, 'gods': 0xFF8A5A2E, 'selfBg': 0xFFEFDDF5, 'selfRing': 0xFF8E44AD, 'szzBg': 0xFFF7EEFA, 'flankBg': 0xFFE8EEF8, 'anheRing': 0xFFC8962E, 'accent': 0xFF6B2D82},
    'dark': {'page': 0xFF140F19, 'board': 0xFF140F19, 'tile': 0xFF1E1724, 'border': 0xFF7E4592, 'center': 0xFF1A1420, 'centerBorder': 0xFF7E4592, 'text': 0xFFEADFF0, 'main': 0xFFE9D5F5, 'good': 0xFF8AB8F0, 'bad': 0xFFFF8A80, 'minor': 0xFFC4B0CF, 'palaceName': 0xFFD7B3EA, 'ganZhi': 0xFFB48FC7, 'muted': 0xFF9F8FAA, 'shensha': 0xFFA496B0, 'gods': 0xFFD8B26E, 'selfBg': 0xFF3B2148, 'selfRing': 0xFFC28BDD, 'szzBg': 0xFF2A1E33, 'flankBg': 0xFF1B2235, 'anheRing': 0xFFD7A84A, 'accent': 0xFFB07CC8},
  },
  'celadon': {
    'light': {'page': 0xFFEDF3EF, 'board': 0xFFF0F5F2, 'tile': 0xFFF7FAF8, 'border': 0xFF2D5A43, 'center': 0xFFF4F8F5, 'centerBorder': 0xFF2D5A43, 'text': 0xFF14301F, 'main': 0xFF1B3D2C, 'good': 0xFF1F5FA8, 'bad': 0xFFB3121B, 'minor': 0xFF355E49, 'palaceName': 0xFF2D5A43, 'ganZhi': 0xFF46705B, 'muted': 0xFF5E766A, 'shensha': 0xFF5A6E64, 'gods': 0xFF7A5C2E, 'selfBg': 0xFFDCEEDF, 'selfRing': 0xFF2D7A52, 'szzBg': 0xFFEEF6F0, 'flankBg': 0xFFE6EEF6, 'anheRing': 0xFF8A6FAF, 'accent': 0xFF2D5A43},
    'dark': {'page': 0xFF0F1613, 'board': 0xFF0F1613, 'tile': 0xFF16201B, 'border': 0xFF3E7258, 'center': 0xFF131C17, 'centerBorder': 0xFF3E7258, 'text': 0xFFDDEBE2, 'main': 0xFFD4EBDD, 'good': 0xFF8AB8F0, 'bad': 0xFFFF8A80, 'minor': 0xFFA9C4B5, 'palaceName': 0xFF9ED3B4, 'ganZhi': 0xFF7FAF95, 'muted': 0xFF8EA699, 'shensha': 0xFF93A79C, 'gods': 0xFFD1B072, 'selfBg': 0xFF1F3F2D, 'selfRing': 0xFF6FC394, 'szzBg': 0xFF1A2A21, 'flankBg': 0xFF18222F, 'anheRing': 0xFFA98BD0, 'accent': 0xFF6FC394},
  },
  'indigo': {
    'light': {'page': 0xFFEDF2F7, 'board': 0xFFF0F4F8, 'tile': 0xFFF6F9FC, 'border': 0xFF1F4E79, 'center': 0xFFF5F8FB, 'centerBorder': 0xFF1F4E79, 'text': 0xFF0F2238, 'main': 0xFF102A45, 'good': 0xFF1565C0, 'bad': 0xFFB3121B, 'minor': 0xFF2B4C6F, 'palaceName': 0xFF1F4E79, 'ganZhi': 0xFF3B6591, 'muted': 0xFF5C6F83, 'shensha': 0xFF5C6B7C, 'gods': 0xFF7A5C2E, 'selfBg': 0xFFDCE8F5, 'selfRing': 0xFF1F6FB2, 'szzBg': 0xFFEEF4FA, 'flankBg': 0xFFF3ECDD, 'anheRing': 0xFF8A6FAF, 'accent': 0xFF1F4E79},
    'dark': {'page': 0xFF0D1420, 'board': 0xFF0D1420, 'tile': 0xFF141E2C, 'border': 0xFF33608F, 'center': 0xFF111A27, 'centerBorder': 0xFF33608F, 'text': 0xFFDCE6F2, 'main': 0xFFD6E4F5, 'good': 0xFF7FB2E5, 'bad': 0xFFFF8A80, 'minor': 0xFFA8BCD3, 'palaceName': 0xFF8FC1EE, 'ganZhi': 0xFF7FA3C8, 'muted': 0xFF8A9BB0, 'shensha': 0xFF8F9DB0, 'gods': 0xFFD1B072, 'selfBg': 0xFF1E3552, 'selfRing': 0xFF6FA8DC, 'szzBg': 0xFF172536, 'flankBg': 0xFF2A2517, 'anheRing': 0xFFA98BD0, 'accent': 0xFF6FA8DC},
  },
  'darkGold': {
    'light': {'page': 0xFFFBF7EC, 'board': 0xFFFFFDF6, 'tile': 0xFFFFFDF6, 'border': 0xFFA8842F, 'center': 0xFFFFF9E8, 'centerBorder': 0xFFA8842F, 'text': 0xFF2B2414, 'main': 0xFF5C4300, 'good': 0xFF9A4F08, 'bad': 0xFFB3121B, 'minor': 0xFF5E5232, 'palaceName': 0xFF7A5A0C, 'ganZhi': 0xFF7F6224, 'muted': 0xFF776B52, 'shensha': 0xFF74684E, 'gods': 0xFF8A6420, 'selfBg': 0xFFF6E6B4, 'selfRing': 0xFFB8901F, 'szzBg': 0xFFFBF2D8, 'flankBg': 0xFFEAF0F5, 'anheRing': 0xFF8A6FAF, 'accent': 0xFFA8842F},
    'dark': {'page': 0xFF101014, 'board': 0xFF141418, 'tile': 0xFF1C1C22, 'border': 0xFFC5A059, 'center': 0xFF1A1A20, 'centerBorder': 0xFFC5A059, 'text': 0xFFF0E3C0, 'main': 0xFFFFDF7A, 'good': 0xFFE6A23C, 'bad': 0xFFF56C6C, 'minor': 0xFFB8B2A0, 'palaceName': 0xFFFFDF7A, 'ganZhi': 0xFFC5A059, 'muted': 0xFF9C9378, 'shensha': 0xFFA39C88, 'gods': 0xFFC5A059, 'selfBg': 0xFF4A3A12, 'selfRing': 0xFFFFD45E, 'szzBg': 0xFF2C2612, 'flankBg': 0xFF1A2333, 'anheRing': 0xFFB79CE0, 'accent': 0xFFC5A059},
  },
  'contrast': {
    'light': {'page': 0xFFFFFFFF, 'board': 0xFFFFFFFF, 'tile': 0xFFFFFFFF, 'border': 0xFF000000, 'center': 0xFFFFFFFF, 'centerBorder': 0xFF000000, 'text': 0xFF000000, 'main': 0xFF000000, 'good': 0xFF0033AA, 'bad': 0xFFB00000, 'minor': 0xFF222222, 'palaceName': 0xFF000000, 'ganZhi': 0xFF333333, 'muted': 0xFF444444, 'shensha': 0xFF333344, 'gods': 0xFF4A3000, 'selfBg': 0xFFFFE07A, 'selfRing': 0xFF000000, 'szzBg': 0xFFFFF4C2, 'flankBg': 0xFFCFE3FF, 'anheRing': 0xFF6A00B0, 'accent': 0xFF0033AA},
    'dark': {'page': 0xFF000000, 'board': 0xFF000000, 'tile': 0xFF000000, 'border': 0xFFFFFFFF, 'center': 0xFF000000, 'centerBorder': 0xFFFFFFFF, 'text': 0xFFFFFFFF, 'main': 0xFFFFFFFF, 'good': 0xFF7FC8FF, 'bad': 0xFFFF7A7A, 'minor': 0xFFE0E0E0, 'palaceName': 0xFFFFFFFF, 'ganZhi': 0xFFD0D0D0, 'muted': 0xFFC8C8C8, 'shensha': 0xFFCCCCDD, 'gods': 0xFFFFD27A, 'selfBg': 0xFF4A3A00, 'selfRing': 0xFFFFD400, 'szzBg': 0xFF2A2400, 'flankBg': 0xFF00264D, 'anheRing': 0xFFD49BFF, 'accent': 0xFFFFD400},
  },
  'eyecare': {
    'light': {'page': 0xFFF4ECD8, 'board': 0xFFF6EEDB, 'tile': 0xFFFAF3E1, 'border': 0xFF8A7350, 'center': 0xFFF7F0DD, 'centerBorder': 0xFF8A7350, 'text': 0xFF3A2F20, 'main': 0xFF3A2F20, 'good': 0xFF2F5E7A, 'bad': 0xFFA33A1C, 'minor': 0xFF5C4E38, 'palaceName': 0xFF5C4728, 'ganZhi': 0xFF735F40, 'muted': 0xFF766850, 'shensha': 0xFF73654F, 'gods': 0xFF7A5C2E, 'selfBg': 0xFFEEDCB0, 'selfRing': 0xFFA0782E, 'szzBg': 0xFFF3E7C8, 'flankBg': 0xFFE4E6DA, 'anheRing': 0xFF8A6F8F, 'accent': 0xFF8A6A3A},
    'dark': {'page': 0xFF17120C, 'board': 0xFF17120C, 'tile': 0xFF201912, 'border': 0xFF5E4A33, 'center': 0xFF1C160F, 'centerBorder': 0xFF5E4A33, 'text': 0xFFD9C7A6, 'main': 0xFFE3CFA8, 'good': 0xFFA8C08A, 'bad': 0xFFE08A64, 'minor': 0xFFB09C7C, 'palaceName': 0xFFD9B77A, 'ganZhi': 0xFFA88E66, 'muted': 0xFF92806A, 'shensha': 0xFF988670, 'gods': 0xFFC9A060, 'selfBg': 0xFF3E2E14, 'selfRing': 0xFFC9A060, 'szzBg': 0xFF2A2115, 'flankBg': 0xFF222419, 'anheRing': 0xFFB08FA0, 'accent': 0xFFC9A060},
  },
  'ink': {
    'light': {'page': 0xFFFFFFFF, 'board': 0xFFFFFFFF, 'tile': 0xFFFFFFFF, 'border': 0xFF000000, 'center': 0xFFFFFFFF, 'centerBorder': 0xFF000000, 'text': 0xFF000000, 'main': 0xFF000000, 'good': 0xFF000000, 'bad': 0xFF000000, 'minor': 0xFF333333, 'palaceName': 0xFF000000, 'ganZhi': 0xFF444444, 'muted': 0xFF555555, 'shensha': 0xFF444444, 'gods': 0xFF444444, 'selfBg': 0xFFE6E6E6, 'selfRing': 0xFF000000, 'szzBg': 0xFFF2F2F2, 'flankBg': 0xFFF2F2F2, 'anheRing': 0xFF666666, 'accent': 0xFF333333},
    'dark': {'page': 0xFF0A0A0A, 'board': 0xFF0A0A0A, 'tile': 0xFF111111, 'border': 0xFFBBBBBB, 'center': 0xFF111111, 'centerBorder': 0xFFBBBBBB, 'text': 0xFFEEEEEE, 'main': 0xFFF5F5F5, 'good': 0xFFF5F5F5, 'bad': 0xFFF5F5F5, 'minor': 0xFFCCCCCC, 'palaceName': 0xFFF5F5F5, 'ganZhi': 0xFFBBBBBB, 'muted': 0xFFAAAAAA, 'shensha': 0xFFAAAAAA, 'gods': 0xFFBBBBBB, 'selfBg': 0xFF333333, 'selfRing': 0xFFFFFFFF, 'szzBg': 0xFF222222, 'flankBg': 0xFF222222, 'anheRing': 0xFF999999, 'accent': 0xFFBBBBBB},
  },
};

/// 四化配色名稱
const huaSchemeNames = <String, String>{
  'classic': '傳統',
  'cvd': '色弱友善',
  'mono': '單色',
};

/// 四化配色：配色 → light／dark → 'hua.祿'、'layer.本命'、'label.大限'、'onBadge' → ARGB
const huaSchemeColors = <String, Map<String, Map<String, int>>>{
  'classic': {
    'light': {'hua.祿': 0xFF107C41, 'hua.權': 0xFF7A209E, 'hua.科': 0xFF0067B8, 'hua.忌': 0xFFC8380A, 'layer.本命': 0xFFC0392B, 'layer.大限': 0xFF1E8449, 'layer.流年': 0xFF1F5FA8, 'layer.小限': 0xFFC2185B, 'layer.流月': 0xFF7D3C98, 'layer.流日': 0xFFA55A0B, 'layer.流時': 0xFF117A65, 'label.大限': 0xFF14508C, 'label.流年': 0xFFB3121B, 'label.小限': 0xFFC2185B, 'label.流月': 0xFF7D3C98, 'label.流日': 0xFFA55A0B, 'label.流時': 0xFF117A65, 'onBadge': 0xFFFFFFFF},
    'dark': {'hua.祿': 0xFF2E8B57, 'hua.權': 0xFF9B4DCA, 'hua.科': 0xFF2F7FD1, 'hua.忌': 0xFFD9541E, 'layer.本命': 0xFFD6473A, 'layer.大限': 0xFF2E8B57, 'layer.流年': 0xFF3B7DD8, 'layer.小限': 0xFFD63C7A, 'layer.流月': 0xFF9B59C0, 'layer.流日': 0xFFB8701A, 'layer.流時': 0xFF1F8A75, 'label.大限': 0xFF7FB2E5, 'label.流年': 0xFFFF8A80, 'label.小限': 0xFFF48FB1, 'label.流月': 0xFFCE93D8, 'label.流日': 0xFFFFB74D, 'label.流時': 0xFF4DD0B8, 'onBadge': 0xFFFFFFFF},
  },
  'cvd': {
    'light': {'hua.祿': 0xFF0072B2, 'hua.權': 0xFFB04F8A, 'hua.科': 0xFF007E63, 'hua.忌': 0xFFB84F00, 'layer.本命': 0xFFB84F00, 'layer.大限': 0xFF0072B2, 'layer.流年': 0xFF7B3FA0, 'layer.小限': 0xFFB04F8A, 'layer.流月': 0xFF4B4B9B, 'layer.流日': 0xFF7A6200, 'layer.流時': 0xFF00796B, 'label.大限': 0xFF0072B2, 'label.流年': 0xFFB84F00, 'label.小限': 0xFFB04F8A, 'label.流月': 0xFF4B4B9B, 'label.流日': 0xFF7A6200, 'label.流時': 0xFF00796B, 'onBadge': 0xFFFFFFFF},
    'dark': {'hua.祿': 0xFF2F8FD0, 'hua.權': 0xFFC2649E, 'hua.科': 0xFF179C7C, 'hua.忌': 0xFFD06A1A, 'layer.本命': 0xFFD06A1A, 'layer.大限': 0xFF2F8FD0, 'layer.流年': 0xFF9A66C8, 'layer.小限': 0xFFC2649E, 'layer.流月': 0xFF6B6BC9, 'layer.流日': 0xFF9C8215, 'layer.流時': 0xFF1C9A8A, 'label.大限': 0xFF56B4E9, 'label.流年': 0xFFE69F00, 'label.小限': 0xFFE58FC1, 'label.流月': 0xFFA9A9F0, 'label.流日': 0xFFF0E442, 'label.流時': 0xFF4FD1C0, 'onBadge': 0xFFFFFFFF},
  },
  'mono': {
    'light': {'hua.祿': 0xFF333333, 'hua.權': 0xFF555555, 'hua.科': 0xFF6B6B6B, 'hua.忌': 0xFF000000, 'layer.本命': 0xFF000000, 'layer.大限': 0xFF3D3D3D, 'layer.流年': 0xFF5E5E5E, 'layer.小限': 0xFF505050, 'layer.流月': 0xFF505050, 'layer.流日': 0xFF505050, 'layer.流時': 0xFF505050, 'label.大限': 0xFF333333, 'label.流年': 0xFF000000, 'label.小限': 0xFF444444, 'label.流月': 0xFF444444, 'label.流日': 0xFF444444, 'label.流時': 0xFF444444, 'onBadge': 0xFFFFFFFF},
    'dark': {'hua.祿': 0xFFCFCFCF, 'hua.權': 0xFFB5B5B5, 'hua.科': 0xFF9E9E9E, 'hua.忌': 0xFFFFFFFF, 'layer.本命': 0xFFFFFFFF, 'layer.大限': 0xFFCFCFCF, 'layer.流年': 0xFFA8A8A8, 'layer.小限': 0xFFBDBDBD, 'layer.流月': 0xFFBDBDBD, 'layer.流日': 0xFFBDBDBD, 'layer.流時': 0xFFBDBDBD, 'label.大限': 0xFFDDDDDD, 'label.流年': 0xFFFFFFFF, 'label.小限': 0xFFCCCCCC, 'label.流月': 0xFFCCCCCC, 'label.流日': 0xFFCCCCCC, 'label.流時': 0xFFCCCCCC, 'onBadge': 0xFF000000},
  },
};
