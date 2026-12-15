import 'dart:math';

import 'package:el_galad/domain/taunts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('جمل الجلد', () {
    test('كل الجمل بتتملى بأسماء الفرق من غير ما يفضل placeholder', () {
      for (final template in [
        ...Taunts.lines,
        Taunts.cleanSweepLine,
        Taunts.headline,
      ]) {
        final out = Taunts.format(
          template,
          winner: 'الحيتان',
          loser: 'الأسود',
        );
        expect(out, isNot(contains('{w}')), reason: template);
        expect(out, isNot(contains('{l}')), reason: template);
        expect(out.trim(), isNotEmpty);
      }
    });

    test('الفضيحة الكبرى بتدي جملتها المخصوصة دايمًا', () {
      for (var seed = 0; seed < 20; seed++) {
        final line = Taunts.pick(
          winner: 'الحيتان',
          loser: 'الأسود',
          cleanSweep: true,
          random: Random(seed),
        );
        expect(line, contains('الأسود'));
        expect(line, contains('ولا نقطة واحدة'));
      }
    });

    test('الجمل العادية بتتغير مع الوقت', () {
      final seen = <String>{};
      for (var seed = 0; seed < 60; seed++) {
        seen.add(
          Taunts.pick(
            winner: 'الحيتان',
            loser: 'الأسود',
            cleanSweep: false,
            random: Random(seed),
          ),
        );
      }
      expect(seen.length, greaterThan(1), reason: 'مش نفس الجملة كل مرة');
      expect(seen.length, lessThanOrEqualTo(Taunts.lines.length));
    });

    test('الهزار خفيف: مفيش شتايم ولا دم ولا ضرب أشخاص', () {
      // الـPRD شارط إن التطبيق يناسب كل الأعمار ويعدّي مراجعة المتاجر.
      const banned = [
        'دم', 'اقتل', 'يقتل', 'موت', 'يموت', 'اضرب', 'خرا', 'غبي', 'حمار',
        'اهبل', 'كلب', 'حيوان',
      ];
      for (final template in [
        ...Taunts.lines,
        Taunts.cleanSweepLine,
        Taunts.headline,
      ]) {
        for (final word in banned) {
          expect(
            template.split(RegExp(r'[\s،.!؟]+')).contains(word),
            isFalse,
            reason: '«$word» في: $template',
          );
        }
      }
    });

    test('الجمل مش مكررة', () {
      expect(Taunts.lines.toSet().length, Taunts.lines.length);
    });
  });
}
