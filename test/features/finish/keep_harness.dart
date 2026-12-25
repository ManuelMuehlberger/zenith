import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';

/// A fifth set of bench press, pull-ups on top and the last exercise of Push
/// day left out. With [more] two further ones join.
Future<void> Function(SampleStores) changedToday({int more = 0}) =>
    (stores) async {
      final session = stores.session;
      final [bench, ..., last] = session.current!.exercises;
      await session.addSet(bench.id);
      await session.logSet(bench.id, const SetEntry.strength(reps: 8, kg: 60));
      await session.removeExercise(last.id);
      for (final name in [
        'Pull-up',
        'Face pull',
        'Hammer curl',
      ].take(1 + more)) {
        await session.addExercise(
          stores.exercises.all.firstWhere((e) => e.name == name),
        );
        await session.logSet(
          session.current!.exercises.last.id,
          const SetEntry.strength(reps: 8, kg: 10),
        );
      }
    };

/// How many sets each exercise of Push day has.
List<(String, int)> pushDay(SampleStores stores) => [
  for (final planned
      in stores.plans.plans.firstWhere((p) => p.id == 'push-day').exercises)
    (planned.exercise.name, planned.sets.length),
];
