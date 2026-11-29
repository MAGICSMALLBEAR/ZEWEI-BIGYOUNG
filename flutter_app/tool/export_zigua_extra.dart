// 匯出紫微占卦第二階段（數字推算、回饋提醒天數、應驗統計、問 AI 文字）給 PWA 對跑（mobile/zigua_extra_test.mjs）
//   dart run tool/export_zigua_extra.dart   → ../app/fixtures/zigua_extra.json
import 'dart:convert';
import 'dart:io';
import '../lib/zigua.dart';

void main() {
  final cases = <Map<String, dynamic>>[];
  final specs = [
    ('zodiac', '兔', 11, 'income'),
    ('zodiac', '馬', 23, 'saving'),
    ('number', '789', 37, 'love'),
    ('number', '129', 41, 'lawsuit'),
    ('number', '505', 53, 'work'),
    ('zodiac', '鼠', 67, 'self'),
  ];
  for (final (method, input, seed, topic) in specs) {
    final cast = makeCast(method: method, input: input, seed: seed, topic: topic, school: 'dageng', range: '三個月內')!;
    final chart = ziguaChart(cast);
    final palaces = ziguaNumberPalaces(topic, (cast['eventPalaces'] as List).cast<String>());
    for (final (range, unit) in const [('三個月內', '週'), ('一個月內', '天'), ('半年內', '月'), ('一年以上', '年'), ('三個月內', '萬元'), ('', '')]) {
      cases.add({
        'method': method,
        'input': input,
        'seed': seed,
        'topic': topic,
        'range': range,
        'unit': unit,
        'palaces': palaces,
        'numbers': ziguaNumbers(chart, palaces, range: range, unit: unit),
      });
    }
  }
  // 自選宮位：同一宮重複、單宮
  final c0 = makeCast(method: 'zodiac', input: '虎', seed: 5, topic: 'other', palaces: ['命宮', '遷移'])!;
  final single = ziguaNumbers(ziguaChart(c0), ['財帛', '財帛']);

  // 應驗統計：v2 與舊紀錄混合
  final outcomes = ['應驗', '部分應驗', '不準', '未回饋'];
  final records = <Map<String, dynamic>>[
    for (var k = 0; k < 23; k++)
      {
        'id': 'r$k',
        'v': 2,
        'school': k % 3 == 0 ? 'dageng' : 'jian',
        'method': ['zodiac', 'number', 'time'][k % 3 == 1 ? 1 : (k % 5 == 0 ? 2 : 0)],
        'topicId': ['love', 'work', 'income', 'love'][k % 4],
        'outcome': outcomes[(k * 7) % 4],
      },
    {'id': 'old1', 'outcome': '應驗'},
    {'id': 'old2', 'outcome': '未回饋'},
  ];

  final reading = {
    'school': 'dageng',
    'good': 3,
    'bad': 1,
    'note': '測試說明',
    'highlights': ['重點一'],
    'signs': [
      {'role': '外顯', 'part': '主星', 'tone': '吉', 'palace': '財帛', 'text': '天府', 'source': ''},
    ],
  };
  final aiCast = makeCast(method: 'number', input: '789', seed: 37, topic: 'income', school: 'dageng', range: '三個月內')!;
  final aiNums = ziguaNumbers(ziguaChart(aiCast), ziguaNumberPalaces('income', const []), range: '三個月內', unit: '週');

  const board = '【紫微斗數命盤】\n命宮：子；身宮：午（遷移宮）\n身宮主星：天機';
  final out = {
    'units': ziguaUnits,
    'cases': cases,
    'single': single,
    'limits': {
      for (final r in [...ziguaRanges, ''])
        r: {for (final u in ziguaUnits) u: ziguaRangeLimit(r, u)},
    },
    'remind': {for (final r in [...ziguaRanges, '', '其他']) r: ziguaRemindDays(r)},
    'records': records,
    'stats': ziguaOutcomeStats(records),
    'statsEmpty': ziguaOutcomeStats(const []),
    'aiPrompts': ziguaAiPrompts,
    'ai': {
      'cast': aiCast,
      'reading': reading,
      'doc': ziguaAiDoc(aiCast, reading, '下個月會進多少財？', '（卦盤文字）', numbers: aiNums),
      'docNoNumbers': ziguaAiDoc(aiCast, reading, '下個月會進多少財？', '（卦盤文字）'),
      'board': board,
      'docBoard': ziguaAiDoc(aiCast, reading, '下個月會進多少財？', board),
    },
  };
  File('../app/fixtures/zigua_extra.json').writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(out)}\n');
  stdout.writeln('zigua_extra.json：${cases.length} 組數字推算、${records.length} 筆統計紀錄');
}
