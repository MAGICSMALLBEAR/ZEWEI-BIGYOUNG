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
  final String languageDetected; // '國語', '台語（閩南語）', '英文 (English)'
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

  bool get hasValidCalendarDate =>
      year != null &&
      month != null &&
      day != null &&
      zw.isValidSolarDate(year!, month!, day!);

  bool get isValid => hasValidCalendarDate && (error == null || error!.isEmpty);

  DateTime? get solarDate => hasValidCalendarDate ? DateTime(year!, month!, day!) : null;

  String get timeString =>
      '${(hour ?? 12).toString().padLeft(2, '0')}:${(minute ?? 0).toString().padLeft(2, '0')}';

  List<String> get missingFields {
    final missing = <String>[];
    if (year == null) missing.add('出生年（西元或民國）');
    if (month == null) missing.add('出生月');
    if (day == null) missing.add('出生日（幾號）');
    return missing;
  }

  String get diagnosticMessage {
    if (isValid) return summary;
    if (error != null && error!.isNotEmpty) return error!;
    if (year != null && month != null && day != null && !hasValidCalendarDate) {
      return '日期不存在或超出 1600–2600 年（$year年$month月$day日），請確認後重試。';
    }
    final missing = missingFields;
    if (missing.isNotEmpty) {
      final captured = <String>[];
      if (year != null) captured.add('$year年');
      if (month != null) captured.add('$month月');
      if (day != null) captured.add('$day日');
      if (hour != null) captured.add(timeString);
      captured.add('$gender命');
      final capStr = captured.isNotEmpty ? '已辨識到：${captured.join('、')}，但' : '';
      return '$capStr缺少【${missing.join('、')}】，請在語句中補齊（例如「1990年7月12日 下午3點 男」）。';
    }
    return '未能成功解析生辰，請再次嘗試或使用手動輸入。';
  }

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
    '零': 0,
    '〇': 0,
    'O': 0,
    'o': 0,
    '0': 0,
    '一': 1,
    '壹': 1,
    '1': 1,
    '二': 2,
    '貳': 2,
    '兩': 2,
    '2': 2,
    '三': 3,
    '參': 3,
    '3': 3,
    '四': 4,
    '肆': 4,
    '4': 4,
    '五': 5,
    '伍': 5,
    '5': 5,
    '六': 6,
    '陸': 6,
    '6': 6,
    '七': 7,
    '柒': 7,
    '7': 7,
    '八': 8,
    '捌': 8,
    '8': 8,
    '九': 9,
    '玖': 9,
    '9': 9,
  };

  /// 時辰地支對照預設時間（依序比對，較長的「早子／夜子／晚子」須排在「子」前面）。
  /// 單說「子時」排當天 0 點：若排 23 點，門派設「晚子時隔日」時日期會多跳一天。
  static const Map<String, int> _zhiHours = {
    '早子': 0,
    '夜子': 23,
    '晚子': 23,
    '子': 0,
    '丑': 2,
    '寅': 4,
    '卯': 6,
    '辰': 8,
    '巳': 10,
    '午': 12,
    '未': 14,
    '申': 16,
    '酉': 18,
    '戌': 20,
    '亥': 22,
  };

  /// 「閏」字且該年確實閏這個月才算閏月，避免把不存在的閏月送進換算
  static bool _isLeap(String raw, int year, int month) =>
      raw.contains('閏') && zw.leapMonthOf(year) == month;

  /// 性別判斷前先拿掉含「女／男」但不是性別的詞（例如宮名「子女」）
  static String _stripGenderNoise(String raw) =>
      raw.replaceAll('子女', '').replaceAll('男女', '');

  /// 英文月份縮寫對照
  static const Map<String, int> _enMonths = {
    'january': 1,
    'jan': 1,
    'february': 2,
    'feb': 2,
    'march': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'may': 5,
    'june': 6,
    'jun': 6,
    'july': 7,
    'jul': 7,
    'august': 8,
    'aug': 8,
    'september': 9,
    'sep': 9,
    'sept': 9,
    'october': 10,
    'oct': 10,
    'november': 11,
    'nov': 11,
    'december': 12,
    'dec': 12,
  };

  /// 核心解析進入點
  /// [preferredLang]: 'auto', 'zh', 'tw', 'en'
  static BirthParseResult parse(String text, {String preferredLang = 'auto'}) {
    final clean = text.trim();
    if (clean.isEmpty) {
      return BirthParseResult(
        languageDetected: '未知',
        rawText: text,
        error: '語音辨識內容為空',
      );
    }

    if (preferredLang == 'en') {
      return _parseEnglish(clean);
    } else if (preferredLang == 'tw') {
      return _parseTaiwanese(clean);
    } else if (preferredLang == 'zh') {
      return _parseMandarin(clean);
    }

    // preferredLang == 'auto'
    final isEn = _detectEnglish(clean);
    final isTw = _detectTaiwanese(clean);

    if (isEn) {
      return _parseEnglish(clean);
    } else if (isTw) {
      return _parseTaiwanese(clean);
    } else {
      return _parseMandarin(clean);
    }
  }

  static bool _detectEnglish(String s) {
    final lower = s.toLowerCase();
    for (final m in _enMonths.keys) {
      if (RegExp('\\b$m\\b').hasMatch(lower)) return true;
    }
    if (RegExp(
            r'\b(am|pm|a\.m\.|p\.m\.|male|female|born|o\x27clock|boy|girl|man|woman|hour|year)\b')
        .hasMatch(lower)) {
      return true;
    }
    final enWords = RegExp(r'[a-zA-Z]{3,}');
    return enWords.hasMatch(s);
  }

  static bool _detectTaiwanese(String s) {
    final twWords = [
      '千九百',
      '頂晡',
      '下晡',
      '頂晝',
      '下晝',
      '中晝',
      '日晝',
      '暗暝',
      '暗時',
      '半暝',
      '透早',
      '早起',
      '查埔',
      '查某',
      '查甫',
      '查母',
      '查富',
      '柴埔',
      '後生',
      '細妹',
      '落南',
      '做忌',
      '點半',
      '點鐘',
      '暗頭',
      '深更'
    ];
    return twWords.any((w) => s.contains(w));
  }

  /// ================= 國語 (Mandarin) 解析 =================
  static BirthParseResult _parseMandarin(String s) {
    final raw = s;
    final isLunar =
        raw.contains('農曆') || raw.contains('陰曆') || raw.contains('舊曆');
    final gender = _extractGender(_stripGenderNoise(raw));

    final year = _extractYear(raw);
    final month = _extractMonth(raw);
    final day = _extractDay(raw);
    final timeRes = _extractTime(raw);

    // 處理農曆換算
    if (isLunar && year != null && month != null && day != null) {
      try {
        final solar = zw.solarFromLunar(year, month, day, leap: _isLeap(raw, year, month));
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
      } catch (_) {
        return BirthParseResult(
          year: year,
          month: month,
          day: day,
          hour: timeRes.$1,
          minute: timeRes.$2,
          gender: gender,
          isLunar: true,
          languageDetected: '國語（農曆換算）',
          rawText: s,
          error: '農曆日期無效或該年無此閏月，請確認後重試。',
        );
      }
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
    final raw = s.trim();
    final isLunar =
        raw.contains('農曆') || raw.contains('陰曆') || raw.contains('舊曆');
    final gender = _extractTaiwaneseGender(_stripGenderNoise(raw));

    final year = _extractYear(raw);
    final month = _extractMonth(raw);
    final day = _extractDay(raw);
    final (hour, minute) = _extractTaiwaneseTime(raw);

    // 處理農曆換算
    if (isLunar && year != null && month != null && day != null) {
      try {
        final solar = zw.solarFromLunar(year, month, day, leap: _isLeap(raw, year, month));
        return BirthParseResult(
          year: solar.year,
          month: solar.month,
          day: solar.day,
          hour: hour,
          minute: minute,
          gender: gender,
          isLunar: true,
          languageDetected: '台語（農曆換算）',
          rawText: s,
        );
      } catch (_) {
        return BirthParseResult(
          year: year,
          month: month,
          day: day,
          hour: hour,
          minute: minute,
          gender: gender,
          isLunar: true,
          languageDetected: '台語（農曆換算）',
          rawText: s,
          error: '農曆日期無效或該年無此閏月，請確認後重試。',
        );
      }
    }

    return BirthParseResult(
      year: year,
      month: month,
      day: day,
      hour: hour,
      minute: minute,
      gender: gender,
      isLunar: isLunar,
      languageDetected: '台語（閩南語）',
      rawText: s,
    );
  }

  /// ================= 英文 (English) 解析 =================
  static BirthParseResult _parseEnglish(String s) {
    final raw = s.trim();
    final lower = raw.toLowerCase();

    // 1. 性別判斷
    var gender = '男';
    if (RegExp(r'\b(female|woman|girl|lady|f)\b').hasMatch(lower)) {
      gender = '女';
    } else if (RegExp(r'\b(male|man|boy|guy|gentleman|m)\b').hasMatch(lower)) {
      gender = '男';
    }

    int? year;
    int? month;
    int? day;

    // 2. 優先處理標準日期格式 (ISO / Slash / Dot)
    // 格式 A: YYYY-MM-DD 或 YYYY/MM/DD 或 YYYY.MM.DD
    final isoMatch =
        RegExp(r'\b(19\d{2}|20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b')
            .firstMatch(lower);
    if (isoMatch != null) {
      year = int.tryParse(isoMatch.group(1)!);
      month = int.tryParse(isoMatch.group(2)!);
      day = int.tryParse(isoMatch.group(3)!);
    } else {
      // 格式 B: MM/DD/YYYY 或 DD/MM/YYYY
      final slashMatch =
          RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](19\d{2}|20\d{2})\b')
              .firstMatch(lower);
      if (slashMatch != null) {
        final part1 = int.tryParse(slashMatch.group(1)!) ?? 1;
        final part2 = int.tryParse(slashMatch.group(2)!) ?? 1;
        year = int.tryParse(slashMatch.group(3)!);
        if (part1 > 12 && part2 <= 12) {
          day = part1;
          month = part2;
        } else {
          month = part1;
          day = part2;
        }
      }
    }

    // 3. 自然語言英文月份判斷 (January ~ December, Jan ~ Dec)
    String? matchedMonthKey;
    int? matchedMonthIndex;
    int? matchedMonthLength;
    if (month == null) {
      for (final entry in _enMonths.entries) {
        final m = RegExp('\\b${entry.key}\\b').firstMatch(lower);
        if (m != null) {
          month = entry.value;
          matchedMonthKey = entry.key;
          matchedMonthIndex = m.start;
          matchedMonthLength = entry.key.length;
          break;
        }
      }
    }

    // 4. 自然語言年份判斷 (1900~2099 或口語單詞)
    if (year == null) {
      final yMatch = RegExp(r'\b(19\d{2}|20\d{2})\b').firstMatch(lower);
      if (yMatch != null) {
        year = int.tryParse(yMatch.group(1)!);
      } else {
        year = _parseEnglishSpokenYear(lower);
      }
    }

    // 5. 自然語言日期判斷 (1~31)
    if (day == null && matchedMonthKey != null && matchedMonthIndex != null) {
      // A) 月份後面緊跟著日期：e.g. "July 12", "July 12th", "July 7", "July 7th"
      final afterMonth =
          lower.substring(matchedMonthIndex + matchedMonthLength!);
      final afterMatch = RegExp(r'^\s*[-.,]?\s*(\d{1,2})(?:st|nd|rd|th)?\b')
          .firstMatch(afterMonth);
      if (afterMatch != null) {
        final val = int.tryParse(afterMatch.group(1)!);
        if (val != null && val >= 1 && val <= 31) {
          day = val;
        }
      }

      // B) 日期在月份前面：e.g. "12th July", "12 July", "12th of July"
      if (day == null) {
        final beforeMonth = lower.substring(0, matchedMonthIndex);
        final beforeMatch = RegExp(r'\b(\d{1,2})(?:st|nd|rd|th)?(?:\s+of)?\s*$')
            .firstMatch(beforeMonth);
        if (beforeMatch != null) {
          final val = int.tryParse(beforeMatch.group(1)!);
          if (val != null && val >= 1 && val <= 31) {
            day = val;
          }
        }
      }

      // C) 口語序數詞在月份前後：e.g. "July twelfth", "twelfth of July"
      day ??= _parseEnglishSpokenDay(lower);
    }

    // 6. 時間解析 (Time Extraction)
    int hour = 12;
    int minute = 0;
    bool timeExtracted = false;

    bool? isPM;
    if (RegExp(r'\b(pm|p\.m\.|afternoon|evening|night)\b').hasMatch(lower)) {
      isPM = true;
    } else if (RegExp(r'\b(am|a\.m\.|morning)\b').hasMatch(lower)) {
      isPM = false;
    }

    if (RegExp(r'\bnoon\b').hasMatch(lower)) {
      hour = 12;
      minute = 0;
      timeExtracted = true;
    } else if (RegExp(r'\bmidnight\b').hasMatch(lower)) {
      hour = 0;
      minute = 0;
      timeExtracted = true;
    }

    // 格式 1: 帶冒號或點號的分鐘：4:56 AM / 16:20 / 4:56pm / 4:56 a.m. / 04:56
    if (!timeExtracted) {
      final tColon = RegExp(
              r'\b(\d{1,2})[:.](\d{2})(?::\d{2})?\s*(am|pm|a\.m\.|p\.m\.)?\b')
          .firstMatch(lower);
      if (tColon != null) {
        hour = int.tryParse(tColon.group(1)!) ?? 12;
        minute = int.tryParse(tColon.group(2)!) ?? 0;
        final ampm = tColon.group(3)?.replaceAll('.', '');
        if (ampm == 'pm') isPM = true;
        if (ampm == 'am') isPM = false;
        timeExtracted = true;
      }
    }

    // 格式 2: 語音空格格式（無冒號）："4 56 am" / "4 56 pm" / "at 4 56" / "at 4 56 in the morning"
    if (!timeExtracted) {
      final tSpace = RegExp(
              r'(?:at\s+)?\b([01]?\d|2[0-3])\s+([0-5]\d)\s*(am|pm|a\.m\.|p\.m\.)?\b')
          .firstMatch(lower);
      if (tSpace != null) {
        final hVal = int.tryParse(tSpace.group(1)!);
        final mVal = int.tryParse(tSpace.group(2)!);
        if (hVal != null && mVal != null) {
          hour = hVal;
          minute = mVal;
          final ampm = tSpace.group(3)?.replaceAll('.', '');
          if (ampm == 'pm') isPM = true;
          if (ampm == 'am') isPM = false;
          timeExtracted = true;
        }
      }
    }

    // 格式 3: 單一小時：4 am / 4:00 / 4 o'clock / at 4 in the afternoon
    if (!timeExtracted) {
      final tSimple =
          RegExp(r'\b(\d{1,2})\s*(?:o\x27clock)?\s*(am|pm|a\.m\.|p\.m\.)\b')
              .firstMatch(lower);
      if (tSimple != null) {
        hour = int.tryParse(tSimple.group(1)!) ?? 12;
        minute = 0;
        final ampm = tSimple.group(2)?.replaceAll('.', '');
        if (ampm == 'pm') isPM = true;
        if (ampm == 'am') isPM = false;
        timeExtracted = true;
      }
    }

    // 時段修飾應用
    if (isPM == true && hour < 12) hour += 12;
    if (isPM == false && hour == 12) hour = 0;

    // 7. 如果 day 依然為空，在排除 year 之後尋找剩餘的 1~31 數字
    if (day == null) {
      final dMatch =
          RegExp(r'\b([0-3]?[0-9])(st|nd|rd|th)?\b').allMatches(lower);
      for (final m in dMatch) {
        final val = int.tryParse(m.group(1)!);
        if (val != null && val >= 1 && val <= 31 && val != year) {
          if (timeExtracted &&
              (val == (hour % 12 == 0 ? 12 : hour % 12) ||
                  val == hour ||
                  val == minute)) {
            continue;
          }
          day = val;
          break;
        }
      }
    }

    return BirthParseResult(
      year: year,
      month: month,
      day: day,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
      gender: gender,
      languageDetected: '英文 (English)',
      rawText: s,
    );
  }

  static int? _parseEnglishSpokenYear(String text) {
    if (text.contains('nineteen ninety')) return 1990;
    if (text.contains('nineteen eighty-five') ||
        text.contains('nineteen eighty five')) {
      return 1985;
    }
    if (text.contains('two thousand and four') ||
        text.contains('two thousand four')) {
      return 2004;
    }
    if (text.contains('two thousand')) return 2000;
    if (text.contains('twenty twenty-four') ||
        text.contains('twenty twenty four')) {
      return 2024;
    }
    return null;
  }

  static int? _parseEnglishSpokenDay(String text) {
    const ordinals = {
      'first': 1,
      'second': 2,
      'third': 3,
      'fourth': 4,
      'fifth': 5,
      'sixth': 6,
      'seventh': 7,
      'eighth': 8,
      'ninth': 9,
      'tenth': 10,
      'eleventh': 11,
      'twelfth': 12,
      'thirteenth': 13,
      'fourteenth': 14,
      'fifteenth': 15,
      'sixteenth': 16,
      'seventeenth': 17,
      'eighteenth': 18,
      'nineteenth': 19,
      'twentieth': 20,
      'twenty-first': 21,
      'twenty first': 21,
      'twenty-second': 22,
      'twenty second': 22,
      'twenty-third': 23,
      'twenty third': 23,
      'twenty-fourth': 24,
      'twenty fourth': 24,
      'twenty-fifth': 25,
      'twenty fifth': 25,
      'twenty-sixth': 26,
      'twenty sixth': 26,
      'twenty-seventh': 27,
      'twenty seventh': 27,
      'twenty-eighth': 28,
      'twenty eighth': 28,
      'twenty-ninth': 29,
      'twenty ninth': 29,
      'thirtieth': 30,
      'thirty-first': 31,
      'thirty first': 31,
    };
    for (final entry in ordinals.entries) {
      if (RegExp('\\b${entry.key}\\b').hasMatch(text)) {
        return entry.value;
      }
    }
    return null;
  }

  /// 提取中文/台語通用年份
  static int? _extractYear(String raw) {
    // 0. ISO / 斜線標準格式 YYYY-MM-DD 或 YYYY/MM/DD
    final isoMatch = RegExp(r'\b(19\d{2}|20\d{2})[-/.]\d{1,2}[-/.]\d{1,2}\b')
        .firstMatch(raw);
    if (isoMatch != null) {
      return int.tryParse(isoMatch.group(1)!);
    }

    // 1. 民國判定：民國XX年
    final rocMatch = RegExp(r'民國\s*([0-9零一二三四五六七八九十兩百]+)\s*年?').firstMatch(raw);
    if (rocMatch != null) {
      final rocY = _parseChineseNumber(rocMatch.group(1)!);
      if (rocY != null) return 1911 + rocY;
    }

    // 2. 台語「千九百XX年」或「千九百XX」
    if (raw.contains('千九百')) {
      final after = raw.substring(raw.indexOf('千九百') + 3);
      final mYear = RegExp(r'^([零一二三四五六七八九十兩0-9]{1,4})\s*年').firstMatch(after);
      if (mYear != null) {
        final subY = _parseChineseNumber(mYear.group(1)!);
        if (subY != null) return 1900 + (subY >= 1900 ? subY - 1900 : subY);
      }
      final mNoYear =
          RegExp(r'^([零一二三四五六七八九十兩0-9]{1,4})(?=\s*[月號日上下透暗半中早點分男女查]|$)')
              .firstMatch(after);
      if (mNoYear != null) {
        final subY = _parseChineseNumber(mNoYear.group(1)!);
        if (subY != null) return 1900 + (subY >= 1900 ? subY - 1900 : subY);
      }
    }

    // 3. 兩千 / 二千零幾年
    final twoKMatch =
        RegExp(r'[兩二]千\s*([零〇0-9一二三四五六七八九十兩]*)\s*年?').firstMatch(raw);
    if (twoKMatch != null) {
      final sub = twoKMatch.group(1)!;
      if (sub.isEmpty) return 2000;
      final subY = _parseChineseNumber(sub);
      if (subY != null) return 2000 + subY;
      return 2000;
    }

    // 4. 西元前綴四位數
    final xyMatch = RegExp(r'西元\s*([12][0-9]{3})\s*年?').firstMatch(raw);
    if (xyMatch != null) {
      return int.tryParse(xyMatch.group(1)!);
    }

    // 5. 四位數字西元：1990年 / 2024年 / 1985
    final y4Match = RegExp(r'([12][0-9]{3})\s*年?').firstMatch(raw);
    if (y4Match != null) {
      return int.tryParse(y4Match.group(1)!);
    }

    // 6. 四位漢字連讀：一九八五年 / 二零零零年 / 一九九零
    final cn4Match = RegExp(r'([一二12][零〇O0一二三四五六七八九]{3})\s*年?').firstMatch(raw);
    if (cn4Match != null) {
      return _parseChineseYearDigits(cn4Match.group(1)!);
    }

    // 7. 兩位數民國簡稱：79年 / 85年
    final y2Match =
        RegExp(r'(^|[^\d])([4-9][0-9]|10[0-9])\s*年').firstMatch(raw);
    if (y2Match != null) {
      final rocY = int.tryParse(y2Match.group(2)!);
      if (rocY != null) return 1911 + rocY;
    }
    return null;
  }

  /// 提取月份
  static int? _extractMonth(String raw) {
    // 0. ISO / 斜線格式 YYYY-MM-DD
    final isoMatch =
        RegExp(r'\b[12][0-9]{3}[-/.](\d{1,2})[-/.]\d{1,2}\b').firstMatch(raw);
    if (isoMatch != null) {
      return int.tryParse(isoMatch.group(1)!);
    }

    // 1. 帶「月」
    final mMatch = RegExp(r'([0-9零一二三四五六七八九十兩]+)\s*月').firstMatch(raw);
    if (mMatch != null) {
      return _parseChineseNumber(mMatch.group(1)!);
    } else if (raw.contains('正月')) {
      return 1;
    } else if (raw.contains('臘月')) {
      return 12;
    } else if (raw.contains('冬月')) {
      return 11;
    }
    return null;
  }

  /// 提取日期
  static int? _extractDay(String raw) {
    // 0. ISO / 斜線格式 YYYY-MM-DD
    final isoMatch =
        RegExp(r'\b[12][0-9]{3}[-/.]\d{1,2}[-/.](\d{1,2})\b').firstMatch(raw);
    if (isoMatch != null) {
      return int.tryParse(isoMatch.group(1)!);
    }

    // 1. 帶「日/號/号」
    final dMatch = RegExp(r'([0-9零一二三四五六七八九十廿念卅兩]+)\s*[日號号]').firstMatch(raw);
    if (dMatch != null) {
      return _parseChineseNumber(dMatch.group(1)!);
    }
    // 2. 農曆初幾：初一 ~ 初十
    final chuMatch = RegExp(r'初\s*([一二三四五六七八九十1-9])').firstMatch(raw);
    if (chuMatch != null) {
      return _parseChineseNumber(chuMatch.group(1)!);
    }
    // 3. 口語沒說「日/號」：在「月」後面直接接日期（例如「七月十二下晡」、「八月十五午時」）
    final afterMonthMatch = RegExp(
            r'月\s*([0-9零一二三四五六七八九十廿念卅兩]{1,3})(?=\s*[$^\s上下透暗半中早點分男女查子丑寅卯辰巳午未申酉戌亥時]|$)')
        .firstMatch(raw);
    if (afterMonthMatch != null) {
      final val = _parseChineseNumber(afterMonthMatch.group(1)!);
      if (val != null && val >= 1 && val <= 31) {
        return val;
      }
    }
    return null;
  }

  /// 提取性別（國語）
  static String _extractGender(String s) {
    final lower = s.toLowerCase();
    if (s.contains('女') ||
        s.contains('陰女') ||
        s.contains('坤造') ||
        s.contains('小姐') ||
        s.contains('妹') ||
        s.contains('姐') ||
        s.contains('查某') ||
        s.contains('查母') ||
        lower.contains('female')) {
      return '女';
    }
    return '男';
  }

  /// 提取性別（台語）
  static String _extractTaiwaneseGender(String raw) {
    final lower = raw.toLowerCase();
    // 女性：查某、查母、查姆、茶某、查某人、查某囡仔、細妹、女、坤造、小姐
    if (raw.contains('查某') ||
        raw.contains('查母') ||
        raw.contains('查姆') ||
        raw.contains('茶某') ||
        raw.contains('細妹') ||
        raw.contains('女') ||
        raw.contains('坤造') ||
        raw.contains('小姐') ||
        lower.contains('female')) {
      return '女';
    }
    // 男性：查埔、查甫、查富、柴埔、查埔人、後生、後生仔、男、乾造、先生
    if (raw.contains('查埔') ||
        raw.contains('查甫') ||
        raw.contains('查富') ||
        raw.contains('柴埔') ||
        raw.contains('後生') ||
        raw.contains('男') ||
        raw.contains('乾造') ||
        raw.contains('先生') ||
        lower.contains('male')) {
      return '男';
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

    final isPM = s.contains('下午') ||
        s.contains('晚上') ||
        s.contains('傍晚') ||
        s.contains('下晡') ||
        s.contains('暗時') ||
        s.contains('下晝');
    final isEarly = s.contains('凌晨') ||
        s.contains('清晨') ||
        s.contains('早上') ||
        s.contains('上午') ||
        s.contains('透早') ||
        s.contains('頂晡') ||
        s.contains('頂晝');

    // 格式 A: 冒號時間 4:56 / 16:56
    final colonMatch = RegExp(
            r'\b([01]?\d|2[0-3])[:.]([0-5]\d)\s*(am|pm|a\.m\.|p\.m\.)?\b',
            caseSensitive: false)
        .firstMatch(s);
    if (colonMatch != null) {
      var h = int.tryParse(colonMatch.group(1)!) ?? 12;
      final m = int.tryParse(colonMatch.group(2)!) ?? 0;
      final ampm = colonMatch.group(3)?.toLowerCase().replaceAll('.', '');
      if (ampm == 'pm' && h < 12) h += 12;
      if (ampm == 'am' && h == 12) h = 0;
      if (isPM && h < 12) h += 12;
      if (isEarly && h == 12) h = 0;
      return (h.clamp(0, 23), m.clamp(0, 59));
    }

    // 格式 B: 中文時間
    final timeMatch =
        RegExp(r'([0-9零一二三四五六七八九十兩]+)\s*[點点時:]\s*([0-9零一二三四五六七八九十兩半]+)?\s*分?')
            .firstMatch(s);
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

  /// 提取台語時辰或具體時間
  static (int, int) _extractTaiwaneseTime(String s) {
    for (final entry in _zhiHours.entries) {
      if (s.contains('${entry.key}時')) {
        return (entry.value, 0);
      }
    }

    final isPM = s.contains('下晡') ||
        s.contains('下晝') ||
        s.contains('下半晝') ||
        s.contains('下半工') ||
        s.contains('下半天') ||
        s.contains('下午') ||
        s.contains('暗頭仔') ||
        s.contains('暗頭') ||
        s.contains('暗時') ||
        s.contains('暗暝') ||
        s.contains('晚暝') ||
        s.contains('晚上') ||
        s.contains('傍晚');

    final isEarly = s.contains('透早') ||
        s.contains('早起') ||
        s.contains('頂晡') ||
        s.contains('頂晝') ||
        s.contains('頂半晝') ||
        s.contains('早上') ||
        s.contains('上午') ||
        s.contains('清晨') ||
        s.contains('凌晨');

    final isMidnight = s.contains('半暝') || s.contains('深更');
    final isNoon = s.contains('中晝') || s.contains('日晝') || s.contains('中午');

    // 格式 A: 冒號時間 4:56 / 16:56 / 04:56
    final colonMatch =
        RegExp(r'\b([01]?\d|2[0-3])[:.]([0-5]\d)\b').firstMatch(s);
    if (colonMatch != null) {
      var h = int.tryParse(colonMatch.group(1)!) ?? 12;
      final m = int.tryParse(colonMatch.group(2)!) ?? 0;
      if (isPM && h < 12) h += 12;
      if (isEarly && h == 12) h = 0;
      if (isMidnight && h >= 12) h -= 12;
      return (h.clamp(0, 23), m.clamp(0, 59));
    }

    // 格式 B: 中文時間「四點五十六」、「4點56分」、「4點半」、「四點」
    final timeMatch = RegExp(
      r'([0-9零一二三四五六七八九十兩]+)\s*[點点時:]\s*([0-9零一二三四五六七八九十兩半]+)?\s*分?',
    ).firstMatch(s);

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
      if (isMidnight && h >= 12) h -= 12;
      if (isNoon && h < 12 && h > 0) {
        if (h <= 2) h += 12;
      }
      return (h.clamp(0, 23), m.clamp(0, 59));
    }

    if (isNoon) return (12, 0);
    if (isMidnight) return (0, 0);

    return (12, 0);
  }

  /// 中文數字解析
  static int? _parseChineseNumber(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final direct = int.tryParse(t);
    if (direct != null) return direct;

    final clean =
        t.replaceAll('廿', '二十').replaceAll('念', '二十').replaceAll('卅', '三十');

    if (clean == '半') return 30;
    if (clean == '零' || clean == '〇' || clean == '0') return 0;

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
    return total >= 0 ? total : null;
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
