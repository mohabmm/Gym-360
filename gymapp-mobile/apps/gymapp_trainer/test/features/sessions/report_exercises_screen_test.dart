import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_exercises_screen.dart';

import 'exercise_library_fixture.dart';

const _realReport = 'بنش بريس، 3 في 10 لات بول داون، 3 في 20 دونبل باي سيفس، 3 في 10.';

/// The three calls the review makes, answered as the API does; keeps what a confirm sends.
class _Server extends Fake implements ApiClient {
  final String report;
  final List<Map<String, dynamic>> saved;
  bool savedFails = false;
  bool libraryFails = false;
  bool saveFails = false;
  final posts = <(String, Map<String, dynamic>)>[];

  _Server(this.report, {this.saved = const []});

  @override
  Future<T> get<T>(String path,
      {Map<String, dynamic>? queryParameters, required T Function(dynamic data) parser, Object? cancelToken}) async {
    if (path.endsWith('/voice-note')) return parser(_note);
    if (path.endsWith('/exercise-logs')) {
      if (savedFails) throw const ApiException(message: 'down');
      return parser(saved);
    }
    if (path == ApiEndpoints.planExercises) {
      if (libraryFails) throw const ApiException(message: 'down');
      return parser(_libraryPage(queryParameters!['page'] as int, queryParameters['pageSize'] as int));
    }
    throw UnimplementedError(path);
  }

  @override
  Future<T> post<T>(String path,
      {dynamic data,
      Map<String, dynamic>? queryParameters,
      required T Function(dynamic data) parser,
      Object? cancelToken}) async {
    if (saveFails) throw const ApiException(message: 'down');
    posts.add((path, Map<String, dynamic>.from(data as Map)));
    return parser(const <dynamic>[]);
  }

  Map<String, dynamic> get _note => {
        'id': 'n1',
        'sessionId': 's1',
        'memberId': 'c1',
        'transcript': report,
        'transcriptStatus': 'Done',
        'createdAt': '2026-12-22T10:00:00Z',
      };

  static Map<String, dynamic> _libraryPage(int page, int size) => {
        'items': [
          for (final e in seededLibrary.skip((page - 1) * size).take(size))
            {
              'id': e.name,
              'name': e.name,
              'nameAr': e.nameAr,
              'muscleGroups': e.muscleGroups,
              'equipment': e.equipment,
            },
        ],
        'totalPages': (seededLibrary.length / size).ceil(),
      };
}

Map<String, dynamic> _savedLog() => {
      'id': 'l1',
      'sessionId': 's1',
      'exerciseId': 'lib-1',
      'exerciseName': 'Leg Press',
      'exerciseNameAr': 'ضغط الأرجل',
      'orderIndex': 0,
      'sets': 2,
      'reps': '12',
      'weight': 100,
      'notes': 'كويس',
      'createdAt': '2026-12-22T09:00:00Z',
      'measure': 'Reps',
      'setEntries': [
        {'reps': 12, 'weight': 100, 'note': 'سهلة'},
        {'reps': 12, 'weight': 100},
      ],
      'target': {'sets': 3, 'reps': '12', 'weight': 110},
    };

Future<void> _open(WidgetTester tester, _Server server) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (context, _) => Scaffold(
        body: TextButton(onPressed: () => context.push('/review'), child: const Text('open')),
      ),
    ),
    GoRoute(path: '/review', builder: (_, __) => const ReportExercisesScreen(sessionId: 's1')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(server),
      isFeatureEnabledProvider.overrideWith((ref, flag) => true),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

List<Map<String, dynamic>> _items(_Server server) =>
    [for (final i in server.posts.single.$2['items'] as List) Map<String, dynamic>.from(i as Map)];

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('review_confirm')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the report opens as exercises with the words they came from, and nothing is saved until confirm',
      (tester) async {
    final server = _Server(_realReport);
    await _open(tester, server);

    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.text('السحب العالي'), findsOneWidget);
    expect(find.text('قلت: «بنش بريس، 3 في 10»'), findsOneWidget);
    expect(find.text('3 مجموعات × 20 عدات'), findsOneWidget);
    expect(server.posts, isEmpty);

    await _confirm(tester);

    expect(server.posts.single.$1, ApiEndpoints.sessionExerciseLogs(SessionId('s1')));
    final items = _items(server);
    expect(items.map((i) => i['exerciseName']), ['Barbell Bench Press', 'Lat Pulldown', 'Dumbbell Curl']);
    expect(items.map((i) => i['reps']), ['10', '20', '10']);
    expect(items[1]['exerciseNameAr'], 'السحب العالي');
    expect(find.text('open'), findsOneWidget, reason: 'back on the report after a confirm');
  });

  testWidgets('opening an exercise shows its fields, and an edited number is what is saved', (tester) async {
    final server = _Server('ليج بريس 3 في 12 ب 100 كيلو');
    await _open(tester, server);
    expect(find.text('3 مجموعات × 12 عدات، 100 كجم'), findsOneWidget);

    await tester.tap(find.byTooltip('عدّل'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'عدات م3'), '8');
    await tester.pump();
    await _confirm(tester);

    expect(_items(server).single['reps'], '12,12,8');
  });

  testWidgets('leaving without confirming saves nothing', (tester) async {
    final server = _Server(_realReport);
    await _open(tester, server);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(server.posts, isEmpty);
  });

  testWidgets('tapping another option changes the name that is saved', (tester) async {
    final server = _Server('بنش بريس 3 في 10');
    await _open(tester, server);

    await tester.tap(find.widgetWithText(ActionChip, 'ضغط الصدر بالدمبل'));
    await tester.pumpAndSettle();
    expect(find.text('Dumbbell Bench Press'), findsOneWidget);
    await _confirm(tester);

    expect(_items(server).single['exerciseName'], 'Dumbbell Bench Press');
    expect(_items(server).single['exerciseNameAr'], 'ضغط الصدر بالدمبل');
  });

  testWidgets('exercises already on the session are shown and kept as they were', (tester) async {
    final server = _Server('بنش بريس 3 في 10', saved: [_savedLog()]);
    await _open(tester, server);

    expect(find.text('متسجل على الحصة من قبل'), findsOneWidget);
    await _confirm(tester);

    final items = _items(server);
    expect(items.map((i) => i['exerciseName']), ['Leg Press', 'Barbell Bench Press']);
    expect(items.first['exerciseId'], 'lib-1');
    expect(items.first['exerciseNameAr'], 'ضغط الأرجل');
    expect(items.first['notes'], 'كويس');
    expect((items.first['setEntries'] as List).first, containsPair('note', 'سهلة'));
    expect(items.first['target'], containsPair('weight', 110));
  });

  testWidgets('replacing the saved exercises is the coach\'s own choice, with a warning', (tester) async {
    final server = _Server('بنش بريس 3 في 10', saved: [_savedLog()]);
    await _open(tester, server);

    await tester.tap(find.text('استبدلهم'));
    await tester.pumpAndSettle();
    expect(find.text('التمارين القديمة هتتمسح لما تأكد.'), findsOneWidget);
    await _confirm(tester);

    expect(_items(server).map((i) => i['exerciseName']), ['Barbell Bench Press']);
  });

  testWidgets('when the saved exercises cannot be loaded the review does not open', (tester) async {
    final server = _Server(_realReport)..savedFails = true;
    await _open(tester, server);
    expect(find.byKey(const Key('review_load_error')), findsOneWidget);
    expect(find.byKey(const Key('review_confirm')), findsNothing);
  });

  testWidgets('missing reps block the confirm and say which exercise', (tester) async {
    final server = _Server('ليج بريس 3 مجموعات على 60 كيلو');
    await _open(tester, server);
    expect(find.text('الأرقام ناقصة في كلامك. كمّلها.'), findsOneWidget);
    await _confirm(tester);
    expect(find.textContaining('أكمل عدات المجموعة'), findsOneWidget);
    expect(server.posts, isEmpty);
  });

  testWidgets('an unknown name asks once more before it is saved as said', (tester) async {
    final server = _Server('زحليقة الفيل 3 في 10');
    await _open(tester, server);
    expect(find.textContaining('مش في مكتبة الجيم'), findsOneWidget);

    await _confirm(tester);
    expect(server.posts, isEmpty);
    await tester.tap(find.byKey(const Key('review_confirm_anyway')));
    await tester.pumpAndSettle();
    expect(_items(server).single['exerciseName'], 'زحليقة الفيل');
  });

  testWidgets('parts left out are listed and can be added', (tester) async {
    final server = _Server('ليج بريس 3 في 12، المرة الجاية سكوات');
    await _open(tester, server);
    expect(find.byKey(const Key('review_left_out')), findsOneWidget);
    expect(find.text('«المرة الجاية سكوات»'), findsOneWidget);

    await tester.tap(find.text('ضيفه كتمرين'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('review_left_out')), findsNothing);
    expect(find.text('قلت: «المرة الجاية سكوات»'), findsOneWidget);
  });

  testWidgets('without the library the numbers are still there and the coach is told', (tester) async {
    final server = _Server('بنش بريس 3 في 10')..libraryFails = true;
    await _open(tester, server);
    expect(find.textContaining('مكتبة تمارين الجيم مافتحتش'), findsOneWidget);
    expect(find.text('بنش بريس'), findsOneWidget);
  });

  _pickingTests();
  _fixingTests();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void _pickingTests() {
  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.widgetWithText(TextField, 'دوّر على تمرين'), text);
    await tester.pumpAndSettle();
  }

  testWidgets('a name that was not understood is picked from the library, by its Arabic or English name', (tester) async {
    final server = _Server('زحليقة الفيل 3 في 10');
    await _open(tester, server);

    await _tap(tester, find.byKey(const Key('review_pick_from_library')));
    await search(tester, 'مفيش زيه');
    expect(find.text('مفيش تمرين بالاسم ده في المكتبة.'), findsOneWidget);
    await search(tester, 'HACK');
    expect(find.text('جهاز هاك سكوات'), findsOneWidget);
    await search(tester, 'العقله بقبضه معكوسه');
    await _tap(tester, find.text('العقلة بقبضة معكوسة'));

    expect(find.textContaining('مش في مكتبة الجيم'), findsNothing);
    await _confirm(tester);
    expect(_items(server).single, containsPair('exerciseName', 'Chin-Ups'));
    expect(_items(server).single, containsPair('exerciseNameAr', 'العقلة بقبضة معكوسة'));
    expect(_items(server).single['reps'], '10');
  });

  testWidgets('closing the library without a pick keeps the name as said', (tester) async {
    await _open(tester, _Server('زحليقة الفيل 3 في 10'));
    await _tap(tester, find.byKey(const Key('review_pick_from_library')));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('زحليقة الفيل'), findsOneWidget);
  });
}

void _fixingTests() {
  testWidgets('the same exercise already on the session is pointed out, and asked about before it is saved twice',
      (tester) async {
    final server = _Server('ليج بريس 3 في 12', saved: [_savedLog()]);
    await _open(tester, server);
    expect(find.text('نفس التمرين متسجل على الحصة من قبل. سيب واحد بس لو هو هو.'), findsOneWidget);

    await _confirm(tester);
    await _tap(tester, find.text('أراجع'));
    expect(server.posts, isEmpty);

    await _tap(tester, find.byTooltip('حذف').first);
    expect(find.text('متسجل على الحصة من قبل'), findsNothing);
    await _confirm(tester);
    expect(_items(server).single['reps'], '12');
    expect(_items(server).single['exerciseId'], isNull, reason: 'the one from the report, not the removed one');
  });

  testWidgets('not saved: the coach is told, nothing is lost and confirm works again', (tester) async {
    final server = _Server('ليج بريس 3 في 12')..saveFails = true;
    await _open(tester, server);
    await _confirm(tester);
    expect(find.text('التمارين ما اتحفظتش. جرب تاني.'), findsOneWidget);
    expect(find.text('3 مجموعات × 12 عدات'), findsOneWidget);

    server.saveFails = false;
    await _confirm(tester);
    expect(_items(server), hasLength(1));
  });

  testWidgets('changes the coach made are not lost by going back without a question', (tester) async {
    await _open(tester, _Server('ليج بريس 3 في 12، سكوات 3 في 10'));
    await _tap(tester, find.byTooltip('حذف').first);
    await _tap(tester, find.byType(BackButton));
    expect(find.text('التعديلات اللي عملتها لسه ماتحفظتش.'), findsOneWidget);
    await _tap(tester, find.text('كمل كتابة'));
    expect(find.byKey(const Key('review_confirm')), findsOneWidget);
  });

  testWidgets('one line says what each exercise will be saved as', (tester) async {
    await _open(tester, _Server('بلانك 3 مجموعات دقيقة ونص، سايد بلانك 45 ثانية، ليج بريس 12 ب 100 و10 ب 110، '
        'ليج كيرل مجموعتين 10 عدات وآخر مجموعة ب 40'));

    expect(find.text('3 مجموعات × 1:30 دقيقة'), findsOneWidget);
    expect(find.text('مجموعة × 45 ثانية'), findsOneWidget);
    expect(find.text('12، 10 عدات، 100، 110 كجم'), findsOneWidget);
    expect(find.text('مجموعتين × 10 عدات، —، 40 كجم'), findsOneWidget, reason: 'the first set has no weight');
  });

  testWidgets('a report with no exercises says so, and one can be written by hand', (tester) async {
    final server = _Server('الأداء كان ممتاز النهارده');
    await _open(tester, server);
    expect(find.textContaining('مالقيناش تمارين'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('review_confirm'))).onPressed, isNull);

    await _tap(tester, find.text('أضف تمرين'));
    await tester.enterText(find.widgetWithText(TextFormField, 'التمرين'), 'Squat');
    for (final n in [1, 2, 3]) {
      await tester.enterText(find.widgetWithText(TextFormField, 'عدات م$n'), '10');
    }
    await tester.pump();
    await _confirm(tester);
    expect(_items(server).single['exerciseName'], 'Squat');
  });
}
