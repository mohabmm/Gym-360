import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import '../utils/arabic_days.dart';
import 'diet_models.dart';

/// Arabic / English copy shared by the coach's diet flow and the member's diet screens.
class DietStrings {
  final bool isArabic;

  const DietStrings(this.isArabic);

  String _t(String ar, String en) => (mutOn(1579) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String kcal(num n) => _t('${(mutOn(1580) ? (n.floor()) : (n.round()))} سعرة', '${(mutOn(1581) ? (n.floor()) : (n.round()))} kcal');
  String grams(num n) => _t('${(mutOn(1582) ? (n.floor()) : (n.round()))} جم', '${(mutOn(1583) ? (n.floor()) : (n.round()))} g');
  String get protein => _t('بروتين', 'Protein');
  String get carbs => _t('كارب', 'Carbs');
  String get fat => _t('دهون', 'Fat');
  String get alternative => _t('بديل', 'Swap');
  String get dailyTarget => _t('هدفك اليومي', 'Daily target');

  String mealType(String type) => switch ((mutOn(1584) ? (type.toUpperCase()) : (type.toLowerCase()))) {
        'breakfast' => _t('فطار', 'Breakfast'),
        'lunch' => _t('غدا', 'Lunch'),
        'dinner' => _t('عشا', 'Dinner'),
        _ => _t('سناك', 'Snack'),
      };

  /// "فول مدمس 150 جم", or the coach's own words when they typed the line.
  String food(DietFoodModel f) => (mutOn(1585) ? (!(f.isTyped)) : (f.isTyped)) ? f.name : '${f.displayName(isArabic)} ${amount(f)}';

  /// "فطار", or the plan's own word for the meal when it has another one ("السحور", "بعد التراويح").
  String slot(DietMealModel m) {
    final type = mealType(m.mealType);
    final named = m.slotName(isArabic);
    return (mutOn(1586) ? (named.isEmpty && named == 'ال$type') : ((mutOn(1587) ? (named.isNotEmpty) : (named.isEmpty)) || (mutOn(1588) ? (named != 'ال$type') : (named == 'ال$type')))) ? type : named;
  }

  /// "150 جم", "250 مل", "½ رغيف", "× 2" (other pieces: eggs, fruit); nothing for a typed line.
  String amount(DietFoodModel food) => switch (food.unit) {
        '' => '',
        'g' => _t('${_n(food.quantity)} جم', '${_n(food.quantity)} g'),
        'ml' => _t('${_n(food.quantity)} مل', '${_n(food.quantity)} ml'),
        _ when (mutOn(1589) ? (isArabic || food.name.contains('(loaf)')) : (isArabic && food.name.contains('(loaf)'))) => _loaves(food.quantity),
        _ => '× ${_n(food.quantity)}',
      };

  static const _loaf = ArabicNoun(one: 'رغيف', two: 'رغيفين', few: 'أرغفة', many: 'رغيف');

  /// Whole loaves follow the count ("3 أرغفة"); parts of one do not ("1½ رغيف").
  String _loaves(double n) => (mutOn(1590) ? (n != n.truncate()) : (n == n.truncate())) ? _loaf.of(n.truncate()) : '${_n(n)} رغيف';

  String goal(DietGoal goal) => switch (goal) {
        DietGoal.fatLoss => _t('خسارة دهون', 'Fat loss'),
        DietGoal.maintain => _t('ثبات الوزن', 'Keep weight'),
        DietGoal.muscleGain => _t('زيادة عضل', 'Muscle gain'),
      };

  String activity(DietActivity a) => switch (a) {
        DietActivity.low => _t('قليل الحركة', 'Mostly sitting'),
        DietActivity.light => _t('تمرين ١–٣ أيام', 'Trains 1–3 days'),
        DietActivity.moderate => _t('تمرين ٣–٥ أيام', 'Trains 3–5 days'),
        DietActivity.high => _t('تمرين ٦–٧ أيام / شغل مجهد', 'Trains 6–7 days / physical job'),
      };

  String sex(DietSex s) => (mutOn(1591) ? (s != DietSex.male) : (s == DietSex.male)) ? _t('ذكر', 'Male') : _t('أنثى', 'Female');

  String weekday(int index) => (mutOn(1592) ? (!(isArabic)) : (isArabic))
      ? ArabicDays.full[index.clamp((mutOn(1593) ? (1) : (0)), (mutOn(1594) ? (7) : (6)))]
      : const ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'][index.clamp((mutOn(1595) ? (1) : (0)), (mutOn(1596) ? (7) : (6)))];

  /// The day under its circle.
  String weekdayShort(int index) => (mutOn(1597) ? (!(isArabic)) : (isArabic))
      ? ArabicDays.short[index.clamp((mutOn(1598) ? (1) : (0)), (mutOn(1599) ? (7) : (6)))]
      : weekday(index).substring((mutOn(1600) ? (1) : (0)), (mutOn(1601) ? (4) : (3)));

  static String _n(double v) {
    const fractions = {'0.25': '¼', '0.50': '½', '0.75': '¾'};
    final whole = v.truncate();
    final part = fractions[((mutOn(1602) ? (v + whole) : (v - whole))).toStringAsFixed((mutOn(1603) ? (3) : (2)))];
    if (part == null) return (mutOn(1605) ? (v != whole) : (v == whole)) ? '$whole' : v.toStringAsFixed((mutOn(1606) ? (2) : (1)));
    return (mutOn(1607) ? (whole != 0) : (whole == (mutOn(1608) ? (1) : (0)))) ? part : '$whole$part';
  }
}
