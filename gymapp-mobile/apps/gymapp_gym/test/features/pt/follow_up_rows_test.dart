import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/not_converted_trials_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/package_interests_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/session_review_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../../helpers/desk_fixtures.dart';
import '../../helpers/phone.dart';

void main() {
  testWidgets('a package request says what the member wants with the right Arabic count', (tester) async {
    await pumpOnPhone(tester, const PackageInterestsScreen(), overrides: [
      pendingInterestsProvider.overrideWith((ref) async => [lead(requested: 3), lead(id: 'l2', requested: null)]),
    ], phone: const PhoneSetup(size: bigPhone, textScale: 1));

    expect(find.textContaining('عايز 3 حصص'), findsOneWidget);
    expect(find.textContaining('3 حصة'), findsNothing);
    expect(find.text('اتصال'), findsNWidgets(2));
    expect(find.text('واتساب'), findsNWidgets(2));
  });

  testWidgets('a finished trial says how long ago in proper Arabic, and flags a closed window', (tester) async {
    await pumpOnPhone(tester, const NotConvertedTrialsScreen(), overrides: [
      notConvertedTrialsProvider.overrideWith((ref) async => [finishedTrial(daysAgo: 16), finishedTrial(daysAgo: 3)]),
    ]);

    expect(find.textContaining('من 16 يوم'), findsOneWidget);
    expect(find.textContaining('من 3 أيام'), findsOneWidget);
    expect(find.text('أكثر من 14 يوم'), findsOneWidget);
  });

  testWidgets('a disputed session shows whose it is and with which coach', (tester) async {
    await pumpOnPhone(tester, const SessionReviewScreen(), overrides: [
      disputedSessionsProvider.overrideWith((ref) async => [disputedSession()]),
      memberDetailProvider.overrideWith((ref, id) async => shortMember),
      trainersProvider.overrideWith((ref) async => const [longCoach]),
    ]);

    expect(find.text('منى علي'), findsOneWidget);
    expect(find.textContaining('Abdelrahman Abdelaziz Elmansoury Elsharkawy'), findsOneWidget);
    expect(find.text('إلغاء الاحتساب'), findsOneWidget);
  });
}
