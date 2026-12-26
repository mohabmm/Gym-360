import 'package:gymapp_core/gymapp_core.dart';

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
        for (final name in _usual[mealType] ?? const <String>[])
          for (final food in foods)
            if (food.nameAr == name) food,
      ];

  /// Foods whose name has every word of [query], the ones starting with it first.
  List<DietFoodOption> search(String query) {
    final words = _words(query);
    if (words.isEmpty) return const [];
    final found = [
      for (final f in foods)
        if (words.every((w) => _has(f, w))) f,
    ];
    int rank(DietFoodOption f) => _plain(f.nameAr).startsWith(words.first) || _plain(f.nameEn).startsWith(words.first) ? 0 : 1;
    return found..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  /// The food for what the coach typed: the one it names or the only one it fits, or their own
  /// words when it fits none. Null when several fit, so the coach picks.
  DietFoodModel? read(String text) {
    final typed = _words(text).join(' ');
    final found = search(text);
    final named = found.where((f) => _plain(f.nameAr) == typed || _plain(f.nameEn) == typed);
    if (named.isNotEmpty) return named.first.portion;
    return switch (found) {
      [] => DietFoodModel.typed(text.trim()),
      [final only] => only.portion,
      _ => null,
    };
  }

  /// How much + adds to [food]: its own step for pieces, a spoon or a serving for the rest.
  double stepUp(DietFoodModel food) => _step(food, small: food.quantity < 100);

  /// How much − takes away: what + would have added to get here.
  double stepDown(DietFoodModel food) => _step(food, small: food.quantity <= 100);

  double _step(DietFoodModel food, {required bool small}) => switch (food.unit) {
        'pc' => [for (final f in foods) if (food.name.startsWith('${f.nameAr} (')) f.step].firstOrNull ?? 1,
        'ml' => 50,
        _ => small ? 10 : 50,
      };

  /// "موزة" finds "موز": one piece is asked for with a ة the list does not have.
  static bool _has(DietFoodOption food, String word) {
    final name = '${_plain(food.nameAr)} ${_plain(food.nameEn)}';
    return name.contains(word) || (word.length > 3 && word.endsWith('ه') && name.contains(word.substring(0, word.length - 1)));
  }

  static List<String> _words(String text) => [
        for (final w in _plain(text).split(RegExp(r'\s+')))
          if (w.isNotEmpty) _otherWords[w] ?? w,
      ];

  static const _otherWords = {'ارز': 'رز', 'دجاج': 'فراخ', 'تمر': 'بلح', 'خبز': 'عيش', 'حليب': 'لبن', 'بطاط': 'بطاطس'};

  /// One spelling for أ/إ/آ, ة/ه and ى/ي, no tashkeel, lower case.
  static String _plain(String text) => text
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .toLowerCase()
      .trim();
}
