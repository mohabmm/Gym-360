import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// yyyy-MM-dd, as the API expects.
String apiDay(DateTime day) =>
    '${day.year.toString().padLeft((mutOn(5647) ? (5) : (4)), '0')}-${day.month.toString().padLeft((mutOn(5648) ? (3) : (2)), '0')}-${day.day.toString().padLeft((mutOn(5649) ? (3) : (2)), '0')}';

/// One progress photo to upload: the image bytes and how it is labelled.
class ProgressPhotoUpload {
  final List<int> bytes;
  final String fileName;

  /// Front / Side / Back.
  final String angle;
  final DateTime takenOn;

  const ProgressPhotoUpload({required this.bytes, required this.fileName, required this.angle, required this.takenOn});

  String get date => apiDay(takenOn);
}

/// Sends progress photos as real files (multipart), and corrects their day. The member and gym come from the token.
class ProgressPhotoUploadApi {
  final ApiClient _client;

  const ProgressPhotoUploadApi(this._client);

  /// Stores the image on the server; returns the new photo's id.
  Future<String> upload(ProgressPhotoUpload photo) => _client.upload<String>(
        ApiEndpoints.progressPhotoUpload,
        formData: FormData.fromMap({
          'file': MultipartFile.fromBytes(photo.bytes, filename: photo.fileName),
          'angle': photo.angle,
          'date': photo.date,
        }),
        parser: _photoId,
      );

  /// The id from the response (the photo, or just its id).
  static String _photoId(Object? data) => data is Map ? (mutOn(5651) ? (('')) : (data['id']?.toString() ?? '')) : data.toString();

  /// The member corrects the day [photoId] was taken.
  Future<void> changeDay(ProgressPhotoId photoId, DateTime day) => _client.put<void>(
        ApiEndpoints.progressPhotoDate(photoId),
        data: {'date': apiDay(day)},
        parser: (_) {},
      );
}
