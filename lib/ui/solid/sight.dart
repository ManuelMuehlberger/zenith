import 'dart:math';
import 'dart:typed_data';

import 'light.dart';
import 'mesh.dart';
import 'space.dart';

// What a camera sees of a mesh. This runs for thousands of points in every
// picture of a movement, so it counts with plain numbers and makes no objects.

/// Writes where the points of [mesh] at [pose] are seen into [places], and how
/// far away they are into [deep]. The first point goes to the place [start].
// policy: allow-public-api shared by the solid drawings
void placePoints(
  Mesh mesh,
  Pose pose,
  Camera camera,
  Float32List places,
  Float32List deep, [
  int start = 0,
]) {
  final points = mesh.points;
  final count = points.length ~/ 3;
  final shift = pose.at - camera.eye;
  // The pose in the directions of the camera, so that each point needs only one
  // turn.
  final (right, up, ahead) = (camera.right, camera.up, camera.ahead);
  final (rx, ry, rz) = _seenFrom(pose, right);
  final (ux, uy, uz) = _seenFrom(pose, up);
  final (ax, ay, az) = _seenFrom(pose, ahead);
  final atRight = shift.dot(right);
  final atUp = shift.dot(up);
  final atAhead = shift.dot(ahead);
  final focus = camera.focus;
  final middleX = camera.middle.dx;
  final middleY = camera.middle.dy;
  for (var i = 0; i < count; i++) {
    final x = points[i * 3];
    final y = points[i * 3 + 1];
    final z = points[i * 3 + 2];
    final far = ax * x + ay * y + az * z + atAhead;
    final scale = focus / far;
    final to = start + i;
    places[to * 2] = middleX + (rx * x + ry * y + rz * z + atRight) * scale;
    places[to * 2 + 1] = middleY - (ux * x + uy * y + uz * z + atUp) * scale;
    deep[to] = far;
  }
}

(double, double, double) _seenFrom(Pose pose, Vec direction) => (
  pose.right.dot(direction),
  pose.up.dot(direction),
  pose.out.dot(direction),
);

/// Writes those of [triangles] that turn their outside to the viewer into
/// [seen], from the place [from] on, and gives the place after them. The points
/// of the mesh are in [places] from [start] on, and [seen] names them there.
// policy: allow-public-api shared by the solid drawings
int keepFacing(
  Uint16List triangles,
  Float32List places,
  Uint16List seen, {
  int start = 0,
  int from = 0,
}) {
  var count = from;
  for (var i = 0; i < triangles.length; i += 3) {
    final a = triangles[i] + start;
    final b = triangles[i + 1] + start;
    final c = triangles[i + 2] + start;
    final x = places[a * 2];
    final y = places[a * 2 + 1];
    final area =
        (places[b * 2] - x) * (places[c * 2 + 1] - y) -
        (places[c * 2] - x) * (places[b * 2 + 1] - y);
    if (area >= 0) continue;
    seen[count] = a;
    seen[count + 1] = b;
    seen[count + 2] = c;
    count += 3;
  }
  return count;
}

/// Writes the colours of the points that [seen] names from [from] to [to].
/// Those that are not 0 are there already.
// policy: allow-public-api shared by the solid drawings
void lightPoints(
  Mesh mesh,
  Pose pose,
  Stuff stuff,
  Vec eye,
  Uint16List seen,
  Int32List colours, {
  required int from,
  required int to,
  int start = 0,
}) {
  final (points, facing) = (mesh.points, mesh.facing);
  final (r, u, o) = (pose.right, pose.up, pose.out);
  final away = eye - pose.at;
  for (var i = from; i < to; i++) {
    final place = seen[i];
    if (colours[place] != 0) continue;
    final at = (place - start) * 3;
    var x = points[at];
    var y = points[at + 1];
    var z = points[at + 2];
    final vx = away.x - r.x * x - u.x * y - o.x * z;
    final vy = away.y - r.y * x - u.y * y - o.y * z;
    final vz = away.z - r.z * x - u.z * y - o.z * z;
    x = facing[at];
    y = facing[at + 1];
    z = facing[at + 2];
    final nx = r.x * x + u.x * y + o.x * z;
    final ny = r.y * x + u.y * y + o.y * z;
    final nz = r.z * x + u.z * y + o.z * z;
    final v = 1 / sqrt(vx * vx + vy * vy + vz * vz);
    final n = 1 / sqrt(nx * nx + ny * ny + nz * nz);
    colours[place] = Light.shine(
      stuff,
      nx * n,
      ny * n,
      nz * n,
      vx * v,
      vy * v,
      vz * v,
    );
  }
}

/// The places of [far] from the largest to the smallest one.
///
/// It sorts by 65,536 steps of the way between both in two rounds, which takes
/// a tenth of the time that comparing them does.
// policy: allow-public-api shared by the solid drawings
Uint32List farFirst(Float32List far) {
  final count = far.length;
  var low = double.infinity;
  var high = double.negativeInfinity;
  for (var i = 0; i < count; i++) {
    low = min(low, far[i]);
    high = max(high, far[i]);
  }
  final keys = Uint16List(count);
  if (high > low) {
    final steps = 65535 / (high - low);
    for (var i = 0; i < count; i++) {
      keys[i] = ((high - far[i]) * steps).toInt();
    }
  }
  var from = Uint32List(count);
  var to = Uint32List(count);
  for (var i = 0; i < count; i++) {
    from[i] = i;
  }
  final starts = Uint32List(257);
  for (final shift in const [0, 8]) {
    starts.fillRange(0, 257, 0);
    for (var i = 0; i < count; i++) {
      starts[(keys[i] >> shift & 255) + 1]++;
    }
    for (var i = 1; i < 256; i++) {
      starts[i] += starts[i - 1];
    }
    for (var i = 0; i < count; i++) {
      final one = from[i];
      to[starts[keys[one] >> shift & 255]++] = one;
    }
    (from, to) = (to, from);
  }
  return from;
}

/// The [triangles] in the [order] of their places.
// policy: allow-public-api shared by the solid drawings
Uint16List inOrder(Uint16List triangles, Uint32List order) {
  final result = Uint16List(order.length * 3);
  for (var i = 0; i < order.length; i++) {
    final from = order[i] * 3;
    result[i * 3] = triangles[from];
    result[i * 3 + 1] = triangles[from + 1];
    result[i * 3 + 2] = triangles[from + 2];
  }
  return result;
}
