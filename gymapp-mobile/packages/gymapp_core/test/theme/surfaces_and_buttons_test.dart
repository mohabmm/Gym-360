import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// What the person sees when a box, a menu or a button is drawn with the app's theme.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const greenGym = GymBrandingTheme(
      branding: GymBrandingModel(primaryColor: '#10B981', secondaryColor: '#0F172A'));

  testWidgets('a dialog is white, not tinted with a washed-out green of the gym colour', (tester) async {
    await _show(tester, greenGym, const AlertDialog(content: Text('x')));

    expect(tester.widget<Material>(_materialOf(AlertDialog)).color, AppColors.surfaceLight);
  });

  testWidgets('a dialog on a dark phone is one of the app\'s dark greys', (tester) async {
    await _show(tester, greenGym, const AlertDialog(content: Text('x')), dark: true);

    expect(tester.widget<Material>(_materialOf(AlertDialog)).color, AppColors.cardDark);
  });

  testWidgets('the main button and the outlined one under it have the same corners', (tester) async {
    await _show(
        tester,
        greenGym,
        Column(children: [
          FilledButton(onPressed: () {}, child: const Text('a')),
          OutlinedButton(onPressed: () {}, child: const Text('b')),
        ]));

    expect(_corners(tester, FilledButton), _corners(tester, OutlinedButton));
    expect(tester.getSize(find.byType(FilledButton)).height, greaterThanOrEqualTo(48));
  });

  testWidgets('a soft button carries the gym colour, so it does not look switched off', (tester) async {
    await _show(tester, greenGym, FilledButton.tonal(onPressed: () {}, child: const Text('a')));

    final words = tester.widget<RichText>(find.descendant(of: find.byType(FilledButton), matching: find.byType(RichText)));
    final hue = HSLColor.fromColor(words.text.style!.color!);
    expect(hue.hue, closeTo(HSLColor.fromColor(const Color(0xFF10B981)).hue, 15));
    expect(hue.saturation, greaterThan(0.4));
  });
}

Future<void> _show(WidgetTester tester, GymBrandingTheme gym, Widget child, {bool dark = false}) => tester.pumpWidget(
    MaterialApp(theme: dark ? AppTheme.dark(branding: gym) : AppTheme.light(branding: gym), home: Scaffold(body: child)));

Finder _materialOf(Type widget) => find.descendant(of: find.byType(widget), matching: find.byWidgetPredicate((w) => w is Material && w.shape != null)).first;

BorderRadiusGeometry _corners(WidgetTester tester, Type button) =>
    (tester.widget<Material>(_materialOf(button)).shape! as RoundedRectangleBorder).borderRadius;
