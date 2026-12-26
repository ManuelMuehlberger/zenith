/// Turns the geometry of a cover into pixels and keeps them.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../cover_paths.dart';

/// The corner of a cover of [size].
// policy: allow-public-api part of the cover component.
double coverCorner(double size) => math.min(size / 4, 24);

final _token = RegExp(r'[A-Za-z]|-?\d+(?:\.\d+)?');

/// Reads the few SVG path commands the covers use.
// policy: allow-public-api part of the cover component.
Path parseCoverPath(String d) {
  final tokens = [for (final match in _token.allMatches(d)) match[0]!];
  final path = Path();
  var i = 0;
  var x = 0.0;
  var y = 0.0;
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    final command = tokens[i++];
    switch (command) {
      case 'M':
        path.moveTo(x = next(), y = next());
      case 'L':
        path.lineTo(x = next(), y = next());
      case 'H':
        path.lineTo(x = next(), y);
      case 'V':
        path.lineTo(x, y = next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), x = next(), y = next());
      case 'A' || 'a':
        final radius = Radius.elliptical(next(), next());
        final rotation = next();
        final large = next() != 0;
        final clockwise = next() != 0;
        final relative = command == 'a';
        x = next() + (relative ? x : 0);
        y = next() + (relative ? y : 0);
        path.arcToPoint(
          Offset(x, y),
          radius: radius,
          rotation: rotation,
          largeArc: large,
          clockwise: clockwise,
        );
      case 'Z':
        path.close();
      default:
        throw FormatException('Unknown path command', d);
    }
  }
  return path;
}

final _transform = RegExp(r'(translate|scale|rotate)\(([^)]*)\)');

/// Reads an SVG transform list.
// policy: allow-public-api part of the cover component.
Matrix4 parseCoverTransform(String transform) {
  final matrix = Matrix4.identity();
  for (final match in _transform.allMatches(transform)) {
    final v = match[2]!.split(' ').map(double.parse).toList();
    switch (match[1]) {
      case 'translate':
        matrix.translateByDouble(v[0], v[1], 0, 1);
      case 'scale':
        matrix.scaleByDouble(v[0], v[1], 1, 1);
      default:
        matrix
          ..translateByDouble(v[1], v[2], 0, 1)
          ..rotateZ(v[0] * math.pi / 180)
          ..translateByDouble(-v[1], -v[2], 0, 1);
    }
  }
  return matrix;
}

/// A shape ready to paint on the square of 100.
class _Stroke {
  _Stroke(CoverShape shape)
    : path = _pathOf(shape),
      paint = Paint()
        ..color = shape.fill ?? shape.stroke!
        ..style = shape.fill != null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = shape.strokeWidth;
  final Path path;
  final Paint paint;

  static Path _pathOf(CoverShape shape) {
    final radius = shape.ringRadius;
    if (radius != null) {
      return Path()..addOval(
        Rect.fromCircle(center: const Offset(50, 50), radius: radius),
      );
    }
    final path = parseCoverPath(shape.d);
    final transform = shape.transform;
    return transform == null
        ? path
        : path.transform(parseCoverTransform(transform).storage);
  }
}

/// A cover with its parsed paths.
// policy: allow-public-api part of the cover component.
class PreparedCover {
  PreparedCover._(this.key, this.art)
    : _strokes = [for (final shape in art.shapes) _Stroke(shape)];
  final String key;
  final CoverArt art;
  final List<_Stroke> _strokes;
  late final List<CoverRun> runs = art.runs;
  final _bounds = <int, Rect>{};

  static const _limit = 200;
  static final _kept = <String, PreparedCover>{};

  /// The geometry of [spec], computed once while it is among the last used.
  static PreparedCover of(CoverSpec spec) {
    final key = [
      spec.style.index,
      spec.color.index,
      for (final e in spec.exercises)
        '${e.family.index}.${e.sets}.${e.firstReps}',
    ].join(' ');
    final cover = _kept.remove(key) ?? PreparedCover._(key, coverArt(spec));
    _kept[key] = cover;
    if (_kept.length > _limit) _kept.remove(_kept.keys.first);
    return cover;
  }

  /// The first [steps] steps, or all, on the square of 100.
  void paint(Canvas canvas, {int? steps}) {
    for (final run in runs) {
      if (run.step < (steps ?? art.steps)) paintRun(canvas, run);
    }
  }

  /// The shapes of [run] on the square of 100. Those in [tints] are that
  /// colour, as far as [tint] is towards it.
  void paintRun(
    Canvas canvas,
    CoverRun run, {
    Map<int, Color> tints = const {},
    double tint = 1,
  }) {
    for (var i = run.from; i < run.to; i++) {
      final stroke = _strokes[i];
      final to = tints[i];
      canvas.drawPath(
        stroke.path,
        to == null
            ? stroke.paint
            : (Paint.from(stroke.paint)
                ..color = Color.lerp(stroke.paint.color, to, tint)!),
      );
    }
  }

  /// Around the shapes of [step], which has at least one.
  Rect boundsOfStep(int step) => _bounds[step] ??= [
    for (final run in runs)
      if (run.step == step)
        for (var i = run.from; i < run.to; i++) _strokes[i].path.getBounds(),
  ].reduce((a, b) => a.expandToInclude(b));
}

/// Paints [content], on the square of 100, into the rounded square [rect].
/// The ghost fades the content and keeps its ground, as the prototype does.
// policy: allow-public-api part of the cover component.
void paintCoverSurface(
  Canvas canvas,
  Rect rect,
  double corner, {
  required Color background,
  required bool ghost,
  required void Function(Canvas canvas) content,
}) {
  const square = Rect.fromLTWH(0, 0, 100, 100);
  canvas
    ..save()
    ..clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(corner)))
    // One layer, so that the ground does not shine through at the corners.
    ..saveLayer(rect, Paint())
    ..translate(rect.left, rect.top)
    ..scale(rect.width / 100, rect.height / 100)
    ..drawRect(square, Paint()..color = background);
  if (ghost) {
    canvas.saveLayer(
      square,
      Paint()..color = background.withValues(alpha: CoverPalette.ghostOpacity),
    );
  }
  content(canvas);
  if (ghost) canvas.restore();
  canvas
    ..restore()
    ..restore();
}

/// The shadow of a large cover and the hairline around it (SZ2). Both lie
/// outside [rect].
// policy: allow-public-api part of the cover component.
void paintCoverEdge(
  Canvas canvas,
  Rect rect,
  double corner, {
  required bool shadow,
  required Color? ring,
}) {
  final shape = RRect.fromRectAndRadius(rect, Radius.circular(corner));
  if (shadow) {
    final soft = ZShadows.largeCover.single;
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(soft.blurRadius * 3))
          ..addRRect(shape),
      )
      ..drawRRect(shape.shift(soft.offset), soft.toPaint())
      ..restore();
  }
  if (ring != null) {
    canvas.drawDRRect(shape.inflate(1), shape, Paint()..color = ring);
  }
}

/// The painted covers, one image for each cover, size in pixels, corner and
/// number of steps. The longest unused ones are disposed once [maxBytes] is reached.
// policy: allow-public-api part of the cover component.
class CoverImages {
  CoverImages({this.maxBytes = 12 * 1024 * 1024});
  static final shared = CoverImages();

  final int maxBytes;
  final _kept = <(String, int, double, int), ui.Image>{};
  var _bytes = 0;

  int get length => _kept.length;
  int get bytes => _bytes;

  static int _sizeOf(ui.Image image) => image.width * image.height * 4;

  /// A square of [pixels] with the first [steps] of [cover]. The image is only
  /// valid until the next call. Drawing it at once is safe, because the canvas
  /// holds on to the pixels.
  ui.Image of(
    PreparedCover cover, {
    required int pixels,
    required double corner,
    required int steps,
  }) {
    final key = (cover.key, pixels, corner, steps);
    final kept = _kept.remove(key);
    if (kept != null) return _kept[key] = kept;
    final image = _render(cover, pixels, corner, steps);
    _kept[key] = image;
    _bytes += _sizeOf(image);
    while (_bytes > maxBytes && _kept.length > 1) {
      final oldest = _kept.remove(_kept.keys.first)!;
      _bytes -= _sizeOf(oldest);
      oldest.dispose();
    }
    return image;
  }

  void clear() {
    for (final image in _kept.values) {
      image.dispose();
    }
    _kept.clear();
    _bytes = 0;
  }

  static ui.Image _render(
    PreparedCover cover,
    int pixels,
    double corner,
    int steps,
  ) {
    final recorder = ui.PictureRecorder();
    final size = pixels.toDouble();
    paintCoverSurface(
      Canvas(recorder),
      Rect.fromLTWH(0, 0, size, size),
      corner,
      background: cover.art.background,
      ghost: cover.art.ghost,
      content: (canvas) => cover.paint(canvas, steps: steps),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(pixels, pixels);
    picture.dispose();
    return image;
  }
}
