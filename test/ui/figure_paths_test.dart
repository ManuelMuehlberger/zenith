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
}
