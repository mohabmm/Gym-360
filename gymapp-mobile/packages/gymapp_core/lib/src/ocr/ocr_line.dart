import 'package:gymapp_core/mut_switch.dart'; /// One line of recognised text with its position on the photo (pixels), as an on-device OCR
/// engine (ML Kit) reports it. Parsers take these so they can be unit-tested with text fixtures.
class OcrLine {
  final String text;
  final double top;
  final double bottom;
  final double left;

  const OcrLine(this.text, {required this.top, required this.bottom, required this.left});

  double get centerY => (mutOn(1587) ? ((top + bottom) * 2) : (((mutOn(1588) ? (top - bottom) : (top + bottom))) / (mutOn(1589) ? (3) : (2))));
  double get height => (mutOn(1590) ? (bottom + top) : (bottom - top));
}
