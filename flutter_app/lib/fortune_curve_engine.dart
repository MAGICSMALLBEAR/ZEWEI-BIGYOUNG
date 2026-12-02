import 'ziwei.dart' as zw;

/// 大限/流年運勢資料節點
class FortuneCurvePoint {
  final int age;                  // 虛歲年齡
  final int year;                 // 公曆西元年
  final String label;             // 標籤（如：35歲 (2025) 甲辰）
  final double score;             // 評分 (0~100)
  final String stageName;         // 階段名稱（如：大限命宮·天府）
  final String keyword;           // 核心關鍵詞（如：事業騰飛、防守避煞）
  final List<String> highlights;  // 吉凶亮點星曜
  final bool isPeak;              // 是否為波峰（黃金期）
  final bool isTrough;            // 是否為波谷（低谷防守期）
  final String advice;            // 大耕老師處世心法

  FortuneCurvePoint({
    required this.age,
    required this.year,
    required this.label,
    required this.score,
    required this.stageName,
    required this.keyword,
    required this.highlights,
    this.isPeak = false,
    this.isTrough = false,
    required this.advice,
  });
}

/// 一生大運分析報告
class LifeFortuneReport {
  final List<FortuneCurvePoint> decadePoints;   // 9 個大限節點
  final List<FortuneCurvePoint> annualPoints;   // 近 10～20 年逐年流年節點
  final FortuneCurvePoint bestDecade;           // 人生最頂峰大限
  final FortuneCurvePoint challengingDecade;    // 人生最需防守大限
  final String lifeStrategySummary;            // 一生總體戰略佈局總結

  LifeFortuneReport({
    required this.decadePoints,
    required this.annualPoints,
    required this.bestDecade,
    required this.challengingDecade,
    required this.lifeStrategySummary,
  });
}

/// 一生大運起伏曲線評估引擎
class FortuneCurveEngine {
  /// 評估整張命盤的一生大運走勢
  static LifeFortuneReport evaluate(zw.Chart chart) {
    final birthYear = chart.birthY;

    // 1. 取得並排序 12 宮中帶有大限年齡的宮位
    final decadePalaces = [
      for (final p in chart.palaces)
        if (p.decade != null) p
    ]..sort((a, b) => a.decade![0].compareTo(b.decade![0]));

    final decadePoints = <FortuneCurvePoint>[];

    // 2. 逐一計算各大限評分
    for (var i = 0; i < decadePalaces.length; i++) {
      final p = decadePalaces[i];
      final startAge = p.decade![0];
      final endAge = p.decade![1];
      final midAge = (startAge + endAge) ~/ 2;
      final midYear = birthYear + midAge - 1;

      // 大限天干起大限四化
      final ganIdx = zw.ganChars.indexOf(p.gan);
      final sihuaStars = zw.sihuaQuad(ganIdx, chart.geng, chart.school);
      final dLu = sihuaStars[0];
      final dQuan = sihuaStars[1];
      final dKe = sihuaStars[2];
      final dJi = sihuaStars[3];

      // 分析大限三方四正 (命、財、官、遷)
      final mingIdx = p.index;
      final qianIdx = (mingIdx + 6) % 12;
      final caiIdx = (mingIdx + 4) % 12;
      final guanIdx = (mingIdx + 8) % 12;
      final sanfangIndices = [mingIdx, qianIdx, caiIdx, guanIdx];

      double rawScore = 60.0; // 基準分
      final highlights = <String>[];

      for (final idx in sanfangIndices) {
        final curP = chart.palaces[idx];
        final isMing = idx == mingIdx;
        final isQian = idx == qianIdx;
        final posW = isMing ? 1.0 : 0.6;

        // 主星廟旺利陷與五行生剋（本宮空宮時借對宮主星，權重 0.7）
        var curMains = curP.stars.where(zw.mainStars.contains).toList();
        var mainAtten = 1.0;
        if (isMing && curMains.isEmpty) {
          curMains = chart.palaces[zw.opposite(idx)].stars.where(zw.mainStars.contains).toList();
          mainAtten = 0.7;
        }
        for (final s in curMains) {
          var b = curP.brightness[s] ?? '';
          if (b.isEmpty) {
            final t = zw.brightnessTableFor(chart.school.brightnessSchool)[s] ?? '';
            if (idx < t.length && t[idx] != '-') b = t[idx];
          }
          final bw = zw.brightnessScore(b);
          final (wxRel, wxW) = zw.wuxingRelation(s, idx);
          rawScore += (bw * 0.8 + wxW * 0.8) * posW * mainAtten;
          if (isMing) {
            if (bw >= 1.5 && !highlights.contains('主星廟旺')) highlights.add('主星廟旺');
            if (bw <= -1.0 && !highlights.contains('主星落陷')) highlights.add('主星落陷');
            if (wxRel == '宮生星' && !highlights.contains('宮生主星')) highlights.add('宮生主星');
            if (wxRel == '宮剋星' && !highlights.contains('宮剋主星')) highlights.add('宮剋主星');
          }
        }

        // 本命四化
        if (curP.sihuaMarks.values.contains('祿')) {
          rawScore += (isMing ? 6 : 4);
          highlights.add('${zw.pn(curP.name)}生年祿');
          for (final e in curP.sihuaMarks.entries) {
            if (e.value == '祿') {
              final b = curP.brightness[e.key] ?? '';
              if (b == '廟' || b == '旺') rawScore += 1.2;
              if (b == '陷') rawScore -= 1.0;
            }
          }
        }
        if (curP.sihuaMarks.values.contains('權')) {
          rawScore += (isMing ? 4 : 3);
          highlights.add('${zw.pn(curP.name)}生年權');
        }
        if (curP.sihuaMarks.values.contains('科')) {
          rawScore += (isMing ? 4 : 2);
        }
        if (curP.sihuaMarks.values.contains('忌')) {
          rawScore -= (isMing ? 8 : (isQian ? 7 : 4));
          highlights.add('${zw.pn(curP.name)}生年忌');
          for (final e in curP.sihuaMarks.entries) {
            if (e.value == '忌') {
              final b = curP.brightness[e.key] ?? '';
              if (b == '陷' || b == '不' || b == '閒') rawScore -= 1.5;
            }
          }
        }

        // 大限四化落宮（兼顧星曜廟旺）
        if (curP.stars.contains(dLu)) {
          rawScore += (isMing ? 8 : 5);
          highlights.add('大限化祿($dLu)');
          final b = curP.brightness[dLu] ?? '';
          if (b == '廟' || b == '旺') {
            rawScore += 1.2;
          } else if (b == '陷') {
            rawScore -= 1.0;
          }
        }
        if (curP.stars.contains(dQuan)) {
          rawScore += (isMing ? 5 : 3);
        }
        if (curP.stars.contains(dKe)) {
          rawScore += (isMing ? 4 : 2);
        }
        if (curP.stars.contains(dJi)) {
          rawScore -= (isMing ? 10 : (isQian ? 9 : 5));
          highlights.add('大限化忌($dJi)');
          final b = curP.brightness[dJi] ?? '';
          if (b == '陷' || b == '不' || b == '閒') rawScore -= 1.5;
        }

        // 吉星／煞星加減（含廟旺調幅）
        for (final s in curP.stars) {
          final sbw = zw.brightnessScore(curP.brightness[s]);
          if (s == '左輔' || s == '右弼' || s == '天魁' || s == '天鉞' || s == '祿存') {
            rawScore += 2.0;
          } else if (s == '文昌' || s == '文曲') {
            rawScore += 1.0 + sbw * 0.4;
          } else if (s == '擎羊' || s == '陀羅') {
            rawScore -= 3.0 - sbw * 0.35;
          } else if (s == '火星' || s == '鈴星') {
            rawScore -= 2.5 - sbw * 0.35;
          } else if (s == '地空' || s == '地劫') {
            rawScore -= 2.0;
          }
        }
      }

      // 歸一化分數至 30~95
      final clampedScore = (rawScore.clamp(30.0, 95.0) * 10).round() / 10.0;

      final mainNames = p.stars.where(zw.mainStars.contains).toList();
      final stageName = '大限【${zw.pn(p.name)}】${mainNames.isEmpty ? '借星' : mainNames.join()}';

      final (keyword, advice) = _getDecadeKeywordAndAdvice(clampedScore, p.name);

      decadePoints.add(FortuneCurvePoint(
        age: midAge,
        year: midYear,
        label: '$startAge-$endAge歲 (${p.gan}${p.zhi})',
        score: clampedScore,
        stageName: stageName,
        keyword: keyword,
        highlights: highlights.take(4).toList(),
        advice: advice,
      ));
    }

    // 標記波峰（Peak）與波谷（Trough）
    decadePoints.sort((a, b) => b.score.compareTo(a.score));
    final best = decadePoints.first;
    decadePoints.sort((a, b) => a.score.compareTo(b.score));
    final challenging = decadePoints.first;

    // 還原年齡順序
    decadePoints.sort((a, b) => a.age.compareTo(b.age));
    for (final pt in decadePoints) {
      if (pt.label == best.label) {
        decadePoints[decadePoints.indexOf(pt)] = FortuneCurvePoint(
          age: pt.age,
          year: pt.year,
          label: pt.label,
          score: pt.score,
          stageName: pt.stageName,
          keyword: pt.keyword,
          highlights: pt.highlights,
          isPeak: true,
          advice: pt.advice,
        );
      } else if (pt.label == challenging.label) {
        decadePoints[decadePoints.indexOf(pt)] = FortuneCurvePoint(
          age: pt.age,
          year: pt.year,
          label: pt.label,
          score: pt.score,
          stageName: pt.stageName,
          keyword: pt.keyword,
          highlights: pt.highlights,
          isTrough: true,
          advice: pt.advice,
        );
      }
    }

    // 3. 計算近 10 年逐年流年微觀走勢（以當前年份前後各 5 年）
    final currentYear = DateTime.now().year;
    final annualPoints = <FortuneCurvePoint>[];
    for (var yr = currentYear - 3; yr <= currentYear + 6; yr++) {
      final age = yr - birthYear + 1;
      final gzIdx = (yr - 4) % 10;
      final zhiIdx = (yr - 4) % 12;
      final gzStr = '${zw.ganChars[gzIdx]}${zw.zhiChars[zhiIdx]}';

      // 流年天干四化
      final aSihua = zw.sihuaQuad(gzIdx, chart.geng, chart.school);
      final aLu = aSihua[0];
      final aJi = aSihua[3];

      // 太歲入卦落宮
      final taiSuiPalace = chart.palaces[zhiIdx];
      double aScore = 58.0;
      final aHighlights = <String>[];

      final (tsStrength, _) = zw.palaceStrengthSummary(chart, zhiIdx);
      aScore += tsStrength * 0.9;
      if (tsStrength >= 2.0) aHighlights.add('得地助旺');
      if (tsStrength <= -1.5) aHighlights.add('落陷受剋');

      if (taiSuiPalace.stars.contains(aLu)) {
        aScore += 12;
        aHighlights.add('流年化祿');
        final b = taiSuiPalace.brightness[aLu] ?? '';
        if (b == '廟' || b == '旺') {
          aScore += 2;
          aHighlights.add('廟旺化祿');
        }
      }
      if (taiSuiPalace.stars.contains(aJi)) {
        aScore -= 14;
        aHighlights.add('流年化忌');
        final b = taiSuiPalace.brightness[aJi] ?? '';
        if (b == '陷' || b == '不' || b == '閒') {
          aScore -= 2;
          aHighlights.add('落陷化忌');
        }
      }
      if (taiSuiPalace.sihuaMarks.values.contains('祿')) {
        aScore += 8;
        aHighlights.add('疊本命祿');
      }
      if (taiSuiPalace.sihuaMarks.values.contains('忌')) {
        aScore -= 10;
        aHighlights.add('疊本命忌');
      }

      final clampedAScore = (aScore.clamp(35.0, 92.0) * 10).round() / 10.0;
      annualPoints.add(FortuneCurvePoint(
        age: age,
        year: yr,
        label: '$yr年 ($gzStr)',
        score: clampedAScore,
        stageName: '流年太歲落【${zw.pn(taiSuiPalace.name)}】',
        keyword: clampedAScore >= 65 ? '乘風破浪' : (clampedAScore <= 48 ? '沉潛蓄力' : '穩步前行'),
        highlights: aHighlights,
        advice: clampedAScore >= 65
            ? '主動把握新機遇，擴大合作版圖。'
            : (clampedAScore <= 48 ? '保守防守，重視健康與合約細節。' : '平穩發展，厚積薄發。'),
      ));
    }

    final summary = '你的一生運勢大盤在【${best.label}】達到人生能量最頂峰（${best.stageName}），'
        '利於建立一生事業基業與財富積累；而在【${challenging.label}】處於低谷沉潛期（${challenging.stageName}），'
        '此階段宜守不宜攻，以退為進、修身養性，方能平安度過風浪！';

    return LifeFortuneReport(
      decadePoints: decadePoints,
      annualPoints: annualPoints,
      bestDecade: best,
      challengingDecade: challenging,
      lifeStrategySummary: summary,
    );
  }

  static (String, String) _getDecadeKeywordAndAdvice(double score, String palaceName) {
    if (score >= 78) {
      return (
        '黃金鼎盛 · 大展鴻圖',
        '大耕老師曰：此十年為一生黃金大運！資源、貴人與魄力俱足，應克服保守心態大膽開拓，建立不可替代之事業版圖！'
      );
    } else if (score >= 65) {
      return (
        '穩健向上 · 豐衣足食',
        '大耕老師曰：運勢平穩上升，順風順水。重視現金流與家庭積累，多結善緣，穩紮穩打便能收穫碩果。'
      );
    } else if (score >= 50) {
      return (
        '磨礪積累 · 厚積薄發',
        '大耕老師曰：運勢持平多勞，一分耕耘一分收穫。此階段專注於本業技能深造，不眼高手低，為下一波大運鋪路。'
      );
    } else {
      return (
        '沉潛防守 · 避坑修身',
        '大耕老師曰：風浪考驗較多之大限！切忌高槓桿借貸或盲目創業，守住老本，以主動進修、運動養生化解煞氣。'
      );
    }
  }
}
