import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ai_providers.dart';
import 'chart_ocr_parser.dart';
import 'dark_adapt.dart';
import 'device_services.dart';
import 'image_prep.dart';
import 'network_request.dart';
import 'ziwei.dart' as zw;

/// 他家命盤匯入的結果：已核對的生辰（不校正真太陽時，與他家盤時辰一致）
class ChartOcrOutput {
  const ChartOcrOutput({required this.date, required this.time, required this.gender, this.name, this.verified = false});
  final DateTime date;
  final TimeOfDay time;
  final String gender;
  final String? name;
  final bool verified;
}

/// 他家命盤匯入：貼上他家排盤軟體的文字，或選／貼一張截圖交給 AI 照抄，核對後帶入排盤
class ChartOcrImportDialog extends StatefulWidget {
  const ChartOcrImportDialog({
    super.key,
    this.school = const zw.School(),
    this.initialText = '',
    this.ai,
    this.pickImage,
    this.clipboardImage,
  });
  final zw.School school;
  final String initialText;

  /// 目前在「AI 助教」設定的 AI 服務；null 或未設定時只能貼文字
  final AiSettings? ai;

  /// 測試用：取代原生選圖與剪貼簿圖片
  final Future<Uint8List?> Function()? pickImage, clipboardImage;

  static Future<ChartOcrOutput?> show(BuildContext context,
          {zw.School school = const zw.School(), String initialText = '', AiSettings? ai}) =>
      showDialog<ChartOcrOutput>(
        context: context,
        builder: (_) => ChartOcrImportDialog(school: school, initialText: initialText, ai: ai),
      );

  static const sample = '姓名：範例\n'
      '陽曆：1990年7月12日 04:56\n'
      '農曆：庚午年閏五月二十日 寅時\n'
      '陽男　金四局　命宮：辛巳\n'
      '命主：武曲　身主：火星';

  @override
  State<ChartOcrImportDialog> createState() => _ChartOcrImportDialogState();
}

class _ChartOcrImportDialogState extends State<ChartOcrImportDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.initialText);
  Timer? _debounce;
  ChartOcrReading? _reading;
  ChartOcrResolution? _res;
  String? _gender; // 手動選的性別
  int? _zhi; // 手動選的時辰
  bool _lateZi = false;

  /// 選好的截圖（已縮小、去中繼資料）與 AI 讀到的結果
  PreparedImage? _image;
  ChartAiReading? _ai;
  bool _aiBusy = false;
  String? _aiMessage;
  RequestCancellation? _aiRequest;

  bool get _hasClipboardImage =>
      widget.clipboardImage != null || (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows);

  @override
  void initState() {
    super.initState();
    if (widget.initialText.isNotEmpty) _update();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _aiRequest?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _update() {
    final t = _text.text;
    if (t.trim().isEmpty && _ai == null) {
      setState(() => _reading = _res = null);
      return;
    }
    var r = ChartOcrParser.parse(t);
    if (_ai != null) r = r.withAi(_ai!);
    setState(() {
      _reading = r;
      _res = ChartOcrResolver.resolve(r,
          school: widget.school, genderOverride: _gender, hourZhiOverride: _zhi, lateZiOverride: _zhi == 0 ? _lateZi : null);
    });
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _update);
  }

  void _snack(String msg) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(msg)));

  /// 貼上剪貼簿：有文字貼文字；沒有文字時（Windows）改讀剪貼簿裡的圖片
  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text ?? '';
    if (!mounted) return;
    if (t.trim().isNotEmpty) {
      _text.text = t;
      _update();
      return;
    }
    if (_hasClipboardImage && await _loadImage(widget.clipboardImage ?? DeviceServices.readClipboardImage, quiet: true)) return;
    if (mounted) _snack(_hasClipboardImage ? '剪貼簿沒有文字或圖片' : '剪貼簿沒有文字');
  }

  /// 讀入圖片（選檔或剪貼簿）並縮小；回傳是否有圖
  Future<bool> _loadImage(Future<Uint8List?> Function() source, {bool quiet = false}) async {
    Uint8List? bytes;
    try {
      bytes = await source();
    } on MissingPluginException {
      if (mounted) _snack('這個平台不支援選取圖片，請改貼文字');
      return false;
    } on PlatformException catch (e) {
      if (mounted) _snack(e.message ?? '無法讀取圖片');
      return false;
    }
    if (bytes == null || bytes.isEmpty) {
      if (!quiet && mounted) _snack('沒有選取圖片');
      return false;
    }
    try {
      final img = await prepareImageForAi(bytes);
      if (!mounted) return true;
      setState(() {
        _image = img;
        _ai = null;
        _aiMessage = null;
      });
      _update();
      return true;
    } on FormatException catch (e) {
      if (mounted) _snack(e.message);
      return false;
    }
  }

  /// 把截圖交給目前設定的 AI 服務照抄；換算與驗證仍由本機做
  Future<void> _recognize() async {
    final img = _image, ai = widget.ai;
    if (img == null || _aiBusy) return;
    final problem = ai == null ? '請先到「AI 助教 → AI 智能問答」設定 AI 服務與金鑰' : ai.problem;
    if (problem != null) {
      setState(() => _aiMessage = problem);
      return;
    }
    final request = RequestCancellation();
    setState(() {
      _aiBusy = true;
      _aiMessage = null;
      _aiRequest = request;
    });
    final reply = await AiProviders.chat(ai!, [AiMessage('user', chartAiPrompt, images: [img.aiImage])],
        json: true, temperature: 0, maxTokens: 4096, cancellation: request, timeout: const Duration(seconds: 120));
    if (!mounted || _aiRequest != request) return;
    ChartAiReading? parsed;
    String? message;
    if (reply.error) {
      message = reply.text;
    } else {
      try {
        parsed = ChartOcrParser.parseAiJson(reply.text);
        if (parsed.center.trim().isEmpty && parsed.palaceMainStars.isEmpty) {
          message = parsed.unreadable.isNotEmpty ? 'AI 沒有讀到命盤：${parsed.unreadable}' : 'AI 沒有讀到命盤資料，請換一張較清楚的截圖';
          parsed = null;
        }
      } on FormatException catch (e) {
        message = '${e.message}；AI 回覆：${reply.text.length > 200 ? '${reply.text.substring(0, 200)}…' : reply.text}';
      }
    }
    setState(() {
      _aiBusy = false;
      _aiRequest = null;
      _aiMessage = message;
      if (parsed != null) {
        _ai = parsed;
        if (parsed.center.trim().isNotEmpty) _text.text = parsed.center;
      }
    });
    _update();
  }

  void _clearImage() {
    _aiRequest?.cancel();
    setState(() {
      _image = null;
      _ai = null;
      _aiBusy = false;
      _aiRequest = null;
      _aiMessage = null;
    });
    _update();
  }

  void _submit() {
    final r = _res;
    if (r == null || !r.ready) return;
    Navigator.of(context).pop(ChartOcrOutput(
      date: r.date!,
      time: TimeOfDay(hour: r.hour!, minute: r.minute!),
      gender: r.gender!,
      name: _reading?.name,
      verified: r.verified,
    ));
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  Widget _fieldRow(String label, String? value, {bool inferred = false}) {
    final theme = Theme.of(context);
    final (tag, color) = value == null
        ? ('缺少', dk(Colors.grey.shade600))
        : inferred
            ? ('推測', dk(Colors.orange.shade800))
            : ('讀到', dk(Colors.green.shade700));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        SizedBox(width: 64, child: Text(label, style: theme.textTheme.bodySmall)),
        Expanded(child: Text(value ?? '—', style: const TextStyle(fontWeight: FontWeight.w600))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(border: Border.all(color: color), borderRadius: BorderRadius.circular(4)),
          child: Text(tag, style: TextStyle(fontSize: 11, color: color)),
        ),
      ]),
    );
  }

  Widget _checkTile(OcrCheck c) {
    final (icon, color) = switch (c.level) {
      OcrCheckLevel.ok => (Icons.check_circle_outline, dk(Colors.green.shade700)),
      OcrCheckLevel.info => (Icons.info_outline, dk(Colors.blue.shade700)),
      OcrCheckLevel.warn => (Icons.warning_amber_rounded, dk(Colors.orange.shade800)),
      OcrCheckLevel.error => (Icons.error_outline, dk(Colors.red.shade700)),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '${c.title}：', style: TextStyle(fontWeight: FontWeight.bold, color: color)),
            TextSpan(text: c.message),
          ])),
        ),
      ]),
    );
  }

  Widget _results() {
    final r = _reading!, res = _res!;
    final lunar = r.lunar?.value;
    final observed = [
      if (r.yearGz != null) '年 ${r.yearGz}',
      if (r.bureau != null) r.bureau!,
      if (r.mingZhu != null) '命主 ${r.mingZhu}',
      if (r.shenZhu != null) '身主 ${r.shenZhu}',
      if (r.mingZhi != null) '命宮在${zw.zhiChars[r.mingZhi!]}',
      if (r.shenZhi != null) '身宮在${zw.zhiChars[r.shenZhi!]}',
    ];
    final s = r.solar?.value;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('辨識結果', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      _fieldRow('國曆', s == null ? null : '${s.year}-${_two(s.month)}-${_two(s.day)}', inferred: r.solar?.inferred ?? false),
      _fieldRow('農曆', lunar?.label, inferred: r.lunar?.inferred ?? false),
      _fieldRow('時間', r.clock == null ? null : '${_two(r.clock!.value.$1)}:${_two(r.clock!.value.$2)}'),
      _fieldRow('時辰', r.hourZhi == null ? null : '${r.lateZi ? '晚子' : zw.zhiChars[r.hourZhi!.value]}時'),
      _fieldRow('性別', r.gender == null ? null : '${r.yinYang ?? ''}${r.gender!.value}', inferred: r.gender?.inferred ?? false),
      _fieldRow('盤面', observed.isEmpty ? null : observed.join('、')),
      if (r.palaceMainStars.isNotEmpty)
        _fieldRow('各宮主星',
            'AI 讀到 ${r.palaceMainStars.length} 宮、${r.palaceMainStars.values.fold<int>(0, (n, l) => n + l.length)} 顆主星（用來比對整張盤）'),
      if (r.name != null || r.place != null)
        _fieldRow('其他', [if (r.name != null) '姓名 ${r.name}', if (r.place != null) '出生地 ${r.place}'].join('、')),
      const Divider(height: 20),
      Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Text('性別'),
        for (final g in ['男', '女'])
          ChoiceChip(
            key: ValueKey('ocr-gender-$g'),
            label: Text(g),
            selected: res.gender == g,
            onSelected: (_) {
              _gender = g;
              _update();
            },
          ),
        const SizedBox(width: 12),
        const Text('時辰'),
        DropdownButton<int?>(
          key: const ValueKey('ocr-hour'),
          value: _zhi,
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('依文字')),
            for (var z = 0; z < 12; z++)
              DropdownMenuItem<int?>(value: z, child: Text('${zw.zhiChars[z]}時')),
          ],
          onChanged: (v) {
            _zhi = v;
            _update();
          },
        ),
        if (_zhi == 0)
          FilterChip(
            label: const Text('晚子時（23:00 後）'),
            selected: _lateZi,
            onSelected: (v) {
              _lateZi = v;
              _update();
            },
          ),
      ]),
      if (res.candidateZhi.isNotEmpty)
        Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('盤面反推相符：', style: TextStyle(fontSize: 12)),
          for (final z in res.candidateZhi)
            ActionChip(
              label: Text('${zw.zhiChars[z]}時'),
              onPressed: () {
                _zhi = z;
                _update();
              },
            ),
        ]),
      const SizedBox(height: 8),
      for (final c in res.checks) _checkTile(c),
      if (res.ready) ...[
        const SizedBox(height: 8),
        Text(
          '將以國曆 ${res.date!.year}-${_two(res.date!.month)}-${_two(res.date!.day)} '
          '${_two(res.hour!)}:${_two(res.minute!)} ${res.gender}命排盤（不校正真太陽時，與他家盤時辰一致）',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    ]);
  }

  /// 截圖縮圖、送去哪家 AI 的說明與「用 AI 辨識」按鈕
  Widget _imagePanel(ThemeData theme) {
    final img = _image!, ai = widget.ai;
    final label = ai?.provider.label ?? 'AI 服務';
    final noVision = ai != null && !ai.provider.supportsVision;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(border: Border.all(color: theme.dividerColor), borderRadius: BorderRadius.circular(8)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Image.memory(img.png, key: const ValueKey('ocr-thumb'), height: 120, fit: BoxFit.contain, gaplessPlayback: true),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('截圖 ${img.width}×${img.height}', style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              ai == null || ai.problem != null
                  ? '還沒設定 AI 服務：請先到「AI 助教 → AI 智能問答」填好金鑰，或改用貼上文字。'
                  : noVision
                      ? '目前選的 $label 不收圖片，請到 AI 助教改選支援看圖的服務（如 OpenAI、Claude、Gemini、OpenRouter 等）。'
                      : '按下後圖片會送到 $label（${ai.resolvedModel}）照抄文字；送出前已縮小並去除拍攝位置等中繼資料。',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              FilledButton.tonalIcon(
                key: const ValueKey('ocr-ai'),
                onPressed: _aiBusy || noVision ? null : _recognize,
                icon: _aiBusy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome, size: 18),
                label: Text(_aiBusy ? '辨識中…' : (_ai == null ? '用 AI 辨識' : '重新辨識')),
              ),
              TextButton(onPressed: _clearImage, child: const Text('移除截圖')),
            ]),
            if (_aiMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_aiMessage!, style: TextStyle(fontSize: 12, color: dk(Colors.red.shade700))),
              ),
            if (_ai != null && _aiMessage == null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('已把 AI 照抄的生辰文字填入下方，可直接修改；各宮主星會用來比對整張盤。',
                    style: TextStyle(fontSize: 12, color: dk(Colors.green.shade800))),
              ),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final res = _res;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 780),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.document_scanner_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              const Expanded(child: Text('他家命盤匯入', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              IconButton(tooltip: '關閉', icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
            ]),
            Flexible(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(
                    '貼上其他排盤軟體的生辰文字（例如中宮資料），或選一張截圖交給 AI 照抄。連同五行局、命主身主、命宮干支一起辨識，'
                    '可以用本 App 排出的盤反過來驗證有沒有看錯。',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(spacing: 4, children: [
                    OutlinedButton.icon(
                      key: const ValueKey('ocr-pick-image'),
                      onPressed: _aiBusy ? null : () => _loadImage(widget.pickImage ?? DeviceServices.readImage),
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: const Text('選擇截圖'),
                    ),
                    if (_hasClipboardImage)
                      OutlinedButton.icon(
                        key: const ValueKey('ocr-paste-image'),
                        onPressed: _aiBusy ? null : () => _loadImage(widget.clipboardImage ?? DeviceServices.readClipboardImage),
                        icon: const Icon(Icons.content_paste_go, size: 18),
                        label: const Text('貼上截圖'),
                      ),
                  ]),
                  if (_image != null) _imagePanel(theme),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('ocr-text'),
                    controller: _text,
                    minLines: 4,
                    maxLines: 7,
                    onChanged: _onChanged,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: '陽曆：1990年7月12日 04:56\n農曆：庚午年閏五月二十日 寅時\n陽男　金四局　命主：武曲　身主：火星',
                    ),
                  ),
                  Row(children: [
                    TextButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste, size: 18), label: const Text('貼上剪貼簿')),
                    TextButton(
                      onPressed: () {
                        _text.text = ChartOcrImportDialog.sample;
                        _update();
                      },
                      child: const Text('範例'),
                    ),
                    const Spacer(),
                    if (_text.text.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          _text.clear();
                          _clearImage();
                          _gender = null;
                          _zhi = null;
                          _lateZi = false;
                          _update();
                        },
                        child: const Text('清除'),
                      ),
                  ]),
                  if (_reading != null && res != null)
                    _results()
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('貼上文字或用 AI 辨識截圖後，會即時顯示辨識結果與驗證', textAlign: TextAlign.center),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('ocr-apply'),
                style: res != null && res.hasErrors ? FilledButton.styleFrom(backgroundColor: dk(Colors.orange.shade800)) : null,
                onPressed: res != null && res.ready ? _submit : null,
                child: Text(res != null && res.hasErrors ? '仍要套用' : '套用排盤'),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
