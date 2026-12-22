import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/auth/presentation/widgets/saved_login_notice.dart';

class _Auth extends AuthNotifier {
  _Auth(this._state);
  final AuthState _state;

  @override
  Future<AuthState> build() async => _state;
}

Future<void> _show(WidgetTester tester, AuthState state) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [authProvider.overrideWith(() => _Auth(state))],
    child: const MaterialApp(
      locale: Locale('ar'),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: SavedLoginNotice()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a saved login that could not be reopened offers a retry', (tester) async {
    await _show(
      tester,
      const AuthState(
        status: AuthStatus.unauthenticated,
        restoreFailure: ApiException(message: 'Service unavailable', statusCode: 503),
      ),
    );

    expect(find.text('حسابك لسه محفوظ على الجهاز'), findsOneWidget);
    expect(find.text('حاول تاني'), findsOneWidget);
  });

  testWidgets('a plain signed-out desk sees only the login form', (tester) async {
    await _show(tester, const AuthState(status: AuthStatus.unauthenticated));

    expect(find.text('حاول تاني'), findsNothing);
  });
}
