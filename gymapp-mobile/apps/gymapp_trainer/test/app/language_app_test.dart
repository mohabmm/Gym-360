import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// Every page of the coach app in one language: no English on an Arabic phone and no Arabic on an
/// English one, with data, with nothing in it yet, and when nothing loads.
late TestApiClient t;

const _features = {
  FeatureFlagKeys.trainingWorkouts,
  FeatureFlagKeys.trainingPrograms,
  FeatureFlagKeys.schedulingBooking,
  FeatureFlagKeys.communicationChat,
  FeatureFlagKeys.communicationAnnouncements,
  FeatureFlagKeys.gymMemberRecords,
  FeatureFlagKeys.gymFinance,
  FeatureFlagKeys.ptCoachRatings,
};

const _pages = [
  AppRoutes.home,
  AppRoutes.clients,
  '/clients/client-1',
  '/clients/client-1/measurements',
  '/clients/client-1/onboarding',
  '/clients/client-1/notes',
  '/clients/client-1/assign-workout',
  AppRoutes.workouts,
  AppRoutes.workoutBuilder,
  '/workouts/builder/workout-1',
  AppRoutes.programBuilder,
  '/workouts/program-builder/prog-1',
  AppRoutes.exerciseManager,
  AppRoutes.schedule,
  AppRoutes.availability,
  AppRoutes.bookingRequests,
  AppRoutes.recurringSession,
  AppRoutes.leaveManagement,
  AppRoutes.more,
  AppRoutes.chatList,
  '/more/chat/conv-1',
  AppRoutes.notifications,
  AppRoutes.broadcast,
  AppRoutes.clientPackages,
  AppRoutes.earningsDashboard,
  AppRoutes.myRatings,
  AppRoutes.settings,
  AppRoutes.profile,
];

/// Everything written on the page, tooltips included.
Set<String> _written(WidgetTester tester) => {
      for (final text in tester.widgetList<RichText>(find.byType(RichText)))
        if (text.text.style?.fontFamily != 'MaterialIcons') text.text.toPlainText(includePlaceholders: false),
      for (final tip in tester.widgetList<Tooltip>(find.byType(Tooltip))) tip.message ?? '',
    };

/// What a person typed themselves, and the two hints that show how a name looks in the other language.
final _typed = RegExp(r'\S+@\S+|Chest Workout|تمرين الصدر');
final _foreign = {'ar': RegExp('[A-Za-z]{2,}'), 'en': RegExp('[\u0621-\u064A]')};

/// Goes through every page: what on it has [foreign] letters, though no person typed it.
Future<Set<String>> _foreignTexts(WidgetTester tester, CoachApp app, RegExp foreign) async {
  final wrong = <String>{};
  for (final page in _pages) {
    if (page != AppRoutes.home) await app.go(page);
    expect(tester.takeException(), isNull, reason: '$page fits the phone');
    final texts = _written(tester).where((text) => foreign.hasMatch(text.replaceAll(_typed, '')));
    wrong.addAll(texts.map((text) => '$page: $text'));
    if (page != AppRoutes.home) await app.back();
  }
  return wrong;
}

void main() {
  for (final language in ['ar', 'en']) {
    for (final MapEntry(key: state, value: serve) in _states.entries) {
      testWidgets('$language, $state', (tester) async {
        t = buildTestApiClient();
        await openPhoneStores(locale: language);
        serve(language);
        final app = await openCoachApp(tester, t, features: _features, phone: const Size(430, 3000));
        expect(await _foreignTexts(tester, app, _foreign[language]!), isEmpty);
      });
    }
  }
}

final _states = <String, void Function(String language)>{
  'with data in every page': _serveData,
  'with nothing in it yet': (language) {
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok(_coach(language)));
    for (final path in [ApiEndpoints.gymMembers(kGym), ApiEndpoints.sessionPackages, ApiEndpoints.myClientPackages]) {
      t.adapter.onGet(path, respond: (_) => t.adapter.ok(<Object>[]));
    }
    t.adapter
      ..onGet(ApiEndpoints.gymMemberById(kGym, kClientMember), respond: (_) => t.adapter.ok(_client(language)))
      ..onGet(ApiEndpoints.trainerPublicProfile(kTrainer),
          respond: (_) => t.adapter.ok({...Samples.trainerPublicProfile(), 'displayRating': 0, 'testimonials': <Object>[]}));
  },
  'when nothing loads': (language) {
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok(_coach(language)));
    for (final path in _paths) {
      t.adapter.onGet(path, respond: (_) => t.adapter.error(500));
    }
  },
};

final _paths = [
  ApiEndpoints.gymMembers(kGym),
  ApiEndpoints.gymMemberById(kGym, kClientMember),
  ApiEndpoints.gymMemberOnboarding(kGym, kClientMember),
  ApiEndpoints.gymMemberNotes(kGym, kClientMember),
  ApiEndpoints.sessionPackages,
  ApiEndpoints.myClientPackages,
  ApiEndpoints.sessions,
  ApiEndpoints.upcomingSessions,
  ApiEndpoints.sessionStats,
  ApiEndpoints.conversations,
  ApiEndpoints.notifications,
  ApiEndpoints.trainerPublicProfile(kTrainer),
];

Map<String, dynamic> _coach(String language) =>
    {...Samples.trainerUser(), if (language == 'ar') ...{'firstName': 'عمر', 'lastName': 'حسن'}};

Map<String, dynamic> _client(String language) =>
    {...Samples.clientUser(), if (language == 'ar') ...{'firstName': 'منى', 'lastName': 'علي'}};

/// A gym in full swing. Everything a person writes is in [language], so whatever is left in the other
/// one was written by the app.
void _serveData(String language) {
  final ar = language == 'ar';
  String say(String inArabic, String inEnglish) => ar ? inArabic : inEnglish;
  void answer(String path, Object? body) => t.adapter.onGet(path, respond: (_) => t.adapter.ok(body));

  final client = _client(language);
  final package = {...Samples.sessionPackage(), 'name': say('باقة 10', 'Ten'), 'memberName': say('منى علي', 'Mona Ali')};
  final workout = {...Samples.workoutInList(), 'name': 'Push Day', 'nameAr': 'يوم الدفع'};
  final now = DateTime.now();
  final sessions = [
    for (final (i, status) in ['Confirmed', 'InProgress', 'Completed', 'NoShow', 'Pending'].indexed)
      {...Samples.session(id: 's$i', status: status), 'scheduledAt': DateTime(now.year, now.month, now.day, 8 + i).toIso8601String()},
  ];
  final chat = Samples.conversation();
  (chat['participants'] as List)[1] = {'userId': kClientId, 'name': say('منى علي', 'Mona Ali'), 'photoUrl': null, 'role': 'Member'};
  final message = {...Samples.message(), 'content': say('شكرا يا كابتن', 'Thanks coach!')};
  final note = {'id': 'n1', 'content': say('ركبته بتوجعه', 'Bad knee'), 'createdAt': '2026-12-20T10:00:00'};

  answer(ApiEndpoints.profile, _coach(language));
  answer(ApiEndpoints.gymMembers(kGym), {'items': [client], 'totalCount': 1});
  answer(ApiEndpoints.gymMemberById(kGym, kClientMember), client);
  answer(ApiEndpoints.gymMemberNotes(kGym, kClientMember), [note]);
  answer(ApiEndpoints.gymMemberOnboarding(kGym, kClientMember), {
    'memberId': kClientId,
    'fitnessLevel': 'intermediate',
    'injuries': say('الركبة', 'Knee'),
    'medicalHistory': say('ربو', 'Asthma'),
    'medications': say('بخاخة', 'Inhaler'),
    'fitnessGoals': say('يخس', 'Lose fat'),
  });
  answer(ApiEndpoints.sessionPackages, [package]);
  answer(ApiEndpoints.myClientPackages, [package]);
  t.adapter.onGet(ApiEndpoints.sessions,
      respond: (r) => t.adapter.ok({
            'items': [for (final s in sessions) if (r.q('status') == null || s['status'] == 'Pending') s],
            'totalCount': 5,
          }));
  answer(ApiEndpoints.upcomingSessions, sessions);
  answer(ApiEndpoints.workouts, [workout]);
  answer(ApiEndpoints.workoutById(const WorkoutId('workout-1')), {...Samples.workout(), ...workout, 'description': ''});
  answer(ApiEndpoints.exercises, {
    'items': [Samples.exercise(), {...Samples.exercise(id: 'ex-2'), 'name': 'Plank', 'nameAr': 'بلانك'}],
    'totalPages': 1,
  });
  answer(ApiEndpoints.programById(const ProgramId('prog-1')),
      {...Samples.program(), 'name': say('قوة', 'Strength'), 'nameAr': say('قوة', ''), 'description': ''});
  answer(ApiEndpoints.trainerAvailability, Samples.availability());
  answer(ApiEndpoints.conversations, {'items': [{...chat, 'lastMessage': message}]});
  answer(ApiEndpoints.messages(const ConversationId('conv-1')), {'items': [message]});
  answer(ApiEndpoints.notifications, {
    'items': [
      {
        'id': 'n1',
        'userId': kTrainerId,
        'title': 'New rating',
        'titleAr': 'تقييم جديد',
        'body': 'Five stars',
        'bodyAr': 'خمس نجوم',
        'type': 'TrainerFeedback',
        'isRead': false,
        'createdAt': '2026-12-20T10:00:00',
      },
    ],
  });
  answer(ApiEndpoints.trainerPublicProfile(kTrainer), {
    ...Samples.trainerPublicProfile(),
    'testimonials': [{'id': 'tst-1', 'commentText': say('كابتن ممتاز', 'Great coach!'), 'isApproved': true}],
  });
  answer(ApiEndpoints.gymTestingMode(kGym), {'enabled': true});
}
