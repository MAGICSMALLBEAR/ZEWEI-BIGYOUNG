import 'package:material_ui/material_ui.dart';
import 'library_data.dart';
import 'personal_data.dart';

class BackupStatusCard extends StatelessWidget {
  const BackupStatusCard(
      {super.key,
      required this.data,
      required this.onBackup,
      required this.onReminder,
      this.onEncryptedBackup});
  final LibraryData data;
  final VoidCallback onBackup;
  final VoidCallback? onEncryptedBackup;
  final ValueChanged<bool> onReminder;
  String time(String? text) => text == null
      ? '尚無紀錄'
      : DateTime.tryParse(text)?.toLocal().toString().split('.').first ?? text;
  @override
  Widget build(BuildContext context) {
    final s = PersonalData.status(data);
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
            ])));
  }
}
