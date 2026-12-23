import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';

/// The day of the pictures.
final sampleDay = DateTime(2026, 12, 22, 18);

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => sampleDay);

/// A workout of one bench press set, put into the history.
void bench(SampleStores stores, DateTime at, double kg) {
  (stores.history as SampleHistoryStore).data.addWorkout(
    PastWorkout(
      id: 'w${at.toIso8601String()}',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: at,
      minutes: 30,
      exercises: [
        PastExercise(
          id: 'e${at.toIso8601String()}',
          exercise: const ExerciseInfo(
            id: 'bench-press',
            name: 'Bench press',
            kind: ExerciseKind.strength,
            equipment: Equipment.barbell,
          ),
          sets: [SetEntry.strength(reps: 8, kg: kg)],
        ),
      ],
    ),
  );
}

/// Two workouts, the second heavier.
SampleStores oneRecord({double before = 50, double now = 60}) {
  final stores = sampleStores(SampleVariant.empty);
  bench(stores, DateTime(2026, 12, 1, 9), before);
  bench(stores, DateTime(2026, 12, 18, 9), now);
  return stores;
}

/// A workout on each of the last 200 days.
SampleStores everything() {
  final stores = sampleStores(SampleVariant.empty);
  for (var age = 199; age >= 0; age--) {
    bench(stores, DateTime(2026, 12, 22 - age, 9), 60);
  }
  return stores;
}
