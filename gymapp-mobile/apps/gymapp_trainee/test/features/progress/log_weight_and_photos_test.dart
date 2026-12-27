import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/log_weight_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/progress_photos_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/add_progress_photo.dart';
import 'package:image_picker/image_picker.dart';

import '../../helpers/member_screen.dart';
import 'progress_photo_fixtures.dart';

void main() {
  group('logging a weight', _weightTests);
  group('progress photos', _photoTests);
}

// ── Logging a weight ────────────────────────────────────────────────────────────────────────

Future<MemberScreen> _saveWeight(WidgetTester tester, String typed, {bool refuses = false}) async {
  final app = MemberScreen();
  app.server.onPost(ApiEndpoints.bodyMetrics,
      respond: (_) => refuses ? app.server.error(500) : app.server.created('metric-1'));
  await app.open(tester, const LogWeightScreen());
  await fillFields(tester, {'ملاحظات': 'قبل الفطار'});
  await tester.enterText(find.byType(TextField).first, typed);
  await tapAndSettle(tester, find.text('حفظ'));
  return app;
}

String _today() => DateTime.now().toIso8601String().split('T').first;

void _weightTests() {
  testWidgets('sends today\'s weight in kilos, typed in Arabic digits, with the note, then closes', (tester) async {
    final app = await _saveWeight(tester, '٨٢٫٥');

    final body = app.sent('POST', ApiEndpoints.bodyMetrics).single as Map<String, dynamic>;
    expect((body['date'], body['weight'], body['weightUnit'], body['notes']), (_today(), 82.5, 'kg', 'قبل الفطار'));
    expect(MemberScreen.closed, findsOneWidget);
  });

  // The server takes 20 to 350 kg.
  for (final typed in ['', '0', '8', '400']) {
    testWidgets('"$typed" is not sent, and the member is told which weights are right', (tester) async {
      final app = await _saveWeight(tester, typed);

      expect(app.sent('POST', ApiEndpoints.bodyMetrics), isEmpty);
      expect(find.text('اكتب وزن من 20 لـ 350 كجم'), findsOneWidget);
      expect(MemberScreen.closed, findsNothing);
    });
  }

  testWidgets('a weight the server did not keep says so and stays in the field', (tester) async {
    await _saveWeight(tester, '82.5', refuses: true);

    expect(find.text('تعذر حفظ الوزن'), findsOneWidget);
    expect(find.text('82.5'), findsOneWidget);
  });
}

// ── Progress photos ─────────────────────────────────────────────────────────────────────────

Future<PhotoServer> _openPhotos(WidgetTester tester, [List<Map<String, dynamic>> photos = const [], String? picks]) async {
  final server = PhotoServer(photos);
  await server.app.open(tester, const ProgressPhotosScreen(), overrides: [picksAPhoto(picks)]);
  return server;
}

/// Types [day] in the open calendar, the way the phone's language writes it, and accepts it.
Future<void> _pickDay(WidgetTester tester, DateTime day) async {
  Finder inCalendar(Finder what) => find.descendant(of: find.byType(DatePickerDialog), matching: what);
  await tapAndSettle(tester, inCalendar(find.byIcon(Icons.edit_outlined)));
  final words = MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog)));
  await tester.enterText(inCalendar(find.byType(TextField)), words.formatCompactDate(day));
  await tapAndSettle(tester, inCalendar(find.text(words.okButtonLabel)));
}

final _year = DateTime.now().year;

/// The address of every picture on the screen.
Set<String> _pictures(WidgetTester tester) =>
    {for (final image in tester.widgetList<AuthImage>(find.byType(AuthImage))) image.url};

void _photoTests() {
  testWidgets('shows one tile for each day, and that day\'s angles when it is opened', (tester) async {
    await _openPhotos(tester, [
      photoDto('p3', 'Front', '$_year-12-20'),
      photoDto('p2', 'Back', '$_year-12-20'),
      photoDto('p1', 'Side', '$_year-11-01'),
    ]);

    expect(find.text('20/12'), findsOneWidget);
    expect(find.text('01/11'), findsOneWidget);

    await tapAndSettle(tester, find.text('20/12'));
    expect(find.text('20 ديسمبر $_year'), findsOneWidget, reason: 'the day is in Arabic too');
    expect(_pictures(tester), containsAll([for (final id in ['p3', 'p2']) 'api/v1/progress/photos/$id/file']));
    expect((find.text('من قدام').evaluate().length, find.text('من ورا').evaluate().length), (1, 1));
    expect(find.text('من الجنب'), findsNothing);
  });

  testWidgets('a second photo of the same side on the same day is not hidden behind the first', (tester) async {
    await _openPhotos(tester, [photoDto('p2', 'Front', '$_year-12-20'), photoDto('p1', 'Front', '$_year-12-20')]);

    expect(find.text('20/12'), findsNWidgets(2));
  });

  testWidgets('a new photo is sent as a file with its side and day, then shows', (tester) async {
    final server = await _openPhotos(tester);
    await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));
    await tapAndSettle(tester, find.text('من الجنب'));

    expect(server.uploads.single, stringContainsInOrder(['name="angle"', 'side', 'name="date"', _today()]));
    expect(server.uploads.single, stringContainsInOrder(['name="file"', 'jpeg-bytes']));
    expect(find.byType(AuthImage), findsOneWidget);
    expect(find.text('الصورة اتحفظت'), findsOneWidget);
  });

  testWidgets('with no photos yet, the page itself has the button that adds the first one', (tester) async {
    final server = await _openPhotos(tester);
    await tapAndSettle(tester, find.text('ضيف أول صورة'));
    await tapAndSettle(tester, find.text('من قدام'));

    expect(server.uploads, hasLength(1));
    expect(find.text('ضيف أول صورة'), findsNothing);
  });

  testWidgets('a photo the server did not keep says so', (tester) async {
    final server = await _openPhotos(tester);
    server.refuses = true;
    await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));
    await tapAndSettle(tester, find.text('من ورا'));

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('لا توجد صور بعد'), findsOneWidget);
  });

  testWidgets('a phone that does not hand over its photos says so instead of doing nothing', (tester) async {
    await PhotoServer().app.open(tester, const ProgressPhotosScreen(), overrides: [galleryRefuses()]);
    await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));

    expect(find.text(failedAr), findsOneWidget);
  });

  testWidgets('at the gym\'s limit of photos, says to delete one instead of "try again"', (tester) async {
    final server = await _openPhotos(tester);
    server.atLimit = true;
    await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));
    await tapAndSettle(tester, find.text('من ورا'));

    expect(find.textContaining('امسح صورة قديمة'), findsOneWidget);
  });

  testWidgets('the member can delete a photo, after being asked', (tester) async {
    final server = await _openPhotos(tester, [photoDto('p2', 'Front', '$_year-12-20'), photoDto('p1', 'Front', '$_year-11-01')]);
    await tapAndSettle(tester, find.text('01/11'));
    await tapAndSettle(tester, find.byTooltip('امسح الصورة'));
    await tapAndSettle(tester, find.text('لأ، سيبها'));
    expect(server.photos, hasLength(2));

    await tapAndSettle(tester, find.byTooltip('امسح الصورة'));
    await tapAndSettle(tester, find.text('امسح'));
    expect([for (final photo in server.photos) photo['id']], ['p2']);
    expect(find.text('01/11'), findsNothing);
    expect(find.text('20/12'), findsOneWidget);
  });

  testWidgets('a photo that could not be deleted says so and stays', (tester) async {
    final server = await _openPhotos(tester, [photoDto('p1', 'Front', '$_year-11-01')]);
    server.refuses = true;
    await tapAndSettle(tester, find.text('01/11'));
    await tapAndSettle(tester, find.byTooltip('امسح الصورة'));
    await tapAndSettle(tester, find.text('امسح'));

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('01/11'), findsOneWidget);
  });

  for (final refuses in [false, true]) {
    testWidgets('leaving while the photo is sent: ${refuses ? 'a refusal is still said' : 'the photo is there on return'}', (tester) async {
      final server = await _openPhotos(tester);
      server.refuses = refuses;
      await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));
      await tester.tap(find.text('من قدام'));
      Navigator.of(tester.element(find.byType(ProgressPhotosScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.text(refuses ? failedAr : 'الصورة اتحفظت'), findsOneWidget);

      await tapAndSettle(tester, MemberScreen.closed);
      expect(find.byType(AuthImage), refuses ? findsNothing : findsOneWidget);
    });
  }

  testWidgets('a camera photo gets the day it was taken by itself, and goes without its place', (tester) async {
    final server = await _openPhotos(tester, const [], 'iphone.jpg');
    await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));
    expect(find.text('متصورة يوم 03 سبتمبر 2026'), findsOneWidget);
    await tapAndSettle(tester, find.text('من قدام'));

    expect(server.photos.single['date'], '2026-09-03');
    expect(server.uploads.single, isNot(contains('Apple')));
  });

  testWidgets('the day can be changed before the photo is sent', (tester) async {
    final server = await _openPhotos(tester);
    await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));
    await tapAndSettle(tester, find.text('متصورة النهاردة'));
    await _pickDay(tester, DateTime(2026, 9, 3));
    await tapAndSettle(tester, find.text('من قدام'));

    expect(server.photos.single['date'], '2026-09-03');
  });

  testWidgets('the day of a photo sent before can be corrected', (tester) async {
    final server = await _openPhotos(tester, [photoDto('p1', 'Front', '$_year-12-20')]);
    await tapAndSettle(tester, find.text('20/12'));
    await tapAndSettle(tester, find.byTooltip('عدّل يوم الصورة'));
    await _pickDay(tester, DateTime(_year - 1, 9, 3));

    expect(server.photos.single['date'], '${_year - 1}-09-03');
    expect(find.text('03/09/${_year - 1}'), findsOneWidget);
    expect(find.text('يوم الصورة اتعدل'), findsOneWidget);
  });

  testWidgets('a photo dated ahead by a wrong clock can still be corrected', (tester) async {
    final server = await _openPhotos(tester, [photoDto('p1', 'Front', '${_year + 2}-01-05')]);
    await tapAndSettle(tester, find.text('05/01/${_year + 2}'));
    await tapAndSettle(tester, find.byTooltip('عدّل يوم الصورة'));
    await _pickDay(tester, DateTime(_year - 1, 9, 3));

    expect(server.photos.single['date'], '${_year - 1}-09-03');
  });

  testWidgets('a day the server did not take says so and stays as it was', (tester) async {
    final server = await _openPhotos(tester, [photoDto('p1', 'Front', '$_year-12-20')]);
    server.refuses = true;
    await tapAndSettle(tester, find.text('20/12'));
    await tapAndSettle(tester, find.byTooltip('عدّل يوم الصورة'));
    await _pickDay(tester, DateTime(_year - 1, 9, 3));

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('20/12'), findsOneWidget);
  });

  test('a phone resizes the photo as it picks it; a browser hands it over whole, with its day', () async {
    final gallery = _Gallery();
    await pickProgressPhoto(gallery, web: false);
    await pickProgressPhoto(gallery, web: true);

    expect(gallery.asked, [(1600.0, 85, false), (null, null, false)]);
  });
}

/// Notes what it was asked for: the width, the quality, and the whole library's permission.
class _Gallery extends Fake implements ImagePicker {
  final asked = <(double?, int?, bool)>[];

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    asked.add((maxWidth, imageQuality, requestFullMetadata));
    return null;
  }
}
