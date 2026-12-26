import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../cover/cover_photo.dart';
import 'card_canvas.dart';
import 'next_set.dart';
import 'sea.dart';
import 'whole_cover.dart';

/// The cover of a workout over a whole card, or close to its [next] set. An own
/// picture fills the card either way. [swipe] is how far the card is from the
/// middle, from -1 to 1.
// policy: allow-public-api the picture on a card.
class CardArt extends StatelessWidget {
  const CardArt(
    this.spec, {
    this.next,
    this.swipe = const AlwaysStoppedAnimation(0),
    super.key,
  });
  final CoverSpec spec;
  final NextSet? next;
  final ValueListenable<double> swipe;

  /// Sharp on a card of the largest phone.
  static const _photoPixels = 1200;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CoverPhotoBuilder(
        path: CoverFolder.pathOf(context, spec.image),
        pixels: _photoPixels,
        builder: (context, photo, isMissing) => CustomPaint(
          size: Size.infinite,
          painter: isMissing
              ? _CardPainter(
                  color: spec.color,
                  tones: context.art.cards,
                  content: (spec, next),
                  swipe: swipe,
                  draw: (card) => next == null
                      ? paintWholeCover(card, spec)
                      : paintNextSet(card, spec.style, next!),
                )
              : _PhotoPainter(photo),
        ),
      ),
    ),
  );
}

/// The light around a cover that rises or sinks, [radius] and [center] in the
/// units of [cardArtWidth].
// policy: allow-public-api part of the picture on a card.
class CardGlow extends StatelessWidget {
  const CardGlow({
    required this.color,
    required this.center,
    required this.radius,
    super.key,
  });
  final CoverColor color;
  final Offset center;
  final double radius;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _CardPainter(
      color: color,
      tones: context.art.cards,
      content: (center, radius),
      draw: (card) => paintGlow(card, center, radius),
    ),
  );
}

/// The sea in front of it, with its first waves around [y].
// policy: allow-public-api part of the picture on a card.
class CardSea extends StatelessWidget {
  const CardSea({required this.color, required this.y, super.key});
  final CoverColor color;
  final double y;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _CardPainter(
      color: color,
      tones: context.art.cards,
      content: y,
      draw: (card) => paintSea(card, y),
    ),
  );
}

/// Paints in the units of [cardArtWidth]. [content] tells two pictures apart.
class _CardPainter extends CustomPainter {
  _CardPainter({
    required this.color,
    required this.tones,
    required this.content,
    required this.draw,
    this.swipe,
  }) : super(repaint: swipe);
  final CoverColor color;
  final CardTones tones;
  final Object content;
  final void Function(CardCanvas card) draw;
  final ValueListenable<double>? swipe;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas
      ..save()
      // The card cuts what reaches over its edges.
      ..scale(size.width / cardArtWidth);
    draw(
      CardCanvas(canvas, size, color, tones: tones, swipe: swipe?.value ?? 0),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.color != color ||
      old.tones != tones ||
      old.content != content ||
      old.swipe != swipe;
}

/// The middle of an own picture, as large as the card. Empty while it is read.
class _PhotoPainter extends CustomPainter {
  const _PhotoPainter(this.photo);
  final ui.Image? photo;

  @override
  void paint(Canvas canvas, Size size) {
    final photo = this.photo;
    if (photo == null || size.isEmpty) return;
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: photo,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_PhotoPainter old) => old.photo != photo;
}
