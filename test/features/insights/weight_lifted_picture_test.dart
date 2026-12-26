import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/insights/weight_lifted_picture.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/redesign_checks.dart';

/// The colour of the picture at a point of the card, as `0xRRGGBB`.
Future<int> _at(ui.Image image, int x, int y) async {
  final data = await image.toByteData();
  final i = (y * image.width + x) * 4;
  return data!.getUint8(i) << 16 |
      data.getUint8(i + 1) << 8 |
      data.getUint8(i + 2);
}

void main() {
  test('each number of layers has its own tones, the newest brightest', () {
    for (final count in [1, 2, 4, 5, 6, 14]) {
      final tones = sideTones(count);
      expect(tones, hasLength(count));
      expect(tones.toSet(), hasLength(count));
      expect(tones.last, LiftedPalette.sides.last);
    }
  });

  testWidgets('the letters are white and fit any length and width', (
    tester,
  ) async {
    await tester.runAsync(loadZenithFonts);
    await tester.runAsync(() async {
      for (final width in [296.0, 366.0]) {
        for (final text in ['7', '18,340', '1,234,567']) {
          final image = drawLiftedPicture((
            text: text,
            parts: const [100, 200],
            width: width,
            height: 180,
            top: 0,
            ratio: 1,
            tones: LiftedTones.light,
          ));
          expect((image.width, image.height), (width.toInt(), 180));
          var white = 0;
          var rightMost = 0;
          final data = (await image.toByteData())!;
          for (var y = 0; y < 180; y++) {
            for (var x = 0; x < image.width; x++) {
              if (data.getUint32((y * image.width + x) * 4) != 0xFFFFFFFF) {
                continue;
              }
              white++;
              if (x > rightMost) rightMost = x;
            }
          }
          expect(white, greaterThan(200), reason: '$text at $width');
          // The sides still have room beside the face.
          expect(rightMost, lessThan(width - 28), reason: '$text at $width');
          expect(await _at(image, 2, 176), isNot(0xFFFFFF));
          image.dispose();
        }
      }
    });
  });

  testWidgets('each appearance has its own water', (tester) async {
    await tester.runAsync(loadZenithFonts);
    await tester.runAsync(() async {
      for (final tones in [LiftedTones.light, LiftedTones.dark]) {
        final image = drawLiftedPicture((
          text: '7',
          parts: const [100, 200],
          width: 366,
          height: 180,
          top: 0,
          ratio: 1,
          tones: tones,
        ));
        final data = (await image.toByteData())!;
        final seen = <int, int>{};
        for (var i = 0; i < data.lengthInBytes; i += 4) {
          // The bytes are red, green, blue and alpha.
          final argb = 0xFF000000 | data.getUint32(i) >> 8;
          seen[argb] = (seen[argb] ?? 0) + 1;
        }
        for (final color in [tones.water, tones.ripple]) {
          expect(seen[color.toARGB32()], greaterThan(1000), reason: '$color');
        }
        image.dispose();
      }
    });
  });
}
