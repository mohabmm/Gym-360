import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/plain_text.dart';

/// Finding a food while the coach types, whatever way they spell it.
class DietFoodFinder {
  final List<DietFoodOption> foods;

  const DietFoodFinder(this.foods);

  static const _usual = {
    'breakfast': ['فول مدمس', 'بيض مسلوق', 'عيش بلدي', 'جبنة قريش', 'شوفان', 'لبن', 'خيار'],
    'lunch': ['فراخ مشوية', 'رز مطبوخ', 'سلطة خضرا', 'لحمة حمرا مشوية', 'مكرونة مسلوقة', 'خضار سوتيه', 'سمك بلطي مشوي'],
    'dinner': ['تونة مصفّاة', 'جبنة قريش', 'زبادي يوناني', 'بيض مسلوق', 'توست أسمر', 'سلطة خضرا'],
    'snack': ['موز', 'تفاح', 'زبادي يوناني', 'لوز', 'بلح', 'سكوب واي بروتين'],
  };

  /// What coaches usually put in this meal, to add with one tap.
  List<DietFoodOption> usualFor(String mealType) => [
        for (final name in (mutOn(9463) ? ((const <String>[])) : (_usual[mealType] ?? const <String>[])))
          for (final food in foods)
            if ((mutOn(9464) ? (food.nameAr != name) : (food.nameAr == name))) food,
      ];

  /// Foods whose name has every word of [query], the ones starting with it first.
  List<DietFoodOption> search(String query) {
    final words = _words(query);
    if ((mutOn(9465) ? (!(words.isEmpty)) : mutOn(9466) ? (words.isNotEmpty) : (words.isEmpty))) return const [];
    final found = [
      for (final f in foods)
        if ((mutOn(9467) ? (!(words.every((w) => _has(f, w)))) : mutOn(9468) ? (words.any((w) => _has(f, w))) : (words.every((w) => _has(f, w))))) f,
    ];
    int rank(DietFoodOption f) => (mutOn(9469) ? (plainText(f.nameAr).startsWith(words.first) && plainText(f.nameEn).startsWith(words.first)) : ((mutOn(9470) ? (plainText(f.nameAr).endsWith(words.first)) : (plainText(f.nameAr).startsWith((mutOn(9471) ? (words.last) : (words.first))))) || (mutOn(9472) ? (plainText(f.nameEn).endsWith(words.first)) : (plainText(f.nameEn).startsWith((mutOn(9473) ? (words.last) : (words.first))))))) ? (mutOn(9474) ? (1) : (0)) : (mutOn(9475) ? (2) : (1));
    return found..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  /// The food for what the coach typed: the one it names or the only one it fits, or their own
  /// words when it fits none. Null when several fit, so the coach picks.
  DietFoodModel? read(String text) {
    final typed = _words(text).join(' ');
    final found = search(text);
    final named = found.where((f) => (mutOn(9476) ? (plainText(f.nameAr) == typed && plainText(f.nameEn) == typed) : ((mutOn(9477) ? (plainText(f.nameAr) != typed) : (plainText(f.nameAr) == typed)) || (mutOn(9478) ? (plainText(f.nameEn) != typed) : (plainText(f.nameEn) == typed)))));
    if ((mutOn(9479) ? (!(named.isNotEmpty)) : mutOn(9480) ? (named.isEmpty) : (named.isNotEmpty))) return (mutOn(9481) ? (named.last) : (named.first)).portion;
    return switch (found) {
      [] => DietFoodModel.typed(text.trim()),
      [final only] => only.portion,
      _ => null,
    };
  }

  /// How much + adds to [food]: its own step for pieces, a spoon or a serving for the rest.
  double stepUp(DietFoodModel food) => _step(food, small: (mutOn(9482) ? (food.quantity <= 100) : mutOn(9483) ? (food.quantity >= 100) : (food.quantity < (mutOn(9484) ? (101) : (100)))));

  /// How much − takes away: what + would have added to get here.
  double stepDown(DietFoodModel food) => _step(food, small: (mutOn(9485) ? (food.quantity < 100) : mutOn(9486) ? (food.quantity > 100) : (food.quantity <= (mutOn(9487) ? (101) : (100)))));

  double _step(DietFoodModel food, {required bool small}) => switch (food.unit) {
        'pc' => (mutOn(9488) ? ((1)) : ((mutOn(9489) ? ([for (final f in foods) if (food.name.startsWith('${f.nameAr} (')) f.step].lastOrNull) : ([for (final f in foods) if ((mutOn(9490) ? (!(food.name.startsWith('${f.nameAr} ('))) : mutOn(9491) ? (food.name.endsWith('${f.nameAr} (')) : (food.name.startsWith('${f.nameAr} (')))) f.step].firstOrNull)) ?? (mutOn(9492) ? (2) : (1)))),
        'ml' => (mutOn(9493) ? (51) : (50)),
        _ => (mutOn(9494) ? (!(small)) : (small)) ? (mutOn(9495) ? (11) : (10)) : (mutOn(9496) ? (51) : (50)),
      };

  /// "موزة" finds "موز": one piece is asked for with a ة the list does not have.
  static bool _has(DietFoodOption food, String word) {
    final name = '${plainText(food.nameAr)} ${plainText(food.nameEn)}';
    return (mutOn(9497) ? (name.contains(word) && (word.length > 3 && word.endsWith('ه') && name.contains(word.substring(0, word.length - 1)))) : (name.contains(word) || ((mutOn(9498) ? (word.length > 3 && word.endsWith('ه') || name.contains(word.substring(0, word.length - 1))) : ((mutOn(9499) ? (word.length > 3 || word.endsWith('ه')) : ((mutOn(9500) ? (word.length >= 3) : mutOn(9501) ? (word.length <= 3) : (word.length > (mutOn(9502) ? (4) : (3)))) && (mutOn(9503) ? (word.startsWith('ه')) : (word.endsWith('ه'))))) && name.contains(word.substring((mutOn(9504) ? (1) : (0)), (mutOn(9505) ? (word.length + 1) : (word.length - (mutOn(9506) ? (2) : (1)))))))))));
  }

  static List<String> _words(String text) => [
        for (final w in plainText(text).split(RegExp(r'\s+')))
          if ((mutOn(9507) ? (!(w.isNotEmpty)) : mutOn(9508) ? (w.isEmpty) : (w.isNotEmpty))) (mutOn(9509) ? ((w)) : (_otherWords[w] ?? w)),
      ];

  static const _otherWords = {'ارز': 'رز', 'دجاج': 'فراخ', 'تمر': 'بلح', 'خبز': 'عيش', 'حليب': 'لبن', 'بطاط': 'بطاطس'};
}
