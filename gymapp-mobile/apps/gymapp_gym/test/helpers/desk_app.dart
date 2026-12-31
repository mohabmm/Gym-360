import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/feature_flags.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/main.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../../../packages/gymapp_core/test/support/test_net.dart';
import '../integration/helpers/test_api_client.dart';
import 'desk_jobs.dart' show settle;
import 'desk_server.dart';
import 'gym_answers.dart';
import 'held_answers.dart';
import 'memory_boxes.dart';

/// Every feature the desk app has a page or a button for.
const everyDeskFeature = {
  FeatureFlagKeys.ptPackages,
  FeatureFlagKeys.ptAutoExpiry,
  FeatureFlagKeys.ptTrialSessions,
  FeatureFlagKeys.ptTrialEndAlerts,
  FeatureFlagKeys.ptPackageInterest,
  FeatureFlagKeys.ptDualSessionLogging,
  FeatureFlagKeys.ptDeskCorrections,
  FeatureFlagKeys.ptOwnerDashboard,
  FeatureFlagKeys.ptTrainingPlan,
  FeatureFlagKeys.memFirstMonthChallenge,
  FeatureFlagKeys.ptCoachRatings,
  FeatureFlagKeys.ptPackageScan,
  FeatureFlagKeys.ptSuccessStories,
  FeatureFlagKeys.gymAttendance,
  FeatureFlagKeys.gymFinance,
  FeatureFlagKeys.gymMemberships,
  FeatureFlagKeys.gymBranding,
  FeatureFlagKeys.classes,
  FeatureFlagKeys.schedulingBooking,
  FeatureFlagKeys.trainingWorkouts,
  FeatureFlagKeys.communicationAnnouncements,
  FeatureFlagKeys.coachLeaderboard,
  FeatureFlagKeys.coachTestimonials,
  FeatureFlagKeys.gamificationMemberLeaderboard,
  FeatureFlagKeys.staffCustomPermissions,
};

/// The phone's push messages, sent by the test instead of Firebase.
class TestPushes extends FCMService {
  TestPushes({required super.ref, required super.storage});

  final _suspensions = StreamController<bool>.broadcast();
  final _configs = StreamController<void>.broadcast();
  final _notices = StreamController<Map<String, dynamic>>.broadcast();
  final joined = <String>{};
  Map<String, dynamic>? _tapped;

  /// A notice reaches the phone while the app is open.
  void arrive(Map<String, dynamic> data) => _notices.add(data);

  /// The person taps a notice of the phone.
  void tapNotice(Map<String, dynamic> data) {
    _tapped = {...data, '_tapped': true};
    _notices.add(_tapped!);
  }

  void suspend(bool suspended) => _suspensions.add(suspended);
  void planChanged() => _configs.add(null);

  @override
  Stream<Map<String, dynamic>> get onMessage => _notices.stream;
  @override
  Map<String, dynamic>? takePendingTap() {
    final tapped = _tapped;
    _tapped = null;
    return tapped;
  }

  @override
  Stream<bool> get onGymSuspensionChanged => _suspensions.stream;
  @override
  Stream<void> get onConfigRefresh => _configs.stream;
  @override
  Future<void> subscribeToGym(String gymId) async => joined.add(gymId);
  @override
  Future<void> initialize() async {}
}

/// Opens the phone's boxes in memory for each test of the file: the app keeps the profile,
/// the gym, the plan, the flags and the language in them.
void useDeskPhone() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });
  useMemoryBoxes(const [
    StorageKeys.userBox,
    StorageKeys.gymBox,
    StorageKeys.planFeaturesBox,
    HiveFeatureFlagCache.boxName,
    StorageKeys.settingsBox,
    StorageKeys.offlineQueueBox,
  ]);
}

/// The whole desk app as main() starts it (its router, sign-in, flags and plan), on a fake
/// server. Only the network, the secure storage and Firebase are replaced.
class DeskApp {
  DeskApp(this._tester, {this.role = 'receptionist', this.words = GymWords.arabic, this.features = everyDeskFeature});

  final WidgetTester _tester;
  final String role;
  final GymWords words;
  Set<String> features;
  final DeskServer server = DeskServer();

  /// The phone's network: whole until a test cuts it.
  final TestNet net = TestNet();
  late TestPushes pushes;

  /// False opens the app with nobody signed in.
  bool signedIn = true;

  /// What stands in for the phone itself: its camera, its text reader.
  final List<Override> phoneParts = [];

  bool get _arabic => words == GymWords.arabic;

  ProviderContainer get state => ProviderScope.containerOf(_tester.element(find.byType(GymAppGymStaff)));
  GoRouter get _router => state.read(routerProvider);

  /// The address of the page on top.
  String get address => _router.routerDelegate.currentConfiguration.last.matchedLocation;

  /// Starts the app and goes to [page].
  Future<void> open([String page = RoutePaths.dashboard]) async {
    await start();
    if (page != RoutePaths.dashboard) await go(page);
  }

  /// Goes to [page] by its address, with no page underneath.
  Future<void> go(String page) async {
    _router.go(page);
    await settle(_tester);
  }

  /// Opens [page] on top of the one on screen, as a button does.
  Future<void> push(String page) async {
    unawaited(_router.push(page));
    await settle(_tester);
  }

  Future<void> start() async {
    await _prepare();
    await _tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        secureStorageProvider.overrideWithValue(server.api.storage),
        netWorldProvider.overrideWithValue(net),
        telemetryServiceProvider.overrideWithValue(TelemetryService(
          appName: 'test',
          baseUrl: 'https://telemetry.invalid',
          storage: server.api.storage,
          enabled: false,
        )),
        fcmServiceProvider.overrideWith((ref) => pushes = TestPushes(ref: ref, storage: server.api.storage)),
        planFeaturesProvider.overrideWith((ref) => ref.watch(gymPlanFeaturesProvider.future)),
        featureFlagServiceProvider.overrideWith(createStaffFeatureFlagService),
        ...phoneParts,
      ],
      child: _OnFakeNetwork(
        network: ThroughNet(net, server.api.adapter),
        child: const StaffFeatureFlagsSync(child: GymAppGymStaff()),
      ),
    ));
    await settle(_tester);
  }

  Future<void> _prepare() async {
    _tester.view.physicalSize = const Size(900, 3400);
    _tester.view.devicePixelRatio = 1;
    addTearDown(_tester.view.reset);
    await Hive.box<dynamic>(StorageKeys.settingsBox).put(StorageKeys.locale, _arabic ? 'ar' : 'en');
    final storage = server.api.storage;
    if (signedIn) {
      await storage.saveUserRole(role);
    } else {
      await storage.clearAll();
    }
    _answers();
  }

  void _answers() {
    final api = server.api.adapter;
    api.onGet(ApiEndpoints.featureFlagsMe, respond: (_) => api.ok({
          'preset': 'business',
          'flags': {for (final feature in features) feature: true},
        }));
    server
      ..answersGet(ApiEndpoints.profile, {
        'id': kDeskId,
        'email': 'desk@gym.eg',
        'firstName': words.coach,
        'lastName': words.coachLast,
        'role': role == 'owner' ? 'GymOwner' : 'GymStaff',
        'gymId': kGymId,
      })
      ..answersGet(ApiEndpoints.planFeatures, planJson());
    gymAnswers(server, words);
  }

  Future<void> tap(Finder target) async {
    await _tester.ensureVisible(target);
    await _tester.tap(target);
    await settle(_tester);
  }

  /// Keeps the answers to [method] requests on their way until the returned handle is released.
  HeldAnswers hold([String method = 'POST']) {
    final held = HeldAnswers(server.api.adapter, method);
    state.read(apiClientProvider).dio.httpClientAdapter = held;
    return held;
  }

  /// Cuts the phone off its server, or connects it again: what the app has already read stays.
  void connected(bool yes) =>
      state.read(apiClientProvider).dio.httpClientAdapter = yes ? server.api.adapter : NoAnswers();

  /// The bodies of the [method] requests sent to [path] so far.
  List<Map<String, dynamic>?> sent(String method, ApiPath path) => [
        for (final r in server.api.adapter.recorded)
          if (r.method == method && r.path == path) r.bodyAsMap,
      ];

  /// Whether [button] can be pressed.
  bool enabled(Finder button) => switch (_tester.widget(button)) {
        final ButtonStyleButton b => b.onPressed != null,
        final IconButton b => b.onPressed != null,
        final AppButton b => b.onPressed != null && !b.isLoading,
        final Switch s => s.onChanged != null,
        _ => throw ArgumentError('not a button'),
      };

  Future<void> tapText(String text) => tap(find.text(text).last);

  /// The phone's own Back.
  Future<void> back() async {
    await _tester.binding.handlePopRoute();
    await settle(_tester);
  }

  /// Lets the message at the bottom go away: it lies over the page's own button.
  Future<void> messageGone() async {
    await _tester.pump(const Duration(seconds: 5));
    await settle(_tester);
  }

  /// Presses "try again" on a page that did not load.
  Future<void> retry() async {
    _tester.widget<AppErrorWidget>(find.byType(AppErrorWidget)).onRetry!();
    await settle(_tester);
  }

  /// Puts the phone down: ends the app and its timers.
  Future<void> close() => _tester.pumpWidget(const SizedBox());
}

/// A plan with every paid extra, or with none.
Map<String, Object?> planJson({bool everything = true}) => {
      'gymId': kGymId,
      'planCode': 'business',
      'planName': 'Business',
      'memberLimit': 1000,
      'trainerLimit': 100,
      'staffLimit': 100,
      'features': [
        for (final code in [
          FeatureCodes.advancedAnalytics,
          FeatureCodes.coachLeaderboard,
          FeatureCodes.leaderboards,
          FeatureCodes.customExerciseLibrary,
        ])
          {'featureCode': code, 'featureName': code, 'isEnabled': everything},
      ],
    };

/// Points the app's own API client at the fake server before anything is asked of it.
class _OnFakeNetwork extends ConsumerWidget {
  final HttpClientAdapter network;
  final Widget child;

  const _OnFakeNetwork({required this.network, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(apiClientProvider).dio
      ..httpClientAdapter = network
      ..interceptors.removeWhere((step) => step is LoggingInterceptor);
    return child;
  }
}
