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
  final edges = <double>{};

  @override
  void drawLine(Offset from, Offset to, Paint paint) {
    final color = paint.color;
    if (color.toARGB32() | 0xFF000000 == WavePalette.ground.toARGB32()) {
      edges.add(color.a);
    }
  }
}

void main() {
  testWidgets('draws a white line at a day in the past', (tester) async {
    await _pump(
      tester,
      WavePainter(
        scene: _scene(),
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

  test('draws a faint line as two paths while dragged', () {
    final list = [
      for (var i = 0; i < 9; i++) strength('e$i', percent: i * 5.0),
    ];
    final scene = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
    ).scene;
    final faint = scene.lines.values.where((l) => !l.ranked && l.alpha >= 0.02);
    final canvas = TestRecordingCanvas();

    WavePainter(
      scene: scene,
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
      picked: 'a',
    ).scene;
    final canvas = TestRecordingCanvas();

    WavePainter(
      scene: line,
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

    Set<double> edges(double at) {
      final canvas = _EdgeCanvas();
      WavePainter(
        scene: WaveScene.lerp(card, page, at),
        now: 1,
        details: 0,
        dates: const [],
        scaler: TextScaler.noScaling,
      ).paint(canvas, const Size(366, 400));
      return canvas.edges;
    }

    expect(edges(0), isEmpty);
    expect(edges(0.5).single, closeTo(0.5, 0.01));
    expect(edges(1), {1.0});
  });
}
