/// 紫微斗數：主畫面（表單 + 十二宮 + 解讀 + 分享圖）
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show rootBundle, MissingPluginException, KeyDownEvent, KeyRepeatEvent, KeyEvent, LogicalKeyboardKey;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'extra.dart' as ex;
import 'kb.dart';
import 'patterns.dart' as pt;
import 'topics.dart' as tp;
import 'yindong.dart' as yd;
import 'ziwei.dart' as zw;
import 'library_data.dart';
import 'device_services.dart';
import 'feature_widgets.dart';
import 'lunar_input.dart';
import 'content_search.dart';
import 'rectification.dart';
import 'comparison_chart.dart';
import 'palace_tools.dart';
import 'report_export.dart';
import 'place_editor.dart';
import 'cards_ui.dart';
import 'calendar_ui.dart';
import 'ai_assistant_ui.dart';
import 'share_templates.dart';
import 'health_map_ui.dart';
import 'webdav_sync.dart';
import 'voice_birth_ui.dart';
import 'flying_painter.dart';
import 'sihua_trace.dart';
import 'sihua_trace_painter.dart';
import 'sihua_trace_ui.dart';
import 'divination_ui.dart';
import 'fortune_curve_ui.dart';
import 'shensha.dart' as ss;
import 'chart_search_ui.dart';
import 'tts_service.dart';
import 'record_stats.dart';
import 'chart_search.dart';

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
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: '紫微斗數',
          themeMode: themeMode,
          theme: ThemeData(
            colorSchemeSeed: const Color(0xFF9C2B23),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFFFAF8F4),
            fontFamily: 'PingFang TC',
          ),
          darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFFE57373),
            brightness: Brightness.dark,
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFF141418),
            cardColor: const Color(0xFF1E1E24),
            dialogBackgroundColor: const Color(0xFF23232A),
            fontFamily: 'PingFang TC',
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
  int? _year = DateTime.now().year;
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
  bool _showSelfHua = false;
  SihuaTraceResult? _activeTrace;
  int _activeTraceStep = 0;
  final Map<String, int> _offsetCache = {};
  String? _resolvingOffsetKey;
  int? _selected; // 正在看的宮位：高亮本宮、三方四正、夾宮、暗合宮

  zw.Chart? _chart;
  zw.Overlay? _overlay;
  String? _error;
  late final TextEditingController _yearCtrl;

  @override
  void initState() {
    super.initState();
    _yearCtrl = TextEditingController(text: _year?.toString() ?? '');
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

  Future<void> _setShowShensha(bool v) async {
    setState(() => _library.settings = {..._library.settings, 'showShensha': v});
    try {
      await _persistLibrary();
    } catch (_) {}
  }

  void _setYear(int? y) {
    _year = y;
    _yearCtrl.text = y?.toString() ?? '';
    _rebuild();
  }

  Future<void> _loadHistory() async {
    try {
      final data = await (widget.loadLibrary != null
          ? widget.loadLibrary!()
          : LibraryData.load(await _docDir()));
      if (!mounted) return;
      _refresh(() {
        _library = data;
        _history = data.records;
        _school = zw.School.fromJson(data.settings);
        final rate = data.settings['ttsRate'];
        if (rate is num) TtsService.instance.rate = rate.toDouble();
      });
      _rebuild();
      if (data.recoveryNotice != null) _message(data.recoveryNotice!);
    } catch (e) {
      if (e is! MissingPluginException) _message('本機資料無法載入：$e；原始檔仍保留。');
    } finally {
      if (mounted) _refresh(() => _userDataReady = true);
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
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeNotifier,
            builder: (ctx, mode, _) {
              IconData icon;
              String tip;
              if (mode == ThemeMode.dark) {
                icon = Icons.dark_mode;
                tip = '目前：深色模式（點擊切換跟隨系統）';
              } else if (mode == ThemeMode.light) {
                icon = Icons.light_mode;
                tip = '目前：淺色模式（點擊切換深色）';
              } else {
                icon = Icons.brightness_auto;
                tip = '目前：跟隨系統（點擊切換淺色）';
              }
              return IconButton(
                tooltip: tip,
                icon: Icon(icon),
                onPressed: () {
                  if (mode == ThemeMode.system) {
                    themeNotifier.value = ThemeMode.light;
                  } else if (mode == ThemeMode.light) {
                    themeNotifier.value = ThemeMode.dark;
                  } else {
                    themeNotifier.value = ThemeMode.system;
                  }
                },
              );
            },
          ),
          IconButton(
            tooltip: _privacyMode ? '已開啟隱私遮罩（點擊切換）' : '開啟隱私遮罩（隱匿個資）',
            icon: Icon(_privacyMode ? Icons.visibility_off : Icons.visibility),
            onPressed: () {
              setState(() {
                _privacyMode = !_privacyMode;
              });
            },
          ),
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
            tooltip: '命盤檔案庫（${_history.length} 筆已存）',
            icon: Badge(
              label: Text('${_history.length}'),
              isLabelVisible: _history.isNotEmpty,
              child: const Icon(Icons.folder_shared),
            ),
            onPressed: _openHistory,
          ),
          IconButton(
            onPressed: _chart == null ? null : _share,
            icon: const Icon(Icons.ios_share),
            tooltip: '分享命盤圖',
          ),
        ],
      ),
      body: FutureBuilder<Kb>(
        future: _kbFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData || !_userDataReady) {
            return const Center(child: CircularProgressIndicator());
          }
          final kb = snapshot.data!;
          if (_wide) return _buildWideLayout(kb);
          // 表單＋命盤一起捲動：小螢幕或大字型時表單變高，命盤仍可完整看到
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildForm(kb),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(_error!,
                              style: const TextStyle(color: Colors.red)),
                        ),
                      _buildPeriodBar(),
                      _toolsStatus(),
                      _buildChart(kb),
                    ],
                  ),
                ),
              ),
              _buildTopicBar(kb),
            ],
          );
        },
      ),
    );
  }

  /// 主題報告按鈕列：要有流年才能做三代判斷
  Widget _buildTopicBar(Kb kb) {
    if (_overlay == null || _topics == null || _patterns == null) {
      return const SizedBox.shrink();
    }
    // 單列、可左右滑，固定在底部只佔一列高度
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        child: Row(
          children: [
            Text('${_overlay!.year} 主題',
                style: const TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
            for (final t
                in (_topics!['topics'] as List).cast<Map<String, dynamic>>())
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ActionChip(
                  label: Text(t['title'] as String),
                  onPressed: () => _openTopic(kb, t['id'] as String),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openTopic(Kb kb, String id) {
    final r = tp.topicReport(_chart!, _overlay!.year, id, _topics!, _patterns!);
    const small =
        TextStyle(fontSize: 12, height: 1.7, color: Color(0xFF33302B));
    const muted =
        TextStyle(fontSize: 12, height: 1.7, color: Color(0xFF5D574F));
    String list(List<String> a) => a.join('、');
    final children = <Widget>[
      Wrap(spacing: 6, children: [
        TextButton(
            onPressed: () => _exportTopic(r, kb, 'text'),
            child: const Text('匯出文字')),
        TextButton(
            onPressed: () => _exportTopic(r, kb, 'pdf'),
            child: const Text('儲存 PDF')),
        TextButton(
            onPressed: () => _exportTopic(r, kb, 'share'),
            child: const Text('分享 PDF'))
      ]),
      Text('${r.title}　${r.year}（虛歲 ${r.age}）',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      Text(r.question,
          style: const TextStyle(fontSize: 11, color: Color(0xFF888888))),
      const SizedBox(height: 6),
      Text(r.verdict,
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600, height: 1.6)),
    ];
    for (final p in r.palaces) {
      children.addAll([
        const Divider(),
        Text(
            '${p.name}　凶 ${p.bad.score}/4${r.directions.contains('吉') ? '　吉 ${p.good.score}/4' : ''}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      ]);
      for (final s in p.steps) {
        final stars = s.mainStars.isNotEmpty
            ? s.mainStars.map((m) => '$m${s.brightness[m]}').join('、')
            : '空宮（借對宮 ${list(s.borrowed)}）';
        children.addAll([
          const SizedBox(height: 6),
          Text('${s.layer}${p.name}（${s.zhi}）　$stars',
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          if (s.hua.isNotEmpty) Text('四化：${list(s.hua)}', style: small),
          if (s.good.isNotEmpty || s.bad.isNotEmpty)
            Text(
                '吉：${s.good.isEmpty ? '—' : list(s.good)}　凶：${s.bad.isEmpty ? '—' : list(s.bad)}',
                style: small),
          if (s.patterns.isNotEmpty)
            Text('格局：${s.patterns.map((x) => '${x.$1}（${x.$2}）').join('、')}',
                style: small),
          for (final m in s.mainStars.isNotEmpty ? s.mainStars : s.borrowed)
            if (kb.starPalace(m, p.name) case final e?)
              Text('$m：${e.summary}', style: muted),
        ]);
      }
      for (final f in p.factors.where((f) => f.found.isNotEmpty)) {
        children.add(Text('${f.label}：${list(f.found)}', style: small));
      }
      // 判斷式：第 2、3 條不分吉凶只列一次；第 1、4 條依主題方向列出
      final rows = <String>[
        for (var k = 1; k <= 2; k++)
          if (p.bad.rules[k].ok)
            '✓ ${p.bad.rules[k].rule}：${p.bad.rules[k].detail}',
        for (final (tc, label) in [(p.bad, '凶'), (p.good, '吉')])
          if (r.directions.contains(label))
            for (final k in const [0, 3])
              if (tc.rules[k].ok)
                '✓ $label・${tc.rules[k].rule}：${tc.rules[k].detail}',
      ];
      for (final row in rows) {
        children.add(Text(row, style: small));
      }
      for (final rm in p.remedies) {
        children.addAll([
          const SizedBox(height: 4),
          Text('建議（${rm.layer}${rm.star}化忌）',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF14508C))),
          for (final e in rm.entries)
            Text(
                '${e['teacher']}${e['issues'] == null ? '' : '［${list((e['issues'] as List).cast<String>())}］'}：'
                '${(e['text'] as List).cast<String>().join('；')}',
                style: small),
        ]);
      }
    }
    children.add(const Divider());
    for (final x in r.related) {
      children.add(Text(
          '聯動 流年${x.name}（${zw.zhiChars[x.index]}）凶 ${x.bad}/4 吉 ${x.good}/4'
          '${x.found != null && x.found!.isNotEmpty ? '　${list(x.found!)}' : ''}',
          style: muted));
    }
    for (final n in r.notes) {
      children.add(Text(n, style: small));
    }
    children.add(Text(r.teaching,
        style: const TextStyle(
            fontSize: 10, height: 1.6, color: Color(0xFFB0A99F))));
    final lec = _lectureTiles(id);
    if (lec.isNotEmpty) {
      children.add(const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('吳明光延伸觀看',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))));
      children.addAll(lec);
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: children,
        ),
      ),
    );
  }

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
          ActionChip(
            avatar: const Icon(Icons.bookmark_add, size: 16, color: Colors.amber),
            label: const Text('儲存命盤'),
            tooltip: '將目前排盤儲存至檔案夾並設定分類',
            onPressed: _saveCurrentChart,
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
          SizedBox(
            width: 96,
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
            ],
            onChanged: (v) {
              _place = v ?? '';
              _rebuild();
            },
          ),
          ActionChip(label: const Text('搜尋／自訂出生地'), onPressed: _openPlaces),
          ActionChip(
              label: const Text('定盤'),
              onPressed: _chart == null ? null : _openRectify),
          ActionChip(
              label: const Text('合盤'),
              onPressed: _chart == null ? null : _openSynastry),
          ActionChip(
              avatar: const Icon(Icons.folder_shared, size: 16),
              label: Text('命盤庫（${_history.length}）'),
              tooltip: '命盤檔案庫與分類管理',
              onPressed: _openHistory),
          ActionChip(label: const Text('課程'), onPressed: _openLectures),
          ActionChip(
              label: const Text('飛星'),
              onPressed:
                  _chart == null ? null : () => _openFlying(_chart!.mingIndex)),
          ActionChip(
              avatar: const Icon(Icons.hub, size: 16),
              label: const Text('四化追蹤鏈'),
              tooltip: '祿轉祿、權轉權、科轉科、忌轉忌因果劇本',
              onPressed:
                  _chart == null ? null : () => _openSihuaTrace(_chart!.mingIndex)),
          ActionChip(
              label: const Text('轉宮'),
              onPressed: _chart == null ? null : () => _openRelativePalace()),
          ActionChip(
              avatar: const Icon(Icons.style, size: 16),
              label: const Text('紫微牌卡'),
              onPressed: _openCards),
          ActionChip(
              avatar: const Icon(Icons.calendar_month, size: 16),
              label: const Text('運勢日曆'),
              onPressed: _chart == null ? null : _openFortuneCalendar),
          ActionChip(
              avatar: const Icon(Icons.smart_toy, size: 16),
              label: const Text('AI 助教'),
              onPressed: _chart == null ? null : () => _openAiAssistant(kb)),
          ActionChip(
              avatar: const Icon(Icons.health_and_safety, size: 16),
              label: const Text('全息健康'),
              onPressed: _chart == null ? null : _openHealthMap),
          ActionChip(
              avatar: const Icon(Icons.auto_awesome, size: 16),
              label: const Text('紫微占卦'),
              tooltip: '簡少年紫卦速斷（不需八字，即問即斷）',
              onPressed: _openDivination),
          ActionChip(
              avatar: const Icon(Icons.show_chart, size: 16),
              label: const Text('大運走勢'),
              tooltip: '一生大限與流年起伏折線走勢圖',
              onPressed: _chart == null ? null : _openFortuneCurve),
          ActionChip(
              avatar: const Icon(Icons.manage_search, size: 16),
              label: const Text('反查尋盤'),
              tooltip: '依星曜、四化或格局反查出生日期時辰',
              onPressed: _openChartSearch),
          if (_hint.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: Text(_hint,
                  style: TextStyle(
                      fontSize: 11,
                      color: _hint.contains('⚠') || _hint.startsWith('時辰交界')
                          ? const Color(0xFFB3121B)
                          : const Color(0xFF8A8378))),
            ),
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

  Widget _buildPeriodBar() {
    final c = _chart;
    if (c == null) return const SizedBox.shrink();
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

    Widget chip(String text, bool sel, VoidCallback onTap) => Padding(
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
    Widget row(String label, List<Widget> chips) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [
            SizedBox(width: 32, child: Text(label, style: muted)),
            Expanded(
              child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: chips)),
            ),
          ]),
        );
    String gz(int y) =>
        '${zw.ganChars[(y - 4) % 10]}${zw.zhiChars[(y - 4) % 12]}';

    final leapM = _year == null ? null : zw.leapMonthOf(_year!);
    final days = _fm == null || _year == null
        ? 0
        : zw.daysInLunarMonth(_year!, _fm!, leap: _fmLeap);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        row('大限', [
          for (final p in decades)
            chip(
                '${p.decade![0]}-${p.decade![1]} ${p.gan}${p.zhi}',
                p == cur,
                () => p == cur
                    ? null
                    : _setYear(c.lunar.year + p.decade![0] - 1)),
        ]),
        if (cur != null)
          row('流年', [
            for (var a = cur.decade![0]; a <= cur.decade![1]; a++)
              chip(
                  '${c.lunar.year + a - 1} ${gz(c.lunar.year + a - 1)}',
                  c.lunar.year + a - 1 == _year,
                  () => _setYear(c.lunar.year + a - 1)),
          ]),
        if (_overlay != null)
          row('流月', [
            for (var m = 1; m <= 12; m++) ...[
              chip('$m月', _fm == m && !_fmLeap,
                  () => _pickFlow(level: 1, month: m)),
              if (leapM == m)
                chip('閏$m月', _fm == m && _fmLeap,
                    () => _pickFlow(level: 1, month: m, leap: true)),
            ],
          ]),
        if (_monthP != null)
          row('流日', [
            for (var d = 1; d <= days; d++)
              chip('$d', _fd == d, () => _pickFlow(level: 2, day: d)),
          ]),
        if (_dayP != null)
          row('流時', [
            for (var h = 0; h < 12; h++)
              chip(
                  zw.zhiChars[h], _fh == h, () => _pickFlow(level: 3, hour: h)),
          ]),
        if (_monthP != null)
          Text(
            [
              _monthP!.label,
              if (_dayP != null) '${_dayP!.label}（國曆 $_daySolar）',
              if (_hourP != null) _hourP!.label,
              '　盤面：${_layers.map((e) => e.$1).join('／')}',
            ].join('　'),
            style: muted,
          ),
      ]),
    );
  }

  void _openCards() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ZiweiCardsPage()),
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
        builder: (_) => DivinationPage(chart: _chart),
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

  void _openChartSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChartSearchPage(
          patterns: _patterns,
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
    final geng = {
      for (final MapEntry(key: v, value: q) in zw.gengVariants.entries)
        v: '${q[0]}祿、${q[1]}權、${q[2]}科、${q[3]}忌${v == zw.defaultGeng ? '（大耕）' : ''}'
    };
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
        group(
            '晚子時（23:00–24:00 出生）',
            '大耕入門班 p013：晚子視為隔日',
            zw.School.lateZiOptions,
            _school.lateZi,
            (v) => apply(_school.copyWith(lateZi: v))),
        group('閏月出生', '影響命身宮、左輔右弼、天刑天姚與流月', zw.School.leapOptions, _school.leap,
            (v) => apply(_school.copyWith(leap: v))),
        const SizedBox(height: 12),
        const Text('盤面顯示',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
            label: const Text('神煞雜曜落宮一覽')),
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
                    '身宮 ${list[z].shen}　${list[z].bureau}　父母 ${names(list[z].parents)}　'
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
              '對方${r.level}柱 ${r.gan}${r.zhi}：生肖（${r.zhi}）落在你的${r.palace}宮'
              '${r.palaceStars.isEmpty ? '' : '（${r.palaceStars.join()}）'}',
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, height: 1.6)),
          Text(
              '${why[r.level]}。對方在你生命中扮演「${r.palace}」的角色；下列是對方天干 ${r.gan} 的四化飛入你盤的位置。',
              style: const TextStyle(
                  fontSize: 11, height: 1.6, color: Color(0xFF8A8378))),
          for (final (hua, star, palace) in r.sihua) ...[
            const SizedBox(height: 6),
            Text(
                '${r.gan}干化$hua：$star${palace.isEmpty ? '（不在盤上）' : ' → 你的$palace宮'}',
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            if (palace.isNotEmpty)
              for (final e in _teachOf('sihua_palace', ['化$hua'], palace))
                Text(
                    '${e['teacher']}・化$hua在$palace：${(e['text'] as List).join('；')}',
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
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: RepaintBoundary(
            key: _shareKey,
            child: Container(
              color: isDark ? const Color(0xFF141418) : Colors.white,
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: cw * 4,
                height: ch * 4,
                child: Stack(
                  children: [
                    for (final p in chart.palaces) _palaceTile(kb, p, cw, ch),
                    _centerTile(chart, cw, ch),
                    if (_activeTrace != null)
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
                    else if (_flyingSource != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: FlyingLinesPainter(
                              chart: chart,
                              sourceIndex: _flyingSource!,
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
        );
      },
    );
  }

  Widget _palaceTile(Kb kb, zw.Palace p, double cw, double ch) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pos = _grid[p.index]!;
    final sv = _overlay;
    final stars = p.stars.where(kb.isMain).toList();
    final aux = p.stars.where((s) => !kb.isMain(s)).toList();
    final shensha =
        _showShensha ? ss.shenshaByPalace(_chart!)[p.index] : const <String>[];
    final borrowed = stars.isNotEmpty
        ? const <String>[]
        : _chart!.palaces[zw.opposite(p.index)].stars.where(kb.isMain).toList();

    // 自化計算（自化忌、自化祿、自化權、自化科）
    final pGanIdx = zw.ganChars.indexOf(p.gan);
    final pSihua = zw.sihuaQuad(pGanIdx, _chart!.geng);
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
          if (_flyingSource == p.index) {
            _openPalace(kb, p);
          } else {
            setState(() {
              _flyingSource = p.index;
              _selected = p.index;
              _showSelfHua = true;
            });
          }
        },
        onDoubleTap: () => _openPalace(kb, p),
        onLongPress: () => _openPalace(kb, p),
        child: Container(
          decoration: _tileDecoration(p.index),
          padding: const EdgeInsets.all(4),
          // 由上而下排：宮名列 → 輔星 → 主星（佔剩餘空間、必要時縮小）→ 流年／大限＋干支，彼此不重疊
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
                  else if (_showSelfHua) ...[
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
                    '${p.name}${p.index == _chart!.shenIndex ? '・身' : ''}',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600),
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
                      style: TextStyle(
                          fontSize: 8, color: isDark ? const Color(0xFFB0B0B0) : const Color(0xFF444444)),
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
                              color: isDark ? const Color(0xFFE8E8E8) : Colors.black,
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (sv != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (layer, per) in _labelLayers)
                          Text('$layer ${per.nameAt(p.index)}',
                              style: TextStyle(
                                  fontSize: 8, color: _labelColor[layer])),
                      ],
                    ),
                  const Spacer(),
                  Text('${p.gan}${p.zhi}',
                      style: const TextStyle(
                          fontSize: 8, color: Color(0xFF999999))),
                ],
              ),
            ],
          ),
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
                : (isDark ? const Color(0xFF1C1C22) : null);
    final borderColor = roles.contains('本宮')
        ? const Color(0xFFC8962E)
        : roles.contains('暗合')
            ? const Color(0xFF9A7CC0)
            : (isDark ? const Color(0xFF444450) : const Color(0xFF333333));
    final width = roles.contains('本宮') || roles.contains('暗合') ? 2.0 : 0.8;
    final flying = _flyingSource != null &&
        flyingFrom(_chart!, _flyingSource!).any((m) => m.target == index);
    return BoxDecoration(
        color: color,
        border: Border.all(
            color: _relativeTarget == index
                ? Colors.teal
                : _flyingSource == index
                    ? Colors.deepOrange
                    : flying
                        ? Colors.purple
                        : borderColor,
            width: _relativeTarget == index || _flyingSource == index || flying
                ? 2.5
                : width));
  }

  Widget _centerTile(zw.Chart chart, double cw, double ch) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sv = _overlay;
    return Positioned(
      left: cw,
      top: ch,
      width: cw * 2,
      height: ch * 2,
      child: Container(
        decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1A20) : null,
            border: Border.all(
                color: isDark ? const Color(0xFF555562) : const Color(0xFF333333),
                width: 0.8)),
        padding: const EdgeInsets.all(8),
        // 選了流月／流日／流時會多幾行，放不下就整塊縮小
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: cw * 2 - 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('紫微斗數命盤',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                    '${chart.yearGz}年　${chart.gender}命　${chart.bureau}${chart.isTwinSecond ? '（次胎・遷移立極）' : ''}',
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xFF666666))),
                const SizedBox(height: 6),
                _row(
                    '西曆',
                    _privacyMode
                        ? '****-**-**  ${chart.birthTime}'
                        : '${chart.birthY}-'
                            '${chart.birthM.toString().padLeft(2, '0')}-'
                            '${chart.birthD.toString().padLeft(2, '0')}  ${chart.birthTime}'),
                _row(
                    '農曆',
                    _privacyMode
                        ? '${chart.yearGz}年〔生辰隱匿〕'
                        : '${chart.lunar.year}年${chart.lunar.isLeap ? '閏' : ''}'
                            '${chart.lunar.month}月${chart.lunar.day}日'),
                _row('命宮',
                    '${zw.zhiChars[chart.mingIndex]}　身宮 ${zw.zhiChars[chart.shenIndex]}'),
                if (sv != null) ...[
                  _row('流年', '${sv.year}　${sv.annual.gz}年　虛歲 ${sv.age}'),
                  _row('大限', '${sv.decade.label}　${sv.decade.gz}'),
                  _row('斗君', zw.zhiChars[sv.doujunIndex]),
                  if (_monthP != null) _row('流月', _monthP!.label),
                  if (_dayP != null) _row('流日', _dayP!.label.split(' ').last),
                  if (_hourP != null) _row('流時', _hourP!.label.split(' ').last),
                ],
                const SizedBox(height: 4),
                Wrap(spacing: 4, children: [
                  for (final (layer, _) in _layers)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                          color: Color(zw.layerColor[layer]!),
                          borderRadius: BorderRadius.circular(2)),
                      child: Text(layer,
                          style: const TextStyle(
                              fontSize: 9,
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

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
    if (_patterns == null) return const [];
    final natal = pt.findPatterns(_chart!, _patterns!);
    final keys = {for (final h in natal) '${h.id}@${h.index}'};
    final all = _overlay == null
        ? natal
        : pt.findPatterns(
            _chart!, _patterns!, yd.boardTokens(yd.layerItems(_overlay!)));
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

  String _sourceLabel(Map<String, dynamic> s) => s['book'] != null
      ? '${s['teacher']} ${s['book']} p${s['page']}'
      : '${s['teacher']} 第 ${s['video']} 集';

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

  static String _srcLabel(Map<String, dynamic> s) => s['book'] != null
      ? '${s['teacher']} ${s['book']} p${((s['pages'] as List?) ?? [
            s['page']
          ]).join('、')}'
      : '${s['teacher']} 第 ${s['video']} 集${s['time'] != null ? ' ${s['time']}' : ''}';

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
          ('$s在${p.name}', e),
      if (mains.length == 2)
        for (final e in _teachOf('star_palace', mains, p.name))
          (
            '${mains.join()}在${p.name}${e['topic'] != null ? '（${e['topic']}）' : ''}',
            e
          ),
      for (final s in p.stars.where((s) => !zw.mainStars.contains(s)))
        for (final e in _teachOf('star_palace', [s], p.name))
          ('${e['topic'] ?? s}在${p.name}', e),
      for (final m in p.sihuaMarks.entries)
        for (final e in _teachOf('sihua_palace', ['化${m.value}'], p.name))
          ('化${m.value}在${p.name}（${m.key}）', e),
    ].where((it) => seen.add(it.$2['id'] as String)).toList();
    final natures = <String>[
      for (final s in mains)
        for (final f in ['人物形象', '事件形象', '${_chart!.gender}命'])
          for (final e in _teachOf('star_nature', [s], f))
            '${e['teacher']}・$s $f：${(e['text'] as List).join('；')}',
    ];
    final rules = _teachAll
        .where((e) => e['type'] == 'palace_rule' && e['palace'] == p.name)
        .toList();
    const body = TextStyle(fontSize: 13, height: 1.7);
    const src = TextStyle(fontSize: 10, color: Color(0xFFBBBBBB));
    return [
      for (final (title, e) in items) ...[
        const SizedBox(height: 6),
        Text('${e['teacher']}・$title',
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: purple)),
        Text((e['text'] as List).join('；'), style: body),
        Text(_srcLabel(e['source'] as Map<String, dynamic>), style: src),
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
          title: Text('簡少年 ${p.name}宮規則（${rules.length}）',
              style: const TextStyle(fontSize: 12, color: purple)),
          children: [
            for (final e in rules)
              Text('${e['title']}：${(e['text'] as List).join('；')}',
                  style: const TextStyle(fontSize: 12, height: 1.7)),
          ],
        ),
    ];
  }

  /// 宮位面板的朗讀稿：宮義 → 星曜 → 雜曜 → 格局 → 組合
  String _palaceSpeech(Kb kb, zw.Palace p, List combos) {
    final b = StringBuffer('${p.name}，${p.zhi}宮。')
      ..writeln(kb.palaceMeaning(p.name)?.summary ?? '');
    for (final s in p.stars.where((s) => kb.isMain(s) || kb.isSha(s))) {
      final mk = p.sihuaMarks[s];
      b.writeln('$s${mk == null ? '' : '化$mk'}。${kb.starPalace(s, p.name)?.summary ?? ''}');
    }
    final sha = ss.shenshaByPalace(_chart!)[p.index];
    if (sha.isNotEmpty) {
      b.writeln('雜曜：${[for (final n in sha) '$n，${ss.shenshaByName[n]!.meaning}'].join('')}');
    }
    for (final (h, flow) in _patternsAt(p.index)) {
      b.writeln('${flow ? '流年格局' : '格局'}${h.name}。${h.reading}');
    }
    for (final c in combos) {
      b.writeln('組合${c.title}。${c.summary}');
    }
    return b.toString();
  }

  /// 宮位解讀內容：手機放在底部面板，寬螢幕放在右欄。run 包住會開新畫面的動作（面板先關再開）。
  List<Widget> _palaceDetail(Kb kb, zw.Palace p, void Function(VoidCallback) run) {
    final chart = _chart!;
    final opp = chart.palaces[(p.index + 6) % 12];
    final here = p.stars.where(kb.isMain).toList();
    final there = opp.stars.where(kb.isMain).toList();
    final combos = kb.combosFor(here, there);
    return [
            Text('${p.name}（${p.zhi}${p.gan}）',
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
                    if (per != null) '$l ${per.nameAt(p.index)}',
                  '流年 ${_overlay!.annual.nameAt(p.index)}',
                  '大限 ${_overlay!.decade.nameAt(p.index)}',
                  '小限 ${_overlay!.small.nameAt(p.index)}',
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
            const SizedBox(height: 8),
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
            Text(kb.palaceMeaning(p.name)?.summary ?? '',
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
                    Text(kb.starPalace(s, p.name)?.summary ?? '',
                        style: const TextStyle(fontSize: 13, height: 1.7)),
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
              Text(h.reading,
                  style: const TextStyle(fontSize: 13, height: 1.7)),
              Text(_sourceLabel(h.source),
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFFBBBBBB))),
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
              Text(c.summary,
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
