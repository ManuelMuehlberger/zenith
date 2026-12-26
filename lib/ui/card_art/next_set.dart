import 'dart:math' as math;
import 'dart:ui';

import '../../domain/cover.dart';
import '../cover/cover_strands.dart';
import 'card_canvas.dart';
import 'whole_cover.dart';
import 'whole_strands.dart';

/// One exercise of a running workout seen close.
// policy: allow-public-api part of the picture on a card.
class NextSet {
  const NextSet({required this.family, required this.done, required this.sets});
  final CoverFamily family;

  /// The sets that are logged. The one after them stands out.
  final int done;
  final int sets;

  @override
  bool operator ==(Object other) =>
      other is NextSet &&
      other.family == family &&
      other.done == done &&
      other.sets == sets;

  @override
  int get hashCode => Object.hash(family, done, sets);
}

/// Goes close to the exercise of [next] in a cover of [style]: its sets that
/// are done, the next one in the middle, those still to come faint.
// policy: allow-public-api part of the picture on a card.
void paintNextSet(CardCanvas card, CoverStyle style, NextSet next) {
  switch (style) {
    case CoverStyle.mosaic:
      _tiles(card, next);
    case CoverStyle.rings:
      _ring(card, next);
    case CoverStyle.horizon:
      _hills(card, next);
    case CoverStyle.bloom:
      _petals(card, next);
    case CoverStyle.thread:
      _loops(card, next);
    case CoverStyle.braid:
      _stripes(card, next);
  }
}

Color _colorOf(CardCanvas card, NextSet next, int set, double faint) =>
    set == next.done
    ? card.look.now
    : set < next.done
    ? card.look.done
    : card.tone(faint);

void _tiles(CardCanvas card, NextSet next) {
  const side = 172.0;
  final (doneGround, doneInk) = card.tiles[2];
  for (var i = -1; i <= 2; i++) {
    final set = next.done + i;
    final left = cardArtWidth / 2 - side / 2 + i * side;
    final (ground, ink) = set == next.done
        ? (card.look.now, _onNow(card))
        : set < next.done
        ? (doneGround, doneInk)
        : (card.tone(0.07), card.tone(0.17));
    card.fill(
      Path()..addRect(Rect.fromLTWH(left, 0, side + 0.6, card.height)),
      ground,
    );
    // Before the first and after the last set are those of other exercises.
    final own = set >= 0 && set < next.sets;
    paintTile(
      card,
      Rect.fromLTWH(left, 0, side, side),
      own ? next.family : CoverFamily.arms,
      ground: ground,
      ink: ink,
      turns: set % 4,
    );
  }
}

/// The shape on the tile of the next set.
Color _onNow(CardCanvas card) => card.look.now == card.look.art.first
    ? card.look.flat
    : card.look.art.contains(card.look.flat) || card.look.done != card.look.ink
    ? card.look.art.first
    : card.look.flat;

void _ring(CardCanvas card, NextSet next) {
  final center = Offset(cardArtWidth / 2, card.height + 52);
  void piece(double radius, double from, double to, Color color, double wide) =>
      card.stroke(
        ringPiece(center, radius, from + 4 / radius, to - 4 / radius),
        color,
        wide,
      );
  const third = 2 * math.pi / 3;
  for (var j = -1; j <= 1; j++) {
    piece(
      262,
      (j - 0.5) * third + 0.2,
      (j + 0.5) * third + 0.2,
      card.colorOf(3),
      40,
    );
    piece(
      146,
      (j - 0.5) * third + 0.5,
      (j + 0.5) * third + 0.5,
      card.tone(0.12),
      40,
    );
  }
  const each = 0.62;
  for (var set = 0; set < next.sets; set++) {
    final middle = (set - next.done) * each;
    if (middle.abs() > math.pi * 0.8) continue;
    piece(
      204,
      middle - each / 2,
      middle + each / 2,
      _colorOf(card, next, set, 0.16),
      64,
    );
  }
}

void _hills(CardCanvas card, NextSet next) {
  final look = card.look;
  const middle = cardArtWidth / 2;
  const top = 92.0;
  final each = next.sets > 2 ? cardArtWidth / (next.sets - 0.35) : 150.0;
  final wide = math.max(each, 64.0);
  // The orange hill of the next set, white where the card is orange.
  final now = look.art.first == look.ink ? look.now : look.art.first;
  card.fill(
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(middle, 52), radius: 38)),
    // White on white would hide the peak.
    look.art.first == look.ink ? look.art[1] : look.sun,
  );
  card.fill(
    Path()
      ..moveTo(-20, card.height)
      ..lineTo(-20, 130)
      ..lineTo(30, 102)
      ..lineTo(88, 132)
      ..lineTo(150, 96)
      ..lineTo(214, 134)
      ..lineTo(280, 100)
      ..lineTo(342, 130)
      ..lineTo(342, card.height)
      ..close(),
    Color.lerp(look.flat, look.far, 0.75)!,
  );
  final done = now == look.near || now == look.ink ? look.art[3] : look.near;
  void hill(int set, double peak, Color color) {
    final x = middle + (set - next.done) * wide;
    if (x < -wide || x > cardArtWidth + wide) return;
    card.raised(
      Path()
        ..moveTo(x - wide * 0.86, card.height + 6)
        ..lineTo(x, peak)
        ..lineTo(x + wide * 0.86, card.height + 6)
        ..close(),
      color,
    );
  }

  hill(-1, 130, done);
  hill(next.sets, 130, card.tone(0.13));
  for (var set = 0; set < next.sets; set++) {
    if (set != next.done) {
      hill(set, top, set < next.done ? done : card.tone(0.2));
    }
  }
  hill(next.done, top - 2, now);
}

void _petals(CardCanvas card, NextSet next) {
  final each = math.min(46.0, 150 / next.sets);
  final order = [for (var set = 0; set < next.sets; set++) set]
    ..sort((a, b) => (b - next.done).abs().compareTo((a - next.done).abs()));
  for (final set in order) {
    card.canvas
      ..save()
      ..translate(cardArtWidth / 2, card.foot + 26)
      ..rotate((set - next.done) * each * math.pi / 180);
    final length = math.min(184.0, card.foot + 22);
    card
      ..raised(
        petalPath(length, math.min(42, each * 0.95)),
        _colorOf(card, next, set, 0.15),
      )
      ..fill(petalPath(length / 2, math.min(19, each * 0.42)), card.look.flat);
    card.canvas.restore();
  }
}

void _loops(CardCanvas card, NextSet next) {
  final unit = math.min(64.0, 214 / next.sets);
  final width = math.min(20.0, unit * 0.42);
  final y = card.foot - 20;
  final start = (cardArtWidth - unit * next.sets) / 2;
  Path flat(double from, double to) => Path()
    ..moveTo(from, y)
    ..lineTo(to, y);
  paintLoops(
    card,
    [
      (flat(-10, start + 0.5), _colorOf(card, next, 0, 0.22)),
      (
        flat(start + unit * next.sets - 0.5, cardArtWidth + 10),
        _colorOf(card, next, next.sets, 0.22),
      ),
    ],
    [
      for (var set = 0; set < next.sets; set++)
        (
          ThreadLoop(
            x: start + set * unit,
            floor: y,
            radius: 62,
            lean: math.min(31, unit * 0.5),
            unit: unit,
          ),
          _colorOf(card, next, set, 0.22),
        ),
    ],
    width,
  );
}

void _stripes(CardCanvas card, NextSet next) => card.strands(() {
  final middle = card.foot - 54;
  // Another exercise passes below.
  for (var k = 0; k < 3; k++) {
    final y = 20.0 + k * 17;
    card.stroke(
      Path()
        ..moveTo(-20, y)
        ..cubicTo(100, y, 190, y + 146, 342, y + 158),
      card.tone(0.13),
      11,
    );
  }
  Offset at(double t) => Offset(
    -20 + (cardArtWidth + 40) * t,
    middle - 34 * math.sin((t - 0.5) * math.pi * 1.15),
  );
  Path beside(double distance) => strandPath(
    (t) {
      final along = at(t + 0.001) - at(t - 0.001);
      return at(t) + Offset(-along.dy, along.dx) / along.distance * distance;
    },
    0,
    1,
  );

  const band = 108.0;
  final stripe = band / next.sets;
  card.cut(beside(0), band + 10);
  for (var set = 0; set < next.sets; set++) {
    card.stroke(
      beside((set - (next.sets - 1) / 2) * stripe),
      _colorOf(card, next, set, 0.2),
      stripe * 0.74,
    );
  }
});
