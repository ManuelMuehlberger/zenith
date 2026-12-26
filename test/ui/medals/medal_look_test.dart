import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/medals/medal_look.dart';

void main() {
  test('a new best has a ring for each, up to 13', () {
    double rings(int count) =>
        MedalLook.newBest('62.5', count: count).lobes * 1.95 / (2 * math.pi);

    expect(rings(8), closeTo(8, 1e-9));
    expect(rings(40), closeTo(13, 1e-9));
    expect(rings(0), closeTo(1, 1e-9));
  });

  test('weeks have a petal each and a row every 13', () {
    expect(MedalLook.weeks(7).lobes, 7);
    expect(MedalLook.weeks(7).layers, 1);
    expect(MedalLook.weeks(39).layers, 3);
    expect(MedalLook.weeks(52).ink, MedalPalette.goldMiddle);
    expect(MedalLook.weeks(26).ink, MedalPalette.flowerMiddle);
  });

  test('workouts gain hills and every 100 has a gold sun', () {
    final hills = [
      for (final count in [1, 10, 25, 50]) MedalLook.workouts(count).layers,
    ];

    expect(hills, [1, 2, 3, 3]);
    expect(MedalLook.workouts(50).sun, isNot(MedalPalette.goldSun));
    expect(MedalLook.workouts(100).sun, MedalPalette.goldSun);
    expect(MedalLook.workouts(500).tones, MedalLook.workouts(100).tones);
  });

  test('body weight has a corner for each quarter', () {
    final half = MedalLook.bodyWeight(2);
    final more = MedalLook.bodyWeight(5);

    expect((half.number, half.lobes, half.layers), ('0.5×', 5, 1));
    expect((more.number, more.lobes, more.layers), ('1.25×', 8, 2));
    expect(MedalLook.bodyWeight(8).number, '2×');
    expect(
      [
        for (final q in [4, 2, 3, 5]) MedalLook.bodyWeight(q).numberWidth,
      ],
      [.48, .58, .56, .56],
    );
  });

  test('weight lifted winds more with each step', () {
    final windings = [
      for (var step = 0; step < 6; step++)
        MedalLook.lifted('10', step: step).lobes,
    ];

    expect(windings, [2, 4, 7, 11, 16, 22]);
  });

  test('equal looks share a picture', () {
    expect(MedalLook.weeks(7), MedalLook.weeks(7));
    expect(MedalLook.weeks(7), isNot(MedalLook.workouts(7)));
    expect(MedalLook.weeks(7).hashCode, MedalLook.weeks(7).hashCode);
  });

  test('a pose moves towards another', () {
    const from = MedalPose(tip: 0, turn: 0, shut: 1);
    const to = MedalPose(tip: 1, turn: 2);

    final half = from.towards(to, .5);

    expect((half.tip, half.turn, half.shut), (.5, 1, .5));
    expect(half.turned(turn: 3).turn, 3);
  });

  test('each kind has the ground of its card', () {
    expect(MedalLook.newBest('60', count: 1).ground, MedalGround.peach);
    expect(MedalLook.weeks(3).ground, MedalGround.steel);
    expect(MedalLook.bodyWeight(4).ground, MedalGround.steel);
    expect(MedalLook.lifted('10', step: 0).ground, MedalGround.gold);
    final workouts = [1, 10, 25, 50, 100, 200, 300, 400, 500, 600];
    expect(
      [for (final done in workouts) MedalLook.workouts(done).ground.name],
      [
        'peach',
        'peach',
        'steel',
        'peach',
        'steel',
        'peach',
        'steel',
        'steel',
        'steel',
        'peach',
      ],
    );
  });

  test('each ground has its colours in both appearances', () {
    for (final tones in [MedalTones.light, MedalTones.dark]) {
      expect(
        [for (final ground in MedalGround.values) ground.colorsIn(tones)],
        [tones.peachGround, tones.steelGround, tones.goldGround],
      );
    }
    expect(
      MedalGround.steel.colorsIn(MedalTones.dark),
      isNot(MedalGround.steel.colorsIn(MedalTones.light)),
    );
  });
}
