import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/close_screen.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/screens/edit_member_screen.dart';

import '../integration/helpers/test_api_client.dart';

const _mona = UserModel(id: 'member-1', email: 'mona@gym.eg', firstName: 'Mona', lastName: 'Ali', phone: '01001234567', role: 'trainee');

/// A two-page app: a list that opens the form and shows what it handed back, and the form
/// with one button that closes it.
GoRouter _listAndForm({required String startAt}) => GoRouter(
      initialLocation: startAt,
      routes: [
        GoRoute(path: '/list', builder: (_, __) => const _List()),
        GoRoute(
          path: '/list/form',
          builder: (context, __) => Scaffold(
            body: TextButton(
              onPressed: () => closeScreen(context, fallback: '/list', result: 'saved'),
              child: const Text('save'),
            ),
          ),
        ),
      ],
    );

class _List extends StatefulWidget {
  const _List();

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  String _handedBack = 'nothing';

  Future<void> _open() async {
    final result = await context.push<String>('/list/form');
    setState(() => _handedBack = '$result');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TextButton(onPressed: _open, child: Text('the list, got $_handedBack')),
      );
}

Future<void> _pumpApp(WidgetTester tester, GoRouter router, {List<Override> overrides = const []}) async {
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a form opened from its list closes back to it and hands its result over', (tester) async {
    await _pumpApp(tester, _listAndForm(startAt: '/list'));
    await tester.tap(find.text('the list, got nothing'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();

    expect(find.text('the list, got saved'), findsOneWidget);
  });

  testWidgets('a form opened by its own address has nothing underneath: it goes to its list', (tester) async {
    await _pumpApp(tester, _listAndForm(startAt: '/list/form'));

    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('the list, got nothing'), findsOneWidget);
  });

  testWidgets('Edit Member opened by its own address saves and lands on the member profile', (tester) async {
    final t = buildTestApiClient();
    t.adapter.onPut(ApiEndpoints.gymMemberById(kGym, const MemberId('member-1')), respond: (_) => t.adapter.noContent());
    final router = GoRouter(
      initialLocation: '/members/member-1/edit',
      routes: [
        GoRoute(path: RoutePaths.memberDetail, builder: (_, __) => const Scaffold(body: Text('member profile'))),
        GoRoute(path: RoutePaths.editMember, builder: (_, state) => EditMemberScreen(memberId: state.pathParameters['id']!)),
      ],
    );
    await _pumpApp(tester, router, overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      currentGymIdProvider.overrideWithValue(kGymId),
      memberDetailProvider.overrideWith((ref, id) async => _mona),
      membersProvider.overrideWith((ref) async => throw UnimplementedError()),
    ]);

    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(t.requestWhere(method: 'PUT').bodyAsMap, containsPair('name', 'Mona Ali'));
    expect(find.text('member profile'), findsOneWidget);
  });
}
