/// 結構化命盤文字：整張盤（基本資料、十二宮星曜亮度四化、自化、運限）排成純文字，
/// 方便複製貼到外部 AI（ChatGPT、Claude、Gemini…）提問。
/// PWA 的 mobile/chart_text.js 逐行對應（flutter_app/tool/export_chart_text.dart → app/fixtures/chart_text.json 對跑）。
library;

import 'display_names.dart';
import 'bazi.dart' as bz;
import 'palace_tools.dart' as pt;
import 'ziwei.dart' as zw;

String _full(String n) => n.endsWith('宮') ? n : '$n宮';
String _pn(String n) => _full(zw.pn(n));

/// 星曜加上亮度與生年四化：七殺(旺)、武曲(得)化權
String _star(zw.Palace p, String s) {
  final raw = p.brightness[s];
  final b = raw == null ? null : DisplayNames.annotated('brightness', raw);
  final h = p.sihuaMarks[s];
  return '$s${b == null || b.isEmpty ? '' : '($b)'}${h == null ? '' : '化$h'}';
}

/// 星曜所在的本命宮（找不到時回空字串）
String _whereNatal(zw.Chart c, String star) {
  for (final p in c.palaces) {
    if (p.stars.contains(star)) return '${_pn(p.name)}（${p.zhi}）';
  }
  return '（盤上無此星）';
}

String _schoolLine(zw.School s) => '派別設定：庚干${s.geng}、戊干${s.wu}、壬干${s.ren}、癸干${s.gui}、'
    '閏月${s.leap}、晚子時${s.lateZi}、換年${s.yearSwitch}、火鈴${s.huoLing}、天馬${s.tianma}、'
    '小限${s.xiaoxian}、亮度${s.brightnessSchool}、${s.chartMode}';

/// 一個運限層（大限、流年、小限、流月、流日、流時）的說明
List<String> periodLines(zw.Chart c, zw.Period p) {
  final label = p.label.startsWith('${p.kind} ') ? p.label.substring(p.kind.length + 1) : p.label;
  final head = '${p.kind}：$label${p.kind == '小限' || p.label.contains(p.gz) ? '' : '（${p.gz}）'}，'
      '${p.kind}命宮在${zw.zhiChars[p.mingIndex]}（本命${_pn(c.palaces[p.mingIndex].name)}）';
  if (p.sihuaMap.isEmpty) return [head];
  final hua = [
    for (final h in const ['祿', '權', '科', '忌'])
      if (p.sihuaMap[h] != null && p.sihuaMap[h]!.isNotEmpty)
        '${p.sihuaMap[h]}化$h入${_whereNatal(c, p.sihuaMap[h]!)}'
  ];
  return [head, '　${p.kind}四化：${hua.join('、')}'];
}

/// 整張命盤的文字。[periods] 為目前疊上的運限（依大限→流年→小限→流月→流日→流時的順序傳入）；
/// [year]、[age] 為疊盤的流年與虛歲（沒疊時傳 null）。
/// [footer] 為 false 時不加最後一行給外部 AI 的提示（內建 AI 助教的提問另有指示）。
String chartText(zw.Chart c,
    {List<zw.Period> periods = const [], int? year, int? age, bool footer = true}) {
  final pillars = bz.pillarsText(bz.baziPillars(c));
  final sihua = [
    for (final h in const ['祿', '權', '科', '忌'])
      if (c.sihuaMap[h] != null) '${c.sihuaMap[h]}化$h入${_whereNatal(c, c.sihuaMap[h]!)}'
  ];
  final selfHua = pt.selfHuaOf(c);
  final lines = <String>[
    '【紫微斗數命盤】',
    '性別：${c.gender}',
    '公曆：${c.birthY}-${c.birthM.toString().padLeft(2, '0')}-${c.birthD.toString().padLeft(2, '0')} ${c.birthTime}',
    '農曆：${c.lunar}（${zw.zhiChars[c.hourZhiIndex]}時），${c.yearGz}年',
    '八字：$pillars',
    '五行局：${c.bureau}',
    '命宮：${c.ming.zhi}；身宮：${c.shen.zhi}（${_pn(c.shen.name)}）',
    '生年四化：${sihua.join('、')}',
    _schoolLine(c.school),
    if (c.school.childhood != '全書童限') '起運前算法：${c.school.childhood}',
    if (c.twinOrder >= 3) '多胞胎：第 ${c.twinOrder} 胎，原盤${c.school.multipleBirthPalace}立極（手動指定）',
    if (c.birthY < 1900 || c.birthY > 2100) '曆法：前推格里曆、UTC+8 現代農曆回推；可能與歷代官曆不同，遠期近午夜可能差一天。',
    if (c.twinOrder == 2) '雙胞胎：次胎（以遷移立極）',
    '',
    '【十二宮】（星曜後括號為亮度；化祿權科忌為生年四化）',
  ];
  final order = [for (final n in zw.palaceNames) c.palaces.indexWhere((p) => p.name == n)];
  for (final i in order) {
    final p = c.palaces[i];
    final mains = [for (final s in p.stars) if (zw.mainStars.contains(s)) _star(p, s)];
    final others = [for (final s in p.stars) if (!zw.mainStars.contains(s)) _star(p, s)];
    final dec = p.decade == null ? '' : '｜大限${p.decade![0]}-${p.decade![1]}歲';
    final sh = [
      for (final h in selfHua)
        if (h.palace == i) '${h.kind}自化${h.hua}（${h.star}）'
    ];
    lines.add('${_pn(p.name)}（${p.gan}${p.zhi}）$dec'
        '${i == c.shenIndex ? '｜身宮' : ''}'
        '｜主星：${mains.isEmpty ? '無（空宮）' : mains.join('、')}'
        '｜其他：${others.isEmpty ? '無' : others.join('、')}'
        '${sh.isEmpty ? '' : '｜${sh.join('、')}'}');
  }
  if (periods.isNotEmpty) {
    lines
      ..add('')
      ..add('【運限】${year == null ? '' : '$year年'}${age == null ? '' : '（虛歲$age）'}');
    for (final p in periods) {
      lines.addAll(periodLines(c, p));
    }
  }
  if (footer) {
    lines
      ..add('')
      ..add('（以上由紫微斗數排盤 App 產生。請依此命盤，以紫微斗數的宮位、星曜與四化分析，並說明依據哪一宮、哪些星。）');
  }
  return zw.PalaceNaming.text(lines.join('\n'));
}

/// 高解析長圖下半的文字：整盤文字逐行；隱私遮罩時去掉公曆、農曆、八字三行（同 chart_text.js longImageLines）
List<String> longImageLines(String text, {bool privacy = false}) {
  final ls = text.split('\n');
  return privacy ? [for (final l in ls) if (!RegExp(r'^(公曆|農曆|八字)：').hasMatch(l)) l] : ls;
}

// ── AI 回答裡的宮名（點了回盤面標出該宮；同 PWA chart_text.js palaceMentions）──────────

final RegExp _mentionRe =
    RegExp(r'(大限|流年|小限)?(命|兄弟|夫妻|子女|財帛|疾厄|遷移|交友|僕役|奴僕|官祿|事業|田宅|福德|父母)宮');

/// 文字裡提到的宮名：(起點, 終點, 地支索引)。「大限／流年／小限」開頭的取該運限的宮
/// （沒疊運限時不連結），其餘取本命。僕役、奴僕、事業等別名照常辨識。
List<(int, int, int)> palaceMentions(String text, zw.Chart chart, [zw.Overlay? ov]) {
  final out = <(int, int, int)>[];
  for (final m in _mentionRe.allMatches(text)) {
    final name = zw.palaceName('${m.group(2)}宮');
    final layer = m.group(1);
    int? idx;
    if (layer == null) {
      for (final p in chart.palaces) {
        if (p.name == name) idx = p.index;
      }
    } else if (ov != null) {
      final per = layer == '大限' ? ov.decade : layer == '流年' ? ov.annual : ov.small;
      for (final e in per.names.entries) {
        if (zw.palaceName(e.value) == name) idx = e.key;
      }
    }
    if (idx != null) out.add((m.start, m.end, idx));
  }
  return out;
}
