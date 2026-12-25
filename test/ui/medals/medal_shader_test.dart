import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/medals/medal_look.dart';
import 'package:zenith/ui/medals/medal_shader.dart';

import '../../helpers/medals.dart';
import '../../helpers/redesign_checks.dart';

class Sheet {
  final _recorder = ui.PictureRecorder();
  late final canvas = Canvas(_recorder);

  Future<Uint8List> pixels(int side) async {
    final image = await _recorder.endRecording().toImage(side, side);
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  }
}

void main() {
  forgetMedalsAfterEach();

  testWidgets('every shape paints in the colours of its look', (tester) async {
    await tester.runAsync(loadZenithFonts);
    for (final look in [
      MedalLook.newBest('70', count: 13),
      MedalLook.weeks(7),
      MedalLook.workouts(50),
      MedalLook.bodyWeight(4),
      MedalLook.lifted('100', step: 2),
    ]) {
      final alpha = await tester.runAsync(() async {
        final drawing = await MedalDrawing.load(look);
        final recorder = Sheet();
        drawing.paint(recorder.canvas, look.rest, side: 64, pixelRatio: 1);
        final data = await recorder.pixels(64);
        drawing.dispose();
        return (middle: data[(32 * 64 + 32) * 4 + 3], corner: data[3]);
      });

      expect(alpha, (middle: 255, corner: 0), reason: '${look.shape}');
    }
  });
}
