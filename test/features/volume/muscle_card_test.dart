import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/volume/muscle_card.dart';
import 'package:zenith/features/volume/muscle_row.dart';
import 'package:zenith/features/volume/muscle_strip.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/charts.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/features/volume/volume_controller.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'volume_harness.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 900),
  double textScale = 1,
  Timeframe frame = Timeframe.days7,
  int first = 0,
}) => pumpZ(
  tester,
  SingleChildScrollView(
    child: MuscleCard(
      reps: sampleStores().insights.volume(frame),
      frame: frame,
      first: first,
      shape: FigureShape.male,
      controller: VolumeController(),
    ),
  ),
  size: size,
  textScale: textScale,
);

void main() {
  testWidgets('lists all muscles beside a figure that says the same', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.byType(MuscleRow), findsNWidgets(11));
    final figure = tester.widget<BodyFigure>(find.byType(BodyFigure));
    expect(figure.shape, FigureShape.male);
    expect(figure.semanticLabel, startsWith('Chest 62 reps, Back 107 reps, '));
    // The split muscles are coloured by their parts.
    expect(figure.tones[Muscle.shoulders], MuscleTone.none);
    expect(figure.partTones[MusclePart.frontShoulders], MuscleTone.medium);
    expect(tester.getSize(find.byType(BodyFigure)).width, 171);
    expect(find.text('last 7 days'), findsOneWidget);
    expect(find.text('your usual'), findsOneWidget);
    // All rows share the scale of the largest amount.
    expect(
      tester.widgetList<MuscleRow>(find.byType(MuscleRow)).map((r) => r.max),
      everyElement(136),
    );
  });

  testWidgets('puts the figure above the rows with large text', (tester) async {
    await _pump(tester, size: const Size(360, 780), textScale: 2);

    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.byType(BodyFigure)).dy,
      lessThan(tester.getTopLeft(find.text('Chest')).dy),
    );
  });

  testWidgets('makes the figure smaller on a narrow phone', (tester) async {
    await _pump(tester, size: const Size(320, 900));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(BodyFigure)).width, lessThan(171));
  });

  testWidgets('shows how each muscle went over six months', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, frame: Timeframe.months6, first: 8);

    expect(find.byType(MuscleStrip), findsNWidgets(11));
    expect(find.byType(UsualGauge), findsNothing);
    expect(find.text('your usual'), findsNothing);
    expect(find.text('0 to 169 reps'), findsOneWidget);
    expect(
      tester.widget<MuscleStrip>(find.byType(MuscleStrip).first).values,
      hasLength(18),
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Chest, 44 reps, trained in .* weeks$')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('keeps the gauges for four weeks', (tester) async {
    await _pump(tester, frame: Timeframe.weeks4);

    expect(find.byType(MuscleStrip), findsNothing);
    expect(find.byType(UsualGauge), findsNWidgets(11));
    expect(find.text('4 week average'), findsOneWidget);
    expect(find.text('your usual'), findsOneWidget);
  });

  testWidgets('a button says how volume is counted', (tester) async {
    await _pump(tester, size: const Size(360, 780), textScale: 2);
    final button = find.bySemanticsLabel('How volume is counted');
    expect(find.byType(ZInfoButton), findsOneWidget);
    expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Every rep of every set counts.'), findsOneWidget);
    expect(find.textContaining('average of the four weeks'), findsOneWidget);
    expect(find.textContaining('reps times weight'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a field for each month with All', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, frame: Timeframe.all);

    final strip = tester.widget<MuscleStrip>(find.byType(MuscleStrip).first);
    expect(strip.values, hasLength(5));
    expect(strip.unit, 'month');
    expect(
      find.bySemanticsLabel(RegExp(r'^Chest, .* trained in 5 of 5 months$')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('its legends have the dark colours of the rows', (tester) async {
    for (final (frame, colors) in [
      (Timeframe.days7, [ChartTones.dark.usual]),
      (Timeframe.months6, FigureTones.inDark.heat),
    ]) {
      await pumpZ(
        tester,
        inDark(
          SingleChildScrollView(
            child: MuscleCard(
              reps: sampleStores().insights.volume(frame),
              frame: frame,
              shape: FigureShape.male,
              controller: VolumeController(),
            ),
          ),
        ),
        size: const Size(390, 900),
      );

      final swatches = tester
          .widgetList<Container>(find.byType(Container))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.color);
      expect(swatches, containsAll(colors), reason: '$frame');
      expectTextsRead(tester, find.byType(MuscleCard));
    }
  });

  testWidgets('the chosen split muscle opens into its parts', (tester) async {
    final controller = VolumeController();
    final stores = sampleStores();
    await pumpZ(
      tester,
      SingleChildScrollView(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => MuscleCard(
            reps: stores.insights.volume(Timeframe.days7),
            frame: Timeframe.days7,
            shape: FigureShape.male,
            controller: controller,
          ),
        ),
      ),
    );
    BodyFigure figure() => tester.widget<BodyFigure>(find.byType(BodyFigure));
    double figureTop() =>
        tester.getTopLeft(find.byType(BodyFigure)).dy -
        tester.getTopLeft(find.byType(MuscleCard)).dy;
    final top = figureTop();
    // Coloured by part with nothing chosen.
    expect(figure().partTones, hasLength(MusclePart.values.length));
    expect(figure().partTones[MusclePart.obliques], MuscleTone.none);
    expect(find.byType(PartRow), findsNothing);

    controller.chooseRow(Muscle.back);
    await tester.pumpAndSettle();
    expect(find.byType(PartRow), findsNWidgets(4));
    // The figure stays where it is.
    expect(figureTop(), top);

    await tester.tap(find.text('Lats'));
    await tester.pumpAndSettle();
    expect(figure().selectedPart, MusclePart.lats);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the parts fit large text, and reduced motion has them at once', (
    tester,
  ) async {
    final controller = VolumeController();
    final stores = sampleStores();
    await pumpZ(
      tester,
      SingleChildScrollView(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => MuscleCard(
            reps: stores.insights.volume(Timeframe.months6),
            frame: Timeframe.months6,
            first: 8,
            shape: FigureShape.female,
            controller: controller,
          ),
        ),
      ),
      textScale: 2,
      calm: true,
    );

    controller.chooseRow(Muscle.shoulders);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(PartRow), findsNWidgets(3));
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(MuscleStrip), findsNWidgets(14));
  });

  testWidgets('own exercises get a row, and colour their muscle alone', (
    tester,
  ) async {
    const none = VolumeAmount(value: 0, verdict: UsualVerdict.noComparison);
    const some = VolumeAmount(value: 20, verdict: UsualVerdict.noComparison);
    await pumpZ(
      tester,
      SingleChildScrollView(
        child: MuscleCard(
          reps: VolumeReport(
            unit: VolumeUnit.reps,
            total: some,
            byMuscle: {
              for (final muscle in Muscle.values)
                muscle: muscle == Muscle.back ? some : none,
            },
            byPart: {for (final part in MusclePart.values) part: none},
            ownByMuscle: const {Muscle.back: some},
            blocks: const [],
            exercises: const [],
          ),
          frame: Timeframe.days7,
          shape: FigureShape.male,
          controller: VolumeController()..chooseRow(Muscle.back),
        ),
      ),
    );

    expect(find.text('Your own exercises'), findsOneWidget);
    final figure = tester.widget<BodyFigure>(find.byType(BodyFigure));
    expect(figure.tones[Muscle.back], MuscleTone.strong);
    expect(
      figure.partTones.keys.map((part) => part.muscle),
      isNot(contains(Muscle.back)),
    );
  });
}
