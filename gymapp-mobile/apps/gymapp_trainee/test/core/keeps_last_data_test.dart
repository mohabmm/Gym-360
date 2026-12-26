import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/last_data.dart';
import 'package:gymapp_trainee/core/member_data.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/screens/membership_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/pt_sessions_screen.dart';

import '../exercise_progress_fixtures.dart';
import '../features/home/journey_fixtures.dart';
import '../phone/member_fixtures.dart';
import '../phone/phone_harness.dart';
import '../phone/session_fixtures.dart';

/// The server as the member's phone reaches it: it answers while there is signal and every
/// request fails once the signal is gone.
class _Server {
  bool signal = true;

  Future<T> _answer<T>(T value) async => signal ? value : throw const SocketException('no signal');

  late final List<Override> overrides = [
    authProvider.overrideWith(SignedInMember.new),
    ...ptMember(runningPackage),
    mySessionsAllProvider.overrideWith((ref) => _answer(fiveLoggedSessions())),
    activePackagesProvider.overrideWith((ref) => _answer([runningPackage])),
    allPackagesProvider.overrideWith((ref) => _answer([runningPackage, finishedPackage, finishedTrial])),
    myExerciseProgressProvider.overrideWith((ref) => _answer(trialBoard(paid: true))),
  ];
}

/// A screen fed by the reload and what it shows once its data has loaded.
class _Screen {
  final String name;
  final Widget screen;
  final String shownKey;

  const _Screen(this.name, this.screen, {required this.shownKey});

  Finder get shown => find.byKey(Key(shownKey));
}

const _mySessions = _Screen('My sessions', PtSessionsScreen(), shownKey: 'session_card_s1');
const _myPackages = _Screen('My packages', MembershipScreen(), shownKey: 'running_package_p1');

/// The "could not load, retry" block a screen shows in place of its data.
final _loadError = find.byType(AppErrorWidget);

/// Shows [screen] with its data loaded and brought into view.
Future<ProviderContainer> _open(WidgetTester tester, _Screen screen, _Server server) async {
  await PhoneScene(screen.screen, overrides: server.overrides).show(tester, Phone.iphone);
  await tester.scrollUntilVisible(screen.shown, 200, scrollable: find.byType(Scrollable).first);
  return ProviderScope.containerOf(tester.element(find.byType(screen.screen.runtimeType)));
}

void main() {
  for (final screen in const [_mySessions, _myPackages]) {
    testWidgets('${screen.name} keeps what it showed when coming back to the app finds no signal', (tester) async {
      final server = _Server();
      final container = await _open(tester, screen, server);

      server.signal = false;
      container.read(memberDataRefresherProvider).refresh();
      await tester.pumpAndSettle();

      expect(screen.shown, findsOneWidget, reason: 'the last data is still there, so it stays on screen');
      expect(_loadError, findsNothing);
    });

    testWidgets('${screen.name} shows the error once another member has used the app', (tester) async {
      final server = _Server();
      final container = await _open(tester, screen, server);

      // What is in memory may be the previous member's from here on.
      container.read(keepLastDataProvider.notifier).state = false;
      server.signal = false;
      container.read(memberDataRefresherProvider).refresh();
      await tester.pumpAndSettle();

      expect(_loadError, findsOneWidget);
      expect(screen.shown, findsNothing);
    });
  }

  testWidgets('pulling down with no signal keeps My sessions and says it could not refresh', (tester) async {
    final server = _Server();
    await _open(tester, _mySessions, server);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();

    server.signal = false;
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.text('معرفناش نحدّث دلوقتي. دي آخر بيانات اتحمّلت.'), findsOneWidget);
    expect(_loadError, findsNothing);
    expect(find.byKey(const Key('sessions_count'), skipOffstage: false), findsOneWidget);
  });
}
