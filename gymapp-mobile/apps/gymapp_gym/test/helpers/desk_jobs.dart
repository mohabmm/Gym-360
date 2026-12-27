import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/classes/presentation/providers/classes_provider.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/current_coach.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../integration/helpers/test_api_client.dart';
import 'desk_fixtures.dart';
import 'phone.dart';

/// One thing the desk saves: the page it is done on, the page that page belongs under, and
/// the taps that save it.
class DeskJob {
  final String path;
  final String parent;
  final Widget screen;
  final Future<void> Function(WidgetTester tester) save;

  const DeskJob({required this.path, required this.parent, required this.screen, required this.save});
}

/// The signed-in owner, with the user id some requests carry.
class _Owner extends AuthNotifier {
  @override
  Future<AuthState> build() async => const AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(id: kDeskId, email: 'owner@gym.eg', firstName: 'Desk', lastName: 'Owner', role: 'owner'),
        currentGymId: kGymId,
        staffRole: 'owner',
      );
}

/// The app opened on one page of a [DeskJob], against a server that accepts every write.
/// The home page is underneath (or not, when the page was opened by its own address) and
/// shows a number that must be read again once the job is saved.
class JobDesk {
  JobDesk(this._tester);

  final WidgetTester _tester;
  final TestApiClient server = buildTestApiClient();
  late final GoRouter router;

  /// How many writes the server had accepted at each read of the home number.
  final List<int> homeReads = [];

  int get writes => server.adapter.recorded.where((r) => r.method != 'GET').length;

  String get address => router.routerDelegate.currentConfiguration.uri.toString();

  /// Opens the job's page by its own address: there is no page underneath.
  Future<void> openByAddress(DeskJob job) => _start(job, job.path);

  /// Opens the job's page from the home page, as a button there does.
  Future<void> openFromHome(DeskJob job) async {
    await _start(job, RoutePaths.dashboard);
    router.push(job.path);
    await settle(_tester);
  }

  Future<void> _start(DeskJob job, String at) async {
    _acceptEveryWrite();
    _tester.view.physicalSize = const Size(1200, 3000);
    _tester.view.devicePixelRatio = 1;
    addTearDown(_tester.view.reset);
    router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(path: RoutePaths.dashboard, builder: (_, __) => const _Home()),
        GoRoute(path: job.path, builder: (_, __) => job.screen),
      ],
      errorBuilder: (_, state) => Scaffold(body: Text('opened ${state.uri}')),
    );
    addTearDown(router.dispose);
    await _tester.pumpWidget(ProviderScope(
      overrides: _overrides,
      child: MaterialApp.router(
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
        // The real app knows who is signed in before any page opens.
        builder: (_, page) => Consumer(
          builder: (_, ref, __) {
            ref.watch(authProvider);
            return page!;
          },
        ),
      ),
    ));
    await settle(_tester);
  }

  void _acceptEveryWrite() {
    final adapter = server.adapter;
    final member = MemberId(longMember.id);
    const created = {'userId': 'new-user', 'memberNumber': '1042'};
    for (final path in [
      ApiEndpoints.payments,
      ApiEndpoints.quickAssignPackage,
      ApiEndpoints.gymTrainers(kGym),
      ApiEndpoints.gymClasses(kGym),
      ApiEndpoints.gymAnnouncements(kGym),
      ApiEndpoints.gymStaffCreate(kGym),
      ApiEndpoints.gymMemberFreeze(kGym, member),
    ]) {
      adapter.onPost(path, respond: (_) => adapter.noContent());
    }
    for (final path in [ApiEndpoints.identityStaffCreateUser, ApiEndpoints.identityStaffCreateTrainer]) {
      adapter.onPost(path, respond: (_) => adapter.created(created));
    }
    adapter.onPut(ApiEndpoints.gymMemberById(kGym, member), respond: (_) => adapter.noContent());
    adapter.onDelete(ApiEndpoints.gymMemberById(kGym, member), respond: (_) => adapter.noContent());
    adapter.onDelete(ApiEndpoints.gymClassById(kGym, const ClassId('class-1')), respond: (_) => adapter.noContent());
    // What a member has and has paid, read around every sale and payment.
    adapter.onGet(ApiEndpoints.sessionPackages, respond: (_) => adapter.ok(const <Object>[]));
    adapter.onGet(ApiEndpoints.billingMemberPayments(MemberId(shortMember.id)), respond: (_) => adapter.ok(const <Object>[]));
  }

  List<Override> get _overrides => [
        apiClientProvider.overrideWithValue(server.apiClient),
        currentGymIdProvider.overrideWithValue(kGymId),
        authProvider.overrideWith(_Owner.new),
        featureFlagServiceProvider.overrideWithValue(const DeskFlags({FeatureFlagKeys.gymMemberships: true})),
        memberDetailProvider.overrideWith((ref, id) async => longMember),
        memberSearchProvider.overrideWith((ref, query) async => const [shortMember]),
        memberCurrentCoachProvider.overrideWith((ref, id) async => null),
        trainersProvider.overrideWith((ref) async => const [longCoach]),
        classDetailProvider.overrideWith((ref, id) async => const GymClassModel(id: 'class-1', gymId: kGymId, name: 'Yoga')),
        classAttendanceProvider.overrideWith((ref, id) async => const <UserModel>[]),
        activePackagesProvider.overrideWith((ref) async {
          homeReads.add(writes);
          return const <SessionPackageModel>[];
        }),
      ];
}

/// The home page: it shows one of the desk's numbers.
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(activePackagesProvider);
    return const Scaffold(body: Text('desk home'));
  }
}

/// A form keeps its spinner while a "saved" dialog is up, so pumpAndSettle would never return.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Taps [target] and waits for what it opens or closes.
Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await settle(tester);
}

/// Types [texts] into the form's fields, in order.
Future<void> fillForm(WidgetTester tester, List<String> texts) async {
  for (final (i, text) in texts.indexed) {
    await tester.enterText(find.byType(TextFormField).at(i), text);
  }
}
