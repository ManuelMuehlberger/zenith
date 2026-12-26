import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/card_art/card_canvas.dart';

import 'card_harness.dart';

void main() {
  test('it measures in units of a card, whatever its size', () {
    final card = CardCanvas(
      TestRecordingCanvas(),
      const Size(161, 119),
      CoverColor.night,
    );
    expect(card.height, closeTo(238, 0.001));
    expect(card.foot, closeTo(238 - cardArtFoot, 0.001));
    expect(card.look, CardTones.light.looks[CoverColor.night.index]);
    expect(card.colorOf(4), card.colorOf(0));
    final dark = CardCanvas(
      TestRecordingCanvas(),
      cardSize,
      CoverColor.white,
      tones: CardTones.dark,
    );
    expect(dark.look, CardTones.dark.looks[CoverColor.white.index]);
    expect(card.tone(0), card.look.flat);
    expect(card.tone(1), card.look.ink);
  });

  testWidgets('a cut shows the ground of the card again', (tester) async {
    Path line(double y) => Path()
      ..moveTo(0, y)
      ..lineTo(322, y);
    final pixels = await pixelsOf(
      tester,
      (card) => card.strands(() {
        card
          ..stroke(line(100), card.look.ink, 40)
          ..cut(line(100), 10);
      }),
    );
    expect(alphaAt(pixels, 160, 100), 0);
    expect(alphaAt(pixels, 160, 88), 255);
  });

  testWidgets('a raised shape darkens what is behind it, less and less', (
    tester,
  ) async {
    final pixels = await pixelsOf(
      tester,
      (card) => card.raised(
        Path()..addRect(const Rect.fromLTRB(-20, 100, 342, 260)),
        card.look.flat,
      ),
    );
    final near = alphaAt(pixels, 160, 99);
    final far = alphaAt(pixels, 160, 95);
    expect(alphaAt(pixels, 160, 101), 255);
    expect(near, greaterThan(far));
    expect(far, greaterThan(0));
    expect(alphaAt(pixels, 160, 90), 0);
  });

  test('paths start and end where they should', () {
    final strand = strandPath((t) => Offset(t, 2 * t), 10, 50).getBounds();
    expect(strand.topLeft, const Offset(10, 20));
    expect(strand.right, closeTo(50, 0.01));
    expect(strand.bottom, closeTo(100, 0.01));

    final petal = petalPath(100, 20).getBounds();
    expect(petal.bottom, 0);
    expect(petal.top, closeTo(-100, 0.01));

    // A quarter from the top to the right.
    final piece = ringPiece(Offset.zero, 50, 0, math.pi / 2);
    final line = piece.computeMetrics().single;
    expect(line.getTangentForOffset(0)!.position.dy, closeTo(-50, 0.5));
    expect(
      line.getTangentForOffset(line.length)!.position.dx,
      closeTo(50, 0.5),
    );
  });
}
