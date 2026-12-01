// 匯出顯示設定對照資料給 PWA 對跑：宮名切換、中宮各行、版面解析
//   dart run tool/export_prefs.dart   → ../app/fixtures/prefs.json
import 'dart:convert';
import 'dart:io';
import '../lib/center_panel.dart';
import '../lib/palace_tools.dart';
import '../lib/ziwei.dart' as zw;

const sentences = [
  '沖交友宮・遭友背叛', '出外交友廣闊', '看流日財帛、官祿：錢與事業', '太陽為官祿主', '僕役宮與事業宮',
  '官祿宮坐午', '奴僕宮', '交友', '事業發展',
];
const namings = [
  {'palaceFriend': '交友', 'palaceCareer': '官祿'},
  {'palaceFriend': '僕役', 'palaceCareer': '事業'},
  {'palaceFriend': '僕役', 'palaceCareer': '官祿'},
  {'palaceFriend': 'x', 'palaceCareer': '事業'},
];
const births = [
  [1990, 7, 12, 4, 56, '男'], [1983, 11, 24, 15, 50, '女'], [1995, 12, 8, 0, 1, '女'],
  [2024, 2, 5, 12, 0, '男'], [1972, 1, 15, 23, 30, '男'], [2001, 6, 1, 9, 10, '女'],
];
const layouts = [
  null,
  [
    {'id': 'annual', 'on': true}, {'id': 'bogus', 'on': true}, {'id': 'title', 'on': false},
    {'id': 'annual', 'on': false}, {'id': 'mingzhu', 'on': true},
  ],
  'oops',
];

void main() {
  final namingCases = [
    for (final n in namings)
      () {
        zw.PalaceNaming.apply(n);
        return {
          'settings': n,
          'pn': {for (final p in [...zw.palaceNames, '僕役', '事業', '奴僕']) p: zw.pn(p)},
          'text': {for (final s in sentences) s: zw.PalaceNaming.text(s)},
        };
      }(),
  ];

  final all = [for (final id in centerItemLabels.keys) CenterItem(id, true)];
  final centerCases = <Map<String, dynamic>>[];
  for (final b in births) {
    for (final (privacy, ageOnly) in const [(false, false), (true, false), (true, true)]) {
      for (final n in [namings[0], namings[1]]) {
        zw.PalaceNaming.apply(n);
        final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
        final lines = centerLines(
          CenterContext(
            chart: c,
            overlay: zw.overlay(c, (b[0] as int) + 40),
            privacy: privacy,
            ageOnly: ageOnly,
            record: const {'name': '王同學', 'relationship': '朋友', 'category': '測試', 'centerNote': '{姓名}{關係}・{虛歲}歲 {未知}'},
            sharedText: '{分類} {流年}{流年干支} {大限} {命宮}{身宮} {局數}{性別}{年干支} {今天}',
            today: DateTime(2026, 11, 12),
          ),
          all,
        );
        centerCases.add({
          'input': b,
          'privacy': privacy,
          'ageOnly': ageOnly,
          'naming': n,
          'lines': [for (final l in lines) [l.kind.name, l.label, l.value]],
        });
      }
    }
  }
  zw.PalaceNaming.apply(const {});

  final layoutCases = [
    for (final raw in layouts)
      {
        'raw': raw,
        'items': [for (final i in centerLayoutOf({'centerLayout': raw})) [i.id, i.on]],
      }
  ];

  // 飛化總表與欽天飛星：每宮飛入／忌沖次數、生年×自化交感、同組串聯、來因體用、活盤飛星、河洛暗合
  final tableCases = [
    for (final b in births)
      () {
        final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
        final t = FlyingTable(c);
        final ly = laiyinDetail(c);
        final layers = [
          ('本命', null),
          ('大限', zw.decadeOf(c, 25)),
          ('流年', zw.yearPeriod(2025)),
        ];
        return {
          'input': b,
          'order': t.order,
          'out': [for (final row in t.out) [for (final m in row) [m.target, m.hua, m.star]]],
          'count': [for (var i = 0; i < 12; i++) [for (final h in huaOrder) t.count(i, h)]],
          'clashCount': [for (var i = 0; i < 12; i++) t.clashCount(i)],
          'birth': [for (var i = 0; i < 12; i++) t.birthHua(i)],
          'mostJi': t.mostHit('忌'),
          'mostLu': t.mostHit('祿'),
          'mostClashed': t.mostClashed(),
          'reactions': [
            for (final r in birthSelfReactions(c))
              [r.palace, r.kind, r.birthStar, r.birthHua, r.selfHua.star, r.selfHua.hua, r.selfHua.centripetal],
          ],
          'chains': [
            for (final ch in selfHuaChains(c))
              {'group': ch.group, 'items': [for (final s in ch.items) [s.palace, s.hua, s.centripetal]]},
          ],
          'laiyin': {
            'palace': ly.palace,
            'opp': ly.oppositePalace,
            'qishu': ly.qishuPalace,
            'stars': [for (final s in ly.birthStars) [s.$1, s.$2, s.$3]],
          },
          'heluoAnhe': [
            for (var i = 0; i < 12; i++)
              () {
                final h = heluoAndAnheOf(c, i);
                return {
                  'heluo': h.heluoPartner,
                  'anhe': h.anhePartner,
                  'heluoLinks': [for (final m in h.heluoLinks) [m.source, m.target, m.hua, m.star]],
                  'anheLinks': [for (final m in h.anheLinks) [m.source, m.target, m.hua, m.star]],
                  'shared': h.sharedTargets.length,
                };
              }(),
          ],
          'periodFly': [
            for (final pm in periodFlyingFrom(c, 0, layers))
              {
                'hua': pm.mark.hua,
                'target': pm.mark.target,
                'targetRoles': [for (final r in pm.targetRoles) r.$2],
                'clashRoles': [for (final r in pm.clashRoles) r.$2],
              },
          ],
          'faxiang': [
            for (final fx in faxiangOf(c))
              {
                'palace': fx.palace,
                'hua': fx.selfHua.hua,
                'birthPalace': fx.birthPalace,
                'birthStar': fx.birthStar,
                'relType': fx.relationType,
              },
          ],
          'specialJi': [
            for (final sj in scanSpecialJiPatterns(c))
              {
                'name': sj.name,
                'auspicious': sj.isAuspicious,
                'source': sj.sourcePalace,
                'target': sj.targetPalace,
              },
          ],
          'matrix': () {
            final m = evaluateInternalExternalMatrix(c);
            return {
              'inToIn': m.inToIn.total,
              'inToOut': m.inToOut.total,
              'outToIn': m.outToIn.total,
              'outToOut': m.outToOut.total,
              'netBenefit': m.netBenefit,
              'lossRisk': m.lossRisk,
              'archetype': m.archetype,
            };
          }(),
          'collision': () {
            final r = scanCollisionRadar(c, decade: layers[1].$2, annual: layers[2].$2);
            return {
              'dangerCount': r.dangerCount,
              'auspiciousCount': r.auspiciousCount,
              'items': [
                for (final it in r.items)
                  {
                    'kind': it.kind,
                    'danger': it.isDanger,
                    'palaces': it.palaces,
                    'stars': it.stars,
                  },
              ],
            };
          }(),
          'taiji': () {
            final t = rotateTaiji(c, (c.mingIndex - 1 + 12) % 12);
            return {
              'baseIndex': t.baseIndex,
              'roleLabel': t.roleLabel,
              'palaces': [
                for (final p in t.palaces)
                  {
                    'index': p.index,
                    'taijiName': p.taijiName,
                    'stars': p.mainStars,
                  },
              ],
            };
          }(),
        };
      }(),
  ];

  final out = File('../app/fixtures/prefs.json');
  out.writeAsStringSync(const JsonEncoder.withIndent(' ')
      .convert({'naming': namingCases, 'center': centerCases, 'layout': layoutCases, 'table': tableCases}));
  stdout.writeln('${out.path}: ${namingCases.length} naming, ${centerCases.length} center, ${layoutCases.length} layout, ${tableCases.length} table');
}
