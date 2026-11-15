part of 'main.dart';

extension _ReportFeatures on _ChartPageState {
  Future<void> _exportTopic(tp.TopicReport report, Kb kb, String mode) async {
    final text = topicReportText(report, kb, _chart!, _currentInput(),
        privacy: _privacyMode);
    final name = 'ziwei-${report.id}-${report.year}${report.scope == '流年' ? '' : '-${report.scope == '大限' ? 'decade' : 'month'}'}';
    try {
      if (mode == 'text') {
        if (await DeviceServices.saveText('$name.txt', text, mime: 'text/plain')) {
          _message('主題報告已儲存');
        }
      } else if (mode == 'pdf') {
        if (await DeviceServices.savePdf('$name.pdf', text)) {
          _message('PDF 報告已儲存');
        }
      } else {
        final path = await DeviceServices.createPdf(text);
        if (path != null) {
          await SharePlus.instance.share(ShareParams(files: [XFile(path)],
              text: '${report.title} ${report.year}'));
        }
      }
    } on MissingPluginException {
      if (mode == 'text') {
        final dir = await getTemporaryDirectory();
        final file = await File('${dir.path}/$name.txt').writeAsString(text);
        await SharePlus.instance.share(ShareParams(files: [XFile(file.path)],
            text: '${report.title} ${report.year}'));
      } else {
        _message('此平台尚未提供 PDF 產生器；Android、iOS 可直接儲存與分享 PDF。');
      }
    } catch (e) {
      _message('報告未匯出：$e');
    }
  }
}
