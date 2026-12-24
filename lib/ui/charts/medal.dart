import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../press.dart';
import 'medal_face.dart';

enum MedalKind { record, weeks, workouts }

/// A flat disc. [progress] draws an open medal. [turn] is in degrees, narrows
/// the disc and shows its edge. A [turnable] medal is turned by dragging
/// sideways, runs on after that, and a tap shows the other side.
class Medal extends StatefulWidget {
  const Medal({
    required this.value,
    required this.unit,
    required this.kind,
    required this.size,
    this.progress,
    this.turn = 0,
    this.turnable = false,
    this.valueSize,
    super.key,
  }) : first = false;

  /// The medal of the first workout: ink, a 1 and no unit. It says nothing to
  /// screen readers, its tile does.
  const Medal.first({required this.size, super.key})
    : value = '1',
      unit = '',
      kind = MedalKind.workouts,
      progress = null,
      turn = 0,
      turnable = false,
      valueSize = 40,
      first = true;
  final String value;
  final String unit;
  final MedalKind kind;
  final double size;
  final double? progress;
  final double turn;
  final bool turnable;

  /// The size of the number, where it is not the usual one for [size].
  final double? valueSize;
  final bool first;

  @override
  State<Medal> createState() => _MedalState();
}

class _MedalState extends State<Medal> with SingleTickerProviderStateMixin {
  /// The degrees the medal is turned by. Only the painter listens.
  late final _turn = AnimationController.unbounded(
    value: widget.turn,
    vsync: this,
  );
  var _start = 0.0;
  var _travel = 0.0;

  /// Degrees of the last movement, which the medal runs on with.
  var _last = 0.0;

  @override
  void didUpdateWidget(Medal old) {
    super.didUpdateWidget(old);
    if (widget.turn != old.turn) _turn.value = widget.turn;
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _hold(DragStartDetails drag) {
    _turn.stop();
    _start = _turn.value;
    _travel = 0;
    _last = 0;
  }

  void _spin(DragUpdateDetails drag) {
    _last = drag.delta.dx * 0.8;
    _travel += _last;
    _turn.value = _start + _travel;
  }

  void _let(DragEndDetails drag) {
    if (ZMotion.calm(context)) return;
    final perFrame = _last.clamp(-24.0, 24.0);
    // It keeps 95% of its speed from one frame of 60 to the next.
    _turn.animateWith(
      FrictionSimulation(
        math.pow(0.95, 60).toDouble(),
        _turn.value,
        perFrame * 60,
        tolerance: const Tolerance(velocity: 6),
      ),
    );
  }

  void _flip() {
    final next = _turn.value + 180;
    if (ZMotion.calm(context)) {
      _turn.value = next;
    } else {
      _turn.animateTo(next, duration: ZMotion.card, curve: ZMotion.settle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = '${widget.value} ${widget.unit}';
    final disc = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _painter(context),
      ),
    );
    if (widget.first) return ExcludeSemantics(child: disc);
    if (!widget.turnable) {
      return Semantics(label: label, excludeSemantics: true, child: disc);
    }
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragStart: _hold,
      onHorizontalDragUpdate: _spin,
      onHorizontalDragEnd: _let,
      child: ZTap(
        label: '$label, turn it',
        onTap: _flip,
        corner: widget.size / 2,
        child: disc,
      ),
    );
  }

  _MedalPainter _painter(BuildContext context) {
    final z = context.z;
    final open = widget.progress != null;
    final (base, ink) = widget.first
        ? (z.ink, z.onNight)
        : open
        ? (z.page, z.inkSoft)
        : switch (widget.kind) {
            MedalKind.record => (MedalPalette.record, MedalPalette.onRecord),
            MedalKind.weeks => (MedalPalette.weeks, MedalPalette.onWeeks),
            MedalKind.workouts => (
              MedalPalette.workouts,
              MedalPalette.onWorkouts,
            ),
          };
    return _MedalPainter(
      turn: _turn,
      value: widget.value,
      unit: widget.unit.isEmpty ? null : widget.unit,
      base: base,
      ink: ink,
      progress: widget.progress,
      turnable: widget.turnable,
      valueSize: widget.valueSize,
    );
  }
}

class _MedalPainter extends CustomPainter {
  _MedalPainter({
    required this.turn,
    required this.value,
    required this.unit,
    required this.base,
    required this.ink,
    required this.progress,
    required this.turnable,
    required this.valueSize,
  }) : super(repaint: turn);
  final Animation<double> turn;
  final String value;
  final String? unit;
  final Color base;
  final Color ink;
  final double? progress;
  final bool turnable;
  final double? valueSize;

  /// The name on the back.
  static const _back = 'Zenith';

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (progress case final share?) {
      _open(canvas, rect, share);
    } else if (!turnable && turn.value == 0) {
      final shadow = ZShadows.medal.single;
      canvas.drawCircle(
        rect.center + shadow.offset,
        rect.width / 2,
        shadow.toPaint(),
      );
      _face(canvas, rect);
    } else {
      _turned(canvas, rect);
    }
  }

  /// The disc in space: tipped back a little, turned, with its thickness
  /// drawn as a pile of discs behind the face.
  void _turned(Canvas canvas, Rect rect) {
    final angle = turn.value * math.pi / 180;
    final front = math.cos(angle) >= 0;
    final scale = rect.width / 208;
    final view = Matrix4.translationValues(rect.center.dx, rect.center.dy, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / (900 * scale)))
      ..rotateX(8 * math.pi / 180)
      ..rotateY(angle);
    void at(double depth, VoidCallback draw, {bool mirrored = false}) {
      final matrix = view.clone()..translateByDouble(0, 0, depth * scale, 1);
      if (mirrored) matrix.rotateY(math.pi);
      matrix.translateByDouble(-rect.center.dx, -rect.center.dy, 0, 1);
      canvas
        ..save()
        ..transform(matrix.storage);
      draw();
      canvas.restore();
    }

    for (var step = 0; step <= 8; step++) {
      final layer = front ? 8 - step : step;
      final color = layer == 0 || layer == 8
          ? MedalPalette.rimEnd
          : MedalPalette.rim;
      at(-2.0 * layer, () {
        canvas.drawCircle(rect.center, rect.width / 2, Paint()..color = color);
      });
    }
    front
        ? at(1, () => _face(canvas, rect))
        : at(-17, () => _face(canvas, rect, back: true), mirrored: true);
  }

  void _face(Canvas canvas, Rect rect, {bool back = false}) {
    paintDisc(canvas, rect, base);
    // Light from above, shade at the lower edge.
    _inset(canvas, rect, const Offset(0, 2), 2, MedalPalette.highlight);
    _inset(canvas, rect, const Offset(0, -4), 6, MedalPalette.shade);
    // Light ink stands on a dark disc.
    final emboss = ink == MedalPalette.onWorkouts || ink.computeLuminance() > .5
        ? const Shadow(color: MedalPalette.embossDark, offset: Offset(0, -1))
        : const Shadow(color: MedalPalette.embossLight, offset: Offset(0, 1));
    if (back) {
      final size = 22 * rect.width / 208;
      _texts(canvas, rect, [_wide(_back, size, emboss)], 0);
      return;
    }
    _numbers(canvas, rect, emboss);
  }

  void _inset(
    Canvas canvas,
    Rect rect,
    Offset offset,
    double blur,
    Color color,
  ) {
    final hole = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(20))
      ..addOval(rect.shift(offset));
    canvas
      ..save()
      ..clipPath(Path()..addOval(rect))
      ..drawPath(
        hole,
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
      )
      ..restore();
  }

  void _open(Canvas canvas, Rect rect, double share) {
    final ring = rect.deflate(2.5);
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = color;
    canvas
      ..drawCircle(rect.center, rect.width / 2 - 5, Paint()..color = base)
      ..drawCircle(ring.center, ring.width / 2, stroke(MedalPalette.track))
      ..drawArc(
        ring,
        -math.pi / 2,
        2 * math.pi * share.clamp(0, 1),
        false,
        stroke(MedalPalette.progress),
      );
    _numbers(canvas, rect, null);
  }

  TextSpan _wide(String text, double size, Shadow? shadow) => TextSpan(
    text: text,
    style: ZText.number.copyWith(
      fontSize: size,
      letterSpacing: -0.02 * size,
      color: ink,
      shadows: [?shadow],
    ),
  );

  void _numbers(Canvas canvas, Rect rect, Shadow? shadow) {
    final large = rect.width >= 150;
    final number = valueSize ?? rect.width * (large ? 64 / 208 : 28 / 104);
    final small = large ? rect.width * 22 / 208 : 13.0;
    _texts(canvas, rect, [
      _wide(value, number, shadow),
      if (unit case final unit?)
        TextSpan(
          text: unit,
          style: ZText.tiny.copyWith(
            fontSize: small,
            fontVariations: const [FontVariation('wght', 750)],
            height: 1,
            color: ink,
            shadows: [?shadow],
          ),
        ),
    ], large ? 4 : 2);
  }

  /// Lines under each other in the middle of the disc. Long ones shrink. The
  /// text is part of the drawing, so it does not follow the text size of the
  /// phone.
  void _texts(Canvas canvas, Rect rect, List<TextSpan> spans, double gap) {
    final lines = [
      for (final span in spans)
        TextPainter(text: span, textDirection: TextDirection.ltr)..layout(),
    ];
    var height = gap * (lines.length - 1);
    var width = 0.0;
    for (final line in lines) {
      height += line.height;
      width = math.max(width, line.width);
    }
    final scale = math.min(1.0, rect.width * 0.72 / math.max(1, width));
    canvas
      ..save()
      ..translate(rect.center.dx, rect.center.dy)
      ..scale(scale);
    var top = -height / 2;
    for (final line in lines) {
      line.paint(canvas, Offset(-line.width / 2, top));
      top += line.height + gap;
      line.dispose();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MedalPainter old) =>
      value != old.value ||
      unit != old.unit ||
      base != old.base ||
      ink != old.ink ||
      progress != old.progress ||
      turnable != old.turnable ||
      valueSize != old.valueSize;
}
