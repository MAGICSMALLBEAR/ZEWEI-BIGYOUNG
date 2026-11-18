import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'library_data.dart';
import 'network_request.dart';
import 'sync_plan.dart';
import 'webdav_sync.dart';
import 'personal_data.dart';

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
  late final TextEditingController _url, _user, _pass;
  final _file = TextEditingController(text: 'ziwei-backup.json');
  RequestCancellation? _request;
  bool _busy = false, _localHttp = false, _restoreSettings = false;
  String _status = '';
  @override
  void initState() {
    super.initState();
    final config = widget.library().settings['webdav'] as Map? ?? {};
    _url = TextEditingController(text: config['url'] as String? ?? '');
    _user = TextEditingController(text: config['user'] as String? ?? '');
    _pass = TextEditingController(text: config['pass'] as String? ?? '');
    _localHttp = config['allowLocalHttp'] == true;
  }

  @override
  void dispose() {
    _request?.cancel();
    for (final c in [_url, _user, _pass, _file]) {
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
      local.settings['webdav'] = {
        'url': _url.text.trim(),
        'user': _user.text.trim(),
        'pass': _pass.text,
        'allowLocalHttp': _localHttp
      };
      if (action == 'test') {
        final message = await client.testConnection();
        if (mounted) setState(() => _status = message);
        return;
      }
      final source = await client.inspect(fileName: fileName);
      if (!mounted) return;
      if (action == 'download' && !source.exists) {
        setState(() => _status = '雲端尚無這個備份檔案');
        return;
      }
      final remote =
          source.exists ? LibraryData.parseBackup(source.data!) : LibraryData();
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
        final outcome =
            await client.upload(merged.backup(), source, fileName: fileName);
        message = outcome.message;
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
              CheckboxListTile(
                  title: const Text('允許私人區網 HTTP（帳密與備份未加密傳輸）'),
                  value: _localHttp,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _localHttp = v == true)),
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
