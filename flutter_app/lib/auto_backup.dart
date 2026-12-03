import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'backup_crypto.dart';
import 'library_data.dart';
import 'sync_plan.dart' show canonical;

const autoBackupIntervalDays = 7;
const autoBackupMaxKeep = 5;
const autoBackupDirName = 'auto_backups';

class AutoBackupEntry {
  const AutoBackupEntry({
    required this.fileName,
    required this.createdAt,
    required this.bytes,
    this.recordsCount,
  });

  final String fileName;
  final DateTime createdAt;
  final int bytes;
  final int? recordsCount;
}

/// 每週本機自動加密快照管理（AES-256-GCM，保留最近 N 份）。
/// 密碼僅保存在 OS 憑證區（CredentialStore `auto_backup_pass`），不進明文資料檔或備份 JSON。
class AutoBackupManager {
  AutoBackupManager(this.directory);

  final String directory;

  static final _validNameRe =
      RegExp(r'^ziwei_auto_(\d{4})(\d{2})(\d{2})_(\d{2})(\d{2})(\d{2})(?:_(\d+))?\.enc\.json$');

  String get _folderPath => '$directory${Platform.pathSeparator}$autoBackupDirName';

  static String contentHash(LibraryData data) {
    final payload = canonical({
      ...data.toJson(),
      'settings': LibraryData.shareableSettings(data.settings),
    });
    final digest = BackupCrypto.sha256(Uint8List.fromList(utf8.encode(payload)));
    return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static bool hasUserData(LibraryData data) =>
      data.records.isNotEmpty ||
      data.events.isNotEmpty ||
      data.snapshots.isNotEmpty ||
      data.divinations.isNotEmpty ||
      data.learning.isNotEmpty ||
      data.partners.isNotEmpty ||
      data.assessments.isNotEmpty ||
      data.places.isNotEmpty;

  static bool shouldRun(
    LibraryData data, {
    DateTime? now,
    int intervalDays = autoBackupIntervalDays,
  }) {
    final cfg = data.settings[LibraryData.autoBackupSetting];
    if (cfg is! Map || cfg['enabled'] != true) return false;
    final pass = cfg['pass'];
    if (pass is! String || pass.length < BackupCrypto.minPasswordLength) {
      return false;
    }
    if (!hasUserData(data)) return false;
    final hash = contentHash(data);
    if (cfg['lastHash'] == hash) return false;
    final lastAt = DateTime.tryParse('${cfg['lastAt'] ?? ''}');
    if (lastAt == null) return true;
    final cur = (now ?? DateTime.now()).toUtc();
    return cur.difference(lastAt.toUtc()).inDays >= intervalDays;
  }

  static DateTime? _parseTimestamp(String name) {
    final m = _validNameRe.firstMatch(name);
    if (m == null) return null;
    return DateTime.utc(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
      int.parse(m.group(4)!),
      int.parse(m.group(5)!),
      int.parse(m.group(6)!),
    );
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  Future<AutoBackupEntry> createSnapshot(
    LibraryData data,
    String password, {
    DateTime? now,
    int keep = autoBackupMaxKeep,
    int iterations = BackupCrypto.defaultIterations,
  }) async {
    if (password.length < BackupCrypto.minPasswordLength) {
      throw const BackupCryptoException(
        '請輸入至少 ${BackupCrypto.minPasswordLength} 個字元的備份密碼',
        kind: 'invalidPassword',
      );
    }
    final ts = (now ?? DateTime.now()).toUtc();
    final encrypted = await BackupCrypto.encryptBackupAsync(
      data.backup(),
      password,
      iterations: iterations,
    );
    final dir = Directory(_folderPath);
    await dir.create(recursive: true);
    final stamp =
        '${ts.year}${_two(ts.month)}${_two(ts.day)}_${_two(ts.hour)}${_two(ts.minute)}${_two(ts.second)}';
    var fileName = 'ziwei_auto_$stamp.enc.json';
    var suffix = 1;
    while (await File('$_folderPath${Platform.pathSeparator}$fileName').exists()) {
      fileName = 'ziwei_auto_${stamp}_${suffix++}.enc.json';
    }
    final target = File('$_folderPath${Platform.pathSeparator}$fileName');
    final temp = File('${target.path}.tmp');
    await temp.writeAsString(encrypted, flush: true);
    await temp.rename(target.path);

    final bytes = await target.length();
    await _prune(keep);

    return AutoBackupEntry(
      fileName: fileName,
      createdAt: ts,
      bytes: bytes,
      recordsCount: data.records.length,
    );
  }

  Future<void> _prune(int keep) async {
    if (keep < 1) return;
    final list = await listSnapshots();
    for (final old in list.skip(keep)) {
      await deleteSnapshot(old.fileName);
    }
  }

  Future<List<AutoBackupEntry>> listSnapshots({Map<String, dynamic>? meta}) async {
    final dir = Directory(_folderPath);
    if (!await dir.exists()) return const [];
    final entries = <AutoBackupEntry>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!_validNameRe.hasMatch(name)) continue;
      final stat = await entity.stat();
      final ts = _parseTimestamp(name) ?? stat.modified.toUtc();
      final recCount = meta?[name] is Map ? meta![name]['records'] as int? : null;
      entries.add(AutoBackupEntry(
        fileName: name,
        createdAt: ts,
        bytes: stat.size,
        recordsCount: recCount,
      ));
    }
    entries.sort((a, b) {
      final cmp = b.createdAt.compareTo(a.createdAt);
      return cmp != 0 ? cmp : b.fileName.compareTo(a.fileName);
    });
    return entries;
  }

  File _checkedFile(String fileName) {
    if (!_validNameRe.hasMatch(fileName)) {
      throw const FormatException('無效的自動快照檔名');
    }
    return File('$_folderPath${Platform.pathSeparator}$fileName');
  }

  Future<String> readSnapshot(String fileName) async => _checkedFile(fileName).readAsString();

  Future<void> deleteSnapshot(String fileName) async {
    final f = _checkedFile(fileName);
    if (await f.exists()) await f.delete();
  }
}
