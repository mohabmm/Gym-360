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
  testWidgets('from no photos to a sent story without leaving the page, both photos of today', (tester) async {
    final server = await _openStory(tester);
    for (final add in ['ضيف صورة «قبل»', 'ضيف صورة «بعد»']) {
      expect(_form, findsNothing);
      await tapAndSettle(tester, find.text(add));
      await tapAndSettle(tester, find.text('أمامية'));
    }

    await tapAndSettle(tester, _photo(0, 0));
    await tapAndSettle(tester, _photo(1, 1));
    await tapAndSettle(tester, find.byKey(const Key('story_consent')));
    await tapAndSettle(tester, _form);

    final sent = server.app.sent('POST', ApiEndpoints.successStories).single as Map<String, dynamic>;
    expect({sent['beforePhotoId'], sent['afterPhotoId']}, {'new0', 'new1'});
  });

  testWidgets('one photo cannot be both before and after: picking it again moves it', (tester) async {
    await _openStory(tester, [photoDto('p2', 'Front', '2026-12-27'), photoDto('p1', 'Front', '2026-12-27')]);
    await tapAndSettle(tester, find.byKey(const Key('story_consent')));
    await tapAndSettle(tester, _photo(0, 0));
    await tapAndSettle(tester, _photo(1, 1));
    expect(tester.widget<FilledButton>(_form).onPressed, isNotNull);

    await tapAndSettle(tester, _photo(1, 0));
    expect(tester.widget<FilledButton>(_form).onPressed, isNull, reason: 'its before photo is now the after photo');
  });

  testWidgets('says that nobody sees the photos before the member sends the story', (tester) async {
    await _openStory(tester);
    expect(find.textContaining('إنت بس اللي شايف صورك'), findsOneWidget);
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
