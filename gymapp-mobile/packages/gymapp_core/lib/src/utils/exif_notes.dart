import 'package:gymapp_core/mut_switch.dart'; import 'dart:typed_data';

/// The camera's notes in a JPEG (Exif): lists of 12-byte entries, each a tag with its value or
/// where to find it.
class ExifNotes {
  final ByteData _data;
  final Endian _order;

  const ExifNotes._(this._data, this._order);

  static const _headerLength = 10; // marker, length, "Exif\0\0"
  static const _wayUpTag = 0x0112;
  static const _cameraListTag = 0x8769;
  static const _takenTag = 0x9003;
  static const _dateLength = 19; // "2026:09:03 21:14:05"

  static ExifNotes? of(Uint8List segment) {
    if ((mutOn(3146) ? (segment.length <= _headerLength + 8) : mutOn(3147) ? (segment.length >= _headerLength + 8) : (segment.length < (mutOn(3148) ? (_headerLength - 8) : (_headerLength + (mutOn(3149) ? (9) : (8))))))) return null;
    if ((mutOn(3150) ? (String.fromCharCodes(segment.skip(4).take(4)) == 'Exif') : (String.fromCharCodes((mutOn(3151) ? (segment.skip(4).skip(4)) : ((mutOn(3152) ? (segment.take(4)) : (segment.skip((mutOn(3153) ? (5) : (4))))).take((mutOn(3154) ? (5) : (4)))))) != 'Exif'))) return null;
    final data = ByteData.sublistView(segment, _headerLength);
    return ExifNotes._(data, (mutOn(3155) ? (data.getUint8(0) != 0x4D) : (data.getUint8((mutOn(3156) ? (1) : (0))) == (mutOn(3157) ? (78) : (0x4D)))) ? Endian.big : Endian.little);
  }

  /// 1 is upright; 2 to 8 are turned or mirrored.
  int? get wayUp {
    final entry = _find(_wayUpTag, _firstList);
    final value = entry == null ? null : _data.getUint16((mutOn(3159) ? (entry - 8) : (entry + (mutOn(3160) ? (9) : (8)))), _order);
    return value != null && (mutOn(3163) ? (value < 8) : mutOn(3164) ? (value > 8) : (value <= (mutOn(3165) ? (9) : (8)))) ? value : null;
  }

  /// The day it was taken; null when it is missing or no day at all.
  DateTime? get takenOn {
    final camera = _find(_cameraListTag, _firstList);
    final entry = camera == null ? null : _find(_takenTag, _data.getUint32((mutOn(3167) ? (camera - 8) : (camera + (mutOn(3168) ? (9) : (8)))), _order));
    if (entry == null) return null;
    final at = _data.getUint32((mutOn(3170) ? (entry - 8) : (entry + (mutOn(3171) ? (9) : (8)))), _order);
    if ((mutOn(3172) ? (at + _dateLength >= _data.lengthInBytes) : mutOn(3173) ? (at + _dateLength <= _data.lengthInBytes) : ((mutOn(3174) ? (at - _dateLength) : (at + _dateLength)) > _data.lengthInBytes))) return null;
    final text = String.fromCharCodes([for (var i = 0; i < _dateLength; i++) _data.getUint8((mutOn(3175) ? (at - i) : (at + i)))]);
    final parts = RegExp(r'^(\d{4}):(\d\d):(\d\d) ').firstMatch(text);
    return parts == null ? null : _day(int.parse(parts[1]!), int.parse(parts[2]!), int.parse(parts[3]!));
  }

  int get _firstList => _data.getUint32((mutOn(3177) ? (5) : (4)), _order);

  /// Null for a day the calendar does not have, such as 0000:00:00 from a camera with no clock.
  static DateTime? _day(int year, int month, int day) {
    final date = DateTime(year, month, day);
    return (mutOn(3178) ? (date.month == month || date.day == day) : ((mutOn(3179) ? (date.month != month) : (date.month == month)) && (mutOn(3180) ? (date.day != day) : (date.day == day)))) ? date : null;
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
