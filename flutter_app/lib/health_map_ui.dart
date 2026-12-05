import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'ziwei.dart' as zw;

/// 簡少年全息身心健康對照模組（依據《紫微木木》Ch9 宮位人體對照）
class HealthMapPage extends StatelessWidget {
  final zw.Chart chart;

  const HealthMapPage({super.key, required this.chart});

  static const Map<int, Map<String, dynamic>> bodyMapping = {
    0: {
      'part': '生殖泌尿・內分泌',
      'organs': '腎臟、膀胱、生殖系統、骨髓、耳部聽力',
      'element': '水（坎水）',
      'advice': '作息切忌日夜顛倒，多補充水分，避免久坐憋尿；保養腰腎與內分泌平衡。',
    },
    1: {
      'part': '右足・肝膽筋絡',
      'organs': '肝臟排毒、右下肢腳踝、關節、神經傳導',
      'element': '土木（艮土）',
      'advice': '少熬夜與生冷飲食，適度拉筋舒展腿部經絡，保持肝膽代謝順暢。',
    },
    2: {
      'part': '右膝大腿・關節筋骨',
      'organs': '右側膝關節、大腿筋膜、膽經、毛髮指甲',
      'element': '木（甲木）',
      'advice': '避免劇烈運動造成膝關節扭傷磨損，多注意保暖，避免吹風受寒。',
    },
    3: {
      'part': '右下腹・大腸盲腸',
      'organs': '腹部右側、盲腸、迴腸、自律神經系統',
      'element': '木（乙木）',
      'advice': '三餐定時定量，少吃油炸辛辣，放鬆神經以防神經性腸胃不適。',
    },
    4: {
      'part': '右胸・右肺呼吸系統',
      'organs': '右肺葉、右側肋骨、支氣管、皮膚黏膜',
      'element': '土（戊土）',
      'advice': '注意空污防護與換季過敏，多做深呼吸擴胸運動，保持呼吸道濕潤。',
    },
    5: {
      'part': '頭面咽喉・右上肢',
      'organs': '牙齒、咽喉扁桃腺、心血管循環、右上臂肩頸',
      'element': '火（丙火）',
      'advice': '避免長時間低頭使用手機導致肩頸僵硬，定期口腔健康檢查，少吃燥熱上火食物。',
    },
    6: {
      'part': '頭頂大腦・心臟中樞',
      'organs': '大腦皮層、百會穴、心臟血液循環、眼睛視力',
      'element': '火（丁火）',
      'advice': '避免過度用眼與思慮過多，睡前遠離螢幕；血壓與心血管需定期監測。',
    },
    7: {
      'part': '左肩頸・脾胃消化',
      'organs': '左肩臂、頸椎、脊椎、脾胃中焦吸收',
      'element': '土（己土）',
      'advice': '注意坐姿與背包重量平衡，脾胃喜溫厭寒，冰品冷飲宜適度節制。',
    },
    8: {
      'part': '左胸心肺・骨骼大腸',
      'organs': '左肺葉、心臟、氣管、大腸下段、骨質密度',
      'element': '金（庚金）',
      'advice': '維持適度有氧運動增強心肺功能，適度曬太陽補充鈣質與維他命D。',
    },
    9: {
      'part': '左下腹・胃腸骨盆',
      'organs': '左側腹部、胃部消化、降結腸、骨盆腔',
      'element': '金（辛金）',
      'advice': '放慢進食速度細嚼慢嚥，避免胃酸逆流；定期注意下腹骨盆健康。',
    },
    10: {
      'part': '腰椎下腹・泌尿排泄',
      'organs': '腰部肌肉腰椎、下腹腔、輸尿管、生殖機能',
      'element': '土（戊土）',
      'advice': '避免搬提重物時姿勢不良扭傷腰部，保持良好作息保護泌尿系統。',
    },
    11: {
      'part': '左足・肛門血液循環',
      'organs': '左下肢、足部、肛門直腸、淋巴液循環',
      'element': '水（壬水）',
      'advice': '睡前溫水泡腳促進末梢血液循環，高纖飲食預防排泄不適。',
    },
  };

  @override
  Widget build(BuildContext context) {
    // 找出化忌落宮
    final jiStar = chart.sihuaMap['忌'] ?? '';
    int? jiPalaceIdx;
    for (int i = 0; i < 12; i++) {
      if (chart.palaces[i].stars.contains(jiStar)) {
        jiPalaceIdx = i;
        break;
      }
    }

    // 找出疾厄宮
    final healthPalaceIdx = (chart.mingIndex + 7) % 12;
    final healthPalace = chart.palaces[healthPalaceIdx];

    return Scaffold(
      appBar: AppBar(
        title: const Text('簡少年全息身心健康對照'),
        backgroundColor: dk(const Color(0xFF1B5E20)),
        foregroundColor: dk(Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 免責聲明
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dk(const Color(0xFFFFF8E1)),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: dk(const Color(0xFFFFE082))),
            ),
            child: Row(
              children: [
                Icon(Icons.health_and_safety, color: dk(const Color(0xFFF57F17)), size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '【健康提醒】本分析依據簡少年《紫微木木》Ch9「人體全息宮位學說」整理，作為命理養生與生活習慣之溫馨提醒，非醫療診斷。若有不適請諮詢專業醫師。',
                    style: TextStyle(fontSize: 11, height: 1.4, color: dk(const Color(0xFF5D4037))),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 核心焦點卡片：生年化忌臟腑
          if (jiPalaceIdx != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: dk(const Color(0xFFFFEBEE)),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: dk(const Color(0xFFEF9A9A)), width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: dk(const Color(0xFFC62828)), borderRadius: BorderRadius.circular(4)),
                        child: Text('生年化忌重點臟腑', style: TextStyle(fontSize: 11, color: dk(Colors.white), fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                      Text('落【${zw.zhiChars[jiPalaceIdx]}宮・${zw.pn(chart.palaces[jiPalaceIdx].name)}】', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: dk(const Color(0xFFB71C1C)))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '對應身體部位：${bodyMapping[jiPalaceIdx]?['part']}（${bodyMapping[jiPalaceIdx]?['organs']}）',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: dk(const Color(0xFF880E4F))),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '化忌星曜：【$jiStar 化忌】\n養生心法：${bodyMapping[jiPalaceIdx]?['advice']}',
                    style: TextStyle(fontSize: 12, height: 1.4, color: dk(const Color(0xFF4A148C))),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 疾厄宮狀態
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dk(const Color(0xFFE8F5E9)),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: dk(const Color(0xFFA5D6A7))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.favorite, size: 18, color: dk(const Color(0xFF2E7D32))),
                    const SizedBox(width: 6),
                    Text('本命疾厄宮（${zw.zhiChars[healthPalaceIdx]}宮）狀態', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: dk(const Color(0xFF1B5E20)))),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '主星：${healthPalace.stars.where((s) => zw.mainStars.contains(s)).isEmpty ? '空宮（借對宮父母宮星曜）' : healthPalace.stars.where((s) => zw.mainStars.contains(s)).join('、')}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  '其他星曜：${healthPalace.stars.where((s) => !zw.mainStars.contains(s)).join('、')}',
                  style: TextStyle(fontSize: 11, color: dk(const Color(0xFF555555))),
                ),
                const SizedBox(height: 4),
                Text(
                  healthPalace.stars.contains('擎羊') || healthPalace.stars.contains('天刑')
                      ? '⚠️ 疾厄宮見擎羊或天刑：肢體容易有劃傷或手術之象，平時建議定期洗牙或規律捐血以善應血光。'
                      : '疾厄宮氣場平穩，順應四時節氣調養即可。',
                  style: TextStyle(fontSize: 11.5, color: dk(const Color(0xFF2E7D32))),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 十二宮人體全息部位列表
          const Text('【十二宮全息部位完整對照表】', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),

          for (int z = 0; z < 12; z++) ...[
            _buildZhiCard(z, z == jiPalaceIdx, z == healthPalaceIdx),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildZhiCard(int zhi, bool isJi, bool isHealth) {
    final info = bodyMapping[zhi]!;
    final palace = chart.palaces[zhi];
    final shaStars = palace.stars.where((s) => ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '天刑'].contains(s)).toList();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isJi
            ? dk(const Color(0xFFFFF0F2))
            : isHealth
                ? dk(const Color(0xFFF1F8E9))
                : dk(const Color(0xFFFAFAFA)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isJi
              ? dk(Colors.red.shade400)
              : isHealth
                  ? dk(Colors.green.shade400)
                  : dk(const Color(0xFFE0E0E0)),
          width: isJi || isHealth ? 1.5 : 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '【${zw.zhiChars[zhi]}宮・${zw.pn(palace.name)}】',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isJi ? dk(Colors.red.shade900) : dk(const Color(0xFF333333)),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                info['part'] as String,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: dk(const Color(0xFF1565C0))),
              ),
              const Spacer(),
              if (isJi)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: dk(Colors.red.shade700), borderRadius: BorderRadius.circular(4)),
                  child: Text('生年化忌', style: TextStyle(color: dk(Colors.white), fontSize: 10, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '臟腑經絡：${info['organs']}',
            style: TextStyle(fontSize: 11.5, color: dk(const Color(0xFF555555))),
          ),
          if (shaStars.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '煞星落入：${shaStars.join('、')}（注意發炎或外傷）',
              style: TextStyle(fontSize: 11, color: dk(const Color(0xFFC2185B)), fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 2),
          Text(
            '保養指引：${info['advice']}',
            style: TextStyle(fontSize: 11, color: dk(const Color(0xFF757575))),
          ),
        ],
      ),
    );
  }
}
