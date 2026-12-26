import 'package:gymapp_core/gymapp_core.dart';

/// Day numbers of the week, Saturday first as in Egypt (0 = Sunday, as `DateTime.weekday % 7`).
const weekFromSaturday = [6, 0, 1, 2, 3, 4, 5];

const _apiDays = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

/// Meals in the order they are eaten: a new meal goes after the last one of its kind or earlier.
const mealTypes = ['breakfast', 'lunch', 'dinner', 'snack'];

const _eatenOrder = {'breakfast': 0, 'lunch': 1, 'snack': 2, 'dinner': 3};

/// A list of foods with the name they are shown under: a meal, or the swap for one.
class PlateDraft {
  /// The ready diet's own name, kept while its foods are the same; null = named from the foods.
  final String? _name;
  final String? _nameEn;
  final List<String> _namedFor;
  final List<DietFoodModel> foods;

  PlateDraft([List<DietFoodModel>? foods])
      : _name = null,
        _nameEn = null,
        _namedFor = const [],
        foods = foods ?? [];

  PlateDraft.from(DietMealModel m)
      : _name = m.name,
        _nameEn = m.description,
        _namedFor = [for (final f in m.foods) f.name],
        foods = [...m.foods];

  PlateDraft._copy(PlateDraft p)
      : _name = p._name,
        _nameEn = p._nameEn,
        _namedFor = p._namedFor,
        foods = [...p.foods];

  PlateDraft copy() => PlateDraft._copy(this);

  double get calories => foods.fold(0, (sum, f) => sum + f.calories);

  bool get _sameFoods => _name != null && _namedFor.join('|') == [for (final f in foods) f.name].join('|');

  /// "الغدا: فراخ مشوية ورز مطبوخ وسلطة خضرا" — a name that says what is on the plate.
  String nameIn({required bool isArabic, required String title}) {
    if (_sameFoods && (isArabic || (_nameEn?.isNotEmpty ?? false))) return isArabic ? _name! : _nameEn!;
    final names = [for (final f in foods.take(3)) f.displayName(isArabic).trim()];
    final text = '$title: ${isArabic ? names.join(' و') : names.join(', ')}';
    return text.length <= 200 ? text : text.substring(0, 200);
  }

  List<Map<String, dynamic>> foodsJson() => [for (final f in foods) f.toJson()];
}

/// One meal while the coach writes it, and the days it is eaten on.
class MealDraft {
  String type;
  PlateDraft plate;
  PlateDraft? swap;
  String note;
  final Set<int> days;

  MealDraft({required this.type, PlateDraft? plate, this.swap, this.note = '', Set<int>? days})
      : plate = plate ?? PlateDraft(),
        days = days ?? {...weekFromSaturday};

  MealDraft copy() => MealDraft(type: type, plate: plate.copy(), swap: swap?.copy(), note: note, days: {...days});

  bool get isEveryDay => days.length == weekFromSaturday.length;

  bool get isValid => plate.foods.isNotEmpty && days.isNotEmpty;

  static const _titlesAr = {'breakfast': 'الفطار', 'lunch': 'الغدا', 'dinner': 'العشا', 'snack': 'سناك'};
  static const _titlesEn = {'breakfast': 'Breakfast', 'lunch': 'Lunch', 'dinner': 'Dinner', 'snack': 'Snack'};

  String title(bool isArabic) => plate.nameIn(isArabic: isArabic, title: (isArabic ? _titlesAr : _titlesEn)[type]!);

  String swapTitle(bool isArabic) => swap!.nameIn(isArabic: isArabic, title: isArabic ? 'بديل ${_titlesAr[type]}' : 'Swap');

  Map<String, dynamic> toJson() => {
        'mealType': type,
        'name': title(true),
        'nameEn': title(false),
        'foods': plate.foodsJson(),
        'note': note.trim().isEmpty ? null : note.trim(),
        'swap': swap == null || swap!.foods.isEmpty
            ? null
            : {'name': swapTitle(true), 'nameEn': swapTitle(false), 'foods': swap!.foodsJson()},
      };
}

/// The plan the coach writes: a list of meals, each on the days they chose. A meal eaten on
/// several days is written once, so changing it changes all of them.
class DietDraft {
  static const minCalories = 1000;
  static const maxCalories = 5000;

  String name;
  final String? _nameEn;
  final String _nameBefore;

  /// The target as typed; null = the coach gave none.
  int? targetCalories;
  final DailyTargetModel? _targetBefore;
  final List<MealDraft> meals;
  final bool isEdit;

  DietDraft._({
    required this.name,
    String? nameEn,
    this.targetCalories,
    DailyTargetModel? targetBefore,
    List<MealDraft>? meals,
    this.isEdit = false,
  })  : _nameEn = nameEn,
        _nameBefore = name,
        _targetBefore = targetBefore,
        meals = meals ?? [];

  factory DietDraft.blank({required String name}) => DietDraft._(name: name);

  /// The plan the client follows now. A target that was only the meals' own total is left empty,
  /// so it keeps following the meals.
  factory DietDraft.fromPlan(DietPlanModel plan) {
    final draft = DietDraft._(
      name: plan.name,
      nameEn: plan.description,
      targetBefore: _target(plan.dailyCalories, plan.proteinGrams, plan.carbsGrams, plan.fatGrams),
      meals: _mealsOf(plan.days),
      isEdit: true,
    );
    final typed = plan.dailyCalories > 0 && (plan.hasMacros || plan.dailyCalories != draft.mealsTotal);
    return draft..targetCalories = typed ? plan.dailyCalories : null;
  }

  /// A ready diet sized for the client, to change before it is given.
  factory DietDraft.fromReady(ReadyDietPreviewModel ready, DailyTargetModel target) => DietDraft._(
        name: ready.summary.nameAr.isEmpty ? ready.summary.name : ready.summary.nameAr,
        nameEn: ready.summary.name,
        targetCalories: target.calories,
        targetBefore: target,
        meals: _mealsOf(ready.days),
      );

  static DailyTargetModel _target(int calories, int protein, int carbs, int fat) => DailyTargetModel(
      bmr: 0, maintenance: 0, calories: calories, proteinGrams: protein, carbsGrams: carbs, fatGrams: fat);

  /// The same meal in the same place on several days becomes one meal with those days.
  static List<MealDraft> _mealsOf(List<DietDayModel> days) {
    final slots = days.fold(0, (n, d) => d.meals.length > n ? d.meals.length : n);
    final meals = <MealDraft>[];
    for (var slot = 0; slot < slots; slot++) {
      final here = <String, MealDraft>{};
      for (final day in days.where((d) => slot < d.meals.length)) {
        final meal = day.meals[slot];
        final swap = day.alternativeAt(slot);
        (here[day.contentAt(slot)] ??= MealDraft(
          type: _eatenOrder.containsKey(meal.mealType) ? meal.mealType : 'snack',
          plate: PlateDraft.from(meal),
          swap: swap == null ? null : PlateDraft.from(swap),
          note: meal.note ?? '',
          days: {},
        )).days.add(day.weekdayIndex);
      }
      meals.addAll(here.values);
    }
    return meals;
  }

  bool get isEveryDay => meals.every((m) => m.isEveryDay);

  List<MealDraft> mealsOn(int day) => [for (final m in meals) if (m.days.contains(day)) m];

  /// Puts [edited] in the place of [meal]; one of another type moves to its place in the day.
  void replace(MealDraft meal, MealDraft edited) {
    final at = meals.indexOf(meal);
    meals.removeAt(at);
    if (edited.type == meal.type) {
      meals.insert(at, edited);
    } else {
      add(edited);
    }
  }

  /// Takes [meal] out of [day] only and returns a copy of it for that day, to change on its own.
  MealDraft splitOff(MealDraft meal, int day) {
    final alone = meal.copy()
      ..days.clear()
      ..days.add(day);
    meal.days.remove(day);
    meals.insert(meals.indexOf(meal) + 1, alone);
    return alone;
  }

  double caloriesOn(int day) => mealsOn(day).fold(0, (sum, m) => sum + m.plate.calories);

  static const maxMealsInDay = 10;

  /// Before the first meal eaten later than it, so breakfast stays first and a second snack last of the snacks.
  void add(MealDraft meal) {
    final at = meals.indexWhere((m) => _eatenOrder[m.type]! > _eatenOrder[meal.type]!);
    meals.insert(at < 0 ? meals.length : at, meal);
  }

  /// The meals' own total, when every food has its calories: the target when the coach types none.
  int? get mealsTotal {
    final days = [for (final d in weekFromSaturday) if (mealsOn(d).isNotEmpty) d];
    final complete = meals.every((m) => m.plate.foods.every((f) => !f.isTyped));
    if (days.isEmpty || !complete) return null;
    final average = days.fold(0.0, (sum, d) => sum + caloriesOn(d)) / days.length;
    final rounded = (average / 10).round() * 10;
    return _inRange(rounded) ? rounded : null;
  }

  static bool _inRange(int kcal) => kcal >= minCalories && kcal <= maxCalories;

  bool get isTargetValid => targetCalories == null || _inRange(targetCalories!);

  bool get isValid => name.trim().isNotEmpty && isTargetValid && meals.isNotEmpty && meals.every((m) => m.isValid);

  /// The macros follow the calories: the calculator's when they are unchanged, scaled otherwise.
  Map<String, dynamic>? _targetJson() {
    final calories = targetCalories ?? mealsTotal;
    if (calories == null) return null;
    final before = _targetBefore;
    final share = before == null || before.calories == 0 ? 0.0 : calories / before.calories;
    int grams(int? g) => ((g ?? 0) * share).round();
    return _target(calories, grams(before?.proteinGrams), grams(before?.carbsGrams), grams(before?.fatGrams)).toTargetJson();
  }

  /// The body of PUT clients/{id}/diet (`WrittenDietInput`).
  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'nameEn': name.trim() == _nameBefore ? _nameEn : null,
        'isEdit': isEdit,
        'target': _targetJson(),
        'days': [
          for (final day in weekFromSaturday)
            if (mealsOn(day).isNotEmpty)
              {
                'dayOfWeek': _apiDays[day],
                'meals': [for (final m in mealsOn(day)) m.toJson()],
              },
        ],
      };
}
