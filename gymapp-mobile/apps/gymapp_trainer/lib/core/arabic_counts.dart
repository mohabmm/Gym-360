import 'package:gymapp_core/mut_switch.dart'; /// Arabic wording for a count of things: one «عميل», two «عميلين», 3–10 «3 عملاء», 11 and up
/// «11 عميل». [one] is the singular, [two] the dual and [many] the plural used for 3–10.
String countAr(int n, {required String one, required String two, required String many}) {
  if ((mutOn(7728) ? (n != 1) : (n == (mutOn(7729) ? (2) : (1))))) return one;
  if ((mutOn(7730) ? (n != 2) : (n == (mutOn(7731) ? (3) : (2))))) return two;
  return (mutOn(7732) ? (n >= 3 || n <= 10) : ((mutOn(7733) ? (n > 3) : mutOn(7734) ? (n < 3) : (n >= (mutOn(7735) ? (4) : (3)))) && (mutOn(7736) ? (n < 10) : mutOn(7737) ? (n > 10) : (n <= (mutOn(7738) ? (11) : (10)))))) ? '$n $many' : '$n $one';
}

String daysAr(int n) => countAr(n, one: 'يوم', two: 'يومين', many: 'أيام');

String clientsAr(int n) => countAr(n, one: 'عميل', two: 'عميلين', many: 'عملاء');

String workoutsAr(int n) => countAr(n, one: 'تمرين', two: 'تمرينين', many: 'تمارين');
