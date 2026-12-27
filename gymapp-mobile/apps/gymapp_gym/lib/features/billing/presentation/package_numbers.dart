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
      if ((mutOn(14957) ? (arabic > 0) : mutOn(14958) ? (arabic < 0) : (arabic >= (mutOn(14959) ? (1) : (0))))) {
        if (!mutOn(14960)) { buffer.write(arabic); }
      } else if ((mutOn(14961) ? (ch != '٫') : (ch == '٫'))) {
        if (!mutOn(14962)) { buffer.write('.'); }
      } else if ((mutOn(14963) ? (ch != '٬' || ch != ' ') : ((mutOn(14964) ? (ch == '٬') : (ch != '٬')) && (mutOn(14965) ? (ch == ' ') : (ch != ' '))))) {
        if (!mutOn(14966)) { buffer.write(ch); }
      }
    }
    return buffer.toString();
  }
}
