import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/assign_trainer_form.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../../helpers/phone.dart';

const _coach = UserModel(id: 't-1', email: 'c@gym.eg', firstName: 'Bassem', lastName: 'Coach', role: 'Trainer');
const _hasCoach = ApiException(
  message: 'This member already has a coach with sessions left. Assign a new coach after those sessions are used.',
  statusCode: 409,
);

/// A server that keeps the sale waiting until the test lets it answer.
class _SlowServer implements ApiClient {
  var answer = Completer<void>();
  int salesSent = 0;
  List<Map<String, dynamic>> packages = const [];

  @override
  Future<T> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic data) parser,
    dynamic cancelToken,
  }) async {
    salesSent++;
    await answer.future;
    return parser(null);
  }

  /// The member's packages: none until the test says a sale was saved.
  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic data) parser,
    dynamic cancelToken,
  }) async =>
      parser(packages);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(id: 'desk-1', email: 'desk@gym.eg', firstName: 'Desk', lastName: 'One', role: 'Receptionist'),
        currentGymId: 'g-1',
        staffRole: 'receptionist',
      );
}

/// A member profile with nothing but the button that opens the dialog; then the dialog
/// filled in (coach and 8 sessions) and "Assign" tapped once.
Future<_SlowServer> _openFillAndAssign(WidgetTester tester) async {
  final server = _SlowServer();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(server),
      authProvider.overrideWith(_Auth.new),
      featureFlagServiceProvider.overrideWithValue(const DeskFlags()),
      trainersProvider.overrideWith((ref) async => const [_coach]),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) {
            // The profile is only reachable signed in: the desk user is known by now.
            ref.watch(authProvider);
            return TextButton(
              onPressed: () => showAssignTrainerDialog(context, ref, memberId: 'm-1'),
              child: const Text('open'),
            );
          },
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('assign-trainer')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Bassem Coach').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '8');
  await tester.enterText(find.byKey(const ValueKey('assign-price')), '900');
  await _tapAssign(tester);
  return server;
}

Future<void> _tapAssign(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('assign-confirm')), warnIfMissed: false);
  await tester.pump();
  await tester.pump();
}

void main() {
  // The word above the first field was cut in half by the edge of the scrolling part.
  testWidgets('the name of the first field is read in full', (tester) async {
    await _openFillAndAssign(tester);

    final form = find.descendant(of: find.byType(AlertDialog), matching: find.byType(SingleChildScrollView));
    final label = find.descendant(of: form, matching: find.text('Coach'));
    expect(tester.getTopLeft(label).dy, greaterThanOrEqualTo(tester.getTopLeft(form).dy));
  });

  testWidgets('while the sale is on its way the dialog is busy: tapping Assign again sends nothing', (tester) async {
    final server = await _openFillAndAssign(tester);

    expect(tester.widget<TextButton>(find.byKey(const ValueKey('assign-confirm'))).onPressed, isNull);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Cancel')).onPressed, isNull);
    await _tapAssign(tester);
    expect(server.salesSent, 1);

    server.answer.complete();
    await tester.pumpAndSettle();
    expect(find.text('Assign Trainer'), findsNothing, reason: 'the dialog closed');
    expect(find.text('Trainer assigned'), findsOneWidget);
    expect(server.salesSent, 1);
  });

  testWidgets('Back does not close the dialog while the sale is on its way', (tester) async {
    final server = await _openFillAndAssign(tester);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Assign Trainer'), findsOneWidget, reason: 'closed now, the desk could start another sale');

    server.answer.complete();
    await tester.pumpAndSettle();
    expect(find.text('Trainer assigned'), findsOneWidget);
  });

  testWidgets('a refused sale keeps the dialog open with the reason, ready for another try', (tester) async {
    final server = await _openFillAndAssign(tester);

    server.answer.completeError(_hasCoach);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('assign-error')), findsOneWidget);
    expect(find.text('Assign Trainer'), findsOneWidget);
    expect(tester.widget<TextButton>(find.byKey(const ValueKey('assign-confirm'))).onPressed, isNotNull);
  });

  testWidgets('a second try with other sessions says the first try was saved, not "assigned"', (tester) async {
    final server = await _openFillAndAssign(tester);
    server.answer.completeError(const ApiException(message: 'timeout'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('assign-confirm')), findsOneWidget, reason: 'nothing saved as far as known');

    // The first sale lands late; the desk changes the count and tries again.
    server.packages = const [{'id': 'p-1'}];
    await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '12');
    await _tapAssign(tester);
    await tester.pumpAndSettle();

    expect(server.salesSent, 1);
    expect(find.textContaining('The first try was already saved'), findsOneWidget);
    expect(find.text('Trainer assigned'), findsNothing);
  });
}
