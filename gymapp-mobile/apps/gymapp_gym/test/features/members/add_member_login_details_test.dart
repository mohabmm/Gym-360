import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/first_login.dart';
import 'package:gymapp_gym/features/members/presentation/screens/add_member_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

class _Call {
  final String path;
  final dynamic data;
  _Call(this.path, this.data);
}

/// Records POSTs; staff-create answers like the API (user id, first password, member number),
/// or 409 "phone exists" when [phoneTaken], which leads to lookup + link-existing.
class _FakeApi implements ApiClient {
  final calls = <_Call>[];
  final bool phoneTaken;

  /// The coach-and-sessions sale is saved but its answer never comes back.
  final bool assignAnswerLost;

  /// That sale reaches the member's packages only after the desk was told it failed.
  final bool savedLate;
  int _packageReads = 0;
  _FakeApi({this.phoneTaken = false, this.assignAnswerLost = false, this.savedLate = false});

  /// Missing from the two reads around the first try when saved late, there from the third.
  bool get _saleListed => _salesSent > 0 && (!savedLate || _packageReads > 2);

  int get _salesSent => calls.where((c) => c.path == ApiEndpoints.quickAssignPackage).length;

  @override
  Future<T> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic data) parser,
    dynamic cancelToken,
  }) async {
    calls.add(_Call(path, data));
    if (path == ApiEndpoints.identityStaffCreateUser) {
      if (phoneTaken) {
        throw const ApiException(message: 'Phone exists', statusCode: 409, errorCode: 'User.Phone.AlreadyExists');
      }
      return parser(<String, dynamic>{'userId': 'u-1', 'initialPassword': 'first-pass-77', 'memberNumber': '1042'});
    }
    if (path == ApiEndpoints.identityStaffLinkExisting) {
      return parser(<String, dynamic>{'userId': 'u-9', 'memberNumber': '0031', 'email': 'sara.old@mail.eg'});
    }
    if (path == ApiEndpoints.quickAssignPackage && assignAnswerLost) {
      throw const ApiException(message: 'too slow', statusCode: 408, errorCode: 'TIMEOUT');
    }
    return parser(null);
  }

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic data) parser,
    dynamic cancelToken,
  }) async {
    // The member's packages, read around the sale; anything else is the phone lookup.
    if (path == ApiEndpoints.sessionPackages) {
      _packageReads++;
      return parser([
        if (_saleListed) {'id': 'pkg-1'},
      ]);
    }
    return parser(<String, dynamic>{
      'userId': 'u-9',
      'firstName': 'Sara',
      'lastName': 'Adel',
      'email': 's***@mail.eg', // hidden until they are this gym's member
      'phone': '01099999999',
      'isAlreadyMemberOfThisGym': false,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Flags implements FeatureFlagService {
  final FeatureFlags flags;
  _Flags(this.flags);
  @override
  FeatureFlags get current => flags;
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => flags;
  @override
  Future<FeatureFlags> refresh() async => flags;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

class _Auth extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(id: 'desk-1', email: 'desk@gym.eg', firstName: 'Desk', lastName: 'One', role: 'Receptionist'),
        currentGymId: 'g-1',
      );
}

const _coach = UserModel(id: 't-1', email: 'c@gym.eg', firstName: 'Bassem', lastName: 'Coach', role: 'Trainer');

Future<_FakeApi> _pump(
  WidgetTester tester, {
  _FakeApi? server,
  String locale = 'ar',
}) async {
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = server ?? _FakeApi();
  final flags = FeatureFlags.ptDefaults();
  final router = GoRouter(initialLocation: '/add', routes: [
    GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('members list'))),
    GoRoute(path: '/add', builder: (_, __) => const AddMemberScreen()),
  ]);
  // Start on the list with the form pushed on top, as the app does.
  router.go('/');
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      authProvider.overrideWith(_Auth.new),
      trainersProvider.overrideWith((ref) async => const [_coach]),
      featureFlagServiceProvider.overrideWithValue(_Flags(_with(flags, FeatureFlagKeys.ptTrialSessions, true))),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
  router.push('/add');
  await tester.pumpAndSettle();
  return api;
}

FeatureFlags _with(FeatureFlags flags, String key, bool on) =>
    FeatureFlags(values: {...flags.values, key: on}, preset: flags.preset, origin: flags.origin);

Future<void> _fillAndSubmit(WidgetTester tester, {bool trial = false}) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Mona');
  await tester.enterText(fields.at(1), 'Ali');
  await tester.enterText(fields.at(2), '01012345678');
  await tester.enterText(fields.at(3), 'mona@mail.eg');
  await tester.tap(find.byKey(const ValueKey('assign-trainer')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Bassem Coach').last);
  await tester.pumpAndSettle();
  if (trial) {
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '2');
  await tester.tap(find.byType(AppButton));
  await _settle(tester);
}

Finder _inDialog(Finder what) =>
    find.descendant(of: find.byKey(const ValueKey('first-login-dialog')), matching: what);

/// The Add button keeps its spinner while a dialog is up, so pumpAndSettle would never return.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('a free trial picked in Add Member is sent as a trial', (tester) async {
    final api = await _pump(tester);

    await _fillAndSubmit(tester, trial: true);

    final assign = api.calls.firstWhere((c) => c.path == ApiEndpoints.quickAssignPackage);
    expect((assign.data as Map)['isTrial'], true);
    expect((assign.data as Map)['sessionCount'], 2);
  });

  testWidgets('sessions that were saved although the answer never came are not sold a second time', (tester) async {
    final api = await _pump(tester, server: _FakeApi(assignAnswerLost: true), locale: 'en');

    await _fillAndSubmit(tester);

    expect(find.text('Assign Trainer'), findsNothing, reason: 'the member has the sessions: no second assign dialog');
    expect(find.byKey(const ValueKey('first-login-dialog')), findsOneWidget);
    expect(api._salesSent, 1);
  });

  // The dialog after a failed first try did not know about that try, and sold a second time.
  testWidgets('sessions saved late are not sold again from the dialog that follows the failure', (tester) async {
    final api = await _pump(tester, server: _FakeApi(assignAnswerLost: true, savedLate: true), locale: 'en');
    await _fillAndSubmit(tester);
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget, reason: 'as far as the desk knows nothing was saved');

    await tester.tap(find.descendant(of: dialog, matching: find.byKey(const ValueKey('assign-trainer'))));
    await _settle(tester);
    await tester.tap(find.text('Bassem Coach').last);
    await _settle(tester);
    await tester.enterText(find.descendant(of: dialog, matching: find.byKey(const ValueKey('assign-sessions'))), '2');
    await tester.tap(find.byKey(const ValueKey('assign-confirm')));
    await _settle(tester);

    expect(api._salesSent, 1);
    expect(find.byKey(const ValueKey('first-login-dialog')), findsOneWidget);
  });

  group('the desk sees the member was added, with login details', () {
    testWidgets('new member: name, number, email and the password the API set; then back to the list', (tester) async {
      await _pump(tester);
      await _fillAndSubmit(tester);

      expect(find.byKey(const ValueKey('first-login-dialog')), findsOneWidget);
      expect(find.text('تمت إضافة العضو'), findsOneWidget);
      expect(find.text('Mona Ali'), findsOneWidget);
      expect(find.text('1042'), findsOneWidget);
      expect(_inDialog(find.text('mona@mail.eg')), findsOneWidget);
      expect(find.text('كلمة المرور: first-pass-77'), findsOneWidget);
      expect(_inDialog(find.text('انسخها أو ابعتها دلوقتي. لو ضاعت، اعمل واحدة جديدة من صفحته.')), findsOneWidget);
      expect(find.byKey(const ValueKey('first-login-copy')), findsOneWidget);
      expect(find.byKey(const ValueKey('first-login-whatsapp')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('first-login-done')));
      await tester.pumpAndSettle();
      expect(find.text('members list'), findsOneWidget);
    });

    testWidgets('an existing account linked to the gym keeps its old password', (tester) async {
      await _pump(tester, server: _FakeApi(phoneTaken: true), locale: 'en');
      await _fillAndSubmit(tester);
      await tester.tap(find.text('Add')); // confirm linking the existing member
      await _settle(tester);

      expect(find.text('Sara Adel'), findsOneWidget);
      expect(find.text('sara.old@mail.eg'), findsOneWidget, reason: 'their own login email, not the one typed');
      expect(find.text('0031'), findsOneWidget);
      expect(find.textContaining('old password still applies'), findsOneWidget);
      expect(find.textContaining('first-pass'), findsNothing);
      expect(find.textContaining('Copy it or send it now'), findsNothing);
      expect(find.textContaining('give them a new one from their page'), findsOneWidget);
    });
  });

  group('login details text', () {
    const login = FirstLogin(
        name: 'Mona Ali', email: 'mona@mail.eg', phone: '010 1234 5678', memberNumber: '1042', initialPassword: 'first-pass-77');

    // It is theirs alone now, so it goes to their own chat with the rest of what they need.
    test('WhatsApp opens the member chat with the app link, the login email and their password', () {
      final link = login.whatsApp(true)!;

      expect(link.host, 'wa.me');
      expect(link.path, '/201012345678');
      final text = link.queryParameters['text']!;
      expect(text, contains(LoginApp.member.link));
      expect(text, contains('mona@mail.eg'));
      expect(text, contains('أهلاً Mona'));
      expect(text, contains('كلمة المرور: first-pass-77'));
      expect(link.toString(), isNot(contains('+')), reason: 'WhatsApp shows a + literally');
    });

    test('no usable phone: no WhatsApp link', () {
      expect(const FirstLogin(name: 'A', email: 'a@b.c', phone: '').whatsApp(true), isNull);
    });

    test('when the API does not say the password, the gym-set one is named, not guessed', () {
      const unknown = FirstLogin(name: 'A', email: 'a@b.c', phone: '01012345678');
      expect(unknown.passwordText(true), 'كلمة المرور: اللي بيحددها الجيم');
    });

    testWidgets('Copy puts the link, email and password on the clipboard', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final opened = <Uri>[];
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFirstLoginDialog(context, login, launch: (link) async {
                opened.add(link);
                return true;
              }),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('first-login-copy')));
      await tester.pumpAndSettle();
      expect(copied, contains(LoginApp.member.link));
      expect(copied, contains('mona@mail.eg'));
      expect(copied, contains('first-pass-77'));
      expect(find.text('اتنسخت البيانات'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('first-login-whatsapp')));
      expect(opened.single.path, '/201012345678');
    });
  });
}
