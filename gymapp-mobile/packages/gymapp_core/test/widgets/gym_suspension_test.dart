import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

Widget _app(String language, {Widget? home, TransitionBuilder? builder}) => MaterialApp(
      theme: AppTheme.light(),
      locale: Locale(language),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home ?? const SizedBox(),
      builder: builder,
    );

void main() {
  testWidgets('a coach or member of a suspended gym sees only that, in clean text', (tester) async {
    // The coach app shows it in place of everything, with no page around it.
    await tester.pumpWidget(_app('ar', home: const Text('clients'), builder: (_, __) => const GymSuspensionOverlay()));

    // It is the gym's subscription, not theirs: "subscription suspended" sent members to the desk to pay.
    expect(find.text('التطبيق متوقف مؤقتًا'), findsOneWidget);
    expect(find.textContaining('الاشتراك'), findsNothing);
    expect(find.text('clients'), findsNothing);
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      final style = text.text.style!;
      expect(style.decoration ?? TextDecoration.none, TextDecoration.none, reason: text.text.toPlainText());
    }
  });

  testWidgets('the desk of a suspended gym can still read its pages, under a line saying whom to call', (tester) async {
    await tester.pumpWidget(_app(
      'en',
      home: const Scaffold(body: GymSuspensionOverlay(isStaffApp: true, child: Center(child: Text('members')))),
    ));

    expect(find.text('members'), findsOneWidget);
    expect(find.textContaining('Contact Gym 360 support'), findsOneWidget);
  });
}
