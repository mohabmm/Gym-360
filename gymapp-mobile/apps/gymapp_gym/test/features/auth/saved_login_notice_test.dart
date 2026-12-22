import 'dart:async';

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

/// A start-up check that has not answered yet.
class _Waiting extends AuthNotifier {
  @override
  Future<AuthState> build() => Completer<AuthState>().future;
}

/// A start-up check that broke in a way nobody planned for.
class _Broken extends AuthNotifier {
  @override
  Future<AuthState> build() async => throw StateError('storage broke');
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
    expect(find.text('محتاجين تدخل تاني'), findsNothing);
  });

  for (final dropped in SavedLoginDrop.values) {
    testWidgets('a dropped saved login says why: ${dropped.name}', (tester) async {
      await _show(
        tester,
        AuthState(status: AuthStatus.unauthenticated, dropped: (why: dropped, detail: 'GET /profile 401 · refresh 401')),
      );

      expect(find.text('محتاجين تدخل تاني'), findsOneWidget);
      expect(find.text(droppedLoginText(dropped, isArabic: true)), findsOneWidget);
      expect(find.text('حاول تاني'), findsNothing, reason: 'only a new sign-in helps here');
      expect(find.text('GET /profile 401 · refresh 401'), findsOneWidget, reason: 'the support line');
    });
  }

  testWidgets('while the saved login is being checked, the desk is told so', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [authProvider.overrideWith(_Waiting.new)],
      child: const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: SavedLoginNotice()),
      ),
    ));
    await tester.pump();

    expect(find.text('بنراجع الدخول المحفوظ…'), findsOneWidget);
  });

  testWidgets('a start-up that failed for another reason offers a retry', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [authProvider.overrideWith(_Broken.new)],
      child: const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: SavedLoginNotice()),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('مقدرناش نفتح الدخول المحفوظ'), findsOneWidget);
    expect(find.text('حاول تاني'), findsOneWidget);
  });

  test('each reason has its own sentence', () {
    final sentences = {for (final d in SavedLoginDrop.values) droppedLoginText(d, isArabic: true)};
    expect(sentences, hasLength(SavedLoginDrop.values.length));
  });
}
