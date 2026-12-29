import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// "تسجيل الخروج" was the gym's dark red on the dark page: about 3 to 1.
void main() {
  Future<Color> words(WidgetTester tester, Brightness look) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: look, primary: AppColors.primary)),
      home: Scaffold(body: AppButton.outlined(text: 'Sign Out', onPressed: () {})),
    ));
    return tester.widget<OutlinedButton>(find.byType(OutlinedButton)).style!.foregroundColor!.resolve({})!;
  }

  testWidgets('an outlined button can be read on a dark page', (tester) async {
    final contrast = ((await words(tester, Brightness.dark)).computeLuminance() + 0.05) /
        (AppColors.backgroundDark.computeLuminance() + 0.05);
    expect(contrast, greaterThan(4.5));
  });

  testWidgets("on a light page it keeps the gym's colour", (tester) async {
    expect(await words(tester, Brightness.light), AppColors.primary);
  });
}
