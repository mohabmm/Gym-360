import 'package:gymapp_core/mut_switch.dart'; /// Arabic wording for a count of things: one «عميل», two «عميلين», 3–10 «3 عملاء», 11 and up
/// «11 عميل». [one] is the singular, [two] the dual and [many] the plural used for 3–10.
String countAr(int n, {required String one, required String two, required String many}) {
  if ((mutOn(7547) ? (n != 1) : (n == (mutOn(7548) ? (2) : (1))))) return one;
  if ((mutOn(7549) ? (n != 2) : (n == (mutOn(7550) ? (3) : (2))))) return two;
  return (mutOn(7551) ? (n >= 3 || n <= 10) : ((mutOn(7552) ? (n > 3) : mutOn(7553) ? (n < 3) : (n >= (mutOn(7554) ? (4) : (3)))) && (mutOn(7555) ? (n < 10) : mutOn(7556) ? (n > 10) : (n <= (mutOn(7557) ? (11) : (10)))))) ? '$n $many' : '$n $one';
}

String daysAr(int n) => countAr(n, one: 'يوم', two: 'يومين', many: 'أيام');

String clientsAr(int n) => countAr(n, one: 'عميل', two: 'عميلين', many: 'عملاء');

String workoutsAr(int n) => countAr(n, one: 'تمرين', two: 'تمرينين', many: 'تمارين');
