import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/exercises/exercise_sessions.dart';
import 'package:zenith/ui/lift_row.dart';

import '../../helpers/redesign_checks.dart';
import '../strength/strength_harness.dart';

void main() {
  const sets = [
    SetEntry.strength(reps: 8, kg: 60),
    SetEntry.strength(reps: 8, kg: 60),
  ];

  /// The workouts of [count] weeks, the latest yesterday.
  Widget weeks(int count) {
    var open = false;
    return SingleChildScrollView(
      child: StatefulBuilder(
        builder: (context, setState) => ExerciseSessions(
          sessions: [
            for (var week = count - 1; week >= 0; week--)
              session(sets, ago: 1 + 7 * week),
          ],
          unit: WeightUnit.kg,
          today: today,
          open: open,
          onToggle: () => setState(() => open = !open),
        ),
      ),
    );
  }

  List<LiftRow> rows(WidgetTester tester) =>
      tester.widgetList<LiftRow>(find.byType(LiftRow)).toList();

  testWidgets('shows the three latest and unfolds all, newest first', (
    tester,
  ) async {
    await pumpZ(tester, weeks(10), stores: sampleStores());

    expect(rows(tester), hasLength(3));
    expect(rows(tester).first.name, 'Yesterday');
    expect(rows(tester).map((row) => row.line), [false, true, true]);
    expect(find.text('2 × 8'), findsNWidgets(3));
    await expectAccessibleTargets(tester);

    await tester.tap(find.text('All 10 workouts'));
    await tester.pumpAndSettle();
    expect(rows(tester), hasLength(10));
    expect(rows(tester).last.name, dayText(DateTime(2026, 10, 19), today));

    await tester.ensureVisible(find.text('Fewer'));
    await tester.tap(find.text('Fewer'));
    await tester.pumpAndSettle();
    expect(rows(tester), hasLength(3));

    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();
    expect(find.byType(PastWorkoutPage), findsOneWidget);
  });

  testWidgets('has nothing to unfold for up to four', (tester) async {
    await pumpZ(tester, weeks(4), stores: sampleStores());

    expect(rows(tester), hasLength(4));
    expect(find.textContaining('All '), findsNothing);
  });

  testWidgets('without weight the times stand at the right', (tester) async {
    double? right;
    for (final (set, text) in const [
      (SetEntry.strength(reps: 8, kg: 60), '8 reps'),
      (SetEntry.cardio(seconds: 600, level: 5), '10:00, level 5'),
    ]) {
      await pumpZ(
        tester,
        ExerciseSessions(
          sessions: [
            session([set]),
          ],
          unit: WeightUnit.kg,
          today: today,
          open: false,
          onToggle: () {},
        ),
        stores: sampleStores(),
      );
      final now = tester.getRect(find.text(text)).right;
      if (right != null) expect(now, greaterThan(right + 60));
      right = now;
    }
  });

  testWidgets('writes added weight with its plus', (tester) async {
    await pumpZ(
      tester,
      ExerciseSessions(
        sessions: [
          session(const [SetEntry.strength(reps: 8, kg: 10)]),
        ],
        unit: WeightUnit.kg,
        today: today,
        open: false,
        onToggle: () {},
        equipment: Equipment.bodyweight,
      ),
      stores: sampleStores(),
    );

    expect(find.text('+10 kg'), findsOneWidget);
  });
}
