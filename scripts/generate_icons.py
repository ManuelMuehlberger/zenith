#!/usr/bin/env python3
"""Writes lib/ui/icons/icon_paths.dart from docs/design/data/icons.json.

Run it after icons.json changed. It knows only the path commands that file
uses and stops at any other one.
"""

import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'docs/design/data/icons.json'
TARGET = ROOT / 'lib/ui/icons/icon_paths.dart'

# From the note in icons.json: stroke 2, but 2.4 for these, and the mood eyes.
WIDTHS = {'back': 2.4, 'next': 2.4, 'down': 2.4, 'more_horizontal': 3.4}
EYES = 'M8.5 8.6 V10 M15.5 8.6 V10'
ARGUMENTS = {
    'M': 2, 'L': 2, 'H': 1, 'V': 1, 'Q': 4, 'C': 6, 'Z': 0,
    'a': 7, 'h': 1, 'v': 1, 'z': 0,
}
TOKEN = re.compile(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)')
CIRCLES = re.compile(r'circles r ([\d.]+) at ((?:\([\d.]+,[\d.]+\) ?)+), filled')


def number(value):
    return f'{round(value, 3):g}'


def camel(name):
    head, *rest = name.lower().split('_')
    return head + ''.join(word.title() for word in rest)


def commands(data):
    tokens = TOKEN.findall(data)
    index = 0
    command = None
    while index < len(tokens):
        if tokens[index].isalpha():
            command = tokens[index]
            index += 1
        size = ARGUMENTS[command]
        yield command, [float(t) for t in tokens[index:index + size]]
        index += size
        # Pairs that follow a move are lines.
        if command == 'M':
            command = 'L'


def circle(x, y, radius):
    return (f'..addOval(Rect.fromCircle(center: const Offset({number(x)}, '
            f'{number(y)}), radius: {number(radius)}))')


def path(data):
    x = y = start_x = start_y = 0.0
    calls = []
    for command, values in commands(data):
        if command in 'ML':
            x, y = values
            if command == 'M':
                start_x, start_y = x, y
            method = 'moveTo' if command == 'M' else 'lineTo'
            calls.append(f'..{method}({number(x)}, {number(y)})')
        elif command in 'HVhv':
            if command in 'Hh':
                x = values[0] if command == 'H' else x + values[0]
            else:
                y = values[0] if command == 'V' else y + values[0]
            calls.append(f'..lineTo({number(x)}, {number(y)})')
        elif command == 'Q':
            x, y = values[2:]
            calls.append(f'..quadraticBezierTo({", ".join(map(number, values))})')
        elif command == 'C':
            x, y = values[4:]
            calls.append(f'..cubicTo({", ".join(map(number, values))})')
        elif command == 'a':
            rx, ry, turn, large, sweep, dx, dy = values
            if large and abs(dx) <= 0.01 and dy == 0:
                # A whole circle, drawn from its top. An arc this close to its
                # own start is not exact.
                calls.append(circle(x, y + ry, rx))
                x += dx
                continue
            x, y = x + dx, y + dy
            extra = ''
            if large:
                extra += ', largeArc: true'
            if not sweep:
                extra += ', clockwise: false'
            calls.append(
                f'..arcToPoint(const Offset({number(x)}, {number(y)}), '
                f'radius: const Radius.elliptical({number(rx)}, {number(ry)})'
                f'{extra})')
        else:
            x, y = start_x, start_y
            calls.append('..close()')
    return 'Path()' + ''.join(calls)


def art(data, width=2):
    filled = CIRCLES.fullmatch(data)
    if filled:
        radius = float(filled[1])
        dots = ''.join(
            circle(float(x), float(y), radius)
            for x, y in re.findall(r'\(([\d.]+),([\d.]+)\)', filled[2]))
        return f'_Art(Path(), fill: Path(){dots})'
    extra = '' if width == 2 else f', width: {number(width)}'
    return f'_Art({path(data)}{extra})'


def rect(x, y, width, height, corner):
    sides = ', '.join(map(number, (x, y, width, height)))
    return (f'..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH({sides}), '
            f'const Radius.circular({number(corner)})))')


def solid(shape):
    fill = 'Path()' + ''.join(rect(*r) for r in shape.get('rects', []))
    if 'fill' in shape:
        fill = path(shape['fill'])
    lines = path(shape['lines']) if 'lines' in shape else 'Path()'
    turn = f', turn: {number(shape["turn"])}' if 'turn' in shape else ''
    return f'_Art({lines}, fill: {fill}{turn})'


def main():
    source = json.loads(SOURCE.read_text())
    lines = [
        '// Written by scripts/generate_icons.py from',
        '// docs/design/data/icons.json. Do not edit by hand.',
        '',
        "part of '../icons.dart';",
        '',
    ]
    icons = []
    for name, data in source['icons'].items():
        width = WIDTHS.get(name, 2)
        lines.append(f'final _{camel(name)} = {art(data, width)};')
        icons.append(f'ZIcon.{camel(name)} => _{camel(name)},')
    equipment = []
    for name, data in source['equipment'].items():
        lines.append(f'final _{camel(name)} = {solid(data)};')
        equipment.append(f'Equipment.{camel(name)} => _{camel(name)},')
    moods = []
    for key, (label, data) in source['mood'].items():
        lines.append(f'final _mood{key} = {art(f"{EYES} {data}")};')
        moods.append(f"('{label}', _mood{key}),")
    lines += [
        '',
        '_Art _iconArt(ZIcon icon) => switch (icon) {',
        *icons,
        '};',
        '',
        '_Art _equipmentArt(Equipment equipment) => switch (equipment) {',
        *equipment,
        '};',
        '',
        '/// 1 to 5, each with its word.',
        'final _moods = [',
        *moods,
        '];',
        '',
    ]
    TARGET.write_text('\n'.join(lines))
    subprocess.run(['dart', 'format', str(TARGET)], check=True, cwd=ROOT)


if __name__ == '__main__':
    main()
