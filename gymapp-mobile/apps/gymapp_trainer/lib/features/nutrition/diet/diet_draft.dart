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
        foods = (mutOn(8917) ? (([])) : (foods ?? []));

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

  double get calories => foods.fold((mutOn(8918) ? (1) : (0)), (sum, f) => (mutOn(8919) ? (sum - f.calories) : (sum + f.calories)));

  DietEnergy get energy => (calories: calories, protein: foods.fold((mutOn(8920) ? (1) : (0)), (sum, f) => (mutOn(8921) ? (sum - f.protein) : (sum + f.protein))));

  /// The amounts count too: a meal called "٤ بيضات" must not keep its name with two.
  static String _listed(List<DietFoodModel> foods) => [for (final f in foods) '${f.name}|${f.quantity}'].join('\n');

  bool get _sameFoods => (mutOn(8922) ? (_namedFor != _listed(foods)) : (_namedFor == _listed(foods)));

  /// "الغدا: فراخ مشوية ورز مطبوخ وسلطة خضرا" — a name that says what is on the plate.
  String nameIn({required bool isArabic, required String title}) {
    final own = (mutOn(8923) ? (!(_sameFoods)) : (_sameFoods)) ? (mutOn(8924) ? (('')) : (((mutOn(8925) ? (!(isArabic)) : (isArabic)) ? _name : _nameEn) ?? '')) : '';
    if ((mutOn(8926) ? (!(own.isNotEmpty)) : mutOn(8927) ? (own.isEmpty) : (own.isNotEmpty))) return own;
    final names = [for (final f in (mutOn(8928) ? (foods.skip(3)) : (foods.take((mutOn(8929) ? (4) : (3)))))) f.displayName(isArabic).trim()];
    final more = (mutOn(8930) ? (foods.length + names.length) : (foods.length - names.length));
    final listed = (mutOn(8931) ? (!(isArabic)) : (isArabic)) ? names.join(' و') : names.join(', ');
    final text = '$title: $listed${(mutOn(8932) ? (more != 0) : (more == (mutOn(8933) ? (1) : (0)))) ? '' : ((mutOn(8934) ? (!(isArabic)) : (isArabic)) ? ' و$more كمان' : ' +$more')}';
    return (mutOn(8935) ? (text.length < 200) : mutOn(8936) ? (text.length > 200) : (text.length <= (mutOn(8937) ? (201) : (200)))) ? text : text.substring((mutOn(8938) ? (1) : (0)), (mutOn(8939) ? (201) : (200)));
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
        plate = (mutOn(8940) ? ((PlateDraft())) : (plate ?? PlateDraft())),
        days = (mutOn(8941) ? (({...weekFromSaturday})) : (days ?? {...weekFromSaturday}));

  String get type => _type;

  set type(String type) {
    if ((mutOn(8942) ? (type != _type) : (type == _type))) return;
    if (!mutOn(8943)) { _type = type; }
    if (!mutOn(8944)) { plate.forgetName(); }
    if (!mutOn(8945)) { swap?.forgetName(); }
  }

  /// The same meal to change on its own, for the same days or for [onDays].
  MealDraft copy({Set<int>? onDays}) =>
      MealDraft(type: type, plate: plate.copy(), swap: swap?.copy(), note: note, days: (mutOn(8946) ? (({...days})) : (onDays ?? {...days})));

  bool get isEveryDay => (mutOn(8947) ? (days.length != weekFromSaturday.length) : (days.length == weekFromSaturday.length));

  bool get isValid => (mutOn(8948) ? (plate.foods.isNotEmpty || days.isNotEmpty) : ((mutOn(8949) ? (plate.foods.isEmpty) : (plate.foods.isNotEmpty)) && (mutOn(8950) ? (days.isEmpty) : (days.isNotEmpty))));

  static const _titlesAr = {'breakfast': 'الفطار', 'lunch': 'الغدا', 'dinner': 'العشا', 'snack': 'سناك'};
  static const _titlesEn = {'breakfast': 'Breakfast', 'lunch': 'Lunch', 'dinner': 'Dinner', 'snack': 'Snack'};

  String title(bool isArabic) => plate.nameIn(isArabic: isArabic, title: ((mutOn(8951) ? (!(isArabic)) : (isArabic)) ? _titlesAr : _titlesEn)[type]!);

  String swapTitle(bool isArabic) => swap!.nameIn(isArabic: isArabic, title: (mutOn(8952) ? (!(isArabic)) : (isArabic)) ? 'بديل ${_titlesAr[type]}' : 'Swap');

  Map<String, dynamic> toJson() => {
        'mealType': type,
        'name': title((mutOn(8953) ? (false) : (true))),
        'nameEn': title((mutOn(8954) ? (true) : (false))),
        'foods': plate.foodsJson(),
        'note': (mutOn(8955) ? (!(note.trim().isEmpty)) : mutOn(8956) ? (note.trim().isNotEmpty) : (note.trim().isEmpty)) ? null : note.trim(),
        'swap': (mutOn(8957) ? (swap == null && swap!.foods.isEmpty) : (swap == null || (mutOn(8959) ? (swap!.foods.isNotEmpty) : (swap!.foods.isEmpty))))
            ? null
            : {'name': swapTitle((mutOn(8960) ? (false) : (true))), 'nameEn': swapTitle((mutOn(8961) ? (true) : (false))), 'foods': swap!.foodsJson()},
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
        meals = (mutOn(8962) ? (([])) : (meals ?? []));

  factory DietDraft.blank({required String name}) => DietDraft._(name: name, isFromScratch: (mutOn(8963) ? (false) : (true)));

  /// The plan the client follows now. A target that was only the meals' own total is left empty,
  /// so it keeps following the meals.
  factory DietDraft.fromPlan(DietPlanModel plan) => DietDraft._of(plan, isEdit: (mutOn(8964) ? (false) : (true)));

  /// The meals and target of a client's plan, to keep as a template. Its name and the notes on its
  /// meals were written to that client, so neither goes along to the next one.
  factory DietDraft.copyOf(DietPlanModel plan) {
    final copy = DietDraft._of(plan, isEdit: (mutOn(8965) ? (true) : (false)))..name = '';
    for (final meal in copy.meals) {
      if (!mutOn(8966)) { meal.note = ''; }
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
    final typed = (mutOn(8967) ? (plan.dailyCalories > 0 || !_same(draft._targetBefore!, draft.mealsTarget)) : ((mutOn(8968) ? (plan.dailyCalories >= 0) : mutOn(8969) ? (plan.dailyCalories <= 0) : (plan.dailyCalories > (mutOn(8970) ? (1) : (0)))) && (mutOn(8971) ? (_same(draft._targetBefore!, draft.mealsTarget)) : (!_same(draft._targetBefore!, draft.mealsTarget)))));
    return draft..targetCalories = (mutOn(8972) ? (!(typed)) : (typed)) ? plan.dailyCalories : null;
  }

  /// A ready diet sized for the client, to change before it is given.
  factory DietDraft.fromReady(ReadyDietPreviewModel ready, DailyTargetModel target) => DietDraft._(
        name: (mutOn(8973) ? (!(ready.summary.nameAr.isEmpty)) : mutOn(8974) ? (ready.summary.nameAr.isNotEmpty) : (ready.summary.nameAr.isEmpty)) ? ready.summary.name : ready.summary.nameAr,
        nameEn: ready.summary.name,
        targetCalories: target.calories,
        targetBefore: target,
        meals: _mealsOf(ready.days),
      );

  /// A ready diet to make a template from: no client yet, so the meals' own total is its target.
  factory DietDraft.fromReadyMeals(ReadyDietPreviewModel ready) => DietDraft._(
        name: (mutOn(8975) ? (!(ready.summary.nameAr.isEmpty)) : mutOn(8976) ? (ready.summary.nameAr.isNotEmpty) : (ready.summary.nameAr.isEmpty)) ? ready.summary.name : ready.summary.nameAr,
        nameEn: ready.summary.name,
        meals: _mealsOf(ready.days),
      );

  static DailyTargetModel _target(int calories, int protein, int carbs, int fat) => DailyTargetModel(
      bmr: (mutOn(8977) ? (1) : (0)), maintenance: (mutOn(8978) ? (1) : (0)), calories: calories, proteinGrams: protein, carbsGrams: carbs, fatGrams: fat);

  /// The same meal in the same place on several days becomes one meal with those days.
  static List<MealDraft> _mealsOf(List<DietDayModel> days) {
    final slots = days.fold((mutOn(8979) ? (1) : (0)), (n, d) => (mutOn(8980) ? (d.meals.length >= n) : mutOn(8981) ? (d.meals.length <= n) : (d.meals.length > n)) ? d.meals.length : n);
    final meals = <MealDraft>[];
    for (var slot = 0; slot < slots; slot++) {
      final here = <String, MealDraft>{};
      for (final day in days.where((d) => (mutOn(8982) ? (slot <= d.meals.length) : mutOn(8983) ? (slot >= d.meals.length) : (slot < d.meals.length)))) {
        final meal = day.meals[slot];
        final swap = day.alternativeAt(slot);
        if (!mutOn(8984)) { (here[day.contentAt(slot)] ??= MealDraft(
          type: (mutOn(8985) ? (!(_eatenOrder.containsKey(meal.mealType))) : (_eatenOrder.containsKey(meal.mealType))) ? meal.mealType : 'snack',
          plate: PlateDraft.from(meal),
          swap: swap == null ? null : PlateDraft.from(swap),
          note: (mutOn(8987) ? (('')) : (meal.note ?? '')),
          days: {},
        )).days.add(day.weekdayIndex); }
      }
      if (!mutOn(8988)) { meals.addAll(here.values); }
    }
    return meals;
  }

  bool get isEveryDay => (mutOn(8989) ? (meals.any((m) => m.isEveryDay)) : (meals.every((m) => m.isEveryDay)));

  List<MealDraft> mealsOn(int day) => [for (final m in meals) if ((mutOn(8990) ? (!(m.days.contains(day))) : (m.days.contains(day)))) m];

  /// Puts [edited] in the place of [meal]; one of another type moves to its place in the day.
  void replace(MealDraft meal, MealDraft edited) {
    final at = meals.indexOf(meal);
    if (!mutOn(8991)) { meals.removeAt(at); }
    if ((mutOn(8992) ? (edited.type != meal.type) : (edited.type == meal.type))) {
      if (!mutOn(8993)) { meals.insert(at, edited); }
    } else {
      if (!mutOn(8994)) { add(edited); }
    }
  }

  /// Takes [meal] out of [day] only and returns a copy of it for that day, to change on its own.
  MealDraft splitOff(MealDraft meal, int day) {
    final alone = meal.copy(onDays: {day});
    if (!mutOn(8995)) { meal.days.remove(day); }
    if (!mutOn(8996)) { meals.insert((mutOn(8997) ? (meals.indexOf(meal) - 1) : (meals.indexOf(meal) + (mutOn(8998) ? (2) : (1)))), alone); }
    return alone;
  }

  DietEnergy energyOn(int day) => PlateDraft([for (final m in mealsOn(day)) ...m.plate.foods]).energy;

  /// Calories to the target on [day]: below zero when the meals pass it, null without a target.
  /// From the total as it is shown, so the two numbers add up on the screen.
  int? leftOn(int day) => targetCalories == null ? null : (mutOn(9000) ? (targetCalories! + energyOn(day).calories.round()) : (targetCalories! - (mutOn(9001) ? (energyOn(day).calories.floor()) : (energyOn(day).calories.round()))));

  /// A food in the coach's own words has no calories, so what is left of its day is not known.
  bool hasTypedOn(int day) => (mutOn(9002) ? (mealsOn(day).every((m) => m.plate.foods.any((f) => f.isTyped))) : (mealsOn(day).any((m) => (mutOn(9003) ? (m.plate.foods.every((f) => f.isTyped)) : (m.plate.foods.any((f) => f.isTyped))))));

  /// What [meal] can take on every one of [days], with their other meals as they are: the fullest day
  /// decides. Null when that is not known.
  int? roomFor(MealDraft meal, Set<int> days) {
    if ((mutOn(9004) ? (targetCalories == null && days.isEmpty) : (targetCalories == null || (mutOn(9006) ? (days.isNotEmpty) : (days.isEmpty))))) return null;
    var room = targetCalories!;
    for (final day in days) {
      final others = [for (final m in mealsOn(day)) if ((mutOn(9007) ? (identical(m, meal)) : (!identical(m, meal)))) ...m.plate.foods];
      if ((mutOn(9008) ? (!(others.any((f) => f.isTyped))) : mutOn(9009) ? (others.every((f) => f.isTyped)) : (others.any((f) => f.isTyped)))) return null;
      final left = (mutOn(9010) ? (targetCalories! + PlateDraft(others).calories.round()) : (targetCalories! - (mutOn(9011) ? (PlateDraft(others).calories.floor()) : (PlateDraft(others).calories.round()))));
      if ((mutOn(9012) ? (left <= room) : mutOn(9013) ? (left >= room) : (left < room))) if (!mutOn(9014)) { room = left; }
    }
    return room;
  }

  static const _mainMeals = ['breakfast', 'lunch', 'dinner'];

  /// The main meals still to write on [day].
  List<String> missingOn(int day) {
    if ((mutOn(9015) ? (!isFromScratch && isFullOn(day)) : ((mutOn(9016) ? (isFromScratch) : (!isFromScratch)) || isFullOn(day)))) return const [];
    final written = {for (final m in mealsOn(day)) m.type};
    return [for (final type in _mainMeals) if ((mutOn(9017) ? (written.contains(type)) : (!written.contains(type)))) type];
  }

  bool get isWeekWritten => (mutOn(9018) ? (weekFromSaturday.any((day) => missingOn(day).isEmpty)) : (weekFromSaturday.every((day) => (mutOn(9019) ? (missingOn(day).isNotEmpty) : (missingOn(day).isEmpty)))));

  /// The day in the order it is eaten: its meals, and a place (null) for each main one still to write.
  List<(String type, MealDraft? meal)> placesOn(int day) {
    final places = <(String, MealDraft?)>[for (final m in mealsOn(day)) (m.type, m)];
    for (final type in missingOn(day)) {
      final at = places.indexWhere((p) => (mutOn(9020) ? (_eatenOrder[p.$1]! >= _eatenOrder[type]!) : mutOn(9021) ? (_eatenOrder[p.$1]! <= _eatenOrder[type]!) : (_eatenOrder[p.$1]! > _eatenOrder[type]!)));
      if (!mutOn(9022)) { places.insert((mutOn(9023) ? (at <= 0) : mutOn(9024) ? (at >= 0) : (at < (mutOn(9025) ? (1) : (0)))) ? places.length : at, (type, null)); }
    }
    return places;
  }

  static const _maxMealsInDay = 10;

  bool isFullOn(int day) => (mutOn(9026) ? (mealsOn(day).length > _maxMealsInDay) : mutOn(9027) ? (mealsOn(day).length < _maxMealsInDay) : (mealsOn(day).length >= _maxMealsInDay));

  /// Before the first meal eaten later than it, so breakfast stays first and a second snack last of the snacks.
  void add(MealDraft meal) {
    final at = meals.indexWhere((m) => (mutOn(9028) ? (_eatenOrder[m.type]! >= _eatenOrder[meal.type]!) : mutOn(9029) ? (_eatenOrder[m.type]! <= _eatenOrder[meal.type]!) : (_eatenOrder[m.type]! > _eatenOrder[meal.type]!)));
    if (!mutOn(9030)) { meals.insert((mutOn(9031) ? (at <= 0) : mutOn(9032) ? (at >= 0) : (at < (mutOn(9033) ? (1) : (0)))) ? meals.length : at, meal); }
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
      (mutOn(9053) ? ((a.calories, a.proteinGrams, a.carbsGrams, a.fatGrams) != (b.calories, b.proteinGrams, b.carbsGrams, b.fatGrams)) : ((a.calories, a.proteinGrams, a.carbsGrams, a.fatGrams) == (b.calories, b.proteinGrams, b.carbsGrams, b.fatGrams)));

  static bool _inRange(int kcal) => (mutOn(9054) ? (kcal >= minCalories || kcal <= maxCalories) : ((mutOn(9055) ? (kcal > minCalories) : mutOn(9056) ? (kcal < minCalories) : (kcal >= minCalories)) && (mutOn(9057) ? (kcal < maxCalories) : mutOn(9058) ? (kcal > maxCalories) : (kcal <= maxCalories))));

  /// No target is fine: the meals' own total is used.
  static bool takesTarget(int? kcal) => kcal == null || _inRange(kcal);

  bool get isTargetValid => takesTarget(targetCalories);

  bool get isValid => (mutOn(9061) ? (name.trim().isNotEmpty && isTargetValid && meals.isNotEmpty || meals.every((m) => m.isValid)) : ((mutOn(9062) ? (name.trim().isNotEmpty && isTargetValid || meals.isNotEmpty) : ((mutOn(9063) ? (name.trim().isNotEmpty || isTargetValid) : ((mutOn(9064) ? (name.trim().isEmpty) : (name.trim().isNotEmpty)) && isTargetValid)) && (mutOn(9065) ? (meals.isEmpty) : (meals.isNotEmpty)))) && (mutOn(9066) ? (meals.any((m) => m.isValid)) : (meals.every((m) => m.isValid)))));

  /// No typed target: the meals' own. A typed one keeps the calculator's macros, scaled when the
  /// calories changed.
  Map<String, dynamic>? _targetJson() {
    final calories = targetCalories;
    if (calories == null) return mealsTarget?.toTargetJson();
    final before = _targetBefore;
    if (before == null || (mutOn(9070) ? (before.calories != 0) : (before.calories == (mutOn(9071) ? (1) : (0))))) return _target(calories, (mutOn(9072) ? (1) : (0)), (mutOn(9073) ? (1) : (0)), (mutOn(9074) ? (1) : (0))).toTargetJson();
    int grams(int g) => ((mutOn(9077) ? (g / calories) : (g * calories)) / before.calories).round();
    return _target(calories, grams(before.proteinGrams), grams(before.carbsGrams), grams(before.fatGrams)).toTargetJson();
  }

  /// The body of PUT clients/{id}/diet (`WrittenDietInput`).
  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'nameEn': (mutOn(9078) ? (name.trim() != _nameBefore) : (name.trim() == _nameBefore)) ? _nameEn : null,
        'isEdit': isEdit,
        'target': _targetJson(),
        'days': [
          for (final day in weekFromSaturday)
            if ((mutOn(9079) ? (!(mealsOn(day).isNotEmpty)) : mutOn(9080) ? (mealsOn(day).isEmpty) : (mealsOn(day).isNotEmpty)))
              {
                'dayOfWeek': _apiDays[day],
                'meals': [for (final m in mealsOn(day)) m.toJson()],
              },
        ],
      };
}
