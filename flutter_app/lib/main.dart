/// 紫微斗數：主畫面（表單 + 十二宮 + 解讀 + 分享圖）
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show rootBundle, MissingPluginException, Clipboard, ClipboardData, HardwareKeyboard, KeyDownEvent, KeyRepeatEvent, KeyEvent, LogicalKeyboardKey,
        SystemChrome, SystemUiMode;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'ai_assistant_ui.dart';
import 'ai_context.dart';
import 'ai_providers.dart';
import 'ai_snapshots_ui.dart';
import 'almanac.dart';
import 'annotation.dart';
import 'app_controllers.dart';
import 'app_lock.dart';
import 'app_lock_ui.dart';
import 'app_version.dart';
import 'appearance_ui.dart';
import 'arrow_settings_ui.dart';
import 'arrow_style.dart';
import 'audio_service.dart';
import 'auto_backup.dart';
import 'backup_crypto.dart';
import 'backup_status_ui.dart';
import 'bazi.dart' as bz;
import 'board_style.dart';
import 'calendar_ui.dart';
import 'cards_ui.dart';
import 'career_fit.dart';
import 'cell_fit.dart';
import 'center_panel.dart';
import 'center_settings_ui.dart';
import 'chart_comparison_tools.dart';
import 'chart_comparison_tools_ui.dart';
import 'chart_import.dart';
import 'chart_link.dart';
import 'chart_ocr_ui.dart';
import 'chart_search.dart';
import 'chart_search_ui.dart';
import 'chart_text.dart' as ctext;
import 'chart_type.dart';
import 'cities.dart';
import 'companion.dart';
import 'companion_ui.dart';
import 'comparison_chart.dart';
import 'content_search.dart' hide sourceText;
import 'custom_patterns_ui.dart';
import 'daily_brief.dart';
import 'daily_reminder_ui.dart';
import 'daily_service.dart';
import 'dark_adapt.dart';
import 'device_services.dart';
import 'dial_chart_ui.dart';
import 'display_names.dart';
import 'display_names_ui.dart';
import 'display_prefs.dart';
import 'display_settings_ui.dart';
import 'divination_records.dart';
import 'divination_ui.dart';
import 'dual_chart_ui.dart';
import 'encyclopedia.dart';
import 'encyclopedia_ui.dart';
import 'event_log_ui.dart';
import 'extra.dart' as ex;
import 'feature_widgets.dart';
import 'flying_painter.dart';
import 'flying_table_ui.dart';
import 'fortune_curve_ui.dart';
import 'group_synastry.dart';
import 'group_synastry_ui.dart';
import 'health_map_ui.dart';
import 'kb.dart';
import 'leap_rule.dart';
import 'learning_path.dart';
import 'lecture_pages.dart';
import 'lesson.dart';
import 'lesson_export.dart';
import 'lesson_recording.dart';
import 'lesson_recording_store.dart';
import 'library_data.dart';
import 'library_repository.dart';
import 'lunar_input.dart';
import 'natal_topics.dart';
import 'organizer.dart';
import 'organizer_ui.dart';
import 'overlay_rules.dart' as orl;
import 'palace_tools.dart';
import 'pattern_overview.dart';
import 'patterns.dart' as pt;
import 'pdf_image_builder.dart';
import 'perpetual_calendar.dart' as pc;
import 'perpetual_calendar_ui.dart';
import 'personal_data.dart';
import 'place_editor.dart';
import 'practice_ui.dart';
import 'quiz_ui.dart';
import 'record_stats.dart';
import 'rectification.dart';
import 'relation.dart' as rel;
import 'relation_ui.dart' show CrossFlyPage, PairTimelinePage, PeopleBoardPage, RelationReportCard;
import 'relations.dart' as rl;
import 'report_export.dart';
import 'research_library_ui.dart';
import 'research_tools.dart';
import 'research_ui.dart';
import 'save_chart_dialog.dart';
import 'share_long.dart';
import 'share_templates.dart';
import 'shensha.dart' as ss;
import 'sihua_trace.dart';
import 'sihua_trace_painter.dart';
import 'sihua_trace_ui.dart';
import 'similar_charts_ui.dart';
import 'star_system.dart';
import 'study_marks.dart';
import 'study_marks_ui.dart';
import 'teacher_compare.dart';
import 'time_stack.dart' as tst;
import 'tool_menu.dart';
import 'topic_diagnostic_ui.dart';
import 'topics.dart' as tp;
import 'tts_service.dart';
import 'unknown_hour.dart' as uh;
import 'usage_stats.dart';
import 'voice_birth_ui.dart';
import 'webdav_auto_check.dart';
import 'webdav_sync_ui.dart';
import 'yindong.dart' as yd;
import 'yingqi_ui.dart';
import 'zeri.dart' as zr;
import 'zigua.dart' show ZiguaData, ziguaAiPrompts;
import 'ziwei.dart' as zw;

part 'board_part.dart';
part 'chart_menu_part.dart';
part 'comparison_ui.dart';
part 'daily_part.dart';
part 'launchers_part.dart';
part 'layout_ui.dart';
part 'learning_ui.dart';
part 'lesson_part.dart';
part 'lesson_recording_part.dart';
part 'link_part.dart';
part 'organizer_part.dart';
part 'palace_detail_part.dart';
part 'palace_note_part.dart';
part 'palace_tools_ui.dart';
part 'period_bar_part.dart';
part 'personal_features_part.dart';
part 'places_ui.dart';
part 'quick_part.dart';
part 'record_stats_ui.dart';
part 'records_ui.dart';
part 'rectification_ui.dart';
part 'report_ui.dart';
part 'research_part.dart';
part 'settings_part.dart';
part 'share_part.dart';
part 'sheets_part.dart';
part 'shensha_ui.dart';
part 'time_stack_part.dart';
part 'topic_form_part.dart';
part 'video_ui.dart';
part 'wide_layout.dart';
part 'zeri_ui.dart';

const Map<int, List<int>> _grid = {
  5: [0, 0],
  6: [1, 0],
  7: [2, 0],
  8: [3, 0],
  4: [0, 1],
  9: [3, 1],
  3: [0, 2],
  10: [3, 2],
  2: [0, 3],
  1: [1, 3],
  0: [2, 3],
  11: [3, 3],
};

void main() => runApp(const ZiweiApp());

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

/// 盤面主題：App 主色與頁面底色跟著主題（淺深各一組）
final ValueNotifier<String> boardThemeNotifier = ValueNotifier<String>('default');

/// 桌面版支援滑鼠拖曳水平／垂直捲動列（保留觸控與觸控板支援）
class _DesktopScrollBehavior extends MaterialScrollBehavior {
  const _DesktopScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

/// 套用存檔裡的深淺色與盤面主題（載入命盤庫、還原備份、配色頁變更時呼叫）
void applyAppearance(Map<String, dynamic> settings) {
  final mode = themeModeOf(settings);
  themeNotifier.value = switch (mode) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  boardThemeNotifier.value = themeOf(settings);
  if (!kIsWeb && Platform.isWindows) {
    DeviceServices.setWindowTheme(mode);
  }
}

class ZiweiApp extends StatelessWidget {
  const ZiweiApp({super.key, this.loadLibrary, this.saveLibrary});
  final Future<LibraryData> Function()? loadLibrary;
  final Future<void> Function(LibraryData)? saveLibrary;

  static const _desktopFontFallback = <String>[
    'Noto Sans TC',
    'Microsoft JhengHei UI',
    'Microsoft JhengHei',
    'Segoe UI',
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([themeNotifier, displayNotifier, boardThemeNotifier]),
      builder: (context, _) {
        final themeMode = themeNotifier.value;
        final prefs = displayNotifier.value;
        final light = boardPalette(boardThemeNotifier.value, false);
        final dark = boardPalette(boardThemeNotifier.value, true);
        // 系統預設：Windows 優先使用內建思源黑體，其餘維持原本設定（iOS 蘋方）
        final defaultFamily = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows
            ? 'Noto Sans TC'
            : 'PingFang TC';
        final family = prefs.font.family ?? defaultFamily;
        return MaterialApp(
          title: '紫微斗數',
          scrollBehavior: const _DesktopScrollBehavior(),
          themeMode: themeMode,
          // 字級：在系統字級之上再乘一個倍率
          builder: (context, child) {
            // 功能頁寫死的淺色系顏色在深色模式換成可讀的版本（dark_adapt.dart）
            dkDark = Theme.of(context).brightness == Brightness.dark;
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                  textScaler: TextScaler.linear(mq.textScaler.scale(1) * prefs.scale)),
              child: child!,
            );
          },
          theme: ThemeData(
            colorSchemeSeed: light.accent,
            useMaterial3: true,
            scaffoldBackgroundColor: light.page,
            fontFamily: family,
            fontFamilyFallback: _desktopFontFallback,
          ),
          darkTheme: ThemeData(
            colorSchemeSeed: dark.accent,
            brightness: Brightness.dark,
            useMaterial3: true,
            scaffoldBackgroundColor: dark.page,
            cardColor: Color.lerp(dark.page, Colors.white, 0.05),
            dialogTheme: DialogThemeData(backgroundColor: Color.lerp(dark.page, Colors.white, 0.07)),
            fontFamily: family,
            fontFamilyFallback: _desktopFontFallback,
          ),
          home: ChartPage(loadLibrary: loadLibrary, saveLibrary: saveLibrary),
        );
      },
    );
  }
}

class ChartPage extends StatefulWidget {
  const ChartPage({super.key, this.loadLibrary, this.saveLibrary});
  final Future<LibraryData> Function()? loadLibrary;
  final Future<void> Function(LibraryData)? saveLibrary;

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> with WidgetsBindingObserver {
  final _shareKey = GlobalKey();

  /// 合盤頁「關係判讀」目前選的關係類型（問 AI 合盤時一併附上）
  String _synRelType = 'general';
  bool _appLocked = false;
  bool _onboardingPrompted = false;
  DateTime? _backgroundedAt;
  void _persistCompanion(Map<String, dynamic> patch) {
    if (!_userDataReady) return;
    _library.settings = {..._library.settings, ...patch};
    _persistLibrary().catchError((_) => false);
  }
  late final void Function(Map<String, dynamic>) _companionPersistCb = _persistCompanion;
  AppLockConfig get _appLockConfig =>
      AppLockConfig.fromSettings(_library.settings);
  late final Future<LibraryRepository> _repository = _docDir().then(LibraryRepository.new);
  late final _libraryController = LibraryController(
    read: widget.loadLibrary ?? () async => (await _repository).load(),
    write: widget.saveLibrary ?? (data) async => (await _repository).save(data),
  );
  LibraryData get _library => _libraryController.data;
  // 講義書籤與劃線寫進學習資料（隨備份與 WebDAV）
  late final _lectureMarkHost =
      LectureMarkHost(learning: () => _library.learning, save: () async => _persistLibrary());
  set _library(LibraryData data) => _libraryController.adopt(data);
  bool _userDataReady = false;
  ValueNotifier<int> get _libraryRevision => _libraryController;
  final _settingsController = SettingsController();
  final _chartController = ChartController();
  Map<String, dynamic> _activeRecord = {};
  void _refresh(VoidCallback change) => setState(change);
  late Future<Kb> _kbFuture;
  Map<String, dynamic>? _patterns; // 格局定義（assets/patterns.json）
  Map<String, dynamic>? _topics; // 主題報告定義（assets/topics.json）
  Map<String, dynamic>? _overlayRules; // 進階班疊宮規則與暗合示例（assets/overlay_rules.json）
  Map<String, List<Map<String, dynamic>>> _teach =
      {}; // 各老師條目索引（assets/teachers.json）
  List<Map<String, dynamic>> _teachAll = [];

  DateTime _birthDate = DateTime(1990, 7, 12);
  TimeOfDay _birthTime = const TimeOfDay(hour: 4, minute: 56);
  String _gender = '男';
  int _twinOrder = 1; // 1 = 長胎（或正常盤），2 = 次胎（遷移宮立極）
  bool _privacyMode = false; // 隱私遮罩模式（隱藏姓名與出生年月日）
  int? _year = zw.lunarYearOf(DateTime.now()); // 流年以農曆年為準
  zw.School get _school => _settingsController.school;
  set _school(zw.School school) => _settingsController.school = school;
  String get _geng => _school.geng;
  // 流月／流日／流時選擇（null＝不看）；流時為時辰地支序 0–11
  int? _fm;
  bool _fmLeap = false;
  int? _fd;
  int? _fh;
  zw.Period? get _monthP => _chartController.value?.month;
  zw.Period? get _dayP => _chartController.value?.day;
  zw.Period? get _hourP => _chartController.value?.hour;
  String get _daySolar => _chartController.value?.solar ?? '';
  String _place = ''; // 出生地（真太陽時）；空字串＝不校正
  bool? _dstOverride; // null＝依表自動、false＝當作未實施夏令時、true＝強制夏令時（例：中國 1988/4/10 起算）
  String _hint = ''; // 真太陽時／時辰交界提示
  List<Map<String, dynamic>> get _history => _library.records;
  List<Map<String, dynamic>> _lectures =
      []; // 吳明光第 12–28 節課程大綱（assets/lectures.json）
  final Map<int, int> _lastVideoPos = {}; // 各集影片最後播放秒數（記一筆自動帶入）
  int? _flyingSource, _relativeTarget;
  Set<int> _cardHighlightIndices = const {};
  String? _cardHighlightLabel;
  bool _showSelfHua = false;
  /// 雙擊宮位暫時隱藏飛星箭頭、追蹤連線與飛化標記（來源保留，再雙擊還原）
  bool _flyingHidden = false;
  int? get _shownFlying => _flyingHidden ? null : _flyingSource;
  bool get _shownSelfHua => !_flyingHidden && _showSelfHua;
  bool get _shownTrace => !_flyingHidden && _activeTrace != null;
  SihuaTraceResult? _activeTrace;
  int _activeTraceStep = 0;
  bool _formOpen = false;
  bool _leapMigrated = false; // 手機版生辰表單是否展開
  String _periodTab = '流年'; // 運限列目前展開哪一層
  final Map<String, int> _offsetCache = {};
  String? _resolvingOffsetKey;
  int? _selected; // 正在看的宮位：高亮本宮、三方四正、夾宮、暗合宮
  /// 盤面縮放（手機雙指縮放；桌面用＋－鈕）
  final _zoomCtrl = TransformationController();
  bool _zoomed = false;
  double _boardW = 0;
  double _boardH = 0;
  bool _boardFullscreen = false; // 全螢幕看盤
  /// 投影／上課模式：全螢幕＋字放大＋自動隱私遮罩（不存檔，離開全螢幕即結束）。同 PWA state.projector
  bool _projector = false;
  /// 這次啟動是否已自動檢查過 WebDAV 雲端（N2）
  bool _webdavAutoChecked = false;
  bool _autoBackupChecked = false;
  /// 逐步揭露盤面目前第幾步（0 起，見 board_style.dart revealSteps）；null＝不揭露、全部顯示。同 PWA state.reveal
  int? _reveal;
  bool _revealAt(int step) => _reveal == null || _reveal! >= step;
  /// 講解步驟播放中第幾步（0 起）；null＝沒在講解。同 PWA state.lessonAt
  int? _lessonAt;
  /// 講解錄音與同步時間軸回放（N10 第二步；不進 JSON 備份與 WebDAV）
  RecordingRepository? _recRepo;
  bool _recActive = false;
  int _recStartMs = 0;
  String? _recSessionId;
  String? _recAudioPath;
  String _recMimeType = 'audio/mp4';
  RecordingInitialState? _recInitState;
  final List<RecordingEvent> _recEvents = [];
  int _recElapsedMs = 0;
  Timer? _recTimer;
  String? _recLastPeriodKey;
  RecordingSession? _recPlayingSession;
  bool _recPlayPaused = false;
  bool _recPlayAudioReady = false;
  int _recPlayPosMs = 0;
  Timer? _recPlayTimer;
  Map<String, dynamic>? _recPlayBackup;
  List<RecordingSession> _recSessions = const [];
  /// 撥盤面板開啟中；_dialBackup 為開啟前的生辰（還原原盤用）
  bool _dialOpen = false;
  Map<String, dynamic>? _dialBackup;
  /// 命盤紀錄的盤型快取（共盤）：紀錄內容 → (盤型, 農曆日)
  final Map<String, ({ChartType type, int day})?> _typeMemo = {};
  bool _showLeftPane = true;
  bool _showRightPane = true;
  double? _leftPaneWidth;
  double? _rightPaneWidth;
  final ScrollController _leftPaneScroll = ScrollController();
  final ScrollController _rightPaneScroll = ScrollController();
  /// 畫筆標註（筆跡存在命盤紀錄 annotations）
  final _annot = AnnotationController();
  /// 筆跡存檔排隊（快速連續復原／重做只寫最後一次，套用在最新資料上）
  late final _annotSaver = AnnotationSaver(_writeAnnotations);
  String? _annotKey;
  bool _annotEditingSeen = false;
  static bool get _touchZoom =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  String get _density => densityOf(_library.settings);
  BoardPalette get _palette =>
      boardPalette(themeOf(_library.settings), Theme.of(context).brightness == Brightness.dark);
  String get _borderStyle => borderStyleOf(_library.settings);
  StarPalette get _starPalette =>
      starPaletteOf(_library.settings, Theme.of(context).brightness == Brightness.dark);
  HuaPalette get _huaPal =>
      huaPaletteOf(_library.settings, Theme.of(context).brightness == Brightness.dark);

  /// 飛星箭頭樣式：顏色沒自訂時跟著四化配色
  ArrowStyle get _arrow => arrowNotifier.value.followHua(_huaPal.hua);

  zw.Chart? get _chart => _chartController.value?.chart;
  zw.Overlay? get _overlay => _chartController.value?.overlay;
  String? _error;
  late final TextEditingController _yearCtrl;

  /// 離線城市表（約 2,000 個）；命盤紀錄的出生地可能是 city:… 鍵，載入紀錄前要先備好
  late final Future<void> _citiesReady = CityTable.instance != null
      ? Future<void>.value()
      : rootBundle.loadString('assets/cities.json').then((s) {
          CityTable.instance = CityTable.parse(s);
        }).catchError((Object _) {});

  /// 農民曆宜忌表（擇日、今天宜忌用；載入失敗就不顯示黃曆）
  late final Future<void> _almanacReady = AlmanacTable.instance != null
      ? Future<void>.value()
      : rootBundle.loadString('assets/almanac.json').then((s) {
          AlmanacTable.instance = AlmanacTable.parse(s);
        }).catchError((Object _) {});

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LectureMarkHost.current = _lectureMarkHost;
    _yearCtrl = TextEditingController(text: _year?.toString() ?? '');
    _annot.onChanged = _saveAnnotations;
    _annot.onStylusOnlyChanged = (v) => _setBoardFlag('annoStylusOnly', v);
    _annot.onRecordEvent = _onRecordingEvent;
    // 進出畫筆模式時重建盤面（停用縮放手勢、宮格點選）
    _annot.addListener(() {
      if (_annotEditingSeen != _annot.editing) {
        _annotEditingSeen = _annot.editing;
        if (mounted) setState(() {});
      }
    });
    _almanacReady.then((_) {
      if (mounted) setState(() {});
    });
    _kbFuture = rootBundle.loadString('assets/kb.json').then(Kb.fromJsonString);
    rootBundle.loadString('assets/patterns.json').then((s) {
      if (mounted) {
        setState(() => _patterns = jsonDecode(s) as Map<String, dynamic>);
      }
    });
    rootBundle.loadString('assets/topics.json').then((s) {
      if (mounted) {
        setState(() => _topics = jsonDecode(s) as Map<String, dynamic>);
      }
    });
    rootBundle.loadString('assets/overlay_rules.json').then((s) {
      if (mounted) {
        setState(() => _overlayRules = jsonDecode(s) as Map<String, dynamic>);
      }
    });
    rootBundle.loadString('assets/lectures.json').then((s) {
      final eps = ((jsonDecode(s) as Map<String, dynamic>)['episodes'] as List)
          .cast<Map<String, dynamic>>();
      if (mounted) setState(() => _lectures = eps);
    });
    rootBundle.loadString('assets/teachers.json').then((s) {
      final all = ((jsonDecode(s) as Map<String, dynamic>)['entries'] as List)
          .cast<Map<String, dynamic>>();
      final idx = <String, List<Map<String, dynamic>>>{};
      for (final e in all) {
        idx.putIfAbsent(_teachKey(e), () => []).add(e);
      }
      if (mounted) {
        setState(() {
          _teachAll = all;
          _teach = idx;
        });
      }
    });
    _rebuild();
    CompanionController.instance.onPersist = _companionPersistCb;
    _loadHistory();
  }

  void _maybeShowOnboarding() {
    if (!mounted ||
        _onboardingPrompted ||
        !_userDataReady ||
        _appLocked ||
        widget.loadLibrary != null ||
        CompanionController.instance.hasOnboarded) {
      return;
    }
    _onboardingPrompted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !_appLocked &&
          !CompanionController.instance.hasOnboarded) {
        showCompanionOnboardingTour(context);
      }
    });
  }

  // 門派設定存在 App 資料夾（Windows 正式桌面版使用 ApplicationSupport，若舊文件夾已有資料則沿用）
  Future<String> _docDir() async {
    if (!kIsWeb &&
        Platform.isWindows &&
        !Platform.environment.containsKey('FLUTTER_TEST')) {
      final support = await getApplicationSupportDirectory();
      if (File('${support.path}/library.json').existsSync()) {
        return support.path;
      }
      try {
        final docs = await getApplicationDocumentsDirectory();
        if (File('${docs.path}/library.json').existsSync()) {
          return docs.path;
        }
      } catch (_) {}
      return support.path;
    }
    return (await getApplicationDocumentsDirectory()).path;
  }

  Future<void> _setSchool(zw.School s) async {
    _school = s;
    _rebuild();
    try {
      _library.settings = {..._library.settings, ...s.toJson()};
      await _persistLibrary();
    } catch (_) {/* 寫不進去不影響排盤 */}
  }

  /// 盤面是否顯示神煞雜曜（存在 library.json 的 settings）
  bool get _showShensha => _library.settings['showShensha'] == true;

  /// 盤面是否顯示延伸古法小星（月馬、副截空、副旬空、月破、天赦、劫煞）
  bool get _showExtendedStars => _library.settings['showExtendedStars'] == true;

  /// 盤面是否顯示十二神（長生、博士、歲前、將前）
  bool get _showTwelveGods => _library.settings['showTwelveGods'] == true;

  /// 宮格下方顯示幾層運限宮名（0～3，預設 1：只顯示最內層）
  int get _palaceLabelCount {
    final v = _library.settings['palaceLabelLayers'];
    return v is int && v >= 0 && v <= 3 ? v : 1;
  }

  Future<void> _setPalaceLabelCount(int v) async {
    setState(() =>
        _library.settings = {..._library.settings, 'palaceLabelLayers': v});
    try {
      await _persistLibrary();
    } catch (_) {/* 寫不進去不影響排盤 */}
  }

  /// 盤面是否顯示小限宮名標籤（男順女逆虛歲）
  bool get _showXiaoxian => _library.settings['showXiaoxian'] == true;

  Future<void> _setShowXiaoxian(bool v) async {
    setState(() =>
        _library.settings = {..._library.settings, 'showXiaoxian': v});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  /// 疊盤顯示模式：false=三層滑動窗口（標準），true=全層展開
  bool get _fullLayers => _library.settings['fullLayers'] == true;

  Future<void> _setFullLayers(bool v) async {
    setState(() =>
        _library.settings = {..._library.settings, 'fullLayers': v});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  Future<void> _setShowTwelveGods(bool v) async {
    setState(() =>
        _library.settings = {..._library.settings, 'showTwelveGods': v});
    try {
      await _persistLibrary();
    } catch (_) {/* 寫不進去不影響排盤 */}
  }

  Future<void> _setShowShensha(bool v) async {
    setState(() => _library.settings = {..._library.settings, 'showShensha': v});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  Future<void> _setShowExtendedStars(bool v) async {
    setState(() => _library.settings = {..._library.settings, 'showExtendedStars': v});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  /// 每宮列出流年、小限虛歲（預設關閉；完整盤開啟）
  bool get _showPalaceAges => _library.settings['showPalaceAges'] == true;

  /// 盤外圍標示方位（預設關閉；完整盤開啟）
  bool get _showDirections => _library.settings['showDirections'] == true;

  /// 盤面字級分項倍率（主星、輔星、宮名、運限、十二神）
  Map<String, double> get _boardFont {
    final f = boardFontOf(_library.settings);
    return _projector ? projectorFont(f) : f;
  }

  /// 投影模式中宮只顯示虛歲（不列生日與時間）
  bool get _projectorAgeOnly => projectorAgeOnlyOf(_library.settings);

  /// 進入投影／上課模式
  void _startProjector() {
    _projector = true;
    if (_boardFullscreen) {
      setState(() {});
    } else {
      _setBoardFullscreen(true);
    }
  }

  /// 已隱藏的星曜組
  Set<String> get _hiddenStars => hiddenStarGroupsOf(_library.settings);

  /// 自化以宮格邊緣箭頭常駐顯示
  bool get _selfHuaArrows => selfHuaDisplayOf(_library.settings) == 'arrow';

  /// 盤面隱藏的四化（祿權科忌篩選）
  Set<String> get _hiddenHua => hiddenHuaOf(_library.settings);

  /// 聚焦遮罩：選了宮位時，與本宮無關（非三方四正、夾宮、暗合）的宮調暗。同 PWA prefs focusMask
  bool get _focusMask => focusMaskOf(_library.settings);

  /// 向心自化畫成穿過中宮的長線
  bool get _selfHuaLong => selfHuaLongOf(_library.settings);

  /// 盤面版型：classic 現代卡片 / traditional 傳統直書
  String get _boardLayout => boardLayoutOf(_library.settings);

  Future<void> _setBoardLayout(String layout) => _applyBoardSettings({'boardLayout': layout});

  /// 套用一組盤面設定（字級、分組開關、模式）並存檔
  Future<void> _applyBoardSettings(Map<String, dynamic> patch) async {
    setState(() => _library.settings = {..._library.settings, ...patch});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  Future<void> _setBoardFlag(String key, bool v) async {
    setState(() => _library.settings = {..._library.settings, key: v});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  /// 全螢幕看盤：只留命盤，隱藏工具列、運限列與系統列
  void _setBoardFullscreen(bool on) {
    if (on == _boardFullscreen) return;
    if (_zoomed) {
      _zoomCtrl.value = Matrix4.identity();
      _zoomed = false;
    }
    setState(() {
      _boardFullscreen = on;
      if (!on) _projector = false;
    });
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(
          on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
    }
  }

  /// 今天的農曆年，每天只算一次（toLunar 要跑天文計算）
  int get _thisLunarYear {
    final now = DateTime.now();
    final key = now.year * 10000 + now.month * 100 + now.day;
    if (_thisLunarYearKey != key) {
      _thisLunarYearKey = key;
      _thisLunarYearValue = zw.lunarYearOf(now);
    }
    return _thisLunarYearValue;
  }

  static int _thisLunarYearKey = 0, _thisLunarYearValue = 0;

  /// 雙擊宮位：隱藏／顯示畫面上的飛星箭頭、四化追蹤連線與飛化標記
  void _toggleFlyingHidden() {
    if (_flyingSource == null && _activeTrace == null && !_showSelfHua) {
      _message('目前沒有飛星可隱藏；單擊宮位顯示該宮飛星');
      return;
    }
    setState(() => _flyingHidden = !_flyingHidden);
    _message(_flyingHidden ? '已隱藏飛星，雙擊宮位可再顯示' : '已顯示飛星');
  }

  /// 已下載的字型要先從本機載入；檔案不見了就退回系統字型
  Future<void> _loadSavedFont() async {
    final f = displayNotifier.value.font;
    if (f.bundled) return;
    try {
      if (!await FontStore(await _docDir()).ensureLoaded(f)) {
        displayNotifier.value = displayNotifier.value.copyWith(fontKey: 'system');
      }
    } catch (_) {
      displayNotifier.value = displayNotifier.value.copyWith(fontKey: 'system');
    }
  }

  Future<void> _openDisplaySettings() async {
    final dir = await _docDir();
    if (!mounted) return;
    Future<void> save(Map<String, dynamic> patch) async {
      _library.settings = {..._library.settings, ...patch};
      DisplayNames.apply(_library.settings);
      await _persistLibrary();
      _refresh(() {}); // 盤面箭頭、中宮跟著重畫
    }

    // 分頁：文字與字型／盤面字級／顯示項目／自化與箭頭／中宮／安星規則
    var tab = 'text';
    await _sheet<void>((ctx, setSheet) {
      Widget body;
      switch (tab) {
        case 'font':
          body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: _boardFontItems(setSheet));
        case 'items':
          body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ..._boardDisplayItems(setSheet),
            BorderAndStarSection(settings: () => _library.settings, onSave: save),
          ]);
        case 'hua':
          body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ..._selfHuaDisplayItems(setSheet),
            ArrowSettingsSection(onSave: save),
          ]);
        case 'center':
          body = CenterSettingsSection(settings: () => _library.settings, onSave: save);
        case 'rules':
          body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('安星規則', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const Text('四化版本、換年分界、晚子時、閏月、火鈴、天馬、小限順逆、雜曜安星、亮度流派與天地人盤，'
                '都在「門派設定」調整；改了會立即重排。',
                style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              key: const ValueKey('ds-open-school'),
              icon: const Icon(Icons.tune),
              label: const Text('開啟門派設定'),
              onPressed: () {
                Navigator.pop(ctx);
                _openSettings();
              },
            ),
          ]);
        default:
          body = DisplaySettingsView(
            fontDir: dir,
            onSave: save,
            showTitle: false,
            extraSections: [DisplayNamesSection(settings: () => _library.settings, onSave: save)],
          );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('顯示設定', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (k, label) in const [
            ('text', '文字與字型'),
            ('font', '盤面字級'),
            ('items', '顯示項目'),
            ('hua', '自化與箭頭'),
            ('center', '中宮'),
            ('rules', '安星規則'),
          ])
            ChoiceChip(
              key: ValueKey('ds-tab-$k'),
              label: Text(label, style: const TextStyle(fontSize: 12)),
              selected: tab == k,
              onSelected: (_) => setSheet(() => tab = k),
            ),
        ]),
        const Divider(height: 20),
        body,
      ]);
    });
  }

  /// 宮名顯示切換（交友／僕役、官祿／事業）：只換顯示，內部查表仍用原名
  void _setPalaceNaming(String key, String value) {
    _library.settings = {..._library.settings, key: value};
    zw.PalaceNaming.apply(_library.settings);
    DisplayNames.apply(_library.settings);
    _persistLibrary().catchError((_) => false);
    _refresh(() {});
  }

  void _setYear(int? y) {
    _year = y;
    _yearCtrl.text = y?.toString() ?? '';
    _rebuild();
  }

  Future<void> _loadHistory() async {
    try {
      await _citiesReady;
      final data = await _libraryController.load();
      if (!mounted) return;
      _refresh(() {
        _library = data;
        // 0.23.0：閏月預設由「本月」改「月中」；舊版每次存檔都寫入「本月」，轉換一次
        if (data.settings['leapRuleVersion'] != 2) {
          if (data.settings['leap'] == '本月') {
            data.settings['leap'] = '月中';
            _leapMigrated = true;
          }
          data.settings['leapRuleVersion'] = 2;
        }
        _school = zw.School.fromJson(data.settings);
        zw.PalaceNaming.apply(data.settings);
        DisplayNames.apply(data.settings);
        displayNotifier.value = DisplayPrefs.fromSettings(data.settings);
        applyAppearance(data.settings);
        arrowNotifier.value = ArrowStyle.fromJson(data.settings['arrowStyle']);
        final rate = data.settings['ttsRate'];
        if (rate is num) TtsService.instance.rate = rate.toDouble();
        CompanionController.instance.applySettings(data.settings);
        final lockCfg = AppLockConfig.fromSettings(data.settings);
        if (lockCfg.isConfigured) {
          _appLocked = true;
        }
      });
      final lockRaw = data.settings['appLock'];
      if (lockRaw is Map &&
          lockRaw['enabled'] == true &&
          !AppLockConfig.fromSettings(data.settings).isConfigured) {
        _message('本機安全憑證區找不到啟動鎖 PIN，已暫時解除鎖定，請至「我的 → App 啟動鎖」重新設定。');
      }
      _rebuild();
      unawaited(_loadSavedFont());
      if (data.recoveryNotice != null) _message(data.recoveryNotice!);
      if (_leapMigrated) {
        _leapMigrated = false;
        await _persistLibrary();
        _message('閏月規則已改為「月中」（閏月 16 日起算下個月，與多數排盤程式相同）；可在門派設定改回。');
      }
    } catch (e) {
      if (e is! MissingPluginException) _message('本機資料無法載入：$e；原始檔仍保留。');
    } finally {
      if (mounted) _refresh(() => _userDataReady = true);
    }
    if (mounted) {
      unawaited(_afterLibraryLoaded());
      _maybeShowOnboarding();
      unawaited(_maybeAutoCheckWebDav());
      unawaited(_maybeAutoBackup());
    }
  }

  Map<String, dynamic> _currentInput() => {
        ..._activeRecord,
        'date':
            '${_birthDate.year}-${_two(_birthDate.month)}-${_two(_birthDate.day)}',
        'time': '${_two(_birthTime.hour)}:${_two(_birthTime.minute)}',
        'gender': _gender,
        'twinOrder': _twinOrder,
        'privacy': _privacyMode,
        'year': _year,
        'place': _place,
        'placeName':
            _customPlace(_place)?['name'] ?? (_place.isEmpty ? '未校正' : _place),
        if (_dstOverride != null && _place.isNotEmpty) 'dstOverride': _dstOverride,
        'school': _school.toJson(),
        'flow': {'month': _fm, 'leap': _fmLeap, 'day': _fd, 'hour': _fh},
      };

  Future<bool> _saveHistory(List<Map<String, dynamic>> list,
      {String? newProfile}) async {
    final next = LibraryData.fromJson({..._library.toJson(), 'records': list});
    if (_activeRecord.isEmpty && newProfile != null) {
      final owner = _eventOwner;
      for (final row in [...next.events, ...next.assessments, ...next.snapshots]) {
        if (row['profile'] == owner) {
          row['profile'] = newProfile;
          if (row['input'] is Map) row['input'] = {...(row['input'] as Map), 'id': newProfile};
        }
      }
    }
    final ok = await _persistLibrary(next);
    if (ok && _activeRecord.isNotEmpty) {
      _activeRecord = next.records
              .where((r) =>
                  LibraryData.identity(r) ==
                  LibraryData.identity(_activeRecord))
              .firstOrNull ??
          {};
    }
    return ok;
  }

  void _applyInput(Map<String, dynamic> i) {
    _activeRecord = Map<String, dynamic>.from(i);
    if (i['school'] is Map) {
      _school = zw.School.fromJson(Map<String, dynamic>.from(i['school']));
    }
    final flow = i['flow'] as Map? ?? {};
    _fm = flow['month'] as int?;
    _fmLeap = flow['leap'] == true;
    _fd = flow['day'] as int?;
    _fh = flow['hour'] as int?;
    final d = DateTime.parse(i['date'] as String);
    final t = (i['time'] as String).split(':').map(int.parse).toList();
    _birthDate = DateTime(d.year, d.month, d.day);
    _birthTime = TimeOfDay(hour: t[0], minute: t[1]);
    _gender = i['gender'] as String;
    _twinOrder = i['twinOrder'] is int ? i['twinOrder'] as int : 1;
    _year = i['year'] as int?;
    _yearCtrl.text = _year?.toString() ?? '';
    _place = ex.places.containsKey(i['place']) ||
            _customPlace(i['place'] as String? ?? '') != null
        ? i['place'] as String
        : '';
    _dstOverride = i['dstOverride'] is bool ? i['dstOverride'] as bool : null;
    _rebuild();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
      _flushUsageSave();
    } else if (state == AppLifecycleState.resumed) {
      if (_userDataReady &&
          !_appLocked &&
          _appLockConfig.shouldRelock(_backgroundedAt, DateTime.now())) {
        setState(() => _appLocked = true);
      }
      _backgroundedAt = null;
    }
  }

  Future<void> _openAppLockSettings() async {
    await showDialog<void>(
      context: context,
      builder: (_) => AppLockSettingsDialog(
        initial: _appLockConfig,
        onSave: (next) async {
          _library.settings = {
            ..._library.settings,
            LibraryData.appLockSetting: next.toJson(),
          };
          return _persistLibrary();
        },
        onLockNow: () {
          if (mounted && _appLockConfig.isConfigured) {
            setState(() => _appLocked = true);
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (identical(LectureMarkHost.current, _lectureMarkHost)) LectureMarkHost.current = null;
    if (identical(CompanionController.instance.onPersist, _companionPersistCb)) {
      CompanionController.instance.onPersist = null;
    }
    _yearCtrl.dispose();
    _usageSaveTimer?.cancel();
    _recTimer?.cancel();
    _recPlayTimer?.cancel();
    if (_recPlayingSession != null) {
      AudioService.stopPlayback().catchError((_) {});
    }
    _leftPaneScroll.dispose();
    _rightPaneScroll.dispose();
    _annot.dispose();
    _zoomCtrl.dispose();
    _libraryRevision.dispose();
    _settingsController.dispose();
    _chartController.dispose();
    super.dispose();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  String _placeDstRegion(String place) {
    final pl = ex.places[place];
    if (pl != null) return pl.$2;
    final custom = _customPlace(place);
    if (custom != null && custom['offsetMinutes'] == null) {
      return ex.dstRegionForZone(custom['zone'] as String?);
    }
    return '';
  }

  ({String extraHint, String buttonLabel, bool? nextDst})? _dstPromptFor(
      DateTime clock, String place,
      {bool? dst}) {
    final region = _placeDstRegion(place);
    return region.isEmpty ? null : ex.dstPrompt(clock, region, dst);
  }

  void _toggleDst(bool? next) {
    _dstOverride = next;
    _rebuild();
  }

  /// 出生地的真太陽時換算；不校正時回傳 null（_effectiveBirth 與校正步驟共用）
  ({ex.SolarResult r, double longitude, String label})? _solarFor(DateTime clock, String place,
      {bool? dst}) {
    final pl = ex.places[place];
    final custom = _customPlace(place);
    if (pl == null && custom == null) return null;
    final region = _placeDstRegion(place);
    final useDst = dst != null && region.isNotEmpty && ex.dstStatus(clock, region) != 'utc9';
    final offset = custom == null
        ? null
        : ((custom['offsetMinutes'] as num?)?.toInt() ??
            _offsetCache[_offsetKey(clock, place)]);
    if (!useDst && custom != null && offset == null) throw StateError('尚未取得出生地時區');
    final longitude = custom == null ? pl!.$1 : (custom['longitude'] as num).toDouble();
    final r = ex.trueSolar(clock,
        longitude: longitude,
        region: region,
        dst: useDst ? dst : null,
        offsetHours: useDst || offset == null ? null : offset / 60);
    return (r: r, longitude: longitude, label: custom == null ? place : custom['name'] as String? ?? '');
  }

  /// 真太陽時校正步驟（N8）：時區、經度、均時差逐步列出
  void _showSolarSteps() {
    final clock = DateTime.utc(_birthDate.year, _birthDate.month, _birthDate.day, _birthTime.hour, _birthTime.minute);
    ({ex.SolarResult r, double longitude, String label})? s;
    try {
      s = _solarFor(clock, _place, dst: _dstOverride);
    } catch (_) {}
    if (s == null) {
      _message('沒有選出生地，排盤直接用鐘錶時間');
      return;
    }
    final steps = ex.trueSolarSteps(clock, s.longitude, s.r, place: s.label);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('真太陽時怎麼算'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${i + 1}. ${steps[i]}', key: ValueKey('solar-step-$i'), style: const TextStyle(fontSize: 13.5, height: 1.5)),
              ),
            Text('紫微斗數以出生地的太陽位置定時辰，所以用真太陽時排盤；台灣 1946–1979 與中國 1986–1991 曾實行夏令時（部分資料 1988 年自 4/10 起算），若長輩口述未撥鐘可直接切換，或用「定盤」比對。',
                style: TextStyle(fontSize: 11.5, color: dk(const Color(0xFF8A8378)))),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了'))],
      ),
    );
  }

  /// 鐘錶時間 -> 排盤用時間（真太陽時）與提示
  (DateTime, String) _effectiveBirth(DateTime clock, String place, {bool? dst}) {
    final solar = _solarFor(clock, place, dst: dst);
    if (solar == null) {
      return (
        clock,
        ex.nearHourBoundary(clock.hour, clock.minute)
            ? '時辰交界附近，建議選出生地校正真太陽時，或用「定盤」比對'
            : ''
      );
    }
    final pl = ex.places[place];
    final custom = _customPlace(place);
    final r = solar.r;
    String f(double v) => '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(1)}';
    final parts = [
      if (r.dstMin != 0)
        '${custom != null ? '時區校正' : pl!.$2 == '台灣' && clock.year < 1946 ? 'UTC+9' : '日光節約'} ${f(r.dstMin)}',
      '經度 ${f(r.lonMin)}',
      '均時差 ${f(r.eotMin)}',
    ];
    final t = r.time;
    final shift = t.day != clock.day ? '（${t.month}/${t.day}）' : '';
    var note =
        '真太陽時 ${_two(t.hour)}:${_two(t.minute)}$shift　${parts.join('、')} 分';
    final dstInfo = _dstPromptFor(clock, place, dst: dst);
    if (dstInfo != null) note += '　${dstInfo.extraHint}';
    if (ex.nearHourBoundary(t.hour, t.minute)) note += '　⚠ 時辰交界附近，可用「定盤」比對';
    return (t, note);
  }

  void _rebuild() {
    if (!mounted) return;
    final clock = DateTime.utc(_birthDate.year, _birthDate.month,
        _birthDate.day, _birthTime.hour, _birthTime.minute);
    final custom = _customPlace(_place);
    final region = _placeDstRegion(_place);
    final useDst = _dstOverride != null && region.isNotEmpty && ex.dstStatus(clock, region) != 'utc9';
    if (!useDst && custom != null &&
        custom['offsetMinutes'] == null &&
        !_offsetCache.containsKey(_offsetKey(clock, _place))) {
      _resolveBirthPlace(clock);
      return;
    }
    try {
      final (b, hint) = _effectiveBirth(
          DateTime.utc(_birthDate.year, _birthDate.month, _birthDate.day,
              _birthTime.hour, _birthTime.minute),
          _place,
          dst: _dstOverride);
      final result = _chartController.calculate(b, _gender, _school, _twinOrder,
          year: _year, month: _fm, leap: _fmLeap, day: _fd, hour: _fh);
      _year = result.year;
      _yearCtrl.text = _year?.toString() ?? '';
      _fmLeap = result.leap;
      _fd = result.flowDay;
      if (_recActive) {
        final pk = '$_year|$_fm|$_fmLeap';
        if (pk != _recLastPeriodKey) {
          _recLastPeriodKey = pk;
          _recordEvent('period_change', {'year': _year, 'month': _fm, 'monthLeap': _fmLeap});
        }
      }
      setState(() { _hint = hint; _error = null; });
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(1600),
      lastDate: DateTime(2600, 12, 31),
    );
    if (picked != null) {
      _birthDate = picked;
      _rebuild();
    }
  }

  Future<void> _pickTime() async {
    final picked =
        await showTimePicker(context: context, initialTime: _birthTime);
    if (picked != null) {
      _birthTime = picked;
      _rebuild();
    }
  }

  /// 他家命盤匯入：核對後的生辰是他家盤的時辰，取消出生地真太陽時校正以免時辰跳格
  Future<void> _openChartOcrImport() async {
    final out = await ChartOcrImportDialog.show(context, school: _school, ai: AiSettingsStore.read(_library.settings));
    if (out == null || !mounted) return;
    final hadPlace = _place.isNotEmpty;
    setState(() {
      _birthDate = out.date;
      _birthTime = out.time;
      _gender = out.gender;
      _place = '';
      _dstOverride = null;
      _twinOrder = 1;
    });
    _rebuild();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('已帶入${out.name != null ? '「${out.name}」' : '他家命盤'}的生辰'
          '${out.verified ? '，盤面驗證一致' : ''}${hadPlace ? '；已取消出生地真太陽時校正，與他家盤時辰一致' : ''}'),
      duration: const Duration(seconds: 4),
    ));
  }

  Future<void> _openVoiceBirth() async {
    final output = await VoiceBirthDialog.show(context, initialGender: _gender);
    if (output != null && mounted) {
      setState(() {
        _birthDate = output.date;
        _birthTime = output.time;
        _gender = output.gender;
        _rebuild();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已套用【${output.language}】生辰：${output.rawText}'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_userDataReady && _appLocked && _appLockConfig.isConfigured) {
      return AppLockScreen(
        config: _appLockConfig,
        onUnlocked: () {
          setState(() {
            _appLocked = false;
            _backgroundedAt = null;
          });
          _maybeShowOnboarding();
        },
      );
    }
    if (_boardFullscreen && _chart != null && _userDataReady) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _setBoardFullscreen(false);
        },
        child: Focus(
          autofocus: true,
          onKeyEvent: (node, e) {
            if (e is! KeyDownEvent) return KeyEventResult.ignored;
            // 講解步驟優先：→／空白鍵／PageDown 下一步、←／PageUp 上一步
            if (_lessonAt != null) {
              if (e.logicalKey == LogicalKeyboardKey.arrowRight ||
                  e.logicalKey == LogicalKeyboardKey.space ||
                  e.logicalKey == LogicalKeyboardKey.pageDown) {
                _stepLesson(1);
                return KeyEventResult.handled;
              }
              if (e.logicalKey == LogicalKeyboardKey.arrowLeft || e.logicalKey == LogicalKeyboardKey.pageUp) {
                _stepLesson(-1);
                return KeyEventResult.handled;
              }
            }
            // 逐步揭露：→／空白鍵下一步、←上一步（投影時用簡報筆翻頁）
            if (_reveal != null) {
              if (e.logicalKey == LogicalKeyboardKey.arrowRight ||
                  e.logicalKey == LogicalKeyboardKey.space ||
                  e.logicalKey == LogicalKeyboardKey.pageDown) {
                _stepReveal(1);
                return KeyEventResult.handled;
              }
              if (e.logicalKey == LogicalKeyboardKey.arrowLeft || e.logicalKey == LogicalKeyboardKey.pageUp) {
                _stepReveal(-1);
                return KeyEventResult.handled;
              }
            }
            if (e.logicalKey == LogicalKeyboardKey.escape ||
                e.logicalKey == LogicalKeyboardKey.f11) {
              _setBoardFullscreen(false);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Scaffold(
            key: const ValueKey('board-fullscreen'),
            backgroundColor: _palette.board,
            body: SafeArea(
              child: FutureBuilder<Kb>(
                future: _kbFuture,
                builder: (context, snapshot) => !snapshot.hasData
                    ? const SizedBox.shrink()
                    : Column(children: [
                        if (_projector) _projectorBar(),
                        _annotationBar(),
                        Expanded(child: Center(child: _buildChart(snapshot.data!))),
                      ]),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('紫微斗數'),
        actions: [
          if (_userDataReady && _appLockConfig.isConfigured)
            IconButton(
              key: const ValueKey('app-lock-now-btn'),
              tooltip: '立即鎖定 App',
              icon: const Icon(Icons.lock_outline),
              onPressed: () => setState(() => _appLocked = true),
            ),
          if (_wide) ...[
            IconButton(
              key: const ValueKey('wide-toggle-left'),
              tooltip: _showLeftPane ? '收合左側面板（Ctrl+B）' : '顯示左側面板（Ctrl+B）',
              icon: Icon(_showLeftPane ? Icons.view_sidebar : Icons.view_sidebar_outlined),
              onPressed: () => setState(() => _showLeftPane = !_showLeftPane),
            ),
            IconButton(
              key: const ValueKey('wide-toggle-right'),
              tooltip: _showRightPane ? '收合右側解讀（Ctrl+I）' : '顯示右側解讀（Ctrl+I）',
              icon: Icon(_showRightPane ? Icons.vertical_split : Icons.vertical_split_outlined),
              onPressed: () => setState(() => _showRightPane = !_showRightPane),
            ),
            IconButton(
              key: const ValueKey('wide-fullscreen-btn'),
              tooltip: '命盤全螢幕（F11）',
              icon: const Icon(Icons.fullscreen),
              onPressed: _chart == null ? null : () => _setBoardFullscreen(true),
            ),
            _saveButton(icon: true),
          ],
          IconButton(
              tooltip: '教材全文搜尋',
              icon: const Icon(Icons.search),
              onPressed: _userDataReady ? _openSearch : null),
          IconButton(
            tooltip: '門派設定',
            icon: Badge(
                isLabelVisible: !_school.isDefault,
                smallSize: 7,
                child: const Icon(Icons.tune)),
            onPressed: _userDataReady ? _openSettings : null,
          ),
          IconButton(
            onPressed: _chart == null ? null : _share,
            icon: const Icon(Icons.ios_share),
            tooltip: '分享命盤圖',
          ),
        ],
      ),
      // 主題列＋功能導覽列放在 bottomNavigationBar，SnackBar 會浮在它上方、不擋按鈕
      bottomNavigationBar: _wide
          ? null
          : FutureBuilder<Kb>(
              future: _kbFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData || !_userDataReady) {
                  return const SizedBox.shrink();
                }
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  _buildTopicBar(snapshot.data!, safeBottom: false),
                  _buildDock(snapshot.data!),
                ]);
              },
            ),
      body: FutureBuilder<Kb>(
        future: _kbFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData || !_userDataReady) {
            return const Center(child: CircularProgressIndicator());
          }
          final kb = snapshot.data!;
          if (_wide) return _buildWideLayout(kb);
          // 命盤優先：生辰收成一行摘要，功能收進底部導覽列；右下角常駐導覽伴侶懸浮掛件
          return Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildBirthSummary(kb),
                          _calendarBanner(),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(_error!,
                                  style: const TextStyle(color: Colors.red)),
                            ),
                          _buildPeriodBar(),
                          _toolsStatus(),
                          _quickBar(kb),
                          _boardModeBar(kb),
                          _annotationBar(),
                          _buildChart(kb),
                          if (_dialOpen) _dialPanel(),
                          _traceStepsPanel(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              CompanionFloatingWidget(
                chart: _chart,
                onAskAi: (prompt) => _openAiAssistant(
                  kb,
                  initialTab: 1,
                  initialPrompt: prompt,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

}
