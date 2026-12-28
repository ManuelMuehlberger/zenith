import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'light.dart';
import 'mesh.dart';
import 'sight.dart';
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
    final deep = Float32List(count);
    placePoints(mesh, pose, camera, places, deep);
    final all = pose.out.dot(pose.at - camera.eye) < 0
        ? mesh.outwards
        : mesh.inwards;
    final seen = Uint16List(all.length);
    final end = keepFacing(all, places, seen);
    if (end == 0) return;
    final colours = Int32List(count);
    lightPoints(mesh, pose, stuff, camera.eye, seen, colours, from: 0, to: end);
    final triangles = Uint16List.sublistView(seen, 0, end);
    final vertices = Vertices.raw(
      VertexMode.triangles,
      places,
      colors: colours,
      indices: mesh.tangled ? _sorted(triangles, deep) : triangles,
    );
    canvas.drawVertices(vertices, BlendMode.dst, _plain);
    vertices.dispose();
  }

  /// The triangles from the far to the near ones.
  static Uint16List _sorted(Uint16List seen, Float32List deep) {
    final far = Float32List(seen.length ~/ 3);
    for (var i = 0; i < far.length; i++) {
      far[i] =
          deep[seen[i * 3]] + deep[seen[i * 3 + 1]] + deep[seen[i * 3 + 2]];
    }
    return inOrder(seen, farFirst(far));
  }

  /// Draws flat things into the plane z = 0 of [pose], y running downwards.
  /// Text goes through [flatAround].
  void flat(Pose pose, void Function(Canvas canvas) draw) {
    canvas
      ..save()
      ..transform(camera.flat(pose));
    draw(canvas);
    canvas.restore();
  }

  /// Draws something small around [at] in the plane z = 0 of [pose]. See
  /// [Camera.flatAround].
  void flatAround(Pose pose, Offset at, void Function(Canvas canvas) draw) {
    canvas
      ..save()
      ..transform(camera.flatAround(pose, at));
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
  Offset fallen(Vec point, double floor) =>
      camera.fallen(point, floor, Light.sun);
}
