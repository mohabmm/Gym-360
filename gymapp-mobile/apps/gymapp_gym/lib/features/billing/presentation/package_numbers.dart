import 'package:gymapp_core/mut_switch.dart'; /// Numbers typed in the package form, as an Egyptian keyboard types them: Arabic-Indic digits
/// (١٢ ، ١٨٠٠) or Western ones, with thousands separators ("1,800", "١٬٨٠٠").
class PackageNumbers {
  const PackageNumbers._();

  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

  /// "١٢" / " 12 " → 12; anything else → null.
  static int? sessions(String text) => int.tryParse(western(text));

  /// "1,800" / "١٬٨٠٠" / "1800.50" / "١٨٠٠٫٥" → the amount; anything else → null.
  /// A comma is a thousands separator here (prices are whole pounds), never a decimal point.
  static double? price(String text) => double.tryParse(western(text).replaceAll(',', ''));

  /// Arabic-Indic digits → Western, Arabic separators dropped / turned into a decimal point.
  static String western(String text) {
    final buffer = StringBuffer();
    for (final ch in text.trim().split('')) {
      final arabic = _arabicDigits.indexOf(ch);
      if ((mutOn(14553) ? (arabic > 0) : mutOn(14554) ? (arabic < 0) : (arabic >= (mutOn(14555) ? (1) : (0))))) {
        if (!mutOn(14556)) { buffer.write(arabic); }
      } else if ((mutOn(14557) ? (ch != '٫') : (ch == '٫'))) {
        if (!mutOn(14558)) { buffer.write('.'); }
      } else if ((mutOn(14559) ? (ch != '٬' || ch != ' ') : ((mutOn(14560) ? (ch == '٬') : (ch != '٬')) && (mutOn(14561) ? (ch == ' ') : (ch != ' '))))) {
        if (!mutOn(14562)) { buffer.write(ch); }
      }
    }
    return buffer.toString();
  }
}
