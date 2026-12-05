import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'tts_service.dart';
import 'ziwei.dart' as zw;

/// 紫微流日運勢日曆
class FortuneCalendarPage extends StatefulWidget {
  final zw.Chart chart;
  final Function(int lunarYear, int lunarMonth, int lunarDay, bool isLeap, [int? hourZhi])?
      onSelectDay;

  const FortuneCalendarPage({
    super.key,
    required this.chart,
    this.onSelectDay,
  });

  @override
  State<FortuneCalendarPage> createState() => _FortuneCalendarPageState();
}

class _DailyFortuneInfo {
  final int solarDay;
  final zw.LunarDate lunar;
  final zw.Period dayPeriod;
  final String natalPalaceName;
  final bool hasLu;
  final bool hasJi;
  final bool hasQuan;
  final bool hasKe;
  final String luStar;
  final String quanStar;
  final String keStar;
  final String jiStar;

  _DailyFortuneInfo({
    required this.solarDay,
    required this.lunar,
    required this.dayPeriod,
    required this.natalPalaceName,
    required this.hasLu,
    required this.hasJi,
    required this.hasQuan,
    required this.hasKe,
    required this.luStar,
    required this.quanStar,
    required this.keStar,
    required this.jiStar,
  });
}

class _FortuneCalendarPageState extends State<FortuneCalendarPage> {
  late int _displayYear;
  late int _displayMonth;
  int? _selectedSolarDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayYear = now.year;
    _displayMonth = now.month;
    _selectedSolarDay = now.day;
  }

  void _prevMonth() {
    setState(() {
      if (_displayMonth == 1) {
        _displayYear--;
        _displayMonth = 12;
      } else {
        _displayMonth--;
      }
      _selectedSolarDay = null;
    });
  }

  void _nextMonth() {
    setState(() {
      if (_displayMonth == 12) {
        _displayYear++;
        _displayMonth = 1;
      } else {
        _displayMonth++;
      }
      _selectedSolarDay = null;
    });
  }

  /// 計算當月各天的流日運勢
  List<_DailyFortuneInfo?> _buildMonthDays() {
    final daysInMonth = DateTime(_displayYear, _displayMonth + 1, 0).day;
    final firstWeekday = DateTime(_displayYear, _displayMonth, 1).weekday % 7; // 0=週日

    final list = List<_DailyFortuneInfo?>.filled(firstWeekday, null, growable: true);

    for (var day = 1; day <= daysInMonth; day++) {
      try {
        final lunar = zw.toLunar(_displayYear, _displayMonth, day);
        final (dayP, _) = zw.dayPeriod(
          widget.chart,
          lunar.year,
          lunar.month,
          lunar.day,
          leap: lunar.isLeap,
        );

        final mingIdx = dayP.mingIndex;
        final natalName = zw.pn(widget.chart.palaces[mingIdx].name);

        final sihua = dayP.sihuaMap;
        final lu = sihua['祿'] ?? '';
        final quan = sihua['權'] ?? '';
        final ke = sihua['科'] ?? '';
        final ji = sihua['忌'] ?? '';

        // 檢查流日命宮是否坐四化星
        final starsInMing = widget.chart.palaces[mingIdx].stars;
        final hasLu = starsInMing.contains(lu);
        final hasJi = starsInMing.contains(ji);
        final hasQuan = starsInMing.contains(quan);
        final hasKe = starsInMing.contains(ke);

        list.add(_DailyFortuneInfo(
          solarDay: day,
          lunar: lunar,
          dayPeriod: dayP,
          natalPalaceName: natalName,
          hasLu: hasLu,
          hasJi: hasJi,
          hasQuan: hasQuan,
          hasKe: hasKe,
          luStar: lu,
          quanStar: quan,
          keStar: ke,
          jiStar: ji,
        ));
      } catch (_) {
        list.add(null);
      }
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final days = _buildMonthDays();
    final selectedInfo = _selectedSolarDay != null
        ? days.firstWhere(
            (d) => d?.solarDay == _selectedSolarDay,
            orElse: () => null,
          )
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('流日運勢日曆'),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 月份切換列
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: dk(const Color(0xFFF6F3EE)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: _prevMonth,
                    tooltip: '上個月',
                  ),
                  Text(
                    '$_displayYear 年 $_displayMonth 月',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _nextMonth,
                    tooltip: '下個月',
                  ),
                ],
              ),
            ),

            // 星期抬頭
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: const ['日', '一', '二', '三', '四', '五', '六']
                    .map((w) => Expanded(
                          child: Center(
                            child: Text(
                              w,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: (w == '日' || w == '六')
                                    ? dk(Colors.redAccent)
                                    : dk(Colors.black87),
                              ),
                            ),
                          ),
                        ))
                    .toList(),
              ),
            ),

            // 日曆網格
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 0.95,
              ),
              itemCount: days.length,
              itemBuilder: (context, idx) {
                final d = days[idx];
                if (d == null) return const SizedBox();

                final isSelected = d.solarDay == _selectedSolarDay;

                return InkWell(
                  onTap: () {
                    setState(() {
                      _selectedSolarDay = d.solarDay;
                    });
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? dk(const Color(0xFFE8F5E9))
                          : d.hasLu
                              ? dk(const Color(0xFFF1F8E9))
                              : d.hasJi
                                  ? dk(const Color(0xFFFFF3E0))
                                  : dk(Colors.white),
                      border: Border.all(
                        color: isSelected
                            ? dk(const Color(0xFF2E7D32))
                            : dk(Colors.grey.shade300),
                        width: isSelected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${d.solarDay}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            // 四化小標籤
                            Row(
                              children: [
                                if (d.hasLu)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    margin: const EdgeInsets.only(left: 1),
                                    decoration: BoxDecoration(
                                      color: dk(const Color(0xFF2E7D32)),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                if (d.hasJi)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    margin: const EdgeInsets.only(left: 1),
                                    decoration: BoxDecoration(
                                      color: dk(const Color(0xFFC62828)),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        // 疊宮名稱
                        Text(
                          '疊${d.natalPalaceName}',
                          style: TextStyle(
                            fontSize: 9,
                            color: d.hasLu
                                ? dk(const Color(0xFF2E7D32))
                                : d.hasJi
                                    ? dk(const Color(0xFFD84315))
                                    : dk(const Color(0xFF666666)),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        // 農曆初幾
                        Text(
                          '${d.lunar.day}日',
                          style: TextStyle(fontSize: 8.5, color: dk(Colors.grey)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 12),

            // 當日運勢詳細面板
            if (selectedInfo != null) ...[
              Padding(
                padding: const EdgeInsets.all(12),
                child: _dailyDetailCard(selectedInfo),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dailyDetailCard(_DailyFortuneInfo d) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_today, size: 18, color: dk(const Color(0xFF2E7D32))),
                const SizedBox(width: 8),
                Text(
                  '$_displayYear-$_displayMonth-${d.solarDay} 運勢指南',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  d.dayPeriod.label,
                  style: TextStyle(fontSize: 12, color: dk(const Color(0xFF666666))),
                ),
                SpeakButton(
                  text: () => '$_displayMonth月${d.solarDay}日運勢。'
                      '流日命宮在${zw.zhiChars[d.dayPeriod.zhi]}宮，疊本命${d.natalPalaceName}。'
                      '今日四化：${d.luStar}化祿，${d.quanStar}化權，${d.keStar}化科，${d.jiStar}化忌。'
                      '流日命宮疊${d.natalPalaceName}：今日注意力與焦點易受本命${d.natalPalaceName}之事牽動。'
                      '化祿在${d.luStar}：今日有利於透過${d.luStar}之特質展開人脈與追求資源。'
                      '化忌在${d.jiStar}：今日需留意${d.jiStar}帶來的焦慮或溝通盲點，忌衝動下定論，穩健為上。',
                ),
              ],
            ),
            const Divider(height: 18),
            // 疊宮與命宮地支
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: dk(const Color(0xFFF1F8E9)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  const Text('流日命宮：', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Text(
                    '${zw.zhiChars[d.dayPeriod.zhi]}宮（疊本命【${d.natalPalaceName}】）',
                    style: TextStyle(color: dk(const Color(0xFF2E7D32)), fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 今日四化
            const Text('【今日流日四化】', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _sihuaPill('祿', d.luStar, dk(const Color(0xFF2E7D32)), '機遇財緣'),
                _sihuaPill('權', d.quanStar, dk(const Color(0xFF512DA8)), '掌控推進'),
                _sihuaPill('科', d.keStar, dk(const Color(0xFF1565C0)), '貴人聲譽'),
                _sihuaPill('忌', d.jiStar, dk(const Color(0xFFC62828)), '空缺慎思'),
              ],
            ),
            const SizedBox(height: 12),

            // 大耕老師今日指引
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: dk(const Color(0xFFFFFDE7)),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: dk(const Color(0xFFFFF59D))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tips_and_updates, size: 16, color: dk(const Color(0xFFF57F17))),
                      const SizedBox(width: 6),
                      const Text('大耕老師流日宜忌建議', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '・流日命宮疊【${d.natalPalaceName}】：今日注意力與焦點易受本命${d.natalPalaceName}之事牽動。\n'
                    '・化祿在【${d.luStar}】：今日有利於透過${d.luStar}之特質展開人脈與追求資源。\n'
                    '・化忌在【${d.jiStar}】：今日需留意${d.jiStar}帶來的焦慮或溝通盲點，忌衝動下定論，穩健為上。',
                    style: TextStyle(fontSize: 12, height: 1.45, color: dk(const Color(0xFF4A3B00))),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 十二時辰流時走勢
            ExpansionTile(
              initiallyExpanded: false,
              tilePadding: EdgeInsets.zero,
              title: Text('【今日十二時辰流時走勢】', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: dk(const Color(0xFF1565C0)))),
              subtitle: Text('點選時辰可檢視四化與一鍵切換流時盤', style: TextStyle(fontSize: 11, color: dk(Colors.grey))),
              children: [
                const SizedBox(height: 4),
                for (int hz = 0; hz < 12; hz++) ...[
                  _buildHourRow(d, hz),
                  Divider(height: 6, color: dk(const Color(0xFFEEEEEE))),
                ],
              ],
            ),

            const SizedBox(height: 14),

            // 套用按鈕
            if (widget.onSelectDay != null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    widget.onSelectDay!(
                      d.lunar.year,
                      d.lunar.month,
                      d.lunar.day,
                      d.lunar.isLeap,
                    );
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.touch_app),
                  label: const Text('切換主盤至此流日觀盤'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dk(const Color(0xFF2E7D32)),
                    foregroundColor: dk(Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHourRow(_DailyFortuneInfo d, int hz) {
    const hourRanges = [
      '23:00-01:00', '01:00-03:00', '03:00-05:00', '05:00-07:00',
      '07:00-09:00', '09:00-11:00', '11:00-13:00', '13:00-15:00',
      '15:00-17:00', '17:00-19:00', '19:00-21:00', '21:00-23:00',
    ];
    final hp = zw.hourPeriod(widget.chart, d.dayPeriod, hz);
    final hourMing = zw.pn(widget.chart.palaces[hp.mingIndex].name);
    final lu = hp.sihuaMap['祿'] ?? '';
    final ji = hp.sihuaMap['忌'] ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: dk(const Color(0xFF1565C0)).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text('${zw.zhiChars[hz]}時', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: dk(const Color(0xFF1565C0)))),
          ),
          const SizedBox(width: 6),
          Text(hourRanges[hz], style: TextStyle(fontSize: 10, color: dk(Colors.grey))),
          const SizedBox(width: 8),
          Text('疊【$hourMing】', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text('祿:$lu', style: TextStyle(fontSize: 10, color: dk(const Color(0xFF2E7D32)), fontWeight: FontWeight.bold)),
          const SizedBox(width: 6),
          Text('忌:$ji', style: TextStyle(fontSize: 10, color: dk(const Color(0xFFC62828)), fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          InkWell(
            onTap: () {
              if (widget.onSelectDay != null) {
                widget.onSelectDay!(
                  d.lunar.year,
                  d.lunar.month,
                  d.lunar.day,
                  d.lunar.isLeap,
                  hz,
                );
                Navigator.of(context).pop();
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                border: Border.all(color: dk(const Color(0xFF2E7D32))),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text('切換時盤', style: TextStyle(fontSize: 10, color: dk(const Color(0xFF2E7D32)))),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sihuaPill(String hua, String star, Color color, String hint) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(hua, style: TextStyle(color: dk(Colors.white), fontSize: 10, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 4),
          Text(star, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(width: 4),
          Text('($hint)', style: TextStyle(color: dk(Colors.grey.shade700), fontSize: 10)),
        ],
      ),
    );
  }
}
