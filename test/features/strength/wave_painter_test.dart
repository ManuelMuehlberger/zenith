import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/strength_waves.dart';
import 'package:zenith/features/strength/wave_painter.dart';
import 'package:zenith/features/strength/wave_scene.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

WaveScene _scene({String? picked}) {
  final list = [strength('a', percent: 40), strength('b')];
  return WaveModel(
    all: list,
    span: WaveSpan(list, Timeframe.all, today),
    tones: WaveTones.light,
    picked: picked,
  ).scene;
}

Future<void> _pump(WidgetTester tester, WavePainter painter) => pumpZ(
  tester,
  RepaintBoundary(
    child: CustomPaint(size: const Size(366, 400), painter: painter),
  ),
);

/// The strengths of the lines in the colour of the card. The painter uses one
/// paint for all lines, so that they have to be read while it draws.
class _EdgeCanvas extends TestRecordingCanvas {
  _EdgeCanvas(this.ground);
  final Color ground;
  final edges = <double>{};

  @override
  void drawLine(Offset from, Offset to, Paint paint) {
    final color = paint.color;
    if (color.toARGB32() | 0xFF000000 == ground.toARGB32()) {
      edges.add(color.a);
    }
  }
}

class _ColorCanvas extends TestRecordingCanvas {
  final colors = <int>[];

  @override
  void drawLine(Offset from, Offset to, Paint paint) =>
      colors.add(paint.color.toARGB32());
}

class _FoldCanvas extends TestRecordingCanvas {
  final paths = <int>[];
  final circles = <int>[];

  @override
  void drawPath(Path path, Paint paint) => paths.add(paint.color.toARGB32());

  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      circles.add(paint.color.toARGB32());
}

void main() {
  testWidgets('draws a white line at a day in the past', (tester) async {
    await _pump(
      tester,
      WavePainter(
        scene: _scene(),
        tones: WaveTones.light,
        now: 0.5,
        details: 1,
        dates: const [(x: 348, text: 'Today', align: 1)],
        scaler: TextScaler.noScaling,
      ),
    );

    expect(
      find.byType(CustomPaint).last,
      paints..something((method, arguments) {
        if (method != #drawLine) return false;
        final paint = arguments[2] as Paint;
        return paint.color == WavePalette.text &&
            (arguments[0] as Offset).dx == 183;
      }),
    );
  });

  testWidgets('names both ends of an exercise shown alone', (tester) async {
    await _pump(
      tester,
      WavePainter(
        scene: _scene(picked: 'a'),
        tones: WaveTones.light,
        now: 1,
        details: 1,
        dates: const [],
        ends: (first: '50 kg', last: '70 kg'),
        solo: true,
        scaler: TextScaler.noScaling,
      ),
    );

    expect(tester.takeException(), isNull);
    expect(
      find.byType(CustomPaint).last,
      paints
        ..paragraph()
        ..paragraph(),
    );
  });

  test('the latest estimate stands above a line that falls', () {
    WaveLine line(List<Offset> points) =>
        WaveLine(points, const [], color: WavePalette.text, ranked: true);

    // The top at 200 is left of the text, the one at 300 is below it.
    expect(
      WavePainter.lastBaseline(
        line(const [
          Offset(200, 120),
          Offset(300, 150),
          Offset(320, 210),
          Offset(338, 190),
        ]),
      ),
      134,
    );
    expect(
      WavePainter.lastBaseline(
        line(const [Offset(200, 120), Offset(338, 190)]),
      ),
      174,
    );
  });

  test('draws the line of Overall last, also back in time', () {
    final list = [strength('a', percent: 40), strength('b')];
    final scene = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.dark,
      overallOnly: true,
    ).scene;
    for (final now in [1.0, 0.5]) {
      final canvas = _ColorCanvas();
      WavePainter(
        scene: scene,
        tones: WaveTones.dark,
        now: now,
        details: 0,
        dates: const [],
        scaler: TextScaler.noScaling,
      ).paint(canvas, const Size(366, 400));
      final orange = WavePalette.ranked.first.toARGB32();
      expect(canvas.colors, contains(orange), reason: '$now');
      // Only the white line of the day is drawn over it.
      expect(
        canvas.colors.last,
        now == 1 ? orange : WavePalette.text.toARGB32(),
      );
    }
  });

  test('draws a faint line as two paths while dragged', () {
    final list = [
      for (var i = 0; i < 9; i++) strength('e$i', percent: i * 5.0),
    ];
    final scene = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
    ).scene;
    final faint = scene.lines.values.where((l) => !l.ranked && l.alpha >= 0.02);
    final canvas = TestRecordingCanvas();

    WavePainter(
      scene: scene,
      tones: WaveTones.light,
      now: 0.5,
      details: 0,
      dates: const [],
      scaler: TextScaler.noScaling,
    ).paint(canvas, const Size(366, 400));

    final strokes = canvas.invocations.where(
      (call) =>
          call.invocation.memberName == #drawPath &&
          (call.invocation.positionalArguments[1] as Paint).style ==
              PaintingStyle.stroke,
    );
    expect(faint, isNotEmpty);
    expect(strokes, hasLength(2 * faint.length));
  });

  test('dots the time without the exercise', () {
    final list = [
      strength('a', percent: 40, ago: const [420, 413, 406, 399, 14, 7, 0]),
    ];
    final line = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
      picked: 'a',
    ).scene;
    final canvas = TestRecordingCanvas();

    WavePainter(
      scene: line,
      tones: WaveTones.light,
      now: 1,
      details: 0,
      dates: const [],
      solo: true,
      scaler: TextScaler.noScaling,
    ).paint(canvas, const Size(366, 400));

    int count(Symbol method) => canvas.invocations
        .where((call) => call.invocation.memberName == method)
        .length;
    final rests = line.lines.values.single.rests;
    expect(rests, hasLength(greaterThan(60)));
    expect(count(#drawCircle), rests.where((step) => step.isOdd).length);
    expect(count(#drawLine), waveSteps - rests.length - 1);
  });

  test('draws the edge of a wave as strong as it is', () {
    final page = _scene();
    final card = WaveScene(
      lines: {
        for (final MapEntry(:key, value: line) in page.lines.entries)
          key: WaveLine(
            line.points,
            line.widths,
            color: line.color,
            ranked: true,
            edge: 0,
          ),
      },
      hill: page.hill,
      hillAlpha: 0,
    );

    Set<double> edges(double at, WaveTones tones) {
      final canvas = _EdgeCanvas(tones.ground);
      WavePainter(
        scene: WaveScene.lerp(card, page, at),
        tones: tones,
        now: 1,
        details: 0,
        dates: const [],
        scaler: TextScaler.noScaling,
      ).paint(canvas, const Size(366, 400));
      return canvas.edges;
    }

    // The edge has the colour of the card in each appearance.
    for (final tones in [WaveTones.light, WaveTones.dark]) {
      expect(edges(0, tones), isEmpty);
      expect(edges(0.5, tones).single, closeTo(0.5, 0.01));
      expect(edges(1, tones), {1.0});
    }
  });

  test('draws no line and no hill across a break of several', () {
    final list = [
      for (var i = 0; i < 7; i++)
        strength(
          'e$i',
          percent: i * 5,
          ago: const [420, 413, 406, 399, 14, 7, 0],
        ),
    ];
    final scene = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
    ).scene;
    final canvas = TestRecordingCanvas();

    WavePainter(
      scene: scene,
      tones: WaveTones.light,
      now: 1,
      details: 0,
      dates: const [],
      scaler: TextScaler.noScaling,
    ).paint(canvas, const Size(366, 400));

    final rests = scene.hillRests;
    expect(rests, hasLength(greaterThan(60)));
    final middle = rests.elementAt(rests.length ~/ 2);
    final x = middle / waveSteps * 366;
    for (final call in canvas.invocations) {
      final args = call.invocation.positionalArguments;
      switch (call.invocation.memberName) {
        case #drawLine:
          final (from, to) = (args[0] as Offset, args[1] as Offset);
          expect(from.dx < x && to.dx > x, isFalse, reason: 'a line');
        case #drawPath:
          final path = args[0] as Path;
          final paint = args[1] as Paint;
          if (paint.style == PaintingStyle.fill) {
            expect(path.contains(Offset(x, WaveLayout.bottom - 1)), isFalse);
          } else {
            for (final part in path.computeMetrics()) {
              final ends = part.extractPath(0, part.length).getBounds();
              expect(ends.left < x && ends.right > x, isFalse);
            }
          }
      }
    }
    // Faint lines are dotted as well.
    expect(
      canvas.invocations.where(
        (call) => call.invocation.memberName == #drawPoints,
      ),
      isNotEmpty,
    );
  });

  test('keeps a single workout of today whole at the edge', () {
    final list = [
      strength('a', percent: 40, ago: const [420, 413, 406, 399, 0]),
    ];
    final scene = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
    ).scene;
    final canvas = TestRecordingCanvas();

    WavePainter(
      scene: scene,
      tones: WaveTones.light,
      now: 1,
      details: 0,
      dates: const [],
      scaler: TextScaler.noScaling,
    ).paint(canvas, const Size(366, 400));

    final right = [
      for (final call in canvas.invocations)
        if (call.invocation.memberName == #drawCircle)
          (call.invocation.positionalArguments[0] as Offset).dx +
              (call.invocation.positionalArguments[1] as double),
    ].reduce(max);
    expect(right, lessThanOrEqualTo(366));
  });

  for (final (name, ago, dots) in [
    ('goes on in dots across a break', const [300, 290, 40, 2], true),
    ('stops at a break up to today', const [300, 290, 280], false),
  ]) {
    testWidgets('$name, on a folded hill', (tester) async {
      final list = [strength('a', percent: 40, ago: ago)];
      final scene = WaveModel(
        all: list,
        span: WaveSpan(
          list,
          Timeframe.all,
          today,
          trained: [for (final p in list.single.points) p.date],
        ),
        tones: WaveTones.light,
      ).scene;
      final canvas = _FoldCanvas();
      WavePainter(
        scene: scene,
        tones: WaveTones.light,
        now: 1,
        details: 1,
        dates: const [(x: 18, text: 'Today', align: 0)],
        scaler: const TextScaler.linear(2),
      ).paint(canvas, const Size(366, 266));

      expect(canvas.paths, contains(WavePalette.foldShade.toARGB32()));
      expect(canvas.circles.contains(WaveTones.light.ground.toARGB32()), dots);
    });
  }
}
