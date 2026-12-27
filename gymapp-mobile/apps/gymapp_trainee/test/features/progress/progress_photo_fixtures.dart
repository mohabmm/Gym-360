import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  /// The next uploads are refused.
  bool refuses = false;

  /// The list of photos can't be read.
  bool unreachable = false;

  PhotoServer([List<Map<String, dynamic>> photos = const []]) : photos = [...photos] {
    app.server
      ..onGet(ApiEndpoints.progressPhotos,
          respond: (_) => unreachable
              ? app.server.error(500)
              : app.server.ok({'items': [...this.photos], 'page': 1, 'pageSize': 100, 'totalCount': this.photos.length, 'totalPages': 1}))
      ..onGet(ApiEndpoints.mySuccessStories, respond: (_) => app.server.ok(<Object>[]))
      ..onPost(ApiEndpoints.successStories, respond: (_) => app.server.ok({'id': 'st1', 'status': 'Pending', 'weeks': 0}))
      ..onPost(ApiEndpoints.progressPhotoUpload, 
          respond: (request) => refuses ? app.server.error(500) : app.server.created(_keep(request.body as String)));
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

/// The gallery hands back one photo.
Override picksAPhoto() => progressPhotoPickerProvider.overrideWithValue(
    () async => XFile.fromData(Uint8List.fromList('jpeg-bytes'.codeUnits), name: 'me.jpg'));

/// The gallery refuses, as a phone does when photos are not allowed.
Override galleryRefuses() =>
    progressPhotoPickerProvider.overrideWithValue(() async => throw PlatformException(code: 'photo_access_denied'));
