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
  List<DietFoodOption> search(String query, {int limit = 6}) {
    final words = _plain(query).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    final found = [
      for (final f in foods)
        if (words.every('${_plain(f.nameAr)} ${_plain(f.nameEn)}'.contains)) f,
    ];
    int rank(DietFoodOption f) => _plain(f.nameAr).startsWith(words.first) || _plain(f.nameEn).startsWith(words.first) ? 0 : 1;
    found.sort((a, b) => rank(a).compareTo(rank(b)));
    return found.take(limit).toList();
  }

  /// The food for what the coach typed: from the list when it is one of its names, else as written.
  DietFoodModel read(String text) {
    final match = [for (final f in foods) if (_plain(f.nameAr) == _plain(text) || _plain(f.nameEn) == _plain(text)) f];
    return match.isEmpty ? DietFoodModel.typed(text.trim()) : match.first.portion;
  }

  /// How much − and + move [food]: its own step for pieces, a spoon or a serving for the rest.
  double stepOf(DietFoodModel food) => switch (food.unit) {
        'pc' => [for (final f in foods) if (food.name.startsWith('${f.nameAr} (')) f.step].firstOrNull ?? 1,
        'ml' => 50,
        _ => food.quantity <= 60 ? 10 : 50,
      };

  /// One spelling for أ/إ/آ, ة/ه and ى/ي, no tashkeel, lower case.
  static String _plain(String text) => text
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .toLowerCase()
      .trim();
}
