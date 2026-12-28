import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/providers.dart';

/// The page the coach's clients open: their picture, a word about them, what they are good at.
final myClientPageProvider = FutureProvider.autoDispose<CoachPage>((ref) {
  final (gymId, coachId) = (ref.watch(activeGymIdProvider), ref.watch(authProvider.select((a) => a.user?.id)));
  if (gymId == null || coachId == null) throw StateError('a coach writes on their page in a gym');
  return ref.watch(apiClientProvider).get<CoachPage>(
        ApiEndpoints.gymTrainer(GymId(gymId), TrainerId(coachId)),
        parser: (data) => CoachPage.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

Future<void> saveMyClientPage(ProviderContainer app, {required String bio, required String specialities}) async {
  await app.read(apiClientProvider).putVoid(
    ApiEndpoints.myTrainerPage(GymId(app.read(activeGymIdProvider)!)),
    data: {'bio': bio.trim(), 'specializations': CoachPage.specialitiesFrom(specialities)},
  );
  app.invalidate(myClientPageProvider);
}

/// The gallery; replaced in tests. The picture comes small: it is shown the size of a thumb.
final profilePhotoPickerProvider = Provider<Future<XFile?> Function()>((_) => () => ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
      requestFullMetadata: false,
    ));

/// Sends [photo] and shows it everywhere the coach's own picture is.
Future<void> saveMyPhoto(ProviderContainer app, XFile photo) async {
  await app.read(apiClientProvider).upload<void>(
        ApiEndpoints.profilePhoto,
        formData: FormData.fromMap({'file': MultipartFile.fromBytes(await photo.readAsBytes(), filename: photo.name)}),
        parser: (_) {},
      );
  await app.read(authProvider.notifier).refreshProfile();
}
