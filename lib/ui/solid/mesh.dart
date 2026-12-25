import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'outline.dart';
import 'space.dart';

/// The surface of a solid: points with the direction they face, joined by
/// triangles.
///
/// The triangles are listed from the far to the near end of its axis z, so that
/// the near ones cover the far ones also where the solid is hollow.
// policy: allow-public-api shared by the solid drawings
class Mesh {
  Mesh._(this.points, this.facing, this.outwards, {this.tangled = false})
    : inwards = _turned(outwards);

  final Float32List points;
  final Float32List facing;

  /// The triangles for a viewer in front of it, and for one behind it.
  final Uint16List outwards;
  final Uint16List inwards;

  /// Whether the order along the axis is not enough, as for a ring seen from
  /// the side.
  final bool tangled;

  /// The corners of the block that it fits into.
  late final List<Vec> corners = _corners();

  List<Vec> _corners() {
    final low = [double.infinity, double.infinity, double.infinity];
    final high = [for (final value in low) -value];
    for (var i = 0; i < points.length; i++) {
      low[i % 3] = min(low[i % 3], points[i]);
      high[i % 3] = max(high[i % 3], points[i]);
    }
    return [
      for (final x in [low[0], high[0]])
        for (final y in [low[1], high[1]])
          for (final z in [low[2], high[2]]) Vec(x, y, z),
    ];
  }

  static Uint16List _turned(Uint16List of) {
    final result = Uint16List(of.length);
    for (var i = 0; i < of.length; i += 3) {
      final from = of.length - 3 - i;
      result.setRange(i, i + 3, of, from);
    }
    return result;
  }

  /// A turned part: [profile] goes around the axis z, given as radius, height
  /// and the roundness of the corner, from the back over the outside to the
  /// front.
  factory Mesh.turned(
    List<(double, double, double)> profile, {
    int sides = 56,
  }) {
    final line = _rounded(profile);
    final outline = [
      for (var i = 0; i < sides; i++)
        (cos(2 * pi * i / sides), sin(2 * pi * i / sides)),
    ];
    return _swept(line, sides, (place, side) {
      final (radius, height, out, front) = line[place];
      final (x, y) = outline[side];
      return [x * radius, y * radius, height, x * out, y * out, front];
    });
  }

  /// A block with [corner] as its round corners and a small round edge. [arc]
  /// points make a corner, [rim] points the edge.
  factory Mesh.block(
    double wide,
    double high,
    double deep, {
    double corner = .14,
    double edge = .04,
    int arc = 5,
    int rim = 3,
  }) {
    final sides = arc * 4;
    final around = <(double, double, double, double)>[];
    for (var i = 0; i < 4; i++) {
      final x = (i == 0 || i == 3 ? 1 : -1) * (wide / 2 - corner);
      final y = (i < 2 ? 1 : -1) * (high / 2 - corner);
      for (var k = 0; k < arc; k++) {
        final angle = pi / 2 * (i + k / (arc - 1));
        around.add((x, y, cos(angle), sin(angle)));
      }
    }
    final half = deep / 2;
    // The distance from the side, the height, and where it faces.
    final line = [
      for (final end in [-1.0, 1.0])
        for (final t in [
          for (var i = 0; i < rim; i++)
            end < 0 ? i / (rim - 1) : 1 - i / (rim - 1),
        ])
          (
            edge * (1 - sin(t * pi / 2)),
            end * (half - edge * (1 - cos(t * pi / 2))),
            sin(t * pi / 2),
            end * cos(t * pi / 2),
          ),
    ];
    return _swept(line, sides, (place, side) {
      final (inset, height, out, front) = line[place];
      final (x, y, nx, ny) = around[side];
      final reach = corner - inset;
      return [
        x + nx * reach,
        y + ny * reach,
        height,
        nx * out,
        ny * out,
        front,
      ];
    }, closed: true);
  }

  /// A round tube bent into a ring, [high] times as high as wide.
  factory Mesh.ring(double radius, double thick, {double high = 1}) {
    const sides = 22;
    const around = 9;
    final points = <double>[];
    final facing = <double>[];
    final triangles = <int>[];
    for (var i = 0; i < sides; i++) {
      final a = 2 * pi * i / sides;
      for (var k = 0; k < around; k++) {
        final b = 2 * pi * k / around;
        final reach = radius + thick * cos(b);
        points.addAll([cos(a) * reach, sin(a) * reach * high, thick * sin(b)]);
        facing.addAll([cos(a) * cos(b), sin(a) * cos(b), sin(b)]);
        final next = (i + 1) % sides * around;
        final here = i * around;
        final more = (k + 1) % around;
        triangles.addAll([here + k, next + k, next + more]);
        triangles.addAll([here + k, next + more, here + more]);
      }
    }
    return Mesh._(
      Float32List.fromList(points),
      Float32List.fromList(facing),
      Uint16List.fromList(triangles),
      tangled: true,
    );
  }

  /// A part cut from a sheet that is [deep] thick. The corners of [outline] go
  /// around it against the clock.
  factory Mesh.sheet(List<Offset> outline, double deep, {double round = .06}) {
    final edge = roundedOutline(outline, round);
    final count = edge.length;
    final half = deep / 2;
    final points = <double>[];
    final facing = <double>[];
    for (final front in [-1.0, 1.0]) {
      for (final point in edge) {
        points.addAll([point.dx, point.dy, front * half]);
        facing.addAll([0, 0, front]);
      }
    }
    // The points of the side face outwards, so they are there a second time.
    for (final front in [-1.0, 1.0]) {
      for (var i = 0; i < count; i++) {
        final along = edge[(i + 1) % count] - edge[(i + count - 1) % count];
        final way = along / along.distance;
        points.addAll([edge[i].dx, edge[i].dy, front * half]);
        facing.addAll([way.dy, -way.dx, 0]);
      }
    }
    final face = trianglesOf(edge);
    return Mesh._(
      Float32List.fromList(points),
      Float32List.fromList(facing),
      Uint16List.fromList([
        for (var i = 0; i < face.length; i += 3) ...[
          face[i],
          face[i + 2],
          face[i + 1],
        ],
        for (var i = 0; i < count; i++)
          ..._joined(count * 2, i, (i + 1) % count, count),
        for (final corner in face) corner + count,
      ]),
      tangled: true,
    );
  }

  /// The same surface with no side of a triangle longer than [longest]. Large
  /// triangles cannot be put in order with others behind and before them.
  Mesh fine(double longest) {
    final at = [...points];
    final face = [...facing];
    var all = <int>[...outwards];
    double length(int a, int b) {
      final x = at[a * 3] - at[b * 3];
      final y = at[a * 3 + 1] - at[b * 3 + 1];
      final z = at[a * 3 + 2] - at[b * 3 + 2];
      return x * x + y * y + z * z;
    }

    for (var again = true; again;) {
      again = false;
      final between = <int, int>{};
      int? half(int a, int b) {
        if (length(a, b) <= longest * longest) return null;
        return between[min(a, b) << 20 | max(a, b)] ??= _between(
          at,
          face,
          a,
          b,
        );
      }

      final next = <int>[];
      for (var i = 0; i < all.length; i += 3) {
        final corners = all.sublist(i, i + 3);
        final halves = [
          for (var k = 0; k < 3; k++) half(corners[k], corners[(k + 1) % 3]),
        ];
        again = again || halves.any((point) => point != null);
        next.addAll(_split(corners, halves));
      }
      all = next;
    }
    return Mesh._(
      Float32List.fromList(at),
      Float32List.fromList(face),
      Uint16List.fromList(all),
      tangled: true,
    );
  }

  /// Adds the point halfway from [a] to [b] and gives its place.
  static int _between(List<double> at, List<double> face, int a, int b) {
    final facing = [
      for (var i = 0; i < 3; i++) face[a * 3 + i] + face[b * 3 + i],
    ];
    final length = sqrt(facing.fold(0.0, (sum, part) => sum + part * part));
    for (var i = 0; i < 3; i++) {
      at.add((at[a * 3 + i] + at[b * 3 + i]) / 2);
      face.add(length < .01 ? face[a * 3 + i] : facing[i] / length);
    }
    return at.length ~/ 3 - 1;
  }

  /// A triangle cut at the [halves] of its sides, where there are some.
  static List<int> _split(List<int> corners, List<int?> halves) {
    final cut = halves.nonNulls.length;
    if (cut == 0) return corners;
    if (cut == 3) {
      final [a, b, c] = halves.nonNulls.toList();
      return [corners[0], a, c, a, corners[1], b, c, b, corners[2], a, b, c];
    }
    // Turned so that the first side is cut, and the last one is not.
    var first = 0;
    while (halves[first] == null || halves[(first + 2) % 3] != null) {
      first++;
    }
    final a = corners[first];
    final b = corners[(first + 1) % 3];
    final c = corners[(first + 2) % 3];
    final half = halves[first]!;
    final other = halves[(first + 1) % 3];
    if (other == null) return [a, half, c, half, b, c];
    return [half, b, other, a, half, other, a, other, c];
  }

  /// Joins the rings that [at] gives for each place of [line]. With [closed]
  /// the first and the last one are filled.
  static Mesh _swept(
    List<(double, double, double, double)> line,
    int sides,
    List<double> Function(int place, int side) at, {
    bool closed = false,
  }) {
    final points = <double>[];
    final facing = <double>[];
    for (var place = 0; place < line.length; place++) {
      for (var side = 0; side < sides; side++) {
        final all = at(place, side);
        points.addAll(all.take(3));
        facing.addAll(all.skip(3));
      }
    }
    final last = (line.length - 1) * sides;
    final bands = [for (var i = 0; i < line.length - 1; i++) i]
      ..sort((a, b) {
        double height(int band) => line[band].$2 + line[band + 1].$2;
        return height(a).compareTo(height(b));
      });
    return Mesh._(
      Float32List.fromList(points),
      Float32List.fromList(facing),
      Uint16List.fromList([
        if (closed)
          for (var i = 1; i < sides - 1; i++) ...[0, i + 1, i],
        for (final band in bands)
          for (var side = 0; side < sides; side++)
            ..._joined(band * sides, side, (side + 1) % sides, sides),
        if (closed)
          for (var i = 1; i < sides - 1; i++) ...[last, last + i, last + i + 1],
      ]),
    );
  }

  static List<int> _joined(int ring, int side, int next, int sides) => [
    ring + side,
    ring + next,
    ring + sides + next,
    ring + side,
    ring + sides + next,
    ring + sides + side,
  ];

  /// The corners of [profile] made round: radius, height, and how far each
  /// point faces outwards and to the front.
  static List<(double, double, double, double)> _rounded(
    List<(double, double, double)> profile,
  ) {
    (double, double) facing(int from) {
      final (r, h, _) = profile[from];
      final (r2, h2, _) = profile[from + 1];
      final length = sqrt(pow(r2 - r, 2) + pow(h2 - h, 2));
      return ((h2 - h) / length, -(r2 - r) / length);
    }

    final end = profile.length - 1;
    final line = <(double, double, double, double)>[];
    for (var i = 0; i <= end; i++) {
      final (r, h, round) = profile[i];
      final before = facing(max(0, i - 1));
      final after = facing(min(i, end - 1));
      if (i == 0 || i == end) {
        line.add((r, h, before.$1, before.$2));
        continue;
      }
      double near(int other) {
        final (r2, h2, _) = profile[other];
        return min(round, sqrt(pow(r2 - r, 2) + pow(h2 - h, 2)) / 2.2);
      }

      final cut = min(near(i - 1), near(i + 1));
      // Along both sides of the corner. A side runs at a right angle to where
      // it faces.
      for (final t
          in round > .05 ? const [0.0, .33, .67, 1.0] : const [0.0, 1.0]) {
        final a = (1 - t) * (1 - t) * cut;
        final b = t * t * cut;
        final out = before.$1 * (1 - t) + after.$1 * t;
        final front = before.$2 * (1 - t) + after.$2 * t;
        final length = sqrt(out * out + front * front);
        line.add((
          r + before.$2 * a - after.$2 * b,
          h - before.$1 * a + after.$1 * b,
          out / length,
          front / length,
        ));
      }
    }
    return line;
  }
}
