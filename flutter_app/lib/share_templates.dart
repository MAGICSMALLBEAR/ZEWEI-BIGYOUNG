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
        return _buildFourPalacesScroll(context);
      case 'modern_card':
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
}
