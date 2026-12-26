import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../domain/volume_focus.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import '../../ui/figure/geometry.dart';

/// The room the views are drawn in: as wide as a half tile, and as high as
/// what is between its heading and its words.
const _room = Size(178, 145);

/// Where one figure stands in that room: the middle of its head line, its
/// scale, and on which side it waits outside (-1 left, 1 right, 0 in view).
typedef _Place = ({double x, double y, double scale, double out});

_Place _lerpPlace(_Place a, _Place b, double t) => (
  x: ui.lerpDouble(a.x, b.x, t)!,
  y: ui.lerpDouble(a.y, b.y, t)!,
  scale: ui.lerpDouble(a.scale, b.scale, t)!,
  out: ui.lerpDouble(a.out, b.out, t)!,
);

/// The front and the back figure in each view. y counts from the top of the
/// room.
const _places = <VolumeView, (_Place, _Place)>{
  VolumeView.whole: (
    (x: 57, y: 7, scale: .345, out: 0),
    (x: 121, y: 7, scale: .345, out: 0),
  ),
  VolumeView.front: (
    (x: 89, y: -44, scale: .95, out: 0),
    (x: 330, y: -44, scale: .95, out: 1),
  ),
  VolumeView.back: (
    (x: -152, y: -44, scale: .95, out: -1),
    (x: 89, y: -44, scale: .95, out: 0),
  ),
  VolumeView.legs: (
    (x: 89, y: -169, scale: 1, out: 0),
    (x: 330, y: -169, scale: 1, out: 1),
  ),
  VolumeView.legsBack: (
    (x: -152, y: -169, scale: 1, out: -1),
    (x: 89, y: -169, scale: 1, out: 0),
  ),
};

/// Everything that differs between two views, so that one can become the other.
class _Look {
  const _Look({
    required this.front,
    required this.back,
    required this.fade,
    required this.sides,
    required this.fills,
  });

  factory _Look.of(
    VolumeView view,
    Map<Muscle, MuscleTone> tones,
    FigureTones palette,
  ) {
    final (front, back) = _places[view]!;
    final isLegs = view == VolumeView.legs || view == VolumeView.legsBack;
    return _Look(
      front: front,
      back: back,
      fade: view == VolumeView.whole ? 0 : 1,
      sides: isLegs ? 1 : 0,
      fills: [
        for (final muscle in Muscle.values)
          figureFill(tones[muscle] ?? MuscleTone.none, palette: palette),
      ],
    );
  }

  final _Place front;
  final _Place back;

  /// How much the figure fades out above the words and below the heading.
  final double fade;

  /// How much it fades out at the sides, where the hands would float.
  final double sides;

  /// In the order of [Muscle].
  final List<Color> fills;

  static _Look lerp(_Look a, _Look b, double t) => _Look(
    front: _lerpPlace(a.front, b.front, t),
    back: _lerpPlace(a.back, b.back, t),
    fade: ui.lerpDouble(a.fade, b.fade, t)!,
    sides: ui.lerpDouble(a.sides, b.sides, t)!,
    fills: [
      for (var i = 0; i < a.fills.length; i++)
        Color.lerp(a.fills[i], b.fills[i], t)!,
    ],
  );
}

/// The body of the Volume tile. It fills its box and reaches beyond its sides.
/// It glides from the whole body to a close [view] when first seen, and from
/// view to view after that. It waits while it cannot be seen.
// policy: allow-public-api the Volume tile of Home shows it.
class VolumeFigure extends StatefulWidget {
  const VolumeFigure({
    required this.view,
    required this.shape,
    required this.tones,
    super.key,
  });
  final VolumeView view;
  final FigureShape shape;
  final Map<Muscle, MuscleTone> tones;

  @override
  State<VolumeFigure> createState() => _VolumeFigureState();
}

class _VolumeFigureState extends State<VolumeFigure>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final _glide = AnimationController(
    vsync: this,
    duration: ZMotion.bodyGlide,
  );
  late _Look _from;
  late _Look _to;
  FigureTones? _palette;

  /// A glide that has not started yet.
  late var _waiting = widget.view != VolumeView.whole;

  /// Or it would start anew after the page was scrolled away and back.
  @override
  bool get wantKeepAlive => true;

  _Look get _now =>
      _Look.lerp(_from, _to, Curves.easeOutCubic.transform(_glide.value));

  void _start() {
    if (ZMotion.calm(context)) {
      _waiting = false;
      _glide.value = 1;
    } else if (_waiting && TickerMode.valuesOf(context).enabled) {
      _waiting = false;
      _glide.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final palette = context.art.figure;
    // Another appearance shows at once, without a glide.
    if (palette != _palette) {
      _palette = palette;
      final view = _waiting ? VolumeView.whole : widget.view;
      _from = _Look.of(view, widget.tones, palette);
      _to = _Look.of(widget.view, widget.tones, palette);
    }
    _start();
  }

  @override
  void didUpdateWidget(VolumeFigure old) {
    super.didUpdateWidget(old);
    if (widget.view == old.view && mapEquals(widget.tones, old.tones)) return;
    _from = _now;
    _to = _Look.of(widget.view, widget.tones, context.art.figure);
    _glide.value = 0;
    _waiting = true;
    _start();
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _VolumePainter(
          glide: _glide,
          from: _from,
          to: _to,
          front: FigureGeometry.of(widget.shape, FigureSide.front),
          back: FigureGeometry.of(widget.shape, FigureSide.back),
          ground: context.z.card,
          palette: context.art.figure,
        ),
      ),
    );
  }
}

class _VolumePainter extends CustomPainter {
  _VolumePainter({
    required this.glide,
    required this.from,
    required this.to,
    required this.front,
    required this.back,
    required this.ground,
    required this.palette,
  }) : super(repaint: glide);
  final Animation<double> glide;
  final _Look from;
  final _Look to;
  final FigureGeometry front;
  final FigureGeometry back;

  /// The colour of the tile, which the figure fades into.
  final Color ground;
  final FigureTones palette;

  @override
  void paint(Canvas canvas, Size size) {
    final look = _Look.lerp(
      from,
      to,
      Curves.easeOutCubic.transform(glide.value),
    );
    // Never stretched: a wider tile has more room beside the figures.
    final scale = math.min(
      size.width / _room.width,
      size.height / _room.height,
    );
    final extra = (size.width / scale - _room.width) / 2;
    final origin = Offset(
      (size.width - _room.width * scale) / 2,
      (size.height - _room.height * scale) / 2,
    );
    // Above and below are the heading and the words.
    final band = Rect.fromLTRB(-size.width, 2, size.width * 2, size.height - 2);
    canvas
      ..save()
      ..clipRect(band)
      // The figures alone, so that the fades touch nothing else.
      ..saveLayer(band, Paint());
    for (final (geometry, place) in [(front, look.front), (back, look.back)]) {
      canvas
        ..save()
        ..translate(origin.dx, origin.dy)
        ..scale(scale)
        // One that waits outside is outside the wide tile too.
        ..translate(place.x + place.out * extra, place.y)
        ..scale(place.scale);
      paintFigure(
        canvas,
        geometry,
        palette: palette,
        muscles: () => _paintMuscles(canvas, geometry, look.fills),
      );
      canvas.restore();
    }
    _fadeEnds(canvas, size, look.fade);
    _fadeSides(canvas, size, look.sides, origin.dx, scale);
    canvas
      ..restore()
      ..restore();
  }

  void _paintMuscles(
    Canvas canvas,
    FigureGeometry geometry,
    List<Color> fills,
  ) {
    for (final MapEntry(key: muscle, value: path) in geometry.muscles.entries) {
      canvas.drawPath(path, Paint()..color = fills[muscle.index]);
    }
  }

  /// Only what is drawn already takes the colour of a fade, so that the card
  /// stays as clean as it is.
  Paint _veil(double strength) => Paint()
    ..blendMode = BlendMode.srcATop
    ..color = ground.withValues(alpha: strength);

  /// From the ground at [solid] to nothing at [clear], filling [area].
  void _fadeInto(
    Canvas canvas,
    Rect area,
    Offset solid,
    Offset clear,
    double strength,
  ) => canvas.drawRect(
    area,
    _veil(1)
      ..shader = ui.Gradient.linear(solid, clear, [
        ground.withValues(alpha: strength),
        ground.withValues(alpha: 0),
      ]),
  );

  void _fadeEnds(Canvas canvas, Size size, double strength) {
    if (strength == 0) return;
    final Size(:width, :height) = size;
    _fadeInto(
      canvas,
      Rect.fromLTRB(-width, 0, width * 2, 15),
      const Offset(0, 2),
      const Offset(0, 15),
      strength,
    );
    _fadeInto(
      canvas,
      Rect.fromLTRB(-width, height - 32, width * 2, height),
      Offset(0, height - 2),
      Offset(0, height - 32),
      strength,
    );
  }

  /// [left] is where the room starts.
  void _fadeSides(
    Canvas canvas,
    Size size,
    double strength,
    double left,
    double scale,
  ) {
    if (strength == 0) return;
    for (final (solid, clear, end) in [
      (37.0, 45.0, -size.width),
      (141.0, 133.0, size.width * 2),
    ]) {
      final from = left + solid * scale;
      final to = left + clear * scale;
      Rect span(double a, double b) =>
          Rect.fromLTRB(math.min(a, b), 0, math.max(a, b), size.height);
      // Flat where nothing is to be seen: a gradient dithers, and would leave
      // the hands as a faint grain.
      canvas.drawRect(span(end, from), _veil(strength));
      _fadeInto(
        canvas,
        span(from, to),
        Offset(from, 0),
        Offset(to, 0),
        strength,
      );
    }
  }

  @override
  bool shouldRepaint(_VolumePainter old) =>
      from != old.from ||
      to != old.to ||
      front != old.front ||
      back != old.back ||
      ground != old.ground ||
      palette != old.palette;
}
