import 'app_controllers.dart';
import 'shensha.dart' as ss;
import 'ziwei.dart' as zw;

class ChartDifference {
  const ChartDifference(this.palace, this.field, this.before, this.after,
      {this.index});
  final String palace, field, before, after;
  final int? index;
}

zw.Chart snapshotChart(Map<String, dynamic> snapshot,
    {DateTime? fallbackBirth}) {
  final input = snapshot['input'] as Map;
  final date = DateTime.parse(input['date'] as String);
  final time = (input['time'] as String).split(':').map(int.parse).toList();
  final birth = DateTime.tryParse('${snapshot['effectiveBirth'] ?? ''}') ??
      fallbackBirth ??
      DateTime.utc(date.year, date.month, date.day, time[0], time[1]);
  return zw.chartFromSolar(birth.year, birth.month, birth.day, birth.hour,
      birth.minute, input['gender'] as String,
      school: zw.School.fromJson(
          Map<String, dynamic>.from(snapshot['school'] as Map)),
      twinOrder: input['twinOrder'] as int? ?? 1);
}

List<DateTime> boundaryClocks(DateTime clock, DateTime effective) {
  final start = DateTime.utc(effective.year, effective.month, effective.day);
  final lower = start.add(Duration(
      hours: effective.hour.isOdd ? effective.hour : effective.hour - 1));
  return [
    clock.add(lower.subtract(const Duration(minutes: 1)).difference(effective)),
    clock,
    clock.add(
        lower.add(const Duration(hours: 2, minutes: 1)).difference(effective))
  ];
}

/// 以交節時刻為中心，推算「交節前」「目前輸入」「交節後」的對應鐘錶時間（保留原本出生地時差與真太陽時偏移）。
List<DateTime> solarTermBoundaryClocks(
    DateTime clock, DateTime effective, DateTime termAt,
    {int offsetMinutes = 5}) {
  final shift = clock.difference(effective);
  return [
    termAt.subtract(Duration(minutes: offsetMinutes)).add(shift),
    clock,
    termAt.add(Duration(minutes: offsetMinutes)).add(shift),
  ];
}

List<ChartDifference> compareCharts(ChartView a, ChartView b) {
  final changes = <ChartDifference>[];
  void add(String location, String label, String left, String right,
      [int? index]) {
    if (left != right) {
      changes.add(ChartDifference(location, label, left.isEmpty ? '無' : left,
          right.isEmpty ? '無' : right,
          index: index));
    }
  }

  String marks(Map<String, String> map) =>
      (map.entries.map((e) => '${e.key}:${e.value}').toList()..sort())
          .join('、');
  add('全盤', '命宮', zw.zhiChars[a.chart.mingIndex],
      zw.zhiChars[b.chart.mingIndex]);
  add('全盤', '身宮', zw.zhiChars[a.chart.shenIndex],
      zw.zhiChars[b.chart.shenIndex]);
  add('全盤', '五行局', a.chart.bureau, b.chart.bureau);
  add('全盤', '生年干支', a.chart.yearGz, b.chart.yearGz);
  add('全盤', '排盤生月', '${a.chart.month}', '${b.chart.month}');
  final sa = ss.shenshaByPalace(a.chart), sb = ss.shenshaByPalace(b.chart);
  for (var i = 0; i < 12; i++) {
    final p = a.chart.palaces[i],
        q = b.chart.palaces[i],
        location = '${p.zhi}宮';
    add(location, '宮名', p.name, q.name, i);
    add(location, '宮干', p.gan, q.gan, i);
    add(location, '星曜', (p.stars.toList()..sort()).join('、'),
        (q.stars.toList()..sort()).join('、'), i);
    add(location, '亮度', marks(p.brightness), marks(q.brightness), i);
    add(location, '生年四化', marks(p.sihuaMarks), marks(q.sihuaMarks), i);
    String flying(zw.Chart chart, zw.Palace palace) {
      final quad = chart.sihuaQuadFor(zw.ganChars.indexOf(palace.gan));
      return [
        for (var k = 0; k < quad.length; k++)
          '${quad[k]}化${[
            '祿',
            '權',
            '科',
            '忌'
          ][k]}→${chart.palaces.firstWhere((p) => p.stars.contains(quad[k])).name}'
      ].join('、');
    }

    add(location, '宮干飛化', flying(a.chart, p), flying(b.chart, q), i);
    add(location, '神煞', (sa[i].toList()..sort()).join('、'),
        (sb[i].toList()..sort()).join('、'), i);
    add(location, '大限歲數', p.decade?.join('–') ?? '', q.decade?.join('–') ?? '',
        i);
  }
  final periods = <String, (zw.Period?, zw.Period?)>{
    '大限／童限': (a.overlay?.decade, b.overlay?.decade),
    '流年': (a.overlay?.annual, b.overlay?.annual),
    '小限': (a.overlay?.small, b.overlay?.small),
    '流月': (a.month, b.month),
    '流日': (a.day, b.day),
    '流時': (a.hour, b.hour),
  };
  for (final entry in periods.entries) {
    final (p, q) = entry.value;
    if (p == null && q == null) continue;
    add(entry.key, '運限', p?.label ?? '', q?.label ?? '');
    for (var i = 0; i < 12; i++) {
      add('${zw.zhiChars[i]}宮', '${entry.key}宮名', p?.names[i] ?? '',
          q?.names[i] ?? '', i);
      String stars(zw.Period? period) =>
          (period?.stars.entries
                  .where((e) => e.value == i)
                  .map((e) => e.key)
                  .toList()
                ?..sort())
              ?.join('、') ??
          '';
      add('${zw.zhiChars[i]}宮', '${entry.key}流曜', stars(p), stars(q), i);
    }
    add(entry.key, '四化', marks(p?.sihuaMap ?? {}), marks(q?.sihuaMap ?? {}));
  }
  return changes;
}

final schoolComparisonOptions = <String, (String, List<String>)>{
  'geng': ('庚干四化', zw.gengVariants.keys.toList()),
  'wu': ('戊干四化', zw.wuVariants.keys.toList()),
  'ren': ('壬干四化', zw.renVariants.keys.toList()),
  'gui': ('癸干四化', zw.guiVariants.keys.toList()),
  'yearSwitch': ('換年分界', zw.School.yearSwitchOptions.keys.toList()),
  'lateZi': ('晚子時', zw.School.lateZiOptions.keys.toList()),
  'leap': ('閏月', zw.School.leapOptions.keys.toList()),
  'huoLing': ('火鈴', zw.School.huoLingOptions.keys.toList()),
  'kuiyue': ('魁鉞', zw.School.kuiyueOptions.keys.toList()),
  'tianma': ('天馬', zw.School.tianmaOptions.keys.toList()),
  'childhood': ('童限', zw.School.childhoodOptions.keys.toList()),
  'multipleBirthPalace': (
    '多胞胎立極',
    zw.School.multipleBirthPalaceOptions.keys.toList()
  ),
  'xiaoxian': ('小限順逆', zw.School.xiaoxianOptions.keys.toList()),
  'shenshaRule': ('雜曜安星', zw.School.shenshaRuleOptions.keys.toList()),
  'flowStarLevel': ('運限流曜', zw.School.flowStarLevelOptions.keys.toList()),
  'brightnessSchool': ('亮度', zw.School.brightnessSchoolOptions.keys.toList()),
  'chartMode': ('天地人盤', zw.School.chartModeOptions.keys.toList()),
};
