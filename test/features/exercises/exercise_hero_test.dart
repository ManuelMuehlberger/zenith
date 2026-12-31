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
import 'package:zenith/features/exercises/exercise_chart_layout.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/navigation.dart';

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

  testWidgets('the open timeframe never covers the number', (tester) async {
    for (final (width, scale) in [(320.0, 1.0), (390.0, 1.0), (320.0, 2.0)]) {
      await pumpZ(
        tester,
        ExerciseHero(
          report: ExerciseReport(exercise: exercise('a'), sessions: two),
          frame: Timeframe.all,
          unit: WeightUnit.kg,
          today: today,
          selected: null,
          onSelected: (_) {},
          onFrame: (_) {},
        ),
        size: Size(width, 844),
        textScale: scale,
      );
      final button = tester.getRect(find.byType(ZTimeframeButton));
      final number = tester.getRect(find.byType(FittedBox));
      final card = tester.getRect(find.byType(ExerciseHero));

      expect(number.right, lessThanOrEqualTo(button.left));
      expect(button.size, const Size(48, 48));
      expect((card.right - button.right, button.top - card.top), (14, 14));

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      final open = tester.getRect(find.byType(OverflowBox));
      expect(open.topRight, button.topRight);
      expect(number.right, lessThanOrEqualTo(open.left));
      expect(tester.takeException(), isNull);
      await tester.tapAt(Offset(width / 2, 800));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('shows the latest estimate and a loss', (tester) async {
    await _pump(tester, sessions: two, gainKg: -4, bestKg: 60);

    expect(find.text('76 kg max'), findsOneWidget);
    expect(find.text('−4 kg in 4 weeks'), findsOneWidget);
    expect(find.text('4w'), findsOneWidget);
    // Below the number stands nothing, and a screen reader hears it in full.
    expect(find.textContaining('one-rep'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('^76 kg, Estimated one-rep max')),
      findsOneWidget,
    );
    expect(find.text('Heaviest set, Sun 20 Dec'), findsOneWidget);
    expect(find.text('60 kg × 8'), findsOneWidget);
    // Only the workouts of the timeframe.
    final chart = _chart(tester);
    expect(chart.points.map((p) => p.line), [76]);
    expect(chart.points.map((p) => p.step), [60]);
    expect(chart.shown, 0);
    expect(chart.describe(0), 'Sun 20 Dec, 76 kg, heaviest set 60 kg × 8');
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

    expect(find.text('+2 kg in 4 weeks'), findsOneWidget);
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
    expect(find.text('Same in 4 weeks'), findsOneWidget);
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
      // The break of five months lies before the latest workout.
      final long = frame == Timeframe.all || frame == Timeframe.months6;
      expect(
        _folds(tester),
        long ? contains('5 months off') : isEmpty,
        reason: frame.label,
      );
    }
  });

  testWidgets('a picked day names its date', (tester) async {
    final both = [
      session(_sets, ago: 20, oneRepMaxKg: 80),
      session(_sets, oneRepMaxKg: 76),
    ];
    await _pump(tester, sessions: both, selected: 0);

    expect(find.text('80 kg max'), findsOneWidget);
    expect(find.text('2 Dec'), findsOneWidget);
    expect(find.text('Heaviest set, Wed 2 Dec'), findsOneWidget);
    expect(find.textContaining('since'), findsNothing);
    expect(_chart(tester).shown, 0);
  });

  testWidgets('after a long break it says when the last workout was', (
    tester,
  ) async {
    await _pump(
      tester,
      sessions: [
        for (final ago in [174, 167, 160])
          session(_sets, ago: ago, inFrame: false, oneRepMaxKg: 76),
      ],
    );

    expect(find.text('Last on 15 Jul'), findsOneWidget);
    // Nothing in 4 weeks, so the card shows 6 months and keeps the app's.
    expect(find.text('6m'), findsOneWidget);
    expect(_chart(tester).points, hasLength(3));
    expect(_folds(tester), ['5 months off']);
  });

  testWidgets('has no step, no line and a date after one workout', (
    tester,
  ) async {
    await _pump(tester, sessions: [two.last], bestKg: 60);

    expect(_chart(tester).points, hasLength(1));
    expect(find.text('20 Dec'), findsOneWidget);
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

  testWidgets('offers only the timeframes with a workout', (tester) async {
    final semantics = tester.ensureSemantics();
    final chosen = <Timeframe>[];
    await pumpZ(
      tester,
      ExerciseHero(
        report: ExerciseReport(
          exercise: exercise('a'),
          sessions: [session(_sets, ago: 60, inFrame: false, oneRepMaxKg: 76)],
        ),
        frame: Timeframe.weeks4,
        unit: WeightUnit.kg,
        today: today,
        selected: null,
        onSelected: (_) {},
        onFrame: chosen.add,
      ),
    );
    await tester.tap(find.text('6m'));
    await tester.pumpAndSettle();

    for (final label in ['7 days', '4 weeks']) {
      expect(
        tester.getSemantics(find.bySemanticsLabel('$label, nothing trained')),
        isSemantics(isEnabled: false, hasEnabledState: true),
      );
    }
    await tester.tap(find.text('7d'));
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(chosen, [Timeframe.all]);
    semantics.dispose();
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
        report: ExerciseReport(exercise: exercise('a'), sessions: two),
        frame: Timeframe.all,
        unit: WeightUnit.kg,
        today: today,
        selected: null,
        onSelected: (_) {},
        onFrame: (_) {},
      ),
    );

    expect(find.text('−4 kg since November'), findsOneWidget);
    expect(_chart(tester).points, hasLength(2));
  });

  testWidgets('switches between weight and reps with the body weight', (
    tester,
  ) async {
    bool? byWeight;
    await pumpZ(
      tester,
      StatefulBuilder(
        builder: (context, set) => ExerciseHero(
          report: ExerciseReport(
            exercise: exercise('pull-up'),
            sessions: [
              session(
                const [SetEntry.strength(reps: 8, kg: 10)],
                ago: 20,
                oneRepMaxKg: 88.4 * (1 + 8 / 30),
                bodyKg: 78.4,
              ),
              session(
                const [SetEntry.strength(reps: 8, kg: 15)],
                oneRepMaxKg: 93.4 * (1 + 8 / 30),
                bodyKg: 78.4,
              ),
            ],
            withBody: true,
          ),
          frame: Timeframe.weeks4,
          unit: WeightUnit.kg,
          today: today,
          selected: null,
          onSelected: (_) {},
          onFrame: (_) {},
          byWeight: byWeight,
          onByWeight: (chosen) => set(() => byWeight = chosen),
        ),
      ),
    );

    expect(find.text('+40 kg max'), findsOneWidget);
    expect(find.text('Last 4 weeks, on top of your 78 kg'), findsOneWidget);
    expect(find.text('+6 kg in 4 weeks'), findsOneWidget);
    var points = _chart(tester).points;
    expect(points.map((p) => p.step), [10, 15]);
    expect(points.last.line, closeTo(39.91, 0.01));
    expect(points.first.gapFrom, isNull);

    await tester.tap(find.byType(ZTimeframeButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reps'));
    await tester.pumpAndSettle();

    expect(find.text('15 reps max'), findsOneWidget);
    expect(
      find.text('Last 4 weeks, without weight, worked out'),
      findsOneWidget,
    );
    expect(find.text('+2 reps in 4 weeks'), findsOneWidget);
    // The heaviest set stays.
    expect(find.text('+15 kg × 8'), findsNothing);
    expect(find.text('15 kg × 8'), findsOneWidget);
    points = _chart(tester).points;
    expect(points.map((p) => p.step), [8, 8]);
    expect(points.last.line, closeTo(15.27, 0.01));
    expect(
      _chart(tester).describe(1),
      'Sun 20 Dec, 15 reps, heaviest set 15 kg × 8',
    );
    // Closed again. The unit brings the weight back.
    expect(find.text('kg'), findsNothing);
    await tester.tap(find.byType(ZTimeframeButton));
    await tester.pumpAndSettle();
    await expectAccessibleTargets(tester);
    await tester.tap(find.text('kg'));
    await tester.pumpAndSettle();
    expect(find.text('+40 kg max'), findsOneWidget);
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
            session(added, ago: 20, oneRepMaxKg: 13),
            session(const [SetEntry.strength(reps: 12, kg: 0)], ago: 10),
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
      today.subtract(const Duration(days: 10)),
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
