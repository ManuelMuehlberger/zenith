import 'dart:math';
import 'dart:typed_data';

/// Cuts the triangles of a surface until no side of them is too long. The new
/// points go behind the ones that are there.
// policy: allow-public-api a part of Mesh
class MeshCut {
  MeshCut(this._points, this._facing, double longest)
    : _most = longest * longest,
      _count = _points.length ~/ 3;
  final double _most;
  Float32List _points;
  Float32List _facing;
  int _count;

  Float32List get points => _of(_points);
  Float32List get facing => _of(_facing);

  Float32List _of(Float32List all) => all.length == _count * 3
      ? all
      : Float32List.fromList(Float32List.sublistView(all, 0, _count * 3));

  /// [triangles] with every side that is too long cut in the middle, or null
  /// when there is none.
  Uint16List? halved(Uint16List triangles) {
    // The place of the point in the middle of each side, -1 without one.
    final halves = Int32List(triangles.length);
    final between = <int, int>{};
    var cuts = 0;
    for (var i = 0; i < triangles.length; i++) {
      final a = triangles[i];
      final b = triangles[i % 3 == 2 ? i - 2 : i + 1];
      if (!_isLong(a, b)) {
        halves[i] = -1;
        continue;
      }
      halves[i] = between[min(a, b) << 16 | max(a, b)] ??= _between(a, b);
      cuts++;
    }
    if (cuts == 0) return null;
    // Every cut makes one triangle more.
    final result = Uint16List(triangles.length + cuts * 3);
    var to = 0;
    for (var i = 0; i < triangles.length; i += 3) {
      to = _split(triangles, halves, i, result, to);
    }
    return result;
  }

  bool _isLong(int a, int b) {
    final x = _points[a * 3] - _points[b * 3];
    final y = _points[a * 3 + 1] - _points[b * 3 + 1];
    final z = _points[a * 3 + 2] - _points[b * 3 + 2];
    return x * x + y * y + z * z > _most;
  }

  /// Adds the point halfway from [a] to [b] and gives its place.
  int _between(int a, int b) {
    final at = _count * 3;
    if (at == _points.length) {
      _points = Float32List(at * 2)..setAll(0, _points);
      _facing = Float32List(at * 2)..setAll(0, _facing);
    }
    var length = 0.0;
    for (var i = 0; i < 3; i++) {
      _points[at + i] = (_points[a * 3 + i] + _points[b * 3 + i]) / 2;
      final part = _facing[a * 3 + i] + _facing[b * 3 + i];
      _facing[at + i] = part;
      length += part * part;
    }
    length = sqrt(length);
    for (var i = 0; i < 3; i++) {
      _facing[at + i] = length < .01
          ? _facing[a * 3 + i]
          : _facing[at + i] / length;
    }
    return _count++;
  }

  /// Writes the triangle at [i], cut at the [halves] of its sides, into [into]
  /// from [to] on. Gives the place after it.
  static int _split(
    Uint16List all,
    Int32List halves,
    int i,
    Uint16List into,
    int to,
  ) {
    var end = to;
    void add(int a, int b, int c) {
      into[end] = a;
      into[end + 1] = b;
      into[end + 2] = c;
      end += 3;
    }

    // Turned so that the first side is cut, and the last one is not, if there
    // is such a turn.
    var first = 0;
    while (first < 2 &&
        (halves[i + first] < 0 || halves[i + (first + 2) % 3] >= 0)) {
      first++;
    }
    final second = (first + 1) % 3;
    final third = (first + 2) % 3;
    final (a, b, c) = (all[i + first], all[i + second], all[i + third]);
    final ab = halves[i + first];
    final bc = halves[i + second];
    final ca = halves[i + third];
    if (ab < 0) {
      add(a, b, c);
    } else if (bc < 0) {
      add(a, ab, c);
      add(ab, b, c);
    } else if (ca < 0) {
      add(ab, b, bc);
      add(a, ab, bc);
      add(a, bc, c);
    } else {
      add(a, ab, ca);
      add(ab, b, bc);
      add(ca, bc, c);
      add(ab, bc, ca);
    }
    return end;
  }
}
