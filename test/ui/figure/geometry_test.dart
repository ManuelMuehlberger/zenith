import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/ui/figure/geometry.dart';

/// 11 logical pixels on a figure 372 high.
const _reach = 11 * 392 / 372;

/// The middle of every closed shape of [path]: the middle of the widest run
/// inside it, halfway down.
List<Offset> _middles(Path path) => [
  for (final metric in path.computeMetrics())
    _middle(Path()..addPath(metric.extractPath(0, metric.length), Offset.zero)),
];

Offset _middle(Path shape) {
  shape.close();
  final box = shape.getBounds();
  final y = box.center.dy;
  var best = (0.0, 0.0);
  double? start;
  for (var x = box.left; x <= box.right + 0.2; x += 0.1) {
    if (shape.contains(Offset(x, y))) {
      start ??= x;
    } else if (start != null) {
      if (x - start > best.$2 - best.$1) best = (start, x);
      start = null;
    }
  }
  return Offset((best.$1 + best.$2) / 2, y);
}

void main() {
  test('a tap in the middle of every muscle returns that muscle', () {
    for (final shape in FigureShape.values) {
      for (final side in FigureSide.values) {
        final geometry = FigureGeometry.of(shape, side);
        for (final MapEntry(key: muscle, value: path)
            in geometry.muscles.entries) {
          final middles = _middles(path);
          expect(middles, isNotEmpty);
          for (final middle in middles) {
            expect(
              geometry.muscleAt(middle, _reach),
              muscle,
              reason: '${shape.name} ${side.name} ${muscle.label} $middle',
            );
          }
        }
      }
    }
  });

  test('both sides show the muscles of FG3', () {
    for (final shape in FigureShape.values) {
      expect(FigureGeometry.of(shape, FigureSide.front).muscles.keys.toSet(), {
        Muscle.chest,
        Muscle.back,
        Muscle.shoulders,
        Muscle.biceps,
        Muscle.core,
        Muscle.quads,
        Muscle.calves,
      });
      expect(FigureGeometry.of(shape, FigureSide.back).muscles.keys.toSet(), {
        Muscle.back,
        Muscle.shoulders,
        Muscle.triceps,
        Muscle.core,
        Muscle.glutes,
        Muscle.hamstrings,
        Muscle.calves,
      });
    }
  });

  test('forearm, hand, foot, knee, neck and head belong to no muscle', () {
    const points = {
      (FigureShape.male, FigureSide.front): {
        'head': Offset(0, 25),
        'neck': Offset(6, 60),
        'forearm': Offset(70, 178),
        'other forearm': Offset(-70, 178),
        'hand': Offset(78, 225),
        'knee': Offset(22, 286),
        'foot': Offset(24, 382),
      },
      (FigureShape.female, FigureSide.front): {
        'head': Offset(0, 25),
        'neck': Offset(4, 62),
        'forearm': Offset(56, 170),
        'hand': Offset(62, 215),
        'knee': Offset(20, 282),
        'foot': Offset(20, 382),
      },
      (FigureShape.male, FigureSide.back): {
        'head': Offset(0, 22),
        'forearm': Offset(71, 178),
        'hand': Offset(78, 225),
        'foot': Offset(24, 382),
      },
      (FigureShape.female, FigureSide.back): {
        'head': Offset(0, 22),
        'forearm': Offset(56, 170),
        'hand': Offset(62, 215),
        'foot': Offset(20, 382),
      },
    };
    for (final MapEntry(key: (shape, side), value: parts) in points.entries) {
      for (final MapEntry(key: part, value: point) in parts.entries) {
        expect(
          FigureGeometry.of(shape, side).muscleAt(point, _reach),
          isNull,
          reason: '${shape.name} ${side.name} $part',
        );
      }
    }
  });

  test('a near miss takes the nearest muscle, up to the reach', () {
    final geometry = FigureGeometry.of(FigureShape.male, FigureSide.front);
    final chest = geometry.muscles[Muscle.chest]!.getBounds();
    final biceps = geometry.muscles[Muscle.biceps]!.getBounds();
    // Left and right of the arm, outside the body.
    final beside = Offset(biceps.right + 6, 135);

    expect(geometry.muscles[Muscle.biceps]!.contains(beside), isFalse);
    expect(geometry.muscleAt(beside, _reach), Muscle.biceps);
    expect(geometry.muscleAt(beside, 1), isNull);
    expect(geometry.muscleAt(Offset(chest.right + 60, 40), _reach), isNull);
  });

  test('a figure is built once', () {
    final geometry = FigureGeometry.of(FigureShape.male, FigureSide.front);

    expect(
      FigureGeometry.of(FigureShape.male, FigureSide.front),
      same(geometry),
    );
    expect(geometry.body, same(geometry.body));
  });
}
