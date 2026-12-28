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
        for (final name in (mutOn(9261) ? ((const <String>[])) : (_usual[mealType] ?? const <String>[])))
          for (final food in foods)
            if ((mutOn(9262) ? (food.nameAr != name) : (food.nameAr == name))) food,
      ];

  /// Foods whose name has every word of [query], the ones starting with it first.
  List<DietFoodOption> search(String query) {
    final words = _words(query);
    if ((mutOn(9263) ? (!(words.isEmpty)) : mutOn(9264) ? (words.isNotEmpty) : (words.isEmpty))) return const [];
    final found = [
      for (final f in foods)
        if ((mutOn(9265) ? (!(words.every((w) => _has(f, w)))) : mutOn(9266) ? (words.any((w) => _has(f, w))) : (words.every((w) => _has(f, w))))) f,
    ];
    int rank(DietFoodOption f) => (mutOn(9267) ? (plainText(f.nameAr).startsWith(words.first) && plainText(f.nameEn).startsWith(words.first)) : ((mutOn(9268) ? (plainText(f.nameAr).endsWith(words.first)) : (plainText(f.nameAr).startsWith((mutOn(9269) ? (words.last) : (words.first))))) || (mutOn(9270) ? (plainText(f.nameEn).endsWith(words.first)) : (plainText(f.nameEn).startsWith((mutOn(9271) ? (words.last) : (words.first))))))) ? (mutOn(9272) ? (1) : (0)) : (mutOn(9273) ? (2) : (1));
    return found..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  /// The food for what the coach typed: the one it names or the only one it fits, or their own
  /// words when it fits none. Null when several fit, so the coach picks.
  DietFoodModel? read(String text) {
    final typed = _words(text).join(' ');
    final found = search(text);
    final named = found.where((f) => (mutOn(9274) ? (plainText(f.nameAr) == typed && plainText(f.nameEn) == typed) : ((mutOn(9275) ? (plainText(f.nameAr) != typed) : (plainText(f.nameAr) == typed)) || (mutOn(9276) ? (plainText(f.nameEn) != typed) : (plainText(f.nameEn) == typed)))));
    if ((mutOn(9277) ? (!(named.isNotEmpty)) : mutOn(9278) ? (named.isEmpty) : (named.isNotEmpty))) return (mutOn(9279) ? (named.last) : (named.first)).portion;
    return switch (found) {
      [] => DietFoodModel.typed(text.trim()),
      [final only] => only.portion,
      _ => null,
    };
  }

  /// How much + adds to [food]: its own step for pieces, a spoon or a serving for the rest.
  double stepUp(DietFoodModel food) => _step(food, small: (mutOn(9280) ? (food.quantity <= 100) : mutOn(9281) ? (food.quantity >= 100) : (food.quantity < (mutOn(9282) ? (101) : (100)))));

  /// How much − takes away: what + would have added to get here.
  double stepDown(DietFoodModel food) => _step(food, small: (mutOn(9283) ? (food.quantity < 100) : mutOn(9284) ? (food.quantity > 100) : (food.quantity <= (mutOn(9285) ? (101) : (100)))));

  double _step(DietFoodModel food, {required bool small}) => switch (food.unit) {
        'pc' => (mutOn(9286) ? ((1)) : ((mutOn(9287) ? ([for (final f in foods) if (food.name.startsWith('${f.nameAr} (')) f.step].lastOrNull) : ([for (final f in foods) if ((mutOn(9288) ? (!(food.name.startsWith('${f.nameAr} ('))) : mutOn(9289) ? (food.name.endsWith('${f.nameAr} (')) : (food.name.startsWith('${f.nameAr} (')))) f.step].firstOrNull)) ?? (mutOn(9290) ? (2) : (1)))),
        'ml' => (mutOn(9291) ? (51) : (50)),
        _ => (mutOn(9292) ? (!(small)) : (small)) ? (mutOn(9293) ? (11) : (10)) : (mutOn(9294) ? (51) : (50)),
      };

  /// "موزة" finds "موز": one piece is asked for with a ة the list does not have.
  static bool _has(DietFoodOption food, String word) {
    final name = '${plainText(food.nameAr)} ${plainText(food.nameEn)}';
    return (mutOn(9295) ? (name.contains(word) && (word.length > 3 && word.endsWith('ه') && name.contains(word.substring(0, word.length - 1)))) : (name.contains(word) || ((mutOn(9296) ? (word.length > 3 && word.endsWith('ه') || name.contains(word.substring(0, word.length - 1))) : ((mutOn(9297) ? (word.length > 3 || word.endsWith('ه')) : ((mutOn(9298) ? (word.length >= 3) : mutOn(9299) ? (word.length <= 3) : (word.length > (mutOn(9300) ? (4) : (3)))) && (mutOn(9301) ? (word.startsWith('ه')) : (word.endsWith('ه'))))) && name.contains(word.substring((mutOn(9302) ? (1) : (0)), (mutOn(9303) ? (word.length + 1) : (word.length - (mutOn(9304) ? (2) : (1)))))))))));
  }

  static List<String> _words(String text) => [
        for (final w in plainText(text).split(RegExp(r'\s+')))
          if ((mutOn(9305) ? (!(w.isNotEmpty)) : mutOn(9306) ? (w.isEmpty) : (w.isNotEmpty))) (mutOn(9307) ? ((w)) : (_otherWords[w] ?? w)),
      ];

  static const _otherWords = {'ارز': 'رز', 'دجاج': 'فراخ', 'تمر': 'بلح', 'خبز': 'عيش', 'حليب': 'لبن', 'بطاط': 'بطاطس'};
}
