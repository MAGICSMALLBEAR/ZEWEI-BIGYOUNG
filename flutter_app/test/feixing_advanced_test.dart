import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/palace_tools.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('欽天自化法象生年 (faxiangOf) 跨宮溯源與體用判定', () {
    final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final fx = faxiangOf(chart);
    for (final item in fx) {
      expect(item.palace, inInclusiveRange(0, 11));
      expect(item.birthPalace, inInclusiveRange(0, 11));
      expect(item.summary, isNotEmpty);
      expect(['內用內體', '內用外體', '外用內體', '外用外體'], contains(item.relationType));
    }
  });

  test('飛星特殊忌格 (scanSpecialJiPatterns) 掃描與分類', () {
    final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final patterns = scanSpecialJiPatterns(chart);
    for (final p in patterns) {
      expect(p.name, isNotEmpty);
      expect(p.summary, isNotEmpty);
      expect(p.sourcePalace, inInclusiveRange(0, 11));
      expect(p.targetPalace, inInclusiveRange(0, 11));
    }
  });

  test('六內六外宮體用得失矩陣 (evaluateInternalExternalMatrix)', () {
    final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final matrix = evaluateInternalExternalMatrix(chart);
    final total = matrix.inToIn.total + matrix.inToOut.total + matrix.outToIn.total + matrix.outToOut.total;
    expect(total, 48); // 12 宮 × 4 化 = 48
    expect(matrix.archetype, isNotEmpty);
    expect(matrix.archetypeDesc, isNotEmpty);
  });
}
