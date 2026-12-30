import 'dart:math' as math;
import 'dart:ui';

import '../../domain/muscle.dart';
import '../figure_paths.dart';

/// One side of one figure in the coordinates of the view box, x from -90 to
/// 90. Every path is built when it is first needed and then kept.
class FigureGeometry {
  FigureGeometry._(this._data);

  factory FigureGeometry.of(FigureShape shape, FigureSide side) =>
      _built.putIfAbsent((
        shape,
        side,
      ), () => FigureGeometry._(figureData[(shape, side)]!));

  static final _built = <(FigureShape, FigureSide), FigureGeometry>{};

  final FigureData _data;

  late final Path behind = _path(_data.behind);
  late final Path body = _path(_data.body);
  late final Path detail = _path(_data.detail);
  late final Path hair = _path(_data.hair);
  late final Path ponytail = _path(_data.ponytail);

  /// The muscles this side shows.
  late final Map<Muscle, Path> muscles = {
    for (final MapEntry(:key, :value) in _data.muscles.entries)
      key: _path(value),
  };

  /// The parts of the split muscles that this side shows.
  late final Map<MusclePart, Path> parts = {
    for (final MapEntry(:key, :value) in _data.parts.entries)
      key: _path(_shapesOf(_data.muscles[key.muscle]!, value)),
  };

  late final Map<MusclePart, List<List<Offset>>> _partOutlines = {
    for (final MapEntry(:key, :value) in _data.parts.entries)
      key: _outline(_shapesOf(_data.muscles[key.muscle]!, value)),
  };

  late final Map<Muscle, List<List<Offset>>> _outlines = {
    for (final MapEntry(:key, :value) in _data.muscles.entries)
      key: _outline(value),
  };

  /// The muscle that contains [point], else the nearest one within [reach].
  /// Neck and knees are drawn in [detail] and belong to no muscle.
  Muscle? muscleAt(Offset point, double reach) {
    for (final MapEntry(key: muscle, value: path) in muscles.entries) {
      if (path.contains(point)) return muscle;
    }
    if (detail.contains(point)) return null;
    Muscle? nearest;
    var best = reach;
    for (final MapEntry(key: muscle, value: outlines) in _outlines.entries) {
      for (final outline in outlines) {
        final distance = _distance(point, outline);
        if (distance <= best) {
          best = distance;
          nearest = muscle;
        }
      }
    }
    return nearest;
  }

  /// The part of [muscle] that contains [point], else the nearest one. Null
  /// where the muscle has no parts on this side.
  MusclePart? partAt(Offset point, Muscle muscle) {
    MusclePart? nearest;
    var best = double.infinity;
    for (final MapEntry(key: part, value: path) in parts.entries) {
      if (part.muscle != muscle) continue;
      if (path.contains(point)) return part;
      for (final outline in _partOutlines[part]!) {
        final distance = _distance(point, outline);
        if (distance < best) {
          best = distance;
          nearest = part;
        }
      }
    }
    return nearest;
  }
}

/// The shapes with the [numbers] out of [values], in the same form.
List<int> _shapesOf(List<int> values, List<int> numbers) {
  final shapes = <List<int>>[];
  for (var index = 0; index < values.length;) {
    final end = index + 3 + values[index] * 4;
    shapes.add(values.sublist(index, end));
    index = end;
  }
  return [for (final number in numbers) ...shapes[number]];
}

/// Reads the form of scripts/generate_figure.py, one closed shape at a time.
void _walk(
  List<int> values, {
  required void Function(Offset start) begin,
  required void Function(Offset control, Offset end) curve,
}) {
  var index = 0;
  while (index < values.length) {
    final curves = values[index];
    var x = values[index + 1];
    var y = values[index + 2];
    index += 3;
    begin(Offset(x / 10, y / 10));
    for (var i = 0; i < curves; i++, index += 4) {
      final control = Offset(
        (x + values[index]) / 10,
        (y + values[index + 1]) / 10,
      );
      x += values[index + 2];
      y += values[index + 3];
      curve(control, Offset(x / 10, y / 10));
    }
  }
}

Path _path(List<int> values) {
  final path = Path();
  var open = false;
  _walk(
    values,
    begin: (start) {
      if (open) path.close();
      open = true;
      path.moveTo(start.dx, start.dy);
    },
    curve: (control, end) =>
        path.quadraticBezierTo(control.dx, control.dy, end.dx, end.dy),
  );
  if (open) path.close();
  return path;
}

/// Each shape as a line through its curves, close enough to measure to.
List<List<Offset>> _outline(List<int> values) {
  final outlines = <List<Offset>>[];
  _walk(
    values,
    begin: (start) => outlines.add([start]),
    curve: (control, end) {
      final from = outlines.last.last;
      for (final t in const [0.25, 0.5, 0.75, 1.0]) {
        outlines.last.add(
          Offset.lerp(
            Offset.lerp(from, control, t),
            Offset.lerp(control, end, t),
            t,
          )!,
        );
      }
    },
  );
  return outlines;
}

double _distance(Offset point, List<Offset> line) {
  var best = double.infinity;
  for (var i = 1; i < line.length; i++) {
    final from = line[i - 1];
    final step = line[i] - from;
    final length = step.distanceSquared;
    final off = point - from;
    final along = length == 0
        ? 0.0
        : ((off.dx * step.dx + off.dy * step.dy) / length).clamp(0.0, 1.0);
    best = math.min(best, (off - step * along).distance);
  }
  return best;
}
