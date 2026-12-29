import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/share_my_story_screen.dart';

import '../../helpers/member_screen.dart';
import 'progress_photo_fixtures.dart';

/// The member opens «شارك قصتك» with the photos they have so far.
Future<PhotoServer> _openStory(WidgetTester tester, [List<Map<String, dynamic>> photos = const []]) async {
  final server = PhotoServer(photos);
  await server.app.open(tester, const ShareMyStoryScreen(), overrides: <Override>[picksAPhoto()]);
  return server;
}

final _form = find.byKey(const Key('story_submit'));

/// The photo at [i] in the row of before photos (0) or of after photos (1).
Finder _photo(int row, int i) => find
    .descendant(of: find.byKey(Key(row == 0 ? 'before_photos' : 'after_photos')), matching: find.byType(AuthImage))
    .at(i);

void main() {
  testWidgets('from no photos to a sent story without leaving the page: each photo is what its button said', (tester) async {
    final server = await _openStory(tester);
    for (final add in ['ضيف صورة «قبل»', 'ضيف صورة «بعد»']) {
      expect(_form, findsNothing);
      await tapAndSettle(tester, find.text(add));
      await tapAndSettle(tester, find.text('من قدام'));
      if (add.contains('قبل')) await pickDay(tester, DateTime(2026, 9, 3));
    }
    await tapAndSettle(tester, find.byKey(const Key('story_consent')));
    await tapAndSettle(tester, _form);

    final sent = server.app.sent('POST', ApiEndpoints.successStories).single as Map<String, dynamic>;
    expect((sent['beforePhotoId'], sent['afterPhotoId']), ('new0', 'new1'));
    expect(server.photos.last['date'], '2026-09-03');
  });
  _photoDayTests();

  testWidgets('with two photos already, another one can be added from here', (tester) async {
    final server = await _openStory(tester, [photoDto('p2', 'Front', '2026-12-27'), photoDto('p1', 'Front', '2026-12-27')]);
    await tapAndSettle(tester, find.text('ضيف صورة تانية'));
    await tapAndSettle(tester, find.text('من قدام'));

    expect(server.photos, hasLength(3));
    expect(_photo(0, 2), findsOneWidget);
  });
  _somethingFailedTests();

  testWidgets('says who sees the photos, and when', (tester) async {
    await _openStory(tester);
    expect(find.text('محدش بيشوف صورك غير لما تبعتها. إدارة الجيم بتراجعها الأول، وبعد الموافقة تظهر للأعضاء.'), findsOneWidget);
  });
}

void _somethingFailedTests() {
  testWidgets('a photo the server refused says so, and the page still asks for it', (tester) async {
    final server = await _openStory(tester);
    server.refuses = true;
    await tapAndSettle(tester, find.text('ضيف صورة «قبل»'));
    await tapAndSettle(tester, find.text('من قدام'));
    await pickDay(tester, DateTime(2026, 9, 3));

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('ضيف صورة «قبل»'), findsOneWidget);
  });

  testWidgets('stories that could not be read offer another try, not a second story', (tester) async {
    final server = PhotoServer([photoDto('p2', 'Front', '2026-12-27'), photoDto('p1', 'Front', '2026-12-27')])
      ..storiesUnreachable = true;
    await server.app.open(tester, const ShareMyStoryScreen(), overrides: <Override>[picksAPhoto()]);
    expect(_form, findsNothing);

    server.storiesUnreachable = false;
    await tapAndSettle(tester, find.text('إعادة المحاولة'));
    expect(_form, findsOneWidget);
  });

  testWidgets('photos that could not be read offer another try, not "could not send"', (tester) async {
    final server = PhotoServer([photoDto('p1', 'Front', '2026-12-20')])..unreachable = true;
    await server.app.open(tester, const ShareMyStoryScreen(), overrides: <Override>[picksAPhoto()]);
    expect(find.text(const SuccessStoryStrings(true).failed), findsNothing);

    server.unreachable = false;
    await tapAndSettle(tester, find.text('إعادة المحاولة'));
    expect(find.text('ضيف صورة «بعد»'), findsOneWidget);
  });
}

void _photoDayTests() {
  // It went in as taken today, so before and after were of the same day.
  testWidgets('a "before" photo that does not know its day is not kept until the member says it', (tester) async {
    final server = await _openStory(tester);
    await tapAndSettle(tester, find.text('ضيف صورة «قبل»'));
    expect(find.text('متصورة النهارده'), findsNothing);

    await tapAndSettle(tester, find.text('من قدام'));
    await tapAndSettle(tester, find.descendant(of: find.byType(DatePickerDialog), matching: find.byType(TextButton)).first);
    expect(server.photos, isEmpty, reason: 'the calendar was closed without a day');

    await tapAndSettle(tester, find.text('اتصورت يوم إيه؟'));
    await pickDay(tester, DateTime(2026, 9, 3));
    await tapAndSettle(tester, find.text('من قدام'));
    expect(server.photos.single['date'], '2026-09-03');
  });

  for (final (first, then, moved) in [(0, 1, 'after'), (1, 0, 'before')]) {
    testWidgets('one photo cannot be both: picked again as $moved, it moves there', (tester) async {
      await _openStory(tester, [photoDto('p2', 'Front', '2026-12-27'), photoDto('p1', 'Front', '2026-12-27')]);
      await tapAndSettle(tester, find.byKey(const Key('story_consent')));
      await tapAndSettle(tester, _photo(first, 0));
      await tapAndSettle(tester, _photo(then, 1));
      expect(tester.widget<FilledButton>(_form).onPressed, isNotNull);

      await tapAndSettle(tester, _photo(then, 0));
      expect(tester.widget<FilledButton>(_form).onPressed, isNull);
    });
  }

  testWidgets('photos of other years show their year, to tell before from after', (tester) async {
    final year = DateTime.now().year;
    await _openStory(tester, [photoDto('p2', 'Front', '$year-09-03'), photoDto('p1', 'Front', '${year - 1}-09-03')]);

    expect(find.textContaining('${year - 1}'), findsNWidgets(2));
    expect(find.textContaining('$year'), findsNothing);
  });
}
