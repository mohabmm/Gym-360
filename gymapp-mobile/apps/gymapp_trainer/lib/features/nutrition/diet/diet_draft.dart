import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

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
        foods = (mutOn(9100) ? (([])) : (foods ?? []));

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

  double get calories => foods.fold((mutOn(9101) ? (1) : (0)), (sum, f) => (mutOn(9102) ? (sum - f.calories) : (sum + f.calories)));

  DietEnergy get energy => (calories: calories, protein: foods.fold((mutOn(9103) ? (1) : (0)), (sum, f) => (mutOn(9104) ? (sum - f.protein) : (sum + f.protein))));

  /// The amounts count too: a meal called "٤ بيضات" must not keep its name with two.
  static String _listed(List<DietFoodModel> foods) => [for (final f in foods) '${f.name}|${f.quantity}'].join('\n');

  bool get _sameFoods => (mutOn(9105) ? (_namedFor != _listed(foods)) : (_namedFor == _listed(foods)));

  /// "الغدا: فراخ مشوية ورز مطبوخ وسلطة خضرا" — a name that says what is on the plate.
  String nameIn({required bool isArabic, required String title}) {
    final own = (mutOn(9106) ? (!(_sameFoods)) : (_sameFoods)) ? (mutOn(9107) ? (('')) : (((mutOn(9108) ? (!(isArabic)) : (isArabic)) ? _name : _nameEn) ?? '')) : '';
    if ((mutOn(9109) ? (!(own.isNotEmpty)) : mutOn(9110) ? (own.isEmpty) : (own.isNotEmpty))) return own;
    final names = [for (final f in (mutOn(9111) ? (foods.skip(3)) : (foods.take((mutOn(9112) ? (4) : (3)))))) f.displayName(isArabic).trim()];
    final more = (mutOn(9113) ? (foods.length + names.length) : (foods.length - names.length));
    final listed = (mutOn(9114) ? (!(isArabic)) : (isArabic)) ? names.join(' و') : names.join(', ');
    final text = '$title: $listed${(mutOn(9115) ? (more != 0) : (more == (mutOn(9116) ? (1) : (0)))) ? '' : ((mutOn(9117) ? (!(isArabic)) : (isArabic)) ? ' و$more كمان' : ' +$more')}';
    return (mutOn(9118) ? (text.length < 200) : mutOn(9119) ? (text.length > 200) : (text.length <= (mutOn(9120) ? (201) : (200)))) ? text : text.substring((mutOn(9121) ? (1) : (0)), (mutOn(9122) ? (201) : (200)));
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
        plate = (mutOn(9123) ? ((PlateDraft())) : (plate ?? PlateDraft())),
        days = (mutOn(9124) ? (({...weekFromSaturday})) : (days ?? {...weekFromSaturday}));

  String get type => _type;

  set type(String type) {
    if ((mutOn(9125) ? (type != _type) : (type == _type))) return;
    if (!mutOn(9126)) { _type = type; }
    if (!mutOn(9127)) { plate.forgetName(); }
    if (!mutOn(9128)) { swap?.forgetName(); }
  }

  /// The same meal to change on its own, for the same days or for [onDays].
  MealDraft copy({Set<int>? onDays}) =>
      MealDraft(type: type, plate: plate.copy(), swap: swap?.copy(), note: note, days: (mutOn(9129) ? (({...days})) : (onDays ?? {...days})));

  bool get isEveryDay => (mutOn(9130) ? (days.length != weekFromSaturday.length) : (days.length == weekFromSaturday.length));

  bool get isValid => (mutOn(9131) ? (plate.foods.isNotEmpty || days.isNotEmpty) : ((mutOn(9132) ? (plate.foods.isEmpty) : (plate.foods.isNotEmpty)) && (mutOn(9133) ? (days.isEmpty) : (days.isNotEmpty))));

  static const _titlesAr = {'breakfast': 'الفطار', 'lunch': 'الغدا', 'dinner': 'العشا', 'snack': 'سناك'};
  static const _titlesEn = {'breakfast': 'Breakfast', 'lunch': 'Lunch', 'dinner': 'Dinner', 'snack': 'Snack'};

  String title(bool isArabic) => plate.nameIn(isArabic: isArabic, title: ((mutOn(9134) ? (!(isArabic)) : (isArabic)) ? _titlesAr : _titlesEn)[type]!);

  String swapTitle(bool isArabic) => swap!.nameIn(isArabic: isArabic, title: (mutOn(9135) ? (!(isArabic)) : (isArabic)) ? 'بديل ${_titlesAr[type]}' : 'Swap');

  Map<String, dynamic> toJson() => {
        'mealType': type,
        'name': title((mutOn(9136) ? (false) : (true))),
        'nameEn': title((mutOn(9137) ? (true) : (false))),
        'foods': plate.foodsJson(),
        'note': (mutOn(9138) ? (!(note.trim().isEmpty)) : mutOn(9139) ? (note.trim().isNotEmpty) : (note.trim().isEmpty)) ? null : note.trim(),
        'swap': (mutOn(9140) ? (swap == null && swap!.foods.isEmpty) : (swap == null || (mutOn(9142) ? (swap!.foods.isNotEmpty) : (swap!.foods.isEmpty))))
            ? null
            : {'name': swapTitle((mutOn(9143) ? (false) : (true))), 'nameEn': swapTitle((mutOn(9144) ? (true) : (false))), 'foods': swap!.foodsJson()},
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
        meals = (mutOn(9145) ? (([])) : (meals ?? []));

  factory DietDraft.blank({required String name}) => DietDraft._(name: name, isFromScratch: (mutOn(9146) ? (false) : (true)));

  /// The plan the client follows now. A target that was only the meals' own total is left empty,
  /// so it keeps following the meals.
  factory DietDraft.fromPlan(DietPlanModel plan) {
    final draft = DietDraft._(
      name: plan.name,
      nameEn: plan.description,
      targetBefore: _target(plan.dailyCalories, plan.proteinGrams, plan.carbsGrams, plan.fatGrams),
      meals: _mealsOf(plan.days),
      isEdit: (mutOn(9147) ? (false) : (true)),
    );
    final typed = (mutOn(9148) ? (plan.dailyCalories > 0 || !_same(draft._targetBefore!, draft.mealsTarget)) : ((mutOn(9149) ? (plan.dailyCalories >= 0) : mutOn(9150) ? (plan.dailyCalories <= 0) : (plan.dailyCalories > (mutOn(9151) ? (1) : (0)))) && (mutOn(9152) ? (_same(draft._targetBefore!, draft.mealsTarget)) : (!_same(draft._targetBefore!, draft.mealsTarget)))));
    return draft..targetCalories = (mutOn(9153) ? (!(typed)) : (typed)) ? plan.dailyCalories : null;
  }

  /// A ready diet sized for the client, to change before it is given.
  factory DietDraft.fromReady(ReadyDietPreviewModel ready, DailyTargetModel target) => DietDraft._(
        name: (mutOn(9154) ? (!(ready.summary.nameAr.isEmpty)) : mutOn(9155) ? (ready.summary.nameAr.isNotEmpty) : (ready.summary.nameAr.isEmpty)) ? ready.summary.name : ready.summary.nameAr,
        nameEn: ready.summary.name,
        targetCalories: target.calories,
        targetBefore: target,
        meals: _mealsOf(ready.days),
      );

  static DailyTargetModel _target(int calories, int protein, int carbs, int fat) => DailyTargetModel(
      bmr: (mutOn(9156) ? (1) : (0)), maintenance: (mutOn(9157) ? (1) : (0)), calories: calories, proteinGrams: protein, carbsGrams: carbs, fatGrams: fat);

  /// The same meal in the same place on several days becomes one meal with those days.
  static List<MealDraft> _mealsOf(List<DietDayModel> days) {
    final slots = days.fold((mutOn(9158) ? (1) : (0)), (n, d) => (mutOn(9159) ? (d.meals.length >= n) : mutOn(9160) ? (d.meals.length <= n) : (d.meals.length > n)) ? d.meals.length : n);
    final meals = <MealDraft>[];
    for (var slot = 0; slot < slots; slot++) {
      final here = <String, MealDraft>{};
      for (final day in days.where((d) => (mutOn(9161) ? (slot <= d.meals.length) : mutOn(9162) ? (slot >= d.meals.length) : (slot < d.meals.length)))) {
        final meal = day.meals[slot];
        final swap = day.alternativeAt(slot);
        if (!mutOn(9163)) { (here[day.contentAt(slot)] ??= MealDraft(
          type: (mutOn(9164) ? (!(_eatenOrder.containsKey(meal.mealType))) : (_eatenOrder.containsKey(meal.mealType))) ? meal.mealType : 'snack',
          plate: PlateDraft.from(meal),
          swap: swap == null ? null : PlateDraft.from(swap),
          note: (mutOn(9166) ? (('')) : (meal.note ?? '')),
          days: {},
        )).days.add(day.weekdayIndex); }
      }
      if (!mutOn(9167)) { meals.addAll(here.values); }
    }
    return meals;
  }

  bool get isEveryDay => (mutOn(9168) ? (meals.any((m) => m.isEveryDay)) : (meals.every((m) => m.isEveryDay)));

  List<MealDraft> mealsOn(int day) => [for (final m in meals) if ((mutOn(9169) ? (!(m.days.contains(day))) : (m.days.contains(day)))) m];

  /// Puts [edited] in the place of [meal]; one of another type moves to its place in the day.
  void replace(MealDraft meal, MealDraft edited) {
    final at = meals.indexOf(meal);
    if (!mutOn(9170)) { meals.removeAt(at); }
    if ((mutOn(9171) ? (edited.type != meal.type) : (edited.type == meal.type))) {
      if (!mutOn(9172)) { meals.insert(at, edited); }
    } else {
      if (!mutOn(9173)) { add(edited); }
    }
  }

  /// Takes [meal] out of [day] only and returns a copy of it for that day, to change on its own.
  MealDraft splitOff(MealDraft meal, int day) {
    final alone = meal.copy(onDays: {day});
    if (!mutOn(9174)) { meal.days.remove(day); }
    if (!mutOn(9175)) { meals.insert((mutOn(9176) ? (meals.indexOf(meal) - 1) : (meals.indexOf(meal) + (mutOn(9177) ? (2) : (1)))), alone); }
    return alone;
  }

  DietEnergy energyOn(int day) => PlateDraft([for (final m in mealsOn(day)) ...m.plate.foods]).energy;

  /// Calories to the target on [day]: below zero when the meals pass it, null without a target.
  /// From the total as it is shown, so the two numbers add up on the screen.
  int? leftOn(int day) => targetCalories == null ? null : (mutOn(9179) ? (targetCalories! + energyOn(day).calories.round()) : (targetCalories! - (mutOn(9180) ? (energyOn(day).calories.floor()) : (energyOn(day).calories.round()))));

  /// A food in the coach's own words has no calories, so what is left of its day is not known.
  bool hasTypedOn(int day) => (mutOn(9181) ? (mealsOn(day).every((m) => m.plate.foods.any((f) => f.isTyped))) : (mealsOn(day).any((m) => (mutOn(9182) ? (m.plate.foods.every((f) => f.isTyped)) : (m.plate.foods.any((f) => f.isTyped))))));

  /// What [meal] can take on every one of [days], with their other meals as they are: the fullest day
  /// decides. Null when that is not known.
  int? roomFor(MealDraft meal, Set<int> days) {
    if ((mutOn(9183) ? (targetCalories == null && days.isEmpty) : (targetCalories == null || (mutOn(9185) ? (days.isNotEmpty) : (days.isEmpty))))) return null;
    var room = targetCalories!;
    for (final day in days) {
      final others = [for (final m in mealsOn(day)) if ((mutOn(9186) ? (identical(m, meal)) : (!identical(m, meal)))) ...m.plate.foods];
      if ((mutOn(9187) ? (!(others.any((f) => f.isTyped))) : mutOn(9188) ? (others.every((f) => f.isTyped)) : (others.any((f) => f.isTyped)))) return null;
      final left = (mutOn(9189) ? (targetCalories! + PlateDraft(others).calories.round()) : (targetCalories! - (mutOn(9190) ? (PlateDraft(others).calories.floor()) : (PlateDraft(others).calories.round()))));
      if ((mutOn(9191) ? (left <= room) : mutOn(9192) ? (left >= room) : (left < room))) if (!mutOn(9193)) { room = left; }
    }
    return room;
  }

  static const _mainMeals = ['breakfast', 'lunch', 'dinner'];

  /// The main meals still to write on [day].
  List<String> missingOn(int day) {
    if ((mutOn(9194) ? (!isFromScratch && isFullOn(day)) : ((mutOn(9195) ? (isFromScratch) : (!isFromScratch)) || isFullOn(day)))) return const [];
    final written = {for (final m in mealsOn(day)) m.type};
    return [for (final type in _mainMeals) if ((mutOn(9196) ? (written.contains(type)) : (!written.contains(type)))) type];
  }

  bool get isWeekWritten => (mutOn(9197) ? (weekFromSaturday.any((day) => missingOn(day).isEmpty)) : (weekFromSaturday.every((day) => (mutOn(9198) ? (missingOn(day).isNotEmpty) : (missingOn(day).isEmpty)))));

  /// The day in the order it is eaten: its meals, and a place (null) for each main one still to write.
  List<(String type, MealDraft? meal)> placesOn(int day) {
    final places = <(String, MealDraft?)>[for (final m in mealsOn(day)) (m.type, m)];
    for (final type in missingOn(day)) {
      final at = places.indexWhere((p) => (mutOn(9199) ? (_eatenOrder[p.$1]! >= _eatenOrder[type]!) : mutOn(9200) ? (_eatenOrder[p.$1]! <= _eatenOrder[type]!) : (_eatenOrder[p.$1]! > _eatenOrder[type]!)));
      if (!mutOn(9201)) { places.insert((mutOn(9202) ? (at <= 0) : mutOn(9203) ? (at >= 0) : (at < (mutOn(9204) ? (1) : (0)))) ? places.length : at, (type, null)); }
    }
    return places;
  }

  static const _maxMealsInDay = 10;

  bool isFullOn(int day) => (mutOn(9205) ? (mealsOn(day).length > _maxMealsInDay) : mutOn(9206) ? (mealsOn(day).length < _maxMealsInDay) : (mealsOn(day).length >= _maxMealsInDay));

  /// Before the first meal eaten later than it, so breakfast stays first and a second snack last of the snacks.
  void add(MealDraft meal) {
    final at = meals.indexWhere((m) => (mutOn(9207) ? (_eatenOrder[m.type]! >= _eatenOrder[meal.type]!) : mutOn(9208) ? (_eatenOrder[m.type]! <= _eatenOrder[meal.type]!) : (_eatenOrder[m.type]! > _eatenOrder[meal.type]!)));
    if (!mutOn(9209)) { meals.insert((mutOn(9210) ? (at <= 0) : mutOn(9211) ? (at >= 0) : (at < (mutOn(9212) ? (1) : (0)))) ? meals.length : at, meal); }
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
      (mutOn(9232) ? ((a.calories, a.proteinGrams, a.carbsGrams, a.fatGrams) != (b.calories, b.proteinGrams, b.carbsGrams, b.fatGrams)) : ((a.calories, a.proteinGrams, a.carbsGrams, a.fatGrams) == (b.calories, b.proteinGrams, b.carbsGrams, b.fatGrams)));

  static bool _inRange(int kcal) => (mutOn(9233) ? (kcal >= minCalories || kcal <= maxCalories) : ((mutOn(9234) ? (kcal > minCalories) : mutOn(9235) ? (kcal < minCalories) : (kcal >= minCalories)) && (mutOn(9236) ? (kcal < maxCalories) : mutOn(9237) ? (kcal > maxCalories) : (kcal <= maxCalories))));

  /// No target is fine: the meals' own total is used.
  static bool takesTarget(int? kcal) => kcal == null || _inRange(kcal);

  bool get isTargetValid => takesTarget(targetCalories);

  bool get isValid => (mutOn(9240) ? (name.trim().isNotEmpty && isTargetValid && meals.isNotEmpty || meals.every((m) => m.isValid)) : ((mutOn(9241) ? (name.trim().isNotEmpty && isTargetValid || meals.isNotEmpty) : ((mutOn(9242) ? (name.trim().isNotEmpty || isTargetValid) : ((mutOn(9243) ? (name.trim().isEmpty) : (name.trim().isNotEmpty)) && isTargetValid)) && (mutOn(9244) ? (meals.isEmpty) : (meals.isNotEmpty)))) && (mutOn(9245) ? (meals.any((m) => m.isValid)) : (meals.every((m) => m.isValid)))));

  /// No typed target: the meals' own. A typed one keeps the calculator's macros, scaled when the
  /// calories changed.
  Map<String, dynamic>? _targetJson() {
    final calories = targetCalories;
    if (calories == null) return mealsTarget?.toTargetJson();
    final before = _targetBefore;
    if (before == null || (mutOn(9249) ? (before.calories != 0) : (before.calories == (mutOn(9250) ? (1) : (0))))) return _target(calories, (mutOn(9251) ? (1) : (0)), (mutOn(9252) ? (1) : (0)), (mutOn(9253) ? (1) : (0))).toTargetJson();
    int grams(int g) => ((mutOn(9256) ? (g / calories) : (g * calories)) / before.calories).round();
    return _target(calories, grams(before.proteinGrams), grams(before.carbsGrams), grams(before.fatGrams)).toTargetJson();
  }

  /// The body of PUT clients/{id}/diet (`WrittenDietInput`).
  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'nameEn': (mutOn(9257) ? (name.trim() != _nameBefore) : (name.trim() == _nameBefore)) ? _nameEn : null,
        'isEdit': isEdit,
        'target': _targetJson(),
        'days': [
          for (final day in weekFromSaturday)
            if ((mutOn(9258) ? (!(mealsOn(day).isNotEmpty)) : mutOn(9259) ? (mealsOn(day).isEmpty) : (mealsOn(day).isNotEmpty)))
              {
                'dayOfWeek': _apiDays[day],
                'meals': [for (final m in mealsOn(day)) m.toJson()],
              },
        ],
      };
}
