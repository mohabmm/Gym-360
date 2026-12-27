import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/home/presentation/providers/home_providers.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/next_session_card.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/trial_complete_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/upcoming_sessions_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../features/home/journey_fixtures.dart';
import 'member_fixtures.dart';
import 'phone_harness.dart';
import 'session_fixtures.dart';

/// A booked session on a day whose name and month are among the longest.
final _booked = loggedSession('next', DateTime(2030, 9, 25, 18, 30)).copyWith(status: 'Scheduled');

/// A place that ran off a small phone with large text, and a widget that shows it is there.
typedef _Place = ({Widget screen, Finder shown});

final _places = <String, _Place>{
  'the next session card': (
    screen: const Scaffold(body: SingleChildScrollView(child: NextSessionCard())),
    shown: find.byIcon(Icons.chat_bubble_outline),
  ),
  'a session on the schedule': (screen: const UpcomingSessionsScreen(), shown: find.byIcon(Icons.access_time)),
  'the locked forecast after the trial': (screen: const TrialCompleteScreen(), shown: _forecast),
};

final _forecast = find.byKey(const Key('trial_locked_forecast'));

/// What scrolls up and down: the schedule's tabs scroll sideways above it.
final _page = find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical);

/// A PT gym that also chats: the next session's card then has the chat button too.
final _withChat = FeatureFlags(
  values: {...FeatureFlags.ptDefaults().values, FeatureFlagKeys.communicationChat: true},
  preset: 'pt_module',
  origin: FeatureFlagsOrigin.server,
);

PhoneScene _scene(_Place place, {required double textScale, String locale = 'ar'}) => PhoneScene(
      place.screen,
      locale: Locale(locale),
      textScale: textScale,
      overrides: [
        ...ptMember(runningPackage),
        featureFlagServiceProvider.overrideWithValue(FakeFlags(_withChat)),
        mySessionsAllProvider.overrideWith((ref) async => const <SessionModel>[]),
        authProvider.overrideWith(SignedInMember.new),
        upcomingSessionsListProvider.overrideWith((ref) async => [_booked]),
        upcomingSessionsProvider.overrideWith((ref) async => [_booked]),
        gymSessionPolicyProvider.overrideWith((ref) async => throw StateError('not loaded in tests')),
        gymPackageTemplatesProvider.overrideWith((ref) async => const <SessionPackageTemplateModel>[]),
      ],
    );

void main() {
  for (final MapEntry(key: name, value: place) in _places.entries) {
    for (final textScale in [1.3, 1.6]) {
      for (final locale in ['ar', 'en']) {
        testWidgets('$name fits a 320 wide phone with text x$textScale ($locale)', (tester) async {
          await _scene(place, textScale: textScale, locale: locale).show(tester, Phone.smallIphone);
          await tester.scrollUntilVisible(place.shown, 100, scrollable: _page.first);

          expectFits(tester);
        });
      }
    }
  }

  group('at the normal text size nothing moved:', () {
    /// Wide enough for the test font, which is wider than a real one.
    const wide = Phone('wide', Size(700, 2000));

    testWidgets('the date of the next session stays beside the coach', (tester) async {
      await _scene(_places['the next session card']!, textScale: 1).show(tester, wide);

      final coach = tester.getRect(find.text('مع المدرب'));
      final date = tester.getRect(find.textContaining('2030'));
      expect(date.right, lessThan(coach.left), reason: 'Arabic: the date is on the far side');
      expect(date.top, lessThan(coach.bottom));
    });

    testWidgets('the time on the schedule stays 12 px after the date, on its line', (tester) async {
      await _scene(_places['a session on the schedule']!, textScale: 1).show(tester, wide);

      final clock = tester.getRect(find.byIcon(Icons.access_time));
      final date = tester.getRect(find.textContaining('25'));
      expect(date.left - clock.right, 12);
      expect(clock.center.dy, date.center.dy);
    });

    testWidgets('the locked forecast keeps its height', (tester) async {
      await _scene(_places['the locked forecast after the trial']!, textScale: 1).show(tester, wide);

      final picture = find.descendant(of: _forecast, matching: find.byType(ImageFiltered));
      expect(tester.getSize(picture).height, 110);
    });
  });
}
