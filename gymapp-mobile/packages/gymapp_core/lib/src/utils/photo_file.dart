import 'dart:typed_data';

/// A photo from the member's phone: the day the camera says it was taken, and the file without
/// what the camera wrote beside the picture (the place above all).
///
/// Only a JPEG is looked into: that is what a camera photo arrives as. Any other file has no day
/// here and is sent as it is; the server takes the notes out of those too.
class PhotoFile {
  final Uint8List bytes;

  PhotoFile(this.bytes);

  static const _exif = 0xE1;
  static const _colourProfile = 0xE2;
  static const _adobeColours = 0xEE;
  static const _comment = 0xFE;
  static const _scan = 0xDA;
  static const _end = 0xD9;

  /// The JPEG's segments up to the end of the picture, or to where the file was cut; null when
  /// there is no picture in it.
  late final List<Uint8List>? _segments = _read();

  /// The day in the photo, when it has one that can be right: from 2000 up to [today].
  DateTime? takenOn({required DateTime today}) {
    final taken = _notes?.takenAt;
    if (taken == null || taken.year < 2000) return null;
    final day = DateTime(taken.year, taken.month, taken.day);
    return day.isAfter(today) ? null : day;
  }

  /// The same picture without the place, the time, the phone or any comment. It keeps which way
  /// up it is shown, and its colours.
  Uint8List withoutNotes() {
    final segments = _segments;
    if (segments == null) return bytes;
    final clean = BytesBuilder()..add([0xFF, 0xD8]);
    var wayUp = _notes?.wayUp ?? 1;
    for (final segment in segments) {
      if (_isPicture(segment)) clean.add(segment);
      // In the place of the first notes: a second set (an editing app's) must not say it again.
      if (segment[1] == _exif && wayUp > 1) {
        clean.add(_ExifNotes.onlyWayUp(wayUp));
        wayUp = 1;
      }
    }
    return clean.toBytes();
  }

  late final _ExifNotes? _notes = _segments?.where((s) => s[1] == _exif).map(_ExifNotes.of).nonNulls.firstOrNull;

  static bool _isPicture(Uint8List segment) => switch (segment[1]) {
        _colourProfile => String.fromCharCodes(segment.skip(4).take(11)) == 'ICC_PROFILE',
        0xE0 || _adobeColours => true,
        _comment => false,
        final marker => marker < 0xE0 || marker > 0xEF,
      };

  List<Uint8List>? _read() {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
    final segments = <Uint8List>[];
    var at = 2;
    while (at + 2 <= bytes.length && bytes[at] == 0xFF) {
      if (bytes[at + 1] == 0xFF) {
        at++; // a segment may be led by any number of fill bytes
        continue;
      }
      final end = _endOf(at);
      if (end == null || end > bytes.length) break;
      segments.add(Uint8List.sublistView(bytes, at, end));
      if (bytes[at + 1] == _end) break;
      at = end;
    }
    return segments.any((s) => s[1] == _scan) ? segments : null;
  }

  int? _endOf(int at) {
    if (bytes[at + 1] == _end) return at + 2;
    if (at + 4 > bytes.length) return null;
    final length = bytes[at + 2] << 8 | bytes[at + 3];
    if (length < 2) return null; // it counts its own two bytes
    final end = at + 2 + length;
    return bytes[at + 1] == _scan ? _endOfScan(end) : end;
  }

  /// The picture's own data runs until a marker that is not an escaped byte or a restart.
  int _endOfScan(int from) {
    for (var at = from; at + 1 < bytes.length; at++) {
      if (bytes[at] != 0xFF) continue;
      final next = bytes[at + 1];
      final goesOn = next == 0x00 || next == 0xFF || (next >= 0xD0 && next <= 0xD7);
      if (!goesOn) return at;
    }
    return bytes.length;
  }
}

/// The camera's notes in a JPEG (Exif): lists of 12-byte entries, each a tag with its value or
/// where to find it.
class _ExifNotes {
  final ByteData _data;
  final Endian _order;

  const _ExifNotes._(this._data, this._order);

  static const _headerLength = 10; // marker, length, "Exif\0\0"
  static const _wayUpTag = 0x0112;
  static const _cameraListTag = 0x8769;
  static const _takenTag = 0x9003;
  static const _dateLength = 19; // "2026:09:03 21:14:05"

  static _ExifNotes? of(Uint8List segment) {
    if (segment.length < _headerLength + 8) return null;
    if (String.fromCharCodes(segment.skip(4).take(4)) != 'Exif') return null;
    final data = ByteData.sublistView(segment, _headerLength);
    return _ExifNotes._(data, data.getUint8(0) == 0x4D ? Endian.big : Endian.little);
  }

  /// 1 is upright; 2 to 8 are turned or mirrored.
  int? get wayUp {
    final entry = _find(_wayUpTag, _firstList);
    final value = entry == null ? null : _data.getUint16(entry + 8, _order);
    return value != null && value <= 8 ? value : null;
  }

  DateTime? get takenAt {
    final camera = _find(_cameraListTag, _firstList);
    final entry = camera == null ? null : _find(_takenTag, _data.getUint32(camera + 8, _order));
    if (entry == null) return null;
    final at = _data.getUint32(entry + 8, _order);
    if (at + _dateLength > _data.lengthInBytes) return null;
    final text = String.fromCharCodes([for (var i = 0; i < _dateLength; i++) _data.getUint8(at + i)]);
    final parts = RegExp(r'^(\d{4}):(\d\d):(\d\d) ').firstMatch(text);
    return parts == null ? null : _day(int.parse(parts[1]!), int.parse(parts[2]!), int.parse(parts[3]!));
  }

  int get _firstList => _data.getUint32(4, _order);

  /// Null for a day the calendar does not have, such as 0000:00:00 from a camera with no clock.
  static DateTime? _day(int year, int month, int day) {
    final date = DateTime(year, month, day);
    return date.month == month && date.day == day ? date : null;
  }

  /// Where the entry of [tag] starts in the list at [list].
  int? _find(int tag, int list) {
    if (list + 2 > _data.lengthInBytes) return null;
    final count = _data.getUint16(list, _order);
    for (var i = 0; i < count; i++) {
      final entry = list + 2 + i * 12;
      if (entry + 12 > _data.lengthInBytes) return null;
      if (_data.getUint16(entry, _order) == tag) return entry;
    }
    return null;
  }

  static Uint8List onlyWayUp(int wayUp) => Uint8List.fromList([
        0xFF, 0xE1, 0x00, 0x22, ...'Exif\u0000\u0000MM\u0000*'.codeUnits, 0, 0, 0, 8, //
        0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, wayUp, 0, 0, 0, 0, 0, 0,
      ]);
}
