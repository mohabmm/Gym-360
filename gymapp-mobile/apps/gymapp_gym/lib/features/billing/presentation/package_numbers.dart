/// Numbers typed in the package form, as an Egyptian keyboard types them: Arabic-Indic digits
/// (١٢ ، ١٨٠٠) or Western ones, with thousands separators ("1,800", "١٬٨٠٠").
class PackageNumbers {
  const PackageNumbers._();

  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

  /// "١٢" / " 12 " → 12; anything else → null.
  static int? sessions(String text) => int.tryParse(western(text));

  /// "1,800" / "١٬٨٠٠" / "1800.50" / "١٨٠٠٫٥" → the amount; anything else → null.
  /// A comma is a thousands separator here (prices are whole pounds), never a decimal point.
  static double? price(String text) => double.tryParse(western(text).replaceAll(',', ''));

  /// Only the digits change (١٠٤٢ → 1042), one for one: names, spaces and signs stay as typed.
  static String digits(String text) => text.split('').map((ch) {
        final arabic = _arabicDigits.indexOf(ch);
        return arabic < 0 ? ch : '$arabic';
      }).join();

  /// Arabic-Indic digits → Western, Arabic separators dropped / turned into a decimal point.
  static String western(String text) {
    final buffer = StringBuffer();
    for (final ch in text.trim().split('')) {
      final arabic = _arabicDigits.indexOf(ch);
      if (arabic >= 0) {
        buffer.write(arabic);
      } else if (ch == '٫') {
        buffer.write('.');
      } else if (ch != '٬' && ch != ' ') {
        buffer.write(ch);
      }
    }
    return buffer.toString();
  }
}
