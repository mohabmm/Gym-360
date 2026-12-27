import 'dart:typed_data';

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
        _colourProfile => String.fromCharCodes(bytes.skip(4).take(11)) == 'ICC_PROFILE',
        0xE0 || _adobeColours => true,
        _comment => false,
        _ => marker < 0xE0 || marker > 0xEF,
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
    if (String.fromCharCodes(file.take(2)) != _start) return null;
    final segments = JpegReader._(file)._all().toList();
    return segments.any((s) => s.marker == JpegSegment._scan) ? segments : null;
  }

  Iterable<JpegSegment> _all() sync* {
    for (var next = _next(); next != null; next = _next()) {
      yield next;
      if (next.marker == JpegSegment._end) return;
    }
  }

  JpegSegment? _next() {
    _skipFill();
    if (_at + 2 > _bytes.length || _bytes[_at] != 0xFF) return null;
    final start = _at;
    final marker = _bytes[start + 1];
    final end = _endOf(marker);
    if (end == null || end > _bytes.length) return null;
    _at = end;
    return JpegSegment(marker, Uint8List.sublistView(_bytes, start, end));
  }

  /// A part may be led by any number of fill bytes.
  void _skipFill() {
    while (_at + 1 < _bytes.length && _bytes[_at + 1] == 0xFF) {
      _at++;
    }
  }

  int? _endOf(int marker) {
    if (marker == JpegSegment._end) return _at + 2;
    if (_at + 4 > _bytes.length) return null;
    final length = _bytes[_at + 2] << 8 | _bytes[_at + 3];
    if (length < 2) return null; // it counts its own two bytes
    final end = _at + 2 + length;
    return marker == JpegSegment._scan ? _endOfScan(end) : end;
  }

  /// The picture's own data runs until a marker that is not an escaped byte or a restart.
  int _endOfScan(int from) {
    for (var at = from; at + 1 < _bytes.length; at++) {
      if (_bytes[at] == 0xFF && !_goesOn(_bytes[at + 1])) return at;
    }
    return _bytes.length;
  }

  static bool _goesOn(int next) => switch (next) { 0x00 || 0xFF || >= 0xD0 && <= 0xD7 => true, _ => false };
}
