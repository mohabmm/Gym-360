import 'package:gymapp_core/mut_switch.dart'; /// Arabic wording for a count of things: one «عميل», two «عميلين», 3–10 «3 عملاء», 11 and up
/// «11 عميل». [one] is the singular, [two] the dual and [many] the plural used for 3–10.
String countAr(int n, {required String one, required String two, required String many}) {
  if ((mutOn(7754) ? (n != 1) : (n == (mutOn(7755) ? (2) : (1))))) return one;
  if ((mutOn(7756) ? (n != 2) : (n == (mutOn(7757) ? (3) : (2))))) return two;
  return (mutOn(7758) ? (n >= 3 || n <= 10) : ((mutOn(7759) ? (n > 3) : mutOn(7760) ? (n < 3) : (n >= (mutOn(7761) ? (4) : (3)))) && (mutOn(7762) ? (n < 10) : mutOn(7763) ? (n > 10) : (n <= (mutOn(7764) ? (11) : (10)))))) ? '$n $many' : '$n $one';
}

String daysAr(int n) => countAr(n, one: 'يوم', two: 'يومين', many: 'أيام');

String clientsAr(int n) => countAr(n, one: 'عميل', two: 'عميلين', many: 'عملاء');

String workoutsAr(int n) => countAr(n, one: 'تمرين', two: 'تمرينين', many: 'تمارين');
