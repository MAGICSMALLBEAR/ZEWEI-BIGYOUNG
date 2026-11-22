import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/voice_birth_parser.dart';

void main() {
  group('VoiceBirthParser - English', () {
    test('standard format with AM/PM and colon', () {
      final res = VoiceBirthParser.parse('July 12 1990 at 4:56 AM Male', preferredLang: 'en');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 4);
      expect(res.minute, 56);
      expect(res.gender, '男');
      expect(res.languageDetected, contains('英文'));
    });

    test('ordinal date with PM', () {
      final res = VoiceBirthParser.parse('October 28th 1985 3:30 pm female', preferredLang: 'en');
      expect(res.isValid, isTrue);
      expect(res.year, 1985);
      expect(res.month, 10);
      expect(res.day, 28);
      expect(res.hour, 15);
      expect(res.minute, 30);
      expect(res.gender, '女');
    });

    test('speech format without colon: 4 56 am', () {
      final res = VoiceBirthParser.parse('July 12 1990 4 56 am male', preferredLang: 'en');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 4);
      expect(res.minute, 56);
      expect(res.gender, '男');
    });

    test('day before month: 12th of July 1990 with a.m. periods', () {
      final res = VoiceBirthParser.parse('12th of July 1990 at 4:56 a.m. male', preferredLang: 'en');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 4);
      expect(res.minute, 56);
      expect(res.gender, '男');
    });

    test('same month and day number (July 7)', () {
      final res = VoiceBirthParser.parse('July 7th 1990 7:07 am male', preferredLang: 'en');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 7);
      expect(res.hour, 7);
      expect(res.minute, 7);
      expect(res.gender, '男');
    });

    test('spoken afternoon time: 3 30 in the afternoon female', () {
      final res = VoiceBirthParser.parse('October 28 1985 3 30 in the afternoon female', preferredLang: 'en');
      expect(res.isValid, isTrue);
      expect(res.year, 1985);
      expect(res.month, 10);
      expect(res.day, 28);
      expect(res.hour, 15);
      expect(res.minute, 30);
      expect(res.gender, '女');
    });

    test('ISO date with time', () {
      final res = VoiceBirthParser.parse('1990-07-12 04:56 Male', preferredLang: 'en');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 4);
      expect(res.minute, 56);
      expect(res.gender, '男');
    });

    test('automatic language detection for English', () {
      final res = VoiceBirthParser.parse('July 12 1990 4:56 AM Male');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.languageDetected, contains('英文'));
    });
  });

  group('VoiceBirthParser - Taiwanese', () {
    test('traditional Taiwanese colloquial with tsa-boo', () {
      final res = VoiceBirthParser.parse('千九百九十年七月十二下晡四點五十六 查某', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 16);
      expect(res.minute, 56);
      expect(res.gender, '女');
      expect(res.languageDetected, contains('台語'));
    });

    test('mixed numeric Taiwanese with tsa-boo', () {
      final res = VoiceBirthParser.parse('千九百90年7月12號 下晝4點56分 查某', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 16);
      expect(res.minute, 56);
      expect(res.gender, '女');
    });

    test('Taiwanese with ROC year and thau-tsa (early morning)', () {
      final res = VoiceBirthParser.parse('民國七十九年十月二十八透早四點 查埔', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 10);
      expect(res.day, 28);
      expect(res.hour, 4);
      expect(res.minute, 0);
      expect(res.gender, '男');
    });

    test('Taiwanese with tsa-poo homophone 查甫 and half hour', () {
      final res = VoiceBirthParser.parse('民國79年10月28號 早起4點半 查甫', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 10);
      expect(res.day, 28);
      expect(res.hour, 4);
      expect(res.minute, 30);
      expect(res.gender, '男');
    });

    test('Taiwanese noon (中晝十二點)', () {
      final res = VoiceBirthParser.parse('兩千零四年五月初五 中晝十二點 查埔', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 2004);
      expect(res.month, 5);
      expect(res.day, 5);
      expect(res.hour, 12);
      expect(res.minute, 0);
      expect(res.gender, '男');
    });

    test('Taiwanese night (暗時八點)', () {
      final res = VoiceBirthParser.parse('2000年一月一日 暗時八點 查某', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 2000);
      expect(res.month, 1);
      expect(res.day, 1);
      expect(res.hour, 20);
      expect(res.minute, 0);
      expect(res.gender, '女');
    });

    test('Taiwanese midnight (半暝一點)', () {
      final res = VoiceBirthParser.parse('民國八十年三月十五 半暝一點 查甫', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 1991);
      expect(res.month, 3);
      expect(res.day, 15);
      expect(res.hour, 1);
      expect(res.minute, 0);
      expect(res.gender, '男');
    });

    test('Taiwanese shorthand 79年 and tsa-bo', () {
      final res = VoiceBirthParser.parse('79年7月12號 下晡4點56 查某', preferredLang: 'tw');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 16);
      expect(res.minute, 56);
      expect(res.gender, '女');
    });

    test('Taiwanese auto detection', () {
      final res = VoiceBirthParser.parse('千九百九十年七月十二下晡四點五十六 查某');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 16);
      expect(res.minute, 56);
      expect(res.gender, '女');
      expect(res.languageDetected, contains('台語'));
    });
  });

  group('VoiceBirthParser - Mandarin', () {
    test('ROC year with morning time', () {
      final res = VoiceBirthParser.parse('民國七十九年七月十二日早上四點五十六分 男', preferredLang: 'zh');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 4);
      expect(res.minute, 56);
      expect(res.gender, '男');
    });

    test('Western year with afternoon half', () {
      final res = VoiceBirthParser.parse('西元一九八五年十月二十八號 下午三點半 女', preferredLang: 'zh');
      expect(res.isValid, isTrue);
      expect(res.year, 1985);
      expect(res.month, 10);
      expect(res.day, 28);
      expect(res.hour, 15);
      expect(res.minute, 30);
      expect(res.gender, '女');
    });

    test('ISO format in Mandarin', () {
      final res = VoiceBirthParser.parse('1990-07-12 16:56 女', preferredLang: 'zh');
      expect(res.isValid, isTrue);
      expect(res.year, 1990);
      expect(res.month, 7);
      expect(res.day, 12);
      expect(res.hour, 16);
      expect(res.minute, 56);
      expect(res.gender, '女');
    });
  });
}
