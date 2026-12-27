import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/providers.dart';
import '../../data/models/progress_photo_upload.dart';
import '../providers/progress_providers.dart';

/// Picks a photo from the member's gallery; replaced in tests. Resized and re-encoded on the
/// phone, for a smaller upload. Without the full metadata an iPhone does not have to allow the
/// app into the whole photo library first.
final progressPhotoPickerProvider = Provider<Future<XFile?> Function()>((ref) => () => ImagePicker()
    .pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600, requestFullMetadata: false));

final _photoUploadApiProvider = Provider((ref) => ProgressPhotoUploadApi(ref.watch(apiClientProvider)));

/// The member picks a photo, says which side it shows, and it is kept on the server. Every screen
/// that shows the photos then reads them again; what went wrong is said where they are.
Future<void> addProgressPhoto(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  try {
    final file = await ref.read(progressPhotoPickerProvider)();
    if (file == null || !context.mounted) return;
    final angle = await showDialog<String>(context: context, builder: (_) => _AngleDialog(isArabic: isArabic));
    if (angle == null || !context.mounted) return;

    messenger.showSnackBar(SnackBar(
      content: Text(isArabic ? 'بنرفع الصورة...' : 'Uploading the photo...'),
      duration: const Duration(minutes: 1),
    ));
    await ref.read(_photoUploadApiProvider).upload(ProgressPhotoUpload(
          bytes: await file.readAsBytes(),
          fileName: file.name,
          angle: angle,
          takenOn: DateTime.now(),
        ));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(isArabic ? 'الصورة اتحفظت' : 'Photo saved')));
    if (!context.mounted) return;
    ref.invalidate(progressPhotosProvider);
    ref.invalidate(progressDashboardDetailProvider);
  } catch (e) {
    messenger.hideCurrentSnackBar();
    if (context.mounted) showFriendlyError(context, e);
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
          for (final (angle, ar, en) in const [
            ('front', 'أمامية', 'Front'),
            ('side', 'جانبية', 'Side'),
            ('back', 'خلفية', 'Back'),
          ])
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => Navigator.pop(context, angle),
              child: Text(isArabic ? ar : en),
            ),
        ],
      );
}
