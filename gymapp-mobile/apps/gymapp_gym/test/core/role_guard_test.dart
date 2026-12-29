import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/feature_flags.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/role_guard.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/exercises/presentation/providers/exercises_provider.dart';
import 'package:gymapp_gym/features/exercises/presentation/screens/exercise_library_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/pending_trainer_approval_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/trainer_list_screen.dart';

import '../helpers/phone.dart';
import '../integration/helpers/fake_secure_storage.dart';

/// Pages only the owner and a manager use: a front-desk account that typed the address got a
/// broken PT dashboard, the staff list, the Add Staff form and the coach sign-up approvals.
const _managerPages = [
  RoutePaths.ptDashboard,
  RoutePaths.staff,
  RoutePaths.addStaff,
  RoutePaths.permissionMatrix,
  RoutePaths.pendingTrainers,
  RoutePaths.createClass,
  RoutePaths.createAnnouncement,
  RoutePaths.customExercises,
  RoutePaths.revenueDashboard,
  RoutePaths.coachLeaderboard,
  '/gamification/ratings/t1',
  RoutePaths.moderateTestimonials,
  RoutePaths.moderateStories,
  RoutePaths.branding,
  RoutePaths.amenities,
  RoutePaths.seasonalHours,
  RoutePaths.gymSections,
  RoutePaths.sessionPolicies,
  RoutePaths.kioskPin,
  RoutePaths.testingMode,
];

/// The front desk's own work: these must keep opening for a receptionist.
const _deskPages = [
  RoutePaths.dashboard,
  RoutePaths.members,
  '/members/m1',
  '/members/m1/edit',
  RoutePaths.addMember,
  RoutePaths.trainers,
  '/trainers/t1',
  RoutePaths.addTrainer,
  RoutePaths.classes,
  RoutePaths.exercises,
  RoutePaths.kiosk,
  RoutePaths.manualCheckIn,
  RoutePaths.checkInLog,
  RoutePaths.recordPayment,
  RoutePaths.packageTemplates,
  RoutePaths.assignPackage,
  '${RoutePaths.assignPackage}?memberId=m1',
  RoutePaths.activePackages,
  RoutePaths.announcements,
  RoutePaths.gymProfile,
  RoutePaths.notificationSettings,
  RoutePaths.ptTrials,
  RoutePaths.ptReview,
  RoutePaths.ptInterests,
  RoutePaths.ptChallenge,
];

const _trainers = [
  UserModel(id: 't-1', email: 'omar@gym.eg', firstName: 'Omar', lastName: 'Ali', role: 'trainer', status: 'pending'),
];

/// Where the real router lands a signed-in [role] that typed [address].
Future<String> _landing(WidgetTester tester, String role, String address) async {
  final container = ProviderContainer(overrides: [
    featureFlagServiceProvider.overrideWithValue(DeskFlags({for (final key in staffRouteGuard.routeFlags.values) key: true})),
    authProvider.overrideWith(() => DeskAuth(role)),
    telemetryServiceProvider.overrideWithValue(
      TelemetryService(appName: 'test', baseUrl: 'https://telemetry.invalid', storage: FakeSecureStorage(), enabled: false),
    ),
  ]);
  addTearDown(container.dispose);
  await container.read(authProvider.future);
  await tester.pumpWidget(const SizedBox());

  final matches = await container.read(routerProvider).routeInformationParser.parseRouteInformationWithDependencies(
        RouteInformation(uri: Uri.parse(address), state: RouteInformationState<void>(type: NavigatingType.go)),
        tester.element(find.byType(SizedBox)),
      );
  return matches.uri.toString();
}

Future<void> _pumpAs(WidgetTester tester, String role, Widget screen) async {
  await tester.pumpWidget(const SizedBox());
  await pumpOnPhone(tester, screen, overrides: [
    authProvider.overrideWith(() => DeskAuth(role)),
    trainersProvider.overrideWith((ref) async => _trainers),
    pendingTrainersProvider.overrideWith((ref) async => _trainers),
    exercisesProvider.overrideWith((ref) async => const <ExerciseModel>[]),
  ]);
}

void main() {
  group('a typed address', () {
    for (final page in _managerPages) {
      test('$page is closed to the front desk and open to the owner and a manager', () {
        expect(roleRedirect(page, 'receptionist'), RoutePaths.dashboard);
        expect(roleRedirect(page, null), RoutePaths.dashboard, reason: 'no role read: the least access');
        for (final role in const ['owner', 'Owner', 'GymOwner', 'manager', 'Manager']) {
          expect(roleRedirect(page, role), isNull, reason: '$role keeps $page');
        }
      });
    }

    test('the front desk keeps every page of its own work', () {
      for (final page in _deskPages) {
        expect(roleRedirect(page, 'receptionist'), isNull, reason: page);
      }
    });

    test('the owner is never sent away from a page the app has', () {
      for (final page in [..._managerPages, ..._deskPages]) {
        expect(roleRedirect(page, 'owner'), isNull, reason: page);
      }
    });

    testWidgets('the router sends the front desk home and lets the owner in', (tester) async {
      for (final page in const [RoutePaths.ptDashboard, RoutePaths.staff, RoutePaths.addStaff]) {
        expect(await _landing(tester, 'receptionist', page), RoutePaths.dashboard, reason: page);
        expect(await _landing(tester, 'owner', page), page);
      }
      expect(await _landing(tester, 'receptionist', RoutePaths.addMember), RoutePaths.addMember);
    });
  });

  group('entries a role cannot use are not shown', () {
    final entries = <String, (Widget, Finder)>{
      'coach sign-up requests on the coaches list': (const TrainerListScreen(), find.text('مدرب سجّل بنفسه')),
      'approve / reject on a sign-up request': (const PendingTrainerApprovalScreen(), find.byIcon(Icons.check_circle)),
      'custom exercises in the exercise library': (const ExerciseLibraryScreen(), find.text('تمارين مخصصة')),
    };

    for (final entry in entries.entries) {
      testWidgets(entry.key, (tester) async {
        final (screen, action) = entry.value;

        await _pumpAs(tester, 'receptionist', screen);
        expect(action, findsNothing);

        for (final role in const ['manager', 'owner']) {
          await _pumpAs(tester, role, screen);
          expect(action, findsOneWidget, reason: role);
        }
      });
    }
  });
}
