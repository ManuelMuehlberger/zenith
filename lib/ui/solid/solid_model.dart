import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'light.dart';
import 'mesh.dart';
import 'space.dart';

/// One solid of a [SolidGroup].
// policy: allow-public-api shared by the solid drawings
class SolidPart {
  const SolidPart(this.mesh, this.pose, this.stuff, {this.nearer = 0});
  final Mesh mesh;
  final Pose pose;
  final Stuff stuff;

  /// How much nearer it counts than it is. A part that lies on another one, or
  /// goes around it, is not covered by it then.
  final double nearer;
}

/// Solids that move together. What was worked out for a picture is kept until
/// the group moves or is seen from somewhere else.
// policy: allow-public-api shared by the solid drawings
class SolidGroup {
  SolidGroup(this.parts);
  final List<SolidPart> parts;

  _Seen? _last;

  _Seen _seenBy(Camera camera, Pose pose) {
    final last = _last;
    if (last != null && last.camera == camera && last.pose.same(pose)) {
      return last;
    }
    return _last = _Seen(parts, camera, pose);
  }

  /// Its shadow on the floor at [floor].
  Path shade(Camera camera, Pose pose, double floor) =>
      _seenBy(camera, pose).shade(parts, floor);
}

/// Draws [groups], each at its pose, as one body: all their triangles are put
/// in order from the far to the near ones, so that the groups may stand in and
/// around each other.
// policy: allow-public-api shared by the solid drawings
void drawGroups(Canvas canvas, Camera camera, List<(SolidGroup, Pose)> groups) {
  final seen = [
    for (final (group, pose) in groups) group._seenBy(camera, pose),
  ];
  final points = seen.fold(0, (sum, one) => sum + one.colours.length);
  final places = Float32List(points * 2);
  final colours = Int32List(points);
  final starts = <int>[];
  var start = 0;
  for (final one in seen) {
    places.setAll(start * 2, one.places);
    colours.setAll(start, one.colours);
    starts.add(start);
    start += one.colours.length;
  }
  final triangles = _merged(seen, starts);
  if (triangles.isEmpty) return;
  final vertices = Vertices.raw(
    VertexMode.triangles,
    places,
    colors: colours,
    indices: triangles,
  );
  canvas.drawVertices(vertices, BlendMode.dst, Paint());
  vertices.dispose();
}

/// The triangles of all groups, the farthest first. Each group has its own ones
/// in order already.
Uint16List _merged(List<_Seen> seen, List<int> starts) {
  final next = List.filled(seen.length, 0);
  final result = Uint16List(
    seen.fold(0, (sum, one) => sum + one.triangles.length),
  );
  for (var at = 0; at < result.length; at += 3) {
    var from = -1;
    var far = double.negativeInfinity;
    for (var i = 0; i < seen.length; i++) {
      if (next[i] == seen[i].deep.length || seen[i].deep[next[i]] <= far) {
        continue;
      }
      from = i;
      far = seen[i].deep[next[i]];
    }
    final triangle = next[from]++ * 3;
    for (var k = 0; k < 3; k++) {
      result[at + k] = seen[from].triangles[triangle + k] + starts[from];
    }
  }
  return result;
}

/// A group as a camera sees it.
class _Seen {
  _Seen(List<SolidPart> parts, this.camera, this.pose) {
    final points = parts.fold(
      0,
      (sum, part) => sum + part.mesh.points.length ~/ 3,
    );
    // The triangles name their points with 16 bits.
    assert(points < 1 << 16);
    places = Float32List(points * 2);
    colours = Int32List(points);
    final all = <int>[];
    final far = <double>[];
    var start = 0;
    for (final part in parts) {
      _add(part, start, all, far);
      start += part.mesh.points.length ~/ 3;
    }
    final order = [for (var i = 0; i < far.length; i++) i]
      ..sort((a, b) => far[b].compareTo(far[a]));
    deep = Float64List.fromList([for (final i in order) far[i]]);
    triangles = Uint16List(all.length);
    for (var i = 0; i < order.length; i++) {
      triangles.setRange(i * 3, i * 3 + 3, all, order[i] * 3);
    }
  }

  final Camera camera;
  final Pose pose;
  late final Float32List places;
  late final Int32List colours;

  /// The triangles that turn their outside to the viewer, the farthest first.
  late final Uint16List triangles;

  /// How far away each of [triangles] is.
  late final Float64List deep;

  (Path, double)? _shade;

  void _add(SolidPart part, int start, List<int> all, List<double> far) {
    final mesh = part.mesh;
    final stands = pose * part.pose;
    final count = mesh.points.length ~/ 3;
    final away = Float32List(count);
    final points = List<Vec>.generate(count, (i) {
      final at = stands.point(_at(mesh.points, i));
      final way = at - camera.eye;
      final deep = away[i] = way.dot(camera.ahead);
      final scale = camera.focus / deep;
      places[(start + i) * 2] =
          camera.middle.dx + way.dot(camera.right) * scale;
      places[(start + i) * 2 + 1] =
          camera.middle.dy - way.dot(camera.up) * scale;
      return at;
    });
    for (var i = 0; i < mesh.outwards.length; i += 3) {
      final corners = [for (var k = 0; k < 3; k++) mesh.outwards[i + k]];
      if (!_facesViewer(corners, start)) continue;
      for (final corner in corners) {
        all.add(start + corner);
        if (colours[start + corner] != 0) continue;
        colours[start + corner] = Light.colour(
          part.stuff,
          stands.direction(_at(mesh.facing, corner)).unit,
          (camera.eye - points[corner]).unit,
        );
      }
      far.add(
        corners.fold(-3 * part.nearer, (sum, corner) => sum + away[corner]),
      );
    }
  }

  static Vec _at(Float32List of, int place) =>
      Vec(of[place * 3], of[place * 3 + 1], of[place * 3 + 2]);

  bool _facesViewer(List<int> corners, int start) {
    double x(int k) => places[(start + corners[k]) * 2];
    double y(int k) => places[(start + corners[k]) * 2 + 1];
    return (x(1) - x(0)) * (y(2) - y(0)) - (x(2) - x(0)) * (y(1) - y(0)) < 0;
  }

  Path shade(List<SolidPart> parts, double floor) {
    final last = _shade;
    if (last != null && last.$2 == floor) return last.$1;
    final path = Path();
    for (final part in parts) {
      path.addPolygon(
        _around([
          for (final corner in part.mesh.corners)
            camera.fallen((pose * part.pose).point(corner), floor, Light.sun),
        ]),
        true,
      );
    }
    _shade = (path, floor);
    return path;
  }

  /// The outline around [points], always in the same direction.
  static List<Offset> _around(List<Offset> points) {
    final sorted = [...points]
      ..sort(
        (a, b) => a.dx == b.dx ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx),
      );
    List<Offset> half(Iterable<Offset> of) {
      final line = <Offset>[];
      for (final point in of) {
        while (line.length > 1) {
          final a = line[line.length - 2];
          final way = line.last - a;
          final next = point - a;
          if (way.dx * next.dy - way.dy * next.dx > 0) break;
          line.removeLast();
        }
        line.add(point);
      }
      return line..removeLast();
    }

    return [...half(sorted), ...half(sorted.reversed)];
  }
}

/// A soft start and end of a way from 0 to 1.
// policy: allow-public-api shared by the solid drawings
double softly(double way) {
  final t = min(1.0, max(0.0, way));
  return t * t * (3 - 2 * t);
}
