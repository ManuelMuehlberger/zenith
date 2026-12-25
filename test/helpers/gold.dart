import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';

// Sample data that brings the gold moments (CO7). Today is 22 December 2026.

/// The day of the 50th workout of [fiftyWorkouts].
final fiftiethDay = DateTime(2026, 12, 19);

PastWorkout _at(PastWorkout from, String id, DateTime start) => PastWorkout(
  id: id,
  planId: from.planId,
  name: from.name,
  style: from.style,
  color: from.color,
  startedAt: start,
  minutes: from.minutes,
  exercises: from.exercises,
);

/// Cuts the history to 50 workouts, the newest of them on [day].
void fiftyWorkouts(SampleData data, {DateTime? day}) {
  final on = day ?? fiftiethDay;
  final template = data.history.first;
  data.history.removeWhere((w) => !w.startedAt.isBefore(on));
  if (data.history.length > 49) {
    data.history.removeRange(49, data.history.length);
  }
  // A shorter history is filled up with older ones.
  while (data.history.length < 49) {
    final oldest = data.history.last.startedAt;
    data.history.add(
      _at(
        template,
        'older-${data.history.length}',
        oldest.subtract(const Duration(days: 2)),
      ),
    );
  }
  data.history.insert(
    0,
    _at(template, 'fiftieth', on.add(const Duration(hours: 9))),
  );
  data.changed();
}

/// Makes the first workout one of [years] years ago today.
void yearToday(SampleData data, {int years = 1}) {
  final first = DateTime(2026 - years, 12, 22, 9);
  final template = data.history.last;
  data.history.removeWhere((w) => w.startedAt.isBefore(first));
  data
    ..addWorkout(_at(template, 'first', first))
    ..changed();
}

/// Exactly [times] times of Push day, one in each of the last weeks.
void pushDayTimes(SampleData data, int times) {
  final template = data.history.firstWhere((w) => w.planId == 'push-day');
  data.history
    ..clear()
    ..addAll([
      for (var i = 0; i < times; i++)
        _at(
          template,
          'push-$i',
          DateTime(2026, 12, 21, 9).subtract(Duration(days: i * 3)),
        ),
    ]);
  data.changed();
}

const _legs = [
  ('Front squat', 4, 5, 92.5),
  ('Romanian deadlift', 3, 8, 90.0),
  ('Leg press', 3, 10, 120.0),
  ('Calf raise', 2, 15, 60.0),
];

WorkoutPlan _legDay(
  SampleData data,
  CoverStyle style,
  CoverColor color,
  String? image,
) => WorkoutPlan(
  id: 'jump-legs',
  coverImage: image,
  name: 'Leg day',
  style: style,
  color: color,
  exercises: [
    for (final (i, (name, sets, reps, kg)) in _legs.indexed)
      PlannedExercise(
        id: 'jump-$i',
        exercise: data.exerciseNamed(name),
        restSeconds: 90,
        sets: [
          for (var s = 0; s < sets; s++) SetEntry.strength(reps: reps, kg: kg),
        ],
      ),
  ],
);

/// Weekly leg days with a slowly growing front squat, and a running one in
/// which [logged] sets of the front squat are logged at 100 kg, a great jump.
/// With [whole] all other sets are logged as well.
void greatJump(
  SampleData data, {
  CoverStyle style = CoverStyle.rings,
  CoverColor color = CoverColor.night,
  String? image,
  int logged = 1,
  bool whole = false,
}) {
  final plan = _legDay(data, style, color, image);
  data.bodyWeights.clear();
  data.history
    ..clear()
    ..addAll([
      for (var week = 1; week <= 30; week++)
        PastWorkout(
          id: 'legs-$week',
          planId: plan.id,
          name: plan.name,
          style: style,
          color: color,
          startedAt: DateTime(2026, 12, 22 - week * 7, 9),
          minutes: 50,
          exercises: [
            for (final planned in plan.exercises)
              PastExercise(
                id: planned.id,
                exercise: planned.exercise,
                sets: [
                  for (final set in planned.sets)
                    SetEntry.strength(
                      reps: set.reps,
                      kg: set.kg - (week - 1) * 0.25,
                    ),
                ],
              ),
          ],
        ),
    ]);
  final running = sessionFromPlan(
    data,
    plan,
    startedAt: data.now().subtract(const Duration(minutes: 48)),
    logged: [
      [
        for (var s = 0; s < (whole ? 4 : logged); s++)
          (5, s < logged ? 100.0 : 92.5),
      ],
      for (final (_, sets, reps, kg) in _legs.skip(1))
        [for (var s = 0; s < (whole ? sets : 0); s++) (reps, kg)],
    ],
  );
  data
    ..running = running
    ..rest = null
    ..changed();
}
