import '../lib/fortune_curve_engine.dart';
import '../lib/ziwei.dart' as zw;

void main() {
  print('=== 開始驗證一生大運起伏走勢評估引擎 ===');
  final problems = <String>[];

  final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
  final report = FortuneCurveEngine.evaluate(chart);

  // 1. 驗證大限點數數量
  if (report.decadePoints.length < 8) {
    problems.add('大限點數少於 8 個（實際：${report.decadePoints.length}）');
  } else {
    print('PASS 大限點數共 ${report.decadePoints.length} 個');
  }

  // 2. 驗證流年點數數量
  if (report.annualPoints.isEmpty) {
    problems.add('流年點數為空');
  } else {
    print('PASS 流年點數共 ${report.annualPoints.length} 個');
  }

  // 3. 驗證頂峰與低谷標記
  if (!report.decadePoints.any((p) => p.isPeak)) {
    problems.add('未能成功標記波峰（Peak）');
  } else {
    print('PASS 成功標記人生頂峰：${report.bestDecade.label}，評分：${report.bestDecade.score}');
  }

  if (!report.decadePoints.any((p) => p.isTrough)) {
    problems.add('未能成功標記波谷（Trough）');
  } else {
    print('PASS 成功標記人生波谷：${report.challengingDecade.label}，評分：${report.challengingDecade.score}');
  }

  // 4. 驗證大盤總結
  if (!report.lifeStrategySummary.contains('高峰') && !report.lifeStrategySummary.contains('頂峰')) {
    problems.add('大盤總結內容不正確');
  } else {
    print('PASS 大盤戰略總結生成正確');
  }

  print('----------------------------------------');
  if (problems.isEmpty) {
    print('PASS 一生大運走勢評估引擎測試全部通過！');
  } else {
    print('FAIL 測試失敗：');
    for (final p in problems) {
      print('  - $p');
    }
    throw StateError('測試失敗');
  }
}
