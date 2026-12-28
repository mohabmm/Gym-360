import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/first_login.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/add_trainer_screen.dart';

class _Call {
  final String path;
  final dynamic data;
  _Call(this.path, this.data);
}

/// Records POSTs; answers the create-trainer call with a user id and [initialPassword].
class _FakeApi implements ApiClient {
  final calls = <_Call>[];
  final String? initialPassword;

  /// What the gym's list answers when the new coach is put on it; null when it accepts.
  final ApiException? listAnswer;
  _FakeApi({this.initialPassword = 'coach-pass', this.listAnswer});

  @override
  Future<T> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic data) parser,
    dynamic cancelToken,
  }) async {
    calls.add(_Call(path, data));
    if (path == ApiEndpoints.gymTrainers(const GymId('g-1')) && listAnswer != null) throw listAnswer!;
    return parser(path == ApiEndpoints.identityStaffCreateTrainer
        ? {'userId': 'u-1', 'initialPassword': initialPassword}
        : null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Locale locale, [_FakeApi? server]) => ProviderScope(
      overrides: [
        if (server != null) apiClientProvider.overrideWithValue(server),
        currentGymIdProvider.overrideWithValue('g-1'),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const AddTrainerScreen(),
      ),
    );

void main() {
  test('creates the trainer account, then adds them to the gym', () async {
    final api = _FakeApi();
    final created = await createTrainerForGym(api,
        gymId: 'g-1',
        trainer: const NewTrainer(firstName: 'Omar', lastName: 'Ali', phone: '01012345678', email: 'omar@gym.eg'));

    expect(api.calls.map((c) => c.path), [
      ApiEndpoints.identityStaffCreateTrainer,
      ApiEndpoints.gymTrainers(const GymId('g-1')),
    ]);
    expect(api.calls.first.data, {
      'firstName': 'Omar',
      'lastName': 'Ali',
      'phone': '01012345678',
      'email': 'omar@gym.eg',
    });
    expect(api.calls.last.data, {'trainerId': 'u-1'});
    expect(created.userId, 'u-1');
    expect(created.initialPassword, 'coach-pass');
  });

  test('an existing trainer comes back without a password (theirs is unchanged)', () async {
    final created = await createTrainerForGym(_FakeApi(initialPassword: null),
        gymId: 'g-1', trainer: const NewTrainer(firstName: 'Omar', lastName: 'Ali', phone: '01012345678', email: 'omar@gym.eg'));

    expect(created.userId, 'u-1');
    expect(created.initialPassword, isNull);
  });

  testWidgets('empty form shows Arabic required errors and sends nothing', (tester) async {
    await tester.pumpWidget(_app(const Locale('ar')));
    expect(find.text('إضافة مدرب'), findsOneWidget);

    await tester.tap(find.text('إضافة المدرب'));
    await tester.pump();

    // Name, last name, phone and email (trainers sign in with their email).
    expect(find.text('مطلوب'), findsNWidgets(4));
  });

  testWidgets('short phone and bad email are rejected in English', (tester) async {
    await tester.pumpWidget(_app(const Locale('en')));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Omar');
    await tester.enterText(fields.at(1), 'Ali');
    await tester.enterText(fields.at(2), '0101');
    await tester.enterText(fields.at(3), 'not-an-email');

    await tester.tap(find.byType(AppButton));
    await tester.pump();

    expect(find.text('Phone number is too short'), findsOneWidget);
    expect(find.text('Invalid email address'), findsOneWidget);
  });

  testWidgets('the form says where the first password shows, and that the coach then chooses a new one', (tester) async {
    await tester.pumpWidget(_app(const Locale('ar')));
    expect(find.text('كلمة المرور اللي هيدخل بيها أول مرة هتظهر لك بعد الإضافة. التطبيق بعدها بيطلب منه يختار واحدة جديدة.'), findsOneWidget);
  });

  group('the login details of a new coach', _loginDetailsTests);
}

void _loginDetailsTests() {
  testWidgets('a new coach: their email and password, to copy or send now, and where to make another', (tester) async {
    await _add(tester, _FakeApi());

    expect(find.text('تمت إضافة المدرب'), findsOneWidget);
    expect(find.text('كلمة المرور: coach-pass'), findsOneWidget);
    expect(find.text('انسخها أو ابعتها دلوقتي. لو ضاعت، اعمل واحدة جديدة من صفحته.'), findsOneWidget);
    expect(find.byKey(const ValueKey('first-login-copy')), findsOneWidget);
    expect(find.byKey(const ValueKey('first-login-whatsapp')), findsOneWidget);
  });

  test("the coach's message opens the coach app, not the members' one", () {
    const coach = FirstLogin(name: 'Omar Ali', email: 'omar@gym.eg', phone: '01012345678', initialPassword: 'coach-pass', app: LoginApp.coach);

    final text = coach.whatsApp(true)!.queryParameters['text']!;

    expect(text, contains('https://mohabmm.github.io/Gym-360/trainer/'));
    expect(text, contains('تطبيق المدرب'));
    expect(text, contains('كلمة المرور: coach-pass'));
    expect(coach.copyText(true), startsWith('بيانات الدخول لتطبيق المدرب'));
  });

  // The account is made and its password can't be asked for again: a slip after it hid it for good.
  testWidgets('the gym list refuses the new coach: the desk still gets their password, then reads why', (tester) async {
    await _add(tester, _FakeApi(listAnswer: const ApiException(message: 'busy', statusCode: 409, errorCode: 'Gyms.ChangedMeanwhile.Conflict')));

    expect(find.text('كلمة المرور: coach-pass'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('first-login-done')));
    await _settle(tester);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a coach who is already in this gym: said so, with no login details', (tester) async {
    await _add(
      tester,
      _FakeApi(
        initialPassword: null,
        listAnswer: const ApiException(message: trainerAlreadyAddedMessage, statusCode: 400, errorCode: 'Gyms.TrainerAlreadyAdded'),
      ),
    );

    expect(find.byKey(const ValueKey('first-login-dialog')), findsNothing);
    expect(find.text('هذا المدرب مضاف بالفعل إلى الجيم.'), findsOneWidget);
  });
}

/// Adds Omar on the Arabic form.
Future<void> _add(WidgetTester tester, _FakeApi server) async {
  await tester.pumpWidget(_app(const Locale('ar'), server));
  final fields = find.byType(TextFormField);
  for (final (i, text) in ['Omar', 'Ali', '01012345678', 'omar@gym.eg'].indexed) {
    await tester.enterText(fields.at(i), text);
  }
  await tester.tap(find.byType(AppButton));
  await _settle(tester);
}

/// The button keeps its spinner while the login details are up: pumpAndSettle would never return.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}
