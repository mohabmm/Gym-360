/// Arabic day names as people here say them, by `DateTime.weekday % 7` (0 = Sunday).
abstract final class ArabicDays {
  static const full = ['الأحد', 'الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت'];

  /// The whole word without "ال", short enough to stand under a day's circle.
  static const short = ['أحد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت'];
}
