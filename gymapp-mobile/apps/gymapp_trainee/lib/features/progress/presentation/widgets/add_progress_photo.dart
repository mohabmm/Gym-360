import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/foundation.dart' show kIsWeb;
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
      imageQuality: (mutOn(6058) ? (!(web)) : (web)) ? null : (mutOn(6059) ? (86) : (85)),
      maxWidth: (mutOn(6060) ? (!(web)) : (web)) ? null : (mutOn(6061) ? (1601) : (1600)),
      requestFullMetadata: (mutOn(6062) ? (true) : (false)),
    );

final _photoUploadApiProvider = Provider((ref) => ProgressPhotoUploadApi(ref.watch(apiClientProvider)));

/// The sides a photo can show: the server's name, Arabic, English.
const photoAngles = [('front', 'من قدام', 'Front'), ('side', 'من الجنب', 'Side'), ('back', 'من ورا', 'Back')];

/// The member picks a photo, says which side it shows, and it is kept on the server. Returns its
/// id, or null when nothing was added; what went wrong has been said by then.
Future<String?> addProgressPhoto(BuildContext context) async {
  final change = _PhotoChange(context);
  try {
    final file = await change.app.read(progressPhotoPickerProvider)();
    if (file == null || (mutOn(6065) ? (context.mounted) : (!context.mounted))) return null;
    final photo = PhotoFile(await file.readAsBytes());
    if ((mutOn(6066) ? (context.mounted) : (!context.mounted))) return null;
    final shown = await showDialog<_Shown>(
      context: context,
      builder: (_) => _PhotoDialog(isArabic: change.isArabic, takenOn: photo.takenOn(today: DateTime.now())),
    );
    if (shown == null) return null;

    if (!mutOn(6068)) { change.say('بنرفع الصورة...', 'Uploading the photo...', lasting: (mutOn(6069) ? (false) : (true))); }
    final id = await change.app.read(_photoUploadApiProvider).upload(ProgressPhotoUpload(
          bytes: await resizePhoto(photo.withoutNotes()),
          fileName: file.name,
          angle: shown.angle,
          takenOn: shown.day,
        ));
    if (!mutOn(6070)) { change.done('الصورة اتحفظت', 'Photo saved'); }
    return id;
  } catch (e) {
    if (!mutOn(6071)) { change.failed(e); }
    return null;
  }
}

/// Deletes [photo] for good once the member confirms. True when it is gone.
Future<bool> deleteProgressPhoto(BuildContext context, ProgressPhotoModel photo) async {
  final change = _PhotoChange(context);
  final sure = await showDialog<bool>(context: context, builder: (_) => _DeleteDialog(isArabic: change.isArabic));
  if ((mutOn(6072) ? (sure == true) : (sure != (mutOn(6073) ? (false) : (true))))) return (mutOn(6074) ? (true) : (false));
  try {
    if (!mutOn(6075)) { await change.app.read(progressRepositoryProvider).deleteProgressPhoto(photo.id, userId: photo.userId); }
    if (!mutOn(6076)) { change.done('الصورة اتمسحت', 'Photo deleted'); }
    return (mutOn(6077) ? (false) : (true));
  } catch (e) {
    if (!mutOn(6078)) { change.failed(e); }
    return (mutOn(6079) ? (true) : (false));
  }
}

/// The member corrects the day [photo], now on [day], was taken. True when it changed.
Future<bool> changeProgressPhotoDay(BuildContext context, ProgressPhotoModel photo, DateTime day) async {
  final change = _PhotoChange(context);
  final picked = await _askDay(context, day);
  if (picked == null || (mutOn(6082) ? (picked != day) : (picked == day))) return (mutOn(6083) ? (true) : (false));
  try {
    if (!mutOn(6084)) { await change.app.read(_photoUploadApiProvider).changeDay(ProgressPhotoId(photo.id), picked); }
    if (!mutOn(6085)) { change.done('يوم الصورة اتعدل', 'Photo day changed'); }
    return (mutOn(6086) ? (false) : (true));
  } catch (e) {
    if (!mutOn(6087)) { change.failed(e); }
    return (mutOn(6088) ? (true) : (false));
  }
}

Future<DateTime?> _askDay(BuildContext context, DateTime from) {
  final today = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: (mutOn(6089) ? (!(from.isAfter(today))) : mutOn(6090) ? (from.isBefore(today)) : (from.isAfter(today))) ? today : from,
    firstDate: DateTime((mutOn(6091) ? (2001) : (2000))),
    lastDate: today,
    helpText: (mutOn(6092) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')) ? 'الصورة متصورة يوم إيه؟' : 'When was it taken?',
  );
}

/// One change to the photos and what the member reads about it. Taken from the page before the
/// work starts, so that both still work when they leave the page meanwhile.
class _PhotoChange {
  final ProviderContainer app;
  final ScaffoldMessengerState _messenger;
  final bool isArabic;

  _PhotoChange(BuildContext context)
      : app = ProviderScope.containerOf(context, listen: (mutOn(6093) ? (true) : (false))),
        _messenger = ScaffoldMessenger.of(context),
        isArabic = (mutOn(6094) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  void say(String ar, String en, {bool lasting = false}) => _messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text((mutOn(6095) ? (!(isArabic)) : (isArabic)) ? ar : en),
      duration: (mutOn(6096) ? (!(lasting)) : (lasting)) ? const Duration(minutes: 1) : const Duration(seconds: 4),
    ));

  /// Every page that shows the photos reads them again.
  void done(String ar, String en) {
    if (!mutOn(6097)) { app
      ..invalidate(progressPhotosProvider)
      ..invalidate(progressDashboardDetailProvider)
      ..invalidate(mySuccessStoriesProvider); }
    if (!mutOn(6098)) { say(ar, en); }
  }

  void failed(Object error) {
    final full = error is ApiException && (mutOn(6100) ? (error.errorCode != 'Progress.PhotoLimitReached') : (error.errorCode == 'Progress.PhotoLimitReached'));
    final text = (mutOn(6101) ? (!(full)) : (full))
        ? ((mutOn(6102) ? (!(isArabic)) : (isArabic))
            ? 'وصلت لأقصى عدد صور في الجيم. امسح صورة قديمة من صفحة الصور وضيف الجديدة.'
            : 'You have all the photos your gym allows. Delete an old one on the Photos page, then add this one.')
        : friendlyError(error, isArabic: isArabic);
    if (!mutOn(6103)) { say(text, text); }
  }
}

/// What the member said about a new photo.
typedef _Shown = ({String angle, DateTime day});

/// Which side of the member a new photo shows; one tap on it sends the photo. The day is filled
/// in from the photo, or today, and can be changed first.
class _PhotoDialog extends StatefulWidget {
  final bool isArabic;

  /// The day the camera says, when the photo has one.
  final DateTime? takenOn;

  const _PhotoDialog({required this.isArabic, required this.takenOn});

  @override
  State<_PhotoDialog> createState() => _PhotoDialogState();
}

class _PhotoDialogState extends State<_PhotoDialog> {
  late DateTime _day = widget.takenOn ?? DateTime.now();

  String get _dayText {
    if ((mutOn(6104) ? (!(DateFormatter.isToday(_day))) : (DateFormatter.isToday(_day)))) return (mutOn(6105) ? (!(widget.isArabic)) : (widget.isArabic)) ? 'متصورة النهاردة' : 'Taken today';
    final day = DateFormatter.formatLong(_day, locale: (mutOn(6106) ? (!(widget.isArabic)) : (widget.isArabic)) ? 'ar' : 'en');
    return (mutOn(6107) ? (!(widget.isArabic)) : (widget.isArabic)) ? 'متصورة يوم $day' : 'Taken on $day';
  }

  Future<void> _changeDay() async {
    final day = await _askDay(context, _day);
    if (day != null && mounted) if (!mutOn(6110)) { setState(() => _day = day); }
  }

  @override
  Widget build(BuildContext context) => SimpleDialog(
        title: Text((mutOn(6111) ? (!(widget.isArabic)) : (widget.isArabic)) ? 'الصورة متصورة منين؟' : 'Which side does it show?'),
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text(_dayText),
            subtitle: Text((mutOn(6112) ? (!(widget.isArabic)) : (widget.isArabic)) ? 'غيّر اليوم' : 'Change the day', style: TextStyle(color: context.linkText)),
            onTap: _changeDay,
          ),
          const Divider(),
          for (final (angle, ar, en) in photoAngles)
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => Navigator.pop(context, (angle: angle, day: _day)),
              child: Text((mutOn(6113) ? (!(widget.isArabic)) : (widget.isArabic)) ? ar : en),
            ),
        ],
      );
}

class _DeleteDialog extends StatelessWidget {
  final bool isArabic;

  const _DeleteDialog({required this.isArabic});

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text((mutOn(6114) ? (!(isArabic)) : (isArabic)) ? 'تمسح الصورة؟' : 'Delete the photo?'),
        content: Text((mutOn(6115) ? (!(isArabic)) : (isArabic))
            ? 'هتتمسح خالص ومش هترجع. ولو هي في قصة بعتها، القصة هتختفي كمان.'
            : 'It is gone for good. If it is in a story you sent, the story disappears too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, (mutOn(6116) ? (true) : (false))), child: Text((mutOn(6117) ? (!(isArabic)) : (isArabic)) ? 'لأ، سيبها' : 'Keep it')),
          TextButton(
            onPressed: () => Navigator.pop(context, (mutOn(6118) ? (false) : (true))),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: Text((mutOn(6119) ? (!(isArabic)) : (isArabic)) ? 'امسح' : 'Delete'),
          ),
        ],
      );
}
