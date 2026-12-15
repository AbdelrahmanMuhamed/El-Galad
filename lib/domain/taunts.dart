import 'dart:math';

/// جمل الجلد الساخرة. هزار خفيف: من غير شتايم ولا دم ولا ضرب أشخاص،
/// عشان التطبيق يناسب كل الأعمار ويعدّي مراجعة المتاجر.
abstract final class Taunts {
  /// `{w}` = الفريق الكسبان، `{l}` = الفريق الخسران.
  static const lines = <String>[
    'يا {l}، روحوا العبوا كوتشينة أحسن!',
    '{l} محتاجين كمادات ودعوات الوالدين.',
    'الكرباج لسه سخن.. حد تاني عاوز؟',
    'تم الجلد بنجاح، والحساب على الخسران.',
    '{w} مشيوها، و{l} مشيوا على رجليهم.',
    'يا {l}، الدومينو مش لعبتكم.. جربوا السلّم والتعبان.',
    'جلدة نضيفة من {w}، والتالتة تابتة.',
  ];

  /// جملة «الفضيحة الكبرى» لما الخسران مجموعه صفر.
  static const cleanSweepLine = 'اتجلدتوا على نضيف يا {l}.. ولا نقطة واحدة!';

  static const headline = 'الجلاد {w} نزل فيكم طحن!';

  static String format(String template, {required String winner, required String loser}) =>
      template.replaceAll('{w}', winner).replaceAll('{l}', loser);

  /// بيختار جملة عشوائية تتغير كل مرة. [random] للاختبارات.
  static String random$({
    required String winner,
    required String loser,
    required bool cleanSweep,
    Random? random,
  }) {
    final template = cleanSweep
        ? cleanSweepLine
        : lines[(random ?? Random()).nextInt(lines.length)];
    return format(template, winner: winner, loser: loser);
  }
}
