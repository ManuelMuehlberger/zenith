import 'cover.dart';
import 'exercise.dart';
import 'history.dart';
import 'muscle.dart';
import 'plan.dart';

enum Timeframe {
  days7('7 days', '7d', 1),
  weeks4('4 weeks', '4w', 4),
  months6('6 months', '6m', 26);

  const Timeframe(this.label, this.short, this.blocks);
  final String label;
  final String short;

  /// Rolling 7-day blocks averaged for this timeframe.
  final int blocks;
}

enum VolumeUnit { sets, kg }

enum UsualVerdict { more, usual, less, noComparison }

class UsualRange {
  const UsualRange(this.low, this.high);
  final double low;
  final double high;
}

class VolumeAmount {
  const VolumeAmount({required this.value, required this.verdict, this.usual});
  final double value;
  final UsualRange? usual;
  final UsualVerdict verdict;
}

class VolumeBlock {
  const VolumeBlock({
    required this.from,
    required this.to,
    required this.value,
    required this.inFrame,
  });
  final DateTime from;
  final DateTime to;
  final double value;

  /// Drawn orange. Blocks before the chosen span are dark.
  final bool inFrame;
}

class ExerciseVolume {
  const ExerciseVolume({
    required this.exercise,
    required this.sets,
    required this.kg,
    required this.helps,
  });
  final ExerciseInfo exercise;
  final double sets;
  final double kg;

  /// True when the filtered muscle is only a helper here.
  final bool helps;
}

class VolumeReport {
  const VolumeReport({
    required this.unit,
    required this.total,
    required this.byMuscle,
    required this.blocks,
    required this.exercises,
    this.muscle,
  });
  final VolumeUnit unit;

  /// The filter. Null means all muscles, where each set counts once.
  final Muscle? muscle;
  final VolumeAmount total;

  /// Always all ten groups, whatever the filter is.
  final Map<Muscle, VolumeAmount> byMuscle;

  /// The blocks of the graph, oldest first: 18, or all of a longer timeframe.
  final List<VolumeBlock> blocks;
  final List<ExerciseVolume> exercises;
}

class StrengthPoint {
  const StrengthPoint({required this.date, required this.percent});
  final DateTime date;

  /// Gain since the first workout with this exercise.
  final double percent;
}

class ExerciseStrength {
  const ExerciseStrength({
    required this.exercise,
    required this.points,
    required this.fromKg,
    required this.toKg,
    required this.gainPercent,
  });
  final ExerciseInfo exercise;
  final List<StrengthPoint> points;
  final double fromKg;
  final double toKg;

  /// Null until the exercise was done twice.
  final double? gainPercent;
}

class StrengthReport {
  const StrengthReport({
    required this.exercises,
    required this.together,
    required this.musclesWithData,
    this.muscle,
    this.gainPercent,
  });
  final Muscle? muscle;
  final double? gainPercent;
  final List<StrengthPoint> together;

  /// Largest gain first.
  final List<ExerciseStrength> exercises;
  final Set<Muscle> musclesWithData;
}

class ExerciseSession {
  const ExerciseSession({
    required this.workout,
    required this.sets,
    required this.best,
    required this.oneRepMaxKg,
    required this.inFrame,
  });
  final PastWorkout workout;
  final List<SetEntry> sets;
  final SetEntry best;
  final double oneRepMaxKg;
  final bool inFrame;
}

class ExerciseReport {
  const ExerciseReport({
    required this.exercise,
    required this.sessions,
    this.gainKg,
    this.bestKg,
  });
  final ExerciseInfo exercise;

  /// Oldest first.
  final List<ExerciseSession> sessions;
  final double? gainKg;
  final double? bestKg;
}

class BodyWeightEntry {
  const BodyWeightEntry({required this.date, required this.kg});
  final DateTime date;
  final double kg;
}

class BodyWeightReport {
  const BodyWeightReport({
    required this.entries,
    this.latestKg,
    this.changeKg,
    this.changeSince,
  });

  /// Oldest first.
  final List<BodyWeightEntry> entries;
  final double? latestKg;
  final double? changeKg;
  final DateTime? changeSince;
}

class WorkoutTimeReport {
  const WorkoutTimeReport({
    required this.totalWorkouts,
    required this.perWeek,
    required this.averageMinutes,
    required this.recentWorkouts,
    required this.recentMinutes,
    required this.minutesByWeek,
    required this.averageByName,
  });
  final int totalWorkouts;
  final double perWeek;
  final int averageMinutes;

  /// The last 13 weeks.
  final int recentWorkouts;
  final int recentMinutes;

  /// The last 13 weeks, oldest first.
  final List<int> minutesByWeek;
  final Map<String, int> averageByName;
}

/// Change against the last time, shown as a pill.
class ExerciseChange {
  const ExerciseChange({
    required this.exercise,
    required this.sets,
    this.kg = 0,
    this.previousKg = 0,
    this.reps = 0,
    this.seconds = 0,
    this.isFirstTime = false,
  });
  final PastExercise exercise;
  final List<SetEntry> sets;

  /// How much heavier the heaviest set is than [previousKg], the one before.
  final double kg;
  final double previousKg;
  final int reps;
  final int seconds;
  final bool isFirstTime;
}

class NewBest {
  const NewBest({
    required this.exercise,
    required this.kg,
    required this.previousKg,
    required this.date,
  });
  final ExerciseInfo exercise;
  final double kg;
  final double previousKg;
  final DateTime date;
}

class WorkoutSummary {
  const WorkoutSummary({
    required this.workout,
    required this.changes,
    required this.newBests,
    required this.doneThisWeek,
    this.comparedWith,
  });
  final PastWorkout workout;
  final List<ExerciseChange> changes;
  final List<NewBest> newBests;

  /// Includes this workout.
  final int doneThisWeek;
  final DateTime? comparedWith;
}

class WorkoutSuggestion {
  const WorkoutSuggestion({required this.plan, this.restedMuscles = const []});
  final WorkoutPlan plan;

  /// Filled for the first suggestion only, two at most.
  final List<Muscle> restedMuscles;
}

class Milestone {
  const Milestone({
    required this.target,
    required this.current,
    this.reachedOn,
  });
  final int target;
  final int current;
  final DateTime? reachedOn;
}

class AchievementReport {
  const AchievementReport({
    required this.records,
    required this.weeksInARow,
    required this.workouts,
  });

  /// The newest record of each exercise, newest first.
  final List<NewBest> records;
  final List<Milestone> weeksInARow;
  final List<Milestone> workouts;
}

/// What an exercise is followed by over the times of one workout: its
/// estimated one-rep max, without weight its reps, for cardio its time.
enum ProgressMeasure { weight, reps, time }

/// One exercise on one day of a workout.
class ProgressEntry {
  const ProgressEntry({
    required this.sets,
    required this.best,
    required this.value,
    required this.change,
    this.weaker = false,
  });
  final List<SetEntry> sets;

  /// By one-rep max, without weight by reps, then by time.
  final SetEntry best;

  /// What the line follows: kg of the one-rep max, reps or seconds.
  final double value;

  /// Against the time before that had this exercise.
  final ExerciseChange change;

  /// [value] is lower than that time.
  final bool weaker;
}

class ExerciseProgress {
  const ExerciseProgress({
    required this.exercise,
    required this.measure,
    required this.entries,
  });
  final ExerciseInfo exercise;
  final ProgressMeasure measure;

  /// One for each time of the workout, null where it was not done.
  final List<ProgressEntry?> entries;
}

/// Every time one workout was done.
class WorkoutProgress {
  const WorkoutProgress({
    required this.planId,
    required this.name,
    required this.cover,
    required this.times,
    required this.exercises,
  });
  final String planId;

  /// Of the plan as it is now, of a deleted one as last done.
  final String name;
  final CoverSpec cover;

  /// Oldest first, never empty.
  final List<PastWorkout> times;

  /// By exercise id.
  final Map<String, ExerciseProgress> exercises;

  /// False when nothing was ever lifted: the bars then show sets.
  bool get hasWeight => times.any((time) => time.totalKg > 0);

  /// The height of each bar: kg lifted, or sets.
  List<double> get bars {
    final kg = hasWeight;
    return [
      for (final time in times) kg ? time.totalKg : time.setCount.toDouble(),
    ];
  }

  /// The exercises of the time [index], in its order.
  List<ExerciseProgress> rowsAt(int index) => [
    for (final id in {
      for (final done in times[index].exercises)
        if (done.sets.isNotEmpty) done.exercise.id,
    })
      exercises[id]!,
  ];
}
