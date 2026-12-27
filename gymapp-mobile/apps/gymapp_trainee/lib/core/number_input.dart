import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/services.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Digits and one decimal point. Arabic digits and commas are turned into the same number as they
/// are typed: a field that only let 0-9 through stayed empty under an Arabic keyboard.
final decimalInput = TextInputFormatter.withFunction((before, after) {
  final text = normalizeNumber(after.text);
  if ((mutOn(4004) ? (RegExp(r'^\d*\.?\d*$').hasMatch(text)) : (!RegExp(r'^\d*\.?\d*$').hasMatch(text)))) return before;
  final cursor = after.selection.baseOffset;
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: (mutOn(4005) ? (cursor < 0 && cursor > text.length) : ((mutOn(4006) ? (cursor <= 0) : mutOn(4007) ? (cursor >= 0) : (cursor < (mutOn(4008) ? (1) : (0)))) || (mutOn(4009) ? (cursor >= text.length) : mutOn(4010) ? (cursor <= text.length) : (cursor > text.length)))) ? text.length : cursor),
  );
});
