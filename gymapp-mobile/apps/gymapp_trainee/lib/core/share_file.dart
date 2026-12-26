import 'dart:typed_data';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

/// A file built in memory, ready for the share sheet.
class SharedFile {
  final Uint8List bytes;
  final String name;
  final String mimeType;

  const SharedFile({required this.bytes, required this.name, required this.mimeType});

  /// What the share plugin gets. The file is handed over as bytes, never written with `dart:io`:
  /// the web link has no file system, so a temp file there failed before anything was shared.
  /// Phones get the share sheet as before; a browser shares the file or downloads it.
  ShareParams params({String? text, Rect? origin}) => ShareParams(
        files: [XFile.fromData(bytes, mimeType: mimeType, name: name)],
        fileNameOverrides: [name],
        text: text,
        sharePositionOrigin: origin,
      );
}
