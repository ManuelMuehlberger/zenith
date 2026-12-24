import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';

void main() {
  SessionExercise exercise(SetEntry? logged) => SessionExercise(
    id: 'e',
    exercise: ExerciseInfo(
      id: 'bench',
      name: 'Bench press',
      kind: ExerciseKind.strength,
      equipment: Equipment.barbell,
    ),
    sets: [SessionSet(id: 's', planned: SetEntry(), logged: logged)],
    restSeconds: 120,
  );

  test('an exercise is done when every set is logged', () {
    expect(exercise(null).isDone, isFalse);
    expect(exercise(SetEntry()).isDone, isTrue);
    expect(exercise(null).sets.single.planned.kg, 0);
  });

  test('a running workout with its timers', () {
    final start = DateTime(2026, 12, 22, 18);
    final workout = RunningWorkout(
      id: 'w',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: start,
      exercises: [exercise(null)],
      currentExerciseId: 'e',
    );
    final rest = RestTimer(startedAt: start, endsAt: start);
    final cardio = CardioClock(exerciseId: 'e', elapsed: Duration.zero);
    final details = FinishDetails(minutes: 50);

    expect(workout.lastLoggedAt, isNull);
    expect(rest.endsAt, rest.startedAt);
    expect(cardio.runningSince, isNull);
    expect(details.note, isEmpty);
  });
}
