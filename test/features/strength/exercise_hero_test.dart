import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/exercise_hero.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

Future<void> _pump(
  WidgetTester tester, {
  required List<ExerciseSession> sessions,
  double? gainKg,
  double? bestKg,
  int? selected,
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
    unit: WeightUnit.kg,
    today: today,
    selected: selected,
    onSelected: (_) {},
  ),
);

const _sets = [SetEntry.strength(reps: 8, kg: 60)];

void main() {
  final two = [
    session(_sets, ago: 40, inFrame: false, oneRepMaxKg: 80),
    session(_sets, oneRepMaxKg: 76),
  ];

  testWidgets('shows the latest estimate and a loss', (tester) async {
    await _pump(tester, sessions: two, gainKg: -4, bestKg: 60);

    expect(find.text('76 kg'), findsOneWidget);
    expect(find.text('−4 kg'), findsOneWidget);
    expect(find.text('in 4 weeks'), findsOneWidget);
    expect(find.text('60 kg × 8'), findsOneWidget);
    expect(find.text('12 Nov'), findsOneWidget);
    expect(find.text('20 Dec'), findsOneWidget);
    final bars = tester.widget<ZBars>(find.byType(ZBars));
    expect(bars.highlighted, {1});
    expect(bars.describe(0), 'Thu 12 Nov, 80 kg');
  });

  testWidgets('years of workouts stay readable bars', (tester) async {
    final many = [
      for (var i = 0; i < 150; i++)
        session(_sets, ago: 150 - i, inFrame: i > 140, oneRepMaxKg: 40.0 + i),
    ];
    await _pump(tester, sessions: many, bestKg: 60, selected: 35);

    expect(tester.widget<ZBars>(find.byType(ZBars)).values, hasLength(36));
    // The last bar is the newest workout.
    expect(find.text('189 kg'), findsOneWidget);
    // The left date is the first workout, not the best of the first group.
    expect(find.text('25 Jul'), findsOneWidget);
    // A bar is marked when the workout it shows is in the timeframe.
    final bars = tester.widget<ZBars>(find.byType(ZBars));
    expect(bars.highlighted, {for (var i = 27; i < 36; i++) i});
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

  testWidgets('shows the chosen day', (tester) async {
    await _pump(tester, sessions: two, gainKg: 0.2, bestKg: 60, selected: 0);

    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('Thu 12 Nov'), findsOneWidget);
    expect(find.text('Same'), findsOneWidget);
  });

  testWidgets('has one bar and no gain after one workout', (tester) async {
    await _pump(tester, sessions: [two.last], bestKg: 60);

    expect(tester.widget<ZBars>(find.byType(ZBars)).values, [76]);
    expect(find.text('20 Dec'), findsOneWidget);
    expect(find.text('in 4 weeks'), findsNothing);
  });

  testWidgets('shows most reps without weight', (tester) async {
    await _pump(
      tester,
      sessions: [
        session(const [SetEntry.strength(reps: 12, kg: 0)]),
      ],
    );

    expect(find.text('Most reps'), findsOneWidget);
    expect(find.text('12 reps'), findsNWidgets(2));
    expect(find.textContaining('one-rep'), findsNothing);
  });

  testWidgets('says when the timeframe has no workout', (tester) async {
    await _pump(
      tester,
      sessions: [session(_sets, ago: 60, inFrame: false, oneRepMaxKg: 76)],
      bestKg: 60,
    );

    expect(find.text('Not trained lately'), findsOneWidget);
  });

  testWidgets('has no chart without a workout', (tester) async {
    await _pump(tester, sessions: const []);

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.byType(ZBars), findsNothing);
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
      ),
    );

    expect(find.text('since November'), findsOneWidget);
  });
}
