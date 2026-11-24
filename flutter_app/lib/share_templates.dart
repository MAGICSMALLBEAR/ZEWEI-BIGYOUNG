import 'package:material_ui/material_ui.dart';
import 'ziwei.dart' as zw;

/// 精美分享版型組件
class ShareCardTemplate extends StatelessWidget {
  final zw.Chart chart;
  final String templateType; // 'classic', 'modern_card', 'four_palaces'
  final bool privacyMode;
  final String? customNote;

  /// 使用者的宮位筆記（宮名 → 文字）；現代卡片放命宮那則，四宮長圖逐宮附上
  final Map<String, String> palaceNotes;

  const ShareCardTemplate({
    super.key,
    required this.chart,
    required this.templateType,
    this.privacyMode = false,
    this.customNote,
    this.palaceNotes = const {},
  });

  static Widget _noteBox(String title, String text) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0x22E5C07B),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x66E5C07B)),
        ),
        child: Text('📝 $title：$text',
            style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFFEDE3CF))),
      );

  @override
  Widget build(BuildContext context) {
    switch (templateType) {
      case 'four_palaces':
      case 'four':
        return _buildFourPalacesScroll(context);
      case 'ink':
        return _buildInkWash(context);
      case 'starry':
        return _buildDarkStarry(context);
      case 'royal':
        return _buildRoyalGold(context);
      case 'bamboo':
        return _buildBambooGreen(context);
      case 'obsidian':
        return _buildCinnabarObsidian(context);
      case 'modern_card':
      case 'elegance':
      default:
        return _buildModernCard(context);
    }
  }

  /// 現代極簡卡片版型（小紅書 / IG 社群風格，黃金比例 4:5）
  Widget _buildModernCard(BuildContext context) {
    final mingPalace = chart.palaces[chart.mingIndex];
    final shenPalace = chart.palaces[chart.shenIndex];
    final mainStars = mingPalace.stars.where((s) => zw.mainStars.contains(s)).toList();

    return Container(
      width: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2C2A29), Color(0xFF1E1C1B)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 18, offset: Offset(0, 8)),
        ],
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 頂部雅緻標題
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '紫微斗數・命格詳批',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                      color: Color(0xFFE5C07B),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '三師論命精華・古法今用',
                    style: TextStyle(fontSize: 10, color: Color(0xFFAAAAAA)),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFD4AF37)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  chart.bureau,
                  style: const TextStyle(fontSize: 11, color: Color(0xFFE5C07B), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF444444), height: 1),
          const SizedBox(height: 16),

          // 命主基本資訊區
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF242220),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        privacyMode ? '命主：某君（隱私遮罩）' : '命主：${chart.gender}命',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        privacyMode
                          ? '生辰：****-**-**  ${chart.birthTime}'
                          : '西曆：${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} ${chart.birthTime}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFFBBBBBB)),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '農曆 ${chart.yearGz}年',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFE5C07B)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '命宮【${zw.zhiChars[chart.mingIndex]}】・身宮【${zw.zhiChars[chart.shenIndex]}】',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF888888)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 核心命宮主星
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1918),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF554422)),
            ),
            child: Column(
              children: [
                const Text('【 命宮主星格局 】', style: TextStyle(fontSize: 12, color: Color(0xFFE5C07B))),
                const SizedBox(height: 8),
                Text(
                  mainStars.isEmpty ? '空宮借對宮星曜' : mainStars.join('  '),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '身宮坐【${zw.pn(shenPalace.name)}】：後半生重在${zw.pn(shenPalace.name)}之修為與追求',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFAAAAAA)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 生年四化速覽
          const Text('【 生年四化分布 】', style: TextStyle(fontSize: 11, color: Color(0xFFE5C07B), fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _sihuaBadge('祿', chart.sihuaMap['祿'] ?? '', const Color(0xFF2E7D32)),
              _sihuaBadge('權', chart.sihuaMap['權'] ?? '', const Color(0xFF512DA8)),
              _sihuaBadge('科', chart.sihuaMap['科'] ?? '', const Color(0xFF1565C0)),
              _sihuaBadge('忌', chart.sihuaMap['忌'] ?? '', const Color(0xFFC62828)),
            ],
          ),
          const SizedBox(height: 16),

          // 名師指引箴言
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2825),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF4A3E2A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome, size: 14, color: Color(0xFFE5C07B)),
                    SizedBox(width: 6),
                    Text('大耕老師心法點評', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFE5C07B))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  customNote ?? '命盤如地圖，化忌是此生的修煉功課與功力聚集之處；明瞭天賦格局，借力使力，順勢而為便是好命。',
                  style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFFD0D0D0)),
                ),
              ],
            ),
          ),
          if ((palaceNotes['命宮'] ?? '').isNotEmpty) _noteBox('我的命宮筆記', palaceNotes['命宮']!),
          const SizedBox(height: 18),

          // 底部印章與標註
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('紫微斗數研習專用', style: TextStyle(fontSize: 9, color: Color(0xFF777777))),
              Text('大耕紫微・精準排盤', style: TextStyle(fontSize: 9, color: Color(0xFFE5C07B))),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _sihuaBadge(String hua, String star, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          Text(hua, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(star.isEmpty ? '—' : star, style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ],
      ),
    );
  }

  /// 四宮剖析長圖版型（命宮、官祿、財帛、遷移三方四正）
  Widget _buildFourPalacesScroll(BuildContext context) {
    final targetIndices = [
      chart.mingIndex,
      (chart.mingIndex + 4) % 12, // 官祿
      (chart.mingIndex + 8) % 12, // 財帛
      (chart.mingIndex + 6) % 12, // 遷移
    ];

    return Container(
      width: 380,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF8D6E63), width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '三方四正・核心格局詳析',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFFFCC80)),
              ),
              Text(
                privacyMode ? '某君' : '${chart.gender}命',
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Color(0xFF444444)),
          const SizedBox(height: 8),

          for (final idx in targetIndices) ...[
            _palaceSection(chart.palaces[idx]),
            const SizedBox(height: 10),
          ],

          const SizedBox(height: 6),
          const Align(
            alignment: Alignment.centerRight,
            child: Text('大耕老師紫微體系分析', style: TextStyle(fontSize: 9, color: Color(0xFF888888))),
          ),
        ],
      ),
    );
  }

  Widget _palaceSection(zw.Palace palace) {
    final mainStars = palace.stars.where((s) => zw.mainStars.contains(s)).toList();
    final auxStars = palace.stars.where((s) => !zw.mainStars.contains(s)).toList();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF282830),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '【${zw.pn(palace.name)}】（${zw.zhiChars[palace.index]}）',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFFFE082)),
              ),
              const Spacer(),
              Text(
                palace.decade != null ? '${palace.decade![0]}-${palace.decade![1]}歲' : '',
                style: const TextStyle(fontSize: 10, color: Colors.white38),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            mainStars.isEmpty ? '主星：空宮' : '主星：${mainStars.join('、')}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          if (auxStars.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '輔星：${auxStars.join(' ')}',
              style: const TextStyle(fontSize: 10, color: Color(0xFFBBBBBB)),
            ),
          ],
          if ((palaceNotes[palace.name] ?? '').isNotEmpty) _noteBox('我的筆記', palaceNotes[palace.name]!),
        ],
      ),
    );
  }

  /// 1. 古典水墨風海報（太極墨韻、宣紙水墨、朱砂印記）
  Widget _buildInkWash(BuildContext context) {
    final mingPalace = chart.palaces[chart.mingIndex];
    final shenPalace = chart.palaces[chart.shenIndex];
    final mainStars = mingPalace.stars.where((s) => zw.mainStars.contains(s)).toList();

    return Container(
      width: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F1E8),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 18, offset: Offset(0, 8)),
        ],
        border: Border.all(color: const Color(0xFF2C2724), width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '紫微斗數・命格玄覽',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: Color(0xFF1B1917),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '古籍今用・太極墨韻',
                      style: TextStyle(fontSize: 10, color: Color(0xFF6B635B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFA8322D),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '大耕審定',
                  style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF8C8275), height: 1),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEAE3D2),
              borderRadius: BorderRadius.circular(8),
              border: const Border(left: BorderSide(color: Color(0xFFA8322D), width: 3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        privacyMode ? '命主：某君（隱私模式）' : '命主：${chart.gender}命',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1B1917)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        privacyMode
                          ? '生辰：****-**-**  ${chart.birthTime}'
                          : '西曆：${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} ${chart.birthTime}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF4A423A)),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '農曆 ${chart.yearGz}年',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFA8322D), fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '命宮【${zw.zhiChars[chart.mingIndex]}】・身宮【${zw.zhiChars[chart.shenIndex]}】',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF6B635B)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFE2DAD0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF8C8275)),
            ),
            child: Column(
              children: [
                const Text('【 命宮主星格局 】', style: TextStyle(fontSize: 12, color: Color(0xFFA8322D), fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  mainStars.isEmpty ? '空宮借對宮星曜' : mainStars.join('  '),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Color(0xFF1B1917),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '身宮坐【${zw.pn(shenPalace.name)}】：後半生修持重心與立足點',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF59524C)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text('【 生年四化分布 】', style: TextStyle(fontSize: 11, color: Color(0xFF1B1917), fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _sihuaBadge('祿', chart.sihuaMap['祿'] ?? '', const Color(0xFF2E5A36)),
              _sihuaBadge('權', chart.sihuaMap['權'] ?? '', const Color(0xFF4A385F)),
              _sihuaBadge('科', chart.sihuaMap['科'] ?? '', const Color(0xFF28486B)),
              _sihuaBadge('忌', chart.sihuaMap['忌'] ?? '', const Color(0xFFA8322D)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEAE3D2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF8C8275)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.brush, size: 14, color: Color(0xFFA8322D)),
                    SizedBox(width: 6),
                    Text('大師解厄心法', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFA8322D))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  customNote ?? '命非定數，知命而後掌運。以星為體、以化為用；順天應時、趨吉避凶。',
                  style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF1B1917)),
                ),
              ],
            ),
          ),
          if ((palaceNotes['命宮'] ?? '').isNotEmpty) _noteBox('我的命宮筆記', palaceNotes['命宮']!),
          const SizedBox(height: 18),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('紫微斗數研習專用', style: TextStyle(fontSize: 9, color: Color(0xFF8C8275))),
              Text('大耕紫微・古籍研習專用', style: TextStyle(fontSize: 9, color: Color(0xFFA8322D))),
            ],
          ),
        ],
      ),
    );
  }

  /// 2. 深色科技星空風海報（深邃星河、天青霓虹、全息座標）
  Widget _buildDarkStarry(BuildContext context) {
    final mingPalace = chart.palaces[chart.mingIndex];
    final shenPalace = chart.palaces[chart.shenIndex];
    final mainStars = mingPalace.stars.where((s) => zw.mainStars.contains(s)).toList();

    return Container(
      width: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF090D18),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x6600E5FF), blurRadius: 18, offset: Offset(0, 8)),
        ],
        border: Border.all(color: const Color(0xFF00E5FF), width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '紫微星河・宇宙全息命圖',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: Color(0xFF00E5FF),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'COSMIC ZIWEI MATRIX SYSTEM',
                      style: TextStyle(fontSize: 10, color: Color(0xFF7C4DFF), letterSpacing: 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF00E5FF)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  chart.bureau,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF00E5FF), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF3D5AFE), height: 1),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF121B2D),
              borderRadius: BorderRadius.circular(8),
              border: const Border(left: BorderSide(color: Color(0xFF00E5FF), width: 3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        privacyMode ? '天體座標：某君（隱私模式）' : '命主特質：${chart.gender}命',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        privacyMode
                          ? '時空定位：****-**-**  ${chart.birthTime}'
                          : '時空坐標：${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} ${chart.birthTime}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF80D8FF)),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '農曆 ${chart.yearGz}年',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF00E5FF)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '命宮【${zw.zhiChars[chart.mingIndex]}】・身宮【${zw.zhiChars[chart.shenIndex]}】',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF7C4DFF)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF131F3D),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF3D5AFE)),
            ),
            child: Column(
              children: [
                const Text('【 核心能量星譜 】', style: TextStyle(fontSize: 12, color: Color(0xFF00E5FF))),
                const SizedBox(height: 8),
                Text(
                  mainStars.isEmpty ? '空宮借對宮星曜' : mainStars.join('  '),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '身宮落點【${zw.pn(shenPalace.name)}】：後天能量聚合與軌道調校',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFB0BEC5)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text('【 四化能量躍遷 】', style: TextStyle(fontSize: 11, color: Color(0xFF00E5FF), fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _sihuaBadge('祿', chart.sihuaMap['祿'] ?? '', const Color(0xFF00E676)),
              _sihuaBadge('權', chart.sihuaMap['權'] ?? '', const Color(0xFFB388FF)),
              _sihuaBadge('科', chart.sihuaMap['科'] ?? '', const Color(0xFF40C4FF)),
              _sihuaBadge('忌', chart.sihuaMap['忌'] ?? '', const Color(0xFFFF5252)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F182E),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF3D5AFE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.radar, size: 14, color: Color(0xFF00E5FF)),
                    SizedBox(width: 6),
                    Text('立體引動與能量破局', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF00E5FF))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  customNote ?? '全息天體映射，化忌為凝聚奇點；調和四正，順應星軌躍遷。',
                  style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFFE0F7FA)),
                ),
              ],
            ),
          ),
          if ((palaceNotes['命宮'] ?? '').isNotEmpty) _noteBox('我的命宮筆記', palaceNotes['命宮']!),
          const SizedBox(height: 18),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('紫微斗數研習專用', style: TextStyle(fontSize: 9, color: Color(0xFF7C4DFF))),
              Text('大耕紫微・全息天體矩陣分析', style: TextStyle(fontSize: 9, color: Color(0xFF00E5FF))),
            ],
          ),
        ],
      ),
    );
  }

  /// 3. 紫微帝闕金版海報（皇家紫金、天子帝座、尊榮金闕）
  Widget _buildRoyalGold(BuildContext context) {
    final mingPalace = chart.palaces[chart.mingIndex];
    final shenPalace = chart.palaces[chart.shenIndex];
    final mainStars = mingPalace.stars.where((s) => zw.mainStars.contains(s)).toList();

    return Container(
      width: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF180B26),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x66FFD700), blurRadius: 18, offset: Offset(0, 8)),
        ],
        border: Border.all(color: const Color(0xFFFFD700), width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '紫微帝闕・至尊命圖',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: Color(0xFFFFD700),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'IMPERIAL PALACE ZIWEI DOUSHU',
                      style: TextStyle(fontSize: 10, color: Color(0xFFE1BEE7)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFFFD700)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  chart.bureau,
                  style: const TextStyle(fontSize: 11, color: Color(0xFFFFD700), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFFB8860B), height: 1),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF2F1548),
              borderRadius: BorderRadius.circular(8),
              border: const Border(left: BorderSide(color: Color(0xFFFFD700), width: 3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        privacyMode ? '天命御碟：某君（隱私模式）' : '天命帝造：${chart.gender}命',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        privacyMode
                          ? '御制生辰：****-**-**  ${chart.birthTime}'
                          : '御制生辰：${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} ${chart.birthTime}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFFFFD54F)),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '農曆 ${chart.yearGz}年',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFFFD700)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '命宮【${zw.zhiChars[chart.mingIndex]}】・身宮【${zw.zhiChars[chart.shenIndex]}】',
                      style: const TextStyle(fontSize: 10, color: Color(0xFFE1BEE7)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF381855),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFFD700)),
            ),
            child: Column(
              children: [
                const Text('【 命宮紫微帝闕格局 】', style: TextStyle(fontSize: 12, color: Color(0xFFFFD700))),
                const SizedBox(height: 8),
                Text(
                  mainStars.isEmpty ? '空宮借對宮星曜' : mainStars.join('  '),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Color(0xFFFFD700),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '身宮輔座【${zw.pn(shenPalace.name)}】：立業展布之基石',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFE1BEE7)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text('【 皇家金榜生年四化 】', style: TextStyle(fontSize: 11, color: Color(0xFFFFD700), fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _sihuaBadge('祿', chart.sihuaMap['祿'] ?? '', const Color(0xFFFFD700)),
              _sihuaBadge('權', chart.sihuaMap['權'] ?? '', const Color(0xFFE040FB)),
              _sihuaBadge('科', chart.sihuaMap['科'] ?? '', const Color(0xFF40C4FF)),
              _sihuaBadge('忌', chart.sihuaMap['忌'] ?? '', const Color(0xFFFF5252)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF28113C),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFFD700)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.workspace_premium, size: 14, color: Color(0xFFFFD700)),
                    SizedBox(width: 6),
                    Text('帝王之學立業箴言', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFFFD700))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  customNote ?? '順天應時，執紫微以御萬星。見吉昇華，化煞為權，成就非凡氣象。',
                  style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFFFFF9C4)),
                ),
              ],
            ),
          ),
          if ((palaceNotes['命宮'] ?? '').isNotEmpty) _noteBox('我的命宮筆記', palaceNotes['命宮']!),
          const SizedBox(height: 18),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('紫微斗數研習典藏', style: TextStyle(fontSize: 9, color: Color(0xFFE1BEE7))),
              Text('大耕紫微・帝王命理研習典藏', style: TextStyle(fontSize: 9, color: Color(0xFFFFD700))),
            ],
          ),
        ],
      ),
    );
  }

  /// 4. 青竹幽蘭淡雅風海報（淡雅水玉綠、竹墨風骨、文人身心和合）
  Widget _buildBambooGreen(BuildContext context) {
    final mingPalace = chart.palaces[chart.mingIndex];
    final shenPalace = chart.palaces[chart.shenIndex];
    final mainStars = mingPalace.stars.where((s) => zw.mainStars.contains(s)).toList();

    return Container(
      width: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F6F2),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 18, offset: Offset(0, 8)),
        ],
        border: Border.all(color: const Color(0xFF2D5A3F), width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '青竹幽蘭・身心安和圖',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: Color(0xFF1E3F20),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'BAMBOO & ORCHID HARMONY',
                      style: TextStyle(fontSize: 10, color: Color(0xFF4CAF50)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF2D5A3F)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  chart.bureau,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF2D5A3F), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF81C784), height: 1),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE4EDE6),
              borderRadius: BorderRadius.circular(8),
              border: const Border(left: BorderSide(color: Color(0xFF2D5A3F), width: 3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        privacyMode ? '命主：某君（隱私模式）' : '命主心性：${chart.gender}命',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E3F20)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        privacyMode
                          ? '生辰：****-**-**  ${chart.birthTime}'
                          : '生辰：${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} ${chart.birthTime}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF388E3C)),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '農曆 ${chart.yearGz}年',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF2D5A3F)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '命宮【${zw.zhiChars[chart.mingIndex]}】・身宮【${zw.zhiChars[chart.shenIndex]}】',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF4CAF50)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFDCE7DF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF2D5A3F)),
            ),
            child: Column(
              children: [
                const Text('【 命身心性本質 】', style: TextStyle(fontSize: 12, color: Color(0xFF1E3F20))),
                const SizedBox(height: 8),
                Text(
                  mainStars.isEmpty ? '空宮借對宮星曜' : mainStars.join('  '),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Color(0xFF1E3F20),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '身宮歸處【${zw.pn(shenPalace.name)}】：修己安人與精神寧和之境',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF4A5D4E)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text('【 和合格局四化 】', style: TextStyle(fontSize: 11, color: Color(0xFF1E3F20), fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _sihuaBadge('祿', chart.sihuaMap['祿'] ?? '', const Color(0xFF2E7D32)),
              _sihuaBadge('權', chart.sihuaMap['權'] ?? '', const Color(0xFF388E3C)),
              _sihuaBadge('科', chart.sihuaMap['科'] ?? '', const Color(0xFF1976D2)),
              _sihuaBadge('忌', chart.sihuaMap['忌'] ?? '', const Color(0xFFC62828)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE4EDE6),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF2D5A3F)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.eco, size: 14, color: Color(0xFF2D5A3F)),
                    SizedBox(width: 6),
                    Text('恬淡安身養生手記', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1E3F20))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  customNote ?? '非淡泊無以明志，非寧靜無以致遠。順性調和，心神安泰，自得天地福祿。',
                  style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF1E3F20)),
                ),
              ],
            ),
          ),
          if ((palaceNotes['命宮'] ?? '').isNotEmpty) _noteBox('我的命宮筆記', palaceNotes['命宮']!),
          const SizedBox(height: 18),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('紫微斗數研習專用', style: TextStyle(fontSize: 9, color: Color(0xFF81C784))),
              Text('大耕紫微・文人身心和合研習', style: TextStyle(fontSize: 9, color: Color(0xFF2D5A3F))),
            ],
          ),
        ],
      ),
    );
  }

  /// 5. 硃砂曜石暗黑風海報（曜石黑底、烈焰硃砂、逆風破局）
  Widget _buildCinnabarObsidian(BuildContext context) {
    final mingPalace = chart.palaces[chart.mingIndex];
    final shenPalace = chart.palaces[chart.shenIndex];
    final mainStars = mingPalace.stars.where((s) => zw.mainStars.contains(s)).toList();

    return Container(
      width: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF111113),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x66FF1744), blurRadius: 18, offset: Offset(0, 8)),
        ],
        border: Border.all(color: const Color(0xFFD32F2F), width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '曜石硃砂・破局轉運策',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: Color(0xFFFF1744),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'CINNABAR OBSIDIAN BREAKTHROUGH',
                      style: TextStyle(fontSize: 10, color: Color(0xFFFF8A80)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFFF1744)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  chart.bureau,
                  style: const TextStyle(fontSize: 11, color: Color(0xFFFF1744), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFFD32F2F), height: 1),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF202026),
              borderRadius: BorderRadius.circular(8),
              border: const Border(left: BorderSide(color: Color(0xFFFF1744), width: 3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        privacyMode ? '破局命格：某君（隱私模式）' : '戰略命造：${chart.gender}命',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        privacyMode
                          ? '出生時刻：****-**-**  ${chart.birthTime}'
                          : '生辰出處：${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} ${chart.birthTime}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFFE0E0E0)),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '農曆 ${chart.yearGz}年',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFFF5252)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '命宮【${zw.zhiChars[chart.mingIndex]}】・身宮【${zw.zhiChars[chart.shenIndex]}】',
                      style: const TextStyle(fontSize: 10, color: Color(0xFFFF8A80)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF25252D),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFF1744)),
            ),
            child: Column(
              children: [
                const Text('【 破局開創星曜 】', style: TextStyle(fontSize: 12, color: Color(0xFFFF1744))),
                const SizedBox(height: 8),
                Text(
                  mainStars.isEmpty ? '空宮借對宮星曜' : mainStars.join('  '),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '身宮淬煉【${zw.pn(shenPalace.name)}】：突破瓶頸與逆風展翼',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFCFD8DC)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text('【 硃砂生年四化 】', style: TextStyle(fontSize: 11, color: Color(0xFFFF1744), fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _sihuaBadge('祿', chart.sihuaMap['祿'] ?? '', const Color(0xFF00E676)),
              _sihuaBadge('權', chart.sihuaMap['權'] ?? '', const Color(0xFF7C4DFF)),
              _sihuaBadge('科', chart.sihuaMap['科'] ?? '', const Color(0xFF00B0FF)),
              _sihuaBadge('忌', chart.sihuaMap['忌'] ?? '', const Color(0xFFD50000)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF202026),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFF1744)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.bolt, size: 14, color: Color(0xFFFF1744)),
                    SizedBox(width: 6),
                    Text('逆境逆轉勝破局策', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFFF1744))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  customNote ?? '忌非終點乃功力蓄積之所！化煞為刃，逆風展翼，破繭方能重生成蝶。',
                  style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFFFFEBEE)),
                ),
              ],
            ),
          ),
          if ((palaceNotes['命宮'] ?? '').isNotEmpty) _noteBox('我的命宮筆記', palaceNotes['命宮']!),
          const SizedBox(height: 18),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('紫微斗數研習專用', style: TextStyle(fontSize: 9, color: Color(0xFFFF8A80))),
              Text('大耕紫微・逆勢開拓實戰戰略', style: TextStyle(fontSize: 9, color: Color(0xFFFF5252))),
            ],
          ),
        ],
      ),
    );
  }
}
