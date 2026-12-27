import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/date_symbol_data_local.dart';

const _ar = AppLanguage.arabic;
const _en = AppLanguage.english;

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  group('NumberFormatter.formatCurrency', () {
    test('arabic uses ج.م suffix', () {
      final result =
          NumberFormatter.formatCurrency(const Egp(1500), language: _ar);
      expect(result, contains('ج.م'));
    });

    test('english uses currency prefix', () {
      final result =
          NumberFormatter.formatCurrency(const Egp(1500), language: _en);
      expect(result, startsWith('EGP'));
    });
  });
}
