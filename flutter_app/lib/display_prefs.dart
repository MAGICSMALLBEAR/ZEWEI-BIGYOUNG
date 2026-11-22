import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 字級六段
const textScaleOptions = <(String, double)>[
  ('極小', 0.85),
  ('小', 0.9),
  ('中', 1.0),
  ('中大', 1.1),
  ('大', 1.15),
  ('特大', 1.3),
];

/// 可選字型。bundled＝打包在 App（pubspec fonts），其餘第一次選用時從 Google Fonts 下載並存在本機。
/// 全部為 SIL Open Font License，可自由使用與散布。
class FontOption {
  const FontOption(this.key, this.label, this.family, this.note,
      {this.bundled = false, this.sizeMB = 0});
  final String key, label, note;

  /// Flutter 的 fontFamily；null＝系統預設
  final String? family;
  final bool bundled;
  final double sizeMB;
  bool get isSystem => family == null;
}

const fontOptions = <FontOption>[
  FontOption('system', '系統預設', null, '手機內建字型，不佔空間', bundled: true),
  FontOption('huninn', '粉圓體', 'Huninn', '圓體，柔和好讀', bundled: true, sizeMB: 4.4),
  FontOption('notosans', '思源黑體', 'Noto Sans TC', '標準黑體，清楚', bundled: true, sizeMB: 6.8),
  FontOption('iansui', '芫荽', 'Iansui', '手寫楷風', bundled: true, sizeMB: 8.2),
  FontOption('notoserif', '思源宋體', 'Noto Serif TC', '標準明體（宋體）', sizeMB: 9.5),
  FontOption('wenkai', '霞鶩文楷', 'LXGW WenKai TC', '楷書，適合長文', sizeMB: 12.5),
  FontOption('wenkaimono', '霞鶩文楷等寬', 'LXGW WenKai Mono TC', '楷書等寬版', sizeMB: 12.5),
  FontOption('chocolate', '朱古力黑體', 'Chocolate Classical Sans', '傳統字形黑體', sizeMB: 11.5),
  FontOption('cactus', '仙人掌明體', 'Cactus Classical Serif', '傳統字形明體', sizeMB: 27.1),
  FontOption('chironhei', '昭源黑體', 'Chiron Hei HK', '香港字形黑體', sizeMB: 16.9),
  FontOption('chironsung', '昭源宋體', 'Chiron Sung HK', '香港字形宋體', sizeMB: 27.8),
];

FontOption fontByKey(String? key) =>
    fontOptions.firstWhere((f) => f.key == key, orElse: () => fontOptions.first);

@immutable
class DisplayPrefs {
  const DisplayPrefs({this.scale = 1.0, this.fontKey = 'system'});
  final double scale;
  final String fontKey;

  FontOption get font => fontByKey(fontKey);

  static DisplayPrefs fromSettings(Map<String, dynamic> s) {
    final sc = s['textScale'];
    return DisplayPrefs(
      scale: sc is num && textScaleOptions.any((o) => o.$2 == sc) ? sc.toDouble() : 1.0,
      fontKey: fontByKey(s['fontKey'] as String?).key,
    );
  }

  Map<String, dynamic> toSettings() => {'textScale': scale, 'fontKey': fontKey};

  DisplayPrefs copyWith({double? scale, String? fontKey}) =>
      DisplayPrefs(scale: scale ?? this.scale, fontKey: fontKey ?? this.fontKey);

  @override
  bool operator ==(Object other) =>
      other is DisplayPrefs && other.scale == scale && other.fontKey == fontKey;

  @override
  int get hashCode => Object.hash(scale, fontKey);
}

final ValueNotifier<DisplayPrefs> displayNotifier = ValueNotifier(const DisplayPrefs());

/// 下載字型的存放與載入
class FontStore {
  FontStore(this.directory);

  /// App 支援資料夾（getApplicationSupportDirectory）
  final String directory;
  static final _loaded = <String>{};

  File _file(FontOption f) => File('$directory/fonts/${f.key}.ttf');

  bool isReady(FontOption f) => f.bundled || _file(f).existsSync();

  /// 已下載字型載入到引擎（每個字型只載一次）；內建與系統字型不用載
  Future<bool> ensureLoaded(FontOption f) async {
    if (f.bundled || _loaded.contains(f.key)) return true;
    final file = _file(f);
    if (!await file.exists()) return false;
    final loader = FontLoader(f.family!)
      ..addFont(file.readAsBytes().then((b) => ByteData.sublistView(b)));
    await loader.load();
    _loaded.add(f.key);
    return true;
  }

  /// 從 Google Fonts 下載：先取 CSS 找目前的 TTF 網址，再下載完整檔案
  Future<void> download(FontOption f, {void Function(double progress)? onProgress}) async {
    if (f.bundled) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final cssUri = Uri.https('fonts.googleapis.com', '/css2', {'family': f.family!});
      final cssReq = await client.getUrl(cssUri);
      final cssResp = await cssReq.close();
      final css = await cssResp.transform(utf8.decoder).join();
      if (cssResp.statusCode != 200) throw HttpException('字型目錄回應 ${cssResp.statusCode}');
      final url = RegExp(r'url\((https://[^)]+\.ttf)\)').firstMatch(css)?.group(1);
      if (url == null) throw const FormatException('找不到字型檔網址');

      final req = await client.getUrl(Uri.parse(url));
      final resp = await req.close();
      if (resp.statusCode != 200) throw HttpException('字型下載回應 ${resp.statusCode}');
      final total = resp.contentLength;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in resp) {
        bytes.add(chunk);
        if (total > 0) onProgress?.call(bytes.length / total);
      }
      final data = bytes.takeBytes();
      // TTF 開頭為 00 01 00 00 或 'true'；避免把錯誤頁存成字型
      final okMagic = data.length > 4 &&
          ((data[0] == 0 && data[1] == 1 && data[2] == 0 && data[3] == 0) ||
              String.fromCharCodes(data.sublist(0, 4)) == 'true');
      if (!okMagic) throw const FormatException('下載內容不是字型檔');
      final file = _file(f);
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.part');
      await tmp.writeAsBytes(data, flush: true);
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);
    } finally {
      client.close();
    }
  }

  Future<void> remove(FontOption f) async {
    if (f.bundled) return;
    final file = _file(f);
    if (await file.exists()) await file.delete();
    _loaded.remove(f.key);
  }

  /// 已下載字型佔用（MB）
  double downloadedMB() {
    final d = Directory('$directory/fonts');
    if (!d.existsSync()) return 0;
    return d
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.ttf'))
            .fold<int>(0, (a, f) => a + f.lengthSync()) /
        1048576;
  }
}
