import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/feature_flags.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/core/push_routes.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainer/main.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'sample_payloads.dart';
import 'test_api_client.dart';

/// The notifications that reach the phone, sent by the test instead of Firebase.
class FakePush extends FCMService {
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  final _suspended = StreamController<bool>.broadcast();

  FakePush({required super.ref, required super.storage});

  void arrive(Map<String, dynamic> data) => _messages.add(data);

  /// The coach tapped a notification outside the app.
  void tapped(Map<String, dynamic> data) => _messages.add({...data, '_tapped': true});

  void gymSuspended(bool suspended) => _suspended.add(suspended);

  @override
  Stream<Map<String, dynamic>> get onMessage => _messages.stream;

  @override
  Stream<bool> get onGymSuspensionChanged => _suspended.stream;
}

/// The live chat connection, driven by the test instead of the server's hub.
class FakeChatHub extends ChatRealtime {
  final _received = StreamController<Map<String, dynamic>>.broadcast();
  final _read = StreamController<Map<String, dynamic>>.broadcast();

  /// The chats this phone listens to now.
  final Set<String> joined = {};

  void received(String chat) => _received.add({'conversationId': chat});
  void readByClient(String chat) => _read.add({'conversationId': chat});

  @override
  Stream<Map<String, dynamic>> get onMessageReceived => _received.stream;

  @override
  Stream<Map<String, dynamic>> get onMessagesRead => _read.stream;

  @override
  Future<void> joinConversation(String conversationId) async => joined.add(conversationId);

  @override
  Future<void> leaveConversation(String conversationId) async => joined.remove(conversationId);
}

/// The whole coach app as `main()` starts it, for a coach who is signed in on this phone: the real
/// router, screens and providers over a fake server. Only the phone's own parts are replaced (its
/// storage, Firebase and the live chat connection).
class CoachApp {
  final WidgetTester tester;
  final TestApiClient t;
  late FakePush push;
  final chat = FakeChatHub();

  CoachApp._(this.tester, this.t);

  ProviderContainer get container => ProviderScope.containerOf(tester.element(find.byType(GymAppTrainer)), listen: false);

  GoRouter get _router => container.read(routerProvider);

  /// The address of the screen on top.
  String get at => _router.routerDelegate.currentConfiguration.last.matchedLocation;

  /// Waits for what just happened outside the screen (a notification, a live message): the answers
  /// of the server come in before anything is drawn again.
  Future<void> settle() async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  /// Goes to [location] the way a tap on a tab or a menu item does.
  Future<void> go(String location) async {
    unawaited(_router.push(location));
    await tester.pumpAndSettle();
  }

  /// The gym's features are read again, as every few minutes and on coming back to the app.
  Future<void> readFeaturesAgain() async {
    unawaited(container.read(featureFlagsProvider.notifier).refresh());
    await settle();
  }

  Future<void> back() async {
    _router.pop();
    await tester.pumpAndSettle();
  }

  /// What was sent to the server with [method] to [path], in order.
  List<Map<String, dynamic>?> sent(String method, String path) => [for (final r in t.sent(method, path)) r.bodyAsMap];

  List<Override> get _overrides => [
        secureStorageProvider.overrideWithValue(t.storage),
        apiClientProvider.overrideWithValue(t.apiClient),
        netMonitorProvider.overrideWith((ref) => t.monitor),
        telemetryServiceProvider.overrideWithValue(
            TelemetryService(appName: 'test', baseUrl: 'https://telemetry.invalid', storage: t.storage, enabled: false)),
        featureFlagServiceProvider.overrideWith(createTrainerFeatureFlagService),
        fcmServiceProvider.overrideWith((ref) => push = FakePush(ref: ref, storage: t.storage)),
        chatRealtimeProvider.overrideWithValue(chat),
      ];

  static const _start = TrainerFeatureFlagsSync(child: TrainerPushTapRouter(child: GymAppTrainer()));
}

/// The phone's own small stores, kept in memory. Call it in `setUp`.
Future<void> openPhoneStores({String locale = 'en'}) async {
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  const names = [
    StorageKeys.settingsBox,
    StorageKeys.userBox,
    StorageKeys.gymBox,
    StorageKeys.planFeaturesBox,
    HiveFeatureFlagCache.boxName,
  ];
  for (final name in names) {
    await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
  }
  await Hive.box<dynamic>(StorageKeys.settingsBox).put(StorageKeys.locale, locale);
  addTearDown(Hive.close);
}

/// Opens the app on Home. The gym has the PT module's features plus [features]; what the test told
/// [t] to answer comes before the plain answers used here for everything else.
Future<CoachApp> openCoachApp(
  WidgetTester tester,
  TestApiClient t, {
  Set<String> features = const {},
  Size phone = const Size(430, 1600),
  bool still = true,
}) async {
  tester.view.physicalSize = phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _answerTheRest(t, {...FeatureFlagKeys.ptModuleDefaults, ...features});
  final app = CoachApp._(tester, t);
  await tester.pumpWidget(ProviderScope(overrides: app._overrides, child: CoachApp._start));
  // A page still loading never stands still.
  still ? await tester.pumpAndSettle() : await tester.pump(const Duration(milliseconds: 50));
  if (!still) await tester.pump(const Duration(seconds: 1));
  return app;
}

/// A quiet gym: one client, one running package, nothing booked and nothing unread.
void _answerTheRest(TestApiClient t, Set<String> features) {
  void answer(String path, Object? body) => t.adapter.onGet(path, respond: (_) => t.adapter.ok(body));
  answer(ApiEndpoints.profile, Samples.trainerUser());
  answer(ApiEndpoints.featureFlagsMe, {
    'flags': {for (final key in features) key: true},
    'preset': 'test',
  });
  answer(ApiEndpoints.gymMembers(kGym), {'items': [Samples.clientUser()], 'totalCount': 1});
  answer(ApiEndpoints.gymMemberById(kGym, kClientMember), Samples.clientUser());
  answer(ApiEndpoints.gymMemberOnboarding(kGym, kClientMember), null);
  answer(ApiEndpoints.gymMemberNotes(kGym, kClientMember), <Object>[]);
  answer(ApiEndpoints.sessionPackages, [Samples.sessionPackage()]);
  answer(ApiEndpoints.myClientPackages, [Samples.sessionPackage()]);
  answer(ApiEndpoints.sentTrialRecaps, <Object>[]);
  answer(ApiEndpoints.packageTemplates, <Object>[]);
  answer(ApiEndpoints.sessions, {'items': <Object>[], 'totalCount': 0});
  answer(ApiEndpoints.upcomingSessions, <Object>[]);
  answer(ApiEndpoints.sessionStats, {'completedCount': 0});
  answer(ApiEndpoints.conversations, {'items': <Object>[]});
  answer(ApiEndpoints.notificationsUnreadCount, {'unreadNotifications': 0});
  answer(ApiEndpoints.notifications, {'items': <Object>[]});
  answer(ApiEndpoints.trainerPublicProfile(kTrainer), Samples.trainerPublicProfile());
  answer(ApiEndpoints.gymTestingMode(kGym), {'enabled': false});
}
