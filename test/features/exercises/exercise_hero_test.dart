import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/calendar.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/exercises/exercise_hero.dart';
import 'package:zenith/features/exercises/exercise_chart.dart';
import 'package:zenith/features/exercises/span_button.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import '../strength/strength_harness.dart';

Future<void> _pump(
  WidgetTester tester, {
  required List<ExerciseSession> sessions,
  double? gainKg,
  double? bestKg,
  int? selected,
  WeightUnit unit = WeightUnit.kg,
}) => pumpZ(
  tester,
  ExerciseHero(
    report: ExerciseReport(
      exercise: exercise('a'),
      sessions: sessions,
      gainKg: gainKg,
      bestKg: bestKg,
    ),
    frame: Timeframe.weeks4,
    unit: unit,
    today: today,
    selected: selected,
    onSelected: (_) {},
    onFrame: (_) {},
  ),
);

const _sets = [SetEntry.strength(reps: 8, kg: 60)];

List<String> _folds(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
    if (paint.painter case LiftPainter(:final layout))
      for (final fold in layout.folds) fold.text,
];

ExerciseChart _chart(WidgetTester tester) =>
    tester.widget<ExerciseChart>(find.byType(ExerciseChart));

void main() {
  final two = [
    session(_sets, ago: 40, inFrame: false, oneRepMaxKg: 80),
    session(_sets, oneRepMaxKg: 76),
  ];

  testWidgets('a gain without room beside the number starts at the left', (
    tester,
  ) async {
    Future<void> pump(double width) => pumpZ(
      tester,
      ExerciseHero(
        report: ExerciseReport(
          exercise: exercise('a'),
          sessions: two,
          gainKg: 38,
          bestKg: 60,
        ),
        frame: Timeframe.all,
        unit: WeightUnit.kg,
        today: today,
        selected: null,
        onSelected: (_) {},
        onFrame: (_) {},
      ),
      size: Size(width, 844),
    );
    Rect of(String text) => tester.getRect(find.text(text));

    await pump(390);
    expect(of('+38 kg').right, of('since Nov 2026').right);
    expect(of('+38 kg').left, greaterThan(of('76 kg max').right));

    await pump(320);
    final button = tester.getRect(find.byType(SpanButton));
    expect(button.left, of('76 kg max').left);
    expect(of('since Nov 2026').left, of('+38 kg').left);
    expect(of('+38 kg').top, greaterThan(of('76 kg max').bottom));
  });

  testWidgets('shows the latest estimate and a loss', (tester) async {
    await _pump(tester, sessions: two, gainKg: -4, bestKg: 60);

    expect(find.text('76 kg max'), findsOneWidget);
    expect(find.text('−4 kg'), findsOneWidget);
    expect(find.text('in 4 weeks'), findsOneWidget);
    // Below the number stands nothing, and a screen reader hears it in full.
    expect(find.textContaining('one-rep'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('^76 kg, Estimated one-rep max')),
      findsOneWidget,
    );
    expect(find.text('Heaviest set, Sun 20 Dec'), findsOneWidget);
    expect(find.text('60 kg × 8'), findsOneWidget);
    final chart = _chart(tester);
    expect(chart.points.map((p) => p.line), [80, 76]);
    expect(chart.points.map((p) => p.step), [60, 60]);
    expect(chart.points.map((p) => p.inFrame), [false, true]);
    expect(chart.shown, 1);
    expect(chart.describe(0), 'Thu 12 Nov, 80 kg, heaviest set 60 kg × 8');
  });

  testWidgets('the gain is the difference of the written numbers', (
    tester,
  ) async {
    final sessions = [
      session(_sets, ago: 40, inFrame: false, oneRepMaxKg: 76.4),
      session(_sets, oneRepMaxKg: 77.6),
    ];

    // 76 and 78 kg are written, and 1.2 kg alone would round to 1.
    await _pump(tester, sessions: sessions, gainKg: 1.2, bestKg: 60);

    expect(find.text('+2 kg'), findsOneWidget);
  });

  testWidgets('two numbers that are written the same are no gain', (
    tester,
  ) async {
    final sessions = [
      session(_sets, ago: 40, inFrame: false, oneRepMaxKg: 100.3),
      session(_sets, oneRepMaxKg: 100.4),
    ];

    await _pump(
      tester,
      sessions: sessions,
      gainKg: 100.4 - 100.3,
      bestKg: 60,
      unit: WeightUnit.lb,
    );

    expect(find.text('221 lb max'), findsOneWidget);
    expect(find.text('Same'), findsOneWidget);
  });

  testWidgets('every timeframe folds a break by what is usual overall', (
    tester,
  ) async {
    // Squats of a real history: five months off, then one workout.
    const agos = [373, 364, 355, 346, 225, 214, 204, 201, 172, 163, 1];
    for (final frame in Timeframe.values) {
      await pumpZ(
        tester,
        ExerciseHero(
          report: ExerciseReport(
            exercise: exercise('a'),
            sessions: [
              for (final ago in agos)
                session(
                  _sets,
                  ago: ago,
                  inFrame: ago < daysBack(frame),
                  oneRepMaxKg: 76,
                ),
            ],
            bestKg: 60,
          ),
          frame: frame,
          unit: WeightUnit.kg,
          today: today,
          selected: null,
          onSelected: (_) {},
          onFrame: (_) {},
        ),
      );

      final chart = _chart(tester);
      expect(chart.breakDays, 42, reason: frame.label);
      expect(_folds(tester), contains('5 months off'), reason: frame.label);
    }
  });

  testWidgets('shows the chosen day', (tester) async {
    await _pump(tester, sessions: two, gainKg: 0.2, bestKg: 60, selected: 0);

    expect(find.text('80 kg max'), findsOneWidget);
    expect(find.text('Heaviest set, Thu 12 Nov'), findsOneWidget);
    expect(find.text('Same'), findsOneWidget);
    expect(_chart(tester).shown, 0);
  });

  testWidgets('has one step, no line and no gain after one workout', (
    tester,
  ) async {
    await _pump(tester, sessions: [two.last], bestKg: 60);

    expect(_chart(tester).points, hasLength(1));
    expect(find.text('in 4 weeks'), findsNothing);
    expect(find.textContaining('+0'), findsNothing);
  });

  testWidgets('shows most reps without weight and without a line', (
    tester,
  ) async {
    await _pump(
      tester,
      sessions: [
        session(const [SetEntry.strength(reps: 12, kg: 0)]),
      ],
    );

    expect(find.text('Most reps'), findsOneWidget);
    // The big number and the set.
    expect(find.text('12 reps'), findsNWidgets(2));
    expect(find.text('Best set, Sun 20 Dec'), findsOneWidget);
    expect(find.textContaining('max'), findsNothing);
    expect(_chart(tester).points.single.line, isNull);
    expect(_chart(tester).points.single.step, 12);
  });

  testWidgets('says when the timeframe has no workout', (tester) async {
    await _pump(
      tester,
      sessions: [session(_sets, ago: 60, inFrame: false, oneRepMaxKg: 76)],
      bestKg: 60,
    );

    expect(find.text('Not trained'), findsOneWidget);
    expect(find.text('in 4 weeks'), findsOneWidget);
  });

  testWidgets('a tap on the timeframe goes on to the next', (tester) async {
    final chosen = <Timeframe>[];
    Future<void> tapFrom(Timeframe frame, List<ExerciseSession> done) async {
      await pumpZ(
        tester,
        ExerciseHero(
          report: ExerciseReport(
            exercise: exercise('a'),
            sessions: done,
            gainKg: null,
          ),
          frame: frame,
          unit: WeightUnit.kg,
          today: today,
          selected: null,
          onSelected: (_) {},
          onFrame: chosen.add,
        ),
      );
      await tester.tap(find.byType(SpanButton));
    }

    await tapFrom(Timeframe.weeks4, two);
    // Nothing to compare: only the time is named.
    expect(find.text('4 weeks'), findsOneWidget);
    await tapFrom(Timeframe.all, two);
    expect(chosen, [Timeframe.months6, Timeframe.days7]);

    // Reps are always shown over six months or more.
    const reps = [SetEntry.strength(reps: 12, kg: 0)];
    chosen.clear();
    await tapFrom(Timeframe.days7, [session(reps, ago: 9), session(reps)]);
    expect(find.text('6 months'), findsOneWidget);
    await tapFrom(Timeframe.all, [session(reps, ago: 9), session(reps)]);
    expect(find.text('since Dec 2026'), findsOneWidget);
    expect(chosen, [Timeframe.all, Timeframe.months6]);
  });

  testWidgets('has no chart without a workout', (tester) async {
    await _pump(tester, sessions: const []);

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.byType(ExerciseChart), findsNothing);
  });

  testWidgets('All names the month of the first time', (tester) async {
    await pumpZ(
      tester,
      ExerciseHero(
        report: ExerciseReport(
          exercise: exercise('a'),
          sessions: two,
          gainKg: -4,
          bestKg: 60,
        ),
        frame: Timeframe.all,
        unit: WeightUnit.kg,
        today: today,
        selected: null,
        onSelected: (_) {},
        onFrame: (_) {},
      ),
    );

    expect(find.text('since Nov 2026'), findsOneWidget);
    // All of it lies in the timeframe, so the line is white from the start.
    expect(_chart(tester).points, hasLength(2));
  });

  testWidgets('draws what comes on top of the body weight', (tester) async {
    await pumpZ(
      tester,
      ExerciseHero(
        report: ExerciseReport(
          exercise: exercise('pull-up'),
          sessions: [
            session(
              const [SetEntry.strength(reps: 6, kg: 0)],
              ago: 20,
              oneRepMaxKg: 96,
              bodyKg: 80,
            ),
            session(
              const [SetEntry.strength(reps: 6, kg: 10)],
              oneRepMaxKg: 108,
              bodyKg: 80,
            ),
          ],
          gainKg: 12,
          bestKg: 10,
          withBody: true,
        ),
        frame: Timeframe.weeks4,
        unit: WeightUnit.kg,
        today: today,
        selected: null,
        onSelected: (_) {},
        onFrame: (_) {},
      ),
    );

    expect(find.text('108 kg max'), findsOneWidget);
    expect(find.text('with body weight'), findsOneWidget);
    expect(find.text('+12 kg'), findsOneWidget);
    final points = _chart(tester).points;
    expect(points.map((p) => (p.step, p.line)), [(0, 16), (10, 28)]);
    // A time without added weight is no gap any more.
    expect(points.first.gapFrom, isNull);
  });

  testWidgets('writes added weight with its plus', (tester) async {
    const added = [SetEntry.strength(reps: 8, kg: 10)];
    await pumpZ(
      tester,
      ExerciseHero(
        report: ExerciseReport(
          exercise: const ExerciseInfo(
            id: 'pull',
            name: 'Pull up',
            kind: ExerciseKind.strength,
            equipment: Equipment.bodyweight,
            main: Muscle.back,
          ),
          sessions: [
            session(added, ago: 40, oneRepMaxKg: 13),
            session(const [SetEntry.strength(reps: 12, kg: 0)], ago: 20),
            session(added, oneRepMaxKg: 13),
          ],
          bestKg: 10,
        ),
        frame: Timeframe.weeks4,
        unit: WeightUnit.kg,
        today: today,
        selected: null,
        onSelected: (_) {},
        onFrame: (_) {},
      ),
    );

    expect(find.text('+10 kg × 8'), findsOneWidget);
    final chart = _chart(tester);
    expect(chart.stepText(10, long: true), '+10 kg');
    expect(chart.stepText(10, long: false), '+10');
    expect(chart.describe(1), contains('heaviest set +10 kg × 8'));
    // The day without weight is left out, not drawn as zero.
    expect(chart.points.map((p) => p.step), [10, 10]);
    expect(
      chart.points.first.gapFrom,
      today.subtract(const Duration(days: 20)),
    );
    expect(chart.points.last.gapFrom, isNull);
  });

  testWidgets('keeps its dark words and swatch on orange in dark', (
    tester,
  ) async {
    await pumpZ(
      tester,
      inDark(
        ExerciseHero(
          report: ExerciseReport(
            exercise: exercise('a'),
            sessions: two,
            gainKg: 6,
            bestKg: 60,
          ),
          frame: Timeframe.weeks4,
          unit: WeightUnit.kg,
          today: today,
          selected: null,
          onSelected: (_) {},
          onFrame: (_) {},
        ),
      ),
    );

    expectTextsRead(tester, find.byType(ExerciseHero));
    final colors = tester
        .widgetList<Container>(find.byType(Container))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.color);
    expect(colors, contains(ZColors.dark.onAccent));
  });
}
