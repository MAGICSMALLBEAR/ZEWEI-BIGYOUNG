/// 紫微斗數：主畫面（表單 + 十二宮 + 解讀 + 分享圖）
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show rootBundle, MissingPluginException, Clipboard, ClipboardData, KeyDownEvent, KeyRepeatEvent, KeyEvent, LogicalKeyboardKey;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'bazi.dart' as bz;
import 'center_panel.dart';
import 'center_settings_ui.dart';
import 'extra.dart' as ex;
import 'kb.dart';
import 'lecture_pages.dart';
import 'patterns.dart' as pt;
import 'topics.dart' as tp;
import 'yindong.dart' as yd;
import 'ziwei.dart' as zw;
import 'library_data.dart';
import 'device_services.dart';
import 'arrow_style.dart';
import 'arrow_settings_ui.dart';
import 'display_prefs.dart';
import 'display_settings_ui.dart';
import 'feature_widgets.dart';
import 'lunar_input.dart';
import 'content_search.dart';
import 'rectification.dart';
import 'comparison_chart.dart';
import 'palace_tools.dart';
import 'report_export.dart';
import 'place_editor.dart';
import 'divination_records.dart';
import 'cards_ui.dart';
import 'calendar_ui.dart';
import 'ai_assistant_ui.dart';
import 'share_templates.dart';
import 'health_map_ui.dart';
import 'custom_patterns_ui.dart';
import 'event_log_ui.dart';
import 'yingqi_ui.dart';
import 'similar_charts_ui.dart';
import 'group_synastry.dart';
import 'group_synastry_ui.dart';
import 'webdav_sync.dart';
import 'voice_birth_ui.dart';
import 'flying_painter.dart';
import 'flying_table_ui.dart';
import 'sihua_trace.dart';
import 'topic_diagnostic_ui.dart';
import 'sihua_trace_painter.dart';
import 'sihua_trace_ui.dart';
import 'divination_ui.dart';
import 'fortune_curve_ui.dart';
import 'shensha.dart' as ss;
import 'zeri.dart' as zr;
import 'chart_search_ui.dart';
import 'tts_service.dart';
import 'record_stats.dart';
import 'chart_search.dart';
import 'daily_brief.dart';
import 'board_style.dart';
import 'cities.dart';
import 'career_fit.dart';
import 'natal_topics.dart';
import 'almanac.dart';
import 'leap_rule.dart';
import 'chart_link.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'daily_service.dart';
import 'daily_reminder_ui.dart';

part 'records_ui.dart';
part 'learning_ui.dart';
part 'video_ui.dart';
part 'rectification_ui.dart';
part 'comparison_ui.dart';
part 'palace_tools_ui.dart';
part 'report_ui.dart';
part 'places_ui.dart';
part 'shensha_ui.dart';
part 'wide_layout.dart';
part 'record_stats_ui.dart';
part 'zeri_ui.dart';
part 'layout_ui.dart';
part 'daily_part.dart';
part 'link_part.dart';
part 'palace_note_part.dart';
part 'quick_part.dart';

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

class ZiweiApp extends StatelessWidget {
  const ZiweiApp({super.key, this.loadLibrary, this.saveLibrary});
  final Future<LibraryData> Function()? loadLibrary;
  final Future<void> Function(LibraryData)? saveLibrary;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([themeNotifier, displayNotifier]),
      builder: (context, _) {
        final themeMode = themeNotifier.value;
        final prefs = displayNotifier.value;
        // 系統預設時沿用原本的字型設定（iOS 蘋方，其他平台由系統退回）
        final family = prefs.font.family ?? 'PingFang TC';
        return MaterialApp(
          title: '紫微斗數',
          themeMode: themeMode,
          // 字級：在系統字級之上再乘一個倍率
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                  textScaler: TextScaler.linear(mq.textScaler.scale(1) * prefs.scale)),
              child: child!,
            );
          },
          theme: ThemeData(
            colorSchemeSeed: const Color(0xFF9C2B23),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFFFAF8F4),
            fontFamily: family,
          ),
          darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFFE57373),
            brightness: Brightness.dark,
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFF141418),
            cardColor: const Color(0xFF1E1E24),
            dialogBackgroundColor: const Color(0xFF23232A),
            fontFamily: family,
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

class _ChartPageState extends State<ChartPage> {
  final _shareKey = GlobalKey();
  LibraryData _library = LibraryData();
  bool _userDataReady = false;
  final _libraryRevision = ValueNotifier<int>(0);
  Map<String, dynamic> _activeRecord = {};
  void _refresh(VoidCallback change) => setState(change);
  late Future<Kb> _kbFuture;
  Map<String, dynamic>? _patterns; // 格局定義（assets/patterns.json）
  Map<String, dynamic>? _topics; // 主題報告定義（assets/topics.json）
  Map<String, List<Map<String, dynamic>>> _teach =
      {}; // 各老師條目索引（assets/teachers.json）
  List<Map<String, dynamic>> _teachAll = [];

  DateTime _birthDate = DateTime(1990, 7, 12);
  TimeOfDay _birthTime = const TimeOfDay(hour: 4, minute: 56);
  String _gender = '男';
  int _twinOrder = 1; // 1 = 長胎（或正常盤），2 = 次胎（遷移宮立極）
  bool _privacyMode = false; // 隱私遮罩模式（隱藏姓名與出生年月日）
  int? _year = zw.lunarYearOf(DateTime.now()); // 流年以農曆年為準
  zw.School _school = const zw.School(); // 門派設定（App 文件夾 settings.json）
  String get _geng => _school.geng;
  // 流月／流日／流時選擇（null＝不看）；流時為時辰地支序 0–11
  int? _fm;
  bool _fmLeap = false;
  int? _fd;
  int? _fh;
  zw.Period? _monthP, _dayP, _hourP;
  String _daySolar = '';
  String _place = ''; // 出生地（真太陽時）；空字串＝不校正
  String _hint = ''; // 真太陽時／時辰交界提示
  List<Map<String, dynamic>> _history = []; // 命盤紀錄（App 文件夾 history.json）
  List<Map<String, dynamic>> _lectures =
      []; // 吳明光第 12–28 節課程大綱（assets/lectures.json）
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
  static bool get _touchZoom =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  String get _density => densityOf(_library.settings);
  BoardPalette get _palette =>
      boardPalette(themeOf(_library.settings), Theme.of(context).brightness == Brightness.dark);

  zw.Chart? _chart;
  zw.Overlay? _overlay;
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
    _yearCtrl = TextEditingController(text: _year?.toString() ?? '');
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
    _loadHistory();
  }

  // 門派設定存在 App 文件夾的小檔案（不另外引入設定套件）；舊版只存庚干在 geng.txt
  Future<String> _docDir() async =>
      (await getApplicationDocumentsDirectory()).path;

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

  /// 盤面是否顯示十二神（長生、博士、歲前、將前）
  bool get _showTwelveGods => _library.settings['showTwelveGods'] == true;

  /// 宮格下方顯示幾層運限宮名（0～2，預設 1：只顯示最內層）
  int get _palaceLabelCount {
    final v = _library.settings['palaceLabelLayers'];
    return v is int && v >= 0 && v <= 2 ? v : 1;
  }

  Future<void> _setPalaceLabelCount(int v) async {
    setState(() =>
        _library.settings = {..._library.settings, 'palaceLabelLayers': v});
    try {
      await _persistLibrary();
    } catch (_) {/* 寫不進去不影響排盤 */}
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
      await _persistLibrary();
      _refresh(() {}); // 盤面箭頭、中宮跟著重畫
    }

    await _sheet<void>((ctx, setSheet) => DisplaySettingsView(
          fontDir: dir,
          onSave: save,
          extraSections: [
            ArrowSettingsSection(onSave: save),
            CenterSettingsSection(settings: () => _library.settings, onSave: save),
          ],
        ));
  }

  /// 宮名顯示切換（交友／僕役、官祿／事業）：只換顯示，內部查表仍用原名
  void _setPalaceNaming(String key, String value) {
    _library.settings = {..._library.settings, key: value};
    zw.PalaceNaming.apply(_library.settings);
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
      final data = await (widget.loadLibrary != null
          ? widget.loadLibrary!()
          : LibraryData.load(await _docDir()));
      if (!mounted) return;
      _refresh(() {
        _library = data;
        _history = data.records;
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
        displayNotifier.value = DisplayPrefs.fromSettings(data.settings);
        arrowNotifier.value = ArrowStyle.fromJson(data.settings['arrowStyle']);
        final rate = data.settings['ttsRate'];
        if (rate is num) TtsService.instance.rate = rate.toDouble();
      });
      _rebuild();
      _loadSavedFont();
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
    if (mounted) _afterLibraryLoaded();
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
        'school': _school.toJson(),
        'flow': {'month': _fm, 'leap': _fmLeap, 'day': _fd, 'hour': _fh},
      };

  Future<bool> _saveHistory(List<Map<String, dynamic>> list,
      {String? newProfile}) async {
    final next = LibraryData.fromJson({..._library.toJson(), 'records': list});
    if (_activeRecord.isEmpty && newProfile != null) {
      final owner = _eventOwner;
      for (final row in [...next.events, ...next.assessments]) {
        if (row['profile'] == owner) row['profile'] = newProfile;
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
    _rebuild();
  }

  @override
  void dispose() {
    _yearCtrl.dispose();
    _zoomCtrl.dispose();
    _libraryRevision.dispose();
    super.dispose();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// 鐘錶時間 -> 排盤用時間（真太陽時）與提示
  (DateTime, String) _effectiveBirth(DateTime clock, String place) {
    final pl = ex.places[place];
    final custom = _customPlace(place);
    if (pl == null && custom == null) {
      return (
        clock,
        ex.nearHourBoundary(clock.hour, clock.minute)
            ? '時辰交界附近，建議選出生地校正真太陽時，或用「定盤」比對'
            : ''
      );
    }
    final offset = custom == null
        ? null
        : ((custom['offsetMinutes'] as num?)?.toInt() ??
            _offsetCache[_offsetKey(clock, place)]);
    if (custom != null && offset == null) throw StateError('尚未取得出生地時區');
    final r = ex.trueSolar(clock,
        longitude:
            custom == null ? pl!.$1 : (custom['longitude'] as num).toDouble(),
        region: custom == null ? pl!.$2 : '',
        offsetHours: offset == null ? null : offset / 60);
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
    if (ex.nearHourBoundary(t.hour, t.minute)) note += '　⚠ 時辰交界附近，可用「定盤」比對';
    return (t, note);
  }

  void _rebuild() {
    if (!mounted) return;
    final clock = DateTime.utc(_birthDate.year, _birthDate.month,
        _birthDate.day, _birthTime.hour, _birthTime.minute);
    final custom = _customPlace(_place);
    if (custom != null &&
        custom['offsetMinutes'] == null &&
        !_offsetCache.containsKey(_offsetKey(clock, _place))) {
      _resolveBirthPlace(clock);
      return;
    }
    try {
      final (b, hint) = _effectiveBirth(
          DateTime.utc(_birthDate.year, _birthDate.month, _birthDate.day,
              _birthTime.hour, _birthTime.minute),
          _place);
      final chart = zw.chartFromSolar(
          b.year, b.month, b.day, b.hour, b.minute, _gender,
          school: _school,
          twinOrder: _twinOrder);
      final ov = _year == null ? null : zw.overlay(chart, _year!);
      // 流月→流日→流時：上一層沒選，下一層就不算
      zw.Period? mp, dp, hp;
      var solar = '';
      if (ov != null && _fm != null) {
        if (_fmLeap && zw.leapMonthOf(ov.year) != _fm) {
          _fmLeap = false; // 換年後該閏月不存在
        }
        mp = zw.monthPeriod(chart, ov.year, _fm!, leap: _fmLeap);
        if (_fd != null) {
          final days = zw.daysInLunarMonth(ov.year, _fm!, leap: _fmLeap);
          if (_fd! > days) _fd = days;
          (dp, solar) = zw.dayPeriod(chart, ov.year, _fm!, _fd!, leap: _fmLeap);
          if (_fh != null) hp = zw.hourPeriod(chart, dp, _fh!);
        }
      }
      setState(() {
        _hint = hint;
        _chart = chart;
        _overlay = ov;
        _monthP = mp;
        _dayP = dp;
        _hourP = hp;
        _daySolar = solar;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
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

  Future<void> _share() async {
    var selectedTemplate = 'classic';
    final notes = _palaceNotes;
    var withNotes = notes.isNotEmpty;
    final templateBoundaryKey = GlobalKey();

    final shouldShare = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('分享命盤風格'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'classic', label: Text('經典全盤')),
                      ButtonSegment(value: 'modern_card', label: Text('現代卡片')),
                      ButtonSegment(value: 'four_palaces', label: Text('四宮長圖')),
                    ],
                    selected: {selectedTemplate},
                    onSelectionChanged: (set) => setDialogState(() => selectedTemplate = set.first),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    title: const Text('隱私遮罩模式'),
                    subtitle: const Text('隱藏姓名生日，安全分享至社群'),
                    value: _privacyMode,
                    onChanged: (val) {
                      setDialogState(() => _privacyMode = val);
                      setState(() => _privacyMode = val);
                    },
                  ),
                  if (notes.isNotEmpty && selectedTemplate != 'classic')
                    SwitchListTile(
                      title: const Text('附上宮位筆記'),
                      subtitle: Text('現代卡片放命宮筆記，四宮長圖逐宮附上（共 ${notes.length} 則）'),
                      value: withNotes,
                      onChanged: (val) => setDialogState(() => withNotes = val),
                    ),
                  if (selectedTemplate != 'classic' && _chart != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 280),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black12,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        child: RepaintBoundary(
                          key: templateBoundaryKey,
                          child: ShareCardTemplate(
                            chart: _chart!,
                            templateType: selectedTemplate,
                            privacyMode: _privacyMode,
                            palaceNotes: withNotes ? notes : const {},
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.share),
              onPressed: () => Navigator.pop(ctx, true),
              label: const Text('確定分享'),
            ),
          ],
        ),
      ),
    );
    if (shouldShare != true) return;

    final boundary = (selectedTemplate != 'classic' && templateBoundaryKey.currentContext != null)
        ? templateBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?
        : _shareKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;

    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/ziwei-$selectedTemplate-${_privacyMode ? 'anonymous' : _birthDate.toIso8601String().substring(0, 10)}.png');
    await file.writeAsBytes(data.buffer.asUint8List());
    await Share.shareXFiles([XFile(file.path)],
        text: '紫微斗數命盤${_privacyMode ? '（隱私遮罩）' : ''}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('紫微斗數'),
        actions: [
          if (_wide) _saveButton(icon: true),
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
          // 命盤優先：生辰收成一行摘要，功能收進底部導覽列
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildBirthSummary(kb),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(_error!,
                              style: const TextStyle(color: Colors.red)),
                        ),
                      _buildPeriodBar(),
                      _toolsStatus(),
                      _quickBar(kb),
                      _buildChart(kb),
                      _traceStepsPanel(),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 主題報告按鈕列：要有流年才能做三代判斷
  Widget _buildTopicBar(Kb kb, {bool safeBottom = true}) {
    if (_overlay == null || _topics == null || _patterns == null) {
      return const SizedBox.shrink();
    }
    // 單列、可左右滑，固定在底部只佔一列高度
    return SafeArea(
      top: false,
      bottom: safeBottom,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        child: Row(
          children: [
            Text('${_overlay!.year} 主題',
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
            // 14 個主題分「生活」「關係」兩組，同一列左右滑
            for (final (group, topics) in tp.topicGroupsOf(
                (_topics!['topics'] as List).cast<Map<String, dynamic>>())) ...[
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(group,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF8A6D3B))),
              ),
              for (final t in topics)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ActionChip(
                    key: ValueKey('topic-${t['id']}'),
                    label: Text(t['title'] as String),
                    onPressed: () => _openTopic(kb, t['id'] as String),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, dynamic>? get _effectivePatterns => _patterns == null
      ? null
      : pt.mergePatternsData(
          _patterns!,
          pt.customPatternsFromSettings(_library.settings),
          disabled: pt.disabledPatternIds(_library.settings),
        );

  void _openTopic(Kb kb, String id) {
    TopicDiagnosticSheet.show(
      context,
      chart: _chart!,
      overlayYear: _overlay!.year,
      initialTopicId: id,
      topicsData: _topics!,
      patternsData: _effectivePatterns ?? _patterns!,
      kb: kb,
      onExportText: (r) => _exportTopic(r, kb, 'text'),
      onSavePdf: (r) => _exportTopic(r, kb, 'pdf'),
      onSharePdf: (r) => _exportTopic(r, kb, 'share'),
      lectureTiles: _lectureTiles,
    );
  }

  /// 生辰輸入（手機版點摘要列「修改」展開；寬螢幕常駐左欄）
  Widget _buildForm(Kb kb) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ActionChip(
            avatar: const Icon(Icons.calendar_today, size: 16),
            label: Text('${_birthDate.year}-'
                '${_birthDate.month.toString().padLeft(2, '0')}-'
                '${_birthDate.day.toString().padLeft(2, '0')}'),
            onPressed: _pickDate,
          ),
          ActionChip(
            avatar: const Icon(Icons.schedule, size: 16),
            label: Text('${_birthTime.hour.toString().padLeft(2, '0')}:'
                '${_birthTime.minute.toString().padLeft(2, '0')}'),
            onPressed: _pickTime,
          ),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: '男', label: Text('男')),
              ButtonSegment(value: '女', label: Text('女')),
            ],
            selected: {_gender},
            onSelectionChanged: (s) {
              _gender = s.first;
              _rebuild();
            },
          ),
          ActionChip(
              label: const Text('農曆輸入'),
              onPressed: () async {
                final d = await showDialog<DateTime>(
                    context: context,
                    builder: (_) => LunarBirthdayDialog(initial: _birthDate));
                if (d != null && mounted) {
                  _birthDate = d;
                  _rebuild();
                }
              }),
          ActionChip(
            avatar: const Icon(Icons.mic, size: 16),
            label: const Text('語音生辰'),
            tooltip: '語音輸入生辰（支援國語、台語、英文）',
            onPressed: _openVoiceBirth,
          ),
          FilterChip(
            label: Text(_twinOrder == 2 ? '次胎（遷移立極）' : '長胎/單生'),
            selected: _twinOrder == 2,
            tooltip: '雙胞胎排盤（同性別弟妹以遷移立極為命宮，身宮不換）',
            onSelected: (val) {
              setState(() {
                _twinOrder = val ? 2 : 1;
                _rebuild();
              });
            },
          ),
          DropdownButton<String>(
            value: _place,
            items: [
              const DropdownMenuItem(value: '', child: Text('出生地：不校正')),
              for (final k in ex.places.keys)
                DropdownMenuItem(value: k, child: Text(k)),
              for (final p in _library.places)
                DropdownMenuItem<String>(
                    value: p['id'] as String,
                    child: Text((p['name'] as String).length > 20
                        ? '${(p['name'] as String).substring(0, 20)}…'
                        : p['name'] as String)),
              // 離線城市表選的城市（city:… 鍵）
              if (_place.startsWith('city:') && _customPlace(_place) != null)
                DropdownMenuItem<String>(
                    value: _place, child: Text(_customPlace(_place)!['name'] as String)),
            ],
            onChanged: (v) {
              _place = v ?? '';
              _rebuild();
            },
          ),
          ActionChip(label: const Text('搜尋／自訂出生地'), onPressed: _openPlaces),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ 運限選擇：大限／流年／流月／流日／流時
  /// 盤面顯示的三層（大耕進階班 p7「一次最多疊三張盤」）：取 本命→大限→流年→流月→流日→流時 鏈上最內三層
  List<(String, zw.Period?)> get _layers {
    final sv = _overlay;
    if (sv == null) return const [('本命', null)];
    final chain = <(String, zw.Period?)>[
      ('本命', null),
      ('大限', sv.decade),
      ('流年', sv.annual),
      if (_monthP != null) ('流月', _monthP),
      if (_dayP != null) ('流日', _dayP),
      if (_hourP != null) ('流時', _hourP),
    ];
    return chain.sublist(chain.length - 3);
  }

  /// 宮格下方兩行標籤：最內兩層（由內而外）
  List<(String, zw.Period)> get _labelLayers => [
        for (final (l, p) in _layers.reversed)
          if (p != null) (l, p),
      ].take(2).toList();

  static const _labelColor = {
    '大限': Color(0xFF14508C),
    '流年': Color(0xFFB3121B),
    '流月': Color(0xFF7D3C98),
    '流日': Color(0xFFB9670E),
    '流時': Color(0xFF117A65),
  };

  void _pickFlow(
      {int? month, bool leap = false, int? day, int? hour, int level = 0}) {
    // level 1＝流月、2＝流日、3＝流時；點已選的同一格＝取消該層（連同更內層）
    switch (level) {
      case 1:
        final same = _fm == month && _fmLeap == leap;
        _fm = same ? null : month;
        _fmLeap = same ? false : leap;
        if (same) _fd = _fh = null;
      case 2:
        final same = _fd == day;
        _fd = same ? null : day;
        if (same) _fh = null;
      case 3:
        _fh = _fh == hour ? null : hour;
    }
    _rebuild();
  }

  /// 運限列：上排五個分頁（大限／流年／流月／流日／流時，顯示目前所選），
  /// 下排只列出目前分頁的選項；選好一層自動跳到下一層。
  Widget _buildPeriodBar() {
    final c = _chart;
    if (c == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final decades = [
      for (final p in c.palaces)
        if (p.decade != null) p
    ]..sort((a, b) => a.decade![0].compareTo(b.decade![0]));
    final age = _year == null ? null : _year! - c.lunar.year + 1;
    final cur = age == null
        ? null
        : decades
            .where((p) => age >= p.decade![0] && age <= p.decade![1])
            .firstOrNull;
    const muted = TextStyle(fontSize: 11, color: Color(0xFF8A8378));

    Widget chip(String text, bool sel, VoidCallback onTap) {
      final c = Padding(
        padding: const EdgeInsets.only(right: 4),
        child: ChoiceChip(
          label: Text(text, style: const TextStyle(fontSize: 12)),
          selected: sel,
          showCheckmark: false,
          onSelected: (_) => onTap(),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        ),
      );
      // 選中的選項自動捲進畫面（只捲這一列，不動整頁）
      return sel ? _AutoReveal(key: ValueKey('reveal-$text'), child: c) : c;
    }

    String gz(int y) =>
        '${zw.ganChars[(y - 4) % 10]}${zw.zhiChars[(y - 4) % 12]}';

    final thisYear = _thisLunarYear;
    final leapM = _year == null ? null : zw.leapMonthOf(_year!);
    final days = _fm == null || _year == null
        ? 0
        : zw.daysInLunarMonth(_year!, _fm!, leap: _fmLeap);

    final tabs = <(String, String, bool)>[
      ('大限', cur == null ? '—' : '${cur.decade![0]}–${cur.decade![1]}', true),
      ('流年', _year == null ? '不疊' : '$_year', true),
      (
        '流月',
        _fm == null ? '—' : '${_fmLeap ? '閏' : ''}${_lunarMonthNames[_fm! - 1]}',
        _overlay != null
      ),
      ('流日', _fd == null ? '—' : _lunarDayName(_fd!), _monthP != null),
      ('流時', _fh == null ? '—' : '${zw.zhiChars[_fh!]}時', _dayP != null),
    ];

    var tab = _periodTab;
    if (!tabs.any((t) => t.$1 == tab && t.$3)) tab = '流年';

    final List<Widget> options = switch (tab) {
      '大限' => [
          for (final p in decades)
            chip('${p.decade![0]}-${p.decade![1]} ${p.gan}${p.zhi}', p == cur, () {
              _periodTab = '流年';
              p == cur ? _refresh(() {}) : _setYear(c.lunar.year + p.decade![0] - 1);
            }),
        ],
      '流年' => [
          SizedBox(
            width: 84,
            child: TextField(
              decoration: const InputDecoration(
                labelText: '流年',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              controller: _yearCtrl,
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed == _year) return;
                _year = parsed;
                _rebuild();
              },
              onSubmitted: (v) {
                _year = int.tryParse(v.trim());
                _rebuild();
              },
            ),
          ),
          const SizedBox(width: 6),
          // 快捷鍵：今年依農曆年（春節前仍是前一年），可跳出目前大限
          for (final (label, y) in [('去年', thisYear - 1), ('今年', thisYear), ('明年', thisYear + 1)])
            chip('$label ${gz(y)}', y == _year, () => _setYear(y)),
          if (cur != null) ...[
            const SizedBox(height: 22, child: VerticalDivider(width: 10)),
            for (var a = cur.decade![0]; a <= cur.decade![1]; a++)
              chip('${c.lunar.year + a - 1} ${gz(c.lunar.year + a - 1)}',
                  c.lunar.year + a - 1 == _year, () => _setYear(c.lunar.year + a - 1)),
          ],
          chip('不疊', _year == null, () => _setYear(null)),
        ],
      '流月' => [
          for (var m = 1; m <= 12; m++) ...[
            chip('$m月', _fm == m && !_fmLeap, () {
              if (!(_fm == m && !_fmLeap)) _periodTab = '流日';
              _pickFlow(level: 1, month: m);
            }),
            if (leapM == m)
              chip('閏$m月', _fm == m && _fmLeap, () {
                if (!(_fm == m && _fmLeap)) _periodTab = '流日';
                _pickFlow(level: 1, month: m, leap: true);
              }),
          ],
        ],
      '流日' => [
          for (var d = 1; d <= days; d++)
            chip('$d', _fd == d, () {
              if (_fd != d) _periodTab = '流時';
              _pickFlow(level: 2, day: d);
            }),
        ],
      _ => [
          for (var h = 0; h < 12; h++)
            chip(zw.zhiChars[h], _fh == h, () => _pickFlow(level: 3, hour: h)),
        ],
    };

    Widget tabWidget((String, String, bool) t) {
      final sel = t.$1 == tab;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Material(
            key: ValueKey('periodTab-${t.$1}'),
            color: sel
                ? (isDark ? const Color(0xFF423315) : const Color(0xFFFBE9C4))
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                  color: sel
                      ? const Color(0xFFC8962E)
                      : (isDark ? const Color(0xFF2A2A30) : const Color(0xFFE6E1D8))),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: t.$3 ? () => _refresh(() => _periodTab = t.$1) : null,
              child: Opacity(
                opacity: t.$3 ? 1 : 0.35,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Column(children: [
                    Text(t.$1,
                        style: TextStyle(
                            fontSize: 10, color: _labelColor[t.$1], fontWeight: FontWeight.w600)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(t.$2,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [for (final t in tabs) tabWidget(t)]),
        const SizedBox(height: 4),
        SingleChildScrollView(
          key: const ValueKey('periodOptions'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(left: 2, top: 6),
          child: Row(children: options),
        ),
        if (_monthP != null)
          Padding(
            padding: const EdgeInsets.only(left: 2, top: 2),
            child: Text(
              [
                _monthP!.label,
                if (_dayP != null) '${_dayP!.label}（國曆 $_daySolar）',
                if (_hourP != null) _hourP!.label,
                '　盤面：${_layers.map((e) => e.$1).join('／')}',
              ].join('　'),
              style: muted,
            ),
          ),
      ]),
    );
  }

  void _openCards() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ZiweiCardsPage(
          chart: _chart,
          overlay: _overlay,
          monthPeriod: _monthP,
          onLocatePalaces: _chart == null
              ? null
              : (indices, focus, label) {
                  setState(() {
                    _cardHighlightIndices = indices;
                    _cardHighlightLabel = label;
                    _selected = focus;
                    _flyingSource = null;
                  });
                  _message('已在命盤標示牌卡【$label】對應宮位');
                },
        ),
      ),
    );
  }

  void _openSihuaTrace([int? palaceIndex]) {
    if (_chart == null) return;
    final initial = palaceIndex ?? _chart!.mingIndex;
    SihuaTraceSheet.show(
      context,
      chart: _chart!,
      initialPalace: initial,
      initialHua: '忌',
      onTraceChanged: (result, activeStep) {
        setState(() {
          _activeTrace = result;
          _activeTraceStep = activeStep;
          _flyingSource = null;
          _flyingHidden = false;
        });
      },
      onClearTrace: () {
        setState(() {
          _activeTrace = null;
          _activeTraceStep = 0;
        });
      },
    );
  }

  void _openFortuneCalendar() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FortuneCalendarPage(
          chart: _chart!,
          onSelectDay: (ly, lm, ld, leap, [hz]) {
            setState(() {
              _year = ly;
              _fm = lm;
              _fmLeap = leap;
              _fd = ld;
              if (hz != null) {
                _fh = hz;
              }
              _rebuild();
            });
          },
        ),
      ),
    );
  }

  void _openAiAssistant(Kb kb) {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiAssistantPage(
          chart: _chart!,
          kb: kb,
          libraryData: _library,
          teachers: _teachAll,
          patterns: _effectivePatterns,
          onPlayVideo: _playCourseVideo,
          onSaveLibrary: (lib) async {
            _library = lib;
            await lib.save(await _docDir());
          },
        ),
      ),
    );
  }

  void _openHealthMap() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HealthMapPage(chart: _chart!),
      ),
    );
  }

  void _openDivination() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DivinationPage(
          chart: _chart,
          store: DivinationStore(
            getRecords: () => _library.divinations,
            setRecords: (v) async {
              _library.divinations = v;
              await _persistLibrary();
            },
            settings: () => _library.settings,
            saveSettings: () async => _persistLibrary(),
          ),
        ),
      ),
    );
  }

  void _openFortuneCurve() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FortuneCurvePage(
          chart: _chart!,
          onSelectYear: (year) {
            setState(() {
              _year = year;
            });
            _rebuild();
          },
        ),
      ),
    );
  }

  void _openEventLog() {
    if (_chart == null) return;
    final name = (_activeRecord['name'] ?? '').toString().trim();
    final label = name.isNotEmpty
        ? name
        : '${_chart!.birthY}-${_chart!.birthM}-${_chart!.birthD}';
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventLogPage(
          chart: _chart!,
          ownerKey: _eventOwner,
          ownerLabel: label,
          allEvents: _library.events,
          initialYear: _year ?? DateTime.now().year,
          onSaveEvents: (next) async {
            setState(() => _library.events = next);
            try {
              await _persistLibrary();
            } catch (_) {}
          },
          onJumpToPeriod: (y, m) {
            setState(() {
              _year = y;
              _fm = m;
              _fmLeap = false;
              _fd = null;
              _fh = null;
            });
            _rebuild();
          },
        ),
      ),
    );
  }

  void _openYingqi() {
    if (_chart == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => YingqiPage(
          chart: _chart!,
          initialStartYear: _year ?? DateTime.now().year,
          onSelectPeriod: (y, m) {
            setState(() {
              _year = y;
              _fm = m;
              _fmLeap = false;
              _fd = null;
              _fh = null;
            });
            _rebuild();
          },
        ),
      ),
    );
  }

  void _openSimilarCharts() {
    if (_chart == null) return;
    final name = (_activeRecord['name'] ?? '').toString().trim();
    final label = name.isNotEmpty
        ? name
        : '${_chart!.birthY}-${_chart!.birthM}-${_chart!.birthD}';
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SimilarChartsPage(
          baseChart: _chart!,
          baseLabel: label,
          records: [..._history, ..._library.partners],
          patterns: _effectivePatterns ?? _patterns,
          events: _library.events,
          excludeIdentity: LibraryData.identity(_currentInput()),
          onLoadRecord: _applyInput,
        ),
      ),
    );
  }

  void _openGroupSynastry() {
    final allSaved = [..._history, ..._library.partners];
    GroupMember? current;
    if (_chart != null) {
      final name = (_activeRecord['name'] ?? '').toString().trim();
      final label = name.isNotEmpty ? name : '目前命盤';
      current = GroupMember(
        id: LibraryData.identity(_currentInput()),
        label: label,
        date:
            '${_birthDate.year}-${_two(_birthDate.month)}-${_two(_birthDate.day)}',
        time: '${_two(_birthTime.hour)}:${_two(_birthTime.minute)}',
        gender: _gender,
        chart: _chart!,
      );
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GroupSynastryPage(
          savedRecords: allSaved,
          currentMember: current,
          school: _school,
        ),
      ),
    );
  }

  void _openCustomPatterns() {
    if (_patterns == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomPatternsPage(
          basePatterns: _patterns!,
          customRules: pt.customPatternsFromSettings(_library.settings),
          disabledIds: pt.disabledPatternIds(_library.settings),
          chart: _chart,
          overlay: _overlay,
          onSave: (rules, disabled) async {
            setState(() {
              _library.settings = {
                ..._library.settings,
                'customPatterns': rules,
                'disabledPatterns': disabled.toList(),
              };
            });
            try {
              await _persistLibrary();
            } catch (_) {}
          },
        ),
      ),
    );
  }

  void _openChartSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChartSearchPage(
          patterns: _effectivePatterns ?? _patterns,
          school: _school,
          gender: _gender,
          onPick: (hit, gender) {
            setState(() {
              _activeRecord = {};
              _birthDate = DateTime(hit.y, hit.m, hit.d);
              _birthTime = TimeOfDay(hour: hit.hour, minute: hit.minute);
              _gender = gender;
              _twinOrder = 1;
              _place = '';
              _fm = _fd = _fh = null;
              _fmLeap = false;
            });
            _rebuild();
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 門派設定
  void _openSettings() {
    Widget group(String title, String note, Map<String, String> options,
            String current, void Function(String) pick) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 12),
          Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          if (note.isNotEmpty)
            Text(note,
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
          for (final e in options.entries)
            RadioListTile<String>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: e.key,
              groupValue: current,
              onChanged: (v) => pick(v!),
              title: Text(e.key),
              subtitle: Text(e.value, style: const TextStyle(fontSize: 11)),
            ),
        ]);
    Map<String, String> sihuaLabels(
        Map<String, List<String>> variants, String dflt) =>
        {
          for (final MapEntry(key: v, value: q) in variants.entries)
            v: '${q[0]}祿、${q[1]}權、${q[2]}科、${q[3]}忌${v == dflt ? '（預設）' : ''}'
        };
    final geng = sihuaLabels(zw.gengVariants, zw.defaultGeng);
    final wu = sihuaLabels(zw.wuVariants, zw.defaultWu);
    final ren = sihuaLabels(zw.renVariants, zw.defaultRen);
    _sheet<void>((context, setSheet) {
      void apply(zw.School s) {
        _setSchool(s);
        setSheet(() {});
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('門派設定',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const Text('預設值即大耕講義的算法。改了會立即重排，並記住設定。',
            style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
        group('庚干四化', '簡少年講義 ch7-8 列出兩種版本', geng, _school.geng,
            (v) => apply(_school.copyWith(geng: v))),
        group('戊干四化', '部分派別戊干化科用太陽替代右弼', wu, _school.wu,
            (v) => apply(_school.copyWith(wu: v))),
        group('壬干四化', '部分派別壬干化科用天府替代左輔', ren, _school.ren,
            (v) => apply(_school.copyWith(ren: v))),
        group(
            '晚子時（23:00–24:00 出生）',
            '大耕入門班 p013：晚子視為隔日',
            zw.School.lateZiOptions,
            _school.lateZi,
            (v) => apply(_school.copyWith(lateZi: v))),
        group('閏月出生', '影響命身宮、左輔右弼、天刑天姚與流月', zw.School.leapOptions, _school.leap,
            (v) => apply(_school.copyWith(leap: v))),
        group('火星／鈴星起法', '影響本命火星、鈴星落宮', zw.School.huoLingOptions,
            _school.huoLing, (v) => apply(_school.copyWith(huoLing: v))),
        group('天馬起法', '年馬依生年支、月馬依排盤用生月支', zw.School.tianmaOptions,
            _school.tianma, (v) => apply(_school.copyWith(tianma: v))),
        group('小限順逆', '影響各歲小限宮位走向', zw.School.xiaoxianOptions,
            _school.xiaoxian, (v) => apply(_school.copyWith(xiaoxian: v))),
        group('雜曜安星（天才天壽／三台八座）', '影響神煞雜曜落宮', zw.School.shenshaRuleOptions,
            _school.shenshaRule, (v) => apply(_school.copyWith(shenshaRule: v))),
        const SizedBox(height: 12),
        const Text('盤面顯示',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            const Expanded(child: Text('盤面精簡度', style: TextStyle(fontSize: 13))),
            SegmentedButton<String>(
              key: const ValueKey('board-density'),
              segments: [
                for (final e in boardDensities.entries) ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {_density},
              onSelectionChanged: (v) async {
                _library.settings = {..._library.settings, ...densityPreset(v.first)};
                await _persistLibrary();
                setSheet(() {});
              },
            ),
          ]),
        ),
        Text(boardDensityDesc[_density]!, style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            const Expanded(child: Text('盤面配色', style: TextStyle(fontSize: 13))),
            SegmentedButton<String>(
              key: const ValueKey('board-theme'),
              segments: [
                for (final e in boardThemes.entries) ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {themeOf(_library.settings)},
              onSelectionChanged: (v) async {
                _library.settings = {..._library.settings, 'boardTheme': v.first};
                await _persistLibrary();
                setSheet(() {});
              },
            ),
          ]),
        ),
        const Text('深色模式下一律用深色配色；分享圖跟著盤面配色。',
            style: TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
        SwitchListTile(
          key: const ValueKey('quick-bar-switch'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showQuickBar,
          onChanged: (v) async {
            await _setQuickBar(v);
            setSheet(() {});
          },
          title: const Text('首頁四個問題'),
          subtitle: const Text('盤面上方的四個大按鈕（預設今年感情、今年財運、適合什麼工作、今天宜忌）',
              style: TextStyle(fontSize: 11)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('quick-pick'),
            icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
            label: const Text('自選四個按鈕（也可長按首頁按鈕）'),
            onPressed: _pickQuickButtons,
          ),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showShensha,
          onChanged: (v) {
            _setShowShensha(v);
            setSheet(() {});
          },
          title: const Text('顯示神煞雜曜'),
          subtitle: const Text('孤辰、寡宿、華蓋、旬空、截空等 33 顆，以小字列在宮格；點宮位看意涵',
              style: TextStyle(fontSize: 11)),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showTwelveGods,
          onChanged: (v) {
            _setShowTwelveGods(v);
            setSheet(() {});
          },
          title: const Text('顯示十二神'),
          subtitle: const Text('長生、博士、歲前、將前四組，以小字列在宮格底部；點宮位看意涵',
              style: TextStyle(fontSize: 11)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            const Expanded(
                child: Text('宮格下方的運限宮名', style: TextStyle(fontSize: 13))),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 2, label: Text('兩層')),
                ButtonSegment(value: 1, label: Text('一層')),
                ButtonSegment(value: 0, label: Text('不顯示')),
              ],
              selected: {_palaceLabelCount},
              onSelectionChanged: (v) {
                _setPalaceLabelCount(v.first);
                setSheet(() {});
              },
            ),
          ]),
        ),
        for (final (key, label, options) in [
          ('palaceFriend', '交友宮名稱', zw.PalaceNaming.friendOptions),
          ('palaceCareer', '官祿宮名稱', zw.PalaceNaming.careerOptions),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
              SegmentedButton<String>(
                segments: [for (final o in options) ButtonSegment(value: o, label: Text(o))],
                selected: {key == 'palaceFriend' ? zw.PalaceNaming.friend : zw.PalaceNaming.career},
                onSelectionChanged: (v) {
                  _setPalaceNaming(key, v.first);
                  setSheet(() {});
                },
              ),
            ]),
          ),
        Row(children: [
          const Text('朗讀語速', style: TextStyle(fontSize: 13)),
          const SizedBox(width: 12),
          SegmentedButton<double>(
            segments: [
              for (final (v, t) in TtsService.rateOptions)
                ButtonSegment(value: v, label: Text(t)),
            ],
            selected: {TtsService.instance.rate},
            onSelectionChanged: (v) {
              TtsService.instance.rate = v.first;
              _library.settings = {..._library.settings, 'ttsRate': v.first};
              _persistLibrary().catchError((_) => false);
              setSheet(() {});
            },
          ),
        ]),
        TextButton.icon(
            onPressed: _chart == null
                ? null
                : () {
                    Navigator.pop(context);
                    _openShenshaTable();
                  },
            icon: const Icon(Icons.table_rows_outlined, size: 18),
            label: const Text('神煞雜曜與十二神一覽')),
        const SizedBox(height: 8),
        const Text('斗君：講義法（本命寅宮宮名找流年同名宮）與古法（流年命宮逆數生月、順數生時）結果必定相同，不需設定。',
            style: TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
        if (!_school.isDefault)
          TextButton(
              onPressed: () => apply(const zw.School()),
              child: const Text('恢復大耕預設')),
      ]);
    });
  }

  // ------------------------------------------------------------ 階段 8：紀錄、定盤、合盤
  Future<T?> _sheet<T>(Widget Function(BuildContext, StateSetter) body) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        builder: (context) => StatefulBuilder(
          builder: (context, setSheet) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.7,
            maxChildSize: 0.92,
            builder: (context, scroll) => SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: body(context, setSheet),
            ),
          ),
        ),
      );

  /// 課程大綱：topic 給主題 id 只列相關集數
  List<Widget> _lectureTiles(String? topic) => [
        ValueListenableBuilder<int>(
            valueListenable: _libraryRevision,
            builder: (_, value, child) =>
                Column(children: _courseTiles(topic, (fn) => _refresh(fn))))
      ];

  void _openLectures() => _openCourseLibrary();

  void _openHistory() => _openRecords();

  void _openRectify() {
    final c = _chart!;
    final list =
        ex.rectify(c.birthY, c.birthM, c.birthD, _gender, _geng, _school);
    String names(List<String> a) => a.isEmpty ? '空宮' : a.join();
    _sheet<void>((context, setSheet) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('定盤：十二時辰比對',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _openEventRectification();
              },
              icon: const Icon(Icons.fact_check),
              label: const Text('以人生事件驗證時辰')),
          const Text(
              '簡少年 Ch23：以事件為核心推敲、以父母職業輔助推敲。對照個性（命宮）、父母、兄弟狀況，'
              '挑最像的時辰；點選即改用該時辰（以真太陽時計）。',
              style: TextStyle(
                  fontSize: 11, height: 1.6, color: Color(0xFF8A8378))),
          const SizedBox(height: 8),
          for (var z = 0; z < 12; z++)
            Card(
              color: z == c.hourZhiIndex ? const Color(0xFFFBF3DF) : null,
              child: ListTile(
                dense: true,
                title: Text(
                    '${list[z].zhi}時（${_two(z == 0 ? 23 : z * 2 - 1)}:00–${_two(z * 2 + 1)}:00）'
                    '　命宮${list[z].ming}：${names(list[z].mingStars)}'),
                subtitle: Text(
                    '身宮 ${zw.pn(list[z].shen)}　${list[z].bureau}　父母 ${names(list[z].parents)}　'
                    '兄弟 ${names(list[z].siblings)}'),
                onTap: () {
                  Navigator.of(context).pop();
                  _birthDate = DateTime(c.birthY, c.birthM, c.birthD);
                  _birthTime = TimeOfDay(hour: z * 2, minute: z == 0 ? 30 : 0);
                  _place = '';
                  _rebuild();
                },
              ),
            ),
        ]));
  }

  void _openSynastry() {
    var date = DateTime(1990, 1, 1);
    var time = const TimeOfDay(hour: 12, minute: 0);
    var gender = _gender == '男' ? '女' : '男';
    var place = '';
    var partnerName = '';
    String? partnerId;
    var otherSchool = _school;
    zw.Chart? otherChart;
    ex.Synastry? result;
    void compute() {
      final (b, _) = _effectiveBirth(
          DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
          place);
      final other = zw.chartFromSolar(
          b.year, b.month, b.day, b.hour, b.minute, gender,
          school: otherSchool);
      otherChart = other;
      result = ex.synastry(_chart!, other);
    }

    const why = {
      '年': '兩人不同年，用對方的年柱',
      '月': '同年，改用對方的月柱',
      '日': '同年同月，改用對方的日柱',
      '時': '同年月日，用對方的時柱'
    };
    _sheet<void>((context, setSheet) {
      final r = result;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('合盤（太歲入卦）',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        if (partnerName.isNotEmpty) Text('對象：$partnerName'),
        Wrap(spacing: 8, children: [
          for (final source in [
            ('從命盤檔案帶入', _history),
            ('選擇已存對象', _library.partners)
          ])
            TextButton(
                onPressed: () async {
                  final chosen = await _chooseRecord(source.$2, source.$1);
                  if (chosen == null || !context.mounted) return;
                  setSheet(() {
                    date = DateTime.parse(chosen['date'] as String);
                    final parts = (chosen['time'] as String)
                        .split(':')
                        .map(int.parse)
                        .toList();
                    time = TimeOfDay(hour: parts[0], minute: parts[1]);
                    gender = chosen['gender'] as String;
                    place = chosen['place'] as String? ?? '';
                    partnerName = chosen['name'] as String? ?? '';
                    partnerId = chosen['id'] as String?;
                    otherSchool = chosen['school'] is Map
                        ? zw.School.fromJson(
                            Map<String, dynamic>.from(chosen['school']))
                        : _school;
                    result = null;
                    otherChart = null;
                  });
                  try {
                    await _preparePlace(
                        DateTime.utc(date.year, date.month, date.day, time.hour,
                            time.minute),
                        place);
                    if (context.mounted) setSheet(compute);
                  } catch (e) {
                    _message('對方出生地時區無法計算：$e');
                  }
                },
                child: Text(source.$1)),
          TextButton(
              onPressed: () async {
                final label = await showDialog<Map<String, String>>(
                    context: context,
                    builder: (_) => FieldsDialog(
                        title: '保存合盤對象',
                        fields: const {'name': '姓名／稱呼'},
                        initial: {'name': partnerName}));
                if (label == null) return;
                final row = LibraryData.record({
                  'id': partnerId ??
                      'partner-${DateTime.now().microsecondsSinceEpoch}',
                  'date': '${date.year}-${_two(date.month)}-${_two(date.day)}',
                  'time': '${_two(time.hour)}:${_two(time.minute)}',
                  'gender': gender,
                  'place': place,
                  'name': label['name'],
                  'school': otherSchool.toJson()
                });
                _library.partners = [
                  row,
                  ..._library.partners.where((r) =>
                      LibraryData.identity(r) != LibraryData.identity(row))
                ];
                await _persistLibrary();
                if (context.mounted) {
                  setSheet(() {
                    partnerName = label['name']!;
                    partnerId = row['id'] as String;
                  });
                }
              },
              child: const Text('保存對象')),
        ]),
        const Text('簡少年 Ch21：合盤順序 年→月→日→時（同年就合月，以此類推）；先帶生肖再帶天干；有密切互動才成立。',
            style:
                TextStyle(fontSize: 11, height: 1.6, color: Color(0xFF8A8378))),
        Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ActionChip(
                label:
                    Text('${date.year}-${_two(date.month)}-${_two(date.day)}'),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(1900),
                      lastDate: DateTime(2100));
                  if (d != null) {
                    setSheet(() {
                      date = d;
                      result = null;
                      otherChart = null;
                    });
                  }
                },
              ),
              ActionChip(
                label: Text('${_two(time.hour)}:${_two(time.minute)}'),
                onPressed: () async {
                  final t =
                      await showTimePicker(context: context, initialTime: time);
                  if (t != null) {
                    setSheet(() {
                      time = t;
                      result = null;
                      otherChart = null;
                    });
                  }
                },
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: '男', label: Text('男')),
                  ButtonSegment(value: '女', label: Text('女'))
                ],
                selected: {gender},
                onSelectionChanged: (s) => setSheet(() {
                  gender = s.first;
                  result = null;
                  otherChart = null;
                }),
              ),
              DropdownButton<String>(
                value: place,
                items: [
                  const DropdownMenuItem(value: '', child: Text('不校正')),
                  for (final k in ex.places.keys)
                    DropdownMenuItem(value: k, child: Text(k)),
                  for (final p in _library.places)
                    DropdownMenuItem<String>(
                        value: p['id'] as String,
                        child: Text((p['name'] as String).length > 20
                            ? '${(p['name'] as String).substring(0, 20)}…'
                            : p['name'] as String)),
                ],
                onChanged: (v) => setSheet(() {
                  place = v ?? '';
                  result = null;
                  otherChart = null;
                }),
              ),
              FilledButton(
                  onPressed: () async {
                    try {
                      await _preparePlace(
                          DateTime.utc(date.year, date.month, date.day,
                              time.hour, time.minute),
                          place);
                      if (context.mounted) setSheet(compute);
                    } catch (e) {
                      _message('對方出生地時區無法計算：$e');
                    }
                  },
                  child: const Text('帶入我的盤')),
            ]),
        if (otherChart != null) _bothCharts(otherChart!, partnerName),
        if (r != null) ...[
          const SizedBox(height: 10),
          Text(
              '對方${r.level}柱 ${r.gan}${r.zhi}：生肖（${r.zhi}）落在你的${zw.pn(r.palace)}宮'
              '${r.palaceStars.isEmpty ? '' : '（${r.palaceStars.join()}）'}',
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, height: 1.6)),
          Text(
              '${why[r.level]}。對方在你生命中扮演「${zw.pn(r.palace)}」的角色；下列是對方天干 ${r.gan} 的四化飛入你盤的位置。',
              style: const TextStyle(
                  fontSize: 11, height: 1.6, color: Color(0xFF8A8378))),
          for (final (hua, star, palace) in r.sihua) ...[
            const SizedBox(height: 6),
            Text(
                '${r.gan}干化$hua：$star${palace.isEmpty ? '（不在盤上）' : ' → 你的${zw.pn(palace)}宮'}',
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            if (palace.isNotEmpty)
              for (final e in _teachOf('sihua_palace', ['化$hua'], palace))
                Text(
                    zw.PalaceNaming.text('${e['teacher']}・化$hua在${zw.pn(palace)}：${(e['text'] as List).join('；')}'),
                    style: const TextStyle(fontSize: 12, height: 1.7)),
          ],
        ],
      ]);
    });
  }

  Widget _buildChart(Kb kb) {
    final chart = _chart;
    if (chart == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 宮格寬由螢幕寬決定，高度多 25%，雙主星＋輔星＋流年／大限才放得下；
        // 寬螢幕中欄高度有限時，改以高度為準讓整盤放得進視窗
        var cw = (constraints.maxWidth - 24) / 4;
        if (constraints.hasBoundedHeight) {
          cw = math.min(cw, (constraints.maxHeight - 24) / 5);
        }
        final ch = cw * 1.25;
        final pal = _palette;
        final boardW = cw * 4 + 24, boardH = ch * 4 + 24;
        void zoomTo(double s) {
          s = s.clamp(1.0, 3.0);
          _zoomCtrl.value = Matrix4.identity()
            ..translate(-(s - 1) * boardW / 2, -(s - 1) * boardH / 2)
            ..scale(s);
          _refresh(() => _zoomed = s > 1.01);
        }

        final scale = _zoomCtrl.value.getMaxScaleOnAxis();
        return Stack(children: [
          InteractiveViewer(
          key: const ValueKey('board-zoom'),
          transformationController: _zoomCtrl,
          minScale: 1,
          maxScale: 3,
          panEnabled: _zoomed,
          scaleEnabled: _touchZoom,
          clipBehavior: Clip.hardEdge,
          onInteractionEnd: (_) {
            final z = _zoomCtrl.value.getMaxScaleOnAxis() > 1.01;
            if (z != _zoomed) _refresh(() => _zoomed = z);
          },
          child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: RepaintBoundary(
            key: _shareKey,
            child: Container(
              color: pal.board,
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: cw * 4,
                height: ch * 4,
                child: Stack(
                  children: [
                    for (final p in chart.palaces) _palaceTile(kb, p, cw, ch),
                    _centerTile(chart, cw, ch),
                    if (_shownTrace)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: SihuaTracePainter(
                              chart: chart,
                              traceResult: _activeTrace!,
                              activeStep: _activeTraceStep,
                              grid: _grid,
                              cellWidth: cw,
                              cellHeight: ch,
                              isDark: isDark,
                            ),
                          ),
                        ),
                      )
                    else if (_shownFlying != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: FlyingLinesPainter(
                              style: arrowNotifier.value,
                              chart: chart,
                              sourceIndex: _shownFlying!,
                              grid: _grid,
                              cellWidth: cw,
                              cellHeight: ch,
                              isDark: isDark,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
          ),
          // 縮放鈕（不在分享圖範圍內）
          Positioned(
            right: 2,
            bottom: 2,
            child: Opacity(
              opacity: 0.85,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_zoomed)
                  IconButton(
                    key: const ValueKey('zoom-reset'),
                    visualDensity: VisualDensity.compact,
                    tooltip: '還原大小',
                    icon: const Icon(Icons.fit_screen, size: 18),
                    onPressed: () => zoomTo(1),
                  ),
                IconButton(
                  key: const ValueKey('zoom-out'),
                  visualDensity: VisualDensity.compact,
                  tooltip: '縮小',
                  icon: const Icon(Icons.zoom_out, size: 18),
                  onPressed: _zoomed ? () => zoomTo(scale / 1.25) : null,
                ),
                IconButton(
                  key: const ValueKey('zoom-in'),
                  visualDensity: VisualDensity.compact,
                  tooltip: '放大（手機也可雙指縮放）',
                  icon: const Icon(Icons.zoom_in, size: 18),
                  onPressed: scale < 2.99 ? () => zoomTo(scale * 1.25) : null,
                ),
              ]),
            ),
          ),
        ]);
      },
    );
  }

  Widget _palaceTile(Kb kb, zw.Palace p, double cw, double ch) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pos = _grid[p.index]!;
    final sv = _overlay;
    final stars = p.stars.where(kb.isMain).toList();
    final aux = visibleAux(p.stars.where((s) => !kb.isMain(s)).toList(), _density);
    final pal = _palette;
    final shensha =
        _showShensha ? ss.shenshaByPalace(_chart!)[p.index] : const <String>[];
    final gods = _showTwelveGods ? ss.twelveGodsOf(_chart!) : null;
    final borrowed = stars.isNotEmpty
        ? const <String>[]
        : _chart!.palaces[zw.opposite(p.index)].stars.where(kb.isMain).toList();
    final dim = _shownTrace && !_traceFocus.contains(p.index);

    // 自化計算（自化忌、自化祿、自化權、自化科）
    final pGanIdx = zw.ganChars.indexOf(p.gan);
    final pSihua = zw.sihuaQuad(pGanIdx, _chart!.geng, _chart!.school);
    final selfJi = p.stars.contains(pSihua[3]);
    final selfLu = p.stars.contains(pSihua[0]);
    final selfQuan = p.stars.contains(pSihua[1]);
    final selfKe = p.stars.contains(pSihua[2]);

    return Positioned(
      left: pos[0] * cw,
      top: pos[1] * ch,
      width: cw,
      height: ch,
      child: InkWell(
        onTap: () {
          if (_flyingSource == p.index && !_flyingHidden) {
            _openPalace(kb, p);
          } else {
            setState(() {
              _flyingSource = p.index;
              _selected = p.index;
              _showSelfHua = true;
              _flyingHidden = false;
            });
          }
        },
        onDoubleTap: _toggleFlyingHidden,
        onLongPress: () => _openPalace(kb, p),
        child: Container(
          decoration: _tileDecoration(p.index),
          padding: const EdgeInsets.all(4),
          // 由上而下排：宮名列 → 輔星 → 主星（佔剩餘空間、必要時縮小）→ 流年／大限＋干支，彼此不重疊
          child: Opacity(
            opacity: dim ? 0.3 : 1,
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          p.decade == null
                              ? ''
                              : '${p.decade![0]}-${p.decade![1]}',
                          style: const TextStyle(
                              fontSize: 8, color: Color(0xFFAAAAAA)),
                        ),
                      ),
                    ),
                  ),
                  if (_palaceNote(p.name).isNotEmpty)
                    Padding(
                      key: ValueKey('note-mark-${p.name}'),
                      padding: const EdgeInsets.only(right: 2),
                      child: const Text('✎', style: TextStyle(fontSize: 9, color: Color(0xFFB3862C))),
                    ),
                  if (selfJi)
                    Container(
                      margin: const EdgeInsets.only(right: 2),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 2.5, vertical: 0.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD83B01),
                        borderRadius: BorderRadius.circular(3),
                        boxShadow: const [
                          BoxShadow(color: Colors.redAccent, blurRadius: 2),
                        ],
                      ),
                      child: const Text(
                        '⟲自化忌',
                        style: TextStyle(
                            fontSize: 7.5,
                            color: Colors.white,
                            fontWeight: FontWeight.bold),
                      ),
                    )
                  else if (_shownSelfHua) ...[
                    if (selfLu)
                      Container(
                        margin: const EdgeInsets.only(right: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 2, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF107C41),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text(
                          '⟲自化祿',
                          style: TextStyle(
                              fontSize: 7,
                              color: Colors.white,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    if (selfQuan)
                      Container(
                        margin: const EdgeInsets.only(right: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 2, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7A209E),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text(
                          '⟲自化權',
                          style: TextStyle(
                              fontSize: 7,
                              color: Colors.white,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    if (selfKe)
                      Container(
                        margin: const EdgeInsets.only(right: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 2, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0078D4),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text(
                          '⟲自化科',
                          style: TextStyle(
                              fontSize: 7,
                              color: Colors.white,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                  Text(
                    '${zw.pn(p.name)}${p.index == _chart!.shenIndex ? '・身' : ''}',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600, color: pal.palaceName),
                  ),
                ],
              ),
              // 輔星以「一顆星」為單位換行，星名不會被拆成兩行
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 3,
                children: [
                  for (final a in aux)
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: a),
                        ..._badges(a, 7),
                        ..._extraStarMarks(p, a, 7)
                      ]),
                      softWrap: false,
                      style: TextStyle(fontSize: 8, color: pal.auxStar),
                    ),
                ],
              ),
              if (_showShensha && shensha.isNotEmpty)
                Text(
                  shensha.join(' '),
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                      fontSize: 6.5,
                      height: 1.15,
                      color: isDark
                          ? const Color(0xFF8C8C9A)
                          : const Color(0xFF7A7A8C)),
                ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final s in stars)
                        Text.rich(
                          TextSpan(
                            text: s,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: pal.mainStar,
                            ),
                            children: [
                              if (p.brightness[s] != null)
                                TextSpan(
                                  text: p.brightness[s],
                                  style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w400,
                                      color: Color(0xFF8A8378)),
                                ),
                              ..._badges(s, 9),
                              ..._extraStarMarks(p, s, 8),
                            ],
                          ),
                        ),
                      if (stars.isEmpty)
                        Text(
                            '空宮${borrowed.isEmpty ? '' : '\n（借 ${borrowed.join('、')}）'}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 9, color: Color(0xFFA39C92))),
                    ],
                  ),
                ),
              ),
              if (gods != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    [for (final g in ss.twelveGodGroups) gods[g.key]![p.index]]
                        .join(' '),
                    maxLines: 1,
                    style: const TextStyle(
                        fontSize: 6.5, height: 1.15, color: Color(0xFF8A6D3B)),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (sv != null && _activeTrace == null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (layer, per)
                            in _labelLayers.take(_palaceLabelCount))
                          Text('$layer ${zw.pn(per.nameAt(p.index))}',
                              style: TextStyle(
                                  fontSize: 8, color: _labelColor[layer])),
                      ],
                    ),
                  const Spacer(),
                  Text('${p.gan}${p.zhi}',
                      style: TextStyle(fontSize: 8, color: pal.ganZhi)),
                ],
              ),
            ],
          )),
        ),
      ),
    );
  }

  /// 四化小標籤（依層上色）
  List<InlineSpan> _badges(String star, double size) => [
        for (final (layer, mk) in zw.huaInLayers(_chart!, _layers, star))
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.only(left: 1),
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                  color: Color(zw.layerColor[layer]!),
                  borderRadius: BorderRadius.circular(2)),
              child: Text(mk,
                  style: TextStyle(
                      fontSize: size,
                      color: Colors.white,
                      fontWeight: FontWeight.w700)),
            ),
          ),
      ];

  /// 宮格外觀：選取宮位時，本宮金框、三方四正淡黃、夾宮淡藍、暗合宮紫框
  BoxDecoration _tileDecoration(int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roles = _selected == null
        ? const <String>{}
        : {
            for (final (j, role, _) in zw.influence(_selected!))
              if (j == index) role,
          };
    final color = roles.contains('本宮')
        ? (isDark ? const Color(0xFF423315) : const Color(0xFFFBE9C4))
        : roles.contains('對宮') || roles.contains('三方')
            ? (isDark ? const Color(0xFF2C2412) : const Color(0xFFFDF4DF))
            : roles.contains('夾宮')
                ? (isDark ? const Color(0xFF162533) : const Color(0xFFE9F1F8))
                : _palette.tile;
    final borderColor = roles.contains('本宮')
        ? const Color(0xFFC8962E)
        : roles.contains('暗合')
            ? const Color(0xFF9A7CC0)
            : _palette.border;
    final width = roles.contains('本宮') || roles.contains('暗合') ? 2.0 : 0.8;
    final flying = _shownFlying != null &&
        flyingFrom(_chart!, _shownFlying!).any((m) => m.target == index);
    final onCard = _cardHighlightIndices.contains(index);
    return BoxDecoration(
        color: color,
        border: Border.all(
            color: onCard
                ? Colors.deepPurple
                : _relativeTarget == index
                ? Colors.teal
                : _shownFlying == index
                    ? Colors.deepOrange
                    : flying
                        ? Colors.purple
                        : borderColor,
            width: onCard || _relativeTarget == index || _shownFlying == index || flying
                ? 2.5
                : width));
  }

  Widget _centerTile(zw.Chart chart, double cw, double ch) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Positioned(
      left: cw,
      top: ch,
      width: cw * 2,
      height: ch * 2,
      child: GestureDetector(
        onTap: _openChartInfo,
        child: Container(
        decoration: BoxDecoration(
            color: _palette.center,
            border: Border.all(color: _palette.centerBorder, width: 0.8)),
        padding: const EdgeInsets.all(8),
        // 選了流月／流日／流時會多幾行，放不下就整塊縮小；四化追蹤時變淡，讓連線清楚
        child: Opacity(
          opacity: _shownTrace ? 0.3 : 1,
          child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: cw * 2 - 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final line in _centerLines(chart))
                  switch (line.kind) {
                    CenterLineKind.title => Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(line.value,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                    CenterLineKind.summary => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(line.value,
                            style: const TextStyle(fontSize: 10, color: Color(0xFF666666))),
                      ),
                    CenterLineKind.row => _row(line.label, line.value),
                    CenterLineKind.text => Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(line.value,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 10,
                                height: 1.35,
                                color: isDark ? const Color(0xFFDDD6C8) : const Color(0xFF5B4A2E))),
                      ),
                    CenterLineKind.layers => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(spacing: 4, children: [
                          for (final (layer, _) in _layers)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                  color: Color(zw.layerColor[layer]!),
                                  borderRadius: BorderRadius.circular(2)),
                              child: Text(layer,
                                  style: const TextStyle(
                                      fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
                            ),
                        ]),
                      ),
                    CenterLineKind.hint => Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(line.value,
                            style: const TextStyle(fontSize: 8, color: Color(0xFFAAAAAA))),
                      ),
                  },
              ],
            ),
          ),
        )),
      ),
      ),
    );
  }

  /// 中宮各行（顯示設定的「中宮顯示」決定項目與順序）
  List<CenterLine> _centerLines(zw.Chart chart) => centerLines(
        CenterContext(
          chart: chart,
          overlay: _overlay,
          privacy: _privacyMode,
          record: _activeRecord,
          sharedText: _library.settings['centerText'] as String? ?? '',
          monthLabel: _monthP?.label,
          dayLabel: _dayP == null ? null : '${_dayP!.label.split(' ').last}（國曆 $_daySolar）',
          hourLabel: _hourP?.label.split(' ').last,
        ),
        centerLayoutOf(_library.settings),
      );

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          SizedBox(
              width: 30,
              child: Text(k,
                  style:
                      const TextStyle(fontSize: 9, color: Color(0xFF999999)))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 10))),
        ],
      ),
    );
  }

  /// 大限／流年的四化落在本宮哪顆星，以及本宮有哪些流曜
  List<String> _periodHere(zw.Period per, zw.Palace p) => [
        for (final e in per.sihuaMap.entries)
          if (p.stars.contains(e.value)) '${e.value}化${e.key}',
        for (final e in per.stars.entries)
          if (e.value == p.index) e.key,
      ];

  static const _kindColor = {
    '吉': Color(0xFF0A7D32),
    '凶': Color(0xFFB3121B),
    '中': Color(0xFF8A6D1F),
  };

  /// 本宮格局：有流年時用三層疊盤，回傳 (格局, 是否流年才出現)
  List<(pt.PatternHit, bool)> _patternsAt(int index) {
    final pat = _effectivePatterns;
    if (pat == null) return const [];
    final natal = pt.findPatterns(_chart!, pat);
    final keys = {for (final h in natal) '${h.id}@${h.index}'};
    final all = _overlay == null
        ? natal
        : pt.findPatterns(
            _chart!, pat, yd.boardTokens(yd.layerItems(_overlay!)));
    return [
      for (final h in all)
        if (h.index == index) (h, !keys.contains('${h.id}@${h.index}')),
    ];
  }

  /// 三代判斷式與本宮引動（有流年時）
  List<Widget> _yindongAt(zw.Palace p) {
    final ov = _overlay;
    if (ov == null) return const [];
    const small =
        TextStyle(fontSize: 12, height: 1.6, color: Color(0xFF8A8378));
    const smallOk =
        TextStyle(fontSize: 12, height: 1.6, color: Color(0xFF33302B));
    final out = <Widget>[];
    for (final dir in const ['凶', '吉']) {
      final tc = yd.topicCheck(_chart!, ov.year, p.name, dir);
      out.addAll([
        const Divider(),
        Text('${ov.year} ${tc.topic}・$dir　判斷式 ${tc.score}/4',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _kindColor[dir])),
        for (final r in tc.rules)
          Text('${r.ok ? '✓ ' : '・'}${r.rule}：${r.detail}',
              style: r.ok ? smallOk : small),
      ]);
    }
    final o = yd.yearOverview(_chart!, ov.year);
    final stacks = o.stacks.where((s) => s.index == p.index).toList();
    final yj = o.yuji.where((y) => y.$1 == p.index).toList();
    if (stacks.isNotEmpty || yj.isNotEmpty) {
      out.addAll([
        const Divider(),
        const Text('本宮引動',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        for (final s in stacks)
          Text('${s.kind}：${s.items.join('、')}', style: smallOk),
        for (final y in yj)
          Text(
              '雙忌找餘忌：${y.$2.map((r) => '${r.$2}（${zw.zhiChars[r.$1]}宮）').join('、')}',
              style: smallOk),
      ]);
    }
    return out;
  }

  // 各老師條目索引：類型｜星（排序）｜宮或欄位（對應 mobile/app.js teach()）
  static String _teachKey(Map<String, dynamic> e) {
    final stars = (e['stars'] as List?)?.cast<String>().toList() ??
        [if (e['star'] != null) e['star'] as String];
    stars.sort();
    return '${e['type']}|${stars.join('+')}|${e['palace'] ?? e['field'] ?? ''}';
  }

  List<Map<String, dynamic>> _teachOf(
      String type, List<String> stars, String palace) {
    final s = [...stars]..sort();
    return _teach['$type|${s.join('+')}|$palace'] ?? const [];
  }

  /// 本宮各老師說法：主星、雙星組合、輔星、四化在宮；星性與宮位規則可展開
  List<Widget> _teacherWidgets(zw.Palace p) {
    const purple = Color(0xFF6B3FA0);
    final mains = p.stars.where(zw.mainStars.contains).toList();
    final seen = <String>{};
    final items = <(String, Map<String, dynamic>)>[
      if (mains.length == 2)
        for (final e in _teachOf('combo_nature', mains, '特點'))
          ('${mains.join()} 特點', e),
      for (final s in mains)
        for (final e in _teachOf('star_palace', [s], p.name))
          ('$s在${zw.pn(p.name)}', e),
      if (mains.length == 2)
        for (final e in _teachOf('star_palace', mains, p.name))
          (
            '${mains.join()}在${zw.pn(p.name)}${e['topic'] != null ? '（${e['topic']}）' : ''}',
            e
          ),
      for (final s in p.stars.where((s) => !zw.mainStars.contains(s)))
        for (final e in _teachOf('star_palace', [s], p.name))
          ('${e['topic'] ?? s}在${zw.pn(p.name)}', e),
      for (final m in p.sihuaMarks.entries)
        for (final e in _teachOf('sihua_palace', ['化${m.value}'], p.name))
          ('化${m.value}在${zw.pn(p.name)}（${m.key}）', e),
    ].where((it) => seen.add(it.$2['id'] as String)).toList();
    final natures = <String>[
      for (final s in mains)
        for (final f in ['人物形象', '事件形象', '${_chart!.gender}命'])
          for (final e in _teachOf('star_nature', [s], f))
            zw.PalaceNaming.text('${e['teacher']}・$s $f：${(e['text'] as List).join('；')}'),
    ];
    final rules = _teachAll
        .where((e) => e['type'] == 'palace_rule' && e['palace'] == p.name)
        .toList();
    const body = TextStyle(fontSize: 13, height: 1.7);
    return [
      for (final (title, e) in items) ...[
        const SizedBox(height: 6),
        Text('${e['teacher']}・$title',
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: purple)),
        Text(zw.PalaceNaming.text((e['text'] as List).join('；')), style: body),
        SourceLinks(source: e['source'] as Map, onPlayVideo: _playCourseVideo),
        if (e['detail'] != null)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            dense: true,
            title: const Text('逐字稿',
                style: TextStyle(fontSize: 11, color: purple)),
            children: [
              Text(e['detail'] as String,
                  style: const TextStyle(fontSize: 12, height: 1.7))
            ],
          ),
      ],
      if (natures.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('星性（${natures.length}）',
              style: const TextStyle(fontSize: 12, color: purple)),
          children: [
            for (final n in natures)
              Text(n, style: const TextStyle(fontSize: 12, height: 1.7))
          ],
        ),
      if (rules.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('簡少年 ${zw.pn(p.name)}宮規則（${rules.length}）',
              style: const TextStyle(fontSize: 12, color: purple)),
          children: [
            for (final e in rules)
              Text(zw.PalaceNaming.text('${e['title']}：${(e['text'] as List).join('；')}'),
                  style: const TextStyle(fontSize: 12, height: 1.7)),
          ],
        ),
    ];
  }

  /// 宮位面板的朗讀稿：宮義 → 星曜 → 雜曜 → 格局 → 組合
  String _palaceSpeech(Kb kb, zw.Palace p, List combos) {
    final b = StringBuffer('${zw.pn(p.name)}，${p.zhi}宮。')
      ..writeln(kb.palaceMeaning(p.name)?.summary ?? '');
    for (final s in p.stars.where((s) => kb.isMain(s) || kb.isSha(s))) {
      final mk = p.sihuaMarks[s];
      b.writeln('$s${mk == null ? '' : '化$mk'}。${kb.starPalace(s, p.name)?.summary ?? ''}');
    }
    final sha = ss.shenshaByPalace(_chart!)[p.index];
    if (sha.isNotEmpty) {
      b.writeln('雜曜：${[for (final n in sha) '$n，${ss.shenshaByName[n]!.meaning}'].join('')}');
    }
    final gods = ss.twelveGodsOf(_chart!);
    b.writeln('十二神：${[for (final g in ss.twelveGodGroups) gods[g.key]![p.index]].join('、')}。');
    for (final (h, flow) in _patternsAt(p.index)) {
      b.writeln('${flow ? '流年格局' : '格局'}${h.name}。${h.reading}');
    }
    for (final c in combos) {
      b.writeln('組合${c.title}。${c.summary}');
    }
    return zw.PalaceNaming.text(b.toString());
  }

  /// 宮位解讀內容：手機放在底部面板，寬螢幕放在右欄。run 包住會開新畫面的動作（面板先關再開）。
  List<Widget> _palaceDetail(Kb kb, zw.Palace p, void Function(VoidCallback) run) {
    final chart = _chart!;
    final opp = chart.palaces[(p.index + 6) % 12];
    final here = p.stars.where(kb.isMain).toList();
    final there = opp.stars.where(kb.isMain).toList();
    final combos = kb.combosFor(here, there);
    return [
            Text('${zw.pn(p.name)}（${p.zhi}${p.gan}）',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700)),
            if (_overlay != null)
              Text(
                [
                  for (final (l, per) in [
                    ('流時', _hourP),
                    ('流日', _dayP),
                    ('流月', _monthP)
                  ])
                    if (per != null) '$l ${zw.pn(per.nameAt(p.index))}',
                  '流年 ${zw.pn(_overlay!.annual.nameAt(p.index))}',
                  '大限 ${zw.pn(_overlay!.decade.nameAt(p.index))}',
                  '小限 ${zw.pn(_overlay!.small.nameAt(p.index))}',
                ].join('／'),
                style:
                    const TextStyle(fontSize: 11, color: Color(0xFF888888)),
              ),
            if (_overlay != null)
              for (final (label, per) in [
                ('大限', _overlay!.decade),
                ('流年', _overlay!.annual),
                if (_monthP != null) ('流月', _monthP!),
                if (_dayP != null) ('流日', _dayP!),
                if (_hourP != null) ('流時', _hourP!),
              ])
                if (_periodHere(per, p).isNotEmpty)
                  Text('$label：${_periodHere(per, p).join('、')}',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF888888))),
            _palaceNoteBox(p),
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: [
              TextButton(
                  onPressed: () => run(() => _openFlying(p.index)),
                  child: const Text('宮干飛星／自化')),
              TextButton(
                  onPressed: () => run(() => _openSihuaTrace(p.index)),
                  child: const Text('四化追蹤鏈（追忌/追祿）')),
              TextButton(
                  onPressed: () => run(() => _openRelativePalace(p.name)),
                  child: const Text('以此宮轉宮')),
              SpeakButton(
                  label: '朗讀本宮',
                  text: () => _palaceSpeech(kb, p, combos)),
            ]),
            Text(zw.PalaceNaming.text(kb.palaceMeaning(p.name)?.summary ?? ''),
                style: const TextStyle(fontSize: 13, height: 1.6)),
            const SizedBox(height: 12),
            for (final s
                in p.stars.where((s) => kb.isMain(s) || kb.isSha(s)))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (kb.isSha(s) ? '煞星 ' : '') +
                          s +
                          (p.sihuaMarks[s] == null
                              ? ''
                              : '（${p.sihuaMarks[s]}）'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: kb.isSha(s)
                            ? const Color(0xFFB3121B)
                            : const Color(0xFF14508C),
                      ),
                    ),
                    Text(zw.PalaceNaming.text(kb.starPalace(s, p.name)?.summary ?? ''),
                        style: const TextStyle(fontSize: 13, height: 1.7)),
                    if (kb.starPalace(s, p.name)?.raw['source'] case final Map src)
                      SourceLinks(source: src, teacher: '大耕'),
                  ],
                ),
              ),
            ..._shenshaAt(p),
            ..._yindongAt(p),
            for (final (h, flow) in _patternsAt(p.index)) ...[
              const Divider(),
              Text('${flow ? '流年格局' : '格局'} ${h.name}（${h.kind}）',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _kindColor[h.kind])),
              const SizedBox(height: 4),
              Text(zw.PalaceNaming.text(h.reading),
                  style: const TextStyle(fontSize: 13, height: 1.7)),
              SourceLinks(source: h.source, onPlayVideo: _playCourseVideo),
            ],
            ..._teacherWidgets(p),
            for (final c in combos) ...[
              const Divider(),
              Text('組合 ${c.title}',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFB3862C))),
              const SizedBox(height: 4),
              Text(zw.PalaceNaming.text(c.summary),
                  style: const TextStyle(fontSize: 13, height: 1.7)),
              if (c.notes.isNotEmpty)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('補充 ${c.notes.length} 段',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF14508C))),
                  children: [
                    for (final n in c.notes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(n,
                            style:
                                const TextStyle(fontSize: 12, height: 1.7)),
                      ),
                  ],
                ),
              Text('初階班 p${c.page}',
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFFBBBBBB))),
            ],
            ..._selfHuaAt(p),
            ..._twelveGodsAt(p),
    ];
  }

  void _openPalace(Kb kb, zw.Palace p) {
    setState(() => _selected = p.index);
    if (_wide) return; // 寬螢幕：右欄即時顯示，不開面板

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // 半透明遮罩，讓盤面高亮仍看得到
      barrierColor: Colors.black12,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          builder: (context, controller) {
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: _palaceDetail(kb, p, (action) {
                Navigator.pop(context);
                action();
              }),
            );
          },
        );
      },
    ).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }
}
