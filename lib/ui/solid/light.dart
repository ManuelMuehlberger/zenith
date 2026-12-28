import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'space.dart';

/// What a solid is made of. [metal] mirrors the room, everything else shows its
/// colour with a soft shine on it.
// policy: allow-public-api shared by the solid drawings
class Stuff {
  Stuff(Color colour, {this.metal = false, this.shine = .5})
    : red = _linear(colour.r),
      green = _linear(colour.g),
      blue = _linear(colour.b);

  final double red;
  final double green;
  final double blue;
  final bool metal;

  /// How strongly the room is seen in it, from 0 to 1.
  final double shine;

  static double _linear(double of) => pow(of, 2.2).toDouble();
}

/// A lamp of the room: a bright rectangle that shines towards the middle.
class _Lamp {
  _Lamp(this.at, this.wide, this.high, this.power)
    : ahead = (at * -1).unit,
      far = at.length {
    final across = const Vec(0, 1, 0).cross(ahead);
    right = across.length < .01 ? const Vec(1, 0, 0) : across.unit;
    up = ahead.cross(right);
  }
  final Vec at;
  final double wide;
  final double high;
  final double power;
  final Vec ahead;
  final double far;
  late final Vec right;
  late final Vec up;

  /// How much of it is seen in the direction [x], [y], [z], with a border
  /// [soft] wide.
  double seen(double x, double y, double z, double soft) {
    final deep = -(x * ahead.x + y * ahead.y + z * ahead.z);
    if (deep < .05) return 0;
    final by = far / deep;
    final a = (x * right.x + y * right.y + z * right.z).abs() * by;
    final b = (x * up.x + y * up.y + z * up.z).abs() * by;
    return power * _edge(wide - a, soft) * _edge(high - b, soft);
  }

  static double _edge(double inside, double soft) {
    final t = ((inside + soft) / (2 * soft)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
}

/// The light of all solid drawings: a bright room with a few lamps, and the sun
/// from the upper left.
// policy: allow-public-api shared by the solid drawings
abstract final class Light {
  /// Where the sun stands.
  static final sun = const Vec(-4, 9, 7).unit;

  static final _lamps = [
    _Lamp(const Vec(0, 9, 2), 4.5, 2.5, 5),
    _Lamp(const Vec(-9, 2, 3), 1.1, 4.5, 4.2),
    _Lamp(const Vec(9, 1, 2), .7, 4, 3.4),
    _Lamp(const Vec(-3, 2, 9), .6, 3.5, 2.4),
  ];

  /// The brightness of the room in one direction.
  static double _room(double x, double y, double z, double soft) {
    final floor = ((-y - .15) / .5).clamp(0.0, 1.0);
    var sum = .3 + .1 * y - .1 * floor;
    for (final lamp in _lamps) {
      sum += lamp.seen(x, y, z, soft);
    }
    return sum;
  }

  /// The colour of a point of [stuff] that faces [n], seen from the direction
  /// [v]. Both have the length 1.
  static int colour(Stuff stuff, Vec n, Vec v) =>
      shine(stuff, n.x, n.y, n.z, v.x, v.y, v.z);

  /// The same as [colour] for plain numbers.
  static int shine(
    Stuff stuff,
    double nx,
    double ny,
    double nz,
    double vx,
    double vy,
    double vz,
  ) {
    final front = nx * vx + ny * vy + nz * vz;
    final x = 2 * front * nx - vx;
    final y = 2 * front * ny - vy;
    final z = 2 * front * nz - vz;
    if (stuff.metal) {
      final seen = _room(x, y, z, 1.5) * .92;
      return _pack(stuff.red * seen, stuff.green * seen, stuff.blue * seen);
    }
    final aside = 1 - max(front, 0.0);
    final rim = aside * aside * aside * aside * aside;
    final day = max(0.0, nx * sun.x + ny * sun.y + nz * sun.z) * .52;
    final all = .49 + .17 * ny + day;
    final gloss = _room(x, y, z, 3) * (.035 + .5 * rim) * stuff.shine;
    return _pack(
      stuff.red * all + gloss,
      stuff.green * all + gloss,
      stuff.blue * all + gloss,
    );
  }

  /// From light to the numbers of the screen. The brightest part is pressed
  /// together, so that nothing becomes a plain white spot.
  static final Uint8List _screen = Uint8List.fromList([
    for (var i = 0; i < 2048; i++) _level(i / 2047 * 4),
  ]);

  static int _level(double light) {
    const start = .76;
    const rest = 1 - start;
    final pressed = light < start
        ? light
        : 1 - rest * rest / (light - start + rest);
    return (255 * pow(pressed, 1 / 2.2)).round();
  }

  static int _part(double light) =>
      _screen[(light * 511.75).round().clamp(0, 2047)];

  static int _pack(double red, double green, double blue) =>
      0xFF000000 | _part(red) << 16 | _part(green) << 8 | _part(blue);
}
