import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_lock.dart';
import 'dark_adapt.dart';

/// 全畫面啟動鎖遮罩（未解鎖前不渲染命盤與筆記，防止側看或畫面快取外洩）。
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({
    super.key,
    required this.config,
    required this.onUnlocked,
  });

  final AppLockConfig config;
  final VoidCallback onUnlocked;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final _pinCtrl = TextEditingController();
  final _throttle = AppLockThrottle();
  Timer? _tick;
  bool _busy = false;
  bool _obscure = true;
  bool _bioAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initBiometric();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _initBiometric() async {
    if (!widget.config.biometric) return;
    final ok = await BiometricService.isAvailable();
    if (!mounted) return;
    setState(() => _bioAvailable = ok);
    if (ok) {
      await _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    if (_busy || !_bioAvailable) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await BiometricService.authenticate(
        reason: '驗證身分以解鎖紫微斗數',
      );
      if (!mounted) return;
      if (ok) {
        _throttle.reset();
        widget.onUnlocked();
        return;
      }
      setState(() => _error = '未完成生物辨識驗證，請重試或改用 PIN 碼解鎖');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startCooldownTimer() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (!_throttle.isCoolingDown(DateTime.now())) {
        t.cancel();
      }
      setState(() {});
    });
  }

  Future<void> _submitPin() async {
    if (_busy) return;
    final now = DateTime.now();
    final wait = _throttle.remaining(now);
    if (wait > Duration.zero) {
      setState(() => _error = '錯誤次數過多，請於 ${wait.inSeconds + 1} 秒後再試');
      return;
    }
    final pin = _pinCtrl.text;
    if (pin.isEmpty) {
      setState(() => _error = '請輸入啟動鎖 PIN 碼');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await AppLockCrypto.verifyPinAsync(pin, widget.config.pinHash);
      if (!mounted) return;
      if (ok) {
        _throttle.reset();
        _pinCtrl.clear();
        widget.onUnlocked();
      } else {
        _pinCtrl.clear();
        final cool = _throttle.recordFailure(DateTime.now());
        if (cool > Duration.zero) {
          _startCooldownTimer();
          setState(() => _error = 'PIN 碼錯誤（已錯 ${_throttle.failures} 次），請稍候 ${cool.inSeconds} 秒再試');
        } else {
          setState(() => _error = 'PIN 碼不正確（剩餘 ${5 - _throttle.failures} 次後將暫時冷卻）');
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rem = _throttle.remaining(DateTime.now());
    final cooling = rem > Duration.zero;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline,
                          size: 48, color: dk(const Color(0xFF9C2B23))),
                      const SizedBox(height: 12),
                      const Text('紫微斗數已鎖定',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      const Text('請輸入啟動鎖 PIN 碼以檢視命盤與個人筆記',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5)),
                      const SizedBox(height: 16),
                      TextField(
                        key: const ValueKey('app-lock-pin-input'),
                        controller: _pinCtrl,
                        enabled: !_busy && !cooling,
                        obscureText: _obscure,
                        autofocus: true,
                        maxLength: AppLockCrypto.maxPinLength,
                        onSubmitted: (_) => _submitPin(),
                        decoration: InputDecoration(
                          labelText: '啟動鎖 PIN 碼',
                          counterText: '',
                          suffixIcon: IconButton(
                            tooltip: _obscure ? '顯示密碼' : '隱藏密碼',
                            icon: Icon(_obscure
                                ? Icons.visibility
                                : Icons.visibility_off),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      if (cooling)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '冷卻中，請於 ${rem.inSeconds + 1} 秒後再試',
                            key: const ValueKey('app-lock-cooldown'),
                            style: TextStyle(
                                color: dk(const Color(0xFFB3121B)), fontSize: 12.5),
                          ),
                        )
                      else if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _error!,
                            key: const ValueKey('app-lock-error'),
                            style: TextStyle(
                                color: dk(const Color(0xFFB3121B)), fontSize: 12.5),
                          ),
                        ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const ValueKey('app-lock-unlock-btn'),
                          onPressed: _busy || cooling ? null : _submitPin,
                          child: Text(_busy ? '驗證中…' : '解鎖'),
                        ),
                      ),
                      if (_bioAvailable) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const ValueKey('app-lock-bio-btn'),
                            onPressed: _busy ? null : _tryBiometric,
                            icon: const Icon(Icons.fingerprint),
                            label: const Text('使用生物辨識／系統驗證解鎖'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// App 啟動鎖設定對話框（設定／變更／關閉 PIN、背景自動鎖定時間與生物辨識開關）。
class AppLockSettingsDialog extends StatefulWidget {
  const AppLockSettingsDialog({
    super.key,
    required this.initial,
    required this.onSave,
    this.onLockNow,
  });

  final AppLockConfig initial;
  final Future<bool> Function(AppLockConfig next) onSave;
  final VoidCallback? onLockNow;

  @override
  State<AppLockSettingsDialog> createState() => _AppLockSettingsDialogState();
}

class _AppLockSettingsDialogState extends State<AppLockSettingsDialog> {
  late AppLockConfig _config;
  bool _bioSupported = false;
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _config = widget.initial;
    BiometricService.isAvailable().then((v) {
      if (mounted) setState(() => _bioSupported = v);
    });
  }

  Future<String?> _askPinDialog({
    required String title,
    required String label,
    bool confirm = false,
  }) async {
    final ctrl = TextEditingController();
    final ctrl2 = TextEditingController();
    var obscure = true;
    String? err;
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const ValueKey('app-lock-setup-pin'),
                  controller: ctrl,
                  obscureText: obscure,
                  autofocus: true,
                  maxLength: AppLockCrypto.maxPinLength,
                  decoration: InputDecoration(
                    labelText: label,
                    suffixIcon: IconButton(
                      tooltip: obscure ? '顯示密碼' : '隱藏密碼',
                      icon: Icon(
                          obscure ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => update(() => obscure = !obscure),
                    ),
                  ),
                ),
                if (confirm)
                  TextField(
                    key: const ValueKey('app-lock-setup-pin-confirm'),
                    controller: ctrl2,
                    obscureText: obscure,
                    maxLength: AppLockCrypto.maxPinLength,
                    decoration: const InputDecoration(labelText: '再次輸入確認'),
                  ),
                if (err != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(err!,
                        style: TextStyle(
                            color: dk(const Color(0xFFB3121B)), fontSize: 12)),
                  ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
              FilledButton(
                onPressed: () {
                  final v = ctrl.text;
                  final problem = AppLockCrypto.validatePin(v);
                  if (problem != null) {
                    update(() => err = problem);
                    return;
                  }
                  if (confirm && v != ctrl2.text) {
                    update(() => err = '兩次輸入的密碼不一致');
                    return;
                  }
                  Navigator.pop(ctx, v);
                },
                child: const Text('確認'),
              ),
            ],
          ),
        ),
      );
    } finally {
      ctrl.dispose();
      ctrl2.dispose();
    }
  }

  Future<bool> _verifyCurrentPin() async {
    final entered = await _askPinDialog(
      title: '驗證目前 PIN 碼',
      label: '請輸入目前的啟動鎖 PIN 碼',
    );
    if (entered == null || !mounted) return false;
    setState(() {
      _busy = true;
      _status = '正在驗證 PIN 碼…';
    });
    final ok = await AppLockCrypto.verifyPinAsync(entered, _config.pinHash);
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _status = ok ? null : '目前 PIN 碼不正確';
    });
    return ok;
  }

  Future<void> _enableOrChangePin() async {
    if (_config.isConfigured && !await _verifyCurrentPin()) return;
    if (!mounted) return;
    final pin = await _askPinDialog(
      title: _config.isConfigured ? '變更啟動鎖 PIN 碼' : '設定啟動鎖 PIN 碼',
      label: '新 PIN 碼（4–12 字元）',
      confirm: true,
    );
    if (pin == null || !mounted) return;
    setState(() {
      _busy = true;
      _status = '正在計算安全雜湊並寫入憑證區…';
    });
    try {
      final hash = await AppLockCrypto.hashPinAsync(pin);
      final next = _config.copyWith(enabled: true, pinHash: hash);
      if (await widget.onSave(next) && mounted) {
        setState(() {
          _config = next;
          _status = '已啟用並保存啟動鎖 PIN 碼';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disableLock() async {
    if (_config.isConfigured && !await _verifyCurrentPin()) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final next = _config.copyWith(enabled: false, biometric: false, pinHash: '');
      if (await widget.onSave(next) && mounted) {
        setState(() {
          _config = next;
          _status = '已關閉 App 啟動鎖並清除本機 PIN 雜湊';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _updateConfig(AppLockConfig next) async {
    setState(() => _busy = true);
    try {
      if (await widget.onSave(next) && mounted) {
        setState(() {
          _config = next;
          _status = '啟動鎖設定已更新';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _config.isConfigured;
    return AlertDialog(
      title: const Text('App 啟動鎖與隱私保護'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '開啟後，每次啟動或從背景返回超過設定時間時，需驗證 PIN 碼（或裝置生物辨識）才可瀏覽命盤、事件日誌與筆記。',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '安全範圍說明：啟動鎖僅防止他人操作本裝置時直接打開 App，不等同於磁碟整檔加密。PIN 雜湊僅存於本機安全憑證區，不隨備份匯出；跨裝置備份請另使用「密碼加密備份」或「WebDAV 端對端加密」。',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('啟用 App 啟動鎖（PIN 碼）'),
                subtitle: Text(active ? '已設定並啟用' : '尚未啟用'),
                value: active,
                onChanged: _busy
                    ? null
                    : (v) => v ? _enableOrChangePin() : _disableLock(),
              ),
              if (active) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('允許生物辨識／系統鎖屏驗證解鎖'),
                  subtitle: Text(_bioSupported
                      ? '支援指紋、臉部或系統鎖屏密碼；取消時仍可改用 PIN 碼'
                      : '此裝置目前未啟用或不支援系統生物辨識，將使用 PIN 碼解鎖'),
                  value: _config.biometric && _bioSupported,
                  onChanged: _busy || !_bioSupported
                      ? null
                      : (v) => _updateConfig(_config.copyWith(biometric: v)),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: _config.timeoutSeconds,
                  decoration: const InputDecoration(
                    labelText: '切到背景後自動重新上鎖',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    for (final s in AppLockConfig.validTimeouts)
                      DropdownMenuItem(
                        value: s,
                        child: Text(AppLockConfig.timeoutLabel(s)),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (v) {
                          if (v != null) {
                            _updateConfig(_config.copyWith(timeoutSeconds: v));
                          }
                        },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _enableOrChangePin,
                      icon: const Icon(Icons.password, size: 16),
                      label: const Text('變更 PIN 碼'),
                    ),
                    if (widget.onLockNow != null)
                      FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () {
                                Navigator.pop(context);
                                widget.onLockNow!();
                              },
                        icon: const Icon(Icons.lock, size: 16),
                        label: const Text('立即鎖定'),
                      ),
                  ],
                ),
              ],
              if (_busy) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              if (_status != null) ...[
                const SizedBox(height: 10),
                Text(_status!, style: const TextStyle(fontSize: 12.5)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('關閉')),
      ],
    );
  }
}
