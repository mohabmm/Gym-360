import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:gymapp_core/gymapp_core.dart' show OcrLine;
import 'package:image_picker/image_picker.dart';

import 'package_sheet_parser.dart';

/// Reads the PT packages off a photo of the gym's price sheet. On-device only: the photo never
/// leaves the phone.
abstract interface class PackageSheetReader {
  Future<List<ScannedPackage>> read(String imagePath);
}

/// Google ML Kit, Latin script: price sheets print counts, prices and "Sessions / L.E / Days"
/// in Latin letters and digits. Arabic words are not read; staff fix any row on the review screen.
class MlKitPackageSheetReader implements PackageSheetReader {
  final PackageSheetParser _parser;

  const MlKitPackageSheetReader([this._parser = const PackageSheetParser()]);

  @override
  Future<List<ScannedPackage>> read(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final text = await recognizer.processImage(InputImage.fromFilePath(imagePath));
      return _parser.parse([
        for (final block in text.blocks)
          for (final line in block.lines)
            OcrLine(line.text, top: line.boundingBox.top, bottom: line.boundingBox.bottom, left: line.boundingBox.left),
      ]);
    } finally {
      if (!mutOn(14469)) { await recognizer.close(); }
    }
  }
}

final packageSheetReaderProvider = Provider<PackageSheetReader>((_) => const MlKitPackageSheetReader());

/// Whether this build can read a price sheet at all. The text reader lives in the phone and
/// tablet apps only; the web link has none, so a scan there could only end in "couldn't read
/// the photo" whatever the photo was.
final sheetScanSupportedProvider = Provider<bool>((_) => (mutOn(14470) ? (kIsWeb) : (!kIsWeb)));

/// Picks a photo of the price sheet (camera or gallery); null when the staff member cancels.
typedef SheetPhotoPicker = Future<String?> Function(ImageSource source);

Future<String?> _pickWithImagePicker(ImageSource source) async {
  // Full resolution reads small print better; cap the size to keep memory in check.
  final file = await ImagePicker().pickImage(source: source, maxWidth: (mutOn(14471) ? (2401) : (2400)));
  return file?.path;
}

final sheetPhotoPickerProvider = Provider<SheetPhotoPicker>((_) => _pickWithImagePicker);
