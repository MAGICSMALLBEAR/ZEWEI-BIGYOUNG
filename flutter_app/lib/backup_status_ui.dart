import 'package:material_ui/material_ui.dart';
import 'auto_backup.dart';
import 'library_data.dart';
import 'personal_data.dart';

class BackupStatusCard extends StatelessWidget {
  const BackupStatusCard(
      {super.key,
      required this.data,
      required this.onBackup,
      required this.onReminder,
      this.onEncryptedBackup,
      this.autoBackupsCount,
      this.onManageAutoBackup});
  final LibraryData data;
  final VoidCallback onBackup;
  final VoidCallback? onEncryptedBackup;
  final ValueChanged<bool> onReminder;
  final int? autoBackupsCount;
  final VoidCallback? onManageAutoBackup;
  String time(String? text) => text == null
      ? '尚無紀錄'
      : DateTime.tryParse(text)?.toLocal().toString().split('.').first ?? text;
  @override
  Widget build(BuildContext context) {
    final s = PersonalData.status(data);
    final autoCfg = data.settings[LibraryData.autoBackupSetting] as Map? ?? const {};
    final autoOn = autoCfg['enabled'] == true;
    final autoLast = autoCfg['lastAt'] as String?;
    final autoErr = autoCfg['lastError'] as String?;
    final autoCount = autoBackupsCount ?? (autoCfg['lastCount'] as int?);
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('備份狀態：${s.changed} 項尚未備份的變更',
                  key: const ValueKey('backup-status'),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('上次匯出：${time(s.exported)}\n上次雲端上傳：${time(s.uploaded)}'),
              if (s.enabled && s.overdue) const Text('有尚未備份的資料，建議匯出一份完整備份。'),
              const Text('匯出紀錄表示已交付檔案，請另外確認檔案已保存。部分命盤匯出不會重設完整備份狀態。',
                  style: TextStyle(fontSize: 12)),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('顯示備份提醒'),
                  value: s.enabled,
                  onChanged: onReminder),
              Wrap(spacing: 8, children: [
                TextButton.icon(
                    onPressed: onBackup,
                    icon: const Icon(Icons.backup),
                    label: const Text('立即完整備份')),
                if (onEncryptedBackup != null)
                  TextButton.icon(
                      onPressed: onEncryptedBackup,
                      icon: const Icon(Icons.lock_outline),
                      label: const Text('加密備份')),
              ]),
              if (onManageAutoBackup != null) ...[
                const Divider(height: 16),
                Text(
                  '每週自動加密快照：${autoOn ? '已開啟（每 $autoBackupIntervalDays 天，保留 $autoBackupMaxKeep 份）' : '未開啟'}'
                  '${autoCount == null ? '' : '・目前 $autoCount/$autoBackupMaxKeep 份'}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                if (autoLast != null)
                  Text('上次自動快照：${time(autoLast)}', style: const TextStyle(fontSize: 12)),
                if (autoErr != null && autoErr.isNotEmpty)
                  Text('自動快照失敗：$autoErr',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFB3121B))),
                const SizedBox(height: 4),
                OutlinedButton.icon(
                    key: const ValueKey('auto-backup-manage'),
                    onPressed: onManageAutoBackup,
                    icon: const Icon(Icons.history, size: 18),
                    label: Text(autoCount == null
                        ? '管理自動快照'
                        : '管理自動快照 ($autoCount/$autoBackupMaxKeep)')),
              ],
            ])));
  }
}
