import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/desk_ui.dart';

SessionPackageModel _package(int left, int total) =>
    SessionPackageModel(id: 'p', totalSessions: total, remainingSessions: left);

SessionPackageTemplateModel _template(int sessions, double total) =>
    SessionPackageTemplateModel(id: 't', gymId: 'g', name: 'n', sessionCount: sessions, totalPrice: total, currency: 'EGP');

void main() {
  test('sessions left read remaining first, with the right Arabic count', () {
    String left(int left, int total) => sessionsLeftText(_package(left, total), isArabic: true);

    expect([left(1, 3), left(2, 12)], ['باقي حصة واحدة من 3', 'باقي حصتين من 12']);
    expect([left(8, 12), left(11, 30)], ['باقي 8 حصص من 12', 'باقي 11 حصة من 30']);
    expect(sessionsLeftText(_package(1, 3), isArabic: false), '1 of 3 sessions left');
  });

  test('a number that adds up several running packages says how many, a single package says nothing', () {
    SessionPackageModel sumOf(int packages) => addedUpFrom(_package(13, 24), packages);
    String note(int packages, {bool isArabic = true}) => packagesNote(sumOf(packages), isArabic: isArabic);

    expect([1, 2, 3, 11].map(note), ['', ' (باقتين)', ' (3 باقات)', ' (11 باقة)']);
    expect([note(1, isArabic: false), note(2, isArabic: false)], ['', ' (2 packages)']);
    expect(sessionsLeftText(sumOf(2), isArabic: false), '13 of 24 sessions left (2 packages)');
    expect(sessionsLeftShort(sumOf(3), isArabic: true), 'باقي 13 حصة (3 باقات)');
    expect(packagesNote(_package(13, 24), isArabic: true), '', reason: 'a package nobody added up is one package');
  });

  test('a used-up package says so instead of "0 left"', () {
    expect(sessionsLeftText(_package(0, 8), isArabic: true), 'خلصت كل الحصص');
    expect(sessionsLeftShort(_package(0, 8), isArabic: false), 'None left');
  });

  test('the color follows the shared low-balance rule', () {
    expect(sessionsLeftColor(_package(0, 8)), AppColors.error);
    expect(sessionsLeftColor(_package(2, 8)), AppColors.warning);
    expect(sessionsLeftColor(_package(3, 3)), AppColors.success, reason: 'a new 3-session package is full, not low');
  });

  test('the per-session price never pretends to be a round number', () {
    expect(perSessionAmount(3650, 30), '≈ 121.7', reason: '122 x 30 is 3,660, not 3,650');
    expect([perSessionAmount(1500, 10), perSessionAmount(18000, 12), perSessionAmount(100, 0)], ['150', '1,500', '']);
  });

  test('the per-session price reads in the screen language', () {
    expect(perSessionPrice(_template(30, 3650), isArabic: true), '≈ 121.7 ج.م للحصة');
    expect(perSessionPrice(_template(10, 1500), isArabic: false), 'EGP 150 / session');
  });

  test('Arabic day counts change the noun with the number', () {
    expect([1, 2, 3, 10, 11, 30].map(daysAr), ['يوم واحد', 'يومين', '3 أيام', '10 أيام', '11 يوم', '30 يوم']);
  });

  // "أضف 3 باقة" and "تمت إضافة 2 باقة" on the price-sheet page.
  test('packages are counted in Arabic the way people say them', () {
    expect([1, 2, 3, 11].map(ArabicNoun.packages.of), ['باقة واحدة', 'باقتين', '3 باقات', '11 باقة']);
  });
}
