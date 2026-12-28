// Proves the generated drawings against docs/design/data/icons.json.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';

/// Reads the path commands of the file on its own, apart from the generator.
Path pathOf(String data) {
  final path = Path();
  final tokens = RegExp(
    r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)',
  ).allMatches(data).map((m) => m[0]!).toList();
  var i = 0;
  var command = '';
  var at = Offset.zero;
  var start = Offset.zero;
  double next() => double.parse(tokens[i++]);
  Offset point() => Offset(next(), next());
  while (i < tokens.length) {
    if (RegExp('[A-Za-z]').hasMatch(tokens[i])) command = tokens[i++];
    switch (command) {
      case 'M':
        at = start = point();
        path.moveTo(at.dx, at.dy);
        command = 'L';
      case 'L' || 'H' || 'V' || 'h' || 'v':
        at = switch (command) {
          'L' => point(),
          'H' => Offset(next(), at.dy),
          'V' => Offset(at.dx, next()),
          'v' => Offset(at.dx, at.dy + next()),
          _ => Offset(at.dx + next(), at.dy),
        };
        path.lineTo(at.dx, at.dy);
      case 'Q':
        final control = point();
        at = point();
        path.quadraticBezierTo(control.dx, control.dy, at.dx, at.dy);
      case 'C':
        final (first, second) = (point(), point());
        at = point();
        path.cubicTo(first.dx, first.dy, second.dx, second.dy, at.dx, at.dy);
      case 'a':
        final radius = Radius.elliptical(next(), next());
        next();
        final (large, sweep) = (next() == 1, next() == 1);
        final delta = point();
        // An arc that ends next to its start is a whole circle from its top.
        if (large && delta.distance <= 0.01) {
          final centre = at + Offset(0, radius.y);
          path.addOval(Rect.fromCircle(center: centre, radius: radius.x));
          at += delta;
          break;
        }
        at += delta;
        path.arcToPoint(at, radius: radius, largeArc: large, clockwise: sweep);
      case 'Z' || 'z':
        path.close();
        at = start;
    }
  }
  return path;
}

/// What the widget under [finder] paints.
List<Path> drawn(WidgetTester tester, Finder finder) {
  final custom = tester.widget<CustomPaint>(
    find.descendant(of: finder, matching: find.byType(CustomPaint)),
  );
  final canvas = TestRecordingCanvas();
  custom.painter!.paint(canvas, custom.size);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawPath)
        call.invocation.positionalArguments[0] as Path,
  ];
}

double lengthOf(Path path) =>
    path.computeMetrics().fold(0, (sum, metric) => sum + metric.length);

void expectSameShape(Path actual, Path expected, String name) {
  final (a, b) = (actual.getBounds(), expected.getBounds());
  for (final (x, y) in [
    (a.left, b.left),
    (a.top, b.top),
    (a.right, b.right),
    (a.bottom, b.bottom),
  ]) {
    expect(x, closeTo(y, 0.05), reason: '$name: $a, not $b');
  }
  expect(lengthOf(actual), closeTo(lengthOf(expected), 0.1), reason: name);
}

/// `more_horizontal` is [ZIcon.moreHorizontal].
String enumName(String key) =>
    key.replaceAllMapped(RegExp('_(.)'), (match) => match[1]!.toUpperCase());

void main() {
  final file =
      jsonDecode(File('docs/design/data/icons.json').readAsStringSync())
          as Map<String, dynamic>;
  final icons = (file['icons'] as Map).cast<String, String>();
  final equipment = (file['equipment'] as Map)
      .cast<String, Map<String, dynamic>>();
  final moods = (file['mood'] as Map).cast<String, List<dynamic>>();

  test('the enums name exactly what the file has', () {
    expect(ZIcon.values.map((i) => i.name), icons.keys.map(enumName));
    expect(
      Equipment.values.map((e) => e.name),
      unorderedEquals(equipment.keys.map((k) => k.toLowerCase())),
    );
    expect(moods.keys, ['1', '2', '3', '4', '5']);
  });

  testWidgets('every icon draws its path', (tester) async {
    await pumpZ(
      tester,
      Wrap(children: [for (final icon in ZIcon.values) ZGlyph(icon)]),
    );

    for (final (key, data) in icons.entries.map((e) => (e.key, e.value))) {
      final icon = ZIcon.values.byName(enumName(key));
      final paths = drawn(tester, find.byType(ZGlyph).at(icon.index));
      if (data.startsWith('circles')) {
        final dots = paths.last.getBounds();
        expect(dots.left, closeTo(9.6, 0.001));
        expect(dots.top, closeTo(2.6, 0.001));
        expect(dots.right, closeTo(14.4, 0.001));
        expect(dots.bottom, closeTo(21.4, 0.001));
        expect(paths.last.contains(const Offset(12, 12)), isTrue);
        expect(paths.last.contains(const Offset(12, 8.5)), isFalse);
      } else {
        expectSameShape(paths.single, pathOf(data), key);
      }
    }
  });

  testWidgets('every equipment icon draws its solid shapes', (tester) async {
    await pumpZ(
      tester,
      Wrap(
        children: [for (final kind in Equipment.values) EquipmentIcon(kind)],
      ),
    );

    for (final kind in Equipment.values) {
      final MapEntry(:key, :value) = equipment.entries.firstWhere(
        (e) => e.key.toLowerCase() == kind.name,
      );
      // The strokes come first, then the filled shapes.
      final [lines, fill] = drawn(
        tester,
        find.byType(EquipmentIcon).at(kind.index),
      );
      expectSameShape(lines, pathOf(value['lines'] as String? ?? ''), key);
      final rects = Path();
      for (final r in (value['rects'] as List? ?? []).cast<List<dynamic>>()) {
        final [x, y, width, height, corner] = [
          for (final v in r) (v as num).toDouble(),
        ];
        rects.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, width, height),
            Radius.circular(corner),
          ),
        );
      }
      final data = value['fill'] as String?;
      expectSameShape(fill, data == null ? rects : pathOf(data), key);
    }
  });

  testWidgets('every mood face draws eyes and mouth', (tester) async {
    await pumpZ(
      tester,
      Wrap(children: [for (var mood = 1; mood <= 5; mood++) MoodFace(mood)]),
    );

    for (var mood = 1; mood <= 5; mood++) {
      final [label as String, mouth as String] = moods['$mood']!;
      expectSameShape(
        drawn(tester, find.byType(MoodFace).at(mood - 1)).single,
        pathOf('M8.5 8.6 V10 M15.5 8.6 V10 $mouth'),
        label,
      );
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
  });

  test('has the list of a workout card', () {
    expect(icons.keys, contains('list'));
    expect(ZIcon.values, contains(ZIcon.list));
  });

  test('has the figure and the waves of the strength card', () {
    expect(icons.keys, containsAll(['figure', 'waves']));
    expect(ZIcon.values, containsAll([ZIcon.figure, ZIcon.waves]));
  });

  test('the arrows of the way back point up and down', () {
    expect(icons['arrow_up'], 'M12 19 V5 M6 11 L12 5 L18 11');
    expect(icons['arrow_down'], 'M12 5 V19 M6 13 L12 19 L18 13');
  });

  test('a warm-up is drawn rising and a wind-down falling', () {
    expect(icons['warm_up'], 'M5 18 C11 18 13 6 19 6');
    expect(icons['wind_down'], 'M5 6 C11 6 13 18 19 18');
  });
}
