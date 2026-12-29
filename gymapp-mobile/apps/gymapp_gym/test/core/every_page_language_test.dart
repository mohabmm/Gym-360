import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';

/// Every page of the app with something on it, by its address.
const _pages = [
  RoutePaths.dashboard,
  RoutePaths.members,
  '/members/$kMemberId',
  '/members/$kMemberId/edit',
  RoutePaths.addMember,
  RoutePaths.trainers,
  RoutePaths.pendingTrainers,
  RoutePaths.addTrainer,
  '/trainers/$kCoachId',
  RoutePaths.classes,
  RoutePaths.createClass,
  '/classes/$kClassId',
  RoutePaths.exercises,
  RoutePaths.customExercises,
  RoutePaths.manualCheckIn,
  RoutePaths.checkInLog,
  RoutePaths.recordPayment,
  RoutePaths.packageTemplates,
  RoutePaths.assignPackage,
  '${RoutePaths.assignPackage}?memberId=$kMemberId',
  RoutePaths.activePackages,
  RoutePaths.revenueDashboard,
  RoutePaths.announcements,
  RoutePaths.createAnnouncement,
  RoutePaths.coachLeaderboard,
  '/gamification/ratings/$kCoachId',
  RoutePaths.moderateTestimonials,
  RoutePaths.moderateStories,
  RoutePaths.memberLeaderboard,
  RoutePaths.staff,
  RoutePaths.addStaff,
  RoutePaths.permissionMatrix,
  RoutePaths.gymProfile,
  RoutePaths.editGym,
  RoutePaths.branding,
  RoutePaths.amenities,
  RoutePaths.notificationSettings,
  RoutePaths.seasonalHours,
  RoutePaths.gymSections,
  RoutePaths.sessionPolicies,
  RoutePaths.kioskPin,
  RoutePaths.testingMode,
  RoutePaths.ptTrials,
  RoutePaths.ptReview,
  RoutePaths.ptDashboard,
  RoutePaths.ptInterests,
  RoutePaths.ptChallenge,
  RoutePaths.ptFinished,
  RoutePaths.notices,
];

/// What may stay in Latin letters on an Arabic page: addresses, codes and a password.
final _sameInBoth = RegExp(r'\S+@\S+|QR|PIN|JSON|https?://\S*|#[0-9A-F]{6}|[A-Za-z0-9]{10}$');

/// In the choice of language each one is called by its own name, for whoever cannot read the other.
const _languages = {'العربية', 'English'};
final _latin = RegExp('[A-Za-z]{2,}');
final _arabic = RegExp('[\u0600-\u06FF]{2,}');

/// Every text a person reads on the page on top, the hints of its buttons included.
Iterable<String> _readable(WidgetTester tester) => [
      for (final text in tester.widgetList<RichText>(find.byType(RichText))) text.text.toPlainText(),
      for (final hint in tester.widgetList<Tooltip>(find.byType(Tooltip))) hint.message ?? '',
    ];

void main() {
  useDeskPhone();

  for (final words in [GymWords.arabic, GymWords.english]) {
    final wrong = words == GymWords.arabic ? _latin : _arabic;
    testWidgets('every page is all in ${words == GymWords.arabic ? 'Arabic' : 'English'}, with nothing of the other language', (tester) async {
      final app = DeskApp(tester, role: 'owner', words: words);
      await app.start();
      final leaks = <String>[];
      for (final page in _pages) {
        await app.go(page);
        expect(app.address, page.split('?').first, reason: 'the owner may open $page');
        expect(find.byType(AppErrorWidget), findsNothing, reason: page);
        leaks.addAll([
          for (final text in _readable(tester))
            if (!_languages.contains(text) && wrong.hasMatch(text.replaceAll(_sameInBoth, ''))) '$page: $text',
        ]);
      }
      expect(leaks, isEmpty);
      await app.close();
    });
  }
}
