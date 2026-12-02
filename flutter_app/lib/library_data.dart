import 'dart:convert';
import 'dart:io';
import 'lesson.dart';
import 'organizer.dart';
import 'practice.dart';
import 'quiz.dart';
import 'research_tools.dart';

/// 使用者資料與教材資產分開；備份只包含使用者的命盤、設定與學習紀錄。
class LibraryData {
  LibraryData(
      {List<Map<String, dynamic>>? records,
      Map<String, dynamic>? settings,
      Map<String, dynamic>? learning,
      List<Map<String, dynamic>>? events,
      List<Map<String, dynamic>>? partners,
      List<Map<String, dynamic>>? places,
      List<Map<String, dynamic>>? assessments,
      List<Map<String, dynamic>>? divinations,
      List<Map<String, dynamic>>? snapshots,
      List<Map<String, dynamic>>? recovery,
      List<Map<String, dynamic>>? followups})
      : records = records ?? [],
        settings = settings ?? {},
        learning = learning ?? {},
        events = events ?? [],
        partners = partners ?? [],
        places = places ?? [],
        assessments = assessments ?? [],
        divinations = divinations ?? [],
        snapshots = snapshots ?? [],
        recovery = recovery ?? [],
        followups = followups ?? [];

  List<Map<String, dynamic>> records, events, partners, places, assessments;

  /// 紫微占卦紀錄（分類、組別、標籤、備註）
  List<Map<String, dynamic>> divinations;
  List<Map<String, dynamic>> snapshots, recovery, followups;
  Map<String, dynamic> settings, learning;
  String? recoveryNotice;
  static final Map<String, Future<void>> _writes = {};

  Map<String, dynamic> toJson() => {
        'records': records,
        'settings': settings,
        'learning': learning,
        'events': events,
        'partners': partners,
        'places': places,
        'assessments': assessments,
        'divinations': divinations,
        if (snapshots.isNotEmpty) 'snapshots': snapshots,
        if (recovery.isNotEmpty) 'recovery': recovery,
        if (followups.isNotEmpty) 'followups': followups,
      };

  static String identity(Map<String, dynamic> r) =>
      r['id'] as String? ??
      'legacy:${r['date']}|${r['time']}|${r['gender']}|${r['place'] ?? ''}${(r['twinOrder'] ?? 1) > 1 ? '|birth:${r['twinOrder']}' : ''}';

  static Map<String, dynamic> record(Map raw) {
    final r = Map<String, dynamic>.from(raw);
    final ds = r['date'];
    if (ds is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(ds)) {
      throw const FormatException('命盤生日格式不正確');
    }
    final d = DateTime.tryParse(ds);
    if (d == null ||
        d.year < 1600 ||
        d.year > 2600 ||
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}' !=
            ds) {
      throw const FormatException('命盤生日不存在或超出 1600–2600');
    }
    if (r['time'] is! String ||
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(r['time'])) {
      throw const FormatException('命盤時間格式不正確');
    }
    if (!['男', '女'].contains(r['gender'])) {
      throw const FormatException('命盤性別不正確');
    }
    if (r['year'] != null &&
        (r['year'] is! int || r['year'] < 1599 || r['year'] > 2600)) {
      throw const FormatException('流年年份不正確');
    }
    for (final k in [
      'id',
      'name',
      'relationship',
      'category',
      'notes',
      'place',
      'placeName',
      'savedAt',
      'centerNote'
    ]) {
      if (r[k] != null && r[k] is! String) throw FormatException('$k 必須是文字');
      if ((r[k] as String? ?? '').length > 20000) {
        throw const FormatException('備註文字過長');
      }
    }
    if (r['tags'] != null) {
      final t = r['tags'];
      if (t is! List ||
          t.length > 50 ||
          t.any((e) => e is! String || e.length > 40)) {
        throw const FormatException('標籤格式不正確（最多 50 個，每個 40 字內）');
      }
      final seen = <String>{};
      r['tags'] = [
        for (final s in t.cast<String>().map((e) => e.trim()))
          if (s.isNotEmpty && seen.add(s)) s
      ];
    }
    if (r['palaceNotes'] != null) {
      final n = r['palaceNotes'];
      if (n is! Map ||
          n.length > 12 ||
          n.entries.any((e) =>
              e.key is! String ||
              e.value is! String ||
              (e.value as String).length > 2000)) {
        throw const FormatException('宮位筆記格式不正確（12 宮，每則 2000 字內）');
      }
      r['palaceNotes'] = Map<String, dynamic>.from(n);
    }
    if (r['annotations'] != null) {
      // 畫筆標註：{v, strokes:[…]}，最多 400 筆（逐筆格式由 annotation.dart 讀取時檢查並略過壞筆）
      final a = r['annotations'];
      if (a is! Map || a['strokes'] is! List || (a['strokes'] as List).length > 400) {
        throw const FormatException('筆跡格式不正確（最多 400 筆）');
      }
    }
    if (r['lessonSteps'] != null) {
      // 講解步驟（lesson.dart）：略過壞資料、最多 60 步；沒有剩下就不留欄位
      final steps = lessonStepsOf(r['lessonSteps']);
      if (steps.isEmpty) {
        r.remove('lessonSteps');
      } else {
        r['lessonSteps'] = [for (final s in steps) s.toJson()];
      }
    }
    if (r['twinOrder'] != null &&
        (r['twinOrder'] is! int || r['twinOrder'] < 1 || r['twinOrder'] > 12)) {
      throw const FormatException('胎次需為 1–12');
    }
    if (r['hourUnknown'] != null && r['hourUnknown'] is! bool) {
      throw const FormatException('時辰不詳必須是 true／false');
    }
    if (r['hourUnknown'] == false) r.remove('hourUnknown');
    if (r['dstOverride'] != null && r['dstOverride'] is! bool) {
      throw const FormatException('夏令時覆寫必須是 true／false');
    }
    if (r['school'] != null && r['school'] is! Map) {
      throw const FormatException('門派設定格式不正確');
    }
    if (r['flow'] != null && r['flow'] is! Map) {
      throw const FormatException('運限設定格式不正確');
    }
    if (r['flow'] is Map) {
      final f = r['flow'] as Map;
      for (final e
          in {'month': (1, 12), 'day': (1, 30), 'hour': (0, 11)}.entries) {
        final v = f[e.key];
        if (v != null && (v is! int || v < e.value.$1 || v > e.value.$2)) {
          throw const FormatException('運限數值超出範圍');
        }
      }
      if (f['leap'] != null && f['leap'] is! bool) {
        throw const FormatException('閏月標記不正確');
      }
    }
    r['id'] ??= identity(r);
    return r;
  }

  static List<Map<String, dynamic>> _maps(dynamic v, String key) {
    if (v == null) return [];
    if (v is! List || v.length > 10000 || v.any((e) => e is! Map)) {
      throw FormatException('$key 格式不正確或筆數過多');
    }
    return v.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  factory LibraryData.fromJson(Map raw) {
    raw = Organizer.normalize(raw);
    for (final entry in Organizer.rows(raw, 'recovery')) {
      if (entry['type'] == 'delete' && entry['before'] is Map) {
        LibraryData.fromJson({
          entry['section']: [entry['before']]
        });
      }
    }
    final records = _maps(raw['records'], '命盤').map(record).toList();
    for (final key in ['settings', 'learning']) {
      if (raw[key] != null && raw[key] is! Map) {
        throw FormatException('$key 格式不正確');
      }
    }
    final presets = (raw['settings'] as Map?)?['schoolPresets'];
    if (presets != null &&
        (presets is! List ||
            presets.length > 40 ||
            presets.any((p) =>
                p is! Map ||
                p['name'] is! String ||
                (p['name'] as String).isEmpty ||
                (p['name'] as String).length > 40 ||
                p['school'] is! Map))) {
      throw const FormatException('門派比較方案格式不正確');
    }
    final reportTemplates = (raw['settings'] as Map?)?['reportTemplates'];
    if (reportTemplates != null &&
        (reportTemplates is! List ||
            reportTemplates.length > 30 ||
            reportTemplates.any((t) => !ResearchTools.validReportTemplate(t)))) {
      throw const FormatException('報告章節範本格式不正確');
    }
    final learning = Map<String, dynamic>.from(raw['learning'] ?? {});
    for (final entry in learning.entries) {
      final value = entry.value;
      if (value is! Map ||
          (value['note'] != null && value['note'] is! String) ||
          (value['read'] != null && value['read'] is! bool) ||
          (value['favorite'] != null && value['favorite'] is! bool) ||
          (entry.key.startsWith(ResearchTools.cardPrefix) && !ResearchTools.validCard(value))) {
        throw const FormatException('學習紀錄格式不正確');
      }
      if (ResearchTools.validLearningEntry(entry.key, value) == false) {
        throw FormatException(entry.key.startsWith(Quiz.statPrefix)
            ? '題庫統計格式不正確'
            : entry.key.startsWith(Practice.prefix)
                ? '範例盤練習紀錄格式不正確'
                : '講義書籤或影片筆記格式不正確');
      }
    }
    final places = _maps(raw['places'], '出生地');
    for (final p in places) {
      final lon = p['longitude'], offset = p['offsetMinutes'];
      if (p['id'] is! String ||
          p['name'] is! String ||
          (p['name'] as String).isEmpty ||
          lon is! num ||
          !lon.isFinite ||
          lon < -180 ||
          lon > 180 ||
          (offset != null &&
              (offset is! int || offset < -720 || offset > 840)) ||
          (offset == null &&
              (p['zone'] is! String || (p['zone'] as String).isEmpty))) {
        throw const FormatException('自訂出生地格式不正確');
      }
    }
    final events = _maps(raw['events'], '事件');
    for (final e in events) {
      if (e['year'] is! int ||
          e['year'] < 1600 ||
          e['year'] > 2600 ||
          e['profile'] is! String ||
          e['title'] is! String ||
          !['吉', '凶'].contains(e['direction']) ||
          ![
            '命宮',
            '兄弟',
            '夫妻',
            '子女',
            '財帛',
            '疾厄',
            '遷移',
            '交友',
            '官祿',
            '田宅',
            '福德',
            '父母'
          ].contains(e['palace'])) {
        throw const FormatException('人生事件格式不正確');
      }
    }
    return LibraryData(
        records: records,
        settings: Map<String, dynamic>.from(raw['settings'] ?? {}),
        learning: learning,
        events: events,
        partners: _maps(raw['partners'], '合盤對象').map(record).toList(),
        places: places,
        assessments: _maps(raw['assessments'], '定盤判讀'),
        divinations: _divinations(raw['divinations']),
        snapshots: _snapshots(raw['snapshots']),
        recovery: _maps(raw['recovery'], '回收桶'),
        followups: _maps(raw['followups'], '回驗清單'));
  }

  static List<Map<String, dynamic>> _snapshots(Object? raw) {
    final list = _maps(raw, 'AI 解讀快照');
    for (final s in list) {
      if (s['id'] is! String ||
          s['profile'] is! String ||
          s['createdAt'] is! String ||
          DateTime.tryParse(s['createdAt']) == null ||
          s['question'] is! String ||
          s['answer'] is! String ||
          (s['answer'] as String).length > 200000 ||
          s['input'] is! Map ||
          s['refs'] is! List ||
          (s['refs'] as List).any((r) => r is! Map) ||
          (s['review'] != null && s['review'] is! Map)) {
        throw const FormatException('AI 解讀快照格式不正確');
      }
      record(s['input'] as Map);
      if (s['effectiveBirth'] != null &&
          (s['effectiveBirth'] is! String ||
              DateTime.tryParse(s['effectiveBirth']) == null ||
              DateTime.parse(s['effectiveBirth']).year < 1600 ||
              DateTime.parse(s['effectiveBirth']).year > 2600)) {
        throw const FormatException('快照排盤時間格式不正確');
      }
      if (s['school'] is! Map || s['model'] is! String) {
        throw const FormatException('快照模型或門派格式不正確');
      }
      for (final r in s['refs'] as List) {
        if (['id', 'teacher', 'title', 'text'].any((k) => r[k] is! String) ||
            r['source'] is! Map) {
          throw const FormatException('快照引用格式不正確');
        }
      }
      final review = s['review'];
      if (review != null &&
          (!['待驗證', '應驗', '部分應驗', '未應驗'].contains(review['status']) ||
              review['note'] is! String ||
              (review['note'] as String).length > 2000 ||
              review['eventIds'] is! List ||
              (review['eventIds'] as List).any((id) => id is! String))) {
        throw const FormatException('快照回驗格式不正確');
      }
      if (s['reviewHistory'] != null &&
          (s['reviewHistory'] is! List ||
              (s['reviewHistory'] as List).length > 10000 ||
              (s['reviewHistory'] as List).any((r) =>
                  r is! Map ||
                  r['status'] is! String ||
                  r['note'] is! String ||
                  r['at'] is! String))) {
        throw const FormatException('快照歷次回驗格式不正確');
      }
    }
    return list;
  }

  static List<Map<String, dynamic>> _divinations(Object? raw) {
    final list = _maps(raw, '占卦紀錄');
    for (final d in list) {
      if (d['id'] is! String ||
          d['time'] is! String ||
          d['question'] is! String) {
        throw const FormatException('占卦紀錄格式不正確');
      }
    }
    return list;
  }

  /// 只存在本機、不進備份檔的設定：Gemini 與其他 AI 服務的 API Key、WebDAV 密碼／加密密碼、App 啟動鎖雜湊。
  /// 備份檔會被分享或上傳到雲端，帶著金鑰或憑證等於外洩。
  static const geminiKeySetting = 'gemini_api_key';
  static const aiKeysSetting = 'ai_api_keys';
  static const webdavSetting = 'webdav';
  static const appLockSetting = 'appLock';

  static Map<String, dynamic> diskSettings(Map<String, dynamic> s) {
    final out = Map<String, dynamic>.from(s)
      ..remove(geminiKeySetting)
      ..remove(aiKeysSetting);
    final dav = out[webdavSetting];
    if (dav is Map) {
      out[webdavSetting] = Map<String, dynamic>.from(dav)
        ..remove('pass')
        ..remove('encryptPass');
    }
    final lock = out[appLockSetting];
    if (lock is Map) {
      out[appLockSetting] = Map<String, dynamic>.from(lock)..remove('pinHash');
    }
    return out;
  }

  static Map<String, dynamic> shareableSettings(Map<String, dynamic> s) =>
      diskSettings(s)
        ..remove('syncBaselines')
        ..remove('backupState')
        ..remove('annoStylusOnly')
        ..remove(appLockSetting);

  /// 以備份的設定為主，但本機已有的金鑰、WebDAV 帳密與 App 啟動鎖保留不動，
  /// 避免還原一份（已去除金鑰的）備份後把本機憑證或啟動鎖洗掉。
  static Map<String, dynamic> _withLocalSecrets(
      Map<String, dynamic> incoming, Map<String, dynamic> local) {
    final out = Map<String, dynamic>.from(incoming);
    final key = local[geminiKeySetting];
    if (key is String && key.isNotEmpty) out[geminiKeySetting] = key;
    if (local[aiKeysSetting] is Map) out[aiKeysSetting] = local[aiKeysSetting];
    if (local[webdavSetting] is Map) out[webdavSetting] = local[webdavSetting];
    // 只用觸控筆畫是這台裝置的習慣（手機沒有筆），不跟著備份換到別台
    for (final key in ['backupState', 'syncBaselines', 'annoStylusOnly', appLockSetting]) {
      if (local.containsKey(key)) {
        out[key] = local[key];
      } else {
        out.remove(key);
      }
    }
    return out;
  }

  String backup() => const JsonEncoder.withIndent('  ').convert({
        'format': 'tw.dageng.ziwei.backup',
        'schema': 1,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'data': {...toJson(), 'settings': shareableSettings(settings)},
      });

  static LibraryData parseBackup(String text) {
    if (utf8.encode(text).length > 20 * 1024 * 1024) {
      throw const FormatException('備份超過 20 MB');
    }
    final raw = jsonDecode(text.replaceFirst('\uFEFF', ''));
    // 可沿用既有 PWA 單盤 JSON，也接受舊版 history.json。
    if (raw is List) {
      return LibraryData(records: _maps(raw, '舊版命盤').map(record).toList());
    }
    if (raw is! Map) throw const FormatException('備份必須是 JSON 物件');
    if (raw.containsKey('date')) return LibraryData(records: [record(raw)]);
    if (raw['format'] != 'tw.dageng.ziwei.backup' ||
        raw['schema'] != 1 ||
        raw['data'] is! Map) {
      throw const FormatException('無法辨認的備份格式或版本');
    }
    return LibraryData.fromJson(raw['data']);
  }

  LibraryData merge(LibraryData incoming,
      {bool overwrite = false, bool restoreSettings = true}) {
    List<Map<String, dynamic>> combine(
        List<Map<String, dynamic>> a,
        List<Map<String, dynamic>> b,
        String Function(Map<String, dynamic>) key) {
      final out = {for (final r in a) key(r): r};
      for (final r in b) {
        if (overwrite || !out.containsKey(key(r))) out[key(r)] = r;
      }
      return out.values.toList();
    }

    final merged = LibraryData(
        records: combine(records, incoming.records, identity),
        settings: restoreSettings && incoming.settings.isNotEmpty
            ? _withLocalSecrets(incoming.settings, settings)
            : settings,
        learning: ResearchTools.mergeLearning(learning, incoming.learning, overwrite),
        events: combine(
            events, incoming.events, (r) => '${r['id'] ?? jsonEncode(r)}'),
        partners: combine(partners, incoming.partners, identity),
        places:
            combine(places, incoming.places, (r) => '${r['id'] ?? r['name']}'),
        assessments:
            combine(assessments, incoming.assessments, (r) => '${r['id']}'),
        divinations:
            combine(divinations, incoming.divinations, (r) => '${r['id']}'),
        snapshots: combine(snapshots, incoming.snapshots, (r) => '${r['id']}'),
        recovery: Organizer.mergeRows(recovery, incoming.recovery),
        followups: Organizer.mergeRows(followups, incoming.followups));
    return LibraryData.fromJson(merged.toJson());
  }

  static Future<LibraryData> load(String directory) async {
    final f = File('$directory/library.json');
    if (await f.exists()) {
      try {
        return LibraryData.fromJson(jsonDecode(await f.readAsString()) as Map);
      } catch (_) {
        final previous = File('$directory/library.previous.json');
        if (!await previous.exists()) rethrow;
        final recovered = LibraryData.fromJson(
            jsonDecode(await previous.readAsString()) as Map);
        recovered.recoveryNotice = '資料檔無法讀取，已載入上一份本機副本；建議立即匯出備份。';
        return recovered;
      }
    }
    final previous = File('$directory/library.previous.json');
    if (await previous.exists()) {
      final recovered = LibraryData.fromJson(
          jsonDecode(await previous.readAsString()) as Map);
      recovered.recoveryNotice = '主資料檔不存在，已載入上一份本機副本；建議立即匯出備份。';
      return recovered;
    }
    final old = File('$directory/history.json');
    final settings = File('$directory/settings.json');
    final geng = File('$directory/geng.txt');
    return LibraryData(
      records: await old.exists()
          ? _maps(jsonDecode(await old.readAsString()), '舊版紀錄')
              .map(record)
              .toList()
          : [],
      settings: await settings.exists()
          ? Map<String, dynamic>.from(jsonDecode(await settings.readAsString()))
          : await geng.exists()
              ? {'geng': (await geng.readAsString()).trim()}
              : {},
    );
  }

  Future<void> save(String directory) {
    final snapshot =
        jsonEncode({...toJson(), 'settings': diskSettings(settings)});
    final previousWrite = _writes[directory] ?? Future<void>.value();
    final operation = previousWrite
        .catchError((Object _) {})
        .then((_) => _saveSnapshot(directory, snapshot));
    _writes[directory] = operation;
    return operation;
  }

  static Future<void> _saveSnapshot(String directory, String snapshot) async {
    final f = File('$directory/library.json');
    final temp = File('$directory/library.json.tmp');
    final previous = File('$directory/library.previous.json');
    await Directory(directory).create(recursive: true);
    await temp.writeAsString(snapshot, flush: true);
    if (await f.exists()) {
      var valid = true;
      try {
        LibraryData.fromJson(jsonDecode(await f.readAsString()) as Map);
      } catch (_) {
        valid = false;
      }
      if (valid) {
        final old =
            LibraryData.fromJson(jsonDecode(await f.readAsString()) as Map);
        final oldSettings = Map<String, dynamic>.from(old.settings)
          ..remove(geminiKeySetting)
          ..remove(aiKeysSetting);
        if (oldSettings[webdavSetting] is Map) {
          oldSettings[webdavSetting] =
              Map<String, dynamic>.from(oldSettings[webdavSetting] as Map)
                ..remove('pass');
        }
        await previous.writeAsString(
            jsonEncode({...old.toJson(), 'settings': oldSettings}),
            flush: true);
      } else {
        await f.copy(
            '$directory/library.corrupt.${DateTime.now().microsecondsSinceEpoch}.json');
      }
    }
    // Windows 不允許 rename 覆蓋：先驗證暫存檔，保留上一份供復原。
    LibraryData.fromJson(jsonDecode(await temp.readAsString()) as Map);
    if (await f.exists()) await f.delete();
    try {
      await temp.rename(f.path);
    } catch (_) {
      if (await previous.exists()) await previous.copy(f.path);
      rethrow;
    }
  }
}
