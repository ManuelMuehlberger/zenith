import '../../helpers/dark.dart';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/card_route.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/strength_controller.dart';
import 'package:zenith/features/strength/wave_painter.dart';
import 'package:zenith/features/strength/waves_card.dart';
import 'package:zenith/features/strength/waves_flight.dart';
import 'package:zenith/features/strength/waves_graph.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/card_flight.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

Widget _card(List<ExerciseStrength> exercises, StrengthController controller) =>
    WavesCard(
      exercises: exercises,
      frame: Timeframe.all,
      today: today,
      unit: WeightUnit.kg,
      shape: FigureShape.female,
      controller: controller,
    );

Future<void> _pump(
  WidgetTester tester,
  List<ExerciseStrength> exercises,
  StrengthController controller,
) => pumpZ(
  tester,
  SingleChildScrollView(
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _card(exercises, controller),
    ),
  ),
  size: const Size(366, 900),
);

void main() {
  testWidgets('is 560 high in every view', (tester) async {
    final controller = StrengthController();
    final exercises = [strength('a', percent: 40), strength('b')];
    await _pump(tester, exercises, controller);
    double height() => tester.getSize(find.byType(WavesCard)).height;

    expect(height(), 560);
    controller.toggleExercise('a');
    await tester.pumpAndSettle();
    expect(height(), 560);
    controller.toggleFigure();
    await tester.pumpAndSettle();
    expect(height(), 560);
  });

  testWidgets('hides the chips of a single muscle', (tester) async {
    await _pump(tester, [strength('a')], StrengthController());

    expect(find.text('All'), findsNothing);
    expect(find.byType(WavesGraph), findsOneWidget);
  });

  testWidgets('is only words without any weight', (tester) async {
    await _pump(tester, const [], StrengthController());

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.byType(WavesGraph), findsNothing);
  });

  testWidgets('flies in with the words of the card on Insights', (
    tester,
  ) async {
    final controller = StrengthController();
    await pumpZ(
      tester,
      const CardFace(
        tag: 'strength',
        words: Text('leaving'),
        child: SizedBox(height: 300, child: Text('card')),
      ),
      size: const Size(366, 900),
    );
    unawaited(
      Navigator.of(tester.element(find.text('card'))).push(
        CardRoute<void>(
          builder: (_) => SingleChildScrollView(
            child: _card([
              strength('a', percent: 40),
              strength('b'),
            ], controller),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(WavesFlight), findsOneWidget);
    expect(find.text('leaving'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(WavesFlight), findsNothing);
    expect(find.text('leaving'), findsNothing);
    expect(find.byType(WavesGraph), findsOneWidget);
  });

  testWidgets('card and waves change with the appearance', (tester) async {
    final controller = StrengthController();
    final exercises = [strength('a', percent: 40), strength('b')];
    for (final (brightness, tones) in [
      (Brightness.light, WaveTones.light),
      (Brightness.dark, WaveTones.dark),
    ]) {
      await pumpZ(
        tester,
        inDark(
          SingleChildScrollView(child: _card(exercises, controller)),
          dark: brightness == Brightness.dark,
        ),
        size: const Size(366, 900),
      );
      await tester.pumpAndSettle();

      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<WavePainter>()
          .single;
      expect(painter.tones, tones);
      expect(groundsOf(tester, find.byType(WavesGraph)), [tones.ground]);
    }
  });

  testWidgets('says a break, also with large text', (tester) async {
    final exercises = [
      strength('a', ago: const [300, 290, 40, 2]),
    ];
    for (final scale in [1.0, 2.0]) {
      await pumpZ(
        tester,
        SingleChildScrollView(
          child: WavesCard(
            exercises: exercises,
            trained: [for (final p in exercises.single.points) p.date],
            frame: Timeframe.all,
            today: today,
            unit: WeightUnit.kg,
            shape: FigureShape.female,
            controller: StrengthController(),
          ),
        ),
        size: const Size(360, 900),
        textScale: scale,
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('8 months off')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
