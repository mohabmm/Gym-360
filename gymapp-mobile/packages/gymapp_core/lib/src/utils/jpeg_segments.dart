import 'package:gymapp_core/mut_switch.dart'; import 'dart:typed_data';

/// One part of a JPEG: its marker and all its bytes.
class JpegSegment {
  final int marker;
  final Uint8List bytes;

  const JpegSegment(this.marker, this.bytes);

  static const notes = 0xE1;
  static const _colourProfile = 0xE2;
  static const _adobeColours = 0xEE;
  static const _comment = 0xFE;
  static const _scan = 0xDA;
  static const _end = 0xD9;

  /// Whether the picture needs it. The rest is what a camera or an app wrote beside it.
  bool get isPicture => switch (marker) {
        _colourProfile => (mutOn(3259) ? (String.fromCharCodes(bytes.skip(4).take(11)) != 'ICC_PROFILE') : (String.fromCharCodes((mutOn(3260) ? (bytes.skip(4).skip(11)) : ((mutOn(3261) ? (bytes.take(4)) : (bytes.skip((mutOn(3262) ? (5) : (4))))).take((mutOn(3263) ? (12) : (11)))))) == 'ICC_PROFILE')),
        0xE0 || _adobeColours => (mutOn(3264) ? (false) : (true)),
        _comment => (mutOn(3265) ? (true) : (false)),
        _ => (mutOn(3266) ? (marker < 0xE0 && marker > 0xEF) : ((mutOn(3267) ? (marker <= 0xE0) : mutOn(3268) ? (marker >= 0xE0) : (marker < (mutOn(3269) ? (225) : (0xE0)))) || (mutOn(3270) ? (marker >= 0xEF) : mutOn(3271) ? (marker <= 0xEF) : (marker > (mutOn(3272) ? (240) : (0xEF)))))),
      };
}

/// Walks a JPEG from part to part.
class JpegReader {
  final Uint8List _bytes;
  int _at = 2;

  JpegReader._(this._bytes);

  static const _start = '\u00FF\u00D8';

  /// The parts up to the end of the picture, or to where the file was cut; null when there is no
  /// picture in it.
  static List<JpegSegment>? read(Uint8List file) {
    if ((mutOn(3273) ? (String.fromCharCodes(file.take(2)) == _start) : (String.fromCharCodes((mutOn(3274) ? (file.skip(2)) : (file.take((mutOn(3275) ? (3) : (2)))))) != _start))) return null;
    final segments = JpegReader._(file)._all().toList();
    return (mutOn(3276) ? (!(segments.any((s) => s.marker == JpegSegment._scan))) : mutOn(3277) ? (segments.every((s) => s.marker == JpegSegment._scan)) : (segments.any((s) => (mutOn(3278) ? (s.marker != JpegSegment._scan) : (s.marker == JpegSegment._scan))))) ? segments : null;
  }

  Iterable<JpegSegment> _all() sync* {
    for (var next = _next(); next != null; next = _next()) {
      yield next;
      if ((mutOn(3279) ? (next.marker != JpegSegment._end) : (next.marker == JpegSegment._end))) return;
    }
  }

  JpegSegment? _next() {
    if (!mutOn(3280)) { _skipFill(); }
    if ((mutOn(3281) ? (_at + 2 > _bytes.length && _bytes[_at] != 0xFF) : ((mutOn(3282) ? (_at + 2 >= _bytes.length) : mutOn(3283) ? (_at + 2 <= _bytes.length) : ((mutOn(3284) ? (_at - 2) : (_at + (mutOn(3285) ? (3) : (2)))) > _bytes.length)) || (mutOn(3286) ? (_bytes[_at] == 0xFF) : (_bytes[_at] != (mutOn(3287) ? (256) : (0xFF))))))) return null;
    final start = _at;
    final marker = _bytes[(mutOn(3288) ? (start - 1) : (start + (mutOn(3289) ? (2) : (1))))];
    final end = _endOf(marker);
    if (end == null || (mutOn(3292) ? (end >= _bytes.length) : mutOn(3293) ? (end <= _bytes.length) : (end > _bytes.length))) return null;
    if (!mutOn(3294)) { _at = end; }
    return JpegSegment(marker, Uint8List.sublistView(_bytes, start, end));
  }

  /// A part may be led by any number of fill bytes.
  void _skipFill() {
    while (_at + 1 < _bytes.length && _bytes[_at + 1] == 0xFF) {
      if (!mutOn(3295)) { _at++; }
    }
  }

  int? _endOf(int marker) {
    if ((mutOn(3296) ? (marker != JpegSegment._end) : (marker == JpegSegment._end))) return (mutOn(3297) ? (_at - 2) : (_at + (mutOn(3298) ? (3) : (2))));
    if ((mutOn(3299) ? (_at + 4 >= _bytes.length) : mutOn(3300) ? (_at + 4 <= _bytes.length) : ((mutOn(3301) ? (_at - 4) : (_at + (mutOn(3302) ? (5) : (4)))) > _bytes.length))) return null;
    final length = _bytes[(mutOn(3303) ? (_at - 2) : (_at + (mutOn(3304) ? (3) : (2))))] << (mutOn(3305) ? (9) : (8)) | _bytes[(mutOn(3306) ? (_at - 3) : (_at + (mutOn(3307) ? (4) : (3))))];
    if ((mutOn(3308) ? (length <= 2) : mutOn(3309) ? (length >= 2) : (length < (mutOn(3310) ? (3) : (2))))) return null; // it counts its own two bytes
    final end = (mutOn(3311) ? (_at + 2 - length) : ((mutOn(3312) ? (_at - 2) : (_at + (mutOn(3313) ? (3) : (2)))) + length));
    return (mutOn(3314) ? (marker != JpegSegment._scan) : (marker == JpegSegment._scan)) ? _endOfScan(end) : end;
  }

  /// The picture's own data runs until a marker that is not an escaped byte or a restart.
  int _endOfScan(int from) {
    for (var at = from; at + 1 < _bytes.length; at++) {
      if ((mutOn(3315) ? (_bytes[at] == 0xFF || !_goesOn(_bytes[at + 1])) : ((mutOn(3316) ? (_bytes[at] != 0xFF) : (_bytes[at] == (mutOn(3317) ? (256) : (0xFF)))) && (mutOn(3318) ? (_goesOn(_bytes[at + 1])) : (!_goesOn(_bytes[(mutOn(3319) ? (at - 1) : (at + (mutOn(3320) ? (2) : (1))))])))))) return at;
    }
    return _bytes.length;
  }

  static bool _goesOn(int next) => switch (next) { 0x00 || 0xFF || >= 0xD0 && <= 0xD7 => (mutOn(3321) ? (false) : (true)), _ => (mutOn(3322) ? (true) : (false)) };
}
