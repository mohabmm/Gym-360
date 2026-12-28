import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/active_packages_screen.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';

/// As the gym-wide list sends them: no member name, no used count, in no useful order.
const _packages = [
  SessionPackageModel(id: 'p-plenty', memberId: 'm1', name: '12 sessions', totalSessions: 12, remainingSessions: 10),
  SessionPackageModel(id: 'p-last', memberId: 'm2', name: '8 sessions', totalSessions: 8, remainingSessions: 1, trainerName: 'Karim Adel'),
  SessionPackageModel(id: 'p-mid', memberId: 'm3', name: '12 sessions', totalSessions: 12, remainingSessions: 4),
];

const _names = {'m1': ('Omar', 'Said'), 'm2': ('Mona', 'Ali'), 'm3': ('Sara', 'Adel')};

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      activePackagesProvider.overrideWith((ref) async => _packages),
      memberDetailProvider.overrideWith((ref, id) async => UserModel(
          id: id, email: '$id@mail.eg', firstName: _names[id]!.$1, lastName: _names[id]!.$2, role: 'Trainee')),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const ActivePackagesScreen()),
        GoRoute(path: '/members/:id', builder: (_, s) => Scaffold(body: Text('profile of ${s.pathParameters['id']}'))),
      ]),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('fewest sessions left come first', () {
    expect(packagesByFewestLeft(_packages).map((p) => p.id), ['p-last', 'p-mid', 'p-plenty']);
  });

  testWidgets('the list starts with the member about to run out, by name, with real numbers', (tester) async {
    await _pump(tester);

    double top(String id) => tester.getTopLeft(find.byKey(ValueKey('active-package-$id'))).dy;
    expect(top('p-last'), lessThan(top('p-mid')));
    expect(top('p-mid'), lessThan(top('p-plenty')));
    expect(find.text('Mona Ali'), findsOneWidget);
    expect(find.text('Member'), findsNothing);
    expect(find.text('1 of 8 sessions left'), findsOneWidget);
    expect(find.text('10 of 12 sessions left'), findsOneWidget);
  });

  // It was the part used: a member with all 12 left had an empty bar under "12 of 12 left".
  testWidgets('the bar is what is left, as the member and the coach see it, and the coach is named', (tester) async {
    await _pump(tester);

    Finder on(String id, Type part) => find.descendant(of: find.byKey(ValueKey('active-package-$id')), matching: find.byType(part));
    expect(tester.widget<LinearProgressIndicator>(on('p-last', LinearProgressIndicator)).value, 1 / 8);
    expect(find.text('8 sessions · Coach Karim Adel'), findsOneWidget);
  });

  testWidgets("a card opens that member's profile", (tester) async {
    await _pump(tester);

    await tester.tap(find.byKey(const ValueKey('active-package-p-last')));
    await tester.pumpAndSettle();

    expect(find.text('profile of m2'), findsOneWidget);
  });
}
