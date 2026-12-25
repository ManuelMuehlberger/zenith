import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/features/mood/mood_art.dart';
import 'package:zenith/features/mood/mood_layout.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/mood_mouths.dart';

import '../../helpers/mood_history.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  test('each mouth sets off a little later', () {
    final from = wovenMouths([1, 2, 3, 4], 100);
    final to = wovenMouths([1, 2, 3, 4], 366);

    final half = movedMouths(from, to, 0.5);
    double done(int i) => (half[i].x - from[i].x) / (to[i].x - from[i].x);
    expect(done(0), greaterThan(done(3)));
    expect(movedMouths(from, to, 1), same(to));
    expect(movedMouths(const [], to, 0.3), same(to));
  });

  testWidgets('draws the line and the mouths, with dates below', (
    tester,
  ) async {
    for (final days in [6, 150, 720, 1800]) {
      final all = moodList(longMoods(days));
      final span = moodSpan(
        Timeframe.all,
        all,
        first: all.first.at,
        today: moodToday,
      );
      final layout = floatLayout(span, all, 366);
      await pumpZ(
        tester,
        CustomPaint(
          key: const Key('art'),
          size: const Size(366, moodArtHeight),
          painter: MoodArtPainter(
            mouths: layout.mouths,
            layout: layout,
            span: span,
            under: 1,
            scaler: TextScaler.noScaling,
            ink: const Color(0xFF141515),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('art')),
        paints
          ..path(color: MoodPalette.line, strokeWidth: 5)
          ..paragraph()
          ..paragraph(),
      );
    }
  });

  test('stops the line at a long time without a mood', () {
    final all = moodList([
      for (var ago = 700; ago >= 400; ago -= 7) (ago, 3),
      for (var ago = 200; ago >= 0; ago -= 7) (ago, 3),
    ]);
    final span = moodSpan(
      Timeframe.all,
      all,
      first: all.first.at,
      today: moodToday,
    );
    final layout = floatLayout(span, all, 366);
    final canvas = TestRecordingCanvas();

    MoodArtPainter(
      mouths: const [],
      layout: layout,
      span: span,
      under: 1,
      scaler: TextScaler.noScaling,
      ink: const Color(0xFF141515),
    ).paint(canvas, const Size(366, moodArtHeight));

    final line =
        canvas.invocations
                .firstWhere((call) => call.invocation.memberName == #drawPath)
                .invocation
                .positionalArguments
                .first
            as Path;
    expect(line.computeMetrics(), hasLength(2));
  });
}
