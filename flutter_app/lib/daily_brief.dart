/// 每日流日提醒：把某一天的流日盤濃縮成一則通知（標題＋內文）。
///
/// 內容與擇日共用同一套評分（zeri.dart）：
///   - 流日命宮落在本命哪一宮
///   - 流日四化各自落在本命哪一宮
///   - 九種事項的流日分數：≥ 2 列為「宜」（最多三項，分數高者先），≤ −2 列為「忌」
///   - 整體吉凶：九項分數加總，用擇日同一套分級（大吉／吉／平／凶）
/// 通知、桌面小工具、PWA 今日卡片與 .ics 行事曆都用這裡的文字，App 與 PWA 對跑。
library;

import 'zeri.dart' as zr;
import 'ziwei.dart' as zw;

/// 顯示用宮名，一律帶「宮」字（財帛 → 財帛宮）
String palaceWord(String name) {
  final n = zw.pn(name);
  return n.endsWith('宮') ? n : '$n宮';
}

const List<String> weekdayNames = ['一', '二', '三', '四', '五', '六', '日'];

class DailyHua {
  const DailyHua(this.hua, this.star, this.palace);
  final String hua; // 祿權科忌
  final String star;

  /// 星曜所在的本命宮名（顯示名稱）；盤上沒有這顆星時為空字串
  final String palace;
}

class DailyBrief {
  DailyBrief({
    required this.y,
    required this.m,
    required this.d,
    required this.lunar,
    required this.dayGz,
    required this.mingPalace,
    required this.hua,
    required this.score,
    required this.yi,
    required this.ji,
  });

  final int y, m, d;
  final zw.LunarDate lunar;
  final String dayGz; // 流日干支
  final String mingPalace; // 流日命宮所疊的本命宮（顯示名稱）
  final List<DailyHua> hua;
  final int score;
  final List<String> yi, ji;

  String get dateKey =>
      '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  String get weekday => weekdayNames[DateTime.utc(y, m, d).weekday - 1];
  String get grade => zr.zeriGrade(score);
  String get lunarText =>
      '農曆${lunar.isLeap ? '閏' : ''}${lunar.month}月${lunar.day}日';

  String get title => '$m/$d（$weekday）$grade｜流日命宮疊$mingPalace';

  String get huaText => [
        for (final h in hua)
          '${h.star}化${h.hua}${h.palace.isEmpty ? '' : '→${h.palace}'}'
      ].join('、');

  String get body => [
        '$lunarText $dayGz日',
        '四化：$huaText',
        '宜：${yi.isEmpty ? '一般事務，按部就班' : yi.join('、')}',
        if (ji.isNotEmpty) '忌：${ji.join('、')}',
      ].join('\n');

  Map<String, dynamic> toJson() => {
        'date': dateKey,
        'title': title,
        'body': body,
        'grade': grade,
        'score': score,
      };
}

/// 某國曆日的流日提醒
DailyBrief dailyBrief(zw.Chart chart, int y, int m, int d) {
  final lunar = zw.toLunar(y, m, d);
  final (dp, _) = zw.dayPeriod(chart, lunar.year, lunar.month, lunar.day,
      leap: lunar.isLeap);
  final hua = <DailyHua>[
    for (final h in const ['祿', '權', '科', '忌'])
      () {
        final star = dp.sihuaMap[h]!;
        final at = chart.palaces.indexWhere((p) => p.stars.contains(star));
        return DailyHua(
            h, star, at < 0 ? '' : palaceWord(chart.palaces[at].name));
      }(),
  ];
  var total = 0;
  final scored = <(int, int, String)>[]; // 分數、事項序、事項名
  for (var k = 0; k < zr.zeriEvents.length; k++) {
    final ev = zr.zeriEvents[k];
    final (s, _) = zr.zeriScore(chart, dp, ev);
    total += s;
    scored.add((s, k, ev.label));
  }
  final yi = ([...scored.where((e) => e.$1 >= 2)]
        ..sort((a, b) => a.$1 != b.$1 ? b.$1 - a.$1 : a.$2 - b.$2))
      .take(3)
      .map((e) => e.$3)
      .toList();
  final ji = ([...scored.where((e) => e.$1 <= -2)]
        ..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2))
      .take(3)
      .map((e) => e.$3)
      .toList();
  // 九項加總的幅度遠大於單項，縮成與擇日同一量級再分級
  final score = (total / 3).round();
  return DailyBrief(
    y: y,
    m: m,
    d: d,
    lunar: lunar,
    dayGz: dp.label.split(' ').last,
    mingPalace: palaceWord(chart.palaces[dp.mingIndex].name),
    hua: hua,
    score: score,
    yi: yi,
    ji: ji,
  );
}

/// 自 (y, m, d) 起連續 [days] 天
List<DailyBrief> dailyBriefs(zw.Chart chart, int y, int m, int d, int days) {
  final start = DateTime.utc(y, m, d);
  return [
    for (var k = 0; k < days; k++)
      () {
        final t = start.add(Duration(days: k));
        return dailyBrief(chart, t.year, t.month, t.day);
      }(),
  ];
}

String _two(int v) => v.toString().padLeft(2, '0');

String _icsText(String s) => s
    .replaceAll('\\', '\\\\')
    .replaceAll(';', '\\;')
    .replaceAll(',', '\\,')
    .replaceAll('\n', '\\n');

/// 依 RFC 5545 每行不超過 75 位元組（UTF-8），超過就折行（續行以空白開頭）
String _fold(String line) {
  final out = StringBuffer();
  var bytes = 0;
  for (final r in line.runes) {
    final ch = String.fromCharCode(r);
    final n = r < 0x80
        ? 1
        : r < 0x800
            ? 2
            : r < 0x10000
                ? 3
                : 4;
    if (bytes + n > 75) {
      out.write('\r\n ');
      bytes = 1;
    }
    out.write(ch);
    bytes += n;
  }
  return out.toString();
}

/// 匯出成 .ics 行事曆：每天一個全天事件，附 [hour]:[minute] 的提醒。
/// 手機行事曆（Google、iOS）匯入後就會每天跳通知，PWA 也能用。
/// [uidPrefix] 讓同一張盤重複匯入時覆蓋舊事件而不是重複出現。
String dailyIcs(List<DailyBrief> list,
    {required int hour,
    required int minute,
    required String uidPrefix,
    String name = ''}) {
  return calendarIcs(
    list.map((b) {
      final date = DateTime.utc(b.y, b.m, b.d);
      return (
        date: date,
        uid: '$uidPrefix-${_calendarDate(date)}',
        title: b.title,
        body: b.body
      );
    }),
    kind: 'daily',
    name: name.isEmpty ? '紫微流日運勢' : '紫微流日運勢（$name）',
    hour: hour,
    minute: minute,
  );
}

String _calendarDate(DateTime date) =>
    '${date.year}${_two(date.month)}${_two(date.day)}';

String calendarIcs(
  Iterable<({DateTime date, String uid, String title, String body})> entries, {
  required String kind,
  required String name,
  required int hour,
  required int minute,
}) {
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//tw.dageng.ziwei//$kind//ZH',
    'CALSCALE:GREGORIAN',
    'X-WR-CALNAME:${_icsText(name)}',
  ];
  for (final b in entries) {
    final next = b.date.add(const Duration(days: 1));
    final ymd = _calendarDate(b.date);
    // 全天事件的提醒以當天 00:00 為準往後推
    final trigger = 'PT${hour}H${minute}M';
    lines.addAll([
      'BEGIN:VEVENT',
      'UID:${b.uid}@ziwei',
      'DTSTAMP:${ymd}T000000Z',
      'DTSTART;VALUE=DATE:$ymd',
      'DTEND;VALUE=DATE:${_calendarDate(next)}',
      'SUMMARY:${_icsText(b.title)}',
      'DESCRIPTION:${_icsText(b.body)}',
      'TRANSP:TRANSPARENT',
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'DESCRIPTION:${_icsText(b.title)}',
      'TRIGGER;RELATED=START:$trigger',
      'END:VALARM',
      'END:VEVENT',
    ]);
  }
  lines.add('END:VCALENDAR');
  return '${lines.map(_fold).join('\r\n')}\r\n';
}
