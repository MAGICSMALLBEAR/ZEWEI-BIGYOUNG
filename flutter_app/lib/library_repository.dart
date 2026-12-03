import 'dart:convert';
import 'dart:io';
import 'credential_store.dart';
import 'library_data.dart';

/// 資料持久化與憑證遷移集中在這裡；畫面不直接存取資料檔。
class LibraryRepository {
  LibraryRepository(this.directory, {CredentialStore? credentials})
      : credentials = credentials ?? PlatformCredentialStore();
  final String directory;
  final CredentialStore credentials;
  bool _loaded = false;
  Future<void> _queue = Future.value();
  Map<String, String>? _savedSecrets;
  Map<String, String> _secrets(LibraryData data) => {
        if (data.settings['gemini_api_key'] is String &&
            (data.settings['gemini_api_key'] as String).isNotEmpty)
          'gemini_api_key': data.settings['gemini_api_key'] as String,
        if (data.settings['ai_api_keys'] is Map && (data.settings['ai_api_keys'] as Map).isNotEmpty)
          'ai_api_keys': jsonEncode(data.settings['ai_api_keys']),
        if (data.settings['webdav'] is Map &&
            (data.settings['webdav'] as Map)['pass'] is String &&
            ((data.settings['webdav'] as Map)['pass'] as String).isNotEmpty)
          'webdav_pass': (data.settings['webdav'] as Map)['pass'] as String,
        if (data.settings['webdav'] is Map &&
            (data.settings['webdav'] as Map)['encryptPass'] is String &&
            ((data.settings['webdav'] as Map)['encryptPass'] as String)
                .isNotEmpty)
          'webdav_encrypt_pass':
              (data.settings['webdav'] as Map)['encryptPass'] as String,
        if (data.settings['appLock'] is Map &&
            (data.settings['appLock'] as Map)['pinHash'] is String &&
            ((data.settings['appLock'] as Map)['pinHash'] as String).isNotEmpty)
          'app_lock_hash':
              (data.settings['appLock'] as Map)['pinHash'] as String,
        if (data.settings[LibraryData.autoBackupSetting] is Map &&
            (data.settings[LibraryData.autoBackupSetting] as Map)['pass']
                is String &&
            ((data.settings[LibraryData.autoBackupSetting] as Map)['pass']
                    as String)
                .isNotEmpty)
          'auto_backup_pass':
              (data.settings[LibraryData.autoBackupSetting] as Map)['pass']
                  as String,
      };
  Future<void> _storeSecrets(Map<String, String> values) async {
    if (_savedSecrets != null &&
        jsonEncode(values) == jsonEncode(_savedSecrets)) {
      return;
    }
    await credentials.write(values);
    final saved = await credentials.read();
    if (saved.length != values.length ||
        values.entries.any((e) => saved[e.key] != e.value)) {
      throw StateError('憑證保存驗證失敗，原資料保留');
    }
    _savedSecrets = Map.from(values);
  }

  Future<LibraryData> load() async {
    final data = await LibraryData.load(directory);
    final secure = await credentials.read();
    final legacy = _secrets(data);
    final values = {...secure, ...legacy};
    // 舊版中明確清空的欄位也要優先，不能把舊憑證重新帶回。
    if (data.settings['gemini_api_key'] == '') values.remove('gemini_api_key');
    if (data.settings['webdav'] is Map &&
        (data.settings['webdav'] as Map)['pass'] == '') {
      values.remove('webdav_pass');
    }
    if (data.settings['webdav'] is Map &&
        (data.settings['webdav'] as Map)['encryptPass'] == '') {
      values.remove('webdav_encrypt_pass');
    }
    if (data.settings['appLock'] is Map &&
        (data.settings['appLock'] as Map)['pinHash'] == '') {
      values.remove('app_lock_hash');
    }
    if (data.settings[LibraryData.autoBackupSetting] is Map &&
        (data.settings[LibraryData.autoBackupSetting] as Map)['pass'] == '') {
      values.remove('auto_backup_pass');
    }
    // 先確認憑證已安全保存，再修改任何含明文的舊資料檔。
    await _storeSecrets(values);
    data.settings.remove('gemini_api_key');
    if (values['gemini_api_key'] != null) {
      data.settings['gemini_api_key'] = values['gemini_api_key'];
    }
    data.settings.remove('ai_api_keys');
    final aiKeys = values['ai_api_keys'];
    if (aiKeys != null) {
      try {
        final m = jsonDecode(aiKeys);
        if (m is Map && m.isNotEmpty) data.settings['ai_api_keys'] = Map<String, dynamic>.from(m);
      } on FormatException {
        // 憑證區內容損壞時當作沒有，使用者重填即可
      }
    }
    if (values['webdav_pass'] != null ||
        values['webdav_encrypt_pass'] != null) {
      data.settings['webdav'] = {
        ...(data.settings['webdav'] as Map? ?? {}),
        if (values['webdav_pass'] != null) 'pass': values['webdav_pass'],
        if (values['webdav_encrypt_pass'] != null)
          'encryptPass': values['webdav_encrypt_pass'],
      };
    }
    if (values['app_lock_hash'] != null) {
      data.settings['appLock'] = {
        ...(data.settings['appLock'] as Map? ?? {}),
        'pinHash': values['app_lock_hash'],
      };
    }
    if (values['auto_backup_pass'] != null) {
      data.settings[LibraryData.autoBackupSetting] = {
        ...(data.settings[LibraryData.autoBackupSetting] as Map? ?? {}),
        'pass': values['auto_backup_pass'],
      };
    }
    await data.save(directory);
    await _scrubLegacy();
    _loaded = true;
    return data;
  }

  Future<void> save(LibraryData data) {
    if (!_loaded) return Future.error(StateError('資料尚未成功載入，請重新開啟後重試；原始檔保留'));
    final snapshot =
        LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
    final operation = _queue.catchError((Object _) {}).then((_) async {
      await _storeSecrets(_secrets(snapshot));
      await snapshot.save(directory);
      await _scrubLegacy();
    });
    _queue = operation;
    return operation;
  }

  Future<void> _scrubLegacy() async {
    final dir = Directory(directory);
    if (!await dir.exists()) return;
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is! File) continue;
      final name = entry.uri.pathSegments.last;
      if (name != 'settings.json' &&
          !(name.startsWith('library.') &&
              (name.endsWith('.json') || name.endsWith('.tmp')))) {
        continue;
      }
      final raw = await entry.readAsString();
      String clean;
      try {
        final value = jsonDecode(raw);
        if (value is! Map) continue;
        final map = Map<String, dynamic>.from(value);
        if (name == 'settings.json') {
          clean = jsonEncode(LibraryData.diskSettings(map));
        } else if (map['settings'] is Map) {
          map['settings'] = LibraryData.diskSettings(
              Map<String, dynamic>.from(map['settings'] as Map));
          clean = jsonEncode(map);
        } else {
          continue;
        }
      } on FormatException {
        // 保留壞檔供復原，僅遮掉已知憑證欄位，不丟棄其他命盤內容。
        clean = raw.replaceAllMapped(
            RegExp(
                r'("(?:gemini_api_key|pass|encryptPass|pinHash)"\s*:\s*)"(?:\\.|[^"\\])*"'),
            (m) => '${m[1]}""').replaceAllMapped(
            RegExp(r'("ai_api_keys"\s*:\s*)\{[^{}]*\}'), (m) => '${m[1]}{}');
      }
      if (clean == raw) continue;
      final temp = File('${entry.path}.private');
      await temp.writeAsString(clean, flush: true);
      await entry.delete();
      await temp.rename(entry.path);
    }
  }
}
