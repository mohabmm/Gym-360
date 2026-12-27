import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/success_story_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/share_my_story_screen.dart';

class _NoNetwork extends Fake implements ApiClient {
  @override
  Future<List<int>> getBytes(String path, {CancelToken? cancelToken}) async => throw StateError('offline');
}

class _FakeStories extends Fake implements SuccessStoryApi {
  final submitted = <(String, String, bool)>[];
  final withdrawn = <String>[];
  List<SuccessStoryModel> mineList = const [];

  @override
  Future<List<SuccessStoryModel>> mine() async => mineList;

  @override
  Future<SuccessStoryModel> submit({
    required String beforePhotoId,
    required String afterPhotoId,
    required bool anonymous,
    required String consentText,
  }) async {
    submitted.add((beforePhotoId, afterPhotoId, anonymous));
    return _story(SuccessStoryStatus.pending);
  }

  @override
  Future<void> withdraw(String id) async => withdrawn.add(id);
}

SuccessStoryModel _story(SuccessStoryStatus status) => SuccessStoryModel(
      id: 'st1',
      status: status,
      weeks: 12,
      weightChangeKg: -6,
      beforePhotoUrl: 'api/v1/progress/stories/st1/before',
      afterPhotoUrl: 'api/v1/progress/stories/st1/after',
    );

/// One front photo a day; its id is "p{month}-{day}".
ProgressPhotoSetModel _set(DateTime date, {bool uploaded = true}) {
  final id = 'p${date.month}-${date.day}';
  return ProgressPhotoSetModel(
    date: date,
    front: ProgressPhotoModel(
      id: id,
      userId: 'm1',
      type: 'Front',
      imageUrl: uploaded ? 'api/v1/progress/photos/$id/file' : '/data/user/0/local.jpg',
    ),
  );
}

Future<void> _pump(WidgetTester tester, _FakeStories api, List<ProgressPhotoSetModel> sets) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(_NoNetwork()),
      successStoryApiProvider.overrideWithValue(api),
      progressPhotosProvider.overrideWith((ref) async => sets),
    ],
    child: const MaterialApp(
      locale: Locale('en'),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ShareMyStoryScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

FilledButton _submit(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const Key('story_submit')));

void main() {
  // Egypt's clocks go forward on 24 April 2026: those 4 weeks are one hour short.
  test('photos 28 days apart make a story, 27 do not, also over the clock change', () {
    StoryPhotoChoice on(DateTime date) => (id: 'p${date.day}', url: 'u', date: date);
    final before = on(DateTime(2026, 4, 1));

    expect(storyPhotosFarEnough(before, on(DateTime(2026, 4, 29))), isTrue);
    expect(storyPhotosFarEnough(before, on(DateTime(2026, 4, 28))), isFalse);
  });

  testWidgets('needs two uploaded photos 4 weeks apart (old local photos do not count)', (tester) async {
    await _pump(tester, _FakeStories(), [
      _set(DateTime(2026, 9, 1), uploaded: false),
      _set(DateTime(2026, 12, 1)),
    ]);
    expect(find.textContaining('You need two photos at least 4 weeks apart'), findsOneWidget);
  });

  testWidgets('sends only after picking before + after far enough apart and agreeing', (tester) async {
    final api = _FakeStories();
    await _pump(tester, api, [
      _set(DateTime(2026, 9, 1)),
      _set(DateTime(2026, 11, 20)),
      _set(DateTime(2026, 12, 1)),
    ]);

    final strips = find.byType(ListView).evaluate().skip(1).toList();
    expect(strips.length, 2);
    Finder thumbs(int strip, int i) =>
        find.descendant(of: find.byWidget(strips[strip].widget), matching: find.byType(GestureDetector)).at(i);

    await tester.tap(thumbs(0, 1)); // before: Nov 20
    await tester.tap(thumbs(1, 2)); // after: Dec 1
    await tester.pumpAndSettle();
    expect(find.text('The photos must be at least 4 weeks apart'), findsOneWidget);

    await tester.tap(thumbs(0, 0)); // before: Sep 1
    await tester.pumpAndSettle();
    expect(_submit(tester).onPressed, isNull, reason: 'consent not given yet');

    await tester.tap(find.byKey(const Key('story_consent')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('story_submit')));
    await tester.pumpAndSettle();
    expect(api.submitted, [('p9-1', 'p12-1', false)]);
  });

  testWidgets('a live story shows its status and can be withdrawn', (tester) async {
    final api = _FakeStories()..mineList = [_story(SuccessStoryStatus.approved)];
    await _pump(tester, api, const []);

    expect(find.text('Live for members'), findsOneWidget);
    await tester.tap(find.text('Withdraw story'));
    await tester.pumpAndSettle();
    expect(api.withdrawn, ['st1']);
  });
}
