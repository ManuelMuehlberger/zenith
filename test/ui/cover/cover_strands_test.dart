import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover/cover_painting.dart';
import 'package:zenith/ui/cover_paths.dart';

const _gold = Color(0xFFF3D48E);

CoverSpec _spec(
  CoverStyle style,
  List<(CoverFamily, int)> exercises, {
  CoverColor color = CoverColor.orange,
}) => CoverSpec(
  style: style,
  color: color,
  exercises: [
    for (final (family, sets) in exercises)
      CoverExercise(family: family, sets: sets, firstReps: 8),
  ],
);

Rect _boundsOf(CoverShape shape) => parseCoverPath(shape.d).getBounds();

/// The strands in front that are as wide as their loop is high.
List<CoverShape> _loops(CoverArt art) => [
  for (final shape in art.shapes)
    if (shape.part == CoverPart.front && _boundsOf(shape).height > 1) shape,
];

Map<int, Color> _goldOf(CoverSpec spec) =>
    goldShapes(spec, exercise: 1, set: 1, gold: _gold);

void main() {
  test('the thread has a loop for each set, on one line up to seven', () {
    final short = coverArt(_spec(CoverStyle.thread, [(CoverFamily.legs, 5)]));
    final long = coverArt(
      _spec(CoverStyle.thread, [
        for (var i = 0; i < 8; i++) (CoverFamily.back, 5),
      ]),
    );
    Set<int> floors(CoverArt art) => {
      for (final loop in _loops(art)) _boundsOf(loop).bottom.round(),
    };

    expect(_loops(short), hasLength(5));
    expect(floors(short), hasLength(1));
    expect(_loops(long), hasLength(40));
    expect(floors(long), hasLength(4));
  });

  test('large muscles have taller loops', () {
    final loops = _loops(
      coverArt(
        _spec(CoverStyle.thread, [
          (CoverFamily.legs, 1),
          (CoverFamily.core, 1),
        ]),
      ),
    );

    expect(
      _boundsOf(loops.first).height,
      greaterThan(_boundsOf(loops.last).height * 1.3),
    );
  });

  test('cardio alone is a wave for each exercise', () {
    final art = coverArt(
      _spec(CoverStyle.thread, [
        (CoverFamily.cardio, 1),
        (CoverFamily.cardio, 2),
      ]),
    );

    expect([for (final shape in art.shapes) shape.step], [0, 1]);
  });

  test('every shape stays within the height of the cover', () {
    for (final style in [CoverStyle.thread, CoverStyle.braid]) {
      for (var count = 1; count <= 14; count++) {
        final art = coverArt(
          _spec(style, [
            for (var i = 0; i < count; i++)
              (CoverFamily.values[i % 7], 1 + i % 5),
          ]),
        );
        for (final shape in art.shapes) {
          if (shape.part == CoverPart.gap) continue;
          final bounds = _boundsOf(shape).inflate(shape.strokeWidth / 2);
          expect(bounds.top, greaterThan(-1), reason: '$style $count');
          expect(bounds.bottom, lessThan(101), reason: '$style $count');
        }
      }
    }
  });

  test('the braid has a stripe for each set, or a whole band for many', () {
    int stripes(List<(CoverFamily, int)> exercises) => coverArt(
      _spec(CoverStyle.braid, exercises),
    ).shapes.where((shape) => shape.part == CoverPart.front).length;

    expect(stripes([(CoverFamily.legs, 5)]), 5);
    expect(stripes([(CoverFamily.legs, 4), (CoverFamily.back, 3)]), 7);
    expect(stripes([(CoverFamily.cardio, 1)]), 4);
    // Five crossings of nine bands.
    expect(
      stripes([for (var i = 0; i < 9; i++) (CoverFamily.chest, 4)]),
      5 * 9,
    );
  });

  test('two bands change places, the upper one passes over', () {
    final art = coverArt(
      _spec(CoverStyle.braid, [(CoverFamily.legs, 1), (CoverFamily.back, 1)]),
    );
    final bands = [
      for (final shape in art.shapes)
        if (shape.part == CoverPart.front) shape,
    ];

    expect([for (final band in bands) band.step], [1, 0]);
    expect(art.runs.last.step, 0);
  });

  test('only the strands of the great jump are gold', () {
    for (final style in [CoverStyle.thread, CoverStyle.braid]) {
      final spec = _spec(style, [(CoverFamily.legs, 3), (CoverFamily.back, 2)]);
      final art = coverArt(spec);
      final gold = _goldOf(spec);

      expect(gold.values, contains(_gold));
      for (final i in gold.keys) {
        expect(art.stepOf(i), 4);
        expect(
          art.shapes[i].part,
          isNot(anyOf(CoverPart.gap, CoverPart.shine)),
        );
      }
    }
    final onPeach = _goldOf(
      _spec(CoverStyle.braid, [
        (CoverFamily.legs, 3),
        (CoverFamily.back, 2),
      ], color: CoverColor.white),
    );
    expect(onPeach.values.toSet(), {CoverPalette.goldOnPeach});
  });
}
