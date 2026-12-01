/// 開 App 時自動檢查 WebDAV 雲端備份（只比對、不寫入、不上傳）。
///
/// 設定存在 settings['webdav']['autoCheck']（預設關閉，在「WebDAV 雲端備份與同步」對話框切換）。
/// 雲端有本機還沒合併的變動時，由呼叫端提示使用者開同步對話框下載合併；連不上時不打擾。
/// PWA 沒有 WebDAV 同步，這項只在 App。
library;

import 'backup_crypto.dart';
import 'library_data.dart';
import 'sync_plan.dart';
import 'webdav_sync.dart';

class WebDavAutoCheckResult {
  const WebDavAutoCheckResult({required this.changes, this.modified, this.firstSync = false, this.note});

  /// 雲端相對於上次同步（沒有基準時相對於本機）有幾項不同
  final int changes;

  /// 雲端檔案時間（伺服器有提供時）
  final String? modified;

  /// 這台裝置還沒和這個雲端檔同步過
  final bool firstSync;

  /// 無法比對的原因（例如雲端已加密卻沒存密碼）；有值時 changes 無意義
  final String? note;
}

/// 自動檢查是否開啟（且已填網址）
bool webDavAutoCheckOn(Map<String, dynamic> settings) {
  final dav = settings[LibraryData.webdavSetting];
  return dav is Map && dav['autoCheck'] == true && (dav['url'] as String? ?? '').trim().isNotEmpty;
}

/// 雲端備份相對於上次同步的基準有幾項不同；沒有基準（沒同步過）時改和本機比
int remoteChangeCount(LibraryData local, LibraryData remote, LibraryData? base) =>
    SyncPlan(base ?? local, remote).differences.length;

/// 檢查一次；沒開啟、雲端沒有檔案時回傳 null。網路或伺服器錯誤照常丟出，由呼叫端決定要不要顯示。
Future<WebDavAutoCheckResult?> webDavAutoCheck(
  LibraryData local, {
  String fileName = 'ziwei-backup.json',
  Duration timeout = const Duration(seconds: 15),
}) async {
  if (!webDavAutoCheckOn(local.settings)) return null;
  final dav = local.settings[LibraryData.webdavSetting] as Map;
  final user = (dav['user'] as String? ?? '').trim();
  final client = WebDavClient(
    url: dav['url'] as String,
    username: user,
    password: dav['pass'] as String? ?? '',
    allowLocalHttp: dav['allowLocalHttp'] == true,
    timeout: timeout,
  );
  final source = await client.inspect(fileName: fileName);
  if (!source.exists) return null;
  var text = source.data!;
  if (BackupCrypto.isEncrypted(text)) {
    final pass = dav['encryptPass'] as String? ?? '';
    if (pass.length < 4) {
      return const WebDavAutoCheckResult(changes: 0, note: '雲端備份已加密，這台裝置沒有存加密密碼，無法自動比對；請開「WebDAV 雲端備份與同步」手動下載');
    }
    text = await BackupCrypto.decryptBackupAsync(text, pass);
  }
  final remote = LibraryData.parseBackup(text);
  final target = '${client.target(fileName)}|$user';
  final rawBase = (local.settings['syncBaselines'] as Map? ?? const {})[target];
  final base = rawBase is Map ? LibraryData.fromJson(rawBase) : null;
  return WebDavAutoCheckResult(
    changes: remoteChangeCount(local, remote, base),
    modified: source.modified,
    firstSync: base == null,
  );
}
