/// 語音與自然語言生辰解析器（支援國語、台語、英文）
library;

import 'ziwei.dart' as zw;

class BirthParseResult {
  final int? year;
  final int? month;
  final int? day;
  final int? hour;
  final int? minute;
  final String gender; // '男' or '女'
  final bool isLunar;
  final String languageDetected; // '國語', '台語', '英文'
  final String rawText;
  final String? error;

  BirthParseResult({
    this.year,
    this.month,
    this.day,
    this.hour,
    this.minute,
    this.gender = '男',
    this.isLunar = false,
    required this.languageDetected,
    required this.rawText,
    this.error,
  });

  bool get isValid => year != null && month != null && day != null;

  DateTime? get solarDate =>
      isValid ? DateTime(year!, month!, day!) : null;

  String get timeString =>
      '${(hour ?? 12).toString().padLeft(2, '0')}:${(minute ?? 0).toString().padLeft(2, '0')}';

  String get summary {
    if (!isValid) return '未能成功解析生辰，請再次嘗試或使用手動輸入。';
    final mStr = month.toString().padLeft(2, '0');
    final dStr = day.toString().padLeft(2, '0');
    final hStr = (hour ?? 12).toString().padLeft(2, '0');
    final minStr = (minute ?? 0).toString().padLeft(2, '0');
    final typeStr = isLunar ? '農曆換算公曆' : '西曆公曆';
    return '$typeStr：$year-$mStr-$dStr  $hStr:$minStr  $gender命（語言：$languageDetected）';
  }
}

class VoiceBirthParser {
  /// 中文數字對照
  static const Map<String, int> _cnDigits = {
    '零': 0, '〇': 0, 'O': 0, 'o': 0, '0': 0,
    '一': 1, '壹': 1, '1': 1,
    '二': 2, '貳': 2, '兩': 2, '2': 2,
    '三': 3, '參': 3, '3': 3,
    '四': 4, '肆': 4, '4': 4,
    '五': 5, '伍': 5, '5': 5,
    '六': 6, '陸': 6, '6': 6,
    '七': 7, '柒': 7, '7': 7,
    '八': 8, '捌': 8, '8': 8,
    '九': 9, '玖': 9, '9': 9,
  };

  /// 時辰地支對照預設時間
  static const Map<String, int> _zhiHours = {
    '早子': 0, '子': 23, '丑': 2, '寅': 4, '卯': 6,
    '辰': 8, '巳': 10, '午': 12, '未': 14, '申': 16,
    '酉': 18, '戌': 20, '亥': 22, '夜子': 23,
  };

  /// 英文月份縮寫對照
  static const Map<String, int> _enMonths = {
    'january': 1, 'jan': 1,
    'february': 2, 'feb': 2,
    'march': 3, 'mar': 3,
    'april': 4, 'apr': 4,
    'may': 5,
    'june': 6, 'jun': 6,
    'july': 7, 'jul': 7,
    'august': 8, 'aug': 8,
    'september': 9, 'sep': 9, 'sept': 9,
    'october': 10, 'oct': 10,
    'november': 11, 'nov': 11,
    'december': 12, 'dec': 12,
  };

  /// 核心解析進入點
  static BirthParseResult parse(String text, {String preferredLang = 'auto'}) {
    final clean = text.trim();
    if (clean.isEmpty) {
      return BirthParseResult(
        languageDetected: '未知',
        rawText: text,
        error: '語音辨識內容為空',
      );
    }

    // 判斷語言類別
    final isEn = _detectEnglish(clean);
    final isTw = _detectTaiwanese(clean);

    if (preferredLang == 'en' || (preferredLang == 'auto' && isEn)) {
      return _parseEnglish(clean);
    } else if (preferredLang == 'tw' || (preferredLang == 'auto' && isTw)) {
      return _parseTaiwanese(clean);
    } else {
      return _parseMandarin(clean);
    }
  }

  static bool _detectEnglish(String s) {
    final enWords = RegExp(r'[a-zA-Z]{3,}');
    return enWords.hasMatch(s);
  }

  static bool _detectTaiwanese(String s) {
    final twWords = [
      '千九百', '頂晡', '下晡', '頂晝', '下晝', '中晝',
      '暗暝', '暗時', '半暝', '透早', '查埔', '查某',
      '落南', '做忌'
    ];
    return twWords.any((w) => s.contains(w));
  }

  /// ================= 國語 (Mandarin) 解析 =================
  static BirthParseResult _parseMandarin(String s) {
    var raw = s;
    final isLunar = raw.contains('農曆') || raw.contains('陰曆') || raw.contains('舊曆');
    var gender = _extractGender(raw);

    final year = _extractYear(raw);
    final month = _extractMonth(raw);
    final day = _extractDay(raw);
    final timeRes = _extractTime(raw);

    // 處理農曆換算
    if (isLunar && year != null && month != null && day != null) {
      try {
        final solar = zw.solarFromLunar(year, month, day, leap: false);
        return BirthParseResult(
          year: solar.year,
          month: solar.month,
          day: solar.day,
          hour: timeRes.$1,
          minute: timeRes.$2,
          gender: gender,
          isLunar: true,
          languageDetected: '國語（農曆換算）',
          rawText: s,
        );
      } catch (_) {}
    }

    return BirthParseResult(
      year: year,
      month: month,
      day: day,
      hour: timeRes.$1,
      minute: timeRes.$2,
      gender: gender,
      isLunar: isLunar,
      languageDetected: '國語',
      rawText: s,
    );
  }

  /// ================= 台語 (Taiwanese / Hokkien) 解析 =================
  static BirthParseResult _parseTaiwanese(String s) {
    var raw = s;
    var gender = '男';
    if (raw.contains('查某') || raw.contains('女')) {
      gender = '女';
    } else if (raw.contains('查埔') || raw.contains('男')) {
      gender = '男';
    }

    final year = _extractYear(raw);
    final month = _extractMonth(raw);
    final day = _extractDay(raw);
    var (hour, minute) = _extractTime(raw);

    // 時段修飾
    if (raw.contains('下晡') || raw.contains('下晝') || raw.contains('暗暝') || raw.contains('暗時')) {
      if (hour < 12) hour += 12;
    } else if (raw.contains('半暝') || raw.contains('深更')) {
      if (hour >= 12) hour -= 12;
    }

    return BirthParseResult(
      year: year,
      month: month,
      day: day,
      hour: hour,
      minute: minute,
      gender: gender,
      languageDetected: '台語（閩南語）',
      rawText: s,
    );
  }

  /// ================= 英文 (English) 解析 =================
  static BirthParseResult _parseEnglish(String s) {
    final lower = s.toLowerCase();
    var gender = '男';
    if (lower.contains('female') || lower.contains('girl') || lower.contains('woman') || RegExp(r'\b(f)\b').hasMatch(lower)) {
      gender = '女';
    }

    // 1. 年份 (1900~2035)
    int? year;
    final yMatch = RegExp(r'\b(19\d{2}|20\d{2})\b').firstMatch(lower);
    if (yMatch != null) {
      year = int.tryParse(yMatch.group(1)!);
    }

    // 2. 月份 (January ~ December / Jan ~ Dec)
    int? month;
    for (final entry in _enMonths.entries) {
      if (RegExp('\\b${entry.key}\\b').hasMatch(lower)) {
        month = entry.value;
        break;
      }
    }

    // 3. 日期 (1st, 2nd, 12th, or single/double digits)
    int? day;
    final dMatch = RegExp(r'\b([0-3]?[0-9])(st|nd|rd|th)?\b').allMatches(lower);
    for (final m in dMatch) {
      final val = int.tryParse(m.group(1)!);
      if (val != null && val >= 1 && val <= 31 && val != year && val != month) {
        day = val;
        break;
      }
    }

    // 處理常見 ISO 格式：1990-07-12 或 1990/07/12
    final isoMatch = RegExp(r'(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(lower);
    if (isoMatch != null) {
      year = int.tryParse(isoMatch.group(1)!);
      month = int.tryParse(isoMatch.group(2)!);
      day = int.tryParse(isoMatch.group(3)!);
    }

    // 4. 時間 (4:56 AM / 16:20 / 4:56pm)
    int hour = 12;
    int minute = 0;
    final tMatch = RegExp(r'(\d{1,2})[:.](\d{2})\s*(am|pm)?').firstMatch(lower);
    if (tMatch != null) {
      hour = int.tryParse(tMatch.group(1)!) ?? 12;
      minute = int.tryParse(tMatch.group(2)!) ?? 0;
      final ampm = tMatch.group(3);
      if (ampm == 'pm' && hour < 12) hour += 12;
      if (ampm == 'am' && hour == 12) hour = 0;
    } else {
      final hSimple = RegExp(r'\b(\d{1,2})\s*(am|pm)\b').firstMatch(lower);
      if (hSimple != null) {
        hour = int.tryParse(hSimple.group(1)!) ?? 12;
        final ampm = hSimple.group(2);
        if (ampm == 'pm' && hour < 12) hour += 12;
        if (ampm == 'am' && hour == 12) hour = 0;
      }
    }

    return BirthParseResult(
      year: year,
      month: month,
      day: day,
      hour: hour,
      minute: minute,
      gender: gender,
      languageDetected: '英文 (English)',
      rawText: s,
    );
  }

  /// 提取中文/台語通用年份
  static int? _extractYear(String raw) {
    // 1. 民國判定：民國XX年
    final rocMatch = RegExp(r'民國\s*([0-9零一二三四五六七八九十兩百]+)\s*年?').firstMatch(raw);
    if (rocMatch != null) {
      final rocY = _parseChineseNumber(rocMatch.group(1)!);
      if (rocY != null) return 1911 + rocY;
    }

    // 2. 台語「千九百XX年」
    if (raw.contains('千九百')) {
      final after = raw.substring(raw.indexOf('千九百') + 3);
      final m = RegExp(r'([零一二三四五六七八九十兩0-9]+)\s*年?').firstMatch(after);
      if (m != null) {
        final subY = _parseChineseNumber(m.group(1)!);
        if (subY != null) return 1900 + subY;
      }
    }

    // 3. 西元四位數：1990年 / 2024年 / 1985
    final y4Match = RegExp(r'([12][0-9]{3})\s*年?').firstMatch(raw);
    if (y4Match != null) {
      return int.tryParse(y4Match.group(1)!);
    }

    // 4. 四位漢字連讀：一九八五年 / 二零零零年 / 一九九零
    final cn4Match = RegExp(r'([一二12][零〇O0一二三四五六七八九]{3})\s*年?').firstMatch(raw);
    if (cn4Match != null) {
      return _parseChineseYearDigits(cn4Match.group(1)!);
    }

    // 5. 兩位數民國簡稱：79年 / 85年
    final y2Match = RegExp(r'(^|[^\d])([4-9][0-9]|10[0-9])\s*年').firstMatch(raw);
    if (y2Match != null) {
      final rocY = int.tryParse(y2Match.group(2)!);
      if (rocY != null) return 1911 + rocY;
    }
    return null;
  }

  /// 提取月份
  static int? _extractMonth(String raw) {
    final mMatch = RegExp(r'([0-9零一二三四五六七八九十兩]+)\s*月').firstMatch(raw);
    if (mMatch != null) {
      return _parseChineseNumber(mMatch.group(1)!);
    } else if (raw.contains('正月')) {
      return 1;
    } else if (raw.contains('臘月')) {
      return 12;
    }
    return null;
  }

  /// 提取日期
  static int? _extractDay(String raw) {
    // 帶「日/號/号」
    final dMatch = RegExp(r'([0-9零一二三四五六七八九十廿念卅兩]+)\s*[日號号]').firstMatch(raw);
    if (dMatch != null) {
      return _parseChineseNumber(dMatch.group(1)!);
    }
    // 農曆初幾：初一 ~ 初十
    final chuMatch = RegExp(r'初\s*([一二三四五六七八九十1-9])').firstMatch(raw);
    if (chuMatch != null) {
      return _parseChineseNumber(chuMatch.group(1)!);
    }
    // 口語沒說「日/號」：在「月」後面直接接日期（例如「七月十二下晡」、「十月二十八透早」）
    final afterMonthMatch = RegExp(r'月\s*([0-9零一二三四五六七八九十廿念卅兩]+)').firstMatch(raw);
    if (afterMonthMatch != null) {
      final val = _parseChineseNumber(afterMonthMatch.group(1)!);
      if (val != null && val >= 1 && val <= 31) {
        return val;
      }
    }
    return null;
  }

  /// 提取性別
  static String _extractGender(String s) {
    if (s.contains('女') || s.contains('陰女') || s.contains('坤造') || s.contains('小姐') || s.contains('妹') || s.contains('姐') || s.contains('查某')) {
      return '女';
    }
    return '男';
  }

  /// 提取中文時辰或具體時間
  static (int, int) _extractTime(String s) {
    for (final entry in _zhiHours.entries) {
      if (s.contains('${entry.key}時')) {
        return (entry.value, 0);
      }
    }

    var isPM = s.contains('下午') || s.contains('晚上') || s.contains('傍晚') || s.contains('下晡') || s.contains('暗時') || s.contains('下晝');
    var isEarly = s.contains('凌晨') || s.contains('清晨') || s.contains('早上') || s.contains('上午') || s.contains('透早') || s.contains('頂晡') || s.contains('頂晝');

    final timeMatch = RegExp(r'([0-9零一二三四五六七八九十兩]+)\s*[點点時:]\s*([0-9零一二三四五六七八九十兩半]+)?\s*分?').firstMatch(s);
    if (timeMatch != null) {
      var h = _parseChineseNumber(timeMatch.group(1)!) ?? 12;
      var m = 0;
      final mPart = timeMatch.group(2);
      if (mPart != null) {
        if (mPart.contains('半')) {
          m = 30;
        } else {
          m = _parseChineseNumber(mPart) ?? 0;
        }
      }
      if (isPM && h < 12) h += 12;
      if (isEarly && h == 12) h = 0;
      return (h.clamp(0, 23), m.clamp(0, 59));
    }

    return (12, 0);
  }

  /// 中文數字解析
  static int? _parseChineseNumber(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final direct = int.tryParse(t);
    if (direct != null) return direct;

    final clean = t
        .replaceAll('廿', '二十')
        .replaceAll('念', '二十')
        .replaceAll('卅', '三十');

    if (clean == '半') return 30;

    int total = 0;
    int temp = 0;
    for (int i = 0; i < clean.length; i++) {
      final char = clean[i];
      if (_cnDigits.containsKey(char)) {
        temp = _cnDigits[char]!;
      } else if (char == '十') {
        if (temp == 0) temp = 1;
        total += temp * 10;
        temp = 0;
      } else if (char == '百') {
        if (temp == 0) temp = 1;
        total += temp * 100;
        temp = 0;
      } else if (char == '千') {
        if (temp == 0) temp = 1;
        total += temp * 1000;
        temp = 0;
      }
    }
    total += temp;
    return total > 0 ? total : null;
  }

  /// 解析四位連讀中文年份
  static int? _parseChineseYearDigits(String text) {
    var numStr = '';
    for (int i = 0; i < text.length; i++) {
      final c = text[i];
      if (_cnDigits.containsKey(c)) {
        numStr += _cnDigits[c].toString();
      } else {
        return null;
      }
    }
    return int.tryParse(numStr);
  }
}
