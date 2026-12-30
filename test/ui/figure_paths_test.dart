import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/ui/figure_paths.dart';

/// The numbers of a path of body.json in tenths, shape by shape.
List<List<int>> _source(String data) => [
  for (final shape in data.split('Z'))
    if (shape.isNotEmpty)
      [
        for (final number in RegExp(r'-?\d+(\.\d+)?').allMatches(shape))
          (double.parse(number[0]!) * 10).round(),
      ],
];

/// The same numbers out of the form of the generator.
List<List<int>> _dart(List<int> values) {
  final shapes = <List<int>>[];
  var index = 0;
  while (index < values.length) {
    final curves = values[index];
    var x = values[index + 1];
    var y = values[index + 2];
    index += 3;
    final shape = [x, y];
    for (var i = 0; i < curves; i++, index += 4) {
      shape.addAll([x + values[index], y + values[index + 1]]);
      x += values[index + 2];
      y += values[index + 3];
      shape.addAll([x, y]);
    }
    shapes.add(shape);
  }
  return shapes;
}

/// The points of the outline between the chest and the hips, without the arms.
List<(int, int)> _waist(List<int> body) {
  final outline = _dart(body).first;
  return [
        (outline[0], outline[1]),
        for (var i = 4; i < outline.length; i += 4)
          (outline[i], outline[i + 1]),
      ]
      .where(
        (point) => point.$1.abs() < 400 && point.$2 > 1300 && point.$2 < 1650,
      )
      .toList();
}

void main() {
  final json =
      jsonDecode(File('docs/design/data/body.json').readAsStringSync())
          as Map<String, dynamic>;

  test('has the view box of body.json', () {
    expect(json['viewBox'], [-figureWidth / 2, 0, figureWidth, figureHeight]);
  });

  test('holds every part of every figure and side', () {
    final figures = json['figures'] as Map<String, dynamic>;
    var sides = 0;
    for (final shape in FigureShape.values) {
      for (final side in FigureSide.values) {
        final source = figures[shape.name][side.name] as Map<String, dynamic>;
        final data = figureData[(shape, side)]!;
        final parts = {
          'behind': data.behind,
          'body': data.body,
          'detail': data.detail,
          'hair': data.hair,
          'ponytail': data.ponytail,
        };
        expect(source.keys.toSet(), {...parts.keys, 'muscles'});
        for (final MapEntry(key: name, value: values) in parts.entries) {
          expect(
            _dart(values),
            _source(source[name] as String),
            reason: '${shape.name} ${side.name} $name',
          );
        }
        final muscles = source['muscles'] as Map<String, dynamic>;
        expect(data.muscles.keys.map((muscle) => muscle.label), muscles.keys);
        for (final MapEntry(key: muscle, value: values)
            in data.muscles.entries) {
          expect(
            _dart(values),
            _source(muscles[muscle.label] as String),
            reason: '${shape.name} ${side.name} ${muscle.label}',
          );
        }
        sides++;
      }
    }
    expect(sides, 4);
    expect(figureData, hasLength(4));
  });

  test('every figure has the forearms on both sides, not as detail', () {
    for (final MapEntry(key: (shape, side), value: data)
        in figureData.entries) {
      final reason = '${shape.name} ${side.name}';
      expect(
        _dart(data.muscles[Muscle.forearms]!),
        hasLength(4),
        reason: reason,
      );
      // Neck and knees stay grey on the front, nothing does from behind.
      expect(
        _dart(data.detail),
        hasLength(side == FigureSide.front ? 4 : 0),
        reason: reason,
      );
    }
  });

  test('the female waist is the same from the front and from behind', () {
    final [front, back] = [
      for (final side in FigureSide.values)
        _waist(figureData[(FigureShape.female, side)]!.body),
    ];
    expect(front, isNotEmpty);
    expect(front, back);
  });

  test('every shape of a split muscle belongs to one part', () {
    for (final MapEntry(key: (shape, side), value: data)
        in figureData.entries) {
      for (final muscle in data.muscles.keys) {
        final numbers = [
          for (final MapEntry(key: part, value: shapes) in data.parts.entries)
            if (part.muscle == muscle) ...shapes,
        ]..sort();
        final count = _dart(data.muscles[muscle]!).length;
        expect(
          numbers,
          MusclePart.of(muscle).isEmpty
              ? isEmpty
              : List.generate(count, (i) => i),
          reason: '${shape.name} ${side.name} ${muscle.name}',
        );
      }
    }
    expect({
      for (final data in figureData.values) ...data.parts.keys,
    }, MusclePart.values.toSet());
  });
}
