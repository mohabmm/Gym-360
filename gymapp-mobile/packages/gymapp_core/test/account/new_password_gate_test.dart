import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

const _typedAtSignIn = 'reception-1';
const _titleAr = 'اختار كلمة مرور جديدة';

UserModel _person({bool onFirstPassword = true, bool canSkip = true, String id = 'mona'}) => UserModel(
      id: id,
      email: '$id@example.com',
      firstName: 'Mona',
      lastName: 'Adel',
      role: 'trainee',
      onFirstPassword: onFirstPassword,
      canSkipNewPassword: canSkip,
    );

/// One of the apps on a small phone, with the server behind it. The home of the app is «الرئيسية».
class _App {
  UserModel? person;
  final String language;
  final double textScale;
  final PasswordHelper helper;
  Object? refusal;
  final List<PasswordChange> sent = [];
  bool signedOut = false;
  final _changed = ValueNotifier(0);
  ProviderContainer container = ProviderContainer();

  _App(this.person, {this.language = 'ar', this.textScale = 1, this.helper = PasswordHelper.reception});

  Future<void> _save(PasswordChange change) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (refusal case final refusal?) throw refusal;
    sent.add(change);
    person = person!.copyWith(onFirstPassword: false);
    _changed.value++;
  }

  Future<void> _signOut() async {
    signedOut = true;
    person = null;
    _changed.value++;
  }

  /// The sign-in form keeps what was typed for the gate; [typed] null is an app opened again later.
  Future<void> open(WidgetTester tester, {String? typed = _typedAtSignIn}) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container.read(typedPasswordProvider.notifier).state = typed == null ? null : TypedPassword(typed);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(language),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: ValueListenableBuilder(
            valueListenable: _changed,
            builder: (_, __, ___) => NewPasswordGate(
                person: person, save: _save, signOut: _signOut, helper: helper, child: child!),
          ),
        ),
        home: const Scaffold(body: Text('الرئيسية')),
      ),
    ));
    await tester.pumpAndSettle();
  }

  bool get isHome => find.text('الرئيسية').evaluate().isNotEmpty;
}

Future<void> _type(WidgetTester tester, String password, {String? again}) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(fields.evaluate().length - 2), password);
  await tester.enterText(fields.last, again ?? password);
}

Future<void> _press(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  group('who is asked', _whoIsAskedTests);
  group('skipping', _skipTests);
  group('what is typed', _typedTests);
  group('the server says no', _refusalTests);
  group('large text', _largeTextTests);
  test('a typed password never reaches a log', () => expect(const TypedPassword('secret-1').toString(), isNot(contains('secret'))));
}

void _whoIsAskedTests() {
  testWidgets('someone on a first password chooses their own before the home, without typing the old one again', (tester) async {
    final app = _App(_person());
    await app.open(tester);

    expect(find.text(_titleAr), findsOneWidget);
    expect(app.isHome, isFalse);
    expect(find.byType(TextFormField), findsNWidgets(2));
    await _type(tester, 'mine-now-9');
    await _press(tester, 'حفظ');

    expect(app.sent, [const PasswordChange(current: _typedAtSignIn, next: 'mine-now-9')]);
    expect(app.isHome, isTrue);
    expect(find.textContaining('كلمة المرور اتغيّرت'), findsOneWidget);
    expect(app.container.read(typedPasswordProvider), isNull, reason: 'the typed one is forgotten at once');
  });

  testWidgets('someone with a password of their own, or nobody signed in, goes straight on', (tester) async {
    final app = _App(_person(onFirstPassword: false));
    await app.open(tester);
    expect(app.isHome, isTrue);
    expect(app.container.read(typedPasswordProvider), isNull, reason: 'nothing needs what they typed any more');

    await _App(null).open(tester);
    expect(find.text('الرئيسية'), findsOneWidget);
  });
}

void _skipTests() {
  testWidgets('skipped once, that person is not asked again on this phone; another one is', (tester) async {
    final app = _App(_person());
    await app.open(tester);
    await _press(tester, 'تخطي');
    expect(app.isHome, isTrue);
    expect(app.container.read(typedPasswordProvider), isNull);

    app.person = _person(id: 'sara');
    await app.open(tester);
    expect(find.text(_titleAr), findsOneWidget);
    app.person = _person();
    await app.open(tester);
    expect(app.isHome, isTrue);
  });

  testWidgets('when skipping is switched off there is no way past it, also for who skipped before', (tester) async {
    final app = _App(_person());
    await app.open(tester);
    await _press(tester, 'تخطي');

    app.person = _person(canSkip: false);
    await app.open(tester, typed: null);

    expect(find.text(_titleAr), findsOneWidget);
    expect(find.text('تخطي'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_titleAr), findsOneWidget);
    expect(app.isHome, isFalse);
  });
}

void _typedTests() {
  testWidgets('an app opened again later asks for the current password too', (tester) async {
    final app = _App(_person(canSkip: false));
    await app.open(tester, typed: null);

    expect(find.byType(TextFormField), findsNWidgets(3));
    await tester.enterText(find.byType(TextFormField).first, _typedAtSignIn);
    await _type(tester, 'mine-now-9');
    await _press(tester, 'حفظ');

    expect(app.sent, [const PasswordChange(current: _typedAtSignIn, next: 'mine-now-9')]);
  });

  for (final (typed, again, said) in [
    ('short12', 'short12', '8 حروف أو أرقام على الأقل'),
    ('mine-now-9', 'mine-now-8', 'مش زي اللي فوق'),
    (_typedAtSignIn, _typedAtSignIn, 'اختار كلمة مرور غير الحالية'),
  ]) {
    testWidgets('"$said" is said before anything is sent', (tester) async {
      final app = _App(_person());
      await app.open(tester);

      await _type(tester, typed, again: again);
      await _press(tester, 'حفظ');

      expect(find.textContaining(said), findsOneWidget);
      expect(app.sent, isEmpty);
    });
  }
}

void _refusalTests() {
  testWidgets('no answer because the net dropped: it may be changed already, and saving again finds out', (tester) async {
    final app = _App(_person())..refusal = const ApiException(message: 'x', errorCode: ConnectionErrorText.networkCode);
    await app.open(tester);
    await _type(tester, 'mine-now-9');
    await _press(tester, 'حفظ');

    expect(find.textContaining('ممكن تكون كلمة المرور اتغيّرت فعلاً'), findsOneWidget);
    expect(find.text('تخطي'), findsNothing, reason: 'the first password may not open the app tomorrow');
  });

  for (final (code, said) in [
    ('User.PasswordIsTheSharedOne', 'بيبدأ بيها'),
    ('User.PasswordNotChanged', 'اختار كلمة مرور غير الحالية'),
    ('VALIDATION_ERROR', 'ضعيفة'),
  ]) {
    testWidgets('the server refuses the new one ($code): the person reads why in Arabic', (tester) async {
      final app = _App(_person())..refusal = ApiException(message: 'Refused.', statusCode: 400, errorCode: code);
      await app.open(tester);

      await _type(tester, 'mine-now-9');
      await _press(tester, 'حفظ');

      expect(find.textContaining(said), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
    });
  }
  _serverDownTests();

  // The desk gave them another one between the sign-in and this screen.
  testWidgets('when the password typed at sign-in no longer works, the current one is asked for', (tester) async {
    final app = _App(_person())
      ..refusal = const UnauthorizedException(message: 'x', code: ApiException.wrongPasswordCode);
    await app.open(tester);
    await _type(tester, 'mine-now-9');
    await _press(tester, 'حفظ');

    expect(find.byType(TextFormField), findsNWidgets(3));
    expect(find.textContaining('كلمة المرور الحالية مش صح'), findsOneWidget);
  });

  // "Ask reception" was said to the receptionist too.
  for (final (helper, said) in const [
    (PasswordHelper.reception, 'اطلب واحدة جديدة من الاستقبال'),
    (PasswordHelper.managerOrOwner, 'اطلب واحدة جديدة من المدير أو المالك'),
    (PasswordHelper.owner, 'اطلب واحدة جديدة من المالك'),
    (PasswordHelper.gym360, 'اطلب واحدة جديدة من فريق جيم 360'),
  ]) {
    testWidgets('who forgot the current one is told who can give another: ${helper.name}', (tester) async {
      final app = _App(_person(), helper: helper)
        ..refusal = const UnauthorizedException(message: 'x', code: ApiException.wrongPasswordCode);
      await app.open(tester);
      await _type(tester, 'mine-now-9');
      await _press(tester, 'حفظ');

      expect(find.textContaining(said), findsOneWidget);
    });
  }
}

void _serverDownTests() {
  testWidgets('the server is down: it says so, the same button tries again, and signing out is possible', (tester) async {
    final app = _App(_person(canSkip: false))
      ..refusal = const ApiException(message: 'x', statusCode: 503, errorCode: ConnectionErrorText.unavailableCode);
    await app.open(tester);
    await _type(tester, 'mine-now-9');
    await _press(tester, 'حفظ');
    expect(find.text(ConnectionErrorText.unavailable(isArabic: true)), findsOneWidget);

    app.refusal = null;
    await _press(tester, 'حفظ');
    expect(app.sent, hasLength(1));
    expect(app.isHome, isTrue);
  });

  testWidgets('signing out from it leaves nothing of the typed password', (tester) async {
    final app = _App(_person(canSkip: false));
    await app.open(tester);

    await _press(tester, 'تسجيل الخروج');

    expect(app.signedOut, isTrue);
    expect(app.container.read(typedPasswordProvider), isNull);
  });
}

void _largeTextTests() {
  for (final language in ['ar', 'en']) {
    testWidgets('large text on a small phone fits ($language)', (tester) async {
      final app = _App(_person(), language: language, textScale: 1.6);
      await app.open(tester);
      final save = language == 'ar' ? 'حفظ' : 'Save';

      await _press(tester, save);

      expect(tester.takeException(), isNull);
      expect(find.text(language == 'ar' ? _titleAr : 'Choose a new password'), findsOneWidget);
    });
  }
}
