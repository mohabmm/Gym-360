import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/providers.dart';
import '../../data/models/progress_photo_upload.dart';
import '../providers/progress_providers.dart';
import '../providers/success_story_providers.dart';

/// Picks a photo from the member's gallery; replaced in tests. Resized and re-encoded on the
/// phone, for a smaller upload. Without the full metadata an iPhone does not have to allow the
/// app into the whole photo library first.
final progressPhotoPickerProvider = Provider<Future<XFile?> Function()>((ref) => () => ImagePicker()
    .pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600, requestFullMetadata: false));

final _photoUploadApiProvider = Provider((ref) => ProgressPhotoUploadApi(ref.watch(apiClientProvider)));

/// The sides a photo can show: the server's name, Arabic, English.
const photoAngles = [('front', 'من قدام', 'Front'), ('side', 'من الجنب', 'Side'), ('back', 'من ورا', 'Back')];

/// The member picks a photo, says which side it shows, and it is kept on the server. Returns its
/// id, or null when nothing was added; what went wrong has been said by then.
Future<String?> addProgressPhoto(BuildContext context) async {
  final change = _PhotoChange(context);
  try {
    final file = await change.app.read(progressPhotoPickerProvider)();
    if (file == null || !context.mounted) return null;
    final angle =
        await showDialog<String>(context: context, builder: (_) => _AngleDialog(isArabic: change.isArabic));
    if (angle == null) return null;

    change.say('بنرفع الصورة...', 'Uploading the photo...', lasting: true);
    final id = await change.app.read(_photoUploadApiProvider).upload(ProgressPhotoUpload(
          bytes: await file.readAsBytes(),
          fileName: file.name,
          angle: angle,
          takenOn: DateTime.now(),
        ));
    change.done('الصورة اتحفظت', 'Photo saved');
    return id;
  } catch (e) {
    change.failed(e);
    return null;
  }
}

/// Deletes [photo] for good once the member confirms. True when it is gone.
Future<bool> deleteProgressPhoto(BuildContext context, ProgressPhotoModel photo) async {
  final change = _PhotoChange(context);
  final sure = await showDialog<bool>(context: context, builder: (_) => _DeleteDialog(isArabic: change.isArabic));
  if (sure != true) return false;
  try {
    await change.app.read(progressRepositoryProvider).deleteProgressPhoto(photo.id, userId: photo.userId);
    change.done('الصورة اتمسحت', 'Photo deleted');
    return true;
  } catch (e) {
    change.failed(e);
    return false;
  }
}

/// One change to the photos and what the member reads about it. Taken from the page before the
/// work starts, so that both still work when they leave the page meanwhile.
class _PhotoChange {
  final ProviderContainer app;
  final ScaffoldMessengerState _messenger;
  final bool isArabic;

  _PhotoChange(BuildContext context)
      : app = ProviderScope.containerOf(context, listen: false),
        _messenger = ScaffoldMessenger.of(context),
        isArabic = Localizations.localeOf(context).languageCode == 'ar';

  void say(String ar, String en, {bool lasting = false}) => _messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(isArabic ? ar : en),
      duration: lasting ? const Duration(minutes: 1) : const Duration(seconds: 4),
    ));

  /// Every page that shows the photos reads them again.
  void done(String ar, String en) {
    app
      ..invalidate(progressPhotosProvider)
      ..invalidate(progressDashboardDetailProvider)
      ..invalidate(mySuccessStoriesProvider);
    say(ar, en);
  }

  void failed(Object error) {
    final full = error is ApiException && error.errorCode == 'Progress.PhotoLimitReached';
    final text = full
        ? (isArabic
            ? 'وصلت لأقصى عدد صور في الجيم. امسح صورة قديمة من صفحة الصور وضيف الجديدة.'
            : 'You have all the photos your gym allows. Delete an old one on the Photos page, then add this one.')
        : friendlyError(error, isArabic: isArabic);
    say(text, text);
  }
}

/// Which side of the member the photo shows.
class _AngleDialog extends StatelessWidget {
  final bool isArabic;

  const _AngleDialog({required this.isArabic});

  @override
  Widget build(BuildContext context) => SimpleDialog(
        title: Text(isArabic ? 'الصورة متصورة منين؟' : 'Which side does it show?'),
        children: [
          for (final (angle, ar, en) in photoAngles)
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => Navigator.pop(context, angle),
              child: Text(isArabic ? ar : en),
            ),
        ],
      );
}

class _DeleteDialog extends StatelessWidget {
  final bool isArabic;

  const _DeleteDialog({required this.isArabic});

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(isArabic ? 'تمسح الصورة؟' : 'Delete the photo?'),
        content: Text(isArabic
            ? 'هتتمسح خالص ومش هترجع. ولو هي في قصة بعتها، القصة هتختفي كمان.'
            : 'It is gone for good. If it is in a story you sent, the story disappears too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(isArabic ? 'لأ، سيبها' : 'Keep it')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: Text(isArabic ? 'امسح' : 'Delete'),
          ),
        ],
      );
}
