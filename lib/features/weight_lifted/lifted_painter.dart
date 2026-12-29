import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'lifted_hill.dart';
import 'lifted_scene.dart';
import 'lifted_wall.dart';
import 'lifted_words.dart';

/// The water of a scene with blocks, null on the long timeframes.
typedef LiftedView = ({LiftedScene scene, ui.Image? water});

/// One block at a moment: its face, how deep it is, how far it is pressed in
/// and how much it steps back behind a chosen one.
typedef _Look = ({Rect rect, double deep, double pressed, double dimmed});

const _deep = 9.0;
const _corner = 11.0;

/// The card: a wall of blocks on dark water, or a hill before a sun.
///
/// On the way from one to the other each row of blocks bends into its layer,
/// while the day opens as a circle around the sun. So no colour has to turn
/// into another. Two walls change behind a circle too, the ripple of the
/// chosen block.
class LiftedPainter extends CustomPainter {
  LiftedPainter({
    required this.from,
    required this.to,
    required this.move,
    required this.sky,
    required this.ink,
  }) : super(repaint: move);

  final LiftedView? from;
  final LiftedView to;
  final Animation<double> move;
  final SunTones sky;

  /// The words on the sky.
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final t = move.value;
    final from = this.from;
    canvas.clipRect(Offset.zero & size);
    if (from == null || t >= 1) {
      to.scene.day ? _day(canvas, to.scene) : _night(canvas, to);
    } else if (from.scene.day && to.scene.day) {
      _dayToDay(canvas, from.scene, to.scene, t);
    } else if (from.scene.day) {
      _sunrise(canvas, to, from.scene, 1 - t);
    } else if (to.scene.day) {
      _sunrise(canvas, from, to.scene, t);
    } else {
      _nightToNight(canvas, from, to, t);
    }
  }

  static double _part(double t, double from, double to, [Curve? curve]) =>
      Interval(from, to, curve: curve ?? Curves.easeInOutCubic).transform(t);

  // Night.

  void _water(Canvas canvas, LiftedView view) {
    final image = view.water!;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Offset.zero & Size(view.scene.width, view.scene.height),
      Paint()..filterQuality = FilterQuality.medium,
    );
    paintHead(canvas, view.scene, LiftedPalette.words);
    paintLegend(canvas, view.scene);
  }

  void _night(Canvas canvas, LiftedView view) {
    _water(canvas, view);
    for (final block in view.scene.blocks.reversed) {
      _block(canvas, block.layer, _lookOf(view.scene, block));
    }
  }

  static _Look _lookOf(LiftedScene scene, WallBlock block) {
    final on = scene.isPicked(block);
    return (
      rect: block.rect,
      deep: _deep,
      pressed: on ? 1 : 0,
      dimmed: scene.pick == null || on ? 0 : 1,
    );
  }

  /// A block that is only in one of the two walls grows from its middle.
  static _Look _gone(_Look look) => (
    rect: Rect.fromCenter(center: look.rect.center, width: 0, height: 0),
    deep: 0,
    pressed: 0,
    dimmed: look.dimmed,
  );

  static _Look _between(_Look a, _Look b, double t) => (
    rect: Rect.lerp(a.rect, b.rect, t)!,
    deep: ui.lerpDouble(a.deep, b.deep, t)!,
    pressed: ui.lerpDouble(a.pressed, b.pressed, t)!,
    dimmed: ui.lerpDouble(a.dimmed, b.dimmed, t)!,
  );

  void _nightToNight(Canvas canvas, LiftedView from, LiftedView to, double t) {
    final (a, b) = (from.scene, to.scene);
    final middle = b.pickedAt ?? a.pickedAt ?? b.wall.center;
    _water(canvas, from);
    canvas
      ..save()
      ..clipPath(_circle(middle, _reach(middle, b) * _part(t, 0, 0.9)));
    _water(canvas, to);
    canvas.restore();
    final before = {for (final block in a.blocks) block.id: block};
    final after = {for (final block in b.blocks) block.id};
    final glide = _part(t, 0, 0.8, ZMotion.settle);
    for (final block in a.blocks.reversed) {
      if (after.contains(block.id)) continue;
      final look = _lookOf(a, block);
      _block(canvas, block.layer, _between(look, _gone(look), glide));
    }
    for (final block in b.blocks.reversed) {
      final look = _lookOf(b, block);
      final known = before[block.id];
      final start = known == null ? _gone(look) : _lookOf(a, known);
      _block(canvas, block.layer, _between(start, look, glide));
    }
  }

  void _block(Canvas canvas, MountainLayer layer, _Look look) {
    if (look.rect.width < 1 || look.rect.height < 1) return;
    final tones = LiftedPalette.blocks[layer.index];
    final deep = look.deep * (1 - 0.8 * look.pressed);
    final down = look.deep - deep;
    final corner = min(_corner, look.rect.shortestSide / 2.4);
    final face = RRect.fromRectAndRadius(look.rect, Radius.circular(corner));
    for (var step = deep; step > 0.5; step--) {
      canvas.drawRRect(
        face.shift(Offset((down + step) * 0.8, down + step)),
        Paint()..color = _behind(_side(tones, step), look.dimmed),
      );
    }
    canvas.drawRRect(
      face.shift(Offset(down * 0.8, down)),
      Paint()..color = _behind(tones.first, look.dimmed),
    );
  }

  static Color _side(List<Color> tones, double step) =>
      tones[1 + ((step - 0.6) / _deep * 3).floor().clamp(0, 2)];

  static Color _behind(Color color, double dimmed) =>
      Color.lerp(color, LiftedPalette.behind, dimmed * 0.62)!;

  // Day.

  void _sky(Canvas canvas, LiftedScene scene, {double sun = 1}) {
    canvas.drawRect(
      Offset.zero & Size(scene.width, scene.height),
      Paint()..color = sky.sky,
    );
    _sun(canvas, scene.hill!, sun, scene.pick);
  }

  /// The rings come out of the middle and go back into it.
  void _sun(Canvas canvas, LiftedHill hill, double grown, LiftedPick? pick) {
    canvas.drawCircle(hill.sun, hill.core, Paint()..color = SunPalette.light);
    if (grown <= 0) return;
    final chosen = pick is PeriodPick ? pick.index : null;
    final line = Paint()..style = PaintingStyle.stroke;
    double out(double radius) => hill.core + (radius - hill.core) * grown;
    for (final (index, ring) in hill.rings.indexed) {
      final (inner, outer) = (out(ring.inner), out(ring.outer));
      final bounds = Rect.fromCircle(
        center: hill.sun,
        radius: (inner + outer) / 2,
      );
      line.strokeWidth = outer - inner;
      for (final piece in ring.pieces) {
        line.color = chosen == index
            ? SunPalette.picked
            : Color.lerp(
                sky.faint,
                SunPalette.light,
                piece.brightness,
              )!.withValues(alpha: chosen == null ? 1 : 0.45);
        canvas.drawArc(bounds, piece.start, piece.sweep, false, line);
      }
    }
  }

  void _day(Canvas canvas, LiftedScene scene) {
    final hill = scene.hill!;
    _sky(canvas, scene);
    for (final layer in MountainLayer.values.reversed) {
      canvas.drawPath(hill.below(layer.index), _layer(layer));
    }
    _ground(canvas, scene);
    if (scene.pick case PeriodPick(:final index)) {
      canvas.drawPath(hill.band(index), Paint()..color = SunPalette.light);
    } else {
      paintLayerNames(canvas, scene);
    }
    paintHead(canvas, scene, ink);
    paintPeriods(canvas, scene);
  }

  static Paint _layer(MountainLayer layer) =>
      Paint()..color = SunPalette.layers[layer.index];

  /// What the hill stands on, one with its lowest layer.
  static void _ground(Canvas canvas, LiftedScene scene) => canvas.drawRect(
    Rect.fromLTRB(0, scene.foot, scene.width, scene.height),
    _layer(MountainLayer.legs),
  );

  void _dayToDay(Canvas canvas, LiftedScene from, LiftedScene to, double t) {
    final early = t < 0.5;
    final shown = early ? from : to;
    final grown = early
        ? 1 - _part(t, 0, 0.5, Curves.easeIn)
        : _part(t, 0.5, 1, Curves.easeOutCubic);
    _sky(canvas, shown, sun: grown);
    final glide = _part(t, 0, 1);
    for (final layer in MountainLayer.values.reversed) {
      canvas.drawPath(
        from.hill!.belowOnTheWay(layer.index, to.hill!, glide),
        _layer(layer),
      );
    }
    _ground(canvas, to);
    final clear = early ? 1 - _part(t, 0, 0.45) : _part(t, 0.5, 1);
    paintHead(canvas, shown, ink.withValues(alpha: ink.a * clear));
    paintPeriods(canvas, shown, clear: clear);
    paintLayerNames(canvas, shown, clear: clear);
  }

  // From one to the other.

  static Path _circle(Offset middle, double radius) =>
      Path()..addOval(Rect.fromCircle(center: middle, radius: radius));

  /// From [middle] to the corner of the card that is furthest away.
  static double _reach(Offset middle, LiftedScene scene) => Offset(
    max(middle.dx, scene.width - middle.dx),
    max(middle.dy, scene.height - middle.dy),
  ).distance;

  /// [t] from the wall to the hill.
  void _sunrise(Canvas canvas, LiftedView night, LiftedScene day, double t) {
    final wall = night.scene;
    final hill = day.hill!;
    final bent = _Bend(hill, _part(t, 0, 0.6), _part(t, 0.12, 1));
    final looks = [
      for (final block in wall.blocks.reversed)
        (block, bent.of(block, _lookOf(wall, block))),
    ];
    _water(canvas, night);
    for (final (block, look) in looks) {
      _bent(canvas, look, LiftedPalette.blocks[block.layer.index]);
    }
    canvas
      ..save()
      ..clipPath(
        _circle(hill.sun, _reach(hill.sun, day) * _part(t, 0.05, 0.85)),
      );
    _sky(canvas, day, sun: _part(t, 0.1, 0.8));
    _ground(canvas, day);
    for (final (block, look) in looks) {
      _bent(canvas, look, [
        SunPalette.layers[block.layer.index],
        ...LiftedPalette.blocks[block.layer.index].skip(1),
      ]);
    }
    paintHead(canvas, day, ink);
    paintPeriods(canvas, day);
    paintLayerNames(canvas, day, clear: _part(t, 0.8, 1));
    canvas.restore();
  }

  static void _bent(Canvas canvas, _BentBlock look, List<Color> tones) {
    if (look.deep > 0.5) {
      for (var step = look.deep; step > 0.5; step -= 1.8) {
        canvas.drawPath(
          look.path.shift(Offset(step * 0.8, step)),
          Paint()..color = _side(tones, step),
        );
      }
    }
    canvas.drawPath(look.path, Paint()..color = tones.first);
  }

  @override
  bool shouldRepaint(LiftedPainter old) =>
      from != old.from || to != old.to || sky != old.sky || ink != old.ink;
}

typedef _BentBlock = ({Path path, double deep});

/// Bends the rows of the wall into the layers of the hill. The blocks close
/// their gaps [across] a little ahead of the way [up] or down.
class _Bend {
  const _Bend(this.hill, this.across, this.up);
  final LiftedHill hill;
  final double across;
  final double up;

  static const _steps = 18;

  _BentBlock of(WallBlock block, _Look look) {
    final place = block.inRow;
    final layer = block.layer.index;
    final top = <Offset>[];
    final bottom = <Offset>[];
    // First the gap after the block closes, then it bends.
    final rect = Rect.fromLTRB(
      look.rect.left,
      look.rect.top,
      look.rect.right + wallGap * across,
      look.rect.bottom + wallGap * across,
    );
    // A hair wider than its place, so that nothing shines through a joint.
    final hair = 0.6 * across;
    for (var i = 0; i <= _steps; i++) {
      final part = i / _steps;
      final there = (place.left + place.width * part) * hill.width;
      final x =
          ui.lerpDouble(rect.left + rect.width * part, there, across)! +
          (i == 0
              ? -hair
              : i == _steps
              ? hair
              : 0);
      final (high, low) = (
        hill.edgeAt(layer, there),
        hill.edgeAt(layer - 1, there),
      );
      double y(double from, double share) =>
          ui.lerpDouble(from, high + (low - high) * share, up)!;
      top.add(Offset(x, y(rect.top, place.top)));
      bottom.add(Offset(x, y(rect.bottom, place.bottom) + hair));
    }
    return (
      path: _rounded(top, bottom, _corner * (1 - across)),
      deep: look.deep * (1 - across),
    );
  }

  static Path _rounded(List<Offset> top, List<Offset> bottom, double corner) {
    final (a, b, c, d) = (top.first, top.last, bottom.last, bottom.first);
    final left = max(0.0, min(corner, (d.dy - a.dy) / 2.4));
    final right = max(0.0, min(corner, (c.dy - b.dy) / 2.4));
    final path = Path()
      ..moveTo(a.dx, a.dy + left)
      ..quadraticBezierTo(a.dx, a.dy, a.dx + left, a.dy);
    for (final point in top) {
      if (point.dx > a.dx + left && point.dx < b.dx - right) {
        path.lineTo(point.dx, point.dy);
      }
    }
    path
      ..lineTo(b.dx - right, b.dy)
      ..quadraticBezierTo(b.dx, b.dy, b.dx, b.dy + right)
      ..lineTo(c.dx, c.dy - right)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - right, c.dy);
    for (final point in bottom.reversed) {
      if (point.dx > d.dx + left && point.dx < c.dx - right) {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path
      ..lineTo(d.dx + left, d.dy)
      ..quadraticBezierTo(d.dx, d.dy, d.dx, d.dy - left)
      ..close();
  }
}
