import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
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

  /// Windows 改用系統語音輸入（Win+H）；預設依執行平台，測試可指定
  final bool? windowsVoiceTyping;

  const VoiceBirthDialog({super.key, this.initialGender = '男', this.windowsVoiceTyping});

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
  final _textFocus = FocusNode();
  String _selectedLang = '國語'; // '國語', '台語', '英文'
  bool _isListening = false;

  /// Windows 語音輸入已開啟（辨識文字直接打進文字框，沒有結束回呼，只顯示提示）
  bool _winVoiceOn = false;
  String _lastParsed = '';

  bool get _useWindowsVoice => widget.windowsVoiceTyping ?? Platform.isWindows;

  @override
  void initState() {
    super.initState();
    // Windows 語音輸入不一定觸發 onChanged：文字有變就重新解析
    _textController.addListener(() {
      if (_textController.text != _lastParsed) _onTextChange(_textController.text);
    });
  }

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
    _textFocus.dispose();
    super.dispose();
  }

  void _onTextChange(String text) {
    _lastParsed = text;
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

  /// Windows：游標放進文字框後開啟系統語音輸入（Win+H）
  Future<void> _startWindowsVoiceTyping() async {
    if (_selectedLang == '台語') {
      _showError('Windows 語音輸入不支援台語，請改用國語說，或直接在下方輸入文字。');
      return;
    }
    _textFocus.requestFocus();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    try {
      final ok = await DeviceServices.startVoiceTyping();
      if (!mounted) return;
      if (ok) {
        setState(() => _winVoiceOn = true);
      } else {
        _showError('無法開啟 Windows 語音輸入，請點文字框後自行按 Win＋H。');
      }
    } on MissingPluginException {
      _showError('請點文字框後按 Win＋H 使用 Windows 語音輸入，或直接輸入文字。');
    } on PlatformException catch (e) {
      _showError(e.message ?? '無法開啟 Windows 語音輸入');
    }
  }

  Future<void> _startVoiceRecognition() async {
    if (_useWindowsVoice) {
      await _startWindowsVoiceTyping();
      return;
    }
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
    final isDark = theme.brightness == Brightness.dark;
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
                      color: isDark ? const Color(0xFF4A3810) : Colors.amber.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.mic, color: isDark ? const Color(0xFFFFD54F) : Colors.amber.shade900, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '語音輸入出生生辰',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '支援國語、台語（閩南語）、英文自然口語識別',
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '關閉',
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
                              ? dk(Colors.red.shade400)
                              : theme.colorScheme.primary,
                          boxShadow: [
                            BoxShadow(
                              color: (_isListening ? dk(Colors.red) : theme.colorScheme.primary)
                                  .withValues(alpha: 0.35),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isListening ? Icons.hearing : Icons.mic,
                          color: dk(Colors.white),
                          size: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isListening
                          ? '正在聆聽中，請說出生辰...'
                          : _useWindowsVoice
                              ? '點擊麥克風開啟 Windows 語音輸入（或直接在下方打字/點範例）'
                              : '點擊麥克風開始說話（或直接在下方打字/點範例）',
                      style: TextStyle(
                        fontSize: 12,
                        color: _isListening
                            ? (isDark ? Colors.redAccent.shade100 : Colors.red.shade700)
                            : (isDark ? Colors.white70 : Colors.black54),
                        fontWeight: _isListening ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (_useWindowsVoice && _winVoiceOn)
                Container(
                  key: const ValueKey('vb-win-hint'),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF2A2440) : const Color(0xFFF3E5F5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Windows 語音輸入已開啟：請直接說出生辰，文字會打進下方欄位並自動解析；說完按 Esc 或點語音列的麥克風關閉。\n'
                    '沒有反應時：輸入法請切到中文（說英文時切到英文），並到「設定 → 隱私權與安全性 → 麥克風」允許桌面應用程式使用麥克風。',
                    style: TextStyle(fontSize: 11.5, height: 1.45, color: isDark ? Colors.white70 : const Color(0xFF4A148C)),
                  ),
                ),

              // 文字輸入與校正框
              TextField(
                key: const ValueKey('vb-text'),
                focusNode: _textFocus,
                controller: _textController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: '辨識或輸入文本',
                  hintText: '例如：「民國七十九年七月十二日早上四點五十六分 男」',
                  suffixIcon: _textController.text.isNotEmpty
                      ? IconButton(
                          tooltip: '清除',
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
              Align(
                alignment: Alignment.centerLeft,
                child: Text('快速測試範例文句：', style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black54)),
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
                    color: isValid
                        ? (isDark ? const Color(0xFF1B3824) : Colors.green.shade50)
                        : (isDark ? const Color(0xFF28282E) : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isValid
                          ? (isDark ? const Color(0xFF2E7D32) : Colors.green.shade300)
                          : (isDark ? const Color(0xFF3E3E48) : Colors.grey.shade300),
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
                              color: isValid
                                  ? (isDark ? Colors.greenAccent : Colors.green.shade700)
                                  : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isValid ? '生辰解析成功' : '生辰解析狀態',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isValid
                                    ? (isDark ? Colors.greenAccent : Colors.green.shade900)
                                    : (isDark ? Colors.white : Colors.black87),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (_parseResult != null) ...[
                          Text(
                            _parseResult!.diagnosticMessage,
                            style: TextStyle(
                              fontSize: 13,
                              color: isValid
                                  ? (isDark ? Colors.white : Colors.black87)
                                  : (isDark ? Colors.redAccent.shade100 : Colors.red.shade800),
                            ),
                          ),
                          if (isValid) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF14281A) : const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '• 公曆日期：${_parseResult!.year} 年 ${_parseResult!.month} 月 ${_parseResult!.day} 日\n'
                                '• 出生時間：${_parseResult!.timeString}\n'
                                '• 性別造命：${_parseResult!.gender}命\n'
                                '• 偵測語言：${_parseResult!.languageDetected}',
                                style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87, height: 1.4),
                              ),
                            ),
                          ] else if (_parseResult!.rawText.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _statusChip('年', _parseResult!.year != null ? '${_parseResult!.year}年' : '缺年', _parseResult!.year != null, isDark),
                                _statusChip('月', _parseResult!.month != null ? '${_parseResult!.month}月' : '缺月', _parseResult!.month != null, isDark),
                                _statusChip('日', _parseResult!.day != null ? '${_parseResult!.day}日' : '缺日', _parseResult!.day != null, isDark),
                                _statusChip('時', _parseResult!.hour != null ? _parseResult!.timeString : '預設 12:00', true, isDark),
                                _statusChip('性別', '${_parseResult!.gender}命', true, isDark),
                              ],
                            ),
                          ],
                        ] else ...[
                          Text(
                            '請使用語音辨識或在上方輸入生辰語句，系統將即時解析為紫微斗數排盤參數。',
                            style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54),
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
                    label: Text(isValid ? '套用至命盤' : '請先補齊生辰'),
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

  Widget _statusChip(String label, String val, bool ok, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: ok
            ? (isDark ? const Color(0xFF1B3824) : const Color(0xFFE8F5E9))
            : (isDark ? const Color(0xFF381B1B) : const Color(0xFFFFEBEE)),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: ok
              ? (isDark ? const Color(0xFF2E7D32) : const Color(0xFFA5D6A7))
              : (isDark ? const Color(0xFF8B2020) : const Color(0xFFFFCDD2)),
        ),
      ),
      child: Text(
        '$label: $val',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: ok
              ? (isDark ? Colors.greenAccent : const Color(0xFF2E7D32))
              : (isDark ? Colors.redAccent : const Color(0xFFC62828)),
        ),
      ),
    );
  }
}
