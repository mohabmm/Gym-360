import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// An extended FAB (icon + label, e.g. "اضافة مدرب") must not be clipped to a circle.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final isArabic in [true, false]) {
    testWidgets('FABs are stadium-shaped (isArabic: $isArabic)', (tester) async {
      final theme = AppTheme.light(isArabic: isArabic);
      expect(theme.floatingActionButtonTheme.shape, isA<StadiumBorder>());
    });
  }
}
