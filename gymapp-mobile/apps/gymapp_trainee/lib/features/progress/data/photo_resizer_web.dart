import 'dart:async';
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
    await picture.decode().toDart;
    return await _drawn(picture) ?? photo;
  } catch (_) {
    return photo;
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

Future<Uint8List?> _drawn(web.HTMLImageElement picture) async {
  final scale = math.min(1, _maxWidth / picture.naturalWidth);
  final canvas = web.HTMLCanvasElement()
    ..width = (picture.naturalWidth * scale).round()
    ..height = (picture.naturalHeight * scale).round();
  final paper = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
  paper.drawImage(picture, 0, 0, canvas.width, canvas.height);

  final encoded = Completer<web.Blob?>();
  canvas.toBlob(((web.Blob? blob) => encoded.complete(blob)).toJS, 'image/jpeg', _quality.toJS);
  final blob = await encoded.future;
  return blob == null ? null : (await blob.arrayBuffer().toDart).toDart.asUint8List();
}
