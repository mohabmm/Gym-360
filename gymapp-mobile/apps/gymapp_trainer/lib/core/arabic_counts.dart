/// Arabic wording for a count of things: one «عميل», two «عميلين», 3–10 «3 عملاء», 11 and up
/// «11 عميل». [one] is the singular, [two] the dual and [many] the plural used for 3–10.
String countAr(int n, {required String one, required String two, required String many}) {
  if (n == 1) return one;
  if (n == 2) return two;
  return n >= 3 && n <= 10 ? '$n $many' : '$n $one';
}

String daysAr(int n) => countAr(n, one: 'يوم', two: 'يومين', many: 'أيام');

String clientsAr(int n) => countAr(n, one: 'عميل', two: 'عميلين', many: 'عملاء');

/// Workout days of a plan, not exercises.
String workoutsAr(int n) => '${daysAr(n)} تمرين';

String exercisesAr(int n) => countAr(n, one: 'تمرين', two: 'تمرينين', many: 'تمارين');
