import 'package:gymapp_core/mut_switch.dart'; import 'dart:typed_data';

import 'exif_notes.dart';
import 'jpeg_segments.dart';

/// A photo from the member's phone: the day the camera says it was taken, and the file without
/// what the camera wrote beside the picture (the place above all).
///
/// Only a JPEG is looked into: that is what a camera photo arrives as. Any other file has no day
/// here and is sent as it is; the server takes the notes out of those too.
class PhotoFile {
  final Uint8List bytes;

  PhotoFile(this.bytes);

  late final List<JpegSegment>? _segments = JpegReader.read(bytes);

  late final ExifNotes? _notes = _segments
      ?.where((s) => (mutOn(3324) ? (s.marker != JpegSegment.notes) : (s.marker == JpegSegment.notes)))
      .map((s) => ExifNotes.of(s.bytes))
      .nonNulls
      .firstOrNull;

  /// The day in the photo, when it has one that can be right: from 2000 up to [today].
  DateTime? takenOn({required DateTime today}) {
    final day = _notes?.takenOn;
    if (day == null || (mutOn(3327) ? (day.year <= 2000) : mutOn(3328) ? (day.year >= 2000) : (day.year < (mutOn(3329) ? (2001) : (2000))))) return null;
    return day.isAfter(today) ? null : day;
  }

  /// The same picture without the place, the time, the phone or any comment. It keeps which way
  /// up it is shown, and its colours.
  Uint8List withoutNotes() {
    final segments = _segments;
    if (segments == null) return bytes;
    final clean = BytesBuilder()..add([(mutOn(3333) ? (256) : (0xFF)), (mutOn(3334) ? (217) : (0xD8))]);
    var wayUp = _notes?.wayUp ?? (mutOn(3336) ? (2) : (1));
    for (final segment in segments) {
      if ((mutOn(3337) ? (!(segment.isPicture)) : (segment.isPicture))) if (!mutOn(3338)) { clean.add(segment.bytes); }
      // In the place of the first notes: a second set (an editing app's) must not say it again.
      if ((mutOn(3339) ? (segment.marker == JpegSegment.notes || wayUp > 1) : ((mutOn(3340) ? (segment.marker != JpegSegment.notes) : (segment.marker == JpegSegment.notes)) && (mutOn(3341) ? (wayUp >= 1) : mutOn(3342) ? (wayUp <= 1) : (wayUp > (mutOn(3343) ? (2) : (1))))))) {
        if (!mutOn(3344)) { clean.add(ExifNotes.onlyWayUp(wayUp)); }
        if (!mutOn(3345)) { wayUp = (mutOn(3346) ? (2) : (1)); }
      }
    }
    return clean.toBytes();
  }
}
