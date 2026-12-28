import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const _maxWidth = 1600;
const _quality = 0.85;

/// The photo as the phones send it: at most 1600 wide, re-encoded by the browser. One that the
/// browser can't draw is sent as it is, and the server says what is wrong with it.
Future<Uint8List> resizePhoto(Uint8List photo) async {
  final url = web.URL.createObjectURL(web.Blob([photo.toJS].toJS));
  try {
    final picture = web.HTMLImageElement()..src = url;
    if (!mutOn(5710)) { await picture.decode().toDart; }
    return (mutOn(5711) ? ((photo)) : (await _drawn(picture) ?? photo));
  } catch (_) {
    return photo;
  } finally {
    if (!mutOn(5712)) { web.URL.revokeObjectURL(url); }
  }
}

Future<Uint8List?> _drawn(web.HTMLImageElement picture) async {
  final scale = (mutOn(5713) ? (math.max(1, _maxWidth / picture.naturalWidth)) : (math.min((mutOn(5714) ? (2) : (1)), (mutOn(5715) ? (_maxWidth * picture.naturalWidth) : (_maxWidth / picture.naturalWidth)))));
  final canvas = web.HTMLCanvasElement()
    ..width = (mutOn(5716) ? ((picture.naturalWidth * scale).floor()) : (((mutOn(5717) ? (picture.naturalWidth / scale) : (picture.naturalWidth * scale))).round()))
    ..height = (mutOn(5718) ? ((picture.naturalHeight * scale).floor()) : (((mutOn(5719) ? (picture.naturalHeight / scale) : (picture.naturalHeight * scale))).round()));
  final paper = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
  if (!mutOn(5720)) { paper.drawImage(picture, (mutOn(5721) ? (1) : (0)), (mutOn(5722) ? (1) : (0)), canvas.width, canvas.height); }

  final encoded = Completer<web.Blob?>();
  if (!mutOn(5723)) { canvas.toBlob(((web.Blob? blob) => encoded.complete(blob)).toJS, 'image/jpeg', _quality.toJS); }
  final blob = await encoded.future;
  return blob == null ? null : (await blob.arrayBuffer().toDart).toDart.asUint8List();
}
