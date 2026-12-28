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
  testWidgets('needs two uploaded photos (old local ones do not count)', (tester) async {
    await _pump(tester, _FakeStories(), [
      _set(DateTime(2026, 9, 1), uploaded: false),
      _set(DateTime(2026, 12, 1)),
    ]);
    expect(find.byKey(const Key('story_submit')), findsNothing);
    expect(find.text('One photo to go'), findsOneWidget);
  });

  testWidgets('sends the before and after the member picked, whatever their days, once they agree', (tester) async {
    final api = _FakeStories();
    await _pump(tester, api, [_set(DateTime(2026, 11, 20)), _set(DateTime(2026, 12, 1))]);
    Finder thumb(String row, int i) =>
        find.descendant(of: find.byKey(Key(row)), matching: find.byType(GestureDetector)).at(i);

    await tester.tap(thumb('before_photos', 1)); // Dec 1
    await tester.tap(thumb('after_photos', 0)); // Nov 20
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('story_wrong_way_round')), findsOneWidget, reason: 'the day may be wrong, so it is only said');
    expect(_submit(tester).onPressed, isNull, reason: 'consent not given yet');

    await tester.tap(find.byKey(const Key('story_consent')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('story_submit')));
    await tester.pumpAndSettle();
    expect(api.submitted, [('p12-1', 'p11-20', false)]);
  });

  // The story then showed no weeks and no kilos, and nobody told him why.
  testWidgets('a "before" newer than the "after" is pointed out, and one tap puts them right', (tester) async {
    final api = _FakeStories();
    await _pump(tester, api, [_set(DateTime(2026, 11, 20)), _set(DateTime(2026, 12, 1))]);
    Finder thumb(String row, int i) =>
        find.descendant(of: find.byKey(Key(row)), matching: find.byType(GestureDetector)).at(i);
    await tester.tap(thumb('before_photos', 1));
    await tester.tap(thumb('after_photos', 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Swap them'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('story_wrong_way_round')), findsNothing);
    await tester.tap(find.byKey(const Key('story_consent')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('story_submit')));
    await tester.pumpAndSettle();

    expect(api.submitted, [('p11-20', 'p12-1', false)]);
  });

  testWidgets('a story the gym did not approve says so, above the photos to try again with', (tester) async {
    final api = _FakeStories()..mineList = [_story(SuccessStoryStatus.rejected)];
    await _pump(tester, api, [_set(DateTime(2026, 9, 1)), _set(DateTime(2026, 12, 1))]);

    expect(find.textContaining("didn't approve your last story"), findsOneWidget);
    expect(find.byKey(const Key('story_submit')), findsOneWidget);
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
