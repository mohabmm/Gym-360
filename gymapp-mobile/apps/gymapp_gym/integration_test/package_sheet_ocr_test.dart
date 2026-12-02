import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/features/billing/data/package_sheet_reader.dart';
import 'package:integration_test/integration_test.dart';

/// Runs the real on-device ML Kit reader (no fakes). On iOS this used to abort the app inside
/// -[MLKTextRecognizer initWithLogger:options:] because the Latin OCR model bundle was not
/// shipped with the app (the plugin's Swift package does not declare it as a resource).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<String> renderSheet(List<String> lines) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const width = 1200.0, lineHeight = 110.0;
    final height = lineHeight * (lines.length + 1);
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), Paint()..color = Colors.white);
    for (var i = 0; i < lines.length; i++) {
      final tp = TextPainter(
        text: TextSpan(text: lines[i], style: const TextStyle(color: Colors.black, fontSize: 64)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width - 80);
      tp.paint(canvas, Offset(40, 40 + i * lineHeight));
    }
    final image = await recorder.endRecording().toImage(width.toInt(), height.toInt());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('${Directory.systemTemp.path}/price_sheet_${DateTime.now().microsecondsSinceEpoch}.png');
    await file.writeAsBytes(png!.buffer.asUint8List());
    return file.path;
  }

  testWidgets('ML Kit reads a price sheet photo on the device without crashing', (tester) async {
    final path = await tester.runAsync(() => renderSheet(['8 Sessions 1200 L.E 30 Days', '12 Sessions 1600 L.E 45 Days']));

    final packages = await tester.runAsync(() => const MlKitPackageSheetReader().read(path!));

    expect(packages, isNotNull);
    expect(packages!.map((p) => p.sessions), containsAll([8, 12]));
  });
}
