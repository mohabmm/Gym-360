import 'package:flutter/services.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Digits and one decimal point. Arabic digits and commas are turned into the same number as they
/// are typed: a field that only let 0-9 through stayed empty under an Arabic keyboard.
final decimalInput = TextInputFormatter.withFunction((before, after) {
  final text = normalizeNumber(after.text);
  if (!RegExp(r'^\d*\.?\d*$').hasMatch(text)) return before;
  return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
});
