import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart' show OcrLine;
import 'package:gymapp_gym/features/billing/data/package_sheet_parser.dart';

OcrLine _l(String text, double left, double centerY, {double h = 16}) =>
    OcrLine(text, top: centerY - h / 2, bottom: centerY + h / 2, left: left);

/// What ML Kit reads off docs/Scan.jpeg (First Gym's price sheet, photographed at a tilt):
/// the membership table on top, then the PT packages table, then phone numbers.
final _firstGymSheet = [
  _l('Facilities', 116, 508),
  _l('1 Month', 250, 528),
  _l('3 Months', 404, 518),
  _l('1400L.E', 249, 565),
  _l('2750 L.E', 327, 560),
  _l('3750 L.E', 410, 553),
  _l('8000 L.E', 575, 542),
  _l('Body Analysis', 67, 614),
  _l('150 LE', 190, 610),
  _l('Freezing', 76, 752),
  _l('15', 438, 735),
  _l('P.T sessions', 62, 801),
  _l('200 LE', 178, 797),
  _l('PERSONAL TRAINING PACKAGES', 84, 830, h: 26),
  _l('Package', 55, 898, h: 22),
  _l('Price', 250, 888, h: 22),
  _l('Nutrition', 405, 878, h: 22),
  _l('Expires', 585, 872, h: 22),
  _l('10 Sessions', 58, 943),
  _l('1800L.E', 242, 941),
  _l('Nutrition Program', 381, 925),
  _l('20 Days', 598, 924),
  _l('20 Sessions', 52, 981),
  _l('2700 L.E', 236, 978),
  _l('Nutrition Progrdm', 383, 963),
  _l('40 Days', 609, 962),
  _l('30 Sessions', 48, 1020),
  _l('3650 L.E', 236, 1016),
  _l('Nutrition Program', 384, 1000),
  _l('50 Days', 609, 1000),
  _l('24 Hours', 308, 1056),
  _l('Mobile: 01272463444 - 01068857627 - 01559222286', 60, 1104),
];

const parser = PackageSheetParser();

void main() {
  test('reads the three PT packages off the First Gym sheet, ignoring the membership table', () {
    final rows = parser.parse(_firstGymSheet);

    expect(rows.map((r) => (r.name, r.sessions, r.totalPrice, r.validityDays)), [
      ('10 Sessions', 10, 1800.0, 20),
      ('20 Sessions', 20, 2700.0, 40),
      ('30 Sessions', 30, 3650.0, 50),
    ]);
  });

  test('a straight photo with the row on one line and thousands separators', () {
    final rows = parser.parse([
      _l('12 sessions 1,950 EGP 60 days', 20, 100),
      _l('24 sessions 3,600 EGP', 20, 140),
    ]);

    expect(rows.map((r) => (r.sessions, r.totalPrice, r.validityDays)), [(12, 1950.0, 60), (24, 3600.0, null)]);
  });

  test('Arabic sheet with Arabic-Indic digits', () {
    final rows = parser.parse([
      _l('١٠ حصص', 400, 100),
      _l('١٨٠٠ جنيه', 200, 101),
      _l('٣٠ يوم', 40, 99),
    ]);

    expect(rows.single.sessions, 10);
    expect(rows.single.totalPrice, 1800);
    expect(rows.single.validityDays, 30);
  });

  test('a row whose price could not be read keeps the session count for staff to fill in', () {
    final rows = parser.parse([
      _l('8 Sessions', 20, 100),
      _l('16 Sessions', 20, 140),
      _l('2400 L.E', 200, 141),
    ]);

    expect(rows.map((r) => (r.sessions, r.totalPrice)), [(8, null), (16, 2400.0)]);
  });

  test('nothing that looks like a package → empty; a repeated count is read once', () {
    expect(parser.parse([_l('Mobile: 01272463444', 10, 10), _l('24 Hours', 10, 40)]), isEmpty);
    expect(parser.parse([_l('10 Sessions', 10, 10), _l('10 sessions', 10, 400)]).length, 1);
  });
  _hardToReadTests();
}

void _hardToReadTests() {
  // The phone reads lines in its own order, and nobody holds it straight.
  // D-5: the second price for the same number of sessions was dropped without a word.
  test('two prices for the same number of sessions are two packages', () {
    final rows = const PackageSheetParser().parse([
      _l('10 Sessions  1800 L.E', 50, 100),
      _l('10 Sessions  2500 L.E', 50, 140),
    ]);
    expect(rows.map((r) => (r.sessions, r.totalPrice)), [(10, 1800), (10, 2500)]);
  });

  test('a photo tilted the other way, its lines read in any order, gives each package its own price', () {
    double down(double left, double row) => row + left * 0.12;
    final rows = parser.parse([
      _l('60 Days', 600, down(600, 180)),
      _l('30 Sessions', 50, down(50, 180)),
      _l('2700 L.E', 240, down(240, 140)),
      _l('10 Sessions', 50, down(50, 100)),
      _l('3650 L.E', 240, down(240, 180)),
      _l('1800 L.E', 240, down(240, 100)),
      _l('20 Sessions', 50, down(50, 140)),
      _l('20 Days', 600, down(600, 100)),
      _l('40 Days', 600, down(600, 140)),
    ]);

    expect(rows.map((r) => (r.sessions, r.totalPrice, r.validityDays)), [(10, 1800.0, 20), (20, 2700.0, 40), (30, 3650.0, 60)]);
  });

  test('a price printed well below the only package is not taken for its price', () {
    final rows = parser.parse([_l('10 Sessions', 20, 100), _l('4000 L.E', 200, 160)]);
    expect(rows.single.totalPrice, isNull);
    expect(parser.parse([_l('10 Sessions', 20, 100), _l('1800 L.E', 200, 112)]).single.totalPrice, 1800);
  });

  test("days printed on the package's own line win over the row below; one session is a package, none and hundreds are not", () {
    final rows = parser.parse([
      _l('1 session 200 LE 7 days', 20, 100),
      _l('90 Days', 400, 104),
      _l('0 sessions', 20, 140),
      _l('201 sessions', 20, 180),
      _l('200 sessions', 20, 220),
      _l('0 L.E', 200, 220),
    ]);
    expect(rows.map((r) => (r.sessions, r.totalPrice, r.validityDays)), [(1, 200.0, 7), (200, null, null)]);
  });
}
