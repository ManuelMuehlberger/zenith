import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../theme/palettes.dart';

/// The five kinds of medals. Each has a shader of its own.
// policy: allow-public-api part of the medal component.
enum MedalShape { ripples, bloom, horizon, cut, twist }

/// The colour of the card below a medal.
// policy: allow-public-api part of the medal component.
enum MedalGround {
  peach,
  steel,
  gold;

  /// From the top to the bottom of the card.
  List<Color> colorsIn(MedalTones tones) => switch (this) {
    peach => tones.peachGround,
    steel => tones.steelGround,
    gold => tones.goldGround,
  };
}

/// How a medal is held and what moves on it. The defaults are its rest.
// policy: allow-public-api part of the medal component.
@immutable
class MedalPose {
  const MedalPose({
    required this.tip,
    required this.turn,
    this.lobes,
    this.shut = 0,
    this.fly = 0,
    this.wave = 1,
    this.phase = 0,
    this.sunY = .36,
  });

  /// Tipped back and turned to the side, in radians.
  final double tip;
  final double turn;

  /// Rings, petals, corners or windings, where they are not those of the look.
  final double? lobes;

  /// 1 before a flower or a stone opens, 0 once it is open.
  final double shut;

  /// How far the number is still above the medal.
  final double fly;

  /// Height and place of the ripples and windings.
  final double wave;
  final double phase;
  final double sunY;

  /// The pose on the way from this one to [to].
  MedalPose towards(MedalPose to, double t) {
    double mix(double a, double b) => a + (b - a) * t;
    return MedalPose(
      tip: mix(tip, to.tip),
      turn: mix(turn, to.turn),
      lobes: lobes == null || to.lobes == null ? null : mix(lobes!, to.lobes!),
      shut: mix(shut, to.shut),
      fly: mix(fly, to.fly),
      wave: mix(wave, to.wave),
      phase: mix(phase, to.phase),
      sunY: mix(sunY, to.sunY),
    );
  }

  MedalPose turned({double? tip, double? turn}) => MedalPose(
    tip: tip ?? this.tip,
    turn: turn ?? this.turn,
    lobes: lobes,
    shut: shut,
    fly: fly,
    wave: wave,
    phase: phase,
    sunY: sunY,
  );
}

/// The numbers a medal is drawn from.
// policy: allow-public-api part of the medal component.
@immutable
class MedalLook {
  const MedalLook._({
    required this.shape,
    required this.number,
    required this.numberWidth,
    required this.lobes,
    required this.tones,
    required this.ground,
    this.layers = 0,
    this.numberY = 0,
    this.zoom = 1.27,
    this.gloss = .8,
    this.ink = MedalPalette.ink,
    this.sun = MedalPalette.ink,
    this.numberInk = MedalPalette.ink,
    this.rest = const MedalPose(tip: .42, turn: -.28),
  });

  /// A new best: one ring for each of the [count] new bests of the exercise,
  /// up to 13.
  factory MedalLook.newBest(String weight, {required int count}) => MedalLook._(
    shape: MedalShape.ripples,
    number: weight,
    numberWidth: weight.length > 2 ? .88 : .76,
    lobes: count.clamp(1, 13) * 2 * math.pi / 1.95,
    tones: MedalPalette.ripples,
    ground: MedalGround.peach,
  );

  /// Weeks in a row: one petal for each week, a new row every 13 weeks.
  factory MedalLook.weeks(int weeks) {
    final rows = weeks < 13 ? 1 : (weeks / 13).round().clamp(1, 4);
    return MedalLook._(
      shape: MedalShape.bloom,
      number: '$weeks',
      numberWidth: .32,
      lobes: math.min(weeks, 13).toDouble(),
      layers: rows,
      tones: MedalPalette.petals[rows - 1],
      ground: MedalGround.steel,
      ink: weeks % 52 == 0
          ? MedalPalette.goldMiddle
          : MedalPalette.flowerMiddle,
      rest: const MedalPose(tip: .5, turn: 0),
    );
  }

  /// Workouts: more hills and a later time of day with each milestone. Every
  /// 100 has a gold sun (CO7).
  factory MedalLook.workouts(int workouts) {
    final (:hills, :sun, :sky, :rim) = switch (workouts) {
      < 10 => MedalPalette.dawn,
      < 25 => MedalPalette.morning,
      < 50 => MedalPalette.noon,
      < 100 => MedalPalette.evening,
      _ => MedalPalette.hundreds[(workouts ~/ 100 - 1) % 4],
    };
    return MedalLook._(
      shape: MedalShape.horizon,
      number: '$workouts',
      numberWidth: switch (workouts) {
        > 99 => .62,
        > 9 => .52,
        _ => .40,
      },
      numberY: -.55,
      zoom: 1.24,
      lobes: 0,
      layers: hills.length,
      tones: [rim, sky, ...hills],
      ground: _workoutGround(workouts),
      sun: sun,
      numberInk: MedalPalette.paper,
      rest: const MedalPose(tip: .30, turn: -.24),
    );
  }

  /// Times the own body weight, in [quarters]: a corner more with each, a new
  /// row of faces at 1 and 1.5 times.
  factory MedalLook.bodyWeight(int quarters) {
    final times = (quarters / 4).toString().replaceFirst(RegExp(r'\.0$'), '');
    final number = '$times×';
    return MedalLook._(
      shape: MedalShape.cut,
      number: number,
      numberWidth: switch (number.length) {
        > 4 => .56,
        > 3 => .58,
        > 2 => .55,
        _ => .48,
      },
      lobes: 3.0 + math.min(quarters, 12),
      layers: quarters < 4 ? 1 : (quarters < 6 ? 2 : 3),
      gloss: .35,
      tones: const [MedalPalette.steel],
      ground: MedalGround.steel,
      ink: MedalPalette.steelDark,
      sun: MedalPalette.steelLight,
    );
  }

  /// Weight lifted in all, light gold: more windings with each milestone.
  factory MedalLook.lifted(String amount, {required int step}) => MedalLook._(
    shape: MedalShape.twist,
    number: amount,
    numberWidth: amount.length > 3 ? .44 : .42,
    lobes: const [2.0, 4.0, 7.0, 11.0, 16.0, 22.0][step.clamp(0, 5)],
    gloss: .5,
    tones: MedalPalette.goldRibbon,
    ground: MedalGround.gold,
  );

  final MedalShape shape;
  final String number;

  /// Half the width of the field the number is drawn in.
  final double numberWidth;
  final double numberY;
  final double zoom;
  final double lobes;
  final int layers;
  final double gloss;
  final List<Color> tones;
  final MedalGround ground;
  final Color ink;
  final Color sun;
  final Color numberInk;
  final MedalPose rest;

  /// As the medal of the workouts is coloured: the later hundreds repeat.
  static MedalGround _workoutGround(int workouts) {
    final peach = workouts < 100
        ? workouts < 25 || workouts >= 50
        : (workouts ~/ 100 - 1) % 4 == 1;
    return peach ? MedalGround.peach : MedalGround.steel;
  }

  /// The colour that stands for the medal where it cannot be drawn.
  Color get mainTone => switch (shape) {
    MedalShape.cut || MedalShape.twist => tones.first,
    _ => tones.last,
  };

  /// Everything else follows from these.
  @override
  bool operator ==(Object other) =>
      other is MedalLook &&
      other.shape == shape &&
      other.number == number &&
      other.lobes == lobes;

  @override
  int get hashCode => Object.hash(shape, number, lobes);
}
