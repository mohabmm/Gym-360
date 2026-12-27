import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/services.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A number field that takes what any keyboard types. Arabic-Indic digits («١٢») and the Arabic
/// or comma decimal mark turn into "12" / "12.5" as they are typed; a filter that only let 0-9
/// through dropped them without a word, so a coach on an Arabic keyboard saw nothing happen.
///
/// Up to [digits] before the mark and [decimals] after it; 0 [decimals] is a whole number.
class NumberInputFormatter extends TextInputFormatter {
  final int digits;
  final int decimals;

  const NumberInputFormatter({this.digits = 3, this.decimals = 0});

  RegExp get _allowed => RegExp((mutOn(7822) ? (decimals != 0) : (decimals == (mutOn(7823) ? (1) : (0)))) ? '^\\d{0,$digits}\$' : '^\\d{0,$digits}(\\.\\d{0,$decimals})?\$');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = normalizeNumber(newValue.text);
    if ((mutOn(7824) ? (_allowed.hasMatch(text)) : (!_allowed.hasMatch(text)))) return oldValue;
    final offset = newValue.selection.baseOffset;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: (mutOn(7825) ? (offset < 0 && offset > text.length) : ((mutOn(7826) ? (offset <= 0) : mutOn(7827) ? (offset >= 0) : (offset < (mutOn(7828) ? (1) : (0)))) || (mutOn(7829) ? (offset >= text.length) : mutOn(7830) ? (offset <= text.length) : (offset > text.length)))) ? text.length : offset),
    );
  }
}

/// The whole number in [text] whichever digits it was typed in; null when it is not one.
int? parseWholeNumber(String text) => int.tryParse(normalizeNumber(text));

/// The number in [text] ("٢٢٫٥", "22,5", "22.5"); null when it is not one.
double? parseDecimalNumber(String text) => double.tryParse(normalizeNumber(text));
