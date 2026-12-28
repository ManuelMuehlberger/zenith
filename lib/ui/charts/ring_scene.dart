import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../domain/strength_rings.dart';

/// The muscles around the rings, clockwise from the top.
const ringMuscles = [
  Muscle.chest,
  Muscle.shoulders,
  Muscle.triceps,
  Muscle.forearms,
  Muscle.core,
  Muscle.quads,
  Muscle.calves,
  Muscle.hamstrings,
  Muscle.glutes,
  Muscle.back,
  Muscle.biceps,
];

/// One closed ring: a radius for each muscle and its place among the tones.
typedef Ring = ({List<double> radii, int tone});

/// A dot on a muscle, [at] its place clockwise from the top.
typedef RingMark = ({int at, RingDot dot, double radius});

/// What the growth rings draw, in a drawing 366 wide and 312 high.
// policy: allow-public-api the rings of the strength page and its card.
@immutable
class RingScene {
  const RingScene._({
    required this.lineRadius,
    required this.lineWidth,
    this.week,
    this.rings = const [],
    this.disc,
    this.firstLine = false,
    this.marks = const [],
    this.markScale = 1,
  });

  static const size = Size(366, 312);
  static const centre = Offset(183, 152);

  /// The white line, the average of the last 8 weeks.
  static const average = 95.0;

  /// The radius of a disc before there are rings.
  static const _disc = 34.0;

  /// Where the names stand.
  static const names = 131.0;

  /// A tap this far from the middle still is on a muscle.
  static const reach = 160.0;

  final double lineRadius;
  final double lineWidth;

  /// The outline of the last 7 days, one radius for each muscle. Null in the
  /// first week.
  final List<double>? week;

  /// Outermost first.
  final List<Ring> rings;

  /// The first week has this in place of rings.
  final double? disc;

  /// The circle is a quiet guide and not an average.
  final bool firstLine;

  final List<RingMark> marks;
  final double markScale;

  /// The rings of the page. The card is [small]: no dots but a great jump.
  factory RingScene.of(StrengthRings data, {bool small = false}) {
    final muscles = [
      for (final muscle in ringMuscles)
        data.muscles.firstWhere((m) => m.muscle == muscle),
    ];
    final week = [for (final m in muscles) weekRadius(m.now)];
    final marks = [
      for (final (at, m) in muscles.indexed)
        if (!small || m.dot == RingDot.greatJump)
          (at: at, dot: m.dot, radius: data.isFirst ? average : week[at]),
    ];
    if (data.isFirst) {
      return RingScene._(
        lineRadius: average,
        lineWidth: small ? 0 : 2,
        disc: _disc,
        firstLine: true,
        marks: small ? const [] : marks,
      );
    }
    return RingScene._(
      lineRadius: average,
      lineWidth: small ? 3.5 : 2.2,
      week: week,
      rings: _ringsOf(muscles),
      marks: marks,
      markScale: small ? 1.3 : 1,
    );
  }

  /// The small picture of the info sheet, always the same.
  factory RingScene.example() {
    const shown = [
      1.01, 1.05, 1.085, 1.07, 1.06, 1.0, 1.0, .99, .93, .9, .95, //
    ];
    const uneven = [
      1, .9, 1.08, 1, .94, 1.06, .9, 1.04, .96, 1.08, .92, //
    ];
    const sizes = [63.0, 51.0, 38.0, 25.0];
    const tones = [4, 3, 1, 0];
    return RingScene._(
      lineRadius: 74,
      lineWidth: 2.4,
      week: [for (final v in shown) 74 + (v - 1) * 190],
      rings: [
        (radii: List.filled(ringMuscles.length, 74), tone: 6),
        for (final (index, k) in sizes.indexed)
          (
            radii: [
              for (final w in uneven) k * (1 + (w - 1) * (index + 1) / 3),
            ],
            tone: tones[index],
          ),
      ],
    );
  }

  /// The outline of the week: it flattens the further it is from the white
  /// line, so that large gains still differ. +6% is about 10, −7% about 12.
  static double weekRadius(double share) {
    final percent = (share - 1) * 100;
    return percent < 0
        ? average - 35 * (1 - exp(percent / 17.5))
        : average + 15 * (1 - exp(-percent / 5.5));
  }

  /// The white circle in the newest tone, then the earlier rings. One scale for
  /// all, so that the oldest lies at 38% of the white line on average, and no
  /// ring reaches past a later one.
  static List<Ring> _ringsOf(List<RingMuscle> muscles) {
    final count = muscles.first.past.length;
    var scale = 6.0;
    if (count > 0) {
      final lost =
          100 *
          muscles.fold(0.0, (sum, m) => sum + 1 - m.past.first) /
          muscles.length;
      if (lost > 0) scale = (average * .62 / lost).clamp(1.5, 6);
    }
    var outer = List.filled(muscles.length, average);
    final rings = <Ring>[(radii: outer, tone: 6)];
    for (var i = count - 1; i >= 0; i--) {
      outer = [
        for (final (at, m) in muscles.indexed)
          (average + (m.past[i] - 1) * 100 * scale).clamp(14, outer[at]),
      ];
      final tone = count == 1 ? 3 : (i * 5 / (count - 1)).round();
      rings.add((radii: outer, tone: tone));
    }
    return rings;
  }

  /// Clockwise from the top.
  static double angleOf(int at) => -pi / 2 + at * 2 * pi / ringMuscles.length;

  static Offset pointAt(int at, double radius) =>
      centre + Offset.fromDirection(angleOf(at), radius);

  /// The muscle whose piece of the drawing [point] is in.
  static Muscle? muscleAt(Offset point) {
    final from = point - centre;
    if (from.distance > reach) return null;
    final turn = (from.direction + pi / 2) / (2 * pi);
    return ringMuscles[(turn * ringMuscles.length).round() %
        ringMuscles.length];
  }
}
