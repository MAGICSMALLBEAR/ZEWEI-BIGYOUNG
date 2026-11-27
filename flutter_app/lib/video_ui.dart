part of 'main.dart';

extension _VideoFeatures on _ChartPageState {
  Future<void> _handleVideoSession(
      int episode,
      int fallbackSeconds,
      ({bool played, int? seconds, bool wantNote}) session,
      VoidCallback? onSaved) async {
    final pos = session.seconds ?? fallbackSeconds;
    if (session.seconds != null) _lastVideoPos[episode] = session.seconds!;
    if (!session.wantNote || !mounted) return;
    final r = await showVideoNoteDialog(context, episode, pos);
    if (r == null) return;
    final e = StudyMarks.videoNote(episode, r.seconds, r.note);
    _library.learning[e.key] = e.value;
    await _persistLibrary();
    onSaved?.call();
  }

  Future<void> _playCourseVideo(int episode, String time,
      {VoidCallback? onSaved}) async {
    final seconds = StudyMarks.parseTime(time) ?? 0;
    try {
      final session = await DeviceServices.playVideoSession(episode, seconds);
      if (session.played) {
        await _handleVideoSession(episode, seconds, session, onSaved);
        return;
      }
    } on MissingPluginException {
      _message('此平台尚未支援本機影片播放；Android、iOS 版可選取影片。');
      return;
    } catch (_) {/* 授權失效或影片已移動，重新選取。 */}
    if (!mounted) return;
    final mode = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('連結本機課程影片'),
              content: Text(
                  '選取含有「${episode.toString().padLeft(2, '0')}_…mp4」的資料夾，或單獨指定第 $episode 部影片。\n'
                  '連結後將從 $time 播放；影片保留在你選擇的位置。'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('取消')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, 'file'),
                    child: const Text('指定這部影片')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, 'folder'),
                    child: const Text('選取影片資料夾'))
              ],
            ));
    if (mode == null) return;
    try {
      final ok = mode == 'folder'
          ? await DeviceServices.chooseVideoFolder()
          : await DeviceServices.chooseVideo(episode);
      if (!ok) return;
      final session = await DeviceServices.playVideoSession(episode, seconds);
      if (!session.played) {
        _message('所選位置沒有第 $episode 部影片，請改用「指定這部影片」。');
      } else {
        await _handleVideoSession(episode, seconds, session, onSaved);
      }
    } catch (e) {
      _message('影片無法播放：$e');
    }
  }
}
