import 'dart:math';

import 'cover.dart';
import 'exercise.dart';
import 'history.dart';
import 'muscle.dart';
import 'periods.dart';
import 'plan.dart';

enum Timeframe {
  days7('7 days', '7d', 1),
  weeks4('4 weeks', '4w', 4),
  months6('6 months', '6m', 26),

  /// Everything since the first workout, cut into [Period]s instead of blocks.
  all('All', 'All', 0);

  const Timeframe(this.label, this.short, this.blocks);
  final String label;
  final String short;

  /// Rolling 7-day blocks averaged for this timeframe, 0 for [all].
  final int blocks;
}

enum VolumeUnit { reps, kg }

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
    required this.reps,
    required this.kg,
    required this.helps,
  });
  final ExerciseInfo exercise;
  final double reps;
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
    this.part,
    this.period,
    this.muscleBlocks = const {},
    this.byPart = const {},
    this.partBlocks = const {},
    this.ownByMuscle = const {},
    this.ownBlocks = const {},
  });
  final VolumeUnit unit;

  /// What each of the [blocks] is for "All": they are then months, quarters or
  /// years with their amount a week. Null means blocks of 7 days.
  final PeriodUnit? period;

  /// The filter. Null means all muscles, where each set counts once.
  final Muscle? muscle;

  /// The filter within [muscle]. Null means the whole muscle.
  final MusclePart? part;
  final VolumeAmount total;

  /// Always all eleven groups, whatever the filter is.
  final Map<Muscle, VolumeAmount> byMuscle;

  /// The blocks of the graph, oldest first: 18, or all of a longer timeframe.
  /// For "All" one for each [period] since the first workout.
  final List<VolumeBlock> blocks;

  /// The same blocks for each of the eleven groups, also in amounts a week.
  final Map<Muscle, List<double>> muscleBlocks;

  /// Every part of the split muscles, whatever the filter is. With
  /// [ownByMuscle] the parts of a muscle add up to it.
  final Map<MusclePart, VolumeAmount> byPart;
  final Map<MusclePart, List<double>> partBlocks;

  /// What the exercises without a part add to a split muscle, only for muscles
  /// where there are any in the shown time or the usual amount.
  final Map<Muscle, VolumeAmount> ownByMuscle;
  final Map<Muscle, List<double>> ownBlocks;

  /// Where a graph over a long time starts: at the first block with any muscle
  /// trained, so that empty ones from before the history are left out, but never
  /// with fewer than [fewestBars]. The periods of "All" start with the history.
  int get firstBar {
    if (period != null) return 0;
    for (var i = 0; i < blocks.length - fewestBars; i++) {
      if (muscleBlocks.values.any((values) => values[i] > 0)) return i;
    }
    return max(0, blocks.length - fewestBars);
  }

  static const fewestBars = 18;

  final List<ExerciseVolume> exercises;
}

class StrengthPoint {
  const StrengthPoint({
    required this.date,
    required this.percent,
    this.sets = 0,
  });
  final DateTime date;

  /// The sets of the exercise in that workout.
  final int sets;

  /// Gain since the first workout with this exercise.
  final double percent;
}

class ExerciseStrength {
  const ExerciseStrength({
    required this.exercise,
    required this.points,
    required this.firstKg,
    required this.fromKg,
    required this.toKg,
    required this.gainPercent,
    this.withBody = false,
  });
  final ExerciseInfo exercise;
  final List<StrengthPoint> points;

  /// The estimate of the first workout with it.
  final double firstKg;
  final double fromKg;
  final double toKg;

  /// Whether the body weight is part of the kg.
  final bool withBody;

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
    this.trained = const [],
  });
  final Muscle? muscle;
  final double? gainPercent;
  final List<StrengthPoint> together;

  /// Largest gain first.
  final List<ExerciseStrength> exercises;
  final Set<Muscle> musclesWithData;

  /// When any workout was done, oldest first. A long time without one is a
  /// break.
  final List<DateTime> trained;
}

class ExerciseSession {
  const ExerciseSession({
    required this.workout,
    required this.sets,
    required this.best,
    required this.oneRepMaxKg,
    required this.inFrame,
    this.bodyKg = 0,
  });
  final PastWorkout workout;
  final List<SetEntry> sets;
  final SetEntry best;

  /// With the body weight, where that is lifted too.
  final double oneRepMaxKg;
  final bool inFrame;

  /// The body weight that the weight of the sets came on top of, else 0.
  final double bodyKg;

  /// Whether any set had weight of its own.
  bool get hadWeight => sets.any((set) => set.kg > 0);
}

class ExerciseReport {
  const ExerciseReport({
    required this.exercise,
    required this.sessions,
    this.gainKg,
    this.bestKg,
    this.withBody = false,
  });
  final ExerciseInfo exercise;

  /// Whether the body weight is part of the one-rep max.
  final bool withBody;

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

  /// False for only warm-ups and wind-downs, of which no change is said.
  bool get isCompared => sets.any((set) => set.kind.isMeasured);
}

class NewBest {
  const NewBest({
    required this.exercise,
    required this.kg,
    required this.previousKg,
    required this.date,
    required this.count,
  });
  final ExerciseInfo exercise;
  final double kg;
  final double previousKg;
  final DateTime date;

  /// How many new bests the exercise has had, this one included.
  final int count;
}

/// The heaviest weight of an exercise in the saved workouts.
class ExerciseBest {
  const ExerciseBest({
    required this.kg,
    required this.date,
    required this.count,
  });
  final double kg;

  /// The day it was first reached.
  final DateTime date;

  /// How many new bests the exercise has had.
  final int count;
}

class WorkoutSummary {
  const WorkoutSummary({
    required this.workout,
    required this.changes,
    required this.newBests,
    required this.doneThisWeek,
    this.comparedWith,
    this.milestones = const WorkoutMilestones(),
  });
  final PastWorkout workout;
  final List<ExerciseChange> changes;
  final List<NewBest> newBests;

  /// Includes this workout.
  final int doneThisWeek;

  /// The day all [changes] are measured from. Null when they are measured from
  /// different days, or all are a first time.
  final DateTime? comparedWith;

  /// The achievements this workout reached, new bests aside.
  final WorkoutMilestones milestones;
}

/// The milestones one workout reached.
class WorkoutMilestones {
  const WorkoutMilestones({
    this.workouts = const [],
    this.weeksInARow = const [],
    this.timesBodyWeight = const [],
    this.weightLifted = const [],
    this.first,
  });
  final List<Milestone> workouts;
  final List<Milestone> weeksInARow;
  final List<BodyWeightMilestone> timesBodyWeight;

  /// Targets and amounts are in kg.
  final List<Milestone> weightLifted;

  /// The day of the first workout, which the words of a medal count from.
  final DateTime? first;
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
    required this.newBests,
    required this.weeksInARow,
    required this.workouts,
    required this.newBestCount,
    required this.timesBodyWeight,
    required this.weightLifted,
  });

  /// The newest record of each exercise, newest first.
  final List<NewBest> records;

  /// Every new best ever, newest first, and their number.
  final List<NewBest> newBests;
  final int newBestCount;

  /// Each list has all reached ones and the next open one.
  final List<Milestone> weeksInARow;
  final List<Milestone> workouts;
  final List<BodyWeightMilestone> timesBodyWeight;

  /// Target and current amount are in kg.
  final List<Milestone> weightLifted;
}

/// A free weight lifted [factor] times the body weight.
class BodyWeightMilestone {
  const BodyWeightMilestone({
    required this.factor,
    this.reachedOn,
    this.exercise,
    this.kg,
    this.neededKg,
    this.needsBodyWeight = false,
  });

  /// In quarters from 0.5 up.
  final double factor;
  final DateTime? reachedOn;

  /// The exercise that reached it, of an open one the closest: the heaviest
  /// free weight so far. Null without any.
  final ExerciseInfo? exercise;
  final double? kg;

  /// Only of the open one, with a current body weight.
  final double? neededKg;

  /// Only of the open one: the latest body weight is missing or too old.
  final bool needsBodyWeight;
}

/// The moments that may be gold (CO7).
enum GoldKind { workouts, years, planTimes, greatJump }

class GoldMoment {
  const GoldMoment({
    required this.kind,
    required this.day,
    this.number,
    this.workoutId,
    this.planId,
    this.exercise,
    this.gainPercent,
  });
  final GoldKind kind;

  /// Without a time of day.
  final DateTime day;

  /// The number of the workout, of the year or of the time of the plan.
  final int? number;

  /// Null for a year, which belongs to a day.
  final String? workoutId;
  final String? planId;

  /// Of a great jump, with its [gainPercent].
  final ExerciseInfo? exercise;
  final double? gainPercent;
}

/// The layers of the mountain of "All", from the bottom.
enum MountainLayer {
  legs('Legs', [Muscle.quads, Muscle.hamstrings, Muscle.glutes, Muscle.calves]),
  back('Back', [Muscle.back]),
  chest('Chest, shoulders', [Muscle.chest, Muscle.shoulders]),
  arms('Arms, core', [
    Muscle.biceps,
    Muscle.triceps,
    Muscle.forearms,
    Muscle.core,
  ]);

  const MountainLayer(this.label, this.muscles);
  final String label;
  final List<Muscle> muscles;
}

/// One piece of a ring of the sun: a workout, from quarters on a week of them,
/// with years a month.
class SunPiece {
  const SunPiece({required this.day, required this.sets});

  /// Of its first workout.
  final DateTime day;
  final int sets;
}

/// A month, quarter or year of "All".
class LifetimePeriod {
  const LifetimePeriod({
    required this.from,
    required this.to,
    required this.workouts,
    required this.sets,
    required this.kg,
    required this.pieces,
  });
  final DateTime from;
  final DateTime to;
  final int workouts;
  final int sets;
  final double kg;

  /// Oldest first.
  final List<SunPiece> pieces;
}

/// How high the mountain is after one workout.
class MountainPoint {
  const MountainPoint({required this.day, required this.totals});
  final DateTime day;

  /// For each [MountainLayer] what it and the layers below it hold so far.
  final List<double> totals;
}

/// Everything since the first workout, for the sun and the mountain.
class LifetimeReport {
  const LifetimeReport({
    required this.periods,
    required this.points,
    required this.workouts,
    required this.kg,
    this.first,
    this.unit,
  });
  final PeriodUnit? unit;

  /// Oldest first.
  final List<LifetimePeriod> periods;

  /// One for each workout, oldest first.
  final List<MountainPoint> points;
  final int workouts;

  /// All weight ever lifted.
  final double kg;

  /// The day of the first workout, null without one.
  final DateTime? first;

  /// Without any weight the mountain counts workouts instead.
  bool get weighted => kg > 0;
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

  /// What the line follows: kg of the one-rep max, reps or seconds. Null where
  /// the line follows the weight and this time had none.
  final double? value;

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
        if (done.sets.any((set) => set.kind.isMeasured)) done.exercise.id,
    })
      exercises[id]!,
  ];
}
