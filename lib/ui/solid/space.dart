import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// A point or a direction: x to the right, y up, z towards the viewer. In the
/// drawings of the pickers 1 is 10 cm.
// policy: allow-public-api shared by the solid drawings
class Vec {
  const Vec(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;

  Vec operator +(Vec o) => Vec(x + o.x, y + o.y, z + o.z);
  Vec operator -(Vec o) => Vec(x - o.x, y - o.y, z - o.z);
  Vec operator *(double by) => Vec(x * by, y * by, z * by);
  double dot(Vec o) => x * o.x + y * o.y + z * o.z;
  Vec cross(Vec o) =>
      Vec(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => sqrt(dot(this));
  Vec get unit => this * (1 / length);
}

/// Where a solid stands, how it is turned and how large it is.
// policy: allow-public-api shared by the solid drawings
class Pose {
  const Pose._(this.right, this.up, this.out, this.at);

  /// The directions of its own axes, and its middle.
  final Vec right;
  final Vec up;
  final Vec out;
  final Vec at;

  static const _x = Vec(1, 0, 0);
  static const _y = Vec(0, 1, 0);
  static const _z = Vec(0, 0, 1);
  static const none = Pose._(_x, _y, _z, Vec(0, 0, 0));

  factory Pose.move(double x, double y, double z) =>
      Pose._(_x, _y, _z, Vec(x, y, z));

  factory Pose.turnX(double by) =>
      Pose._(_x, Vec(0, cos(by), sin(by)), Vec(0, -sin(by), cos(by)), none.at);

  factory Pose.turnY(double by) =>
      Pose._(Vec(cos(by), 0, -sin(by)), _y, Vec(sin(by), 0, cos(by)), none.at);

  factory Pose.turnZ(double by) =>
      Pose._(Vec(cos(by), sin(by), 0), Vec(-sin(by), cos(by), 0), _z, none.at);

  /// Larger by [by], along its own axis by [deep].
  factory Pose.size(double by, [double? deep]) =>
      Pose._(Vec(by, 0, 0), Vec(0, by, 0), Vec(0, 0, deep ?? by), none.at);

  /// Wider by [wide] and higher by [high].
  factory Pose.stretched(double wide, double high) =>
      Pose._(Vec(wide, 0, 0), Vec(0, high, 0), _z, none.at);

  /// This pose with [inner] placed in it.
  Pose operator *(Pose inner) => Pose._(
    direction(inner.right),
    direction(inner.up),
    direction(inner.out),
    point(inner.at),
  );

  Pose moved(double x, double y, double z) =>
      Pose._(right, up, out, point(Vec(x, y, z)));

  /// Whether nothing of it differs from [other].
  bool same(Pose other) =>
      _same(right, other.right) &&
      _same(up, other.up) &&
      _same(out, other.out) &&
      _same(at, other.at);

  static bool _same(Vec a, Vec b) => a.x == b.x && a.y == b.y && a.z == b.z;

  Vec direction(Vec of) => right * of.x + up * of.y + out * of.z;
  Vec point(Vec of) => direction(of) + at;
}

/// Looks from [eye] at [target], with [focus] as the size in pixels of
/// something 1 wide that is 1 away.
// policy: allow-public-api shared by the solid drawings
class Camera {
  Camera({
    required this.eye,
    required Vec target,
    required this.focus,
    required this.middle,
  }) : ahead = (target - eye).unit {
    right = ahead.cross(const Vec(0, 1, 0)).unit;
    up = right.cross(ahead);
  }

  final Vec eye;
  final double focus;

  /// Where [eye] looks at in the drawing.
  final Offset middle;
  final Vec ahead;
  late final Vec right;
  late final Vec up;

  Offset project(Vec point) {
    final way = point - eye;
    final scale = focus / way.dot(ahead);
    return Offset(
      middle.dx + way.dot(right) * scale,
      middle.dy - way.dot(up) * scale,
    );
  }

  /// Where the light of a sun in the direction [sun] throws the shadow of
  /// [point] on the floor at [floor].
  Offset fallen(Vec point, double floor, Vec sun) {
    final by = (point.y - floor) / sun.y;
    return project(Vec(point.x - sun.x * by, floor, point.z - sun.z * by));
  }

  /// The outline of a disc in the plane z = 0 of [pose].
  Path disc(Pose pose, double radius) => Path()
    ..addPolygon([
      for (var i = 0; i < 48; i++)
        project(
          pose.point(
            Vec(radius * cos(pi * i / 24), radius * sin(pi * i / 24), 0),
          ),
        ),
    ], true);

  /// The transform that lays the flat drawing z = 0 of [pose] into the picture.
  /// Its y runs downwards, as on every canvas.
  Float64List flat(Pose pose) {
    final result = Float64List(16)..[10] = 1;
    void column(int place, Vec of, double sign) {
      final deep = of.dot(ahead);
      result[place * 4] = sign * (focus * of.dot(right) + middle.dx * deep);
      result[place * 4 + 1] = sign * (-focus * of.dot(up) + middle.dy * deep);
      result[place * 4 + 3] = sign * deep;
    }

    column(0, pose.right, 1);
    column(1, pose.up, -1);
    column(3, pose.at - eye, 1);
    return result;
  }

  /// The same as [flat] for something small around [at], such as a number. It
  /// is only turned and slanted there, without getting narrower into the depth.
  ///
  /// Text needs this. The engine draws every letter once for each size, and in
  /// a transform with depth it takes the size for many times what is seen, and
  /// for another one whenever the drawing moves.
  Float64List flatAround(Pose pose, Offset at) {
    final all = flat(pose);
    final deep = all[3] * at.dx + all[7] * at.dy + all[15];
    final x = (all[0] * at.dx + all[4] * at.dy + all[12]) / deep;
    final y = (all[1] * at.dx + all[5] * at.dy + all[13]) / deep;
    final result = Float64List(16)
      ..[0] = (all[0] - x * all[3]) / deep
      ..[1] = (all[1] - y * all[3]) / deep
      ..[4] = (all[4] - x * all[7]) / deep
      ..[5] = (all[5] - y * all[7]) / deep
      ..[10] = 1
      ..[15] = 1;
    return result
      ..[12] = x - result[0] * at.dx - result[4] * at.dy
      ..[13] = y - result[1] * at.dx - result[5] * at.dy;
  }
}
