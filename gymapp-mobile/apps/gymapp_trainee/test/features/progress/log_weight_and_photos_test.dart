import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/log_weight_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/progress_photos_screen.dart';
import 'package:image_picker/image_picker.dart';

import '../../helpers/member_screen.dart';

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

/// ProgressPhotoDto: the server lists single photos, each with its angle and day.
Map<String, dynamic> _photo(String id, String angle, String date) => {
      'id': id,
      'userId': 'm1',
      'gymId': 'g1',
      'photoUrl': 'api/v1/progress/photos/$id/file',
      'thumbnailUrl': 'api/v1/progress/photos/$id/file',
      'angle': angle,
      'date': date,
      'isSharedWithTrainer': false,
      'notes': null,
      'createdAt': '${date}T10:00:00Z',
    };

Future<MemberScreen> _openPhotos(WidgetTester tester, List<Map<String, dynamic>> photos, {bool refuses = false}) async {
  final app = MemberScreen();
  app.server
    ..onGet(ApiEndpoints.progressPhotos,
        respond: (_) => app.server.ok({'items': photos, 'page': 1, 'pageSize': 100, 'totalCount': photos.length, 'totalPages': 1}))
    ..onPost(ApiEndpoints.progressPhotoUpload,
        respond: (_) => refuses ? app.server.error(500) : app.server.created(_photo('new', 'Side', _today())));
  final picked = XFile.fromData(Uint8List.fromList('jpeg-bytes'.codeUnits), name: 'me.jpg');
  await app.open(tester, const ProgressPhotosScreen(),
      overrides: [progressPhotoPickerProvider.overrideWithValue(() async => picked)]);
  return app;
}

void _photoTests() {
  testWidgets('shows one tile for each day, and that day\'s angles when it is opened', (tester) async {
    await _openPhotos(tester, [
      _photo('p3', 'Front', '2026-12-20'),
      _photo('p2', 'Back', '2026-12-20'),
      _photo('p1', 'Side', '2026-11-01'),
    ]);

    expect(find.text('20/12'), findsOneWidget);
    expect(find.text('01/11'), findsOneWidget);

    await tapAndSettle(tester, find.text('20/12'));
    final shown = {for (final image in tester.widgetList<AuthImage>(find.byType(AuthImage))) image.url};
    expect(shown, containsAll([for (final id in ['p3', 'p2']) 'api/v1/progress/photos/$id/file']));
    expect((find.text('أمامية').evaluate().length, find.text('خلفية').evaluate().length), (1, 1));
    expect(find.text('جانبية'), findsNothing);
  });

  testWidgets('a second photo of the same side on the same day is not hidden behind the first', (tester) async {
    await _openPhotos(tester, [_photo('p2', 'Front', '2026-12-20'), _photo('p1', 'Front', '2026-12-20')]);

    expect(find.text('20/12'), findsNWidgets(2));
  });

  /// Picks a photo and says it is from the side.
  Future<void> addSidePhoto(WidgetTester tester) async {
    await tapAndSettle(tester, find.byIcon(Icons.add_a_photo));
    await tapAndSettle(tester, find.text('جانبية'));
  }

  testWidgets('a new photo is sent as a file with its side and day, then the photos are read again', (tester) async {
    final app = await _openPhotos(tester, []);
    await addSidePhoto(tester);

    final form = app.sent('POST', ApiEndpoints.progressPhotoUpload).single as String;
    expect(form, stringContainsInOrder(['name="angle"', 'side', 'name="date"', _today()]));
    expect(form, stringContainsInOrder(['name="file"', 'jpeg-bytes']));
    expect(app.sent('GET', ApiEndpoints.progressPhotos), hasLength(2));
  });

  testWidgets('a photo the server did not keep says so', (tester) async {
    await _openPhotos(tester, [], refuses: true);
    await addSidePhoto(tester);

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('لا توجد صور بعد'), findsOneWidget);
  });
}
