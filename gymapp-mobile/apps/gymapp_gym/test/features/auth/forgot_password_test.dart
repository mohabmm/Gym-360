import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/features/auth/presentation/screens/login_screen.dart';

/// "Forgot Password?" on the staff login did nothing when tapped.
Future<void> _pump(WidgetTester tester, String locale) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const LoginScreen(),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('Arabic: tapping it says to ask the gym manager', (tester) async {
    await _pump(tester, 'ar');

    await tester.tap(find.byKey(const ValueKey('forgot-password')));
    await tester.pumpAndSettle();

    expect(find.text('اطلب من مدير الجيم يغيّر كلمة المرور.'), findsOneWidget);
    await tester.tap(find.text('تمام'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('English wording', (tester) async {
    await _pump(tester, 'en');

    await tester.tap(find.byKey(const ValueKey('forgot-password')));
    await tester.pumpAndSettle();

    expect(find.text('Ask the gym manager to change your password.'), findsOneWidget);
  });
}
