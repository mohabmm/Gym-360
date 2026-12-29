import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/settings/data/my_client_page.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/profile_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';
import 'package:image_picker/image_picker.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/mock_http_adapter.dart';
import '../../integration/helpers/sample_payloads.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

typedef _Open = Future<void> Function(WidgetTester tester, ProviderContainer container, Widget page);

Future<TestApiClient> _open(WidgetTester tester, Widget page, {_Open show = pumpCoachPage, void Function(TestApiClient)? onServer}) async {
  final t = buildTestApiClient();
  onServer?.call(t);
  t.adapter
    ..onGet(ApiEndpoints.notificationPreferences, respond: (_) => t.adapter.ok({'preferences': <Object>[]}))
    ..onPut(ApiEndpoints.notificationPreferences, respond: (_) => t.adapter.noContent());
  final container = (await tester.runAsync(() => signedInCoach(t, overrides: [
        testModeProvider.overrideWith((ref) => false),
        themeModeProvider.overrideWith((ref) => ThemeMode.light),
        isFeatureEnabledProvider.overrideWith((ref, flag) => true),
        profilePhotoPickerProvider.overrideWithValue(() async => XFile.fromData(Uint8List(4), name: 'me.jpg')),
      ])))!;
  addTearDown(container.dispose);
  await show(tester, container, page);
  return t;
}

void main() {
  // Settings had switches of its own that were saved on the phone, where nothing read them.
  testWidgets('both notification switches in Settings are saved on the server', (tester) async {
    final t = await _open(tester, const SettingsScreen());

    for (final title in const ['Booking Notifications', 'Message Notifications']) {
      final tile = find.ancestor(of: find.text(title), matching: find.byType(ListTile));
      await tapAndSettle(tester, find.descendant(of: tile, matching: find.byType(Switch)));
    }

    final saved = [
      for (final put in t.adapter.recorded.where((r) => r.method == 'PUT'))
        for (final type in put.bodyAsMap!['preferences'] as List) ((type as Map)['notificationType'], type['pushEnabled']),
    ];
    expect(saved, [('SessionReminder', false), ('Message', false)]);
  });

  group('leaving the profile page', () {
    const question = 'Leave without saving?';

    Future<TestApiClient> openProfile(WidgetTester tester) async {
      final t = await _open(tester, const ProfileScreen(), show: openCoachPage);
      t.adapter.onPut(ApiEndpoints.profile, respond: (_) => t.adapter.noContent());
      return t;
    }

    Future<void> back(WidgetTester tester) => tapAndSettle(tester, find.byType(BackButton));

    testWidgets('with a changed name it asks first', (tester) async {
      await openProfile(tester);
      await fillFields(tester, {'First Name': 'Karim'});
      await tester.pump();
      await back(tester);
      expect(find.text(question), findsOneWidget);

      await tapAndSettle(tester, find.text('Leave'));
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('with nothing changed, or after saving, it just leaves', (tester) async {
      await openProfile(tester);
      await fillFields(tester, {'First Name': 'Karim'});
      await tapAndSettle(tester, find.text('Save'));
      await back(tester);
      expect(find.text(question), findsNothing);
      expect(find.text('open'), findsOneWidget);

      await tapAndSettle(tester, find.text('open'));
      await back(tester);
      expect(find.text(question), findsNothing);
    });
  });

  group("the page the coach's clients open", _clientPageTests);
}

/// The coach's page as the server has it, and what the coach sends to it.
void _pageOnServer(TestApiClient t, Map<String, Object?> page) => t.adapter
  ..onGet(_page, respond: (_) => t.adapter.ok({'trainerId': kTrainerId, 'firstName': 'Omar', 'lastName': 'Hassan', ...page}))
  ..onPut(ApiEndpoints.myTrainerPage(const GymId(kGymId)), respond: (_) => t.adapter.ok(null))
  ..onPut(ApiEndpoints.profile, respond: (_) => t.adapter.noContent())
  ..onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok({...Samples.trainerUser(), 'photoUrl': '/api/v1/identity/photos/a/b.jpg'}))
  ..onPost(ApiEndpoints.profilePhoto, respond: (_) => t.adapter.ok({'photoUrl': '/api/v1/identity/photos/a/b.jpg'}));

final _page = ApiEndpoints.gymTrainer(const GymId(kGymId), const TrainerId(kTrainerId));

Iterable<RecordedRequest> _writtenTo(TestApiClient t) =>
    t.adapter.recorded.where((r) => r.path == ApiEndpoints.myTrainerPage(const GymId(kGymId)));

void _clientPageTests() {
  testWidgets('with new words not saved yet, leaving asks first', (tester) async {
    await _open(tester, const ProfileScreen(), show: openCoachPage, onServer: (t) => _pageOnServer(t, {'bio': 'Old words'}));
    await fillFields(tester, {'About you': 'Ten years with beginners'});
    await tester.pump();
    await tapAndSettle(tester, find.byType(BackButton));
    expect(find.text('Leave without saving?'), findsOneWidget);
  });

  testWidgets('takes a word about the coach and their specialities', (tester) async {
    final t = await _open(tester, const ProfileScreen(), onServer: (t) => _pageOnServer(t, {'bio': 'Old words', 'specializations': ['Rehab']}));
    expect(find.text('Old words'), findsOneWidget);

    await fillFields(tester, {'About you': 'Ten years with beginners', 'Your specialities': 'Fat loss, Rehab'});
    await tapAndSettle(tester, find.text('Save Changes'));

    expect(_writtenTo(t).single.bodyAsMap, {
      'bio': 'Ten years with beginners',
      'specializations': ['Fat loss', 'Rehab'],
    });
  });

  testWidgets('that could not be read is not wiped by saving a new phone number', (tester) async {
    final t = await _open(tester, const ProfileScreen(), onServer: (t) {
      t.adapter.onGet(_page, respond: (_) => t.adapter.error(500));
      _pageOnServer(t, const {});
    });

    await tapAndSettle(tester, find.text('Save Changes'));

    expect(_writtenTo(t), isEmpty);
    expect(find.text('About you'), findsNothing);
  });

  testWidgets('takes a picture from the gallery, shown at once', (tester) async {
    final t = await _open(tester, const ProfileScreen(), onServer: (t) => _pageOnServer(t, const {}));

    await tapAndSettle(tester, find.text('Add your photo'));

    expect(t.adapter.recorded.where((r) => r.path == ApiEndpoints.profilePhoto), hasLength(1));
    expect(tester.widget<AvatarWidget>(find.byType(AvatarWidget)).imageUrl, '/api/v1/identity/photos/a/b.jpg');
    expect(find.text('Change photo'), findsOneWidget);
  });
}
