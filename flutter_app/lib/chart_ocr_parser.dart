/// 他家命盤文字解析：把其他排盤軟體的截圖文字（OCR 或使用者貼上）讀成生辰欄位，
/// 再用本 App 的曆法與排盤反過來驗證。
///
/// 兩層分工：
/// - [ChartOcrParser] 只負責「讀」：每個欄位不是讀到就是沒有，不填預設值，
///   推測來的（例如只看到一個「女」字）標 inferred。
/// - [ChartOcrResolver] 負責「算與驗」：干支年定年、農曆換國曆、國農曆交叉驗算、
///   時間與時辰比對，以及用排出來的盤比對截圖上的五行局、命主身主、命宮干支。
library;

import 'dart:convert';
import 'dart:math' as math;

import 'shensha.dart' as ss;
import 'ziwei.dart' as zw;

/// 一個辨識到的欄位：值、取自原文的片段，以及是否為推測
class OcrField<T> {
  const OcrField(this.value, this.source, {this.inferred = false});
  final T value;
  final String source;
  final bool inferred;
}

/// 截圖上的農曆生日；年可能只有干支（[year] 為 null、[yearGz] 有值）
class OcrLunar {
  const OcrLunar({this.year, this.yearGz, required this.month, required this.day, this.leap = false});
  final int? year;
  final String? yearGz;
  final int month, day;
  final bool leap;

  String get label {
    final y = year != null ? '$year${yearGz != null ? '（$yearGz）' : ''}' : (yearGz ?? '？');
    return '$y年${leap ? '閏' : ''}${ChartOcrParser.lunarMonthName(month)}${ChartOcrParser.lunarDayName(day)}';
  }
}

class ChartOcrReading {
  const ChartOcrReading({
    required this.text,
    this.solar,
    this.clock,
    this.hourZhi,
    this.lateZi = false,
    this.lunar,
    this.gender,
    this.yinYang,
    this.yearGz,
    this.bureau,
    this.mingZhu,
    this.shenZhu,
    this.mingZhi,
    this.shenZhi,
    this.name,
    this.place,
    this.palaceMainStars = const {},
    this.notes = const [],
  });

  /// 正規化後的文字（全形轉半形、簡轉繁、常見 OCR 錯字修正）
  final String text;
  final OcrField<DateTime>? solar;
  final OcrField<(int, int)>? clock;
  final OcrField<int>? hourZhi;

  /// 文字明寫「晚子／夜子」
  final bool lateZi;
  final OcrField<OcrLunar>? lunar;
  final OcrField<String>? gender;

  /// 「陽男／陰女」的陰陽字
  final String? yinYang;
  final String? yearGz;
  final String? bureau, mingZhu, shenZhu;
  final int? mingZhi, shenZhi;
  final String? name, place;

  /// 各宮主星（地支索引 → 主星）；純文字無法可靠分宮，由 AI 視覺辨識等外部來源填入
  final Map<int, List<String>> palaceMainStars;
  final List<String> notes;

  /// 截圖上可拿來反向驗證盤面的欄位數
  int get observedCount =>
      [yearGz ?? lunar?.value.yearGz, yinYang, bureau, mingZhu, shenZhu, mingZhi, shenZhi]
          .where((v) => v != null)
          .length +
      palaceMainStars.length;

  bool get isEmpty => solar == null && lunar == null && clock == null && hourZhi == null && gender == null;

  /// 併入 AI 看圖讀到的各宮主星與命宮／身宮位置（文字裡已有命宮、身宮時以文字為準）
  ChartOcrReading withAi(ChartAiReading ai) => ChartOcrReading(
        text: text,
        solar: solar,
        clock: clock,
        hourZhi: hourZhi,
        lateZi: lateZi,
        lunar: lunar,
        gender: gender,
        yinYang: yinYang,
        yearGz: yearGz,
        bureau: bureau,
        mingZhu: mingZhu,
        shenZhu: shenZhu,
        mingZhi: mingZhi ?? ai.mingZhi,
        shenZhi: shenZhi ?? ai.shenZhi,
        name: name,
        place: place,
        palaceMainStars: ai.palaceMainStars,
        notes: [...notes, ...ai.notes],
      );
}

/// AI 看圖辨識的結果：照抄的生辰文字、各宮主星（地支索引）、命宮／身宮位置
class ChartAiReading {
  const ChartAiReading({
    required this.center,
    this.palaceMainStars = const {},
    this.mingZhi,
    this.shenZhi,
    this.unreadable = '',
    this.notes = const [],
  });
  final String center;
  final Map<int, List<String>> palaceMainStars;
  final int? mingZhi, shenZhi;
  final String unreadable;
  final List<String> notes;
}

/// 給 AI 的看圖指示：只照抄、不推算；換算與驗證交給 [ChartOcrParser] 與 [ChartOcrResolver]。
/// 與 PWA mobile/chart_ocr.js 的 AI_PROMPT 逐字相同（測試比對）。
const chartAiPrompt = '''你是紫微斗數命盤截圖的抄寫員。請只照抄圖片上看得到的文字，不要推算、不要換算、不要補上圖上沒有的內容。
只輸出一個 JSON 物件，不要其他文字，格式如下：
{"center": "生辰資料逐行照抄", "palaces": [{"branch": "子", "name": "命宮", "stars": ["紫微"]}], "unreadable": ""}
規則：
1. center：生辰資料區（通常在中宮或側欄）逐行照抄，每項一行並保留原本的標籤，例如姓名、性別或陰陽男女、國曆／陽曆、農曆、時辰或時間、五行局、命主、身主、命宮干支。
2. palaces：十二宮每格一項。branch 填該格的地支（子丑寅卯辰巳午未申酉戌亥），通常印在格子角落的干支裡；看不出地支的格子不要列。name 填格子上的宮名，身宮所在的格子在宮名後加「・身」。
3. stars 只列十四主星：紫微、天機、太陽、武曲、天同、廉貞、天府、太陰、貪狼、巨門、天相、天梁、七殺、破軍。空宮給空陣列；括號或「借」字標示的借星不要列。
4. 看不清楚或不確定的字寫進 unreadable，不要猜；都看得清楚就給空字串。
5. 圖片如果不是紫微斗數命盤，center 給空字串，unreadable 說明原因。''';


class ChartOcrParser {
  static const _gan = '甲乙丙丁戊己庚辛壬癸';
  static const _zhi = '子丑寅卯辰巳午未申酉戌亥';

  static const solarLabels = ['國曆', '陽曆', '公曆', '西曆', '新曆'];
  static const lunarLabels = ['農曆', '陰曆', '舊曆', '夏曆'];
  static const _stopLabels = [
    ...solarLabels, ...lunarLabels, //
    '性別', '命主', '身主', '五行局', '命宮', '身宮', '出生地', '姓名', '八字', '四柱', '真太陽時', '虛歲', '年齡',
  ];

  /// 簡體與異體字（OCR 常見）對應繁體
  static const _fold = {
    '农': '農', '历': '曆', '歷': '曆', '阳': '陽', '阴': '陰', '闰': '閏', '时': '時', '国': '國',
    '宫': '宮', '贞': '貞', '机': '機', '贪': '貪', '门': '門', '杀': '殺', '军': '軍', '禄': '祿',
    '铃': '鈴', '腊': '臘', '别': '別', '号': '號', '点': '點', '两': '兩', '岁': '歲',
    '戍': '戌', // 「戍」不會出現在命盤上，幾乎都是「戌」看錯
  };

  /// 全形轉半形、簡轉繁、常見錯字修正
  static String normalize(String input) {
    final sb = StringBuffer();
    for (final r in input.runes) {
      if (r == 0x3000) {
        sb.write(' ');
      } else if (r >= 0xFF01 && r <= 0xFF5E) {
        sb.writeCharCode(r - 0xFEE0);
      } else {
        final c = String.fromCharCode(r);
        sb.write(_fold[c] ?? c);
      }
    }
    // 「巳」常被看成「已／己」；時辰位置不會出現這兩字
    return sb.toString().replaceAll('已時', '巳時').replaceAll('己時', '巳時');
  }

  static ChartOcrReading parse(String input) {
    final t = normalize(input);
    final notes = <String>[];
    final solarSeg = _segment(t, solarLabels);
    final lunarSeg = _segment(t, lunarLabels);

    // 國曆：有標籤就只看標籤後面；沒有任何曆別標籤時，才拿全文找數字日期（標為推測）
    OcrField<DateTime>? solar;
    int solarEnd = 0;
    if (solarSeg != null) {
      final m = _solarDate(solarSeg.text);
      if (m != null) {
        solar = OcrField(m.$1, m.$2, inferred: m.$4);
        solarEnd = m.$3;
      }
    } else if (lunarSeg == null) {
      final m = _solarDate(t);
      if (m != null) {
        solar = OcrField(m.$1, m.$2, inferred: true);
        notes.add('文字沒有寫「國曆／陽曆」，暫把「${m.$2}」當國曆');
      }
    }

    // 農曆
    OcrField<OcrLunar>? lunar;
    if (lunarSeg != null) {
      lunar = _lunarDate(lunarSeg.text);
    } else if (solarSeg == null) {
      final l = _lunarDate(t);
      if (l != null && (l.source.contains(RegExp('[正冬臘初廿卅閏]')) || l.value.yearGz != null)) {
        lunar = OcrField(l.value, l.source, inferred: true);
      }
    }

    // 時間：先找國曆日期後面，再找農曆段，最後全文只認「時:分」
    final clock = _clock(solarSeg?.text.substring(solarEnd) ?? '') ??
        (lunarSeg != null ? _clock(lunarSeg.text) : null) ??
        _clock(t, colonOnly: true);

    final (hourZhi, lateZi) = _hourZhi(t, lunarSeg?.text);
    final (gender, yinYang, genderNote) = _gender(t);
    if (genderNote != null) notes.add(genderNote);

    String? yearGz = lunar?.value.yearGz;
    if (yearGz == null) {
      final m = RegExp('([$_gan][$_zhi])\\s*年').firstMatch(t);
      yearGz = m?.group(1);
    }

    String? bureau;
    final bm = RegExp(r'([水木金土火])\s*([二三四五六23456])\s*局').firstMatch(t);
    if (bm != null) {
      final n = '二三四五六'.contains(bm.group(2)!) ? bm.group(2)! : '二三四五六'[int.parse(bm.group(2)!) - 2];
      final b = '${bm.group(1)}$n局';
      if (zw.bureauNum.containsKey(b)) {
        bureau = b;
      } else {
        notes.add('「${bm.group(0)}」不是有效的五行局（應為水二、木三、金四、土五、火六），可能有字看錯，略過不比對');
      }
    }

    final mingZhu = _starAfter(t, '命主', ss.mingZhuByZhi.toSet());
    final shenZhu = _starAfter(t, '身主', ss.shenZhuByZhi.toSet());
    final mingZhi = _palaceZhi(t, '命宮');
    final shenZhi = _palaceZhi(t, '身宮');
    final name = RegExp(r'姓名\s*:?\s*([^\s:,，;；()]{1,8})').firstMatch(t)?.group(1);
    final place = RegExp(r'出生地點?\s*:?\s*([^\s:,，;；()]{1,16})').firstMatch(t)?.group(1);

    return ChartOcrReading(
      text: t,
      solar: solar,
      clock: clock,
      hourZhi: hourZhi,
      lateZi: lateZi,
      lunar: lunar,
      gender: gender,
      yinYang: yinYang,
      yearGz: yearGz,
      bureau: bureau,
      mingZhu: mingZhu,
      shenZhu: shenZhu,
      mingZhi: mingZhi,
      shenZhi: shenZhi,
      name: name,
      place: place,
      notes: notes,
    );
  }

  /// 標籤後面到下一個標籤（最多 60 字）的片段
  static ({String text})? _segment(String t, List<String> labels) {
    var best = -1, len = 0;
    for (final l in labels) {
      final i = t.indexOf(l);
      if (i >= 0 && (best < 0 || i < best)) {
        best = i;
        len = l.length;
      }
    }
    if (best < 0) return null;
    final start = best + len;
    var end = (start + 60).clamp(0, t.length);
    for (final l in _stopLabels) {
      final i = t.indexOf(l, start);
      if (i >= 0 && i < end) end = i;
    }
    return (text: t.substring(start, end).replaceFirst(RegExp(r'^[\s:：]+'), ''));
  }

  /// 數字日期：回傳（日期, 原文, 結束位置, 是否推測民國）
  static (DateTime, String, int, bool)? _solarDate(String s) {
    final re = RegExp(r'(西元|民國)?\s*(\d{1,4})\s*(?:年|/|-|\.)\s*(\d{1,2})\s*(?:月|/|-|\.)\s*(\d{1,2})\s*(?:日|號)?');
    for (final m in re.allMatches(s)) {
      final prefix = m.group(1);
      final ys = m.group(2)!;
      if (prefix == null && ys.length == 1) continue;
      var y = int.parse(ys);
      var guessed = false;
      if (prefix == '民國' || ys.length <= 3) {
        guessed = prefix == null;
        y += 1911;
      }
      final mo = int.parse(m.group(3)!), d = int.parse(m.group(4)!);
      final date = _validDate(y, mo, d);
      if (date != null) return (date, m.group(0)!.trim(), m.end, guessed);
    }
    return null;
  }

  static DateTime? _validDate(int y, int m, int d) {
    if (y < 1600 || y > 2600 || m < 1 || m > 12 || d < 1) return null;
    final dt = DateTime(y, m, d);
    return dt.month == m && dt.day == d ? dt : null;
  }

  static OcrField<(int, int)>? _clock(String s, {bool colonOnly = false}) {
    final sep = colonOnly ? ':' : '(?::|時|點)';
    final re = RegExp('(上午|下午|早上|晚上|凌晨|中午|AM|PM|am|pm)?\\s*(?<!\\d)([01]?\\d|2[0-3])\\s*$sep\\s*([0-5]?\\d)?\\s*(?:分)?\\s*(AM|PM|am|pm)?');
    for (final m in re.allMatches(s)) {
      // 「4時」後面若接時辰字（例如「卯時」的前一字）不算；分鐘缺省時須是「時／點」
      if (m.group(3) == null && colonOnly) continue;
      var h = int.parse(m.group(2)!);
      final min = int.tryParse(m.group(3) ?? '') ?? 0;
      final ap = (m.group(1) ?? m.group(4) ?? '').toUpperCase();
      if ((ap == 'PM' || ap == '下午' || ap == '晚上') && h < 12) h += 12;
      if ((ap == 'AM' || ap == '凌晨' || ap == '早上' || ap == '上午') && h == 12) h = 0;
      return OcrField((h, min), m.group(0)!.trim());
    }
    return null;
  }

  /// 時辰地支；同時回傳是否寫明「晚子／夜子」
  static (OcrField<int>?, bool) _hourZhi(String t, String? lunarSeg) {
    final labeled = RegExp('(?:時辰|生時)\\s*:?\\s*(早子|晚子|夜子|[$_zhi])').firstMatch(t);
    final plain = RegExp('(早子|晚子|夜子|[$_zhi])時');
    final m = labeled ?? (lunarSeg != null ? plain.firstMatch(lunarSeg) : null) ?? plain.firstMatch(t);
    if (m == null) return (null, false);
    final z = m.group(1)!;
    final late = z == '晚子' || z == '夜子';
    return (OcrField(_zhi.indexOf(z.substring(z.length - 1)), m.group(0)!), late);
  }

  /// 性別：先看明確寫法（陽男、乾造、性別：女、女命），都沒有才看孤立的男／女字
  static (OcrField<String>?, String?, String?) _gender(String t) {
    final hits = <String, String>{}; // 性別 → 原文
    String? yinYang;
    for (final m in RegExp(r'(?<!太)([陰陽])\s*([男女])').allMatches(t)) {
      yinYang ??= m.group(1);
      hits.putIfAbsent(m.group(2)!, () => m.group(0)!);
    }
    for (final m in RegExp(r'(乾造|乾命|坤造|坤命)').allMatches(t)) {
      hits.putIfAbsent(m.group(1)!.startsWith('乾') ? '男' : '女', () => m.group(0)!);
    }
    for (final m in RegExp(r'性別\s*:?\s*([男女])').allMatches(t)) {
      hits.putIfAbsent(m.group(1)!, () => m.group(0)!);
    }
    for (final m in RegExp(r'([男女])命').allMatches(t)) {
      hits.putIfAbsent(m.group(1)!, () => m.group(0)!);
    }
    final lower = t.toLowerCase();
    if (RegExp(r'\bfemale\b').hasMatch(lower)) hits.putIfAbsent('女', () => 'female');
    if (RegExp(r'\bmale\b').hasMatch(lower)) hits.putIfAbsent('男', () => 'male');
    if (hits.length == 1) {
      final e = hits.entries.first;
      return (OcrField(e.key, e.value), yinYang, null);
    }
    if (hits.length > 1) {
      return (null, yinYang, '性別寫法互相矛盾（${hits.values.join('、')}），請手動選擇');
    }
    final loose = t.replaceAll(RegExp('子女|男女|兒女|女兒|婦女'), '');
    final hasM = loose.contains('男'), hasF = loose.contains('女');
    if (hasM != hasF) return (OcrField(hasM ? '男' : '女', hasM ? '男' : '女', inferred: true), yinYang, null);
    return (null, yinYang, null);
  }

  static OcrField<OcrLunar>? _lunarDate(String s) {
    int? year;
    String? gz;
    var pos = 0;
    final y4 = RegExp(r'(\d{4})\s*年').firstMatch(s);
    final roc = RegExp(r'民國\s*(\d{1,3})\s*年').firstMatch(s);
    final y3 = RegExp(r'(?<!\d)(\d{2,3})\s*年').firstMatch(s);
    final gzm = RegExp('([$_gan][$_zhi])\\s*年').firstMatch(s);
    if (y4 != null) {
      year = int.parse(y4.group(1)!);
      pos = y4.end;
    } else if (roc != null) {
      year = int.parse(roc.group(1)!) + 1911;
      pos = roc.end;
    } else if (y3 != null) {
      year = int.parse(y3.group(1)!) + 1911;
      pos = y3.end;
    }
    if (gzm != null) {
      gz = gzm.group(1);
      if (gzm.end > pos) pos = gzm.end;
    }
    // 數字寫法：1990/5/20、79-5-20
    final numeric = RegExp(r'(\d{1,4})\s*[/\-.]\s*(閏)?\s*(\d{1,2})\s*[/\-.]\s*(\d{1,2})').firstMatch(s);
    if (numeric != null && year == null) {
      final ys = numeric.group(1)!;
      year = int.parse(ys) + (ys.length <= 3 ? 1911 : 0);
      final mo = int.parse(numeric.group(3)!), d = int.parse(numeric.group(4)!);
      if (mo >= 1 && mo <= 12 && d >= 1 && d <= 30) {
        return OcrField(OcrLunar(year: year, yearGz: gz, month: mo, day: d, leap: numeric.group(2) != null), numeric.group(0)!);
      }
    }
    final mm = RegExp(r'(閏)?\s*(十一|十二|正|冬|臘|十|[一二三四五六七八九]|\d{1,2})\s*月').allMatches(s, pos).firstOrNull;
    if (mm == null) return null;
    final month = _cnNumber(mm.group(2)!);
    if (month == null || month < 1 || month > 12) return null;
    final rest = s.substring(mm.end);
    final dm = RegExp(r'^\s*(初十|初[一二三四五六七八九]|三十|卅|二十[一二三四五六七八九]?|廿[一二三四五六七八九]?|十[一二三四五六七八九]?|[一二三四五六七八九]|\d{1,2})\s*(?:日|號)?')
        .firstMatch(rest);
    if (dm == null) return null;
    final day = _cnNumber(dm.group(1)!);
    if (day == null || day < 1 || day > 30) return null;
    final sourceStart = [y4?.start, roc?.start, y3?.start, gzm?.start].whereType<int>().fold(mm.start, math.min);
    return OcrField(
      OcrLunar(year: year, yearGz: gz, month: month, day: day, leap: mm.group(1) != null),
      s.substring(sourceStart, mm.end + dm.end).trim(),
    );
  }

  static const _cnDigit = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9};

  static int? _cnNumber(String s) {
    final n = int.tryParse(s);
    if (n != null) return n;
    switch (s) {
      case '正':
        return 1;
      case '冬':
        return 11;
      case '臘':
        return 12;
      case '十':
        return 10;
      case '廿':
        return 20;
      case '卅':
        return 30;
    }
    var v = s.startsWith('初') ? s.substring(1) : s;
    var base = 0;
    for (final (p, b) in [('三十', 30), ('二十', 20), ('廿', 20), ('卅', 30), ('十', 10)]) {
      if (v.startsWith(p)) {
        base = b;
        v = v.substring(p.length);
        break;
      }
    }
    if (v.isEmpty) return base == 0 ? null : base;
    final d = _cnDigit[v];
    return d == null ? null : base + d;
  }

  static String? _starAfter(String t, String label, Set<String> allowed) {
    final m = RegExp('$label星?\\s*:?\\s*([\\u4e00-\\u9fff]{2})').firstMatch(t);
    final s = m?.group(1);
    return s != null && allowed.contains(s) ? s : null;
  }

  /// 「命宮：庚辰」「命宮在辰」「命宮 庚辰」；沒有分隔字時須有天干，避免把「命宮 子女宮」的子當地支
  static int? _palaceZhi(String t, String label) {
    final m = RegExp('$label\\s*(?:[:在]\\s*([$_gan])?([$_zhi])|([$_gan])([$_zhi]))').firstMatch(t);
    if (m == null) return null;
    return _zhi.indexOf(m.group(2) ?? m.group(4)!);
  }

  /// 解析 AI 看圖回傳的 JSON（容許包在 ```json 區塊或前後有說明文字）；格式不對時丟出 [FormatException]
  static ChartAiReading parseAiJson(String raw) {
    final start = raw.indexOf('{'), end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) throw const FormatException('AI 沒有回傳 JSON');
    final j = jsonDecode(raw.substring(start, end + 1));
    if (j is! Map) throw const FormatException('AI 回傳的不是 JSON 物件');
    final notes = <String>[];
    // 照抄的文字原樣給使用者看（解析時再正規化）
    final center = j['center'] is String ? (j['center'] as String).trim() : '';
    final stars = <int, List<String>>{};
    final dup = <int>{};
    int? ming, shen;
    for (final p in (j['palaces'] is List ? j['palaces'] as List : const [])) {
      if (p is! Map) continue;
      final b = normalize('${p['branch'] ?? ''}').trim();
      final z = b.isEmpty ? -1 : _zhi.indexOf(b.substring(b.length - 1));
      if (z < 0) continue;
      final list = [
        for (final s in (p['stars'] is List ? p['stars'] as List : const []))
          if (zw.mainStars.contains(normalize('$s').trim())) normalize('$s').trim()
      ];
      if (stars.containsKey(z)) {
        dup.add(z);
      } else {
        stars[z] = list.toSet().toList();
      }
      final name = normalize('${p['name'] ?? ''}');
      if (RegExp(r'^命宮?(?!主)').hasMatch(name)) ming ??= z;
      if (name.contains('身')) shen ??= z;
    }
    for (final z in dup) {
      stars.remove(z);
    }
    if (dup.isNotEmpty) notes.add('AI 把同一個地支讀成兩格（${dup.map((z) => _zhi[z]).join('、')}），這幾格的主星不拿來比對');
    final total = stars.values.fold<int>(0, (n, l) => n + l.length);
    if (stars.isNotEmpty && total != 14) {
      notes.add('AI 讀到的主星共 $total 顆（應為 14 顆），可能有格子看錯或漏讀，主星比對僅供參考');
    }
    final unreadable = j['unreadable'] is String ? (j['unreadable'] as String).trim() : '';
    if (unreadable.isNotEmpty) notes.add('AI 標示看不清楚：$unreadable');
    return ChartAiReading(
        center: center, palaceMainStars: stars, mingZhi: ming, shenZhi: shen, unreadable: unreadable, notes: notes);
  }

  static String lunarMonthName(int m) => m == 1 ? '正月' : m == 11 ? '冬月' : m == 12 ? '臘月' : '${_cnSmall(m)}月';
  static String lunarDayName(int d) {
    if (d <= 10) return '初${_cnSmall(d)}';
    if (d == 20) return '二十';
    if (d == 30) return '三十';
    if (d < 20) return '十${_cnSmall(d - 10)}';
    return '廿${_cnSmall(d - 20)}';
  }

  static String _cnSmall(int n) => n == 10 ? '十' : '一二三四五六七八九'[n - 1];
}

enum OcrCheckLevel { ok, info, warn, error }

class OcrCheck {
  const OcrCheck(this.level, this.title, this.message);
  final OcrCheckLevel level;
  final String title;
  final String message;
}

class ChartOcrResolution {
  const ChartOcrResolution({
    this.date,
    this.hour,
    this.minute,
    this.gender,
    this.checks = const [],
    this.candidateZhi = const [],
    this.verified = false,
  });

  /// 排盤用國曆日期與時間（未校正真太陽時，與他家盤的時辰一致）
  final DateTime? date;
  final int? hour, minute;
  final String? gender;
  final List<OcrCheck> checks;

  /// 依截圖盤面反推相符的時辰（地支索引）
  final List<int> candidateZhi;

  /// 截圖上的盤面欄位全部與本 App 排出的盤一致
  final bool verified;

  bool get ready => date != null && hour != null && gender != null;
  bool get hasErrors => checks.any((c) => c.level == OcrCheckLevel.error);
}

class ChartOcrResolver {
  static String gzOfYear(int y) => '${zw.ganChars[(y - 4) % 10]}${zw.zhiChars[(y - 4) % 12]}';

  /// 時辰的代表時間：子時取當天 0 點（晚子取 23 點），其餘取時辰正中的整點
  static int representativeHour(int zhi, {bool lateZi = false}) => zhi == 0 ? (lateZi ? 23 : 0) : zhi * 2;

  static String _hm(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  static String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String _zhiName(int z) => '${zw.zhiChars[z]}時';

  static ChartOcrResolution resolve(
    ChartOcrReading r, {
    zw.School school = const zw.School(),
    String? genderOverride,
    int? hourZhiOverride,
    bool? lateZiOverride,
  }) {
    final checks = <OcrCheck>[];
    // 他家軟體一律是天盤；地盤／人盤立極不同，比對時固定用天盤
    final sch = school.chartMode == '天盤' ? school : school.copyWith(chartMode: '天盤');
    for (final n in r.notes) {
      checks.add(OcrCheck(OcrCheckLevel.info, '辨識提示', n));
    }

    // ── 農曆：干支定年、閏月與日數檢查、換算國曆
    final lunar = r.lunar?.value;
    final solar = r.solar?.value;
    DateTime? lunarSolar;
    int? lunarYear;
    if (lunar != null) {
      lunarYear = lunar.year;
      if (lunarYear == null && lunar.yearGz != null) {
        if (solar != null) {
          for (final y in [solar.year, solar.year - 1]) {
            if (gzOfYear(y) == lunar.yearGz) lunarYear = y;
          }
        }
        if (lunarYear == null) {
          checks.add(OcrCheck(OcrCheckLevel.error, '農曆年份',
              '只辨識到干支年「${lunar.yearGz}」，每 60 年重複一次，無法確定是哪一年；請在文字補上西元或民國年'));
        } else {
          checks.add(OcrCheck(OcrCheckLevel.info, '農曆年份', '干支年「${lunar.yearGz}」依國曆推定為 $lunarYear 年'));
        }
      }
      if (lunarYear != null) {
        if (lunar.yearGz != null && gzOfYear(lunarYear) != lunar.yearGz) {
          checks.add(OcrCheck(OcrCheckLevel.warn, '農曆年份',
              '農曆 $lunarYear 年是${gzOfYear(lunarYear)}年，但截圖寫「${lunar.yearGz}」：年份或干支可能看錯'));
        }
        final leapM = zw.leapMonthOf(lunarYear);
        if (lunar.leap && leapM != lunar.month) {
          checks.add(OcrCheck(OcrCheckLevel.error, '閏月',
              '農曆 $lunarYear 年沒有閏${lunar.month}月（${leapM == null ? '該年無閏月' : '該年閏$leapM月'}），請核對原圖'));
        } else if (lunar.day > zw.daysInLunarMonth(lunarYear, lunar.month, leap: lunar.leap)) {
          checks.add(OcrCheck(OcrCheckLevel.error, '農曆日期',
              '農曆 $lunarYear 年${lunar.leap ? '閏' : ''}${lunar.month}月只有 ${zw.daysInLunarMonth(lunarYear, lunar.month, leap: lunar.leap)} 天，沒有 ${lunar.day} 日'));
        } else {
          lunarSolar = zw.solarFromLunar(lunarYear, lunar.month, lunar.day, leap: lunar.leap);
          if (lunar.leap) checks.add(OcrCheck(OcrCheckLevel.info, '閏月', '辨識到閏${lunar.month}月，已依閏月換算'));
        }
      }
    }

    // ── 時間與時辰
    final clock = r.clock?.value;
    final late = lateZiOverride ?? r.lateZi;
    int? hour, minute;
    if (hourZhiOverride != null) {
      if (clock != null && zw.hourZhi(clock.$1) == hourZhiOverride) {
        (hour, minute) = clock;
      } else {
        hour = representativeHour(hourZhiOverride, lateZi: late);
        minute = 0;
      }
    } else {
      final zhi = r.hourZhi?.value;
      if (clock != null && zhi != null) {
        if (zw.hourZhi(clock.$1) == zhi) {
          (hour, minute) = clock;
          checks.add(OcrCheck(OcrCheckLevel.ok, '出生時間', '${_hm(clock.$1, clock.$2)} 與${_zhiName(zhi)}一致'));
        } else {
          hour = representativeHour(zhi, lateZi: late);
          minute = 0;
          checks.add(OcrCheck(OcrCheckLevel.warn, '出生時間',
              '時間 ${_hm(clock.$1, clock.$2)} 屬${_zhiName(zw.hourZhi(clock.$1))}，但截圖寫${_zhiName(zhi)}：他家可能已校正真太陽時或夏令時。'
              '預設採用截圖的${_zhiName(zhi)}（${_hm(hour, 0)}）'));
        }
      } else if (clock != null) {
        (hour, minute) = clock;
      } else if (zhi != null) {
        hour = representativeHour(zhi, lateZi: late);
        minute = 0;
        checks.add(OcrCheck(OcrCheckLevel.info, '出生時間',
            zhi == 0 && !late
                ? '只辨識到子時，以當天 00:00 排盤；若是晚子時（23:00 後）請改選「晚子時」'
                : '只辨識到${late ? '晚子' : zw.zhiChars[zhi]}時，以 ${_hm(hour, 0)} 排盤；若有精確分鐘或要算真太陽時請自行調整'));
      }
    }
    if (hour == 23 && lunar != null) {
      checks.add(const OcrCheck(OcrCheckLevel.info, '晚子時',
          '晚子時（23:00 後）各家換日規則不同：本 App 依「門派設定」的晚子時規則處理，截圖的農曆日期可能已算到隔天'));
    }

    // ── 國農曆交叉驗算
    final date = solar ?? lunarSolar;
    if (solar != null && lunarSolar != null) {
      final diff = lunarSolar.difference(solar).inDays;
      if (diff == 0) {
        checks.add(OcrCheck(OcrCheckLevel.ok, '國農曆驗算', '國曆 ${_ymd(solar)} 與農曆 ${lunar!.label} 相符'));
      } else if (diff == 1 && (hour == 23 || late)) {
        checks.add(const OcrCheck(OcrCheckLevel.info, '國農曆驗算', '截圖把晚子時算到隔天的農曆日期，屬門派規則差異，不是看錯'));
      } else {
        final l = zw.toLunar(solar.year, solar.month, solar.day);
        final expected = OcrLunar(year: l.year, month: l.month, day: l.day, leap: l.isLeap).label;
        if (l.year == lunarYear && l.month == lunar!.month && l.day == lunar.day && l.isLeap != lunar.leap) {
          checks.add(OcrCheck(OcrCheckLevel.warn, '國農曆驗算',
              '國曆 ${_ymd(solar)} 換算是農曆 $expected，截圖${l.isLeap ? '少了' : '多了'}「閏」字：多半是漏看或軟體沒印出，以國曆為準'));
        } else {
          checks.add(OcrCheck(OcrCheckLevel.error, '國農曆驗算',
              '國曆 ${_ymd(solar)} 換算是農曆 $expected，但截圖寫農曆 ${lunar!.label}（換算國曆為 ${_ymd(lunarSolar)}）：'
              '有數字看錯，請對照原圖修正文字'));
        }
      }
    } else if (solar == null && lunarSolar != null) {
      checks.add(OcrCheck(OcrCheckLevel.info, '日期', '由農曆 ${lunar!.label} 換算國曆 ${_ymd(lunarSolar)}'));
    }
    if (date == null && lunar == null) {
      checks.add(const OcrCheck(OcrCheckLevel.error, '日期', '沒有辨識到出生日期'));
    }

    // ── 性別
    final gender = genderOverride ?? r.gender?.value;
    if (gender == null) {
      checks.add(const OcrCheck(OcrCheckLevel.error, '性別', '沒有辨識到性別，請選擇'));
    } else if (genderOverride == null && r.gender!.inferred) {
      checks.add(OcrCheck(OcrCheckLevel.warn, '性別', '只從文中孤立的「$gender」字推測為$gender命，請確認'));
    }

    // ── 盤面反向驗證
    var candidates = <int>[];
    var verified = false;
    if (date != null && r.observedCount == 0) {
      checks.add(const OcrCheck(OcrCheckLevel.info, '盤面驗證', '文字中沒有五行局、命主身主或命宮干支，無法用盤面反向驗證；建議連同中宮一起辨識'));
    } else if (date != null) {
      final d = date;
      List<String> mismatches(zw.School s, int h, int min) {
        final c = zw.chartFromSolar(d.year, d.month, d.day, h, min, gender ?? '男', school: s);
        return _compare(c, r, withGender: gender != null);
      }

      if (hour != null) {
        final miss = mismatches(sch, hour, minute!);
        if (miss.isEmpty) {
          verified = true;
          checks.add(OcrCheck(OcrCheckLevel.ok, '盤面驗證', '本 App 排出的盤與截圖的${_observedNames(r)}一致'));
        } else {
          for (final m in miss) {
            checks.add(OcrCheck(OcrCheckLevel.error, '盤面驗證', m));
          }
          final hint = _schoolVariant(sch, hour, (s) => mismatches(s, hour!, minute!).isEmpty, d, r);
          if (hint != null) {
            checks.add(OcrCheck(OcrCheckLevel.warn, '門派差異', hint));
          } else {
            candidates = [for (var z = 0; z < 12; z++) if (mismatches(sch, representativeHour(z), 0).isEmpty) z];
            final cur = zw.hourZhi(hour);
            if (candidates.isNotEmpty && !candidates.contains(cur)) {
              checks.add(OcrCheck(OcrCheckLevel.warn, '時辰反推',
                  '與截圖盤面相符的是${candidates.map(_zhiName).join('、')}：可能時辰看錯，或他家已校正真太陽時'));
            } else if (candidates.isEmpty) {
              checks.add(const OcrCheck(OcrCheckLevel.warn, '時辰反推', '這一天沒有任何時辰排得出與截圖相同的盤：日期可能看錯'));
            }
          }
        }
      } else {
        candidates = [for (var z = 0; z < 12; z++) if (mismatches(sch, representativeHour(z), 0).isEmpty) z];
        if (candidates.length == 1) {
          hour = representativeHour(candidates.single);
          minute = 0;
          verified = true;
          checks.add(OcrCheck(OcrCheckLevel.warn, '時辰反推',
              '沒有辨識到時辰；依截圖盤面只有${_zhiName(candidates.single)}相符，暫以 ${_hm(hour, 0)} 排盤，請確認'));
        } else {
          checks.add(OcrCheck(
              candidates.isEmpty ? OcrCheckLevel.warn : OcrCheckLevel.info,
              '時辰反推',
              candidates.isEmpty
                  ? '沒有辨識到時辰，且這一天沒有任何時辰排得出與截圖相同的盤'
                  : '沒有辨識到時辰；依截圖盤面反推可能的時辰：${candidates.map(_zhiName).join('、')}'));
        }
      }
    }
    if (hour == null) {
      checks.add(const OcrCheck(OcrCheckLevel.error, '出生時間', '沒有辨識到出生時間或時辰，請選擇時辰'));
    }

    return ChartOcrResolution(
      date: date,
      hour: hour,
      minute: minute,
      gender: gender,
      checks: checks,
      candidateZhi: candidates,
      verified: verified,
    );
  }

  static String _observedNames(ChartOcrReading r) => [
        if ((r.yearGz ?? r.lunar?.value.yearGz) != null) '年干支',
        if (r.yinYang != null) '陰陽',
        if (r.bureau != null) '五行局',
        if (r.mingZhu != null) '命主',
        if (r.shenZhu != null) '身主',
        if (r.mingZhi != null) '命宮',
        if (r.shenZhi != null) '身宮',
        if (r.palaceMainStars.isNotEmpty) '各宮主星',
      ].join('、');

  /// 截圖上的盤面欄位與本 App 排盤不一致之處
  static List<String> _compare(zw.Chart c, ChartOcrReading r, {required bool withGender}) {
    final out = <String>[];
    final gz = r.yearGz ?? r.lunar?.value.yearGz;
    if (gz != null && gz != c.yearGz) out.add('年干支：本 App 為${c.yearGz}，截圖為$gz');
    if (withGender && r.yinYang != null) {
      final yy = c.yearGan.isEven ? '陽' : '陰';
      if (yy != r.yinYang) out.add('陰陽：本 App 為$yy${c.gender}，截圖為${r.yinYang}${r.gender?.value ?? c.gender}');
    }
    if (r.bureau != null && r.bureau != c.bureau) out.add('五行局：本 App 為${c.bureau}，截圖為${r.bureau}');
    final mz = ss.mingZhu(c), sz = ss.shenZhu(c);
    if (r.mingZhu != null && r.mingZhu != mz) out.add('命主：本 App 為$mz，截圖為${r.mingZhu}');
    if (r.shenZhu != null && r.shenZhu != sz) out.add('身主：本 App 為$sz，截圖為${r.shenZhu}');
    if (r.mingZhi != null && r.mingZhi != c.mingIndex) {
      out.add('命宮：本 App 在${zw.zhiChars[c.mingIndex]}，截圖在${zw.zhiChars[r.mingZhi!]}');
    }
    if (r.shenZhi != null && r.shenZhi != c.shenIndex) {
      out.add('身宮：本 App 在${zw.zhiChars[c.shenIndex]}，截圖在${zw.zhiChars[r.shenZhi!]}');
    }
    for (final e in r.palaceMainStars.entries) {
      final ours = c.palaces[e.key].stars.where(zw.mainStars.contains).toSet();
      final theirs = e.value.where(zw.mainStars.contains).toSet();
      if (ours.length != theirs.length || !ours.containsAll(theirs)) {
        out.add('${zw.zhiChars[e.key]}宮主星：本 App 為${ours.isEmpty ? '空宮' : ours.join('、')}，截圖為${theirs.isEmpty ? '空宮' : theirs.join('、')}');
      }
    }
    return out;
  }

  /// 換一條門派規則就與截圖一致時，回傳說明
  static String? _schoolVariant(zw.School s, int hour, bool Function(zw.School) matches, DateTime d, ChartOcrReading r) {
    final tries = <(zw.School, String)>[
      if (hour == 23)
        for (final v in zw.School.lateZiOptions.keys)
          if (v != s.lateZi) (s.copyWith(lateZi: v), '晚子時：$v'),
      if ([d, d.add(const Duration(days: 1))].any((x) => zw.toLunar(x.year, x.month, x.day).isLeap))
        for (final v in zw.School.leapOptions.keys)
          if (v != s.leap) (s.copyWith(leap: v), '閏月：$v'),
      for (final v in zw.School.yearSwitchOptions.keys)
        if (v != s.yearSwitch) (s.copyWith(yearSwitch: v), '換年：$v'),
    ];
    for (final (variant, label) in tries) {
      if (matches(variant)) {
        return '改用「$label」規則就與截圖完全一致：他家應是採用這條規則，本 App 目前設定不同。可到「門派設定」調整，或維持本 App 設定';
      }
    }
    return null;
  }
}
