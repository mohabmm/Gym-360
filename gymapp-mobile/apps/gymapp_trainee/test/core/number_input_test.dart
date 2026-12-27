import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/core/number_input.dart';

/// Weight, height, InBody and food amounts as the member types them.
TextEditingValue _typed(String text, {int? cursor, String before = ''}) => decimalInput.formatEditUpdate(
      TextEditingValue(text: before),
      TextEditingValue(text: text, selection: TextSelection.collapsed(offset: cursor ?? text.length)),
    );

void main() {
  test('an Arabic keyboard writes the same number', () {
    expect([_typed('٧٢٫٥').text, _typed('72,5').text, _typed('٢٥٠').text], ['72.5', '72.5', '250']);
  });

  test('letters and a second decimal point are refused, and the field keeps what it had', () {
    expect([_typed('72a', before: '72').text, _typed('7.2.', before: '7.2').text], ['72', '7.2']);
  });

  test('correcting a digit in the middle keeps the cursor there', () {
    // "72.5" becomes "782.5": the next key belongs after the 8, not at the end.
    expect(_typed('782.5', cursor: 2, before: '72.5').selection.baseOffset, 2);
  });
}
