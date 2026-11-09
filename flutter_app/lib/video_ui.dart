part of 'main.dart';

extension _VideoFeatures on _ChartPageState {
  Future<void> _playCourseVideo(int episode, String time) async {
    final parts = time.split(':').map(int.tryParse).toList();
    final seconds = parts.length == 2 && parts.every((v) => v != null)
        ? parts[0]! * 60 + parts[1]!
        : 0;
    try {
      if (await DeviceServices.playVideo(episode, seconds)) return;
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
      if (ok && !await DeviceServices.playVideo(episode, seconds)) {
        _message('所選位置沒有第 $episode 部影片，請改用「指定這部影片」。');
      }
    } catch (e) {
      _message('影片無法播放：$e');
    }
  }
}
