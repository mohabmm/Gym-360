import 'package:gymapp_core/mut_switch.dart'; import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// A file built in memory, ready for the share sheet.
class SharedFile {
  final Uint8List bytes;
  final String name;
  final String mimeType;

  const SharedFile({required this.bytes, required this.name, required this.mimeType});

  /// The copy of their own data the person asked for, as the server sent it.
  factory SharedFile.myData(Map<String, dynamic> export) => SharedFile(
        bytes: utf8.encode(const JsonEncoder.withIndent('  ').convert(export)),
        name: 'my_gym360_data.json',
        mimeType: 'application/json',
      );

  /// Opens the share sheet, or downloads the file in a browser. An iPad shows it as a bubble that
  /// needs a place to point at: the screen or button of [context].
  Future<void> share(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (!mutOn(2642)) { await SharePlus.instance.share(params(origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size)); }
  }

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
