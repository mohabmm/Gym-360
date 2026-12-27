import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Opens [page] on a tall screen for the signed-in coach of [container]. Wherever the page goes
/// next (home, the session's log) is an empty page, so a test only sees the page it is about.
Future<void> pumpCoachPage(WidgetTester tester, ProviderContainer container, Widget page, {String locale = 'en'}) async {
  tester.view.physicalSize = const Size(1200, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        routes: [GoRoute(path: '/', builder: (_, __) => page)],
        errorBuilder: (_, __) => const SizedBox(),
      ),
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

/// Opens [page] from a page with one button, for pages that close themselves when they are done:
/// the coach is back once `find.text('open')` shows again.
Future<void> openCoachPage(WidgetTester tester, ProviderContainer container, Widget page, {String locale = 'en'}) async {
  await pumpCoachPage(
    tester,
    container,
    Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
          child: const Text('open'),
        ),
      ),
    ),
    locale: locale,
  );
  await tapAndSettle(tester, find.text('open'));
}

/// Taps [target] and waits for what it starts.
Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Types each value into the field with that label.
Future<void> fillFields(WidgetTester tester, Map<String, String> values) async {
  final fields = find.byWidgetPredicate((w) => w is AppTextField || w is TextField);
  for (final MapEntry(key: label, value: text) in values.entries) {
    await tester.enterText(find.ancestor(of: find.text(label), matching: fields).first, text);
  }
}
