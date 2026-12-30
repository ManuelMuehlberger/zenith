import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/muscle.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'figure/geometry.dart';
import 'figure_paths.dart';
import 'icons.dart';
import 'press.dart';

/// How a muscle is filled.
enum MuscleTone { none, light, medium, strong, main, helper }

/// Tones from amounts: share of the largest value, limits 0.35 and 0.8.
Map<K, MuscleTone> tonesFor<K>(Map<K, double> amounts) {
  var largest = 0.0;
  for (final amount in amounts.values) {
    if (amount > largest) largest = amount;
  }
  return {
    for (final MapEntry(key: muscle, value: amount) in amounts.entries)
      muscle: amount <= 0
          ? MuscleTone.none
          : amount / largest < 0.35
          ? MuscleTone.light
          : amount / largest < 0.8
          ? MuscleTone.medium
          : MuscleTone.strong,
  };
}

/// The colours of a figure on a card, or [onDark] on what is dark in both
/// appearances.
FigureTones _tonesOn(FigureTones? palette, bool onDark) =>
    onDark ? FigureTones.onDark : palette ?? FigureTones.inLight;

/// The colour of a muscle in [tone]. Give `context.art.figure` as [palette]
/// where the figure is not [onDark].
// policy: allow-public-api the Home tile paints the figure moving.
Color figureFill(MuscleTone tone, {bool onDark = false, FigureTones? palette}) {
  final colours = _tonesOn(palette, onDark);
  return switch (tone) {
    MuscleTone.none => colours.none,
    MuscleTone.light => colours.light,
    MuscleTone.medium => colours.medium,
    MuscleTone.strong => colours.strong,
    MuscleTone.main => FigurePalette.main,
    MuscleTone.helper => colours.helper,
  };
}

/// Paints a figure in the coordinates of its view box. [muscles] paints them,
/// between the body and the hair. For [palette] see [figureFill].
// policy: allow-public-api the Home tile paints the figure moving.
void paintFigure(
  Canvas canvas,
  FigureGeometry geometry, {
  required VoidCallback muscles,
  bool onDark = false,
  FigureTones? palette,
}) {
  final colours = _tonesOn(palette, onDark);
  final tail = Paint()..color = colours.ponytail;
  canvas
    ..drawPath(geometry.behind, tail)
    ..drawPath(geometry.body, Paint()..color = colours.body)
    ..drawPath(geometry.detail, Paint()..color = colours.detail);
  muscles();
  canvas
    ..drawPath(geometry.hair, Paint()..color = colours.hair)
    ..drawPath(geometry.ponytail, tail);
}

/// Fits its box, view box 180 × 392. With [onTap] every muscle is a button.
/// A change of [side] turns the figure, a change of [tones] fades. A muscle
/// with any part in [partTones] is painted part by part.
class BodyFigure extends StatefulWidget {
  const BodyFigure({
    required this.shape,
    required this.side,
    required this.tones,
    this.selected,
    this.onTap,
    this.onDark = false,
    this.fills = const {},
    this.values = const {},
    this.partTones = const {},
    this.selectedPart,
    this.onTapPart,
    required this.semanticLabel,
    super.key,
  });
  final FigureShape shape;
  final FigureSide side;
  final Map<Muscle, MuscleTone> tones;
  final Muscle? selected;
  final ValueChanged<Muscle>? onTap;
  final bool onDark;
  final String semanticLabel;

  /// Colours of their own, for muscles that do not take one of the tones.
  final Map<Muscle, Color> fills;

  /// What a screen reader says of a muscle, instead of its tone.
  final Map<Muscle, String> values;

  /// Tones of parts. Those of a split muscle that are missing are not worked.
  final Map<MusclePart, MuscleTone> partTones;

  /// Outlined instead of [selected].
  final MusclePart? selectedPart;

  /// A tap on a part of the [selected] muscle. Other taps go to [onTap].
  final ValueChanged<MusclePart>? onTapPart;

  @override
  State<BodyFigure> createState() => _BodyFigureState();
}

class _BodyFigureState extends State<BodyFigure> with TickerProviderStateMixin {
  /// How far a tap may miss a muscle (FG3).
  static const _reach = 11.0;
  static const _target = 44.0;

  late final _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );
  late FigureTones _palette;
  List<Color>? _from;
  late List<Color> _to;

  FigureGeometry get _geometry => FigureGeometry.of(widget.shape, widget.side);

  /// The fills in the order of [Muscle], then the glows in the same order,
  /// then the fills of the parts in the order of [MusclePart], so that all fade
  /// together.
  static List<Color> _colorsOf(BodyFigure figure, FigureTones palette) => [
    for (final muscle in Muscle.values)
      figure.fills[muscle] ??
          figureFill(
            figure.tones[muscle] ?? MuscleTone.none,
            onDark: figure.onDark,
            palette: palette,
          ),
    for (final muscle in Muscle.values)
      figure.onDark && figure.tones[muscle] == MuscleTone.main
          ? FigurePalette.glowOnDark
          : FigurePalette.glowOnDark.withAlpha(0),
    for (final part in MusclePart.values)
      figureFill(
        figure.partTones[part] ?? MuscleTone.none,
        onDark: figure.onDark,
        palette: palette,
      ),
  ];

  List<Color> get _colors => _fade.isCompleted
      ? _to
      : [
          for (var i = 0; i < _to.length; i++)
            Color.lerp(_from![i], _to[i], _fade.value)!,
        ];

  void _play(AnimationController controller) {
    if (ZMotion.calm(context)) {
      controller.value = 1;
    } else {
      controller.forward(from: 0);
    }
  }

  /// Fades to the colours of the widget and of the appearance.
  void _recolor() {
    final colors = _colorsOf(widget, _palette);
    if (_from == null) {
      _from = _to = colors;
    } else if (!listEquals(colors, _to)) {
      _from = _colors;
      _to = colors;
      _play(_fade);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _palette = context.art.figure;
    _recolor();
  }

  @override
  void didUpdateWidget(BodyFigure old) {
    super.didUpdateWidget(old);
    _recolor();
    if (widget.side != old.side) _play(_turn);
  }

  @override
  void dispose() {
    _fade.dispose();
    _turn.dispose();
    super.dispose();
  }

  Widget _drawing(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _turn,
      builder: (context, child) => Transform.scale(
        scaleX: 0.05 + 0.95 * Curves.easeOut.transform(_turn.value),
        scaleY: 1,
        child: child,
      ),
      child: AnimatedBuilder(
        animation: _fade,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _FigurePainter(
            geometry: _geometry,
            colors: _colors,
            split: {for (final part in widget.partTones.keys) part.muscle},
            selected: widget.selected,
            selectedPart: widget.selectedPart,
            outline: widget.onDark ? context.z.onNight : context.z.ink,
            onDark: widget.onDark,
            palette: _palette,
          ),
        ),
      ),
    ),
  );

  /// The box around [muscle], large enough to be hit and inside [size].
  Rect _boxOf(Muscle muscle, Size size) {
    final fit = _Fit(size);
    final bounds = fit.rect(_geometry.muscles[muscle]!.getBounds());
    final width = math.min(math.max(bounds.width, _target), size.width);
    final height = math.min(math.max(bounds.height, _target), size.height);
    return Rect.fromLTWH(
      (bounds.center.dx - width / 2).clamp(0, size.width - width),
      (bounds.center.dy - height / 2).clamp(0, size.height - height),
      width,
      height,
    );
  }

  Widget _button(BuildContext context, Muscle muscle, Size size) {
    final rect = _boxOf(muscle, size);
    void tap() => widget.onTap!(muscle);
    return Positioned.fromRect(
      key: ValueKey(muscle),
      rect: rect,
      child: Semantics(
        container: true,
        button: true,
        selected: muscle == widget.selected,
        label: muscle.label,
        value:
            widget.values[muscle] ??
            switch (widget.tones[muscle]) {
              MuscleTone.main => 'Main',
              MuscleTone.helper => 'Helps, counts half',
              _ => null,
            },
        sortKey: OrdinalSortKey(muscle.index.toDouble()),
        onTap: tap,
        excludeSemantics: true,
        // Fingers go to the shapes below, this is for keyboard and switch.
        child: IgnorePointer(
          child: ZPress.custom(
            onTap: tap,
            builder: (focused) => focused
                ? CustomPaint(
                    painter: _FocusPainter(
                      _geometry.muscles[muscle]!,
                      _Fit(size),
                      rect.topLeft,
                      widget.onDark ? context.z.accent : context.z.ink,
                    ),
                  )
                : const SizedBox.expand(),
          ),
        ),
      ),
    );
  }

  /// A tap on the drawing, at [point] of the view box.
  void _tapAt(Offset point, double reach) {
    final muscle = _geometry.muscleAt(point, reach);
    if (muscle == null) return;
    final part = muscle == widget.selected && widget.onTapPart != null
        ? _geometry.partAt(point, muscle)
        : null;
    if (part != null) return widget.onTapPart!(part);
    widget.onTap!(muscle);
  }

  Widget _tappable(BuildContext context, BoxConstraints constraints) {
    final size = constraints.biggest;
    final fit = _Fit(size);
    // The largest first, so that a small one on top can still be found.
    double area(Muscle muscle) {
      final box = _boxOf(muscle, size);
      return box.width * box.height;
    }

    final muscles = _geometry.muscles.keys.toList()
      ..sort((a, b) => area(b).compareTo(area(a)));
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (details) =>
                _tapAt(fit.toView(details.localPosition), _reach / fit.scale),
            child: _drawing(context),
          ),
        ),
        for (final muscle in muscles) _button(context, muscle, size),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: widget.semanticLabel,
    child: AspectRatio(
      aspectRatio: figureWidth / figureHeight,
      child: widget.onTap == null
          ? _drawing(context)
          : LayoutBuilder(builder: _tappable),
    ),
  );
}

/// The round button that turns a figure. It says which side it will show.
class FigureTurnButton extends StatelessWidget {
  const FigureTurnButton({required this.side, required this.onTap, super.key});

  /// The side shown now.
  final FigureSide side;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: side == FigureSide.front ? 'Show the back' : 'Show the front',
    onTap: onTap,
    corner: 24,
    child: Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: context.z.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: ZGlyph(ZIcon.turn, size: 22, color: context.z.ink),
    ),
  );
}

/// Where the view box lies in a box of any size: as large as fits, centred.
class _Fit {
  factory _Fit(Size size) {
    final scale = math.min(
      size.width / figureWidth,
      size.height / figureHeight,
    );
    return _Fit._(
      scale,
      size.width / 2,
      (size.height - figureHeight * scale) / 2,
    );
  }

  _Fit._(this.scale, this.middle, this.top);

  final double scale;

  /// The view box has x = 0 in its middle.
  final double middle;
  final double top;

  void apply(Canvas canvas) => canvas
    ..translate(middle, top)
    ..scale(scale);

  Offset toView(Offset point) =>
      Offset((point.dx - middle) / scale, (point.dy - top) / scale);

  Rect rect(Rect view) => Rect.fromLTRB(
    middle + view.left * scale,
    top + view.top * scale,
    middle + view.right * scale,
    top + view.bottom * scale,
  );
}

class _FigurePainter extends CustomPainter {
  const _FigurePainter({
    required this.geometry,
    required this.colors,
    required this.split,
    required this.selected,
    required this.selectedPart,
    required this.outline,
    required this.onDark,
    required this.palette,
  });
  final FigureTones palette;
  final FigureGeometry geometry;
  final List<Color> colors;

  /// The muscles painted part by part.
  final Set<Muscle> split;
  final Muscle? selected;
  final MusclePart? selectedPart;
  final Color outline;
  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    _Fit(size).apply(canvas);
    paintFigure(
      canvas,
      geometry,
      onDark: onDark,
      palette: palette,
      muscles: () => _paintMuscles(canvas),
    );
  }

  void _paintMuscles(Canvas canvas) {
    const glow = MaskFilter.blur(BlurStyle.normal, 4);
    for (final MapEntry(key: muscle, value: path) in geometry.muscles.entries) {
      final color = colors[Muscle.values.length + muscle.index];
      if (color.a == 0) continue;
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..maskFilter = glow,
      );
    }
    for (final MapEntry(key: muscle, value: path) in geometry.muscles.entries) {
      if (split.contains(muscle) && _paintParts(canvas, muscle)) continue;
      canvas.drawPath(path, Paint()..color = colors[muscle.index]);
    }
    final chosen = geometry.parts[selectedPart] ?? geometry.muscles[selected];
    if (chosen == null) return;
    canvas.drawPath(
      chosen,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = outline,
    );
  }

  /// Whether this side has parts of [muscle] to paint.
  bool _paintParts(Canvas canvas, Muscle muscle) {
    var painted = false;
    for (final MapEntry(key: part, value: path) in geometry.parts.entries) {
      if (part.muscle != muscle) continue;
      final color = colors[2 * Muscle.values.length + part.index];
      canvas.drawPath(path, Paint()..color = color);
      painted = true;
    }
    return painted;
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      geometry != old.geometry ||
      !setEquals(split, old.split) ||
      selected != old.selected ||
      selectedPart != old.selectedPart ||
      outline != old.outline ||
      onDark != old.onDark ||
      palette != old.palette ||
      !listEquals(colors, old.colors);
}

/// The outline of keyboard focus, 3 wide around the shapes of a muscle (BT8).
class _FocusPainter extends CustomPainter {
  const _FocusPainter(this.path, this.fit, this.origin, this.color);
  final Path path;
  final _Fit fit;

  /// Where this painter lies in the box of the figure.
  final Offset origin;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(-origin.dx, -origin.dy);
    fit.apply(canvas);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 / fit.scale
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_FocusPainter old) =>
      path != old.path || origin != old.origin || color != old.color;
}
