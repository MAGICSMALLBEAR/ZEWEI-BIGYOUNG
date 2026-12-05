/// 命例清單整批辨識：把其他排盤軟體「命例列表」的截圖（交給 AI 照抄）或文字，
/// 逐列讀成姓名、性別、國曆生辰，給使用者逐筆確認與分類後，轉成批次匯入的 CSV。
///
/// - 生辰預設當國曆、鐘錶時間（不校正真太陽時）；只有明寫「農曆／陰曆」的列才換算。
/// - 日期與時間字串沿用 [ChartOcrParser] 的解析（全形、民國年、上下午、時辰）。
/// - 寫入、防重複仍交給 `ChartImport`，這裡只產生 CSV 文字。
library;

import 'dart:convert';

import 'chart_import.dart';
import 'chart_ocr_parser.dart';
import 'organizer.dart';
import 'ziwei.dart' as zw;

/// 給 AI 的看圖指示：只照抄、不換算。與 PWA chart_list.js 的 LIST_AI_PROMPT 逐字相同（測試比對）
const chartListAiPrompt = '''你是命例清單截圖的抄寫員。圖片是排盤軟體的命例列表，每一列是一個人。請只照抄圖片上看得到的文字，不要推算、不要換算、不要補上圖上沒有的內容。
只輸出一個 JSON 物件，不要其他文字，格式如下：
{"rows": [{"name": "王小明", "gender": "男", "birth": "1990年7月12日 8:30", "note": "", "unsure": []}], "unreadable": ""}
規則：
1. rows：由上到下每一列一項。表頭、空白列、按鈕與分組標籤不要列。
2. name 照抄姓名；gender 照抄性別（男或女）；birth 照抄生辰欄整格，保留原本的寫法，例如「1933年7月10日 6:0」不要改成「06:00」；note 照抄備註，沒有就給空字串。
3. 生辰欄如果寫了「農曆」「陰曆」「國曆」等字，連同這些字一起照抄。
4. 某一列看不清楚的欄位，把欄位名稱（name、gender、birth）寫進該列的 unsure 陣列，不要猜。
5. 圖片如果不是命例清單，rows 給空陣列，unreadable 說明原因；部分看不清楚也寫進 unreadable。''';

/// 清單上的一筆；欄位可在確認表上直接修改
class ChartListRow {
  ChartListRow({
    required this.source,
    this.name = '',
    this.gender,
    this.date,
    this.hour,
    this.minute,
    this.note = '',
    Set<String>? unsure,
    List<String>? notes,
    this.category = defaultCategory,
    this.selected = true,
  })  : unsure = unsure ?? {},
        notes = notes ?? [];

  static const defaultCategory = '其他';

  /// 原文（AI 照抄或貼上的那一行）
  final String source;
  String name;
  String? gender;

  /// 國曆日期
  DateTime? date;

  /// 鐘錶時間；沒有時匯入為時辰不詳
  int? hour, minute;
  String note;

  /// AI 標示看不清楚的欄位（name、gender、birth）
  final Set<String> unsure;

  /// 解析時的說明（例如農曆已換算、只有時辰）
  final List<String> notes;
  String category;

  /// 是否帶入匯入
  bool selected;

  /// 確認表上手動輸入的日期或時間格式不對
  bool badDate = false, badTime = false;

  /// 不修正就不能帶入的問題
  List<String> get problems => [
        if (name.trim().isEmpty) '缺姓名',
        if (gender != '男' && gender != '女') '缺性別',
        if (badDate) '日期格式應為 YYYY-MM-DD'
        else if (date == null) '缺國曆日期'
        else if (!Organizer.dateOK(ChartListParser.ymd(date!))) '日期超出 1600–2600 年',
        if (badTime) '時間格式應為 HH:MM（不知道可留空）'
        else if ((hour == null) != (minute == null)) '時間不完整',
      ];

  bool get ok => problems.isEmpty;

  String get timeText => hour == null || minute == null ? '' : ChartListParser.hm(hour!, minute!);

  /// 防重複鍵：同一人出現在兩張截圖的重疊處
  String get key => [name.trim(), gender ?? '', date == null ? '' : ChartListParser.ymd(date!), timeText].join('|');
}

/// AI 照抄的結果
class ChartListAiReading {
  const ChartListAiReading({required this.rows, this.unreadable = ''});
  final List<ChartListRow> rows;
  final String unreadable;
}

class ChartListParser {
  static const csvTag = '截圖匯入';

  static String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String hm(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  static const _genders = {
    '男': '男', '女': '女', '男性': '男', '女性': '女', '男命': '男', '女命': '女', //
    '乾造': '男', '坤造': '女', '乾': '男', '坤': '女',
  };
  static const _empty = {'無', '无', '-', '—', '－', '/', '(無)', '（無）'};
  static const _lunarLabels = ['農曆', '陰曆', '舊曆', '夏曆'];
  static const _solarLabels = ['國曆', '陽曆', '公曆', '西曆', '新曆'];

  /// 日期後面寫「不詳」之類：當時辰不詳，不放進備註
  static const _unknownTime = {'時辰不詳', '時間不詳', '時辰未知', '時間未知', '不詳', '未知', '不知'};
  static final _solarToken = RegExp(r'^(國曆|陽曆|公曆|西曆|新曆|西元|民國)?:?\d{1,4}[年/\-.]\d{1,2}[月/\-.]\d{1,2}[日號]?$');
  static final _lunarToken = RegExp(
      r'^(農曆|陰曆|舊曆|夏曆)?:?(\d{2,4}|[甲乙丙丁戊己庚辛壬癸][子丑寅卯辰巳午未申酉戌亥])年閏?(正|十一|十二|冬|臘|十|[一二三四五六七八九]|\d{1,2})月');
  static final _timeToken =
      RegExp(r'^(上午|下午|早上|晚上|凌晨|中午)?(\d{1,2}[:：]\d{1,2}|\d{1,2}[時点點](\d{1,2}分?)?|(早子|晚子|夜子|[子丑寅卯辰巳午未申酉戌亥])時)$');

  /// 貼上的文字：一行一人，欄位用空白、Tab、逗號、頓號或「｜」分隔
  static List<ChartListRow> parseText(String input) => [
        for (final line in input.split(RegExp(r'\r?\n')))
          if (_isDataLine(line)) parseLine(line),
      ];

  /// 表頭與空行不算資料
  static bool _isDataLine(String line) {
    final t = ChartOcrParser.normalize(line).trim();
    if (t.isEmpty) return false;
    return !RegExp(r'^姓名[\s,|]+性別').hasMatch(t);
  }

  static List<String> _tokens(String line) =>
      line.split(RegExp(r'[\s,，|｜;；\t]+')).where((t) => t.isNotEmpty).toList();

  /// 截圖抄寫常見的黏字：「王小明(男)」、「12日8:30」
  static String _loosen(String t) => t
      .replaceAllMapped(RegExp(r'\(\s*(男性|女性|男命|女命|乾造|坤造|男|女)\s*\)'), (m) => ' ${m[1]} ')
      .replaceAllMapped(RegExp(r'(\d[日號])(?=[^\s,，|｜;；])'), (m) => '${m[1]} ');

  /// 「19900712 0830」這種連寫數字 → 「1990-07-12 08:30」（日期要合法才換）
  static List<String> _expandCompact(List<String> tk) {
    final out = <String>[];
    var afterDate = false;
    for (final x in tk) {
      final d = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(x);
      final t = RegExp(r'^([01]\d|2[0-3])([0-5]\d)$').firstMatch(x);
      if (d != null && zw.isValidSolarDate(int.parse(d[1]!), int.parse(d[2]!), int.parse(d[3]!)) &&
          Organizer.dateOK('${d[1]}-${d[2]}-${d[3]}')) {
        out.add('${d[1]}-${d[2]}-${d[3]}');
        afterDate = true;
        continue;
      }
      if (afterDate && t != null) {
        out.add('${t[1]}:${t[2]}');
      } else {
        out.add(x);
      }
      afterDate = false;
    }
    return out;
  }

  /// 一行：姓名 性別 生辰 備註（順序可不同；姓名取日期與性別之前的字）
  static ChartListRow parseLine(String line) {
    final t = _loosen(ChartOcrParser.normalize(line)).trim();
    final tokens = _expandCompact(_tokens(t));
    bool isLabel(String x) => _lunarLabels.contains(x) || _solarLabels.contains(x);
    int? g, d;
    for (var i = 0; i < tokens.length; i++) {
      if (g == null && _genders.containsKey(tokens[i])) g = i;
      if (d == null && (_solarToken.hasMatch(tokens[i]) || _lunarToken.hasMatch(tokens[i]) || isLabel(tokens[i]))) {
        d = i;
      }
    }
    final firstField = [if (g != null) g, if (d != null) d].fold<int>(tokens.length, (a, b) => a < b ? a : b);
    // 姓名：日期與性別之前的字；最前面的列號（1、2.、3、）不算
    final nameTokens = tokens.take(firstField).toList();
    if (nameTokens.length > 1 && RegExp(r'^\d{1,4}[.、)]?$').hasMatch(nameTokens.first)) nameTokens.removeAt(0);
    final name = nameTokens.join(' ');
    // 生辰：日期那格（含單獨的曆別標籤），連同後面一格時間
    final birth = <String>[];
    var birthEnd = -1, timeUnknown = false;
    if (d != null) {
      var i = d;
      if (isLabel(tokens[i]) && i + 1 < tokens.length) birth.add(tokens[i++]);
      birth.add(tokens[i++]);
      if (i < tokens.length && _timeToken.hasMatch(tokens[i])) {
        birth.add(tokens[i++]);
      } else if (i < tokens.length && _unknownTime.contains(tokens[i])) {
        timeUnknown = true;
        i++;
      }
      birthEnd = i;
    }
    // 其餘（性別與生辰以外）當備註
    final rest = [
      for (var i = firstField; i < tokens.length; i++)
        if (i != g && !(d != null && i >= d && i < birthEnd) && !_empty.contains(tokens[i])) tokens[i]
    ];
    final row = ChartListRow(source: line.trim(), name: name, gender: g == null ? null : _genders[tokens[g]], note: rest.join(' '));
    if (birth.isNotEmpty) _applyBirth(row, birth.join(' '));
    if (timeUnknown && row.hour == null) row.notes.add('時辰不詳，匯入為時辰不詳');
    return row;
  }

  /// 生辰字串 → 國曆日期與鐘錶時間（寫進 [row]）
  static void _applyBirth(ChartListRow row, String birth) {
    final isLunar = _lunarLabels.any(birth.contains);
    // 清單預設國曆：沒寫曆別就補上「國曆」，「8時30分」「早上8點」這類時間才會跟著日期讀
    final r = ChartOcrParser.parse(isLunar || _solarLabels.any(birth.contains) ? birth : '國曆 $birth');
    if (!isLunar && r.solar != null) {
      row.date = r.solar!.value;
      if (r.solar!.inferred && RegExp(r'^\D*\d{2,3}\D').hasMatch(r.solar!.source)) {
        row.notes.add('「${r.solar!.source}」當民國年');
      }
    } else if (r.lunar != null) {
      final l = r.lunar!.value;
      if (l.year == null) {
        row.notes.add('農曆只有干支年「${l.yearGz}」，請填國曆日期');
      } else {
        try {
          row.date = zw.solarFromLunar(l.year!, l.month, l.day, leap: l.leap);
          row.notes.add('農曆 ${l.label} 已換算成國曆');
        } on ArgumentError {
          row.notes.add('農曆 ${l.label} 不存在，請填國曆日期');
        }
      }
    } else {
      row.notes.add('讀不出日期「$birth」');
    }
    if (r.clock != null) {
      row.hour = r.clock!.value.$1;
      row.minute = r.clock!.value.$2;
    } else if (r.hourZhi != null) {
      row.hour = ChartOcrResolver.representativeHour(r.hourZhi!.value, lateZi: r.lateZi);
      row.minute = 0;
      row.notes.add('只有時辰「${zw.zhiChars[r.hourZhi!.value]}時」，暫填代表時間 ${hm(row.hour!, 0)}，請改成實際時間');
    }
  }

  /// AI 照抄的 JSON → 每列
  static ChartListAiReading parseAiJson(String raw) {
    final start = raw.indexOf('{'), end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) throw const FormatException('AI 沒有回傳 JSON');
    final j = jsonDecode(raw.substring(start, end + 1));
    if (j is! Map) throw const FormatException('AI 回傳的不是 JSON 物件');
    final rows = <ChartListRow>[];
    for (final item in (j['rows'] is List ? j['rows'] as List : const [])) {
      if (item is! Map) continue;
      String s(String k) => item[k] == null ? '' : ChartOcrParser.normalize('${item[k]}').trim();
      final name = s('name'), birth = s('birth'), note = s('note');
      if (name.isEmpty && birth.isEmpty) continue;
      final unsure = {
        for (final u in (item['unsure'] is List ? item['unsure'] as List : const []))
          if (const {'name', 'gender', 'birth'}.contains('$u')) '$u'
      };
      final row = ChartListRow(
        source: [name, s('gender'), birth, if (note.isNotEmpty) note].join('　'),
        name: name,
        gender: _genders[s('gender')],
        note: _empty.contains(note) ? '' : note,
        unsure: unsure,
      );
      if (birth.isEmpty) {
        row.notes.add('AI 沒有抄到生辰');
      } else {
        _applyBirth(row, birth);
      }
      rows.add(row);
    }
    final unreadable = j['unreadable'] is String ? (j['unreadable'] as String).trim() : '';
    return ChartListAiReading(rows: rows, unreadable: unreadable);
  }

  /// 合併多張截圖：同姓名、性別、生辰的列只留第一次出現的；回傳合併結果與去掉的筆數
  static (List<ChartListRow>, int) merge(List<ChartListRow> existing, List<ChartListRow> added) {
    final seen = {for (final r in existing) if (r.date != null) r.key};
    final out = [...existing];
    var dropped = 0;
    for (final r in added) {
      if (r.date != null && !seen.add(r.key)) {
        dropped++;
        continue;
      }
      out.add(r);
    }
    return (out, dropped);
  }

  /// 勾選且沒有問題的列 → 批次匯入 CSV（欄位與 ChartImport.template 相同；出生地留空＝不校正真太陽時）
  static String toCsv(Iterable<ChartListRow> rows) {
    final header = ChartImport.template.split('\r\n').first;
    final lines = [header];
    for (final r in rows) {
      if (!r.selected || !r.ok) continue;
      lines.add([
        r.name.trim(),
        ymd(r.date!),
        r.timeText,
        r.gender!,
        '', '', '', '', //
        r.category.trim().isEmpty ? ChartListRow.defaultCategory : r.category.trim(),
        csvTag,
        r.note.trim(),
      ].map(_csvCell).join(','));
    }
    return '${lines.join('\r\n')}\r\n';
  }

  /// 確認表手動輸入：YYYY-MM-DD（也接受 / 或 .）
  static DateTime? parseYmd(String s) {
    final m = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$').firstMatch(s.trim());
    if (m == null) return null;
    final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
    if (!zw.isValidSolarDate(y, mo, d)) return null;
    return DateTime(y, mo, d);
  }

  /// 確認表手動輸入：HH:MM（24 小時制）
  static (int, int)? parseHm(String s) {
    final m = RegExp(r'^([01]?\d|2[0-3])[:：]([0-5]?\d)$').firstMatch(s.trim());
    return m == null ? null : (int.parse(m[1]!), int.parse(m[2]!));
  }

  static String _csvCell(String s) =>
      RegExp(r'[",\r\n]').hasMatch(s) || s != s.trim() ? '"${s.replaceAll('"', '""')}"' : s;
}
