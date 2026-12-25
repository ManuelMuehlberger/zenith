import 'dart:math';
import 'dart:ui' show Offset;

double _turn(Offset a, Offset b, Offset c) =>
    (b.dx - a.dx) * (c.dy - a.dy) - (c.dx - a.dx) * (b.dy - a.dy);

/// The outline with its corners made [round].
// policy: allow-public-api shared by the solid drawings
List<Offset> roundedOutline(List<Offset> outline, double round) {
  final count = outline.length;
  final result = <Offset>[];
  for (var i = 0; i < count; i++) {
    final at = outline[i];
    Offset towards(Offset other) {
      final way = other - at;
      return way * (min(round, way.distance / 2.2) / way.distance);
    }

    final before = towards(outline[(i + count - 1) % count]);
    final after = towards(outline[(i + 1) % count]);
    for (final t in const [0.0, .33, .67, 1.0]) {
      result.add(at + before * ((1 - t) * (1 - t)) + after * (t * t));
    }
  }
  return result;
}

/// The triangles that fill [outline], as places of its points. It goes around
/// against the clock and may have notches.
// policy: allow-public-api shared by the solid drawings
List<int> trianglesOf(List<Offset> outline) {
  final left = [for (var i = 0; i < outline.length; i++) i];
  final result = <int>[];
  var tried = 0;
  for (var i = 0; left.length > 2 && tried <= left.length;) {
    final at = i % left.length;
    final corner = [
      left[(at + left.length - 1) % left.length],
      left[at],
      left[(at + 1) % left.length],
    ];
    if (!_isEar(outline, left, corner)) {
      tried++;
      i++;
      continue;
    }
    result.addAll(corner);
    left.removeAt(at);
    tried = 0;
    i = at;
  }
  return result;
}

/// Whether nothing else of the outline lies in the triangle of [corner].
bool _isEar(List<Offset> outline, List<int> left, List<int> corner) {
  final [a, b, c] = [for (final place in corner) outline[place]];
  if (_turn(a, b, c) <= 0) return false;
  return !left.any((place) {
    if (corner.contains(place)) return false;
    final p = outline[place];
    return _turn(a, b, p) >= 0 && _turn(b, c, p) >= 0 && _turn(c, a, p) >= 0;
  });
}
