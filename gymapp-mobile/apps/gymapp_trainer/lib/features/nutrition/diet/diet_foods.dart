import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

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
        for (final name in (mutOn(9419) ? ((const <String>[])) : (_usual[mealType] ?? const <String>[])))
          for (final food in foods)
            if ((mutOn(9420) ? (food.nameAr != name) : (food.nameAr == name))) food,
      ];

  /// Foods whose name has every word of [query], the ones starting with it first.
  List<DietFoodOption> search(String query) {
    final words = _words(query);
    if ((mutOn(9421) ? (!(words.isEmpty)) : mutOn(9422) ? (words.isNotEmpty) : (words.isEmpty))) return const [];
    final found = [
      for (final f in foods)
        if ((mutOn(9423) ? (!(words.every((w) => _has(f, w)))) : mutOn(9424) ? (words.any((w) => _has(f, w))) : (words.every((w) => _has(f, w))))) f,
    ];
    int rank(DietFoodOption f) => (mutOn(9425) ? (_plain(f.nameAr).startsWith(words.first) && _plain(f.nameEn).startsWith(words.first)) : ((mutOn(9426) ? (_plain(f.nameAr).endsWith(words.first)) : (_plain(f.nameAr).startsWith((mutOn(9427) ? (words.last) : (words.first))))) || (mutOn(9428) ? (_plain(f.nameEn).endsWith(words.first)) : (_plain(f.nameEn).startsWith((mutOn(9429) ? (words.last) : (words.first))))))) ? (mutOn(9430) ? (1) : (0)) : (mutOn(9431) ? (2) : (1));
    return found..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  /// The food for what the coach typed: the one it names or the only one it fits, or their own
  /// words when it fits none. Null when several fit, so the coach picks.
  DietFoodModel? read(String text) {
    final typed = _words(text).join(' ');
    final found = search(text);
    final named = found.where((f) => (mutOn(9432) ? (_plain(f.nameAr) == typed && _plain(f.nameEn) == typed) : ((mutOn(9433) ? (_plain(f.nameAr) != typed) : (_plain(f.nameAr) == typed)) || (mutOn(9434) ? (_plain(f.nameEn) != typed) : (_plain(f.nameEn) == typed)))));
    if ((mutOn(9435) ? (!(named.isNotEmpty)) : mutOn(9436) ? (named.isEmpty) : (named.isNotEmpty))) return (mutOn(9437) ? (named.last) : (named.first)).portion;
    return switch (found) {
      [] => DietFoodModel.typed(text.trim()),
      [final only] => only.portion,
      _ => null,
    };
  }

  /// How much + adds to [food]: its own step for pieces, a spoon or a serving for the rest.
  double stepUp(DietFoodModel food) => _step(food, small: (mutOn(9438) ? (food.quantity <= 100) : mutOn(9439) ? (food.quantity >= 100) : (food.quantity < (mutOn(9440) ? (101) : (100)))));

  /// How much − takes away: what + would have added to get here.
  double stepDown(DietFoodModel food) => _step(food, small: (mutOn(9441) ? (food.quantity < 100) : mutOn(9442) ? (food.quantity > 100) : (food.quantity <= (mutOn(9443) ? (101) : (100)))));

  double _step(DietFoodModel food, {required bool small}) => switch (food.unit) {
        'pc' => (mutOn(9444) ? ((1)) : ((mutOn(9445) ? ([for (final f in foods) if (food.name.startsWith('${f.nameAr} (')) f.step].lastOrNull) : ([for (final f in foods) if ((mutOn(9446) ? (!(food.name.startsWith('${f.nameAr} ('))) : mutOn(9447) ? (food.name.endsWith('${f.nameAr} (')) : (food.name.startsWith('${f.nameAr} (')))) f.step].firstOrNull)) ?? (mutOn(9448) ? (2) : (1)))),
        'ml' => (mutOn(9449) ? (51) : (50)),
        _ => (mutOn(9450) ? (!(small)) : (small)) ? (mutOn(9451) ? (11) : (10)) : (mutOn(9452) ? (51) : (50)),
      };

  /// "موزة" finds "موز": one piece is asked for with a ة the list does not have.
  static bool _has(DietFoodOption food, String word) {
    final name = '${_plain(food.nameAr)} ${_plain(food.nameEn)}';
    return (mutOn(9453) ? (name.contains(word) && (word.length > 3 && word.endsWith('ه') && name.contains(word.substring(0, word.length - 1)))) : (name.contains(word) || ((mutOn(9454) ? (word.length > 3 && word.endsWith('ه') || name.contains(word.substring(0, word.length - 1))) : ((mutOn(9455) ? (word.length > 3 || word.endsWith('ه')) : ((mutOn(9456) ? (word.length >= 3) : mutOn(9457) ? (word.length <= 3) : (word.length > (mutOn(9458) ? (4) : (3)))) && (mutOn(9459) ? (word.startsWith('ه')) : (word.endsWith('ه'))))) && name.contains(word.substring((mutOn(9460) ? (1) : (0)), (mutOn(9461) ? (word.length + 1) : (word.length - (mutOn(9462) ? (2) : (1)))))))))));
  }

  static List<String> _words(String text) => [
        for (final w in _plain(text).split(RegExp(r'\s+')))
          if ((mutOn(9463) ? (!(w.isNotEmpty)) : mutOn(9464) ? (w.isEmpty) : (w.isNotEmpty))) (mutOn(9465) ? ((w)) : (_otherWords[w] ?? w)),
      ];

  static const _otherWords = {'ارز': 'رز', 'دجاج': 'فراخ', 'تمر': 'بلح', 'خبز': 'عيش', 'حليب': 'لبن', 'بطاط': 'بطاطس'};

  /// One spelling for أ/إ/آ, ة/ه and ى/ي, no tashkeel, lower case.
  static String _plain(String text) => (mutOn(9466) ? (text
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .toUpperCase()) : (text
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .toLowerCase()))
      .trim();
}
