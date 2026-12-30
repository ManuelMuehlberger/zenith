import 'dart:math';

import 'calendar.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'muscle.dart';
import 'periods.dart';
import 'plan.dart';
import 'profile.dart';
import 'wording.dart';

// Pure functions, no clock and no store.

const _usualBlocks = 4;

/// Blocks of the graph. A longer timeframe shows all of its own.
int _chartBlocks(Timeframe frame) => max(18, frame.blocks);

/// The periods of "All", none without a history up to [today].
List<Period> _periods(List<PastWorkout> history, DateTime today) {
  DateTime? first;
  for (final workout in history) {
    final start = workout.startedAt;
    if (daysBetween(start, today) < 0) continue;
    if (first == null || start.isBefore(first)) first = start;
  }
  return first == null ? const [] : periodsOf(first, today);
}

/// Rules VO1 to VO7. Blocks of 7 days are numbered by age inside this file: 0
/// ends [today]. The [block] of the caller counts the other way, 0 is the oldest
/// of the chart. All amounts are in kg, [weightUnit] only decides whether the
/// usual range ends at a round number of kg or of lb.
///
/// "All" has a block for each period instead, oldest first, each with its
/// amount a week. A [block] past the last one means the last one.
VolumeReport volumeReport(
  List<PastWorkout> history, {
  required DateTime today,
  required Timeframe frame,
  required VolumeUnit unit,
  Muscle? muscle,
  MusclePart? part,
  int? block,
  WeightUnit weightUnit = WeightUnit.kg,
}) {
  final all = frame == Timeframe.all;
  final periods = all ? _periods(history, today) : const <Period>[];
  final charted = all ? periods.length : _chartBlocks(frame);
  final chosen = block == null || charted == 0
      ? null
      : charted - 1 - block.clamp(0, charted - 1);
  final shown = chosen == null
      ? List.generate(all ? charted : frame.blocks, (age) => age)
      : [chosen];
  final tally = _Tally(
    today: today,
    unit: unit,
    weightUnit: weightUnit,
    muscle: muscle,
    part: part,
    shown: shown,
    // By age like the blocks of 7 days, 0 is the latest.
    periods: all ? periods.reversed.toList() : null,
    // The graph, and the blocks its oldest one is compared with.
    counted: all ? charted : charted + _usualBlocks,
  );
  history.forEach(tally.count);
  // Six months as a whole have no usual amount, a single block of them does.
  final compares = !all && (block != null || frame != Timeframe.months6);
  VolumeAmount amount(List<double> amounts) =>
      tally.amount(amounts, compares: compares);
  // A block of 7 days is a week already, a period of "All" is not.
  double aWeek(double amount, int age) =>
      all ? amount / weeksOf(periods[charted - 1 - age].days) : amount;
  List<double> oldestFirst(List<double> amounts) => List.unmodifiable([
    for (var age = charted - 1; age >= 0; age--) aWeek(amounts[age], age),
  ]);
  final chosenAmounts = tally.chosen;
  // Own exercises get a row only where they have something to say.
  final own = {
    for (final group in Muscle.values)
      if (MusclePart.of(group).isNotEmpty) group: tally.parts[(group, null)]!,
  };
  own.removeWhere((_, amounts) {
    final said = amount(amounts);
    return said.value == 0 && said.usual == null;
  });
  return VolumeReport(
    unit: unit,
    muscle: muscle,
    part: part,
    period: periods.firstOrNull?.unit,
    total: amount(chosenAmounts),
    byMuscle: {
      for (final group in Muscle.values) group: amount(tally.blocks[group]!),
    },
    byPart: {
      for (final part in MusclePart.values)
        part: amount(tally.parts[(part.muscle, part)]!),
    },
    blocks: [
      for (var age = charted - 1; age >= 0; age--)
        VolumeBlock(
          from: all
              ? periods[charted - 1 - age].from
              : daysBefore(today, age * 7 + 6),
          to: all ? periods[charted - 1 - age].to : daysBefore(today, age * 7),
          value: aWeek(chosenAmounts[age], age),
          inFrame: shown.contains(age),
        ),
    ],
    muscleBlocks: {
      for (final group in Muscle.values)
        group: oldestFirst(tally.blocks[group]!),
    },
    partBlocks: {
      for (final part in MusclePart.values)
        part: oldestFirst(tally.parts[(part.muscle, part)]!),
    },
    ownByMuscle: {
      for (final MapEntry(:key, :value) in own.entries) key: amount(value),
    },
    ownBlocks: {
      for (final MapEntry(:key, :value) in own.entries) key: oldestFirst(value),
    },
    exercises: tally.exercises(),
  );
}

/// The share of a set that counts for [muscle], or for all muscles when it is
/// null. A helper in the group of the main muscle adds nothing (MU1).
// policy: allow-public-api the mountain of "All" splits by the same rule.
double muscleShare(ExerciseInfo exercise, Muscle? muscle) {
  if (muscle == null || exercise.main == muscle) return 1;
  return exercise.helpers.contains(muscle) ? 0.5 : 0;
}

class _ExerciseTally {
  _ExerciseTally(this.exercise, this.firstBlock, this.firstStart);

  final ExerciseInfo exercise;

  /// Where the exercise stands among equals: newest block first, inside it the
  /// order of training.
  int firstBlock;
  DateTime firstStart;
  int reps = 0;
  double kg = 0;

  void seen(int block, DateTime start) {
    final earlier =
        block < firstBlock ||
        (block == firstBlock && start.isBefore(firstStart));
    if (!earlier) return;
    firstBlock = block;
    firstStart = start;
  }

  int compareOrder(_ExerciseTally other) => firstBlock != other.firstBlock
      ? firstBlock.compareTo(other.firstBlock)
      : firstStart.compareTo(other.firstStart);
}

/// Everything the report needs, gathered in one pass over the history.
class _Tally {
  _Tally({
    required this.today,
    required this.unit,
    required this.weightUnit,
    required this.muscle,
    required this.part,
    required this.shown,
    required this.counted,
    this.periods,
  });

  final DateTime today;
  final VolumeUnit unit;
  final WeightUnit weightUnit;
  final Muscle? muscle;

  /// Narrows [muscle] to one of its parts.
  final MusclePart? part;

  /// The periods of "All", latest first. Null counts blocks of 7 days.
  final List<Period>? periods;

  /// Ages of the blocks that are averaged.
  final List<int> shown;

  /// How many blocks back the history is read.
  final int counted;

  /// Amount per block age, for all muscles (null) and for each group.
  late final Map<Muscle?, List<double>> blocks = {
    for (final muscle in [null, ...Muscle.values])
      muscle: List.filled(counted, 0),
  };

  /// The same for the parts of the split muscles. The part null holds what
  /// exercises without one add.
  late final Map<(Muscle, MusclePart?), List<double>> parts = {
    for (final muscle in Muscle.values)
      if (MusclePart.of(muscle) case final split when split.isNotEmpty)
        for (final part in [null, ...split])
          (muscle, part): List.filled(counted, 0),
  };

  /// The amounts that the filter shows.
  List<double> get chosen => switch ((muscle, part)) {
    (final Muscle muscle, final MusclePart part) => parts[(muscle, part)]!,
    _ => blocks[muscle]!,
  };
  final Map<String, _ExerciseTally> _exercises = {};

  /// Days since the first workout, -1 without any.
  int _historyDays = -1;

  /// The blocks an amount is divided by. Those before the first workout do not
  /// count, or the average would be too low until the timeframe is full.
  /// "All" divides by the real weeks of the periods shown.
  double get _averaged {
    if (periods case final periods?) {
      return weeksOf(shown.fold(0, (sum, age) => sum + periods[age].days));
    }
    return max(
      1,
      shown.where((age) => age * 7 <= _historyDays).length,
    ).toDouble();
  }

  /// The block of a workout [days] ago, or its period.
  int _blockOf(DateTime start, int days) =>
      periods?.indexWhere((period) => daysBetween(period.from, start) >= 0) ??
      days ~/ 7;

  void count(PastWorkout workout) {
    final days = daysBetween(workout.startedAt, today);
    if (days < 0) return;
    _historyDays = max(_historyDays, days);
    final block = _blockOf(workout.startedAt, days);
    if (block < 0 || block >= counted) return;
    for (final done in workout.exercises) {
      if (done.exercise.kind == ExerciseKind.cardio ||
          countedSets(done.sets).isEmpty) {
        continue;
      }
      _addAmounts(done, block);
      if (shown.contains(block)) _addExercise(done, block, workout.startedAt);
    }
  }

  void _addAmounts(PastExercise done, int block) {
    final sets = countedSets(done.sets);
    final amount = unit == VolumeUnit.reps
        ? repsOf(sets).toDouble()
        : done.totalKg;
    for (final MapEntry(key: group, value: amounts) in blocks.entries) {
      final share = muscleShare(done.exercise, group);
      amounts[block] += amount * share;
      if (share > 0 && group != null) {
        parts[(group, done.exercise.parts[group])]?[block] += amount * share;
      }
    }
  }

  void _addExercise(PastExercise done, int block, DateTime start) {
    if (muscleShare(done.exercise, muscle) == 0) return;
    if (part != null && done.exercise.parts[muscle] != part) return;
    final tally = _exercises.putIfAbsent(
      done.exercise.id,
      () => _ExerciseTally(done.exercise, block, start),
    );
    tally
      ..seen(block, start)
      ..reps += repsOf(countedSets(done.sets))
      ..kg += done.totalKg;
  }

  VolumeAmount amount(List<double> amounts, {required bool compares}) {
    final value =
        shown.fold<double>(0, (sum, age) => sum + amounts[age]) / _averaged;
    final usual = compares ? _usual(amounts) : null;
    return VolumeAmount(
      value: value,
      usual: usual,
      verdict: switch (usual) {
        null => UsualVerdict.noComparison,
        UsualRange(:final high) when value > high => UsualVerdict.more,
        UsualRange(:final low) when value < low => UsualVerdict.less,
        _ => UsualVerdict.usual,
      },
    );
  }

  /// The four blocks before the oldest one shown, 15% either way (VO5). Null
  /// when the history starts after the first of them or they are empty (VO6).
  UsualRange? _usual(List<double> amounts) {
    final from = shown.reduce(max) + 1;
    final oldest = from + _usualBlocks - 1;
    if (_historyDays < oldest * 7) return null;
    final mean =
        amounts.skip(from).take(_usualBlocks).fold<double>(0, (a, b) => a + b) /
        _usualBlocks;
    if (mean == 0) return null;
    final inReps = unit == VolumeUnit.reps;
    final margin = inReps ? max(10.0, mean * 0.15) : mean * 0.15;
    final step = inReps ? 10.0 : 100 / weightIn(1, weightUnit);
    double rounded(double value) => (value / step).round() * step;
    return UsualRange(rounded(max(0, mean - margin)), rounded(mean + margin));
  }

  /// Per block on average. Main work first, then the helping ones, each with
  /// the most reps first.
  List<ExerciseVolume> exercises() {
    bool helps(_ExerciseTally tally) =>
        muscle != null && tally.exercise.main != muscle;
    final tallies = _exercises.values.toList()
      ..sort((a, b) {
        if (helps(a) != helps(b)) return helps(a) ? 1 : -1;
        return a.reps != b.reps ? b.reps.compareTo(a.reps) : a.compareOrder(b);
      });
    return [
      for (final tally in tallies)
        ExerciseVolume(
          exercise: tally.exercise,
          reps: tally.reps / _averaged,
          kg: tally.kg / _averaged,
          helps: helps(tally),
        ),
    ];
  }
}
