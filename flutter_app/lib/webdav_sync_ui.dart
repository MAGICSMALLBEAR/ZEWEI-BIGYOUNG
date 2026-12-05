import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'backup_crypto.dart';
import 'dark_adapt.dart';
import 'library_data.dart';
import 'network_request.dart';
import 'personal_data.dart';
import 'sync_plan.dart';
import 'webdav_sync.dart';

/// 獨立的同步畫面，只透過命盤庫讀取／提交介面存取資料。
class WebDavSyncDialog extends StatefulWidget {
  const WebDavSyncDialog(
      {super.key, required this.library, required this.save});
  final LibraryData Function() library;
  final Future<bool> Function(LibraryData, String expectedRevision) save;
  @override
  State<WebDavSyncDialog> createState() => _WebDavSyncDialogState();
}

class _WebDavSyncDialogState extends State<WebDavSyncDialog> {
  late final TextEditingController _url, _user, _pass, _encPass;
  final _file = TextEditingController(text: 'ziwei-backup.json');
  RequestCancellation? _request;
  bool _busy = false,
      _localHttp = false,
      _restoreSettings = false,
      _encrypt = false,
      _autoCheck = false,
      _obscureEnc = true;
  String _status = '';
  @override
  void initState() {
    super.initState();
    final config = widget.library().settings['webdav'] as Map? ?? {};
    _url = TextEditingController(text: config['url'] as String? ?? '');
    _user = TextEditingController(text: config['user'] as String? ?? '');
    _pass = TextEditingController(text: config['pass'] as String? ?? '');
    _encPass =
        TextEditingController(text: config['encryptPass'] as String? ?? '');
    _localHttp = config['allowLocalHttp'] == true;
    _encrypt = config['encrypt'] == true;
    _autoCheck = config['autoCheck'] == true;
  }

  /// 目前填的連線設定（存進 settings['webdav']；密碼由儲存層另存，不進備份）
  Map<String, dynamic> _config() => {
        'url': _url.text.trim(),
        'user': _user.text.trim(),
        'pass': _pass.text,
        'allowLocalHttp': _localHttp,
        'encrypt': _encrypt,
        'encryptPass': _encPass.text,
        'autoCheck': _autoCheck,
      };

  /// 切換「開 App 時自動檢查」：連同目前填的連線設定立即存檔
  Future<void> _setAutoCheck(bool v) async {
    if (v && _url.text.trim().isEmpty) {
      setState(() => _status = '請先填寫 WebDAV 網址再開啟自動檢查');
      return;
    }
    setState(() => _autoCheck = v);
    final local = LibraryData.fromJson(jsonDecode(jsonEncode(widget.library().toJson())) as Map);
    final original = canonical(local.toJson());
    local.settings['webdav'] = _config();
    final ok = await widget.save(local, original);
    if (mounted) {
      setState(() => _status = !ok
          ? '設定未保存，請重試'
          : v
              ? '已開啟：之後開 App 會自動檢查雲端是否有本機還沒合併的變動（只提示，不會自動上傳或下載）'
              : '已關閉開 App 自動檢查');
    }
  }

  @override
  void dispose() {
    _request?.cancel();
    for (final c in [_url, _user, _pass, _encPass, _file]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<LibraryData?> _preview(LibraryData local, LibraryData remote,
      LibraryData? base, RemoteBackup source, bool upload) async {
    final plan = SyncPlan(local, remote, base: base);
    final choices = <String>{};
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                  title: Text(upload ? '上傳前比對' : '下載合併預覽'),
                  content: SizedBox(
                      width: 520,
                      child: SingleChildScrollView(
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(
                                '雲端時間：${source.modified ?? '伺服器未提供'}\n差異 ${plan.differences.length} 項；衝突 ${plan.conflicts.length} 項。'),
                            Text(base == null
                                ? '首次同步將合併雙方資料；相同編號的不同內容請選擇。'
                                : '依上次同步結果比對；單邊刪除且另一邊未修改的資料會一併刪除。'),
                            if (upload && source.exists && !source.canReplace)
                              const Text('此伺服器未提供版本保護，上傳將另存版本檔。'),
                            if (upload && _encrypt)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                    '本次將以 AES-256-GCM 端對端加密上傳，雲端僅存密文（App／PWA 密碼備份皆可解密）。',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: dk(const Color(0xFF1F6A3A)))),
                              ),
                            if (upload &&
                                !_encrypt &&
                                source.exists &&
                                BackupCrypto.isEncrypted(source.data!))
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                    '注意：目前雲端備份為加密格式，你未開啟端對端加密，確認上傳將會以明文取代！',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: dk(const Color(0xFFB3121B)))),
                              ),
                            for (final d in plan.differences)
                              ExpansionTile(
                                  title: Text('${d.sectionTitle}：${d.label}'),
                                  subtitle: Text(d.conflict
                                      ? '雙方都有修改，請選擇'
                                      : '${d.local == null ? '本機無此筆' : '本機有此筆'}／${d.remote == null ? '雲端無此筆' : '雲端有此筆'}'),
                                  children: [
                                    SelectableText(
                                        '本機：${d.local == null ? '已刪除／無此筆' : canonical(d.local)}\n\n雲端：${d.remote == null ? '已刪除／無此筆' : canonical(d.remote)}'),
                                    if (d.conflict)
                                      CheckboxListTile(
                                          title: const Text('採用雲端這一筆（未勾選採本機）'),
                                          value: choices.contains(d.key),
                                          onChanged: (v) => update(() {
                                                if (v == true) {
                                                  choices.add(d.key);
                                                } else {
                                                  choices.remove(d.key);
                                                }
                                              })),
                                  ]),
                          ]))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('取消')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(upload ? '確認上傳' : '確認合併'))
                  ],
                )));
    if (confirmed != true || !mounted || _request?.isCancelled == true) {
      return null;
    }
    final merged = plan.resolve(choices);
    if (_restoreSettings) {
      merged.settings = merged.merge(remote, restoreSettings: true).settings;
    }
    return merged;
  }

  String _formatVersionTime(RemoteVersion v) {
    final dt = v.timestamp;
    if (dt != null) {
      return dt.toLocal().toString().split('.').first;
    }
    return v.modified ?? '時間未知';
  }

  Future<LibraryData?> _parseRemotePayload(String text) async {
    var plain = text;
    if (BackupCrypto.isEncrypted(text)) {
      String? errorText;
      final savedPass = _encPass.text;
      if (savedPass.length >= 4) {
        try {
          plain = await BackupCrypto.decryptBackupAsync(text, savedPass);
          return LibraryData.parseBackup(plain);
        } on BackupCryptoException catch (e) {
          if (e.kind == 'wrongPassword' || e.kind == 'invalidPassword') {
            errorText = '已填寫的加密密碼無法解密此雲端檔案，請輸入當時加密的密碼';
          } else {
            rethrow;
          }
        }
      }
      while (true) {
        if (!mounted) return null;
        final passCtrl = TextEditingController();
        var obscure = true;
        String? pass;
        try {
          pass = await showDialog<String>(
            context: context,
            builder: (ctx) => StatefulBuilder(
              builder: (ctx, update) => AlertDialog(
                title: const Text('輸入加密備份密碼'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('此雲端備份檔已加密，請輸入密碼解密預覽。',
                        style: TextStyle(fontSize: 12)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: passCtrl,
                      obscureText: obscure,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: '備份密碼',
                        suffixIcon: IconButton(
                          tooltip: obscure ? '顯示密碼' : '隱藏密碼',
                          icon: Icon(obscure
                              ? Icons.visibility
                              : Icons.visibility_off),
                          onPressed: () => update(() => obscure = !obscure),
                        ),
                      ),
                    ),
                    if (errorText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(errorText,
                            style: TextStyle(
                                color: dk(const Color(0xFFB3121B)), fontSize: 12)),
                      ),
                  ],
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, passCtrl.text),
                      child: const Text('解密')),
                ],
              ),
            ),
          );
        } finally {
          passCtrl.dispose();
        }
        if (pass == null || !mounted) return null;
        try {
          plain = await BackupCrypto.decryptBackupAsync(text, pass);
          break;
        } on BackupCryptoException catch (e) {
          if (e.kind == 'wrongPassword' || e.kind == 'invalidPassword') {
            errorText = '${e.message}，請再試一次';
            continue;
          }
          rethrow;
        }
      }
    }
    return LibraryData.parseBackup(plain);
  }

  /// 瀏覽雲端歷史版本、下載預覽差異、先留存現況再選版還原。
  Future<void> _browseHistory(WebDavClient client, LibraryData local,
      String original, RequestCancellation cancellation) async {
    final versions = await client.listVersions();
    if (!mounted) return;
    if (versions.isEmpty) {
      setState(() => _status = '雲端目錄目前沒有 .json 備份檔');
      return;
    }
    final picked = await showDialog<RemoteVersion>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('雲端備份歷史（${versions.length} 個檔案）'),
        content: SizedBox(
          width: 500,
          height: 360,
          child: ListView.separated(
            itemCount: versions.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final v = versions[i];
              final isMain = v.name == _file.text.trim();
              final tag = isMain
                  ? '目前主檔'
                  : (v.isSnapshotVersion ? '歷史版本' : '備份檔');
              return ListTile(
                dense: true,
                title: Text(v.name,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: Text(
                    '$tag・${_formatVersionTime(v)}・${v.sizeLabel}',
                    style: const TextStyle(fontSize: 12)),
                trailing: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, v),
                  child: const Text('預覽差異'),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('關閉')),
        ],
      ),
    );
    if (picked == null || !mounted || cancellation.isCancelled) return;
    setState(() => _status = '正在下載 ${picked.name} 以比對差異…');
    final source = await client.inspect(fileName: picked.name);
    if (!mounted || cancellation.isCancelled) return;
    if (!source.exists) {
      setState(() => _status = '所選版本已不存在於雲端：${picked.name}');
      return;
    }
    final remote = await _parseRemotePayload(source.data!);
    if (remote == null || !mounted) return;
    final plan = SyncPlan(local, remote);
    final choices = <String>{};
    var saveSafetyCopy = true;
    var replaceMode = false;
    var restoreSettings = _restoreSettings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('選版還原預覽'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '所選檔案：${picked.name}\n'
                    '時間：${_formatVersionTime(picked)}・大小：${picked.sizeLabel}\n'
                    '內容：命盤 ${remote.records.length} 筆、事件 ${remote.events.length} 筆、AI 快照 ${remote.snapshots.length} 筆、學習 ${remote.learning.length} 筆、占卦 ${remote.divinations.length} 筆、待辦 ${remote.followups.length} 筆。\n'
                    '與目前本機差異 ${plan.differences.length} 項（衝突 ${plan.conflicts.length} 項）。',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('還原前先將目前本機狀態備份到雲端歷史版本（建議）'),
                    subtitle: const Text('另存新版本檔，不覆寫雲端主備份，避免誤選舊版遺失目前資料',
                        style: TextStyle(fontSize: 11)),
                    value: saveSafetyCopy,
                    onChanged: (v) => update(() => saveSafetyCopy = v == true),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('以此版本取代目前本機資料（未勾選則為合併還原）'),
                    subtitle: const Text('取代模式仍保留本機 AI 服務金鑰與 WebDAV 連線設定',
                        style: TextStyle(fontSize: 11)),
                    value: replaceMode,
                    onChanged: (v) => update(() => replaceMode = v == true),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('一併套用該版本的門派與顯示設定'),
                    value: restoreSettings,
                    onChanged: (v) => update(() => restoreSettings = v == true),
                  ),
                  if (!replaceMode && plan.differences.isNotEmpty) ...[
                    const Divider(),
                    for (final d in plan.differences)
                      ExpansionTile(
                        title: Text('${d.sectionTitle}：${d.label}'),
                        subtitle: Text(d.conflict
                            ? '本機與所選版本不同，請選擇'
                            : '${d.local == null ? '本機無此筆' : '本機有此筆'}／${d.remote == null ? '該版本無此筆' : '該版本有此筆'}'),
                        children: [
                          SelectableText(
                              '本機：${d.local == null ? '無此筆' : canonical(d.local)}\n\n所選版本：${d.remote == null ? '無此筆' : canonical(d.remote)}'),
                          if (d.conflict)
                            CheckboxListTile(
                              title: const Text('採用所選版本這一筆（未勾選保留本機）'),
                              value: choices.contains(d.key),
                              onChanged: (v) => update(() {
                                if (v == true) {
                                  choices.add(d.key);
                                } else {
                                  choices.remove(d.key);
                                }
                              }),
                            ),
                        ],
                      ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('取消')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('確認還原所選版本')),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted || cancellation.isCancelled) return;
    if (canonical(widget.library().toJson()) != original) {
      throw SyncConflict('本機資料已改變，請重新比對。');
    }
    String? safetyVersion;
    if (saveSafetyCopy) {
      setState(() => _status = _encrypt
          ? '正在以密碼加密並保存目前本機現況到雲端歷史版本…'
          : '正在先保存目前本機現況到雲端歷史版本…');
      final safetyPayload = await prepareWebDavPayload(
        local.backup(),
        encrypt: _encrypt,
        encryptPassword: _encPass.text,
      );
      safetyVersion = await client.saveLocalSnapshot(safetyPayload);
      cancellation.check();
    }
    final LibraryData next;
    if (replaceMode) {
      final keptSettings = restoreSettings && remote.settings.isNotEmpty
          ? local.merge(remote, restoreSettings: true).settings
          : Map<String, dynamic>.from(local.settings);
      next = LibraryData.fromJson({
        ...remote.toJson(),
        'settings': keptSettings,
      });
    } else {
      final merged = plan.resolve(choices);
      if (restoreSettings) {
        merged.settings = merged.merge(remote, restoreSettings: true).settings;
      }
      next = merged;
    }
    if (!await widget.save(next, original)) {
      throw StateError('本機未套用選版還原結果，請重新比對。');
    }
    if (mounted) {
      setState(() => _status = '已從 ${picked.name} 完成${replaceMode ? '選版取代' : '選版合併'}還原'
          '${safetyVersion != null ? '（原本機現況已先備份至 $safetyVersion）' : ''}。'
          '雲端主備份未自動覆寫。');
    }
  }

  Future<void> _run(String action) async {
    if (_busy) return;
    final cancellation = RequestCancellation();
    _request = cancellation;
    setState(() {
      _busy = true;
      _status = '連線中…';
    });
    try {
      final client = WebDavClient(
          url: _url.text,
          username: _user.text.trim(),
          password: _pass.text,
          allowLocalHttp: _localHttp,
          cancellation: cancellation);
      final fileName = _file.text.trim();
      final local = LibraryData.fromJson(
          jsonDecode(jsonEncode(widget.library().toJson())) as Map);
      final original = canonical(local.toJson());
      if (_encrypt && _encPass.text.length < BackupCrypto.minPasswordLength && action == 'upload') {
        throw const FormatException('已勾選雲端端對端加密，請先輸入至少 ${BackupCrypto.minPasswordLength} 個字元的加密密碼');
      }
      local.settings['webdav'] = _config();
      if (action == 'test') {
        final message = await client.testConnection();
        if (mounted) setState(() => _status = message);
        return;
      }
      if (action == 'history') {
        await _browseHistory(client, local, original, cancellation);
        return;
      }
      final source = await client.inspect(fileName: fileName);
      if (!mounted) return;
      if (action == 'download' && !source.exists) {
        setState(() => _status = '雲端尚無這個備份檔案');
        return;
      }
      final remote = source.exists
          ? await _parseRemotePayload(source.data!)
          : LibraryData();
      if (remote == null || !mounted) return;
      final target = '${client.target(fileName)}|${_user.text.trim()}';
      final baselines = Map<String, dynamic>.from(
          local.settings['syncBaselines'] as Map? ?? {});
      final rawBase = baselines[target];
      final base = rawBase is Map ? LibraryData.fromJson(rawBase) : null;
      final merged = await _preview(local, remote, source.exists ? base : null,
          source, action == 'upload');
      if (merged == null || !mounted) return;
      if (canonical(widget.library().toJson()) != original) {
        throw SyncConflict('本機資料已改變，請重新比對。');
      }
      cancellation.check();
      String message;
      if (action == 'upload') {
        if (_encrypt && mounted) {
          setState(() => _status = '正在以 AES-256-GCM 加密備份並上傳…');
        }
        final payload = await prepareWebDavPayload(
          merged.backup(),
          encrypt: _encrypt,
          encryptPassword: _encPass.text,
        );
        cancellation.check();
        final outcome =
            await client.upload(payload, source, fileName: fileName);
        message = _encrypt
            ? '${outcome.message}\n（已採用 AES-256-GCM 端對端加密，雲端僅保存密文）'
            : outcome.message;
        if (!outcome.published) {
          cancellation.check();
          if (!await widget.save(PersonalData.markBackup(local, local, 'uploaded'), original)) {
            throw StateError('$message\n本機設定未寫入，請重新比對。');
          }
          if (mounted) setState(() => _status = message);
          return;
        }
      } else {
        message = '下載合併完成';
      }
      // 下載後的基準是遠端原狀；尚未上傳的本機修改下次仍會被辨識。
      final baseline = action == 'upload' ? merged : remote;
      baselines[target] = {
        ...baseline.toJson(),
        'settings': LibraryData.shareableSettings(baseline.settings)
      };
      while (baselines.length > 4) {
        baselines.remove(baselines.keys.first);
      }
      merged.settings['syncBaselines'] = baselines;
      cancellation.check();
      final toSave = action == 'upload' ? PersonalData.markBackup(merged, merged, 'uploaded') : merged;
      if (!await widget.save(toSave, original)) {
        throw StateError(action == 'upload'
            ? '$message\n本機未套用同步結果，請重新比對。'
            : '本機未套用下載結果，請重新比對。');
      }
      if (mounted) setState(() => _status = message);
    } catch (e) {
      if (mounted) setState(() => _status = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
      if (_request == cancellation) _request = null;
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('WebDAV 雲端備份與同步'),
        content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: _url,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                      labelText: 'WebDAV 網址', hintText: 'https://…/dav/')),
              TextField(
                  controller: _user,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: '帳號')),
              TextField(
                  controller: _pass,
                  enabled: !_busy,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: '應用程式專用密碼')),
              TextField(
                  controller: _file,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: '遠端檔名')),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('端對端加密上傳（AES-256-GCM）'),
                  subtitle: const Text(
                      '上傳雲端主檔與歷史快照前先加密，與 App／PWA 密碼備份格式互通',
                      style: TextStyle(fontSize: 11)),
                  value: _encrypt,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _encrypt = v)),
              if (_encrypt || _encPass.text.isNotEmpty)
                TextField(
                    controller: _encPass,
                    enabled: !_busy,
                    obscureText: _obscureEnc,
                    decoration: InputDecoration(
                        labelText: '雲端備份加密密碼（至少 ${BackupCrypto.minPasswordLength} 字元）',
                        helperText: '僅保存在本機安全憑證區，不隨備份匯出；忘記密碼將無法解密雲端檔',
                        helperMaxLines: 2,
                        suffixIcon: IconButton(
                          tooltip: _obscureEnc ? '顯示密碼' : '隱藏密碼',
                          icon: Icon(_obscureEnc
                              ? Icons.visibility
                              : Icons.visibility_off),
                          onPressed: () =>
                              setState(() => _obscureEnc = !_obscureEnc),
                        ))),
              CheckboxListTile(
                  title: const Text('允許私人區網 HTTP（帳密與備份未加密傳輸）'),
                  value: _localHttp,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _localHttp = v == true)),
              SwitchListTile(
                  key: const ValueKey('webdav-auto-check-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('開 App 時自動檢查雲端'),
                  subtitle: const Text('雲端有本機還沒合併的變動時提示；只比對，不會自動上傳或下載',
                      style: TextStyle(fontSize: 11)),
                  value: _autoCheck,
                  onChanged: _busy ? null : _setAutoCheck),
              CheckboxListTile(
                  title: const Text('一併採用雲端門派與顯示設定'),
                  value: _restoreSettings,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _restoreSettings = v == true)),
              if (_busy) const LinearProgressIndicator(),
              if (_status.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: SelectableText(_status)),
              Wrap(spacing: 8, children: [
                TextButton(
                    onPressed: _busy ? null : () => _run('test'),
                    child: const Text('測試連線')),
                FilledButton(
                    onPressed: _busy ? null : () => _run('upload'),
                    child: const Text('比對並上傳')),
                OutlinedButton(
                    onPressed: _busy ? null : () => _run('download'),
                    child: const Text('下載並比對')),
                OutlinedButton(
                    onPressed: _busy ? null : () => _run('history'),
                    child: const Text('瀏覽歷史版本')),
                if (_busy)
                  TextButton(
                      onPressed: () => _request?.cancel(),
                      child: const Text('取消連線')),
              ]),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('關閉'))
        ],
      );
}
