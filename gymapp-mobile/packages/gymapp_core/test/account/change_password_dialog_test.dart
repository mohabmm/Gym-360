import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The server's word on a wrong current password, as the real one sends it.
const _wrongPassword = UnauthorizedException(message: 'The provided credentials are invalid.', code: 'User.InvalidCredentials');

/// A person at the settings of either app, asking to change their password.
class _Settings {
  final String language;
  final double textScale;
  Object? refusal;
  final List<PasswordChange> sent = [];

  _Settings({this.language = 'ar', this.textScale = 1, this.refusal});

  Future<void> _save(PasswordChange change) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    sent.add(change);
    if (refusal case final refusal?) throw refusal;
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: Locale(language),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(onPressed: () => changeMyPassword(context, _save), child: const Text('open')),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, {required String current, required String next}) async {
    await tester.enterText(find.byType(TextFormField).first, current);
    await tester.enterText(find.byType(TextFormField).last, next);
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
  }
}

void _savingTests() {
  testWidgets('the new password is saved, and the person is told the other phones have to sign in again', (tester) async {
    final settings = _Settings();
    await settings.open(tester);
    await settings.fill(tester, current: 'first-pass1', next: 'mine-now-9');

    await settings.submit(tester);

    expect(settings.sent, [const PasswordChange(current: 'first-pass1', next: 'mine-now-9')]);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('كلمة المرور اتغيّرت'), findsOneWidget);
  });

  testWidgets('a wrong current password keeps the form open and says so in Arabic', (tester) async {
    final settings = _Settings(refusal: _wrongPassword);
    await settings.open(tester);
    await settings.fill(tester, current: 'not-mine1', next: 'mine-now-9');

    await settings.submit(tester);

    expect(find.textContaining('كلمة المرور الحالية مش صح'), findsOneWidget);
    settings.refusal = null;
    await settings.fill(tester, current: 'first-pass1', next: 'mine-now-9');
    await settings.submit(tester);
    expect(find.textContaining('كلمة المرور اتغيّرت'), findsOneWidget);
  });
}

void _refusedBeforeSendingTests() {
  for (final (what, next, says) in [
    ('too short', 'abc123', '8 حروف أو أرقام على الأقل'),
    ('the same as now', 'first-pass1', 'اختار كلمة مرور غير الحالية'),
    ('empty', '', '8 حروف أو أرقام على الأقل'),
  ]) {
    testWidgets('a new password that is $what is pointed out and never sent', (tester) async {
      final settings = _Settings();
      await settings.open(tester);
      await settings.fill(tester, current: 'first-pass1', next: next);

      await settings.submit(tester);

      expect(find.text(says), findsOneWidget);
      expect(settings.sent, isEmpty);
    });
  }

  testWidgets('without the current password nothing is sent', (tester) async {
    final settings = _Settings();
    await settings.open(tester);
    await settings.fill(tester, current: '', next: 'mine-now-9');

    await settings.submit(tester);

    expect(find.text('اكتب كلمة المرور الحالية'), findsOneWidget);
    expect(settings.sent, isEmpty);
  });
}

void _refusedByTheServerTests() {
  for (final (what, refusal, says) in [
    ('no connection', const ApiException(message: 'x', errorCode: 'NETWORK_ERROR'), 'النت فصل قبل ما الرد يوصل'),
    ('a password the server finds too weak', const ApiException(message: 'Password must be at least 8 characters.', errorCode: 'VALIDATION_ERROR'), 'الجديدة ضعيفة'),
    ('anything else', const ApiException(message: 'boom', errorCode: 'SERVER_ERROR'), 'ماقدرناش نغيّر كلمة المرور'),
  ]) {
    testWidgets('$what: plain Arabic, and what was typed stays', (tester) async {
      final settings = _Settings(refusal: refusal);
      await settings.open(tester);
      await settings.fill(tester, current: 'first-pass1', next: 'mine-now-9');

      await settings.submit(tester);

      expect(find.textContaining(says), findsOneWidget);
      expect(tester.widget<TextFormField>(find.byType(TextFormField).last).controller!.text, 'mine-now-9');
    });
  }

  testWidgets('pressing twice while the server answers sends it once', (tester) async {
    final settings = _Settings();
    await settings.open(tester);
    await settings.fill(tester, current: 'first-pass1', next: 'mine-now-9');

    await tester.tap(find.byType(FilledButton));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(settings.sent, hasLength(1));
  });

  testWidgets('fits a small phone with the largest text, in English too', (tester) async {
    final settings = _Settings(language: 'en', textScale: 2, refusal: _wrongPassword);
    await settings.open(tester);
    await settings.fill(tester, current: 'not-mine1', next: 'mine-now-9');

    await settings.submit(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('current password is not right'), findsOneWidget);
  });
}

void main() {
  _savingTests();
  _refusedBeforeSendingTests();
  _refusedByTheServerTests();
}
