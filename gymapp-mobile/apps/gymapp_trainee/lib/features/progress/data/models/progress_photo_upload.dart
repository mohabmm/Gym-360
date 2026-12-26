import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// One progress photo to upload: the image bytes and how it is labelled.
class ProgressPhotoUpload {
  final List<int> bytes;
  final String fileName;

  /// Front / Side / Back.
  final String angle;
  final DateTime takenOn;

  const ProgressPhotoUpload({required this.bytes, required this.fileName, required this.angle, required this.takenOn});

  /// yyyy-MM-dd, as the API expects.
  String get date =>
      '${takenOn.year.toString().padLeft((mutOn(5829) ? (5) : (4)), '0')}-${takenOn.month.toString().padLeft((mutOn(5830) ? (3) : (2)), '0')}-${takenOn.day.toString().padLeft((mutOn(5831) ? (3) : (2)), '0')}';
}

/// Sends progress photos as real files (multipart). The member and gym come from the token.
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
  static String _photoId(Object? data) => data is Map ? (mutOn(5833) ? (('')) : (data['id']?.toString() ?? '')) : data.toString();
}
