import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/providers.dart';
import '../../data/models/progress_photo_upload.dart';
import '../../data/photo_resizer.dart' if (dart.library.js_interop) '../../data/photo_resizer_web.dart';
import '../providers/progress_providers.dart';
import '../providers/success_story_providers.dart';

/// Picks a photo from the member's gallery; replaced in tests.
final progressPhotoPickerProvider = Provider<Future<XFile?> Function()>((ref) => () => pickProgressPhoto(ImagePicker()));

/// On a phone the photo comes resized and re-encoded, for a smaller upload, with the camera's
/// notes still in it. A browser loses them when it resizes, so there it comes as it is and
/// [resizePhoto] does it once they are read. Without the full metadata an iPhone does not have to
/// allow the app into the whole library first.
Future<XFile?> pickProgressPhoto(ImagePicker gallery, {bool web = kIsWeb}) => gallery.pickImage(
      source: ImageSource.gallery,
      imageQuality: web ? null : 85,
      maxWidth: web ? null : 1600,
      requestFullMetadata: false,
    );

final _photoUploadApiProvider = Provider((ref) => ProgressPhotoUploadApi(ref.watch(apiClientProvider)));

/// The sides a photo can show: the server's name, Arabic, English.
const photoAngles = [('front', 'من قدام', 'Front'), ('side', 'من الجنب', 'Side'), ('back', 'من ورا', 'Back')];

/// The member picks a photo, says which side it shows, and it is kept on the server. Returns its
/// id, or null when nothing was added; what went wrong has been said by then. With [isOld], for a
/// photo from before, a photo that does not know its own day is not taken to be of today.
Future<String?> addProgressPhoto(BuildContext context, {bool isOld = false}) async {
  final change = _PhotoChange(context);
  try {
    final file = await change.app.read(progressPhotoPickerProvider)();
    if (file == null || !context.mounted) return null;
    final photo = PhotoFile(await file.readAsBytes());
    if (!context.mounted) return null;
    final shown = await showDialog<_Shown>(
      context: context,
      builder: (_) => _PhotoDialog(
        isArabic: change.isArabic,
        day: photo.takenOn(today: DateTime.now()) ?? (isOld ? null : DateTime.now()),
      ),
    );
    if (shown == null) return null;

    change.say('بنرفع الصورة...', 'Uploading the photo...', lasting: true);
    final id = await change.app.read(_photoUploadApiProvider).upload(ProgressPhotoUpload(
          bytes: await resizePhoto(photo.withoutNotes()),
          fileName: file.name,
          angle: shown.angle,
          takenOn: shown.day,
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

/// The member corrects the day [photo], now on [day], was taken. True when it changed.
Future<bool> changeProgressPhotoDay(BuildContext context, ProgressPhotoModel photo, DateTime day) async {
  final change = _PhotoChange(context);
  final picked = await _askDay(context, day);
  if (picked == null || picked == day) return false;
  try {
    await change.app.read(_photoUploadApiProvider).changeDay(ProgressPhotoId(photo.id), picked);
    change.done('يوم الصورة اتعدل', 'Photo day changed');
    return true;
  } catch (e) {
    change.failed(e);
    return false;
  }
}

Future<DateTime?> _askDay(BuildContext context, DateTime? day) {
  final today = DateTime.now();
  final from = day ?? today;
  return showDatePicker(
    context: context,
    initialDate: from.isAfter(today) ? today : from,
    firstDate: DateTime(2000),
    lastDate: today,
    helpText: Localizations.localeOf(context).languageCode == 'ar' ? 'الصورة متصورة يوم إيه؟' : 'When was it taken?',
  );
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

/// What the member said about a new photo.
typedef _Shown = ({String angle, DateTime day});

/// Which side of the member a new photo shows; one tap on it sends the photo. The day is filled
/// in from the photo, or today, and can be changed first; when it is not known, it is asked for.
class _PhotoDialog extends StatefulWidget {
  final bool isArabic;

  /// The day it is of, as far as we know.
  final DateTime? day;

  const _PhotoDialog({required this.isArabic, required this.day});

  @override
  State<_PhotoDialog> createState() => _PhotoDialogState();
}

class _PhotoDialogState extends State<_PhotoDialog> {
  late DateTime? _day = widget.day;

  String get _dayText {
    final known = _day;
    if (known == null) return widget.isArabic ? 'اتصورت يوم إيه؟' : 'When was it taken?';
    if (DateFormatter.isToday(known)) return widget.isArabic ? 'متصورة النهارده' : 'Taken today';
    final day = DateFormatter.formatLong(known, locale: widget.isArabic ? 'ar' : 'en');
    return widget.isArabic ? 'متصورة يوم $day' : 'Taken on $day';
  }

  Future<void> _changeDay() async {
    final day = await _askDay(context, _day);
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _choose(String angle) async {
    if (_day == null) await _changeDay();
    final day = _day;
    if (day != null && mounted) Navigator.pop(context, (angle: angle, day: day));
  }

  String get _dayHint {
    if (_day == null) return widget.isArabic ? 'اختار اليوم' : 'Pick the day';
    return widget.isArabic ? 'غيّر اليوم' : 'Change the day';
  }

  @override
  Widget build(BuildContext context) => SimpleDialog(
        title: Text(widget.isArabic ? 'الصورة متصورة منين؟' : 'Which side does it show?'),
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text(_dayText),
            subtitle: Text(_dayHint, style: TextStyle(color: context.linkText)),
            onTap: _changeDay,
          ),
          const Divider(),
          for (final (angle, ar, en) in photoAngles)
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => _choose(angle),
              child: Text(widget.isArabic ? ar : en),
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
