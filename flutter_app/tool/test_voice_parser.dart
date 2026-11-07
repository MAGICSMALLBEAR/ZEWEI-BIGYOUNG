import '../lib/voice_birth_parser.dart';

void main() {
  print('=== 開始驗證語音生辰解析器（國語 / 台語 / 英文）===');
  final problems = <String>[];

  // 1. 國語測試
  final m1 = VoiceBirthParser.parse('民國七十九年七月十二日早上四點五十六分 男');
  if (m1.year != 1990 || m1.month != 7 || m1.day != 12 || m1.hour != 4 || m1.minute != 56 || m1.gender != '男') {
    problems.add('國語測試 1 失敗：${m1.summary}');
  }

  final m2 = VoiceBirthParser.parse('西元一九八五年十月二十八號 下午三點半 女');
  if (m2.year != 1985 || m2.month != 10 || m2.day != 28 || m2.hour != 15 || m2.minute != 30 || m2.gender != '女') {
    problems.add('國語測試 2 失敗：${m2.summary}');
  }

  final m3 = VoiceBirthParser.parse('2000年8月15日 寅時 男');
  if (m3.year != 2000 || m3.month != 8 || m3.day != 15 || m3.hour != 4 || m3.gender != '男') {
    problems.add('國語時辰測試失敗：${m3.summary}');
  }

  // 2. 台語測試
  final t1 = VoiceBirthParser.parse('千九百九十年七月十二下晡四點五十六 查某');
  if (t1.year != 1990 || t1.month != 7 || t1.day != 12 || t1.hour != 16 || t1.minute != 56 || t1.gender != '女') {
    problems.add('台語測試 1 失敗：${t1.summary}');
  }

  final t2 = VoiceBirthParser.parse('民國七十九年十月二十八透早四點 查埔');
  if (t2.year != 1990 || t2.month != 10 || t2.day != 28 || t2.hour != 4 || t2.gender != '男') {
    problems.add('台語測試 2 失敗：${t2.summary}');
  }

  // 3. 英文測試
  final e1 = VoiceBirthParser.parse('July 12 1990 at 4:56 AM Male');
  if (e1.year != 1990 || e1.month != 7 || e1.day != 12 || e1.hour != 4 || e1.minute != 56 || e1.gender != '男') {
    problems.add('英文測試 1 失敗：${e1.summary}');
  }

  final e2 = VoiceBirthParser.parse('Born on October 28th 1985 3:30 pm female');
  if (e2.year != 1985 || e2.month != 10 || e2.day != 28 || e2.hour != 15 || e2.minute != 30 || e2.gender != '女') {
    problems.add('英文測試 2 失敗：${e2.summary}');
  }

  final e3 = VoiceBirthParser.parse('1990-07-12 04:56 boy');
  if (e3.year != 1990 || e3.month != 7 || e3.day != 12 || e3.hour != 4 || e3.minute != 56) {
    problems.add('英文 ISO 測試失敗：${e3.summary}');
  }

  print('----------------------------------------');
  if (problems.isEmpty) {
    print('PASS  所有國語、台語、英文語音解析測試全部通過！');
  } else {
    print('FAIL  發現 ${problems.length} 個問題：');
    for (final p in problems) {
      print(' - $p');
    }
  }
}
