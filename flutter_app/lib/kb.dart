/// 知識庫：載入 assets/kb.json 並提供查詢。
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

const List<String> _shaStars = ['擎羊', '陀羅', '火星', '鈴星'];
const List<String> _mainStars = [
  '紫微',
  '天機',
  '太陽',
  '武曲',
  '天同',
  '廉貞',
  '天府',
  '太陰',
  '貪狼',
  '巨門',
  '天相',
  '天梁',
  '七殺',
  '破軍',
];

const Map<String, String> _aliases = {'交友': '僕役宮'};

String fullPalace(String name) {
  if (_aliases.containsKey(name)) return _aliases[name]!;
  return name.endsWith('宮') ? name : '$name宮';
}

class KbEntry {
  KbEntry(this.raw);
  final Map<String, dynamic> raw;

  String get id => raw['id'] as String;
  String get type => raw['type'] as String;
  String get summary => (raw['summary'] ?? '') as String;
  int get page => ((raw['source'] as Map)['page'] ?? 0) as int;
  String get title => (raw['title'] ?? '') as String;
  List<String> get notes => ((raw['notes'] ?? const []) as List).cast<String>();
  String get kind => (raw['kind'] ?? '') as String;
  String get subject => (raw['subject'] ?? '') as String;
  List<String> get partners =>
      ((raw['partners'] ?? const []) as List).cast<String>();
  List<String> get stars => ((raw['stars'] ?? const []) as List).cast<String>();
}

class Kb {
  Kb(this.entries) : _byId = {for (final e in entries) e.id: e};

  final List<KbEntry> entries;
  final Map<String, KbEntry> _byId;

  static Future<Kb> load() async {
    final text = await rootBundle.loadString('assets/kb.json');
    final data = jsonDecode(text) as Map<String, dynamic>;
    final list = (data['entries'] as List)
        .map((e) => KbEntry(e as Map<String, dynamic>))
        .toList();
    return Kb(list);
  }

  KbEntry? byId(String id) => _byId[id];

  KbEntry? starPalace(String star, String palace) =>
      byId('star.$star.${fullPalace(palace)}');

  KbEntry? starNature(String star) => byId('nature.$star');

  KbEntry? palaceMeaning(String palace) => byId('palace.${fullPalace(palace)}');

  /// 同宮組合：宮內兩顆主星；對宮組合：本宮單星＋對宮星組。
  List<KbEntry> combosFor(List<String> here, List<String> opposite) {
    final h = [...here]..sort();
    final o = opposite.toSet();
    final out = <KbEntry>[];
    for (final e in entries) {
      if (e.type != 'combo') continue;
      if (e.kind == 'opposite') {
        if (h.length == 1 &&
            e.subject == here.first &&
            o.isNotEmpty &&
            e.partners.toSet().containsAll(o) &&
            e.partners.length == o.length) {
          out.add(e);
        }
      } else if (h.length == 2) {
        final s = [...e.stars]..sort();
        if (s.join() == h.join()) out.add(e);
      }
    }
    out.sort((a, b) => a.page.compareTo(b.page));
    return out;
  }

  bool isMain(String star) => _mainStars.contains(star);
  bool isSha(String star) => _shaStars.contains(star);
}

/// 單一宮位的解讀結果。
class PalaceReading {
  PalaceReading({
    required this.palace,
    required this.meaning,
    required this.stars,
    required this.combos,
    required this.isEmpty,
  });

  final String palace;
  final String meaning;
  final List<StarReading> stars;
  final List<KbEntry> combos;
  final bool isEmpty;
}

class StarReading {
  StarReading({
    required this.name,
    required this.isSha,
    required this.mark,
    required this.text,
  });

  final String name;
  final bool isSha;
  final String? mark;
  final String text;
}
