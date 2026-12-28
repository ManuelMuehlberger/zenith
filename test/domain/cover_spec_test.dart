import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_mapping.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/cover_spec.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/models/muscle_group.dart';

ExerciseInfo _exercise(Muscle? main, {bool cardio = false}) => ExerciseInfo(
  id: 'x',
  name: 'x',
  kind: cardio ? ExerciseKind.cardio : ExerciseKind.strength,
  equipment: Equipment.barbell,
  main: main,
);

SetEntry _set(int reps) => SetEntry.strength(reps: reps, kg: 50);

void main() {
  final start = DateTime(2026, 12, 22);

  test('every muscle has its family', () {
    expect(
      {for (final m in Muscle.values) m: coverFamilyOf(_exercise(m))},
      {
        Muscle.chest: CoverFamily.chest,
        Muscle.back: CoverFamily.back,
        Muscle.shoulders: CoverFamily.shoulders,
        Muscle.biceps: CoverFamily.arms,
        Muscle.triceps: CoverFamily.arms,
        Muscle.forearms: CoverFamily.arms,
        Muscle.core: CoverFamily.core,
        Muscle.quads: CoverFamily.legs,
        Muscle.hamstrings: CoverFamily.legs,
        Muscle.glutes: CoverFamily.legs,
        Muscle.calves: CoverFamily.legs,
      },
    );
    expect(coverFamilyOf(_exercise(null)), CoverFamily.core);
    expect(coverFamilyOf(_exercise(null, cardio: true)), CoverFamily.cardio);
  });

  test('covers of wrist work look as before it got a muscle of its own', () {
    // All three were shown as Biceps, whose family is arms.
    for (final stored in [
      MuscleGroup.biceps,
      MuscleGroup.forearms,
      MuscleGroup.forearmFlexors,
    ]) {
      expect(
        coverFamilyOf(_exercise(muscleOf(stored))),
        CoverFamily.arms,
        reason: stored.name,
      );
    }
  });

  test(
    'a plan is drawn from its planned sets, empty exercises are left out',
    () {
      final cover = WorkoutPlan(
        id: 'p',
        name: 'Push day',
        style: CoverStyle.rings,
        color: CoverColor.steel,
        exercises: [
          PlannedExercise(
            id: 'a',
            exercise: _exercise(Muscle.chest),
            sets: [_set(8), _set(6)],
            restSeconds: 90,
          ),
          PlannedExercise(
            id: 'b',
            exercise: _exercise(Muscle.back),
            sets: const [],
            restSeconds: 90,
          ),
        ],
      ).cover;
      expect((cover.style, cover.color), (CoverStyle.rings, CoverColor.steel));
      final shape = cover.exercises.single;
      expect(
        (shape.family, shape.sets, shape.firstReps),
        (CoverFamily.chest, 2, 8),
      );
    },
  );

  test('a past workout is drawn from the sets that were done', () {
    final cover = PastWorkout(
      id: 'w',
      name: 'Row',
      style: CoverStyle.bloom,
      color: CoverColor.night,
      startedAt: start,
      minutes: 30,
      exercises: [
        PastExercise(
          id: 'a',
          exercise: _exercise(null, cardio: true),
          sets: const [SetEntry.cardio(seconds: 600, level: 5)],
        ),
      ],
    ).cover;
    final shape = cover.exercises.single;
    expect(
      (shape.family, shape.sets, shape.firstReps),
      (CoverFamily.cardio, 1, 600),
    );
  });

  test('a running workout shows all sets, logged reps count first', () {
    final cover = RunningWorkout(
      id: 'r',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: start,
      currentExerciseId: 'a',
      exercises: [
        SessionExercise(
          id: 'a',
          exercise: _exercise(Muscle.triceps),
          restSeconds: 90,
          sets: [
            SessionSet(id: '1', planned: _set(8), logged: _set(7)),
            SessionSet(id: '2', planned: _set(8)),
          ],
        ),
      ],
    ).cover;
    final shape = cover.exercises.single;
    expect(
      (shape.family, shape.sets, shape.firstReps),
      (CoverFamily.arms, 2, 7),
    );
  });

  test('an own picture goes along with every kind of workout', () {
    const image = 'cover_a.jpg';
    expect(
      [
        const WorkoutPlan(
          id: 'p',
          name: 'P',
          style: CoverStyle.rings,
          color: CoverColor.steel,
          coverImage: image,
        ).cover.image,
        PastWorkout(
          id: 'w',
          name: 'P',
          style: CoverStyle.rings,
          color: CoverColor.steel,
          coverImage: image,
          startedAt: start,
          minutes: 1,
          exercises: const [],
        ).cover.image,
        RunningWorkout(
          id: 'r',
          name: 'P',
          style: CoverStyle.rings,
          color: CoverColor.steel,
          coverImage: image,
          startedAt: start,
          exercises: const [],
          currentExerciseId: null,
        ).cover.image,
      ],
      [image, image, image],
    );
  });

  test('a warm-up is no piece of the cover', () {
    CoverSpec cover(List<SetEntry> sets) => WorkoutPlan(
      id: 'p',
      name: 'Push day',
      style: CoverStyle.rings,
      color: CoverColor.steel,
      exercises: [
        PlannedExercise(
          id: 'e',
          exercise: _exercise(Muscle.chest),
          sets: sets,
          restSeconds: 90,
        ),
      ],
    ).cover;
    const warmUp = SetEntry.strength(reps: 12, kg: 20, kind: SetKind.warmUp);

    expect(cover([warmUp, _set(8)]).exercises.single.sets, 1);
    expect(cover([warmUp, _set(8)]).exercises.single.firstReps, 8);
    expect(cover([warmUp]).exercises, isEmpty);
  });
}
