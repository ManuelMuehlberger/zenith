import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/exercises/exercise_chart_layout.dart';

import '../strength/strength_harness.dart';

LiftPoint _point(int ago, double step, {double? line}) => LiftPoint(
  date: today.subtract(Duration(days: ago)),
  step: step,
  line: line,
);

LiftLayout _layout(
  List<LiftPoint> points, {
  int? shown,
  bool picked = false,
  double width = 330,
  double scale = 1,
  int? breakDays,
  DateTime? on,
}) => LiftLayout(
  points: points,
  breakDays: breakDays,
  today: on ?? today,
  size: Size(width, 184),
  shown: shown ?? points.length - 1,
  picked: picked,
  text: (value, {required long}) =>
      long ? '${value.round()} kg' : '${value.round()}',
  // About what tiny text takes.
  measure: (text, {required bold}) =>
      Size(text.length * 7.4 * scale, 16 * scale),
);

/// Whether the straight line from [from] to [to] goes through [rect].
bool _crosses(Offset from, Offset to, Rect rect) => [
  for (var i = 0; i <= 400; i++) Offset.lerp(from, to, i / 400)!,
].any(rect.contains);

/// The rules of the numbers on the steps.
void _expectClean(LiftLayout layout) {
  for (final (index, label) in layout.labels.indexed) {
    final rect = label.rect;
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(layout.size.width));
    expect(rect.bottom, lessThanOrEqualTo(layout.size.height));
    for (final other in layout.labels.skip(index + 1)) {
      expect(rect.overlaps(other.rect), isFalse, reason: 'two numbers');
    }
    // It lies wholly on the stairs.
    for (final step in layout.steps) {
      if (step.right > rect.left && step.left < rect.right) {
        expect(rect.top, greaterThan(step.top), reason: label.text);
      }
    }
    if (layout.hasLine) {
      for (var i = 1; i < layout.points.length; i++) {
        expect(
          _crosses(layout.at(i - 1), layout.at(i), rect),
          isFalse,
          reason: 'the line through ${label.text}',
        );
      }
    }
    if (layout.cursor case final x?) {
      expect(x < rect.left || x > rect.right, isTrue, reason: label.text);
    }
  }
}

void main() {
  test('puts equal weights on one step', () {
    final layout = _layout([
      _point(90, 45, line: 54),
      _point(60, 45, line: 55),
      _point(30, 50, line: 60),
      _point(0, 50, line: 62),
    ]);

    expect(layout.steps, hasLength(2));
    expect(layout.stepOfPoint, [0, 0, 1, 1]);
    expect(layout.steps.first.left, 0);
    expect(layout.steps.last.right, 330);
    expect(layout.steps.first.top, greaterThan(layout.steps.last.top));
    // The chosen step says its unit.
    expect(layout.labels.map((l) => l.text), ['50 kg', '45']);
    expect(layout.labels.first.bold, isTrue);
    _expectClean(layout);
  });

  test('shows one wide step and a dot after one workout', () {
    final layout = _layout([_point(0, 60, line: 76)]);

    expect(layout.steps.single.width, 330);
    expect(layout.hasLine, isFalse);
    expect(layout.at(0).dx, 165);
    expect(layout.labels.single.text, '60 kg');
    _expectClean(layout);
  });

  test('names the month also when none begins in the chart', () {
    final layout = _layout([_point(6, 60, line: 76)]);

    expect(layout.months.single.text, 'Dec');
    expect(layout.months.single.rect.center.dx, closeTo(165, 1));
  });

  test('writes the month of a first workout, also late in a year', () {
    for (final (day, month) in [
      (DateTime(2026, 12, 29), 'Dec'),
      (DateTime(2026, 12, 30), 'Dec'),
      (DateTime(2026, 12, 31), 'Dec'),
      (DateTime(2027, 2, 14), 'Feb'),
    ]) {
      final layout = _layout([LiftPoint(date: day, step: 40)], on: day);

      expect(layout.months.single.text, month, reason: '$day');
    }
  });

  test('puts the dot on the stairs where there is no line', () {
    final layout = _layout([_point(100, 8), _point(50, 6), _point(2, 8)]);

    for (var i = 0; i < 3; i++) {
      final dot = layout.at(i);
      final step = layout.steps[layout.stepOfPoint[i]];
      expect(dot.dy, step.top);
      expect(dot.dx, inInclusiveRange(step.left, step.right));
    }
  });

  test('has one scale, the line is never below its step', () {
    final layout = _layout([
      _point(60, 40, line: 40),
      _point(30, 95, line: 104.5),
      _point(0, 0, line: 31),
    ]);

    for (var i = 0; i < 3; i++) {
      expect(
        layout.at(i).dy,
        lessThanOrEqualTo(layout.steps[layout.stepOfPoint[i]].top),
      );
    }
    // Exactly on it where both are the same.
    expect(layout.at(0).dy, layout.steps.first.top);
    // A step of nothing is still seen.
    expect(layout.size.height - layout.steps.last.top, greaterThan(16));
  });

  test('shows a low bar where nothing but nothing was added', () {
    final layout = _layout([_point(30, 0), _point(0, 0)]);

    expect(layout.size.height - layout.steps.single.top, greaterThan(16));
    expect(layout.steps.single.top, greaterThan(layout.size.height / 2));
  });

  test('picks the nearest workout', () {
    final layout = _layout([_point(100, 40), _point(50, 45), _point(0, 50)]);

    expect(layout.nearest(0), 0);
    expect(layout.nearest(170), 1);
    expect(layout.nearest(330), 2);
  });

  test('keeps the numbers off each other, the line and the edges', () {
    final random = Random(1);
    for (var round = 0; round < 150; round++) {
      final count = 1 + random.nextInt(60);
      var kg = 5.0 + random.nextInt(100);
      final points = [
        for (var i = 0; i < count; i++)
          _point((count - i) * (1 + round % 9), () {
            if (random.nextInt(3) == 0) {
              kg = max(2.5, kg + (random.nextInt(7) - 2) * 2.5);
            }
            return kg;
          }(), line: kg * (1.05 + random.nextDouble() * 0.4)),
      ];
      _expectClean(
        _layout(
          points,
          shown: random.nextInt(count),
          picked: round.isEven,
          width: round % 3 == 0 ? 260 : 330,
          scale: round % 5 == 0 ? 2 : 1,
        ),
      );
    }
  });

  test('names the months that fit, over years every third or the years', () {
    List<String> months(int days) => [
      for (final month in _layout([
        for (var ago = days; ago > 0; ago -= 60) _point(ago, 40),
        _point(0, 50),
      ]).months)
        month.text,
    ];

    expect(months(120), ['Sep', 'Oct', 'Nov', 'Dec']);
    expect(months(480), ['Oct', 'Jan', 'Apr', 'Jul', 'Oct']);
    expect(months(1800), ['2023', '2024', '2025', '2026']);
  });

  test('names every second year or fewer where the years would touch', () {
    final months = _layout([
      for (var ago = 3640; ago > 0; ago -= 60) _point(ago, 40),
      _point(0, 50),
    ]).months;

    expect(
      [for (final month in months) month.text],
      ['2018', '2020', '2022', '2024', '2026'],
    );
    for (var i = 1; i < months.length; i++) {
      expect(months[i].rect.left - months[i - 1].rect.right, greaterThan(7));
    }
  });

  test('keeps the newest step wide enough for its number', () {
    for (final newest in [0, 1]) {
      for (final line in [true, false]) {
        final layout = _layout([
          _point(180, 40, line: line ? 50 : null),
          _point(90, 40, line: line ? 51 : null),
          _point(newest, 45, line: line ? 57 : null),
        ]);
        final step = layout.steps.last;
        final reason = 'new $newest days ago, line $line';

        expect(step.width, greaterThanOrEqualTo(28), reason: reason);
        expect(step.right, 330, reason: reason);
        final dot = layout.at(2).dx;
        expect(dot, inInclusiveRange(step.left, step.right), reason: reason);
        expect(layout.labels.first.rect.left, greaterThanOrEqualTo(step.left));
        expect(layout.nearest(329), 2, reason: reason);
        _expectClean(layout);
      }
    }
  });

  test('leaves a gap where the weight was left away', () {
    final layout = _layout([
      LiftPoint(
        date: today.subtract(const Duration(days: 100)),
        step: 10,
        line: 12,
        gapFrom: today.subtract(const Duration(days: 60)),
      ),
      _point(20, 10, line: 12),
      _point(0, 10, line: 13),
    ]);

    expect(layout.steps, hasLength(2));
    expect(layout.steps.first.right, lessThan(layout.steps.last.left - 50));
    final gap = layout.steps.first.right + 40;
    expect(layout.line.getBounds().left, lessThan(gap));
    for (final part in layout.line.computeMetrics()) {
      final ends = part.extractPath(0, part.length).getBounds();
      expect(ends.left < gap && ends.right > gap, isFalse);
    }
    // A time without weight is no long break, so no dots either.
    expect(layout.dots, isEmpty);
  });

  test('draws the best of each period where the days have no room', () {
    // Every third day over ten years, every second time much lighter.
    final points = [
      for (var i = 1200; i >= 0; i--)
        _point(i * 3, i.isEven ? 60 : 30, line: i.isEven ? 70 : 35),
    ];
    LiftLayout of({required bool condense}) => LiftLayout(
      points: points,
      today: today,
      size: const Size(330, 184),
      shown: points.length - 1,
      picked: false,
      text: (value, {required long}) => '${value.round()}',
      measure: (text, {required bold}) => Size(text.length * 7.4, 16),
      condense: condense,
    );

    final layout = of(condense: true);

    expect(of(condense: false).condensed, isFalse);
    expect(layout.condensed, isTrue);
    // The line still begins at the first workout.
    expect(layout.line.getBounds().left, closeTo(layout.at(0).dx, 1));
    // One height, as each year reaches the same best.
    expect(layout.steps, hasLength(1));
    // Dragging still finds single days.
    final middle = layout.at(600).dx;
    expect(layout.nearest(middle), closeTo(600, 3));
    expect(layout.at(601).dy, greaterThan(layout.at(600).dy));
    _expectClean(of(condense: false).choose(3, picked: true));
  });

  test('moves only the numbers for another workout', () {
    final layout = _layout([_point(90, 45, line: 54), _point(0, 50, line: 62)]);

    final other = layout.choose(0, picked: true);

    expect(other.sameGround(layout), isTrue);
    expect(identical(other.stairs, layout.stairs), isTrue);
    expect(other.labels.first.text, '45 kg');
    expect(layout.choose(1, picked: false), same(layout));
  });

  group('a long time without the exercise', () {
    List<LiftPoint> weekly(int from, int to, double kg) => [
      for (var ago = from; ago >= to; ago -= 7) _point(ago, kg, line: kg * 1.2),
    ];

    test('is folded between two workouts', () {
      final points = [...weekly(700, 420, 60), ...weekly(200, 4, 70)];
      final layout = _layout(points);
      final fold = layout.folds.single;
      final before = points.indexWhere((p) => p.step == 70) - 1;

      expect(fold.after, before);
      expect(fold.text, '7 months off');
      expect(layout.breakAfter(before), '7 months off');
      expect(layout.breakAfter(before - 1), isNull);
      expect(fold.rect.width, closeTo(43, 0.01));
      expect(layout.steps.first.right, fold.rect.left);
      expect(layout.steps.last.left, closeTo(fold.rect.right, 0.01));
      expect(fold.from, layout.steps.first.top);
      expect(fold.to, layout.steps.last.top);
      // The line stops before it and goes on in dots across it.
      for (final part in layout.line.computeMetrics()) {
        final ends = part.extractPath(0, part.length).getBounds();
        expect(
          ends.left < fold.rect.left && ends.right > fold.rect.right,
          isFalse,
        );
      }
      final (from, to) = (layout.at(before), layout.at(before + 1));
      expect(layout.dots, isNotEmpty);
      for (final dot in layout.dots) {
        expect(dot.dx, inExclusiveRange(from.dx, to.dx));
        final share = (dot.dx - from.dx) / (to.dx - from.dx);
        expect(dot.dy, closeTo(from.dy + (to.dy - from.dy) * share, 0.01));
      }
      // Its length stands below it, clear of the months.
      final label = layout.months.singleWhere((month) => month.bold);
      expect(label.text, fold.text);
      for (final month in layout.months.where((month) => !month.bold)) {
        expect(month.rect.overlaps(label.rect), isFalse);
      }
      _expectClean(layout);
    });

    test('has no dots after the latest workout', () {
      final layout = _layout(weekly(700, 420, 60));

      expect(layout.folds, hasLength(1));
      expect(layout.dots, isEmpty);
    });

    test('is folded at the end, up to today', () {
      final layout = _layout(weekly(700, 365, 60));

      expect(layout.folds.single.text, '12 months off');
      expect(layout.folds.single.rect.right, 330);
      expect(layout.folds.single.to, layout.steps.last.top);
      expect(layout.at(layout.points.length - 1).dx, lessThan(330 - 40));
    });

    test('is folded after a single workout', () {
      final layout = _layout([_point(400, 60, line: 70)]);

      expect(layout.steps.single.width, closeTo(330 - 46 + 3, 0.01));
      expect(layout.folds.single.rect.right, 330);
    });

    test('leaves room for the workouts around it', () {
      final layout = _layout([
        _point(1500, 50),
        ...weekly(1100, 700, 60),
        _point(300, 70),
        _point(0, 80),
      ]);

      expect(layout.folds, hasLength(3));
      for (final step in layout.steps) {
        expect(step.width, greaterThanOrEqualTo(27.9));
      }
      expect(layout.steps.last.right, closeTo(330, 0.01));
    });

    test('is none where the exercise is always done that rarely', () {
      expect(
        _layout([
          for (var ago = 600; ago >= 0; ago -= 60) _point(ago, 60),
        ]).folds,
        isEmpty,
      );
      expect(_layout([_point(60, 60), _point(0, 60)]).folds, isEmpty);
    });

    test('stays folded even on a dense timeline', () {
      expect(
        _layout([...weekly(3000, 400, 60), ...weekly(350, 0, 60)]).folds,
        hasLength(1),
      );
    });

    test('keeps to the edges with many of them and any width', () {
      for (final width in [220.0, 330.0]) {
        final layout = _layout(
          [
            for (var i = 3; i >= 0; i--)
              ...weekly(i * 800 + 60, i * 800 + 2, 63.0 - i),
          ],
          width: width,
          scale: 2,
        );
        expect(layout.folds, hasLength(3));
        expect(layout.steps.last.right, closeTo(width, 0.01));
        for (final month in layout.months) {
          expect(month.rect.left, greaterThanOrEqualTo(0));
          expect(month.rect.right, lessThanOrEqualTo(width));
        }
        _expectClean(layout);
      }
    });
  });

  test('has no fold where there is nothing to show', () {
    final layout = _layout([
      LiftPoint(
        date: today.subtract(const Duration(days: 400)),
        step: 10,
        line: 12,
        gapFrom: today.subtract(const Duration(days: 390)),
      ),
      for (var ago = 100; ago >= 0; ago -= 7) _point(ago, 10, line: 12),
    ]);

    expect(layout.folds, isEmpty);
    expect(layout.breakAfter(0), isNull);
  });

  test('folds by the given days, else by its own workouts', () {
    final points = [_point(164, 105), _point(2, 110)];

    expect(_layout(points).folds, isEmpty);
    expect(_layout(points, breakDays: 42).folds.single.text, '5 months off');
  });
}
