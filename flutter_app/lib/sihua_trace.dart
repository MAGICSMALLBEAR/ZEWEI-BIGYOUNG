import 'palace_tools.dart';
import 'ziwei.dart' as zw;

/// 追蹤鏈終止原因
enum TraceEndReason {
  selfHua,     // 同宮自化終止
  cycle,       // 閉環循環（回頭重複進入某宮）
  maxSteps,    // 達到最大推算步數
}

/// 追蹤鏈中的單一步驟
class TraceStep {
  final int stepIndex;         // 步驟序號（從 1 起算）
  final int sourcePalace;      // 發射宮位索引 (0~11)
  final String sourceName;     // 發射宮名稱（例如：命宮、官祿宮）
  final String sourceGanZhi;   // 發射宮干支（例如：甲子、丙寅）
  final String hua;            // '祿', '權', '科', '忌'
  final String star;           // 四化星曜
  final int targetPalace;      // 接收宮位索引 (0~11)
  final String targetName;     // 接收宮名稱
  final String targetGanZhi;   // 接收宮干支
  final bool isSelf;           // 是否同宮自化 (source == target)
  final int clashPalace;       // 對宮索引 (target + 6) % 12
  final String clashName;      // 對宮名稱（受沖宮位）

  TraceStep({
    required this.stepIndex,
    required this.sourcePalace,
    required this.sourceName,
    required this.sourceGanZhi,
    required this.hua,
    required this.star,
    required this.targetPalace,
    required this.targetName,
    required this.targetGanZhi,
    required this.isSelf,
    required this.clashPalace,
    required this.clashName,
  });

  String get summary =>
      '$sourceName($sourceGanZhi) 飛化$hua($star) ──► $targetName($targetGanZhi)'
      '${isSelf ? '【同宮自化】' : ''}';
}

/// 追蹤鏈完整分析結果
class SihuaTraceResult {
  final String mode;                  // '忌轉忌', '祿轉祿', '權轉權', '科轉科'
  final String hua;                   // '忌', '祿', '權', '科'
  final int initialPalace;            // 起點宮位索引
  final String initialPalaceName;     // 起點宮名稱
  final List<TraceStep> steps;        // 推算步驟列表
  final TraceEndReason endReason;     // 終止原因
  final int? cycleBackToStep;         // 若有閉環，回圈回到第幾步（1-based）
  final int finalPalace;              // 最終落點宮位
  final String finalPalaceName;       // 最終落點宮名
  final int finalClashPalace;         // 最終所沖之宮位 (忌轉忌尤為關鍵)
  final String finalClashPalaceName;  // 最終所沖宮名
  final String storySummary;          // 白話故事總結

  SihuaTraceResult({
    required this.mode,
    required this.hua,
    required this.initialPalace,
    required this.initialPalaceName,
    required this.steps,
    required this.endReason,
    this.cycleBackToStep,
    required this.finalPalace,
    required this.finalPalaceName,
    required this.finalClashPalace,
    required this.finalClashPalaceName,
    required this.storySummary,
  });

  bool get hasClashWarning => hua == '忌' && !steps.last.isSelf;
  bool get hasCycle => endReason == TraceEndReason.cycle;
  bool get hasSelfHua => endReason == TraceEndReason.selfHua;
}

/// 四化追蹤鏈推算引擎
class SihuaTraceEngine {
  /// 執行追蹤鏈推算
  /// [chart] 命盤物件
  /// [startPalace] 起點宮位索引 (0~11)
  /// [hua] 追蹤之化神：'忌' (預設), '祿', '權', '科'
  /// [maxSteps] 最大步數防止無限迴圈（預設 8 步）
  static SihuaTraceResult trace({
    required zw.Chart chart,
    required int startPalace,
    String hua = '忌',
    int maxSteps = 8,
  }) {
    if (startPalace < 0 || startPalace > 11) {
      throw RangeError.range(startPalace, 0, 11, 'startPalace');
    }

    final modeName = '$hua轉$hua';
    final steps = <TraceStep>[];
    final visited = <int>[startPalace];
    int curPalace = startPalace;
    TraceEndReason endReason = TraceEndReason.maxSteps;
    int? cycleBackStep;

    for (var i = 1; i <= maxSteps; i++) {
      // 查當前宮位飛出之目標化曜
      final fromList = flyingFrom(chart, curPalace);
      final mark = fromList.firstWhere((m) => m.hua == hua);

      final srcP = chart.palaces[curPalace];
      final tgtP = chart.palaces[mark.target];
      final clashIdx = (mark.target + 6) % 12;
      final clashP = chart.palaces[clashIdx];

      final step = TraceStep(
        stepIndex: i,
        sourcePalace: curPalace,
        sourceName: srcP.name,
        sourceGanZhi: '${srcP.gan}${srcP.zhi}',
        hua: hua,
        star: mark.star,
        targetPalace: mark.target,
        targetName: tgtP.name,
        targetGanZhi: '${tgtP.gan}${tgtP.zhi}',
        isSelf: mark.self,
        clashPalace: clashIdx,
        clashName: clashP.name,
      );

      steps.add(step);

      // 檢查終止條件 1: 同宮自化
      if (mark.self) {
        endReason = TraceEndReason.selfHua;
        break;
      }

      // 檢查終止條件 2: 閉環循環（next 宮位先前已經訪問過）
      final prevIndex = visited.indexOf(mark.target);
      if (prevIndex != -1) {
        endReason = TraceEndReason.cycle;
        cycleBackStep = prevIndex + 1; // 1-based index
        break;
      }

      visited.add(mark.target);
      curPalace = mark.target;
    }

    final lastStep = steps.last;
    final finalPalace = lastStep.targetPalace;
    final finalPalaceName = lastStep.targetName;
    final finalClashPalace = lastStep.clashPalace;
    final finalClashPalaceName = lastStep.clashName;

    final summary = _buildSummary(
      modeName: modeName,
      startName: chart.palaces[startPalace].name,
      steps: steps,
      endReason: endReason,
      cycleStep: cycleBackStep,
    );

    return SihuaTraceResult(
      mode: modeName,
      hua: hua,
      initialPalace: startPalace,
      initialPalaceName: chart.palaces[startPalace].name,
      steps: steps,
      endReason: endReason,
      cycleBackToStep: cycleBackStep,
      finalPalace: finalPalace,
      finalPalaceName: finalPalaceName,
      finalClashPalace: finalClashPalace,
      finalClashPalaceName: finalClashPalaceName,
      storySummary: summary,
    );
  }

  /// 診斷四大常見生活主題情境
  /// 1. 💰 錢財破耗鏈（以財帛宮或田宅宮為起點忌轉忌）
  /// 2. 💼 職場事業發展與地雷（以官祿宮為起點忌轉忌 / 祿轉祿）
  /// 3. ❤️ 感情阻礙與盲點（以夫妻宮或福德宮為起點忌轉忌）
  /// 4. 🍀 貴人福份與生財機遇（以命宮或生年祿所在宮為起點祿轉祿）
  static SihuaTraceResult traceTopic({
    required zw.Chart chart,
    required String topicKey, // 'wealth', 'career', 'romance', 'opportunity'
  }) {
    switch (topicKey) {
      case 'wealth':
        // 財富破耗鏈：以財帛宮為起點忌轉忌
        final wealthIdx = chart.palaces.indexWhere((p) => p.name == '財帛');
        return trace(chart: chart, startPalace: wealthIdx != -1 ? wealthIdx : 0, hua: '忌');
      case 'career':
        // 職場地雷鏈：以官祿宮為起點忌轉忌
        final careerIdx = chart.palaces.indexWhere((p) => p.name == '官祿');
        return trace(chart: chart, startPalace: careerIdx != -1 ? careerIdx : 0, hua: '忌');
      case 'romance':
        // 感情盲點鏈：以夫妻宮為起點忌轉忌
        final romanceIdx = chart.palaces.indexWhere((p) => p.name == '夫妻');
        return trace(chart: chart, startPalace: romanceIdx != -1 ? romanceIdx : 0, hua: '忌');
      case 'opportunity':
        // 貴人發財機遇：以命宮為起點祿轉祿
        final mingIdx = chart.mingIndex;
        return trace(chart: chart, startPalace: mingIdx, hua: '祿');
      default:
        return trace(chart: chart, startPalace: chart.mingIndex, hua: '忌');
    }
  }

  /// 大耕老師「祿隨忌走」進階比對：比對化祿鏈與化忌鏈的終點交會
  static String compareLuJiIntersection({
    required zw.Chart chart,
    required int startPalace,
  }) {
    final luTrace = trace(chart: chart, startPalace: startPalace, hua: '祿');
    final jiTrace = trace(chart: chart, startPalace: startPalace, hua: '忌');

    final luTgt = luTrace.finalPalaceName;
    final jiTgt = jiTrace.finalPalaceName;
    final jiClash = jiTrace.finalClashPalaceName;

    if (luTgt == jiTgt) {
      return '【祿忌同宮】本宮化祿與化忌最終匯聚於同一宮（$luTgt宮），此為吉凶並見、大起大落之象，先得後失或好事多磨！';
    } else if (luTgt == jiClash) {
      return '【祿入被沖宮】化祿最終進入【$luTgt宮】，但化忌恰好在對宮反沖此宮！代表此處得到的機遇、財物容易因對宮事務而遭波及破耗！';
    } else {
      return '【祿忌分途】化祿利益流向【$luTgt宮】，而化忌破耗壓力流向【$jiTgt宮】（沖$jiClash宮）。好處在$luTgt，防守重點在$jiTgt。';
    }
  }

  static String _buildSummary({
    required String modeName,
    required String startName,
    required List<TraceStep> steps,
    required TraceEndReason endReason,
    int? cycleStep,
  }) {
    final buffer = StringBuffer();
    buffer.write('【$modeName因果脈絡】從$startName出發，');

    if (steps.isEmpty) return '未能推算路徑。';

    final chainStr = steps.map((s) => '${s.sourceName}→${s.targetName}').join('，再由');
    buffer.write('經由 $chainStr。');

    if (endReason == TraceEndReason.selfHua) {
      buffer.write(' 最終在【${steps.last.targetName}】同宮自化，能量自我消化終止。');
    } else if (endReason == TraceEndReason.cycle) {
      buffer.write(' 最終形成閉環回圈，回到第 $cycleStep 步之循環！');
    }

    if (modeName.contains('忌') && endReason != TraceEndReason.selfHua) {
      buffer.write(' 最終化忌落在【${steps.last.targetName}】，直沖對宮【${steps.last.clashName}】！');
    }

    return buffer.toString();
  }
}
