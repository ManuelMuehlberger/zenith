import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/volume_focus.dart';

final today = DateTime(2026, 12, 22, 18);

/// One workout [ago] days before today, with so many sets for each muscle. A
/// null muscle is cardio.
PastWorkout workout(Map<Muscle?, int> sets, {int ago = 0}) => PastWorkout(
  id: 'w$ago',
  name: 'Workout',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  startedAt: DateTime(2026, 12, 22 - ago, 9),
  minutes: 40,
  exercises: [
    for (final MapEntry(key: muscle, value: count) in sets.entries)
      PastExercise(
        id: '$muscle',
        exercise: ExerciseInfo(
          id: '$muscle',
          name: '$muscle',
          kind: muscle == null ? ExerciseKind.cardio : ExerciseKind.strength,
          equipment: Equipment.barbell,
          main: muscle,
          // Helpers must not count here.
          helpers: const [Muscle.quads],
        ),
        sets: [
          for (var i = 0; i < count; i++)
            const SetEntry.strength(reps: 8, kg: 40),
        ],
      ),
  ],
);

VolumeFocus focus(List<PastWorkout> history) => volumeFocus(history, today);

void main() {
  test('the whole body without strength sets in the last 7 days', () {
    expect(focus(const []), wholeBody);
    expect(
      focus([
        workout({Muscle.chest: 5}, ago: 7),
      ]),
      wholeBody,
    );
    expect(
      focus([
        workout({null: 3}),
      ]),
      wholeBody,
    );
    expect(
      focus([
        workout({Muscle.chest: 0}),
      ]),
      wholeBody,
    );
    expect(
      focus([
        workout({Muscle.chest: 5}, ago: -1),
      ]),
      wholeBody,
    );
  });

  test('seven tenths in one part look close, less do not', () {
    expect(
      focus([
        workout({Muscle.chest: 7, Muscle.quads: 3}),
      ]),
      (view: VolumeView.front, partReps: 56),
    );
    expect(
      focus([
        workout({Muscle.quads: 7, Muscle.chest: 3}),
      ]),
      (view: VolumeView.legs, partReps: 56),
    );
    expect(
      focus([
        workout({Muscle.chest: 6, Muscle.quads: 4}),
      ]),
      wholeBody,
    );
  });

  test('the side with more sets wins, a tie is the front', () {
    VolumeView view(Map<Muscle, int> sets) => focus([workout(sets)]).view;

    expect(view({Muscle.back: 4, Muscle.chest: 3}), VolumeView.back);
    expect(view({Muscle.back: 3, Muscle.chest: 3}), VolumeView.front);
    expect(view({Muscle.triceps: 3, Muscle.biceps: 2}), VolumeView.back);
    // Shoulders are on neither side.
    expect(view({Muscle.shoulders: 9, Muscle.back: 1}), VolumeView.back);
    expect(view({Muscle.shoulders: 4}), VolumeView.front);
    expect(view({Muscle.glutes: 3, Muscle.quads: 2}), VolumeView.legsBack);
    expect(view({Muscle.calves: 2, Muscle.quads: 2}), VolumeView.legs);
    expect(view({Muscle.hamstrings: 3}), VolumeView.legsBack);
    // Only the sets of the part decide, not the chest beside the legs.
    expect(
      view({Muscle.chest: 3, Muscle.hamstrings: 4, Muscle.quads: 3}),
      VolumeView.legsBack,
    );
  });

  test('the latest day decides, its part counts the whole week', () {
    final history = [
      workout({Muscle.back: 4, Muscle.quads: 2}, ago: 3),
      workout({Muscle.chest: 5}, ago: 1),
      // Cardio is no strength day.
      workout({null: 3}),
      workout({Muscle.chest: 9}, ago: 8),
    ];

    expect(focus(history), (view: VolumeView.front, partReps: 72));
  });

  test('two workouts of one day count together', () {
    final history = [
      workout({Muscle.quads: 4}),
      workout({Muscle.chest: 4}),
    ];

    expect(focus(history), wholeBody);
  });
}
