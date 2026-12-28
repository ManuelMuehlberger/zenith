import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';

const bench = ExerciseInfo(
  id: 'bench',
  name: 'Bench press',
  kind: ExerciseKind.strength,
  equipment: Equipment.barbell,
  main: Muscle.chest,
);
const pullUp = ExerciseInfo(
  id: 'pull',
  name: 'Pull up',
  kind: ExerciseKind.strength,
  equipment: Equipment.bodyweight,
  main: Muscle.back,
);
const rower = ExerciseInfo(
  id: 'row',
  name: 'Rower',
  kind: ExerciseKind.cardio,
  equipment: Equipment.machine,
  logsLevel: false,
);

List<SetEntry> lifted(double kg, List<int> reps) => [
  for (final count in reps) SetEntry.strength(reps: count, kg: kg),
];

List<SetEntry> rowed(int seconds) => [
  SetEntry.cardio(seconds: seconds, level: 5),
];

/// One time of the workout `mixed`, [exercises] with their sets.
PastWorkout timeOf(
  DateTime start,
  Map<ExerciseInfo, List<SetEntry>> exercises, {
  String? id,
  String? plan = 'mixed',
  String name = 'Mixed day',
  CoverColor color = CoverColor.orange,
  int minutes = 40,
}) => PastWorkout(
  id: id ?? '$start',
  planId: plan,
  name: name,
  style: CoverStyle.mosaic,
  color: color,
  startedAt: start,
  minutes: minutes,
  exercises: [
    for (final MapEntry(key: exercise, value: sets) in exercises.entries)
      PastExercise(id: exercise.id, exercise: exercise, sets: sets),
  ],
);

/// [count] times of bench press, a week apart, the last on 16 December 2026.
List<PastWorkout> weekly(int count, {CoverColor color = CoverColor.orange}) => [
  for (var i = 0; i < count; i++)
    timeOf(
      DateTime(2026, 12, 16 - (count - 1 - i) * 7, 17),
      {
        bench: lifted(40 + 2.5 * (i % 4), const [8, 8]),
      },
      id: 't$i',
      color: color,
    ),
];

/// Sixteen times of bench press and rowing, a week apart. For the times 6 to 11
/// only [instead] stands for the bench press.
List<PastWorkout> benchPause({Map<ExerciseInfo, List<SetEntry>>? instead}) => [
  for (var i = 0; i < 16; i++)
    timeOf(
      DateTime(2026, 12, 16 - (15 - i) * 7, 17),
      {
        if (i < 6 || i > 11)
          bench: lifted(50 + 2.5 * (i % 5), const [8, 8, 8])
        else
          ...?instead,
        rower: rowed(1200 + 60 * i),
      },
      id: 't$i',
      minutes: i < 6 || i > 11 ? 52 : 25,
    ),
];
