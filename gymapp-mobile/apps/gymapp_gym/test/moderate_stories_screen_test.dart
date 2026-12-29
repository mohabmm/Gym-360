import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/success_stories/presentation/screens/moderate_stories_screen.dart';

class _NoNetwork extends Fake implements ApiClient {
  @override
  Future<List<int>> getBytes(String path, {CancelToken? cancelToken}) async => throw StateError('offline');
}

class _FakeStories extends Fake implements SuccessStoryApi {
  List<SuccessStoryModel> queue;
  final decisions = <StoryDecision>[];

  List<(String, StoryAnswer)> get answers => [for (final d in decisions) (d.storyId, d.answer)];

  List<SuccessStoryModel> shown = [];

  /// Stories their member took back meanwhile: the server refuses to decide on them.
  final takenBack = <String>{};

  _FakeStories(this.queue);

  @override
  Future<List<SuccessStoryModel>> pending() async => queue;

  @override
  Future<List<SuccessStoryModel>> feed() async => shown;

  @override
  Future<void> decide(StoryDecision decision) async {
    decisions.add(decision);
    shown = shown.where((s) => s.id != decision.storyId).toList();
    queue = queue.where((s) => s.id != decision.storyId).toList();
    if (takenBack.contains(decision.storyId)) throw const ApiException(message: 'not pending', statusCode: 409);
  }
}

/// A story waiting for the staff; without [name] its member stays unnamed.
SuccessStoryModel _story(String id, {String? name}) => SuccessStoryModel(
      id: id,
      status: SuccessStoryStatus.pending,
      weeks: 10,
      weightChangeKg: -5,
      withGymSince: DateTime(2026, 12, 28),
      sessionsTaken: 1,
      displayName: name,
      beforePhotoUrl: 'api/v1/progress/stories/$id/before',
      afterPhotoUrl: 'api/v1/progress/stories/$id/after',
    );

Future<void> _pump(WidgetTester tester, _FakeStories api, {Locale locale = const Locale('ar')}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(_NoNetwork()),
      storyApiProvider.overrideWithValue(api),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const ModerateStoriesScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('staff approve one story and reject another; the list empties', (tester) async {
    final api = _FakeStories([_story('s1', name: 'Mona K.'), _story('s2')]);
    await _pump(tester, api, locale: const Locale('en'));

    expect(find.text('Mona K.'), findsOneWidget);
    expect(find.text('At the gym since 28 December 2026 · 1 session'), findsNWidgets(2), reason: 'the photos may be older');
    expect(find.text('A gym member'), findsOneWidget, reason: 'anonymous story');

    await tester.tap(find.byKey(const Key('approve_s1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reject_s2')));
    await tester.pumpAndSettle();
    expect(api.answers, [('s1', StoryAnswer.approved)], reason: 'one touch on "reject" asks first');
    await tester.enterText(find.byKey(const Key('story_reason')), ' The photo is dark ');
    await tester.tap(find.byKey(const Key('story_reason_confirm')));
    await tester.pumpAndSettle();

    expect(api.answers, [('s1', StoryAnswer.approved), ('s2', StoryAnswer.rejected)]);
    expect(api.decisions.last.reason, 'The photo is dark');
    expect(find.text('No stories waiting for review'), findsOneWidget);
  });

  testWidgets('each decision says what was decided', (tester) async {
    await _pump(tester, _FakeStories([_story('s1'), _story('s2')]));

    for (final (button, says) in [('approve_s1', 'اتوافق عليها'), ('reject_s2', 'اترفضت')]) {
      await tester.tap(find.byKey(Key(button)));
      await tester.pumpAndSettle();
      if (button.startsWith('reject')) {
        await tester.tap(find.byKey(const Key('story_reason_confirm')));
        await tester.pumpAndSettle();
      }
      expect(find.text(says), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
  });
  _changedStoriesTests();

  testWidgets('Arabic renders without layout errors', (tester) async {
    await _pump(tester, _FakeStories([_story('s1')]));
    expect(find.text('موافقة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _changedStoriesTests() {
  testWidgets('a story its member took back meanwhile leaves the list instead of failing for ever', (tester) async {
    await _pump(tester, _FakeStories([_story('s1'), _story('s2')])..takenBack.add('s1'));

    await tester.tap(find.byKey(const Key('approve_s1')));
    await tester.pumpAndSettle();

    expect(find.text('تعذر الإرسال، حاول تاني'), findsOneWidget);
    expect(find.byKey(const Key('approve_s1')), findsNothing);
    expect(find.byKey(const Key('approve_s2')), findsOneWidget);
  });

  testWidgets('a story members see can be taken down, after a question (D-39)', (tester) async {
    final api = _FakeStories([])..shown = [_story('s9', name: 'منى ك.')];
    await _pump(tester, api);
    expect(find.text('ظاهرة للأعضاء دلوقتي'), findsOneWidget);

    await tester.tap(find.byKey(const Key('take_down_s9')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(api.shown, hasLength(1));

    await tester.tap(find.byKey(const Key('take_down_s9')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('story_reason_confirm')));
    await tester.pumpAndSettle();
    expect(api.shown, isEmpty);
    expect((api.answers.single, api.decisions.single.reason), (('s9', StoryAnswer.takenDown), ''));
    expect(find.text('القصة اتشالت من العرض'), findsOneWidget);
  });
}
