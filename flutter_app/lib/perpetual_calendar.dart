/// 1600–2600 年離線萬年曆引擎（複用 ziwei / bazi / almanac 計算核心）。
///
/// 提供：
/// - 國農曆雙向換算、民國年、星期、星座、月相、民俗節日
/// - 雙軌干支（八字立春交節軌 ＋ 農曆正月初一軌）、納音、旬空
/// - 精確到分鐘的二十四節氣（VSOP87D）、三伏、數九、入梅出梅
/// - 傳統黃曆（建除、十二天神、宜忌、沖煞）、吉神方位、彭祖百忌、胎神、二十八宿、特殊吉凶日
/// - 五鼠遁十二時辰表（含早晚子與交節落時標記）
/// - 黃曆條件找吉日、干支反查日期、生肖虛歲實歲對照表、天數推算、命盤庫生日／事件標記、.ics 匯出
library;

import 'almanac.dart' as alm;
import 'bazi.dart' as bz;
import 'ziwei.dart' as zw;

const List<String> _zodiacs = ['鼠', '牛', '虎', '兔', '龍', '蛇', '馬', '羊', '猴', '雞', '狗', '豬'];
const List<String> _weekdays = ['一', '二', '三', '四', '五', '六', '日'];
const List<String> _lunarMonths = ['正', '二', '三', '四', '五', '六', '七', '八', '九', '十', '冬', '臘'];
const List<String> _lunarDays = [
  '初一', '初二', '初三', '初四', '初五', '初六', '初七', '初八', '初九', '初十',
  '十一', '十二', '十三', '十四', '十五', '十六', '十七', '十八', '十九', '二十',
  '廿一', '廿二', '廿三', '廿四', '廿五', '廿六', '廿七', '廿八', '廿九', '三十',
];
const List<int> _wuhu = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0];
const List<String> _zhiDirs = ['正北', '東北', '東北', '正東', '東南', '東南', '正南', '西南', '西南', '正西', '西北', '西北'];
const List<String> _caiDirs = ['東北', '東北', '西南', '西南', '正北', '正北', '正東', '正東', '正南', '正南'];
const List<String> _xiDirs = ['東北', '西北', '西南', '正南', '東南', '東北', '西北', '西南', '正南', '東南'];
const List<String> _fuDirs = ['正北', '西南', '西北', '東南', '東北', '正北', '西南', '西北', '東南', '東北'];
const List<String> _yangGui = ['東北（丑）', '正北（子）', '西北（亥）', '正西（酉）', '東北（丑）', '西南（申）', '東北（丑）', '正南（午）', '正東（卯）', '東南（巳）'];
const List<String> _yinGui = ['西南（未）', '西南（申）', '正西（酉）', '西北（亥）', '西南（未）', '正北（子）', '西南（未）', '東北（寅）', '東南（巳）', '正東（卯）'];
const List<String> _pengzuGan = [
  '甲不開倉財物耗散', '乙不栽植千株不長', '丙不修灶必見災殃', '丁不剃頭頭必生瘡', '戊不受田田主不祥',
  '己不破券二比並亡', '庚不經絡織機虛張', '辛不合醬主人不嘗', '壬不泱水更難提防', '癸不詞訟理弱敵強',
];
const List<String> _pengzuZhi = [
  '子不問卜自惹禍殃', '丑不冠帶主不還鄉', '寅不祭祀神鬼不嘗', '卯不穿井水泉不香', '辰不哭泣必主重喪', '巳不遠行財物伏藏',
  '午不苫蓋屋主更張', '未不服藥毒氣入腸', '申不安床鬼祟入房', '酉不會客醉坐顛狂', '戌不吃犬作怪上床', '亥不嫁娶不利新郎',
];
const List<String> _taishen = [
  '占門碓 外東南', '碓磨廁 外東南', '廚灶爐 外正南', '倉庫門 外正南', '房床棲 外正南', '占門床 外正南',
  '占碓磨 外正南', '廚灶廁 外西南', '倉庫爐 外西南', '房床門 外西南', '占門棲 外西南', '碓磨床 外西南',
  '廚灶碓 外西南', '倉庫廁 外正西', '房床爐 外正西', '占大門 外正西', '碓磨棲 外正西', '廚灶床 外正西',
  '倉庫碓 外西北', '房床廁 外西北', '占門爐 外西北', '碓磨門 外西北', '廚灶棲 外西北', '倉庫床 外西北',
  '房床碓 外正北', '占門廁 外正北', '碓磨爐 外正北', '廚灶門 外正北', '倉庫棲 外正北', '房床床 房內北',
  '占門碓 房內北', '碓磨廁 房內北', '廚灶爐 房內北', '倉庫門 房內北', '房床棲 房內南', '占門床 房內南',
  '占碓磨 房內南', '廚灶廁 房內南', '倉庫爐 房內南', '房床門 房內西', '占門棲 房內西', '碓磨床 房內西',
  '廚灶碓 房內西', '倉庫廁 房內西', '房床爐 房內東', '占大門 房內東', '碓磨棲 房內東', '廚灶床 房內東',
  '倉庫碓 房內東', '房床廁 房內中', '占門爐 房內中', '碓磨門 房內中', '廚灶棲 房內中', '倉庫床 房內中',
  '房床碓 房內中', '占門廁 外正東', '碓磨爐 外正東', '廚灶門 外正東', '倉庫棲 外正東', '房床床 外正東',
];
const List<(String, String, bool)> _mansions = [
  ('角木蛟', '青龍', true), ('亢金龍', '青龍', false), ('氐土貉', '青龍', false), ('房日兔', '青龍', true),
  ('心月狐', '青龍', false), ('尾火虎', '青龍', true), ('箕水豹', '青龍', true),
  ('斗木獬', '玄武', true), ('牛金牛', '玄武', false), ('女土蝠', '玄武', false), ('虛日鼠', '玄武', false),
  ('危月燕', '玄武', false), ('室火豬', '玄武', true), ('壁水貐', '玄武', true),
  ('奎木狼', '白虎', false), ('婁金狗', '白虎', true), ('胃土雉', '白虎', true), ('昴日雞', '白虎', false),
  ('畢月烏', '白虎', true), ('觜火猴', '白虎', false), ('參水猿', '白虎', true),
  ('井木犴', '朱雀', true), ('鬼金羊', '朱雀', false), ('柳土獐', '朱雀', false), ('星日馬', '朱雀', false),
  ('張月鹿', '朱雀', true), ('翼火蛇', '朱雀', false), ('軫水蚓', '朱雀', true),
];
const List<int> _hourShenOffset = [4, 2, 0, 10, 8, 6, 4, 2, 0, 10, 8, 6];
const List<String> _hourRanges = [
  '23:00–01:00', '01:00–03:00', '03:00–05:00', '05:00–07:00',
  '07:00–09:00', '09:00–11:00', '11:00–13:00', '13:00–15:00',
  '15:00–17:00', '17:00–19:00', '19:00–21:00', '21:00–23:00',
];
const Set<String> _shiE = {'甲辰', '乙巳', '丙申', '丁亥', '戊戌', '己丑', '庚辰', '辛巳', '壬申', '癸亥'};
const Map<int, String> _yangGong = {
  113: '楊公忌', 211: '楊公忌', 309: '楊公忌', 407: '楊公忌', 505: '楊公忌', 603: '楊公忌',
  701: '楊公忌', 729: '楊公忌', 827: '楊公忌', 925: '楊公忌', 1023: '楊公忌', 1121: '楊公忌', 1219: '楊公忌',
};
const Set<int> _sanNiang = {3, 7, 13, 18, 22, 27};
const Set<int> _yueJi = {5, 14, 23};

int _ymd(int y, int m, int d) => y * 10000 + m * 100 + d;
int _dtYmd(DateTime t) => _ymd(t.year, t.month, t.day);
String _two(int n) => n.toString().padLeft(2, '0');
String _gz(int g, int z) => '${zw.ganChars[g]}${zw.zhiChars[z]}';

String minguoYearLabel(int y) => y >= 1912 ? '民國 ${y - 1911} 年' : '民前 ${1912 - y} 年';

String zodiacSign(int m, int d) {
  const cut = [20, 19, 21, 20, 21, 21, 23, 23, 23, 23, 22, 22];
  const names = [
    '摩羯座', '水瓶座', '雙魚座', '牡羊座', '金牛座', '雙子座',
    '巨蟹座', '獅子座', '處女座', '天秤座', '天蠍座', '射手座',
  ];
  return names[d < cut[m - 1] ? m - 1 : m % 12];
}

String lunarDayText(int day) => day >= 1 && day <= 30 ? _lunarDays[day - 1] : '$day';

String lunarMonthText(int month, bool isLeap) => '${isLeap ? '閏' : ''}${_lunarMonths[month - 1]}月';

String moonPhase(zw.LunarDate l) {
  if (l.day == 1) return '🌑 朔';
  if (l.day == 7 || l.day == 8) return '🌓 上弦';
  if (l.day == 15 || l.day == 16) return '🌕 望';
  if (l.day == 22 || l.day == 23) return '🌗 下弦';
  return '';
}

class HourStemInfo {
  const HourStemInfo({
    required this.zhiIndex,
    required this.ganZhi,
    required this.range,
    required this.tianShen,
    required this.isHuangDao,
    required this.hasSolarTerm,
    required this.solarTermText,
  });
  final int zhiIndex;
  final String ganZhi;
  final String range;
  final String tianShen;
  final bool isHuangDao;
  final bool hasSolarTerm;
  final String solarTermText;
}

class PerpetualDayInfo {
  const PerpetualDayInfo({
    required this.y,
    required this.m,
    required this.d,
    required this.weekdayName,
    required this.isWeekend,
    required this.dayOfYear,
    required this.weekOfYear,
    required this.constellation,
    required this.lunar,
    required this.lunarMonthDays,
    required this.zodiac,
    required this.moonPhase,
    required this.lunarYearGz,
    required this.lunarMonthGz,
    required this.baziYearGz,
    required this.baziYearZhi,
    required this.baziMonthGz,
    required this.baziMonthZhi,
    required this.dayGz,
    required this.dayGan,
    required this.dayZhi,
    required this.dayNayin,
    required this.xunKong,
    required this.termToday,
    required this.prevTerm,
    required this.nextTerm,
    required this.daysSincePrevTerm,
    required this.daysToNextTerm,
    required this.festivals,
    required this.baiBaiTags,
    required this.auspiciousTags,
    required this.tabooTags,
    required this.seasonTag,
    required this.caiDir,
    required this.xiDir,
    required this.fuDir,
    required this.yangGui,
    required this.yinGui,
    required this.taisuiDir,
    required this.suipoDir,
    required this.pengzu,
    required this.taishen,
    required this.mansionName,
    required this.mansionGroup,
    required this.mansionLucky,
    required this.almanac,
    required this.hours,
  });

  final int y, m, d;
  final String weekdayName;
  final bool isWeekend;
  final int dayOfYear, weekOfYear;
  final String constellation;
  final zw.LunarDate lunar;
  final int lunarMonthDays;
  final String zodiac;
  final String moonPhase;
  final String lunarYearGz, lunarMonthGz;
  final String baziYearGz, baziMonthGz;
  final int baziYearZhi, baziMonthZhi;
  final String dayGz;
  final int dayGan, dayZhi;
  final String dayNayin, xunKong;
  final bz.SolarTerm? termToday;
  final bz.SolarTerm prevTerm, nextTerm;
  final int daysSincePrevTerm, daysToNextTerm;
  final List<String> festivals;
  final List<String> baiBaiTags;
  final List<String> auspiciousTags;
  final List<String> tabooTags;
  final String seasonTag;
  final String caiDir, xiDir, fuDir, yangGui, yinGui, taisuiDir, suipoDir;
  final String pengzu, taishen;
  final String mansionName, mansionGroup;
  final bool mansionLucky;
  final alm.AlmanacDay? almanac;
  final List<HourStemInfo> hours;

  String get dateText => '$y-${_two(m)}-${_two(d)}';
  String get minguoText => minguoYearLabel(y);
  String get lunarShort => lunar.day == 1 ? lunarMonthText(lunar.month, lunar.isLeap) : lunarDayText(lunar.day);
  String get lunarFull => '${lunar.year}年${lunarMonthText(lunar.month, lunar.isLeap)}${lunarDayText(lunar.day)}';
  bool get isTianShe => auspiciousTags.contains('天赦日');
  bool get isHuangDao => almanac?.isHuangDao ?? false;

  /// 月曆格要顯示的最高優先小標籤（一般模式）
  String get gridBadgeGeneral {
    if (termToday != null) return termToday!.name;
    if (festivals.isNotEmpty) return festivals.first;
    return lunarShort;
  }

  /// 節氣狀態摘要（今天交節 / 距下個節氣天數）
  String get termProgressText {
    if (termToday != null) {
      return '今日 ${_two(termToday!.at.hour)}:${_two(termToday!.at.minute)} 交【${termToday!.name}】${termToday!.isJie ? '（換月節）' : ''}';
    }
    return '已過${prevTerm.name} $daysSincePrevTerm 天 · 距${nextTerm.name} $daysToNextTerm 天（${nextTerm.at.month}/${nextTerm.at.day} ${_two(nextTerm.at.hour)}:${_two(nextTerm.at.minute)}）';
  }
}

List<String> _festivalsFor(int y, int m, int d, zw.LunarDate l, int monthDays) {
  final out = <String>[];
  final smd = m * 100 + d;
  if (smd == 101) out.add('元旦');
  if (smd == 228) out.add('和平紀念日');
  if (smd == 404) out.add('兒童節');
  if (smd == 501) out.add('勞動節');
  if (smd == 1010) out.add('國慶日');
  if (!l.isLeap) {
    final lmd = l.month * 100 + l.day;
    if (lmd == 101) out.add('春節');
    if (lmd == 109) out.add('天公生');
    if (lmd == 115) out.add('元宵節');
    if (lmd == 202) out.add('頭牙');
    if (lmd == 323) out.add('媽祖生');
    if (lmd == 505) out.add('端午節');
    if (lmd == 707) out.add('七夕');
    if (lmd == 715) out.add('中元節');
    if (lmd == 815) out.add('中秋節');
    if (lmd == 909) out.add('重陽節');
    if (lmd == 1216) out.add('尾牙');
    if (lmd == 1224) out.add('送神');
    if (l.month == 12 && l.day == monthDays) out.add('除夕');
  }
  return out;
}

List<String> _baiBaiFor(zw.LunarDate l) {
  final out = <String>[];
  if (l.day == 1) out.add('初一');
  if (l.day == 15) out.add('十五');
  if (l.day == 2 || l.day == 16) out.add('做牙');
  return out;
}

bool _isTianShe(int baziMonthZhi, String dayGz) {
  if (baziMonthZhi == 2 || baziMonthZhi == 3 || baziMonthZhi == 4) return dayGz == '戊寅';
  if (baziMonthZhi == 5 || baziMonthZhi == 6 || baziMonthZhi == 7) return dayGz == '甲午';
  if (baziMonthZhi == 8 || baziMonthZhi == 9 || baziMonthZhi == 10) return dayGz == '戊申';
  return dayGz == '甲子';
}

String _seasonTagFor(int y, int m, int d, List<bz.SolarTerm> terms) {
  final todayUtc = DateTime.utc(y, m, d);
  // 數九：冬至（index 18）起 81 天
  for (final t in terms) {
    if (t.index != 18) continue;
    final start = DateTime.utc(t.at.year, t.at.month, t.at.day);
    final diff = todayUtc.difference(start).inDays;
    if (diff >= 0 && diff < 81) {
      const nums = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];
      return '${nums[diff ~/ 9]}九第 ${diff % 9 + 1} 天';
    }
  }
  // 三伏：夏至（6）後第3庚、第4庚；立秋（9）後第1庚
  final xiazhi = terms.where((t) => t.index == 6 && t.at.year == y).firstOrNull;
  final liqiu = terms.where((t) => t.index == 9 && t.at.year == y).firstOrNull;
  if (xiazhi != null && liqiu != null) {
    DateTime firstGengFrom(DateTime start, int nth) {
      var cur = start;
      var count = 0;
      while (true) {
        if (alm.dayJiazi(cur.year, cur.month, cur.day) % 10 == 6) {
          count++;
          if (count == nth) return cur;
        }
        cur = cur.add(const Duration(days: 1));
      }
    }

    final fu1 = firstGengFrom(DateTime.utc(xiazhi.at.year, xiazhi.at.month, xiazhi.at.day), 3);
    final fu2 = fu1.add(const Duration(days: 10));
    final fu3 = firstGengFrom(DateTime.utc(liqiu.at.year, liqiu.at.month, liqiu.at.day), 1);
    final d1 = todayUtc.difference(fu1).inDays;
    if (d1 >= 0 && d1 < 10) return '初伏第 ${d1 + 1} 天';
    final d2 = todayUtc.difference(fu2).inDays;
    final d3 = todayUtc.difference(fu3).inDays;
    if (d2 >= 0 && d3 < 0) return '中伏第 ${d2 + 1} 天';
    if (d3 >= 0 && d3 < 10) return '末伏第 ${d3 + 1} 天';
  }
  // 入梅（芒種 5 後首丙日）／出梅（小暑 7 後首未日）
  final mangzhong = terms.where((t) => t.index == 5 && t.at.year == y).firstOrNull;
  final xiaoshu = terms.where((t) => t.index == 7 && t.at.year == y).firstOrNull;
  if (mangzhong != null) {
    var cur = DateTime.utc(mangzhong.at.year, mangzhong.at.month, mangzhong.at.day);
    while (alm.dayJiazi(cur.year, cur.month, cur.day) % 10 != 2) {
      cur = cur.add(const Duration(days: 1));
    }
    if (cur == todayUtc) return '入梅';
  }
  if (xiaoshu != null) {
    var cur = DateTime.utc(xiaoshu.at.year, xiaoshu.at.month, xiaoshu.at.day);
    while (alm.dayJiazi(cur.year, cur.month, cur.day) % 12 != 7) {
      cur = cur.add(const Duration(days: 1));
    }
    if (cur == todayUtc) return '出梅';
  }
  return '';
}

PerpetualDayInfo dayInfo(int y, int m, int d, {alm.AlmanacTable? almanac}) {
  final dt = DateTime.utc(y, m, d);
  final lunar = zw.toLunar(y, m, d);
  final monthDays = zw.daysInLunarMonth(lunar.year, lunar.month, leap: lunar.isLeap);

  final terms = bz.solarTermsAround(y);
  final key = _ymd(y, m, d);
  bz.SolarTerm? termToday;
  for (final t in terms) {
    if (_dtYmd(t.at) == key) {
      termToday = t;
      break;
    }
  }
  final tomorrowKey = _dtYmd(dt.add(const Duration(days: 1)));
  bz.SolarTerm? termTomorrow;
  for (final t in terms) {
    if (_dtYmd(t.at) == tomorrowKey) {
      termTomorrow = t;
      break;
    }
  }

  // 以上一個 <= 當日最後一刻 或 以日界定節氣進度
  final endOfDay = DateTime.utc(y, m, d, 23, 59, 59);
  var prevIdx = 0;
  for (var i = terms.length - 1; i >= 0; i--) {
    if (!terms[i].at.isAfter(endOfDay)) {
      prevIdx = i;
      break;
    }
  }
  final prevTerm = terms[prevIdx];
  final nextTerm = terms[prevIdx + 1];
  final prevDate = DateTime.utc(prevTerm.at.year, prevTerm.at.month, prevTerm.at.day);
  final nextDate = DateTime.utc(nextTerm.at.year, nextTerm.at.month, nextTerm.at.day);
  final daysSincePrev = dt.difference(prevDate).inDays;
  final daysToNext = nextDate.difference(dt).inDays;

  // 農曆軌年月柱
  final lyGan = ((lunar.year - 4) % 10 + 10) % 10;
  final lyZhi = ((lunar.year - 4) % 12 + 12) % 12;
  final lmGan = (_wuhu[lyGan] + lunar.month - 1) % 10;
  final lmZhi = (2 + lunar.month - 1) % 12;

  // 八字軌年月柱（交節當天算新月，與 almanac.dart 一致）
  final lichun = terms.lastWhere((t) => t.index == 21 && t.at.year == y);
  final bzYear = key < _dtYmd(lichun.at) ? y - 1 : y;
  final byGan = ((bzYear - 4) % 10 + 10) % 10;
  final byZhi = ((bzYear - 4) % 12 + 12) % 12;
  final (bmGan, bmZhi) = alm.monthPillarOfDay(y, m, d);

  final dj = alm.dayJiazi(y, m, d);
  final dg = dj % 10, dz = dj % 12;
  final dayGz = _gz(dg, dz);
  final xunStart = (dz - dg + 12) % 12;
  final xunKong = '${zw.zhiChars[(xunStart + 10) % 12]}${zw.zhiChars[(xunStart + 11) % 12]}';

  final almDay = almanac == null ? null : alm.almanacDay(almanac, y, m, d);
  final auspicious = <String>[
    if (_isTianShe(bmZhi, dayGz)) '天赦日',
    if (almDay != null && almDay.isHuangDao) '${almDay.tianShen}黃道',
  ];
  final taboos = <String>[
    if (termTomorrow != null && {0, 6, 12, 18}.contains(termTomorrow.index)) '四離日',
    if (termTomorrow != null && {3, 9, 15, 21}.contains(termTomorrow.index)) '四絕日',
    if (!lunar.isLeap && _yangGong.containsKey(lunar.month * 100 + lunar.day)) '楊公忌',
    if (_sanNiang.contains(lunar.day)) '三娘煞',
    if (_yueJi.contains(lunar.day)) '月忌日',
    if (_shiE.contains(dayGz)) '十惡大敗',
  ];

  // 二十八宿（基準 2024-01-01 = 畢月烏 18）
  final mansionIdx = ((18 + dt.difference(DateTime.utc(2024, 1, 1)).inDays) % 28 + 28) % 28;
  final mansion = _mansions[mansionIdx];

  // 五鼠遁十二時辰
  final termHourIdx = termToday == null ? -1 : zw.hourZhi(termToday.at.hour);
  final hours = <HourStemInfo>[
    for (var hz = 0; hz < 12; hz++)
      () {
        final hg = ((dg % 5) * 2 + hz) % 10;
        final shen = alm.tianShenNames[(hz + _hourShenOffset[dz]) % 12];
        final isTermHour = termToday != null && termHourIdx == hz;
        return HourStemInfo(
          zhiIndex: hz,
          ganZhi: '${zw.ganChars[hg]}${zw.zhiChars[hz]}',
          range: _hourRanges[hz],
          tianShen: shen,
          isHuangDao: alm.huangDao.contains(shen),
          hasSolarTerm: isTermHour,
          solarTermText: isTermHour ? '${termToday.name} ${_two(termToday.at.hour)}:${_two(termToday.at.minute)}' : '',
        );
      }(),
  ];

  final dayOfYear = dt.difference(DateTime.utc(y, 1, 1)).inDays + 1;
  final weekOfYear = ((dayOfYear - dt.weekday + 10) / 7).floor().clamp(1, 53);

  return PerpetualDayInfo(
    y: y,
    m: m,
    d: d,
    weekdayName: _weekdays[dt.weekday - 1],
    isWeekend: dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday,
    dayOfYear: dayOfYear,
    weekOfYear: weekOfYear,
    constellation: zodiacSign(m, d),
    lunar: lunar,
    lunarMonthDays: monthDays,
    zodiac: _zodiacs[lyZhi],
    moonPhase: moonPhase(lunar),
    lunarYearGz: _gz(lyGan, lyZhi),
    lunarMonthGz: _gz(lmGan, lmZhi),
    baziYearGz: _gz(byGan, byZhi),
    baziYearZhi: byZhi,
    baziMonthGz: _gz(bmGan, bmZhi),
    baziMonthZhi: bmZhi,
    dayGz: dayGz,
    dayGan: dg,
    dayZhi: dz,
    dayNayin: bz.nayinName((dg, dz)),
    xunKong: xunKong,
    termToday: termToday,
    prevTerm: prevTerm,
    nextTerm: nextTerm,
    daysSincePrevTerm: daysSincePrev,
    daysToNextTerm: daysToNext,
    festivals: _festivalsFor(y, m, d, lunar, monthDays),
    baiBaiTags: _baiBaiFor(lunar),
    auspiciousTags: auspicious,
    tabooTags: taboos,
    seasonTag: _seasonTagFor(y, m, d, terms),
    caiDir: _caiDirs[dg],
    xiDir: _xiDirs[dg],
    fuDir: _fuDirs[dg],
    yangGui: _yangGui[dg],
    yinGui: _yinGui[dg],
    taisuiDir: _zhiDirs[byZhi],
    suipoDir: _zhiDirs[(byZhi + 6) % 12],
    pengzu: '${_pengzuGan[dg]} · ${_pengzuZhi[dz]}',
    taishen: _taishen[dj],
    mansionName: mansion.$1,
    mansionGroup: mansion.$2,
    mansionLucky: mansion.$3,
    almanac: almDay,
    hours: hours,
  );
}

List<PerpetualDayInfo?> monthGrid(int y, int m, {alm.AlmanacTable? almanac}) {
  final daysInMonth = DateTime(y, m + 1, 0).day;
  final firstWeekday = DateTime(y, m, 1).weekday % 7; // 0 = 週日
  return [
    for (var i = 0; i < firstWeekday; i++) null,
    for (var d = 1; d <= daysInMonth; d++) dayInfo(y, m, d, almanac: almanac),
  ];
}

class YearSolarTermRow {
  const YearSolarTermRow(this.term, this.lunar);
  final bz.SolarTerm term;
  final zw.LunarDate lunar;
  String get dateText => '${term.at.year}-${_two(term.at.month)}-${_two(term.at.day)}';
  String get timeText => '${_two(term.at.hour)}:${_two(term.at.minute)}';
  String get lunarText => '${lunarMonthText(lunar.month, lunar.isLeap)}${lunarDayText(lunar.day)}';
}

List<YearSolarTermRow> yearSolarTerms(int year) {
  final list = bz.solarTermsAround(year).where((t) => t.at.year == year).toList()
    ..sort((a, b) => a.at.compareTo(b.at));
  return [
    for (final t in list) YearSolarTermRow(t, zw.toLunar(t.at.year, t.at.month, t.at.day)),
  ];
}

class ZodiacAgeRow {
  const ZodiacAgeRow({
    required this.xuAge,
    required this.realAge,
    required this.year,
    required this.minguo,
    required this.ganZhi,
    required this.zodiac,
  });
  final int xuAge, realAge, year;
  final String minguo, ganZhi, zodiac;
}

List<ZodiacAgeRow> zodiacAgeTable(int baseYear, {int maxAge = 100}) => [
      for (var xu = 1; xu <= maxAge; xu++)
        () {
          final birthYear = baseYear - xu + 1;
          final g = ((birthYear - 4) % 10 + 10) % 10;
          final z = ((birthYear - 4) % 12 + 12) % 12;
          return ZodiacAgeRow(
            xuAge: xu,
            realAge: xu - 1,
            year: birthYear,
            minguo: minguoYearLabel(birthYear),
            ganZhi: _gz(g, z),
            zodiac: _zodiacs[z],
          );
        }(),
    ];

int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime offsetDate(int y, int m, int d, int deltaDays) =>
    DateTime.utc(y, m, d).add(Duration(days: deltaDays));

List<PerpetualDayInfo> searchAuspiciousDays({
  required int startY,
  required int startM,
  required int startD,
  required int spanDays,
  required alm.AlmanacTable almanac,
  String yiKeyword = '',
  String? avoidZodiac,
  bool avoidTaboo = true,
  bool huangDaoOnly = false,
  bool weekendOnly = false,
  int limit = 60,
}) {
  final kw = yiKeyword.trim();
  final chongTarget = avoidZodiac == null || avoidZodiac.isEmpty ? null : '沖$avoidZodiac';
  final out = <PerpetualDayInfo>[];
  final start = DateTime.utc(startY, startM, startD);
  for (var i = 0; i < spanDays; i++) {
    final cur = start.add(Duration(days: i));
    if (cur.year < 1600 || cur.year > 2600) continue;
    final info = dayInfo(cur.year, cur.month, cur.day, almanac: almanac);
    final a = info.almanac;
    if (a == null) continue;
    if (weekendOnly && !info.isWeekend) continue;
    if (huangDaoOnly && !a.isHuangDao) continue;
    if (avoidTaboo && info.tabooTags.isNotEmpty) continue;
    if (chongTarget != null && a.chong == chongTarget) continue;
    if (a.yi.contains('諸事不宜')) continue;
    if (kw.isNotEmpty && !a.yi.any((item) => item.contains(kw)) && !(kw == '天赦日' && info.isTianShe)) {
      continue;
    }
    out.add(info);
    if (out.length >= limit) break;
  }
  return out;
}

List<PerpetualDayInfo> searchByGanzhi({
  required int startYear,
  required int endYear,
  String? dayGz,
  String? monthGz,
  String? yearGz,
  alm.AlmanacTable? almanac,
  int limit = 50,
}) {
  final lo = startYear.clamp(1600, 2600);
  final hi = endYear.clamp(lo, 2600);
  final dg = dayGz?.trim() ?? '';
  final mg = monthGz?.trim() ?? '';
  final yg = yearGz?.trim() ?? '';
  if (dg.isEmpty && mg.isEmpty && yg.isEmpty) return const [];
  final out = <PerpetualDayInfo>[];
  var cur = DateTime.utc(lo, 1, 1);
  final end = DateTime.utc(hi, 12, 31);
  while (!cur.isAfter(end)) {
    final dj = alm.dayJiazi(cur.year, cur.month, cur.day);
    final dText = _gz(dj % 10, dj % 12);
    if (dg.isEmpty || dText == dg) {
      final info = dayInfo(cur.year, cur.month, cur.day, almanac: almanac);
      final mOk = mg.isEmpty || info.baziMonthGz == mg || info.lunarMonthGz == mg;
      final yOk = yg.isEmpty || info.baziYearGz == yg || info.lunarYearGz == yg;
      if (mOk && yOk) {
        out.add(info);
        if (out.length >= limit) break;
      }
    }
    cur = cur.add(const Duration(days: 1));
  }
  return out;
}

class PersonalCalMark {
  const PersonalCalMark({required this.isBirthday, required this.label});
  final bool isBirthday;
  final String label;
}

Map<int, List<PersonalCalMark>> monthPersonalMarkers(
  int y,
  int m, {
  required List<Map<String, dynamic>> records,
  required List<Map<String, dynamic>> events,
}) {
  final out = <int, List<PersonalCalMark>>{};
  final daysInMonth = DateTime(y, m + 1, 0).day;
  for (var d = 1; d <= daysInMonth; d++) {
    final l = zw.toLunar(y, m, d);
    final marks = <PersonalCalMark>[];
    for (final r in records) {
      final name = (r['name'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      final dateStr = r['date'] as String? ?? '';
      final parsed = DateTime.tryParse(dateStr);
      if (parsed == null) continue;
      if (parsed.month == m && parsed.day == d) {
        marks.add(PersonalCalMark(isBirthday: true, label: '$name 國曆生日'));
      }
      final bl = zw.toLunar(parsed.year, parsed.month, parsed.day);
      if (bl.month == l.month && bl.day == l.day && bl.isLeap == l.isLeap) {
        marks.add(PersonalCalMark(
          isBirthday: true,
          label: '$name 農曆生日（${lunarMonthText(bl.month, bl.isLeap)}${lunarDayText(bl.day)}）',
        ));
      }
    }
    final key = '$y-${_two(m)}-${_two(d)}';
    for (final ev in events) {
      final evDate = ev['date'] as String? ?? '';
      if (evDate == key || (ev['year'] == y && evDate.isEmpty && m == 1 && d == 1)) {
        final title = (ev['title'] as String? ?? ev['summary'] as String? ?? '事件').trim();
        final owner = (ev['profile'] as String? ?? '').trim();
        marks.add(PersonalCalMark(
          isBirthday: false,
          label: owner.isEmpty ? title : '$owner：$title',
        ));
      }
    }
    if (marks.isNotEmpty) out[d] = marks;
  }
  return out;
}

String buildTermsIcs(int year) {
  final terms = yearSolarTerms(year);
  final buf = StringBuffer()
    ..writeln('BEGIN:VCALENDAR')
    ..writeln('VERSION:2.0')
    ..writeln('PRODID:-//Ziwei Doushu//Perpetual Calendar//ZH')
    ..writeln('CALSCALE:GREGORIAN');
  for (final row in terms) {
    final t = row.term.at;
    final stamp = '${t.year}${_two(t.month)}${_two(t.day)}T${_two(t.hour)}${_two(t.minute)}00';
    buf
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:ziwei-term-${t.year}-${row.term.index}@ziwei')
      ..writeln('DTSTART;TZID=Asia/Taipei:$stamp')
      ..writeln('SUMMARY:${row.term.name}（${row.term.isJie ? '換月節' : '中氣'}）')
      ..writeln('DESCRIPTION:農曆 ${row.lunarText}｜${row.timeText} 交節')
      ..writeln('END:VEVENT');
  }
  var cur = DateTime.utc(year, 1, 1);
  final end = DateTime.utc(year, 12, 31);
  while (!cur.isAfter(end)) {
    final info = dayInfo(cur.year, cur.month, cur.day);
    if (info.isTianShe) {
      final ymd = '${cur.year}${_two(cur.month)}${_two(cur.day)}';
      buf
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:ziwei-tianshe-$ymd@ziwei')
        ..writeln('DTSTART;VALUE=DATE:$ymd')
        ..writeln('SUMMARY:天赦日（${info.dayGz}日）')
        ..writeln('DESCRIPTION:農曆 ${info.lunarFull}')
        ..writeln('END:VEVENT');
    }
    cur = cur.add(const Duration(days: 1));
  }
  buf.writeln('END:VCALENDAR');
  return buf.toString();
}

/// 二十四節氣風景圖與三候中繼資料（依立春 01 → 大寒 24 排序）。
class SolarTermMeta {
  const SolarTermMeta({
    required this.order,
    required this.file,
    required this.name,
    required this.season,
    required this.accentValue,
    required this.milestone,
    required this.icon,
    required this.hous,
  });

  final int order;
  final String file;
  final String name;
  final String season;
  final int accentValue;
  final String milestone;
  final String icon;
  final List<String> hous;

  String get assetPath => 'assets/solar_terms/$file';

  List<String> get houIcons {
    switch (season) {
      case '春':
        return const ['🌱', '🌿', '🌸'];
      case '夏':
        return const ['🌿', '🪷', '☀️'];
      case '秋':
        return const ['🍃', '🌾', '🍁'];
      default:
        return const ['🧊', '❄️', '🏮'];
    }
  }
}

const List<SolarTermMeta> solarTermMetaList = [
  SolarTermMeta(order: 1, file: '01_lichun.webp', name: '立春', season: '春', accentValue: 0xFF3E7B5A, milestone: '立', icon: '🌸', hous: ['東風解凍', '蟄蟲始振', '魚陟負冰']),
  SolarTermMeta(order: 2, file: '02_yushui.webp', name: '雨水', season: '春', accentValue: 0xFF3E7B5A, milestone: '', icon: '🌧', hous: ['獺祭魚', '候雁北', '草木萌動']),
  SolarTermMeta(order: 3, file: '03_jingzhe.webp', name: '驚蟄', season: '春', accentValue: 0xFF3E7B5A, milestone: '', icon: '🌱', hous: ['桃始華', '倉庚鳴', '鷹化為鳩']),
  SolarTermMeta(order: 4, file: '04_chunfen.webp', name: '春分', season: '春', accentValue: 0xFF3E7B5A, milestone: '分', icon: '🌗', hous: ['玄鳥至', '雷乃發聲', '始電']),
  SolarTermMeta(order: 5, file: '05_qingming.webp', name: '清明', season: '春', accentValue: 0xFF3E7B5A, milestone: '', icon: '🌈', hous: ['桐始華', '田鼠化為鴽', '虹始見']),
  SolarTermMeta(order: 6, file: '06_guyu.webp', name: '穀雨', season: '春', accentValue: 0xFF3E7B5A, milestone: '', icon: '🍃', hous: ['萍始生', '鳴鳩拂其羽', '戴勝降於桑']),
  SolarTermMeta(order: 7, file: '07_lixia.webp', name: '立夏', season: '夏', accentValue: 0xFFB85266, milestone: '立', icon: '🌿', hous: ['螻蟈鳴', '蚯蚓出', '王瓜生']),
  SolarTermMeta(order: 8, file: '08_xiaoman.webp', name: '小滿', season: '夏', accentValue: 0xFFB85266, milestone: '', icon: '🌾', hous: ['苦菜秀', '靡草死', '麥秋至']),
  SolarTermMeta(order: 9, file: '09_mangzhong.webp', name: '芒種', season: '夏', accentValue: 0xFFB85266, milestone: '', icon: '🌱', hous: ['螳螂生', '鵙始鳴', '反舌無聲']),
  SolarTermMeta(order: 10, file: '10_xiazhi.webp', name: '夏至', season: '夏', accentValue: 0xFFB85266, milestone: '至', icon: '☀️', hous: ['鹿角解', '蜩始鳴', '半夏生']),
  SolarTermMeta(order: 11, file: '11_xiaoshu.webp', name: '小暑', season: '夏', accentValue: 0xFFB85266, milestone: '', icon: '🎋', hous: ['溫風至', '蟋蟀居壁', '鷹始摯']),
  SolarTermMeta(order: 12, file: '12_dashu.webp', name: '大暑', season: '夏', accentValue: 0xFFB85266, milestone: '', icon: '✨', hous: ['腐草為螢', '土潤溽暑', '大雨時行']),
  SolarTermMeta(order: 13, file: '13_liqiu.webp', name: '立秋', season: '秋', accentValue: 0xFFB5762B, milestone: '立', icon: '🍂', hous: ['涼風至', '白露降', '寒蟬鳴']),
  SolarTermMeta(order: 14, file: '14_chushu.webp', name: '處暑', season: '秋', accentValue: 0xFFB5762B, milestone: '', icon: '🌾', hous: ['鷹乃祭鳥', '天地始肅', '禾乃登']),
  SolarTermMeta(order: 15, file: '15_bailu.webp', name: '白露', season: '秋', accentValue: 0xFFB5762B, milestone: '', icon: '💧', hous: ['鴻雁來', '玄鳥歸', '群鳥養羞']),
  SolarTermMeta(order: 16, file: '16_qiufen.webp', name: '秋分', season: '秋', accentValue: 0xFFB5762B, milestone: '分', icon: '🌗', hous: ['雷始收聲', '蟄蟲坯戶', '水始涸']),
  SolarTermMeta(order: 17, file: '17_hanlu.webp', name: '寒露', season: '秋', accentValue: 0xFFB5762B, milestone: '', icon: '🌼', hous: ['鴻雁來賓', '雀入大水為蛤', '菊有黃華']),
  SolarTermMeta(order: 18, file: '18_shuangjiang.webp', name: '霜降', season: '秋', accentValue: 0xFFB5762B, milestone: '', icon: '🍁', hous: ['豺乃祭獸', '草木黃落', '蟄蟲咸俯']),
  SolarTermMeta(order: 19, file: '19_lidong.webp', name: '立冬', season: '冬', accentValue: 0xFF3A6087, milestone: '立', icon: '🧊', hous: ['水始冰', '地始凍', '雉入大水為蜃']),
  SolarTermMeta(order: 20, file: '20_xiaoxue.webp', name: '小雪', season: '冬', accentValue: 0xFF3A6087, milestone: '', icon: '🌨', hous: ['虹藏不見', '天氣上升地氣下降', '閉塞而成冬']),
  SolarTermMeta(order: 21, file: '21_daxue.webp', name: '大雪', season: '冬', accentValue: 0xFF3A6087, milestone: '', icon: '❄️', hous: ['鶡鴠不鳴', '虎始交', '荔挺出']),
  SolarTermMeta(order: 22, file: '22_dongzhi.webp', name: '冬至', season: '冬', accentValue: 0xFF3A6087, milestone: '至', icon: '🌙', hous: ['蚯蚓結', '麋角解', '水泉動']),
  SolarTermMeta(order: 23, file: '23_xiaohan.webp', name: '小寒', season: '冬', accentValue: 0xFF3A6087, milestone: '', icon: '🐦', hous: ['雁北鄉', '鵲始巢', '雉始雊']),
  SolarTermMeta(order: 24, file: '24_dahan.webp', name: '大寒', season: '冬', accentValue: 0xFF3A6087, milestone: '', icon: '❄️', hous: ['雞始乳', '征鳥厲疾', '水澤腹堅']),
];

/// 以 `SolarTerm.index`（0=春分、21=立春）取得對應節氣風景與三候資訊。
SolarTermMeta solarTermMeta(int termIndex) {
  final idx = ((termIndex + 3) % 24 + 24) % 24;
  return solarTermMetaList[idx];
}

int houIndexOf(int daysSincePrevTerm) => daysSincePrevTerm < 5 ? 0 : (daysSincePrevTerm < 10 ? 1 : 2);

String houStageLabel(int houIdx) => const ['初候', '二候', '三候'][houIdx.clamp(0, 2)];

double termProgressRatio(int daysSincePrevTerm, int daysToNextTerm) {
  final total = daysSincePrevTerm + daysToNextTerm;
  if (total <= 0) return 0.0;
  return (daysSincePrevTerm / total).clamp(0.0, 1.0);
}

String normalizeSolarBannerMode(dynamic v) {
  if (v == 'minimal' || v == 'off') return v as String;
  return 'full';
}

String formatHm(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';
