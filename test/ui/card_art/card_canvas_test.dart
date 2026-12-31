import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/card_art/card_canvas.dart';

import '../../helpers/oval.dart';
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

  test('a ring of one piece is whole however far it is turned', () {
    // As far as rings turn at rest and by less than a pixel of a swipe.
    for (var k = 0; k < 6; k++) {
      for (var i = -200; i <= 200; i++) {
        final from = k * 0.55 + i / 100000;
        final ring = ringPiece(Offset.zero, 50, from, from + 2 * math.pi);
        final lines = ring.computeMetrics().toList();

        expect(lines, hasLength(1), reason: 'ring $k, turn $i');
        expect(lines.single.isClosed, isTrue, reason: 'ring $k, turn $i');
        expect(lines.single.length, closeTo(2 * math.pi * 50, 1));
      }
    }
    expect(drawnAsOval(ringPiece(Offset.zero, 50, 0, 2 * math.pi)), isFalse);
    expect(
      drawnAsOval(ringPiece(Offset.zero, 50, 1, 1 + 2 * math.pi - 1e-9)),
      isFalse,
    );
  });

  test('a ring with cuts is the same arc as before', () {
    final piece = ringPiece(Offset.zero, 50, 1, 4).computeMetrics().single;
    final arc =
        (Path()..addArc(
              Rect.fromCircle(center: Offset.zero, radius: 50),
              1 - math.pi / 2,
              3,
            ))
            .computeMetrics()
            .single;

    expect(piece.isClosed, isFalse);
    expect(piece.length, arc.length);
    for (final share in const [0.0, 0.5, 1.0]) {
      expect(
        piece.getTangentForOffset(piece.length * share)!.position,
        arc.getTangentForOffset(arc.length * share)!.position,
      );
    }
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
