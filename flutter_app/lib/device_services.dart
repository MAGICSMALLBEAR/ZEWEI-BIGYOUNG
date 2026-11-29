import 'package:flutter/services.dart';

class DeviceServices {
  static const channel = MethodChannel('tw.dageng.ziwei/device');
  static Future<bool> saveText(String name, String text,
          {String mime = 'application/json'}) async =>
      await channel.invokeMethod<bool>(
          'saveText', {'name': name, 'text': text, 'mime': mime}) ??
      false;
  static Future<String?> saveBytes(String name, Uint8List bytes,
          {String mime = 'image/png'}) =>
      channel.invokeMethod<String>(
          'saveBytes', {'name': name, 'bytes': bytes, 'mime': mime});
  static Future<bool> openPath(String path, {bool reveal = false}) async =>
      await channel.invokeMethod<bool>(
          'openPath', {'path': path, 'reveal': reveal}) ??
      false;
  static Future<void> setWindowTheme(String mode) async {
    try {
      await channel.invokeMethod<void>('setWindowTheme', {'mode': mode});
    } on MissingPluginException {
      // 非 Windows 原生桌面或測試環境略過
    } on PlatformException {
      // 不支援的平台略過
    }
  }
  static Future<String?> readBackup({bool csv = false}) =>
      channel.invokeMethod<String>('readBackup', csv ? {'csv': true} : null);
  static Future<Uint8List?> readXlsx() =>
      channel.invokeMethod<Uint8List>('readXlsx');
  /// 選一張圖片（他家命盤截圖）；取消回傳 null。iOS 從「照片」選、Android 用系統圖片選擇器、Windows 開檔
  static Future<Uint8List?> readImage() =>
      channel.invokeMethod<Uint8List>('readImage');
  /// 剪貼簿裡的圖片（目前只有 Windows）；沒有圖片回傳 null
  static Future<Uint8List?> readClipboardImage() =>
      channel.invokeMethod<Uint8List>('readClipboardImage');
  static Future<bool> chooseVideoFolder() async =>
      await channel.invokeMethod<bool>('chooseVideoFolder') ?? false;
  static Future<bool> chooseVideo(int episode) async =>
      await channel.invokeMethod<bool>('chooseVideo', {'episode': episode}) ??
      false;
  static Future<bool> playVideo(int episode, int seconds) async =>
      (await playVideoSession(episode, seconds)).played;

  static Future<({bool played, int? seconds, bool wantNote})> playVideoSession(
      int episode, int seconds) async {
    final res = await channel.invokeMethod<dynamic>(
        'playVideo', {'episode': episode, 'seconds': seconds});
    if (res is bool) return (played: res, seconds: null, wantNote: false);
    if (res is Map) {
      return (
        played: res['played'] == true,
        seconds: (res['seconds'] as num?)?.toInt(),
        wantNote: res['wantNote'] == true,
      );
    }
    return (played: false, seconds: null, wantNote: false);
  }
  static Future<bool> savePdf(String name, String text) async =>
      await channel
          .invokeMethod<bool>('savePdf', {'name': name, 'text': text}) ??
      false;
  static Future<String?> createPdf(String text) =>
      channel.invokeMethod<String>('createPdf', {'text': text});
  static Future<List<String>> timeZones() async =>
      (await channel.invokeListMethod<String>('timeZones')) ?? [];
  static Future<List<Map<String, dynamic>>> searchCities(String query) async =>
      ((await channel.invokeMethod<List>('searchCities', {'query': query})) ??
              [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  static Future<int> timeZoneOffset(String zone, DateTime clock) async =>
      (await channel.invokeMethod<int>('timeZoneOffset', {
        'zone': zone,
        'year': clock.year,
        'month': clock.month,
        'day': clock.day,
        'hour': clock.hour,
        'minute': clock.minute
      }))!;
  /// 回傳辨識文字；使用者取消時回空字串。
  /// 裝置沒有語音服務或其他錯誤會丟出 PlatformException，由介面顯示原因。
  static Future<String?> recognizeSpeech({
    String language = 'zh-TW',
    String prompt = '請說出您的出生年、月、日、時間與性別...',
  }) =>
      channel.invokeMethod<String>('recognizeSpeech', {
        'language': language,
        'prompt': prompt,
      });

  /// Windows：開啟系統語音輸入（模擬 Win+H），辨識文字會打進目前有焦點的文字框；回傳是否送出按鍵
  static Future<bool> startVoiceTyping() async =>
      await channel.invokeMethod<bool>('startVoiceTyping') ?? false;

  /// 檢查裝置是否支援生物辨識或系統鎖屏驗證（Windows／測試環境自動回傳 false）。
  static Future<bool> biometricAvailable() async {
    try {
      return await channel.invokeMethod<bool>('biometricAvailable') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// 呼叫系統生物辨識或鎖屏驗證（使用者取消或失敗回傳 false）。
  static Future<bool> biometricAuth(
      {String reason = '驗證身分以解鎖紫微斗數'}) async {
    try {
      return await channel.invokeMethod<bool>(
              'biometricAuth', {'reason': reason}) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
