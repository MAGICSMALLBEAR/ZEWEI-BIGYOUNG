import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'device_services.dart';
import 'voice_birth_parser.dart';

/// 語音生辰輸入回傳資料
class VoiceBirthOutput {
  final DateTime date;
  final TimeOfDay time;
  final String gender;
  final String rawText;
  final String language;

  VoiceBirthOutput({
    required this.date,
    required this.time,
    required this.gender,
    required this.rawText,
    required this.language,
  });
}

class VoiceBirthDialog extends StatefulWidget {
  final String initialGender;

  const VoiceBirthDialog({super.key, this.initialGender = '男'});

  static Future<VoiceBirthOutput?> show(BuildContext context, {String initialGender = '男'}) {
    return showDialog<VoiceBirthOutput>(
      context: context,
      builder: (_) => VoiceBirthDialog(initialGender: initialGender),
    );
  }

  @override
  State<VoiceBirthDialog> createState() => _VoiceBirthDialogState();
}

class _VoiceBirthDialogState extends State<VoiceBirthDialog> {
  final _textController = TextEditingController();
  String _selectedLang = '國語'; // '國語', '台語', '英文'
  bool _isListening = false;
  BirthParseResult? _parseResult;

  final Map<String, String> _langCodes = {
    '國語': 'zh-TW',
    '台語': 'nan-TW',
    '英文': 'en-US',
  };

  final List<Map<String, String>> _samplePhrases = [
    {
      'lang': '國語',
      'label': '國語：民國79年7月12日清晨4點56分 男',
      'text': '民國七十九年七月十二日早上四點五十六分 男',
    },
    {
      'lang': '國語',
      'label': '國語：西元1985年10月28日下午3點半 女',
      'text': '西元一九八五年十月二十八號 下午三點半 女',
    },
    {
      'lang': '台語',
      'label': '台語：千九百九十年七月十二下晡四點五十六 查某',
      'text': '千九百九十年七月十二下晡四點五十六 查某',
    },
    {
      'lang': '台語',
      'label': '台語：民國七十九年十月二十八透早四點 查埔',
      'text': '民國七十九年十月二十八透早四點 查埔',
    },
    {
      'lang': '台語',
      'label': '台語：1990年7月12號 下晝4點56分 查某',
      'text': '1990年7月12號 下晝4點56分 查某',
    },
    {
      'lang': '英文',
      'label': '英文：July 12 1990 at 4:56 AM Male',
      'text': 'July 12 1990 at 4:56 AM Male',
    },
    {
      'lang': '英文',
      'label': '英文：October 28th 1985 3:30 pm female',
      'text': 'October 28th 1985 3:30 pm female',
    },
    {
      'lang': '英文',
      'label': '英文：12 July 1990 4 56 am male',
      'text': '12 July 1990 4 56 am male',
    },
  ];

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _onTextChange(String text) {
    if (text.trim().isEmpty) {
      setState(() {
        _parseResult = null;
      });
      return;
    }
    final prefCode = _selectedLang == '英文'
        ? 'en'
        : (_selectedLang == '台語' ? 'tw' : 'zh');
    final res = VoiceBirthParser.parse(text, preferredLang: prefCode);
    setState(() {
      _parseResult = res;
    });
  }

  Future<void> _startVoiceRecognition() async {
    setState(() {
      _isListening = true;
    });

    try {
      final code = _langCodes[_selectedLang] ?? 'zh-TW';
      final prompt = _selectedLang == '英文'
          ? 'Please speak birth year, month, day, time and gender (e.g. July 12 1990 at 4:56 AM Male)'
          : (_selectedLang == '台語'
              ? '請以台語講出出生年、月、日、時間佮性別（例如：千九百九十年七月十二下晡四點五十六 查某）'
              : '請以國語說出出生年、月、日、時間與性別（例如：民國七十九年七月十二日 下午四點五十六分 男）');
      final text = await DeviceServices.recognizeSpeech(
        language: code,
        prompt: prompt,
      );

      if (mounted && text != null && text.trim().isNotEmpty) {
        _textController.text = text;
        _onTextChange(text);
      }
    } on MissingPluginException {
      _showError('此平台不支援語音輸入，請直接在下方輸入文字。');
    } on PlatformException catch (e) {
      _showError(e.message ?? '語音辨識失敗（${e.code}）');
    } finally {
      if (mounted) {
        setState(() {
          _isListening = false;
        });
      }
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _applySample(Map<String, String> sample) {
    setState(() {
      _selectedLang = sample['lang']!;
      _textController.text = sample['text']!;
    });
    _onTextChange(sample['text']!);
  }

  void _submit() {
    final res = _parseResult;
    if (res == null || !res.isValid) return;

    final output = VoiceBirthOutput(
      date: DateTime(res.year!, res.month!, res.day!),
      time: TimeOfDay(hour: res.hour ?? 12, minute: res.minute ?? 0),
      gender: res.gender,
      rawText: _textController.text,
      language: res.languageDetected,
    );

    Navigator.of(context).pop(output);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isValid = _parseResult != null && _parseResult!.isValid;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.mic, color: Colors.amber.shade900, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '語音輸入出生生辰',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '支援國語、台語（閩南語）、英文自然口語識別',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 語言選擇切換 Segment
              Row(
                children: [
                  const Text('辨識語言：', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(width: 8),
                  Wrap(
                    spacing: 6,
                    children: ['國語', '台語', '英文'].map((lang) {
                      final selected = _selectedLang == lang;
                      return ChoiceChip(
                        label: Text(lang),
                        selected: selected,
                        onSelected: (val) {
                          if (val) {
                            setState(() {
                              _selectedLang = lang;
                              if (_textController.text.isNotEmpty) {
                                _onTextChange(_textController.text);
                              }
                            });
                          }
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 麥克風大按鈕與狀態
              Center(
                child: Column(
                  children: [
                    InkWell(
                      onTap: _isListening ? null : _startVoiceRecognition,
                      borderRadius: BorderRadius.circular(40),
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isListening
                              ? Colors.red.shade400
                              : theme.colorScheme.primary,
                          boxShadow: [
                            BoxShadow(
                              color: (_isListening ? Colors.red : theme.colorScheme.primary)
                                  .withValues(alpha: 0.35),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isListening ? Icons.hearing : Icons.mic,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isListening
                          ? '正在聆聽中，請說出生辰...'
                          : '點擊麥克風開始說話（或直接在下方打字/點範例）',
                      style: TextStyle(
                        fontSize: 12,
                        color: _isListening ? Colors.red.shade700 : Colors.black54,
                        fontWeight: _isListening ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 文字輸入與校正框
              TextField(
                controller: _textController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: '辨識或輸入文本',
                  hintText: '例如：「民國七十九年七月十二日早上四點五十六分 男」',
                  suffixIcon: _textController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _textController.clear();
                            _onTextChange('');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onChanged: _onTextChange,
              ),
              const SizedBox(height: 8),

              // 快速試聽/測試範例
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('快速測試範例文句：', style: TextStyle(fontSize: 11, color: Colors.black54)),
              ),
              const SizedBox(height: 4),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _samplePhrases.map((sample) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        avatar: Icon(
                          sample['lang'] == '英文'
                              ? Icons.language
                              : (sample['lang'] == '台語' ? Icons.record_voice_over : Icons.mic_none),
                          size: 14,
                        ),
                        label: Text(sample['label']!, style: const TextStyle(fontSize: 11)),
                        onPressed: () => _applySample(sample),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),

              // 解析結果卡片
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isValid ? Colors.green.shade50 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isValid ? Colors.green.shade300 : Colors.grey.shade300,
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isValid ? Icons.check_circle : Icons.info_outline,
                              color: isValid ? Colors.green.shade700 : Colors.grey.shade600,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isValid ? '生辰解析成功' : '生辰解析狀態',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isValid ? Colors.green.shade900 : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (_parseResult != null) ...[
                          Text(
                            _parseResult!.summary,
                            style: TextStyle(
                              fontSize: 13,
                              color: isValid ? Colors.black87 : Colors.red.shade800,
                            ),
                          ),
                          if (isValid) ...[
                            const SizedBox(height: 4),
                            Text(
                              '• 公曆日期：${_parseResult!.year} 年 ${_parseResult!.month} 月 ${_parseResult!.day} 日\n'
                              '• 出生時間：${_parseResult!.timeString}\n'
                              '• 性別造命：${_parseResult!.gender}命\n'
                              '• 偵測語言：${_parseResult!.languageDetected}',
                              style: const TextStyle(fontSize: 12, color: Colors.black87, height: 1.4),
                            ),
                          ],
                        ] else ...[
                          const Text(
                            '請使用語音辨識或在上方輸入生辰語句，系統將即時解析為紫微斗數排盤參數。',
                            style: TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 底部按鈕
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: isValid ? _submit : null,
                    icon: const Icon(Icons.done, size: 18),
                    label: const Text('套用至命盤'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
