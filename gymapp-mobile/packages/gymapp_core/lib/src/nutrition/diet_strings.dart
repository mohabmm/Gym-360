import '../utils/arabic_counts.dart';
import '../utils/arabic_days.dart';
import 'diet_models.dart';

/// Arabic / English copy shared by the coach's diet flow and the member's diet screens.
class DietStrings {
  final bool isArabic;

  const DietStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String kcal(num n) => _t('${n.round()} سعرة', '${n.round()} kcal');
  String grams(num n) => _t('${n.round()} جم', '${n.round()} g');
  String millilitres(int ml) => _t('$ml مل', '$ml ml');

  /// 250 ml of water is "0.25 لتر"; two litres are "2 لتر".
  String litres(int ml) {
    final amount = (ml / 1000).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return _t('$amount لتر', '$amount L');
  }

  String get protein => _t('بروتين', 'Protein');
  String get carbs => _t('كارب', 'Carbs');
  String get fat => _t('دهون', 'Fat');
  String get alternative => _t('بديل', 'Swap');
  String get dailyTarget => _t('هدفك اليومي', 'Daily target');

  String mealType(String type) => switch (type.toLowerCase()) {
        'breakfast' => _t('فطار', 'Breakfast'),
        'lunch' => _t('غدا', 'Lunch'),
        'dinner' => _t('عشا', 'Dinner'),
        _ => _t('سناك', 'Snack'),
      };

  /// "فول مدمس 150 جم", or the coach's own words when they typed the line.
  String food(DietFoodModel f) => f.isTyped ? f.name : '${f.displayName(isArabic)} ${amount(f)}';

  /// "فطار", or the plan's own word for the meal when it has another one ("السحور", "بعد التراويح").
  String slot(DietMealModel m) {
    final type = mealType(m.mealType);
    final named = m.slotName(isArabic);
    return named.isEmpty || named == 'ال$type' ? type : named;
  }

  /// "150 جم", "250 مل", "½ رغيف", "× 2" (other pieces: eggs, fruit); nothing for a typed line.
  String amount(DietFoodModel food) => switch (food.unit) {
        '' => '',
        'g' => _t('${_n(food.quantity)} جم', '${_n(food.quantity)} g'),
        'ml' => _t('${_n(food.quantity)} مل', '${_n(food.quantity)} ml'),
        _ when isArabic && food.name.contains('(loaf)') => _loaves(food.quantity),
        _ => '× ${_n(food.quantity)}',
      };

  static const _loaf = ArabicNoun(one: 'رغيف', two: 'رغيفين', few: 'أرغفة', many: 'رغيف');

  /// Whole loaves follow the count ("3 أرغفة"); parts of one do not ("1½ رغيف").
  String _loaves(double n) => n == n.truncate() ? _loaf.of(n.truncate()) : '${_n(n)} رغيف';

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

  String sex(DietSex s) => s == DietSex.male ? _t('ذكر', 'Male') : _t('أنثى', 'Female');

  String weekday(int index) => isArabic
      ? ArabicDays.full[index.clamp(0, 6)]
      : const ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'][index.clamp(0, 6)];

  /// The day under its circle.
  String weekdayShort(int index) => isArabic
      ? ArabicDays.short[index.clamp(0, 6)]
      : weekday(index).substring(0, 3);

  static String _n(double v) {
    const fractions = {'0.25': '¼', '0.50': '½', '0.75': '¾'};
    final whole = v.truncate();
    final part = fractions[(v - whole).toStringAsFixed(2)];
    if (part == null) return v == whole ? '$whole' : v.toStringAsFixed(1);
    return whole == 0 ? part : '$whole$part';
  }
}
