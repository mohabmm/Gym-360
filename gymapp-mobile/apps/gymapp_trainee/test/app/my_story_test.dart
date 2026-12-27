import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../integration/helpers/sample_payloads.dart';
import 'member_app.dart';

/// The member's success story in the whole app: sent only once and only as they agreed, and what
/// they are told when it does not go.
void main() {
  MemberApp.setUpPhone();
  group('sending my story', _sendTests);
  group('taking it back', _withdrawTests);
}

const _send = Key('story_submit');

Map<String, dynamic> _photo(String id, String date) =>
    {...Samples.progressPhoto(), 'id': id, 'date': date, 'photoUrl': 'api/v1/progress/photos/$id/file', 'thumbnailUrl': null};

Map<String, dynamic> _story(String status) => {
      'id': 'st-1', 'status': status, 'goal': 'LoseFat', 'weeks': 12, 'weightChangeKg': -6.5, 'displayName': 'Mona A.', 'isSameCoach': true,
      'beforePhotoUrl': 'api/v1/progress/stories/st-1/before', 'afterPhotoUrl': 'api/v1/progress/stories/st-1/after',
      'createdAt': '2026-12-20T10:00:00Z',
    };

/// The page from the photos page's button, with two photos and [mine] sent before.
Future<void> _open(WidgetTester tester, MemberApp app, {List<Map<String, dynamic>> mine = const []}) async {
  app.server.answers
    ..[ApiEndpoints.progressPhotos] = [_photo('old', '2026-09-01'), _photo('new', '2026-12-01')]
    ..[ApiEndpoints.mySuccessStories] = mine
    ..[ApiEndpoints.successStories] = <Object>[];
  await app.open(tester);
  await app.go(tester, AppRoutes.progressPhotos);
  await app.tap(tester, find.byKey(const Key('share_story_action')));
}

Future<void> _fillIn(WidgetTester tester, MemberApp app) async {
  Finder thumb(String row, int i) => find.descendant(of: find.byKey(Key(row)), matching: find.byType(GestureDetector)).at(i);
  bool canSend() => tester.widget<FilledButton>(find.byKey(_send)).onPressed != null;
  await app.tap(tester, find.byKey(const Key('story_consent')));
  await app.tap(tester, thumb('before_photos', 0));
  expect(canSend(), isFalse, reason: 'the after photo is not picked');
  await app.tap(tester, thumb('after_photos', 1));
  await app.tap(tester, find.byType(Switch));
  expect(canSend(), isTrue);
}

void _sendTests() {
  memberTest('it goes with the two photos, without the name, and with the words agreed to', (tester, app) async {
    await _open(tester, app);
    await _fillIn(tester, app);
    app.server.replies['POST ${ApiEndpoints.successStories}'] = _story('Pending');
    app.server.answers[ApiEndpoints.mySuccessStories] = [_story('Pending')];
    await app.tap(tester, find.byKey(_send));

    expect(app.server.sent('POST', ApiEndpoints.successStories), [
      {'beforePhotoId': 'old', 'afterPhotoId': 'new', 'anonymous': true, 'consentText': const SuccessStoryStrings(true).consent},
    ]);
    for (final text in ['تمام! هتظهر بعد موافقة الجيم.', 'مستنية المراجعة', '−6.5 كجم في 12 أسبوع']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  memberTest('two quick taps send it once', (tester, app) async {
    await _open(tester, app);
    await _fillIn(tester, app);
    final answer = app.server.hold('POST', ApiEndpoints.successStories);
    await tester.tap(find.byKey(_send));
    await tester.pump();
    await tester.tap(find.byKey(_send), warnIfMissed: false);
    answer();
    await MemberApp.settle(tester);

    expect(app.server.sent('POST', ApiEndpoints.successStories), hasLength(1));
  });

  memberTest('one that did not go says so, keeps the choices, and can be sent again', (tester, app) async {
    await _open(tester, app);
    await _fillIn(tester, app);
    app.server.refuse(ApiEndpoints.successStories, 500);
    await app.tap(tester, find.byKey(_send));
    expect(find.text('تعذر الإرسال، حاول تاني'), findsOneWidget);

    app.server.recover(ApiEndpoints.successStories);
    app.server.replies['POST ${ApiEndpoints.successStories}'] = _story('Pending');
    await tester.pump(const Duration(seconds: 5));
    await app.tap(tester, find.byKey(_send));
    expect(app.server.sent('POST', ApiEndpoints.successStories), hasLength(2));
  });
}

void _withdrawTests() {
  final take = find.text('سحب القصة');

  memberTest('a story others see can be taken back, and another one sent', (tester, app) async {
    await _open(tester, app, mine: [_story('Approved')]);
    expect(find.text('ظاهرة للأعضاء'), findsOneWidget);

    app.server.answers[ApiEndpoints.mySuccessStories] = [_story('Withdrawn')];
    await app.tap(tester, take);

    expect(app.server.sent('DELETE', ApiEndpoints.successStory('st-1')), hasLength(1));
    expect(find.text('القصة اتسحبت'), findsOneWidget);
    expect(find.byKey(_send), findsOneWidget);
  });

  memberTest('one that could not be taken back says so: it is still shown to others', (tester, app) async {
    await _open(tester, app, mine: [_story('Approved')]);
    app.server.refuse(ApiEndpoints.successStory('st-1'), 500);
    await app.tap(tester, take);

    expect(find.text('القصة ماتسحبتش. جرّب تاني.'), findsOneWidget);
    expect(find.text('ظاهرة للأعضاء'), findsOneWidget);
  });
}
