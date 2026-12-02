/// 顯示別名不進入排盤、格局或教材查表。
library;

const displayNameGroups = <String, List<String>>{
  'boshi': [
    '博士',
    '力士',
    '青龍',
    '小耗',
    '將軍',
    '奏書',
    '飛廉',
    '喜神',
    '病符',
    '大耗',
    '伏兵',
    '官府'
  ],
  'suiqian': [
    '歲建',
    '晦氣',
    '喪門',
    '貫索',
    '官符',
    '小耗',
    '大耗',
    '龍德',
    '白虎',
    '天德',
    '弔客',
    '病符'
  ],
  'jiangqian': [
    '將星',
    '攀鞍',
    '歲驛',
    '息神',
    '華蓋',
    '劫煞',
    '災煞',
    '天煞',
    '指背',
    '咸池',
    '月煞',
    '亡神'
  ],
  'brightness': ['廟', '旺', '得', '利', '平', '不', '閒', '陷'],
};
const displayNameLabels = {
  'boshi': '博士十二神',
  'suiqian': '歲前十二星',
  'jiangqian': '將前十二星',
  'brightness': '亮度分級'
};

class DisplayNames {
  static Map<String, String> values = {};
  static Map<String, String> normalize(Object? raw) {
    if (raw is! Map) return {};
    final out = <String, String>{};
    for (final g in displayNameGroups.entries) {
      for (final name in g.value) {
        final key = '${g.key}:$name', v = raw['${g.key}:$name'];
        if (v is String && !RegExp(r'[\x00-\x1f\x7f<>]').hasMatch(v)) {
          final s = v.trim();
          if (s.isNotEmpty && s.runes.length <= 8 && s != name) out[key] = s;
        }
      }
    }
    return out;
  }

  static void apply(Map<String, dynamic> settings) =>
      values = normalize(settings['displayNames']);
  static String name(String group, String original) =>
      values['$group:$original'] ?? original;
  static String annotated(String group, String original) {
    final alias = name(group, original);
    return alias == original ? original : '$alias〔$original〕';
  }
}
