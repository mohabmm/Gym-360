import 'package:gymapp_core/gymapp_core.dart';

/// Day numbers of the week, Saturday first as in Egypt (0 = Sunday, as `DateTime.weekday % 7`).
const weekFromSaturday = [6, 0, 1, 2, 3, 4, 5];

const _apiDays = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

/// Meals in the order they are eaten: a new meal goes after the last one of its kind or earlier.
const mealTypes = ['breakfast', 'lunch', 'dinner', 'snack'];

const _eatenOrder = {'breakfast': 0, 'lunch': 1, 'snack': 2, 'dinner': 3};

/// The two numbers a coach looks at in a meal or a day.
typedef DietEnergy = ({double calories, double protein});

/// A list of foods with the name they are shown under: a meal, or the swap for one.
class PlateDraft {
  /// The ready diet's own name, kept while its foods are the same; null = named from the foods.
  String? _name;
  String? _nameEn;
  final String _namedFor;
  final List<DietFoodModel> foods;

  PlateDraft([List<DietFoodModel>? foods])
      : _name = null,
        _nameEn = null,
        _namedFor = '',
        foods = foods ?? [];

  PlateDraft.from(DietMealModel m)
      : _name = m.name,
        _nameEn = m.description,
        _namedFor = _listed(m.foods),
        foods = [...m.foods];

  PlateDraft._copy(PlateDraft p)
      : _name = p._name,
        _nameEn = p._nameEn,
        _namedFor = p._namedFor,
        foods = [...p.foods];

  PlateDraft copy() => PlateDraft._copy(this);

  /// From now on it is named from its foods: "الغدا: ..." is no name for a dinner.
  void forgetName() => _name = _nameEn = null;

  double get calories => foods.fold(0, (sum, f) => sum + f.calories);

  DietEnergy get energy => (calories: calories, protein: foods.fold(0, (sum, f) => sum + f.protein));

  /// The amounts count too: a meal called "٤ بيضات" must not keep its name with two.
  static String _listed(List<DietFoodModel> foods) => [for (final f in foods) '${f.name}|${f.quantity}'].join('\n');

  bool get _sameFoods => _namedFor == _listed(foods);

  /// "الغدا: فراخ مشوية ورز مطبوخ وسلطة خضرا" — a name that says what is on the plate.
  String nameIn({required bool isArabic, required String title}) {
    final own = _sameFoods ? (isArabic ? _name : _nameEn) ?? '' : '';
    if (own.isNotEmpty) return own;
    final names = [for (final f in foods.take(3)) f.displayName(isArabic).trim()];
    final more = foods.length - names.length;
    final listed = isArabic ? names.join(' و') : names.join(', ');
    final text = '$title: $listed${more == 0 ? '' : (isArabic ? ' و$more كمان' : ' +$more')}';
    return text.length <= 200 ? text : text.substring(0, 200);
  }

  List<Map<String, dynamic>> foodsJson() => [for (final f in foods) f.toJson()];
}

/// One meal while the coach writes it, and the days it is eaten on.
class MealDraft {
  String _type;
  PlateDraft plate;
  PlateDraft? swap;
  String note;
  final Set<int> days;

  MealDraft({required String type, PlateDraft? plate, this.swap, this.note = '', Set<int>? days})
      : _type = type,
        plate = plate ?? PlateDraft(),
        days = days ?? {...weekFromSaturday};

  String get type => _type;

  set type(String type) {
    if (type == _type) return;
    _type = type;
    plate.forgetName();
    swap?.forgetName();
  }

  /// The same meal to change on its own, for the same days or for [onDays].
  MealDraft copy({Set<int>? onDays}) =>
      MealDraft(type: type, plate: plate.copy(), swap: swap?.copy(), note: note, days: onDays ?? {...days});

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

  /// Written from an empty page, so the three main meals are waited for. A ready plan or the
  /// client's own may leave one out on purpose (a Ramadan day has no lunch).
  final bool isFromScratch;

  DietDraft._({
    required this.name,
    String? nameEn,
    this.targetCalories,
    DailyTargetModel? targetBefore,
    List<MealDraft>? meals,
    this.isEdit = false,
    this.isFromScratch = false,
  })  : _nameEn = nameEn,
        _nameBefore = name,
        _targetBefore = targetBefore,
        meals = meals ?? [];

  factory DietDraft.blank({required String name}) => DietDraft._(name: name, isFromScratch: true);

  /// The plan the client follows now. A target that was only the meals' own total is left empty,
  /// so it keeps following the meals.
  factory DietDraft.fromPlan(DietPlanModel plan) => DietDraft._of(plan, isEdit: true);

  /// The meals and target of a client's plan, to keep as a template. Its name and the notes on its
  /// meals were written to that client, so neither goes along to the next one.
  factory DietDraft.copyOf(DietPlanModel plan) {
    final copy = DietDraft._of(plan, isEdit: false)..name = '';
    for (final meal in copy.meals) {
      meal.note = '';
    }
    return copy;
  }

  factory DietDraft._of(DietPlanModel plan, {required bool isEdit}) {
    final draft = DietDraft._(
      name: plan.name,
      nameEn: plan.description,
      targetBefore: _target(plan.dailyCalories, plan.proteinGrams, plan.carbsGrams, plan.fatGrams),
      meals: _mealsOf(plan.days),
      isEdit: isEdit,
    );
    final typed = plan.dailyCalories > 0 && !_same(draft._targetBefore!, draft.mealsTarget);
    return draft..targetCalories = typed ? plan.dailyCalories : null;
  }

  /// A ready diet sized for the client, to change before it is given.
  /// Its grams are the ones in its food, not the calculator's: the client eats these.
  factory DietDraft.fromReady(ReadyDietPreviewModel ready, DailyTargetModel target) {
    final own = DietDraft.fromReadyMeals(ready);
    final food = own.mealsTarget;
    return DietDraft._(
      name: own.name,
      nameEn: ready.summary.name,
      targetCalories: target.calories,
      targetBefore:
          food == null ? target : _target(target.calories, food.proteinGrams, food.carbsGrams, food.fatGrams),
      meals: own.meals,
    );
  }

  /// A ready diet to make a template from: no client yet, so the meals' own total is its target.
  factory DietDraft.fromReadyMeals(ReadyDietPreviewModel ready) => DietDraft._(
        name: ready.summary.nameAr.isEmpty ? ready.summary.name : ready.summary.nameAr,
        nameEn: ready.summary.name,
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
    final alone = meal.copy(onDays: {day});
    meal.days.remove(day);
    meals.insert(meals.indexOf(meal) + 1, alone);
    return alone;
  }

  DietEnergy energyOn(int day) => PlateDraft([for (final m in mealsOn(day)) ...m.plate.foods]).energy;

  /// Calories to the target on [day]: below zero when the meals pass it, null without a target.
  /// From the total as it is shown, so the two numbers add up on the screen.
  int? leftOn(int day) => targetCalories == null ? null : targetCalories! - energyOn(day).calories.round();

  /// A food in the coach's own words has no calories, so what is left of its day is not known.
  bool hasTypedOn(int day) => mealsOn(day).any((m) => m.plate.foods.any((f) => f.isTyped));

  /// What [meal] can take on every one of [days], with their other meals as they are: the fullest day
  /// decides. Null when that is not known.
  int? roomFor(MealDraft meal, Set<int> days) {
    if (targetCalories == null || days.isEmpty) return null;
    var room = targetCalories!;
    for (final day in days) {
      final others = [for (final m in mealsOn(day)) if (!identical(m, meal)) ...m.plate.foods];
      if (others.any((f) => f.isTyped)) return null;
      final left = targetCalories! - PlateDraft(others).calories.round();
      if (left < room) room = left;
    }
    return room;
  }

  static const _mainMeals = ['breakfast', 'lunch', 'dinner'];

  /// The main meals still to write on [day].
  List<String> missingOn(int day) {
    if (!isFromScratch || isFullOn(day)) return const [];
    final written = {for (final m in mealsOn(day)) m.type};
    return [for (final type in _mainMeals) if (!written.contains(type)) type];
  }

  bool get isWeekWritten => weekFromSaturday.every((day) => missingOn(day).isEmpty);

  /// The day in the order it is eaten: its meals, and a place (null) for each main one still to write.
  List<(String type, MealDraft? meal)> placesOn(int day) {
    final places = <(String, MealDraft?)>[for (final m in mealsOn(day)) (m.type, m)];
    for (final type in missingOn(day)) {
      final at = places.indexWhere((p) => _eatenOrder[p.$1]! > _eatenOrder[type]!);
      places.insert(at < 0 ? places.length : at, (type, null));
    }
    return places;
  }

  static const _maxMealsInDay = 10;

  bool isFullOn(int day) => mealsOn(day).length >= _maxMealsInDay;

  /// Before the first meal eaten later than it, so breakfast stays first and a second snack last of the snacks.
  void add(MealDraft meal) {
    final at = meals.indexWhere((m) => _eatenOrder[m.type]! > _eatenOrder[meal.type]!);
    meals.insert(at < 0 ? meals.length : at, meal);
  }

  /// The meals' own average day, when every food has its calories: the target when the coach types
  /// none. Added up as the server keeps the foods, so a saved plan gives the same numbers again.
  DailyTargetModel? get mealsTarget {
    final days = [for (final d in weekFromSaturday) if (mealsOn(d).isNotEmpty) d];
    final foods = [for (final d in days) for (final m in mealsOn(d)) ...m.plate.foods];
    if (foods.isEmpty || foods.any((f) => f.isTyped)) return null;
    double average(String of) => foods.fold(0.0, (sum, f) => sum + (f.toJson()[of] as double)) / days.length;
    final calories = (average('calories') / 10).round() * 10;
    if (!_inRange(calories)) return null;
    return _target(calories, average('protein').round(), average('carbs').round(), average('fat').round());
  }

  static bool _same(DailyTargetModel a, DailyTargetModel? b) =>
      b != null &&
      (a.calories, a.proteinGrams, a.carbsGrams, a.fatGrams) == (b.calories, b.proteinGrams, b.carbsGrams, b.fatGrams);

  static bool _inRange(int kcal) => kcal >= minCalories && kcal <= maxCalories;

  /// No target is fine: the meals' own total is used.
  static bool takesTarget(int? kcal) => kcal == null || _inRange(kcal);

  bool get isTargetValid => takesTarget(targetCalories);

  bool get isValid => name.trim().isNotEmpty && isTargetValid && meals.isNotEmpty && meals.every((m) => m.isValid);

  /// No typed target: the meals' own. A typed one keeps the calculator's macros, scaled when the
  /// calories changed.
  Map<String, dynamic>? _targetJson() {
    final calories = targetCalories;
    if (calories == null) return mealsTarget?.toTargetJson();
    final before = _targetBefore;
    if (before == null || before.calories == 0) return _target(calories, 0, 0, 0).toTargetJson();
    int grams(int g) => (g * calories / before.calories).round();
    return _target(calories, grams(before.proteinGrams), grams(before.carbsGrams), grams(before.fatGrams)).toTargetJson();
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
