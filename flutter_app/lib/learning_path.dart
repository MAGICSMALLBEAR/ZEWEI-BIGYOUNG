/// 學習路徑（U5）：入門 → 初階 → 進階，每一步連到 App 裡現成的功能，完成就打勾。
/// 路徑內容：assets/learning_path.json（PWA 用同一份 mobile/learning_path.json，check_assets 驗證兩份相同）。
/// 進度存在設定 learningPath（{步驟 id: 完成日期}），隨完整備份與 PWA 互通。
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';

const learningPathKey = 'learningPath';

class LearningStep {
  const LearningStep({required this.id, required this.title, required this.learn, required this.done, this.tool});
  final String id, title, learn, done;

  /// 對應的功能名稱（與功能選單相同）；null 表示在主畫面自己操作
  final String? tool;
}

class LearningLevel {
  const LearningLevel({required this.id, required this.title, required this.goal, required this.steps});
  final String id, title, goal;
  final List<LearningStep> steps;
}

class LearningPath {
  LearningPath(Map<String, dynamic> json)
      : note = '${(json['meta'] as Map?)?['note'] ?? ''}',
        levels = [
          for (final l in (json['levels'] as List).cast<Map<String, dynamic>>())
            LearningLevel(
              id: l['id'] as String,
              title: l['title'] as String,
              goal: l['goal'] as String,
              steps: [
                for (final s in (l['steps'] as List).cast<Map<String, dynamic>>())
                  LearningStep(
                      id: s['id'] as String,
                      title: s['title'] as String,
                      learn: s['learn'] as String,
                      done: s['done'] as String,
                      tool: s['tool'] as String?),
              ],
            ),
        ];

  final String note;
  final List<LearningLevel> levels;

  List<LearningStep> get steps => [for (final l in levels) ...l.steps];

  /// 讀出進度（只留路徑裡還存在的步驟）
  Map<String, String> progress(Object? raw) {
    final ids = {for (final s in steps) s.id};
    return {
      if (raw is Map)
        for (final e in raw.entries)
          if (ids.contains('${e.key}') && e.value != null) '${e.key}': '${e.value}',
    };
  }

  /// 切換一步的完成狀態，回傳新的進度
  Map<String, String> toggle(Object? raw, String id, DateTime now) {
    final p = progress(raw);
    if (p.containsKey(id)) {
      p.remove(id);
    } else {
      p[id] = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    }
    return p;
  }

  /// 下一步：第一個還沒完成的步驟
  LearningStep? next(Object? raw) {
    final p = progress(raw);
    for (final s in steps) {
      if (!p.containsKey(s.id)) return s;
    }
    return null;
  }
}

LearningPath? _learningPathCache;

Future<LearningPath> loadLearningPath() async {
  if (_learningPathCache != null) return _learningPathCache!;
  final raw = await rootBundle.loadString('assets/learning_path.json');
  return _learningPathCache = LearningPath(jsonDecode(raw) as Map<String, dynamic>);
}

/// 學習路徑頁：三級分段、每步可打勾與開啟對應功能
class LearningPathPage extends StatefulWidget {
  const LearningPathPage({
    super.key,
    required this.progress,
    required this.onChanged,
    required this.onOpenTool,
    required this.toolAvailable,
  });

  /// 目前的進度（設定 learningPath 的值）
  final Object? progress;
  final void Function(Map<String, String> progress) onChanged;

  /// 開啟功能；回傳 false 表示找不到該功能
  final bool Function(String tool) onOpenTool;

  /// 功能目前能不能用（例如需要先排盤）
  final bool Function(String tool) toolAvailable;

  @override
  State<LearningPathPage> createState() => _LearningPathPageState();
}

class _LearningPathPageState extends State<LearningPathPage> {
  late Object? _progress = widget.progress;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 12, height: 1.5, color: dk(const Color(0xFF8A8378)));
    final accent = dk(const Color(0xFF8A6D3B));
    return Scaffold(
      appBar: AppBar(title: const Text('學習路徑')),
      body: FutureBuilder<LearningPath>(
        future: loadLearningPath(),
        builder: (context, snap) {
          final path = snap.data;
          if (path == null) {
            return Center(child: snap.hasError ? Text('載入失敗：${snap.error}') : const CircularProgressIndicator());
          }
          final p = path.progress(_progress);
          final next = path.next(_progress);
          return ListView(
            key: const ValueKey('learning-path'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text(path.note, style: muted),
              const SizedBox(height: 8),
              Semantics(
                label: '總進度 ${p.length} / ${path.steps.length} 步',
                child: LinearProgressIndicator(value: path.steps.isEmpty ? 0 : p.length / path.steps.length),
              ),
              const SizedBox(height: 4),
              Text(
                next == null ? '全部完成，恭喜！' : '已完成 ${p.length} / ${path.steps.length} 步・下一步：${next.title}',
                key: const ValueKey('learning-path-summary'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: accent),
              ),
              for (final level in path.levels) ...[
                const SizedBox(height: 12),
                Text('${level.title}（${level.steps.where((s) => p.containsKey(s.id)).length}/${level.steps.length}）',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: accent)),
                Text(level.goal, style: muted),
                for (final s in level.steps)
                  Card(
                    key: ValueKey('learning-step-${s.id}'),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: p.containsKey(s.id),
                          title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: p.containsKey(s.id) ? Text('完成於 ${p[s.id]}', style: muted) : null,
                          onChanged: (_) {
                            final np = path.toggle(_progress, s.id, DateTime.now());
                            setState(() => _progress = np);
                            widget.onChanged(np);
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.learn, style: const TextStyle(fontSize: 13, height: 1.6)),
                            Text('做到：${s.done}', style: muted),
                            if (s.tool != null)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: Text(widget.toolAvailable(s.tool!) ? '開啟「${s.tool}」' : '「${s.tool}」需要先排盤'),
                                  onPressed: widget.toolAvailable(s.tool!) ? () => widget.onOpenTool(s.tool!) : null,
                                ),
                              ),
                          ]),
                        ),
                      ]),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
