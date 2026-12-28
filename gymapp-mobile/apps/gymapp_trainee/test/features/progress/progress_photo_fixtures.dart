import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/add_progress_photo.dart';
import 'package:image_picker/image_picker.dart';

import '../../helpers/member_screen.dart';

/// ProgressPhotoDto: the server lists single photos, each with its angle and day.
Map<String, dynamic> photoDto(String id, String angle, String date) => {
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

/// The member's photos and stories on a server that keeps what it is sent.
class PhotoServer {
  final MemberScreen app = MemberScreen();
  final List<Map<String, dynamic>> photos;

  /// The next uploads and deletes are refused.
  bool refuses = false;

  /// The member has all the photos the gym's plan allows.
  bool atLimit = false;

  /// The member's stories can't be read.
  bool storiesUnreachable = false;

  /// The list of photos can't be read.
  bool unreachable = false;

  PhotoServer([List<Map<String, dynamic>> photos = const []]) : photos = [...photos] {
    app.server
      ..onGet(ApiEndpoints.progressPhotos,
          respond: (_) => unreachable
              ? app.server.error(500)
              : app.server.ok({'items': [...this.photos], 'page': 1, 'pageSize': 100, 'totalCount': this.photos.length, 'totalPages': 1}))
      ..onGet(ApiEndpoints.mySuccessStories, 
          respond: (_) => storiesUnreachable ? app.server.error(500) : app.server.ok(<Object>[]))
      ..onPost(ApiEndpoints.successStories, respond: (_) => app.server.ok({'id': 'st1', 'status': 'Pending', 'weeks': 0}))
      ..onPost(ApiEndpoints.progressPhotoUpload, respond: (request) {
        if (atLimit) return app.server.error(400, code: 'Progress.PhotoLimitReached');
        return refuses ? app.server.error(500) : app.server.created(_keep(request.body as String));
      });
    for (final id in [for (final photo in photos) photo['id'] as String]) {
      app.server.onPut(ApiEndpoints.progressPhotoDate(ProgressPhotoId(id)), respond: (request) {
        if (refuses) return app.server.error(500);
        final photo = this.photos.firstWhere((photo) => photo['id'] == id);
        return app.server.ok(photo..['date'] = (request.body as Map)['date']);
      });
      app.server.onDelete(ApiEndpoints.progressPhotoById(ProgressPhotoId(id)), respond: (_) {
        if (refuses) return app.server.error(500);
        this.photos.removeWhere((photo) => photo['id'] == id);
        return app.server.noContent();
      });
    }
  }

  Map<String, dynamic> _keep(String form) {
    String field(String name) => RegExp('name="$name"\\s+(\\S+)').firstMatch(form)!.group(1)!;
    final kept = photoDto('new${photos.length}', field('angle'), field('date'));
    photos.insert(0, kept);
    return kept;
  }

  /// The forms uploaded so far.
  List<String> get uploads => app.sent('POST', ApiEndpoints.progressPhotoUpload).cast<String>();
}

/// Types [day] in the open calendar, the way the phone's language writes it, and accepts it.
Future<void> pickDay(WidgetTester tester, DateTime day) async {
  Finder inCalendar(Finder what) => find.descendant(of: find.byType(DatePickerDialog), matching: what);
  await tapAndSettle(tester, inCalendar(find.byIcon(Icons.edit_outlined)));
  final words = MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog)));
  await tester.enterText(inCalendar(find.byType(TextField)), words.formatCompactDate(day));
  await tapAndSettle(tester, inCalendar(find.text(words.okButtonLabel)));
}

/// The gallery hands back one photo, as a chat app leaves it: with no day inside. Or [file], a
/// sample camera photo.
Override picksAPhoto([String? file]) {
  final bytes = file == null
      ? Uint8List.fromList('jpeg-bytes'.codeUnits)
      : File('../../packages/gymapp_core/test/fixtures/photos/$file').readAsBytesSync();
  return progressPhotoPickerProvider.overrideWithValue(() async => XFile.fromData(bytes, name: 'me.jpg'));
}

/// The gallery refuses, as a phone does when photos are not allowed.
Override galleryRefuses() =>
    progressPhotoPickerProvider.overrideWithValue(() async => throw PlatformException(code: 'photo_access_denied'));
