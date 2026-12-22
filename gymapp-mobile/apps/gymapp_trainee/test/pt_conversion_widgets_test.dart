import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

class _FakeFlags implements FeatureFlagService {
  final FeatureFlags flags;
  _FakeFlags(this.flags);

  @override
  FeatureFlags get current => flags;
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => flags;
  @override
  Future<FeatureFlags> refresh() async => flags;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

FeatureFlags _ptWithout(String key) => FeatureFlags(
      values: {for (final k in FeatureFlagKeys.ptModuleDefaults) k: k != key},
      preset: 'pt_module',
      origin: FeatureFlagsOrigin.server,
    );

final _recap = TrialRecapModel(
  packageId: 'p1',
  trainerId: 't1',
  trainerName: 'Coach Omar',
  note: 'Strong start. Focus on form, 3x a week.',
  recommendedSessions: 12,
  sentAt: DateTime(2026, 11, 13),
  trialFinished: true,
);

/// The interest API: `/mine` answers [pending]; a POST records the call and makes it pending.
/// [templates] are the gym's packages; a POST with a templateId becomes the requested package.
class _FakeInterestApi implements ApiClient {
  bool pending;
  int posts = 0;
  final List<Map<String, dynamic>> templates;
  final List<Map<String, dynamic>> posted = [];
  String? requestedName;
  int? requestedSessions;
  _FakeInterestApi({this.pending = false, this.templates = const [], this.requestedName, this.requestedSessions});

  @override
  Future<T> get<T>(String path,
      {Map<String, dynamic>? queryParameters, required T Function(dynamic data) parser, dynamic cancelToken}) async {
    if (path == ApiEndpoints.packageTemplates) return parser(templates);
    expect(path, ApiEndpoints.packageInterestMine);
    return parser({
      'pending': pending,
      'createdAt': pending ? '2026-11-18T09:00:00Z' : null,
      'requestedPackageName': requestedName,
      'requestedSessions': requestedSessions,
    });
  }

  @override
  Future<T> post<T>(String path,
      {dynamic data, Map<String, dynamic>? queryParameters, required T Function(dynamic data) parser, dynamic cancelToken}) async {
    posts++;
    posted.add(Map<String, dynamic>.from(data as Map));
    final picked = templates.where((t) => t['id'] == (data as Map)['templateId']).firstOrNull;
    if (picked != null) {
      requestedName = picked['name'] as String;
      requestedSessions = picked['sessionCount'] as int;
    }
    pending = true;
    return parser({'interestId': 'i1', 'alreadyPending': false});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _host(FeatureFlags flags, Widget child, {Locale locale = const Locale('en'), _FakeInterestApi? api}) =>
    ProviderScope(
      overrides: [
        featureFlagServiceProvider.overrideWithValue(_FakeFlags(flags)),
        apiClientProvider.overrideWithValue(api ?? _FakeInterestApi()),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

Map<String, dynamic> _template(String id, int sessions, double total, {int? days, bool active = true}) => {
      'id': id,
      'gymId': 'g1',
      'name': '$sessions Sessions',
      'sessionCount': sessions,
      'pricePerSession': total / sessions,
      'totalPrice': total,
      'currency': 'EGP',
      'isActive': active,
      'createdAt': '2026-12-02T18:38:11',
      'validityDays': days,
    };

final _gymPackages = [
  _template('t20', 20, 2700, days: 30),
  _template('t10', 10, 1800, days: 20),
  _template('t30', 30, 3650, days: 50),
  _template('old', 5, 900, active: false),
];

void main() {
  testWidgets('plan card shows the coach note, size and the interest button', (tester) async {
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), TrialPlanCard(recap: _recap)));
    await tester.pumpAndSettle();

    expect(find.text('Your plan from Coach Omar'), findsOneWidget);
    expect(find.text('Strong start. Focus on form, 3x a week.'), findsOneWidget);
    expect(find.text('Recommended: 12 sessions'), findsOneWidget);
    expect(find.text("I'm interested"), findsOneWidget);
  });

  testWidgets('interest button is hidden while pt.package_interest is off', (tester) async {
    await tester.pumpWidget(_host(_ptWithout(FeatureFlagKeys.ptPackageInterest), TrialPlanCard(recap: _recap)));

    expect(find.text('Recommended: 12 sessions'), findsOneWidget);
    expect(find.text("I'm interested"), findsNothing);
  });

  testWidgets('Arabic plan card renders right-to-left', (tester) async {
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), TrialPlanCard(recap: _recap), locale: const Locale('ar')));
    await tester.pumpAndSettle();

    expect(find.text('خطتك من Coach Omar'), findsOneWidget);
    expect(find.text('الباقة المقترحة: 12 حصة'), findsOneWidget);
    expect(find.text('مهتم بالباقة'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byType(TrialPlanCard))), TextDirection.rtl);
  });

  testWidgets('a pending request shows "Request sent" instead of the button (e.g. after a restart)', (tester) async {
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), TrialPlanCard(recap: _recap), api: _FakeInterestApi(pending: true)));
    await tester.pumpAndSettle();

    expect(find.text("I'm interested"), findsNothing);
    expect(find.textContaining('Request sent'), findsOneWidget);
  });

  testWidgets('one tap turns every interest/renew button into the sent request', (tester) async {
    final api = _FakeInterestApi();
    await tester.pumpWidget(_host(
      FeatureFlags.ptDefaults(),
      const Column(children: [
        InterestButton(packageId: 'p1', label: 'Renew with Omar'),
        InterestButton(packageId: 'p1', label: "I'm interested"),
      ]),
      api: api,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Renew with Omar'));
    await tester.pumpAndSettle();

    expect(api.posts, 1);
    expect(find.text('Renew with Omar'), findsNothing);
    expect(find.text("I'm interested"), findsNothing);
    expect(find.textContaining('Request sent'), findsNWidgets(2));
  });

  testWidgets('"I\'m interested" asks which of the gym\'s packages, then sends that one', (tester) async {
    final api = _FakeInterestApi(templates: _gymPackages);
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), const InterestButton(packageId: 'p1', label: 'Renew'), api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Renew'));
    await tester.pumpAndSettle();

    expect(find.text('Which package are you interested in?'), findsOneWidget);
    // Active packages only, fewest sessions first, with sessions, price per session and validity.
    final names = tester.widgetList<Text>(find.textContaining(RegExp(r'^\d+ Sessions$'))).map((t) => t.data).toList();
    expect(names, ['10 Sessions', '20 Sessions', '30 Sessions']);
    expect(find.textContaining('valid 30 days'), findsOneWidget);
    expect(api.posts, 0);

    await tester.tap(find.byKey(const Key('interest_package_t20')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('interest_send_package')));
    await tester.pumpAndSettle();

    expect(api.posted.single, {'sourcePackageId': 'p1', 'templateId': 't20'});
    expect(find.text('Package: 20 Sessions'), findsOneWidget);
  });

  testWidgets('closing the package sheet sends nothing', (tester) async {
    final api = _FakeInterestApi(templates: _gymPackages);
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), const InterestButton(packageId: 'p1', label: 'Renew'), api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Renew'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10)); // the scrim
    await tester.pumpAndSettle();

    expect(api.posts, 0);
    expect(find.text('Renew'), findsOneWidget);
  });

  testWidgets('a gym with no packages sends the request straight away', (tester) async {
    final api = _FakeInterestApi();
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), const InterestButton(packageId: 'p1', label: 'Renew'), api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Renew'));
    await tester.pumpAndSettle();

    expect(find.text('Which package are you interested in?'), findsNothing);
    expect(api.posted.single, {'sourcePackageId': 'p1'});
  });

  testWidgets('a pending request shows its package and can change it', (tester) async {
    final api = _FakeInterestApi(pending: true, templates: _gymPackages, requestedName: '10 Sessions', requestedSessions: 10);
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), const InterestButton(packageId: 'p1', label: 'Renew'), api: api));
    await tester.pumpAndSettle();

    expect(find.text('Package: 10 Sessions'), findsOneWidget);
    await tester.tap(find.byKey(const Key('interest_change_package')));
    await tester.pumpAndSettle();

    // The earlier pick is preselected.
    expect(find.text('Send: 10 Sessions'), findsOneWidget);
    await tester.tap(find.byKey(const Key('interest_package_t30')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('interest_send_package')));
    await tester.pumpAndSettle();

    expect(api.posted.single, {'sourcePackageId': 'p1', 'templateId': 't30'});
    expect(find.text('Package: 30 Sessions'), findsOneWidget);
  });

  testWidgets('an older request without a package offers "Pick a package" (Arabic)', (tester) async {
    final api = _FakeInterestApi(pending: true, templates: _gymPackages);
    await tester.pumpWidget(_host(FeatureFlags.ptDefaults(), const InterestButton(packageId: 'p1', label: 'Renew'),
        api: api, locale: const Locale('ar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('interest_requested_package')), findsNothing);
    await tester.tap(find.text('اختار باقة'));
    await tester.pumpAndSettle();

    expect(find.text('مهتم بأنهي باقة؟'), findsOneWidget);
    expect(find.textContaining('صالحة 50 يوم'), findsOneWidget);
    await tester.tap(find.byKey(const Key('interest_package_t10')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('interest_send_package')));
    await tester.pumpAndSettle();

    expect(api.posted.single['templateId'], 't10');
    // A name that only says the size reads in Arabic on an Arabic screen.
    expect(find.text('الباقة: باقة 10 حصص'), findsOneWidget);
  });
}
