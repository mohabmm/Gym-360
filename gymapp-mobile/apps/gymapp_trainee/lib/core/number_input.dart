import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/services.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Digits and one decimal point. Arabic digits and commas are turned into the same number as they
/// are typed: a field that only let 0-9 through stayed empty under an Arabic keyboard.
final decimalInput = TextInputFormatter.withFunction((before, after) {
  final text = normalizeNumber(after.text);
  if ((mutOn(3803) ? (RegExp(r'^\d*\.?\d*$').hasMatch(text)) : (!RegExp(r'^\d*\.?\d*$').hasMatch(text)))) return before;
  final cursor = after.selection.baseOffset;
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: (mutOn(3804) ? (cursor < 0 && cursor > text.length) : ((mutOn(3805) ? (cursor <= 0) : mutOn(3806) ? (cursor >= 0) : (cursor < (mutOn(3807) ? (1) : (0)))) || (mutOn(3808) ? (cursor >= text.length) : mutOn(3809) ? (cursor <= text.length) : (cursor > text.length)))) ? text.length : cursor),
  );
});
