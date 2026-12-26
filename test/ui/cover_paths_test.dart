import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover_paths.dart';

const _families = {
  CoverFamily.chest: ['Bench press', 'Incline dumbbell', 'Push-up'],
  CoverFamily.back: ['Barbell row', 'Lat pulldown', 'Pull-up'],
  CoverFamily.shoulders: ['Face pull', 'Lateral raise', 'Overhead press'],
  CoverFamily.arms: ['Hammer curl', 'Triceps pushdown'],
  CoverFamily.core: ['Hanging leg raise', 'Plank'],
  CoverFamily.legs: [
    'Calf raise',
    'Front squat',
    'Leg press',
    'Lunge',
    'Romanian deadlift',
  ],
};

CoverFamily _familyOf(String name) =>
    _families.entries.singleWhere((e) => e.value.contains(name)).key;

CoverSpec _specOf(Map<String, dynamic> raw) => CoverSpec(
  style: CoverStyle.values.byName((raw['style'] as String).toLowerCase()),
  color: CoverColor.values.byName(raw['colour'] as String),
  exercises: [
    for (final e in raw['exercises'] as List)
      CoverExercise(
        family: _familyOf(e['name'] as String),
        sets: e['sets'] as int,
        firstReps: e['firstReps'] as int,
      ),
  ],
);

final _number = RegExp(r'-?\d+(?:\.\d+)?');

/// The same commands, and numbers within 0.01.
void _expectSame(String? actual, Object? expected, String reason) {
  if (expected == null) {
    expect(actual, isNull, reason: reason);
    return;
  }
  final wanted = expected as String;
  expect(
    actual!.replaceAll(_number, '#'),
    wanted.replaceAll(_number, '#'),
    reason: reason,
  );
  List<double> numbers(String text) => [
    for (final m in _number.allMatches(text)) double.parse(m[0]!),
  ];
  final a = numbers(actual);
  final b = numbers(wanted);
  for (var i = 0; i < b.length; i++) {
    expect(a[i], closeTo(b[i], 0.0100001), reason: '$reason: $actual');
  }
}

int? _argb(Object? hex) => hex == null || hex == 'none'
    ? null
    : 0xFF000000 | int.parse((hex as String).substring(1), radix: 16);

void main() {
  final cases =
      (jsonDecode(File('docs/design/data/covers.json').readAsStringSync())
              as List)
          .cast<Map<String, dynamic>>();

  test('gives the shapes of all 49 cases of covers.json', () {
    expect(cases, hasLength(49));
    for (final raw in cases) {
      final name = '${raw['workout']} ${raw['style']} ${raw['colour']}';
      final art = coverArt(_specOf(raw));
      final paths = (raw['paths'] as List).cast<Map<String, dynamic>>();

      expect(art.background.toARGB32(), _argb(raw['background']), reason: name);
      expect(art.ghost ? 0.38 : 1, raw['opacity'] ?? 1, reason: name);
      expect(art.shapes, hasLength(paths.length), reason: name);
      for (var i = 0; i < paths.length; i++) {
        final shape = art.shapes[i];
        final path = paths[i];
        final reason = '$name, path $i';
        _expectSame(shape.d, path['d'], reason);
        _expectSame(shape.transform, path['transform'], reason);
        expect(shape.fill?.toARGB32(), _argb(path['fill']), reason: reason);
        expect(shape.stroke?.toARGB32(), _argb(path['stroke']), reason: reason);
        expect(
          shape.strokeWidth,
          closeTo((path['strokeWidth'] as num?) ?? 0, 0.0100001),
          reason: reason,
        );
      }
    }
  });

  CoverArt artOf(CoverStyle style, List<int> sets) => coverArt(
    CoverSpec(
      style: style,
      color: CoverColor.orange,
      exercises: [
        for (final count in sets)
          CoverExercise(family: CoverFamily.back, sets: count, firstReps: 8),
      ],
    ),
  );

  test('a mosaic has one step of two shapes for each set', () {
    final art = artOf(CoverStyle.mosaic, [4, 3]);

    expect(art.steps, 7);
    expect(art.shapesPerStep, 2);
    expect(
      [for (var i = 0; i < 7; i++) art.setOfStep(i)],
      [1, 2, 3, 4, 5, 6, 7],
    );
    expect(art.stepsFor(3), 3);
  });

  test('the steps of every style follow the sets to the last one', () {
    for (final style in CoverStyle.values) {
      for (final sets in [
        [1],
        [3, 3, 3],
        [10, 10, 10, 10],
      ]) {
        final art = artOf(style, sets);

        expect(art.stepsFor(0), 0);
        expect(art.stepsFor(art.sets), art.steps);
        expect(art.stepsFor(art.sets + 3), art.steps);
        expect(art.stepsFor(null), art.steps);
        expect(art.setOfStep(art.steps - 1), lessThanOrEqualTo(art.sets));
        for (var k = 0; k <= art.sets; k++) {
          final shown = art.stepsFor(k);
          for (var step = 0; step < art.steps; step++) {
            expect(art.setOfStep(step) <= k, step < shown);
          }
        }
      }
    }
  });

  test('strands are painted over and under, a step for each set', () {
    for (final style in [CoverStyle.thread, CoverStyle.braid]) {
      final art = artOf(style, [4, 3, 3]);
      final order = [for (final run in art.runs) run.step];

      expect(art.steps, 10);
      expect(order.toSet(), {for (var i = 0; i < 10; i++) i});
      expect(order.length, greaterThan(10));
      expect(art.runs.last.to, art.shapes.length);
    }
    final tiles = artOf(CoverStyle.mosaic, [2, 1]);
    expect(tiles.runs, [
      (step: 0, from: 0, to: 2),
      (step: 1, from: 2, to: 4),
      (step: 2, from: 4, to: 6),
    ]);
  });

  test('an exercise without sets leaves the ghost cover', () {
    final art = artOf(CoverStyle.horizon, [0]);

    expect(art.ghost, isTrue);
    expect(art.stepsFor(0), art.steps);
  });

  test('a ring of one set is painted as a circle', () {
    final art = artOf(CoverStyle.rings, [1]);

    expect(art.shapes.single.ringRadius, isNotNull);
    expect(art.background, const Color(0xFF141515));
  });

  test('one piece of each style is gold', () {
    const mark = Color(0xFFF3D48E);
    Map<int, Color> gold(CoverStyle style, CoverColor color) => goldShapes(
      CoverSpec(
        style: style,
        color: color,
        exercises: const [
          CoverExercise(family: CoverFamily.legs, sets: 3, firstReps: 5),
          CoverExercise(family: CoverFamily.back, sets: 2, firstReps: 8),
        ],
      ),
      exercise: 1,
      set: 1,
      gold: mark,
    );

    expect(gold(CoverStyle.rings, CoverColor.night), {4: mark});
    expect(gold(CoverStyle.mosaic, CoverColor.white), {
      8: CoverPalette.goldTile,
      9: mark,
    });
    expect(gold(CoverStyle.horizon, CoverColor.orange), {0: mark});
    expect(gold(CoverStyle.bloom, CoverColor.white), {
      1: CoverPalette.goldOnPeach,
    });
  });
}
