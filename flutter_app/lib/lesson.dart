/// 講解步驟（像簡報逐頁播放）：每一步記下選哪一宮、看哪一年的流年／流月、逐步揭露到哪一層、
/// 哪些筆跡圖層隱藏，以及一段講稿。存在命盤紀錄的 lessonSteps，隨完整備份與 App／PWA 互通。
/// 同 mobile/lesson.js（app/fixtures/lesson.json 對跑）。
library;

/// 每張盤最多幾步
const int maxLessonSteps = 60;

/// 每步講稿最多幾字
const int maxLessonNote = 2000;

/// 逐步揭露的步名（同 board_style.dart revealSteps；這裡另存一份，避免模型依賴介面套件）
const List<String> _revealNames = ['宮名', '主星', '四化', '輔煞', '運限'];

class LessonStep {
  const LessonStep({
    this.note = '',
    this.palace,
    this.year,
    this.month,
    this.monthLeap = false,
    this.reveal,
    this.hidden = const [],
  });

  /// 講稿
  final String note;

  /// 選的宮（地支索引 0–11）；null＝不選宮
  final int? palace;

  /// 疊的流年（農曆年）；null＝不疊運限，只看本命
  final int? year;

  /// 流月（農曆 1–12）；null＝不看流月
  final int? month;
  final bool monthLeap;

  /// 逐步揭露到第幾步（0–4）；null＝完整盤
  final int? reveal;

  /// 隱藏的筆跡圖層（索引，遞增不重複）
  final List<int> hidden;

  Map<String, dynamic> toJson() => {
        'note': note,
        if (palace != null) 'palace': palace,
        if (year != null) 'year': year,
        if (month != null) 'month': month,
        if (month != null && monthLeap) 'monthLeap': true,
        if (reveal != null) 'reveal': reveal,
        if (hidden.isNotEmpty) 'hidden': hidden,
      };

  /// 讀一步；格式不對的欄位當作沒填，整步不是物件時回傳 null
  static LessonStep? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int? range(Object? v, int lo, int hi) => v is int && v >= lo && v <= hi ? v : null;
    final note = raw['note'] is String ? (raw['note'] as String).trim() : '';
    final month = range(raw['month'], 1, 12);
    final h = raw['hidden'];
    final hidden = <int>{
      if (h is List)
        for (final v in h)
          if (v is int && v >= 0 && v < 6) v,
    }.toList()
      ..sort();
    return LessonStep(
      note: note.length > maxLessonNote ? note.substring(0, maxLessonNote) : note,
      palace: range(raw['palace'], 0, 11),
      year: range(raw['year'], 1600, 2600),
      month: month,
      monthLeap: month != null && raw['monthLeap'] == true,
      reveal: range(raw['reveal'], 0, _revealNames.length - 1),
      hidden: hidden,
    );
  }

  LessonStep copyWith({String? note}) => LessonStep(
        note: note ?? this.note,
        palace: palace,
        year: year,
        month: month,
        monthLeap: monthLeap,
        reveal: reveal,
        hidden: hidden,
      );

  /// 一行摘要：宮位・流年・流月・揭露・隱藏圖層。[palaceLabel] 傳入地支索引回宮名（例如「命宮（午）」）
  String summary(String Function(int) palaceLabel) => [
        palace == null ? '不選宮' : palaceLabel(palace!),
        year == null ? '本命' : '$year 流年',
        if (month != null) '${monthLeap ? '閏' : ''}$month 月',
        if (reveal != null) '揭露至${_revealNames[reveal!]}',
        if (hidden.isNotEmpty) '隱藏圖層 ${hidden.map((i) => i + 1).join('、')}',
      ].join('・');
}

/// 命盤紀錄的 lessonSteps → 步驟清單（略過壞資料、最多 [maxLessonSteps] 步）
List<LessonStep> lessonStepsOf(Object? raw) => [
      if (raw is List)
        for (final r in raw.take(maxLessonSteps))
          if (LessonStep.fromJson(r) case final s?) s,
    ];

/// 匯出講稿（純文字）：標題、每步摘要與講稿
String lessonScript(String title, List<LessonStep> steps, String Function(int) palaceLabel) {
  final lines = <String>['$title・講解步驟（共 ${steps.length} 步）'];
  for (var i = 0; i < steps.length; i++) {
    final s = steps[i];
    lines
      ..add('')
      ..add('第 ${i + 1} 步：${s.summary(palaceLabel)}');
    if (s.note.isNotEmpty) lines.add(s.note);
  }
  return lines.join('\n');
}
