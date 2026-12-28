import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/rings.dart';

void main() {
  test('flattens the week the further it is from the white line', () {
    expect(RingScene.weekRadius(1), 95);
    expect(RingScene.weekRadius(1.02), closeTo(100, .5));
    expect(RingScene.weekRadius(1.06), closeTo(105, .5));
    expect(RingScene.weekRadius(1.15), closeTo(109, .5));
    expect(RingScene.weekRadius(.93), closeTo(83.5, .5));
    expect(RingScene.weekRadius(1.6), lessThanOrEqualTo(110));
    expect(RingScene.weekRadius(.5), greaterThanOrEqualTo(60));
  });

  test('no ring reaches past a later one or the white line', () {
    final rings = RingScene.of(ringWeek(RingWeek.full)).rings;

    expect(rings, hasLength(7));
    for (var i = 1; i < rings.length; i++) {
      for (var at = 0; at < ringMuscles.length; at++) {
        expect(rings[i].radii[at], lessThanOrEqualTo(rings[i - 1].radii[at]));
        expect(rings[i].radii[at], lessThanOrEqualTo(95));
      }
    }
    expect(rings.last.tone, 0);
  });

  test('the first week has a disc and the dots on the circle', () {
    final scene = RingScene.of(ringFirstWeek());

    expect(scene.disc, 34);
    expect(scene.week, isNull);
    expect(scene.rings, isEmpty);
    expect(scene.marks.map((m) => m.radius).toSet(), {95});
    expect(RingScene.of(ringFirstWeek(), small: true).marks, isEmpty);
  });

  test('finds the muscle of a point', () {
    expect(RingScene.muscleAt(RingScene.pointAt(0, 50)), Muscle.chest);
    expect(RingScene.muscleAt(RingScene.pointAt(10, 120)), Muscle.biceps);
    expect(RingScene.muscleAt(RingScene.pointAt(3, 170)), isNull);
  });
}
