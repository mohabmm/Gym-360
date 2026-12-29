import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/auth/presentation/screens/login_screen.dart';

import '../../helpers/desk_jobs.dart' show tapAndSettle;
import '../../helpers/desk_server.dart';

/// Signed out; remembers who the login screen let in.
class _Door extends AuthNotifier {
  AuthResponse? letIn;

  @override
  Future<AuthState> build() async => const AuthState(status: AuthStatus.unauthenticated);

  @override
  Future<void> login(AuthResponse response, {String? staffRole}) async => letIn = response;
}

Map<String, dynamic> _answer(String role, {String token = 'first', String? gymId = 'gym-1', List<Object>? gyms}) => {
      'accessToken': token,
      'refreshToken': 'r',
      'expiresAt': '2026-12-28T00:00:00Z',
      'user': {
        'id': 'u-1',
        'email': 'desk@gym.eg',
        'firstName': 'هبة',
        'lastName': 'سمير',
        'role': role,
        'gymId': gymId,
        if (gyms != null) 'ownedGyms': gyms,
      },
    };

class _LoginDesk {
  final DeskServer server = DeskServer();
  final _Door door = _Door();

  void answersLogin(Map<String, dynamic> body) => _answersPost(ApiEndpoints.login, body);
  void answersGym(Map<String, dynamic> body) => _answersPost(ApiEndpoints.selectGym, body);
  void _answersPost(String path, Map<String, dynamic> body) =>
      server.api.adapter.onPost(path, respond: (_) => server.api.adapter.ok(body));

  /// Opens the screen, types the email with a stray space, and signs in.
  Future<void> signIn(WidgetTester tester) async {
    server.more.addAll([
      authProvider.overrideWith(() => door),
      secureStorageProvider.overrideWithValue(server.api.storage),
    ]);
    await server.open(tester, const LoginScreen());
    await tester.enterText(find.byType(TextFormField).at(0), 'desk@gym.eg ');
    await tester.enterText(find.byType(TextFormField).at(1), 'Secret 1');
    // The button keeps its spinner while the home page opens, so pumpAndSettle would not end.
    await tapAndSettle(tester, find.byType(ElevatedButton).first);
  }
}

void main() {
  testWidgets('after too many wrong passwords the page says how long to wait (X-21)', (tester) async {
    final desk = _LoginDesk();
    desk.server.api.adapter.onPost(ApiEndpoints.login,
        respond: (_) => desk.server.api.adapter.error(429, code: 'User.TooManyTries', message: 'Too many wrong tries. Wait 2 minutes and try again.'));
    await desk.signIn(tester);

    expect(find.text('كلمة المرور اتكتبت غلط كذا مرة. استنى دقيقتين وجرّب تاني.'), findsOneWidget);
    expect(desk.door.letIn, isNull);
  });

  testWidgets('reception signs in with the email as typed, without a stray space', (tester) async {
    final desk = _LoginDesk()..answersLogin(_answer('staff'));
    await desk.signIn(tester);

    final sent = desk.server.api.onlyRequest.bodyAsMap!;
    expect((sent['email'], sent['password']), ('desk@gym.eg', 'Secret 1'));
    expect(desk.door.letIn?.user.id, 'u-1');
  });

  testWidgets('a member or a coach is not let into the staff app, and is told why', (tester) async {
    final desk = _LoginDesk()..answersLogin(_answer('trainee'));
    await desk.signIn(tester);

    expect(desk.door.letIn, isNull);
    expect(find.text('هذا الحساب ليس حساب موظف. يرجى استخدام التطبيق الخاص بدورك.'), findsOneWidget);
  });

  testWidgets('a wrong password says so in Arabic and the button works again', (tester) async {
    final desk = _LoginDesk();
    desk.server.api.adapter.onPost(
      ApiEndpoints.login,
      respond: (_) => desk.server.api.adapter.error(401, code: 'User.InvalidCredentials', message: 'The provided credentials are invalid.'),
    );
    await desk.signIn(tester);

    expect(find.text('البريد الإلكتروني أو كلمة المرور غير صحيحة.'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed, isNotNull);
  });

  testWidgets('an owner of one gym goes in with a login for that gym', (tester) async {
    final desk = _LoginDesk()
      ..answersLogin(_answer('owner', gymId: null, gyms: [{'gymId': 'gym-9', 'name': 'First Gym'}]))
      ..answersGym(_answer('owner', token: 'scoped', gymId: 'gym-9'));
    await desk.signIn(tester);

    expect(desk.server.api.requestWhere(path: ApiEndpoints.selectGym).bodyAsMap, {'gymId': 'gym-9'});
    expect(desk.door.letIn?.accessToken, 'scoped');
  });

  testWidgets('an owner of two gyms picks one; closing the question signs nobody in', (tester) async {
    final desk = _LoginDesk()
      ..answersLogin(_answer('owner', gymId: null, gyms: [{'gymId': 'gym-8', 'name': 'المعادي'}, {'gymId': 'gym-9', 'name': 'التجمع'}]))
      ..answersGym(_answer('owner', token: 'scoped'));
    await desk.signIn(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('التجمع'), findsNothing);
    expect(desk.door.letIn, isNull);
    expect(desk.server.writes, ['POST ${ApiEndpoints.login}']);

    // The button keeps its spinner while the home page opens, so pumpAndSettle would not end.
    await tapAndSettle(tester, find.byType(ElevatedButton).first);
    await tapAndSettle(tester, find.text('التجمع'));
    expect(desk.server.api.requestWhere(path: ApiEndpoints.selectGym).bodyAsMap, {'gymId': 'gym-9'});
    expect(desk.door.letIn?.accessToken, 'scoped');
  });
}
