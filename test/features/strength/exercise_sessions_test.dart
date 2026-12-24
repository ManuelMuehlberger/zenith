import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/history/past_workout_page.dart';
import 'package:zenith/features/strength/exercise_sessions.dart';
import 'package:zenith/features/strength/lift_row.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

void main() {
  testWidgets('lists the eight latest, newest first, and opens one', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ExerciseSessions(
        sessions: [
          for (var ago = 64; ago > 0; ago -= 7)
            session(const [
              SetEntry.strength(reps: 8, kg: 60),
              SetEntry.strength(reps: 8, kg: 60),
            ], ago: ago),
        ],
        unit: WeightUnit.kg,
        today: today,
      ),
      stores: sampleStores(),
    );

    final rows = tester.widgetList<LiftRow>(find.byType(LiftRow)).toList();
    expect(rows, hasLength(8));
    expect(rows.first.name, 'Yesterday');
    expect((rows.first.line, rows[1].line), (false, true));
    expect(find.text('2 × 8'), findsNWidgets(8));
    expect(find.text('60 kg'), findsNWidgets(8));

    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();
    expect(find.byType(PastWorkoutPage), findsOneWidget);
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
        equipment: Equipment.bodyweight,
      ),
      stores: sampleStores(),
    );

    expect(find.text('+10 kg'), findsOneWidget);
  });
}
