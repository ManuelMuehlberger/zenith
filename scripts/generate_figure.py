#!/usr/bin/env python3
"""Writes lib/ui/figure_paths.dart from docs/design/data/body.json.

Run it after body.json changed. It knows only closed paths made of quadratic
curves, with one decimal, and stops at anything else.

Each closed shape becomes the number of its curves, its start, and for every
curve the control point and the end, both relative to the end before. All
numbers are tenths of a unit of the view box.

The muscles that are split also get their parts, as the numbers of their shapes
in the order of the muscle. PART_SHAPES says which these are, the same for both
figures.
"""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'docs/design/data/body.json'
TARGET = ROOT / 'lib/ui/figure_paths.dart'

NUMBER = r'-?\d+(?:\.\d)?'
PAIR = rf'{NUMBER} {NUMBER}'
SHAPE = re.compile(rf'M({PAIR})((?:Q{PAIR} {PAIR})+)Z')
WIDTH = 80
PARTS = ('behind', 'body', 'detail', 'hair', 'ponytail')

PART_SHAPES = {
    ('front', 'Chest'): {'upperChest': [0, 1], 'chest': [2, 3]},
    ('front', 'Back'): {'lats': [0, 1], 'traps': [2, 3]},
    ('front', 'Shoulders'): {'frontShoulders': [0, 1], 'sideShoulders': [2, 3]},
    ('front', 'Core'): {'abs': list(range(8)), 'obliques': list(range(8, 14))},
    ('back', 'Back'): {
        'traps': [0, 1],
        'middleBack': [2, 3],
        'lats': [4, 5],
        'lowerBack': [6, 7],
    },
    ('back', 'Shoulders'): {'rearShoulders': [0, 1]},
    ('back', 'Core'): {'obliques': [0, 1]},
}


def part_shapes(side, muscles):
    """The lines of the parts, each shape of a split muscle in just one."""
    for muscle, data in muscles.items():
        parts = PART_SHAPES.get((side, muscle))
        if parts is None:
            continue
        numbers = sorted(n for shapes in parts.values() for n in shapes)
        if numbers != list(range(len(SHAPE.findall(data)))):
            raise SystemExit(f'The parts of {side} {muscle} miss its shapes')
        for part, shapes in parts.items():
            yield f'      MusclePart.{part}: {shapes},'


def tenths(text):
    return [round(float(value) * 10) for value in text.split()]


def encode(data):
    values = []
    end = 0
    for shape in SHAPE.finditer(data):
        if shape.start() != end:
            break
        end = shape.end()
        x, y = tenths(shape[1])
        curves = shape[2].split('Q')[1:]
        values += [len(curves), x, y]
        for curve in curves:
            cx, cy, nx, ny = tenths(curve)
            values += [cx - x, cy - y, nx - x, ny - y]
            x, y = nx, ny
    if end != len(data):
        raise SystemExit(f'Unknown path data at {data[end:end + 40]!r}')
    return values


def rows(values):
    row = ''
    for value in values:
        item = f'{value},'
        if len(row) + len(item) > WIDTH:
            yield row
            row = ''
        row += item
    if row:
        yield row


def main():
    source = json.loads(SOURCE.read_text())
    constants = {}
    lines = []

    def constant(name, data):
        """The name of the list for [data]. Equal paths share one list."""
        if data not in constants:
            constants[data] = name
            if data:
                lines.extend(['', f'const {name} = <int>[', *rows(encode(data)),
                              '];'])
            else:
                lines.extend(['', f'const {name} = <int>[];'])
        return constants[data]

    entries = []
    for shape, sides in source['figures'].items():
        for side, parts in sides.items():
            prefix = f'_{shape}{side.title()}'
            fields = {
                part: constant(f'{prefix}{part.title()}', parts[part])
                for part in PARTS
            }
            muscles = [
                f'      Muscle.{muscle.lower()}: '
                f'{constant(prefix + muscle, data)},'
                for muscle, data in parts['muscles'].items()
            ]
            entries += [
                f'  (FigureShape.{shape}, FigureSide.{side}): FigureData(',
                *[f'    {part}: {name},' for part, name in fields.items()],
                '    muscles: {',
                *muscles,
                '    },',
                '    parts: {',
                *part_shapes(side, parts['muscles']),
                '    },',
                '  ),',
            ]

    TARGET.write_text('\n'.join([
        '// Written by scripts/generate_figure.py from',
        '// docs/design/data/body.json. Do not edit by hand.',
        '// dart format off',
        '',
        "import '../domain/muscle.dart';",
        '',
        '/// The paths of one side of one figure, in the form described in the',
        '/// script. An empty list is a part the figure does not have.',
        'class FigureData {',
        '  const FigureData({',
        *[f'    required this.{part},' for part in PARTS],
        '    required this.muscles,',
        '    required this.parts,',
        '  });',
        f'  final List<int> {", ".join(PARTS)};',
        '  final Map<Muscle, List<int>> muscles;',
        '',
        '  /// The numbers of the shapes of a part among those of its muscle.',
        '  final Map<MusclePart, List<int>> parts;',
        '}',
        '',
        '/// The view box: x from -90 to 90, y from 0 to 392.',
        'const figureWidth = %s.0;' % source['viewBox'][2],
        'const figureHeight = %s.0;' % source['viewBox'][3],
        '',
        'const figureData = <(FigureShape, FigureSide), FigureData>{',
        *entries,
        '};',
        *lines,
        '',
    ]))


if __name__ == '__main__':
    main()
