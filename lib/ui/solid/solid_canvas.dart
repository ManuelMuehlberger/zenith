import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'light.dart';
import 'mesh.dart';
import 'space.dart';

/// Draws solids on [canvas] as [camera] sees them, each one over those before
/// it. So the far ones have to come first.
// policy: allow-public-api shared by the solid drawings
class SolidCanvas {
  const SolidCanvas(this.canvas, this.camera);
  final Canvas canvas;
  final Camera camera;

  static final _plain = Paint();

  void solid(Mesh mesh, Pose pose, Stuff stuff) {
    final count = mesh.points.length ~/ 3;
    final places = Float32List(count * 2);
    final deep = mesh.tangled ? Float32List(count) : null;
    final eye = camera.eye;
    final shift = pose.at - eye;
    for (var i = 0; i < count; i++) {
      final from = i * 3;
      final way =
          pose.direction(
            Vec(
              mesh.points[from],
              mesh.points[from + 1],
              mesh.points[from + 2],
            ),
          ) +
          shift;
      final far = way.dot(camera.ahead);
      final scale = camera.focus / far;
      places[i * 2] = camera.middle.dx + way.dot(camera.right) * scale;
      places[i * 2 + 1] = camera.middle.dy - way.dot(camera.up) * scale;
      deep?[i] = far;
    }
    final seen = _seen(
      pose.out.dot(shift) < 0 ? mesh.outwards : mesh.inwards,
      places,
    );
    if (seen.isEmpty) return;
    final vertices = Vertices.raw(
      VertexMode.triangles,
      places,
      colors: _colours(mesh, pose, stuff, seen),
      indices: deep == null ? seen : _sorted(seen, deep),
    );
    canvas.drawVertices(vertices, BlendMode.dst, _plain);
    vertices.dispose();
  }

  /// The triangles that turn their outside to the viewer.
  static Uint16List _seen(Uint16List all, Float32List places) {
    final seen = Uint16List(all.length);
    var count = 0;
    for (var i = 0; i < all.length; i += 3) {
      final a = all[i] * 2;
      final b = all[i + 1] * 2;
      final c = all[i + 2] * 2;
      final area =
          (places[b] - places[a]) * (places[c + 1] - places[a + 1]) -
          (places[c] - places[a]) * (places[b + 1] - places[a + 1]);
      if (area >= 0) continue;
      seen[count++] = all[i];
      seen[count++] = all[i + 1];
      seen[count++] = all[i + 2];
    }
    return Uint16List.sublistView(seen, 0, count);
  }

  /// The triangles from the far to the near ones.
  static Uint16List _sorted(Uint16List seen, Float32List deep) {
    double far(int i) => deep[seen[i]] + deep[seen[i + 1]] + deep[seen[i + 2]];
    final order = [for (var i = 0; i < seen.length; i += 3) i]
      ..sort((a, b) => far(b).compareTo(far(a)));
    return Uint16List.fromList([
      for (final i in order) ...[seen[i], seen[i + 1], seen[i + 2]],
    ]);
  }

  /// Only the points of [seen] are lit.
  Int32List _colours(Mesh mesh, Pose pose, Stuff stuff, Uint16List seen) {
    final colours = Int32List(mesh.points.length ~/ 3);
    for (final i in seen) {
      if (colours[i] != 0) continue;
      final from = i * 3;
      final at = pose.point(
        Vec(mesh.points[from], mesh.points[from + 1], mesh.points[from + 2]),
      );
      final facing = pose.direction(
        Vec(mesh.facing[from], mesh.facing[from + 1], mesh.facing[from + 2]),
      );
      colours[i] = Light.colour(stuff, facing.unit, (camera.eye - at).unit);
    }
    return colours;
  }

  /// Draws flat things into the plane z = 0 of [pose], y running downwards.
  void flat(Pose pose, void Function(Canvas canvas) draw) {
    canvas
      ..save()
      ..transform(camera.flat(pose));
    draw(canvas);
    canvas.restore();
  }

  /// The shadow of a disc on the floor at [floor].
  Path shade(Pose pose, double radius, double floor) => Path()
    ..addPolygon([
      for (var i = 0; i < 48; i++)
        fallen(
          pose.point(
            Vec(radius * cos(pi * i / 24), radius * sin(pi * i / 24), 0),
          ),
          floor,
        ),
    ], true);

  /// Where the shadow of [point] falls on the floor at [floor].
  Offset fallen(Vec point, double floor) {
    final sun = Light.sun;
    final by = (point.y - floor) / sun.y;
    return camera.project(
      Vec(point.x - sun.x * by, floor, point.z - sun.z * by),
    );
  }
}
