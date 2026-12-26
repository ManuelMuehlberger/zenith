import 'dart:ui';

import 'card_canvas.dart';

/// How far the light around a cover reaches beyond it.
// policy: allow-public-api part of the picture on a card.
const glowReach = 26.0;

/// The light around a cover that rises or sinks.
// policy: allow-public-api part of the picture on a card.
void paintGlow(CardCanvas card, Offset center, double radius) {
  final light = card.look.sun == card.look.flat
      ? card.look.art.first
      : card.look.sun;
  for (final (wider, share) in const [(glowReach, 0.12), (13.0, 0.26)]) {
    card.fill(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius + wider)),
      Color.lerp(card.look.flat, light, share)!,
    );
  }
}

/// Three waves in front of it, the first with its crests around [y].
// policy: allow-public-api part of the picture on a card.
void paintSea(CardCanvas card, double y) {
  const drops = [0.0, 20.0, 44.0];
  for (final (i, color) in card.look.sea.indexed) {
    final line = y + drops[i];
    final high = 7.0 + 2 * i;
    final path = Path()..moveTo(-20, line);
    for (var x = -20.0; x < cardArtWidth + 20; x += 80) {
      path
        ..quadraticBezierTo(x + 20, line - high, x + 40, line)
        ..quadraticBezierTo(x + 60, line + high, x + 80, line);
    }
    path
      ..lineTo(cardArtWidth + 60, card.height + 6)
      ..lineTo(-20, card.height + 6)
      ..close();
    card.raised(path, color);
  }
}
