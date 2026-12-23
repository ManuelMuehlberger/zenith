import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/insights.dart';
import '../domain/muscle.dart';
import '../domain/plan.dart';
import 'sample_data.dart';

/// Days since [date], by the calendar.
// policy: allow-public-api shared by the sample reports.
int daysAgo(DateTime date, DateTime today) => DateTime.utc(
  today.year,
  today.month,
  today.day,
).difference(DateTime.utc(date.year, date.month, date.day)).inDays;

double _oneRepMax(SetEntry set) => set.kg * (1 + set.reps / 30);

/// The workouts with one exercise, oldest first.
List<(PastWorkout, PastExercise)> _sessions(SampleData data, String id) => [
  for (final workout in data.history.reversed)
    for (final exercise in workout.exercises)
      if (exercise.exercise.id == id && exercise.sets.isNotEmpty)
        (workout, exercise),
];

SetEntry _best(List<SetEntry> sets) =>
    sets.reduce((a, b) => _oneRepMax(b) > _oneRepMax(a) ? b : a);

/// The sets of one block and muscle, as count and as kg.
class _Sum {
  double sets = 0;
  double kg = 0;

  void add(SetEntry set, double share) {
    sets += share;
    kg += share * set.reps * set.kg;
  }

  double of(VolumeUnit unit) => unit == VolumeUnit.sets ? sets : kg;
}

double _share(ExerciseInfo exercise, Muscle? muscle) {
  if (muscle == null || exercise.main == muscle) return 1;
  return exercise.helpers.contains(muscle) ? .5 : 0;
}

/// 18 rolling 7-day blocks of a muscle, oldest first.
List<_Sum> _blocks(SampleData data, Muscle? muscle) {
  final blocks = List.generate(18, (_) => _Sum());
  for (final workout in data.history) {
    final index = 17 - daysAgo(workout.startedAt, data.today) ~/ 7;
    if (index < 0 || index > 17) continue;
    for (final exercise in workout.exercises) {
      if (exercise.exercise.kind == ExerciseKind.cardio) continue;
      final share = _share(exercise.exercise, muscle);
      if (share == 0) continue;
      for (final set in exercise.sets) {
        blocks[index].add(set, share);
      }
    }
  }
  return blocks;
}

VolumeAmount _amount(
  SampleData data,
  Map<String, dynamic>? expected,
  VolumeUnit unit,
  Muscle? muscle,
  (int, int) span,
) {
  final shown = _blocks(data, muscle).sublist(span.$1, span.$2);
  final value =
      shown.fold(0.0, (sum, block) => sum + block.of(unit)) / shown.length;
  final label = muscle?.label ?? 'All';
  final suffix = unit == VolumeUnit.sets ? 'Sets' : 'Kg';
  final usual = expected?['usual$suffix']?[label] as List?;
  if (usual == null) {
    return VolumeAmount(value: value, verdict: UsualVerdict.noComparison);
  }
  final word = expected!['word'][label] as String;
  return VolumeAmount(
    value: value,
    usual: UsualRange(
      (usual[0] as num).toDouble(),
      (usual[1] as num).toDouble(),
    ),
    verdict: switch (word) {
      'More than usual' => UsualVerdict.more,
      'Less than usual' => UsualVerdict.less,
      _ => UsualVerdict.usual,
    },
  );
}

/// The exercises trained in the shown blocks, most first.
List<ExerciseVolume> _trained(
  SampleData data,
  Muscle? muscle,
  (int, int) span,
) {
  final sums = <String, _Sum>{};
  final infos = <String, ExerciseInfo>{};
  for (final workout in data.history) {
    final index = 17 - daysAgo(workout.startedAt, data.today) ~/ 7;
    if (index < span.$1 || index >= span.$2) continue;
    for (final exercise in workout.exercises) {
      final info = exercise.exercise;
      final share = _share(info, muscle);
      if (info.kind == ExerciseKind.cardio || share == 0) continue;
      infos[info.id] = info;
      final sum = sums.putIfAbsent(info.id, _Sum.new);
      for (final set in exercise.sets) {
        sum.add(set, share);
      }
    }
  }
  final weeks = span.$2 - span.$1;
  final result = [
    for (final MapEntry(key: id, value: sum) in sums.entries)
      ExerciseVolume(
        exercise: infos[id]!,
        sets: sum.sets / weeks,
        kg: sum.kg / weeks,
        helps: muscle != null && infos[id]!.main != muscle,
      ),
  ]..sort((a, b) => b.sets.compareTo(a.sets));
  return List.unmodifiable(result);
}

// policy: allow-public-api the volume of the sample insights.
VolumeReport sampleVolume(
  SampleData data,
  Map<String, dynamic>? expected, {
  required Timeframe frame,
  required VolumeUnit unit,
  Muscle? muscle,
  int? block,
}) {
  final span = block == null ? (18 - frame.blocks, 18) : (block, block + 1);
  final today = data.today;
  DateTime day(int ago) => DateTime(today.year, today.month, today.day - ago);
  return VolumeReport(
    unit: unit,
    muscle: muscle,
    total: _amount(data, expected, unit, muscle, span),
    byMuscle: Map.unmodifiable({
      for (final group in Muscle.values)
        group: _amount(data, expected, unit, group, span),
    }),
    blocks: List.unmodifiable([
      for (final (index, sum) in _blocks(data, muscle).indexed)
        VolumeBlock(
          from: day((17 - index) * 7 + 6),
          to: day((17 - index) * 7),
          value: sum.of(unit),
          inFrame: index >= 18 - frame.blocks,
        ),
    ]),
    exercises: _trained(data, muscle, span),
  );
}

/// One exercise over a timeframe. Null without any weighted set.
ExerciseStrength? _strengthOf(
  SampleData data,
  ExerciseInfo exercise,
  Timeframe frame,
  Map<String, dynamic>? expected,
) {
  final values = [
    for (final (workout, past) in _sessions(data, exercise.id))
      if (_best(past.sets).kg > 0)
        (workout.startedAt, _oneRepMax(_best(past.sets))),
  ];
  if (values.isEmpty) return null;

  final first = values.first.$2;
  final from = values
      .lastWhere(
        (v) => daysAgo(v.$1, data.today) >= frame.blocks * 7,
        orElse: () => values.first,
      )
      .$2;
  final to = values.last.$2;
  final known = (expected?['exercises'] as List?)
      ?.where((e) => e['name'] == exercise.name)
      .firstOrNull;
  final gain = values.length < 2 ? null : (to / from - 1) * 100;
  return ExerciseStrength(
    exercise: exercise,
    points: List.unmodifiable([
      for (final (date, value) in values)
        StrengthPoint(date: date, percent: (value / first - 1) * 100),
    ]),
    fromKg: (known?['from'] as num?)?.toDouble() ?? from,
    toKg: (known?['to'] as num?)?.toDouble() ?? to,
    gainPercent: (known?['gainPercent'] as num?)?.toDouble() ?? gain,
  );
}

/// The average of all curves on each day. Each keeps its last value.
List<StrengthPoint> _together(List<ExerciseStrength> exercises) {
  final dates = {
    for (final exercise in exercises)
      for (final point in exercise.points) point.date,
  }.toList()..sort();
  return List.unmodifiable([
    for (final date in dates)
      StrengthPoint(date: date, percent: _averageOn(exercises, date)),
  ]);
}

double _averageOn(List<ExerciseStrength> exercises, DateTime date) {
  final values = [
    for (final exercise in exercises)
      ?exercise.points
          .where((point) => !point.date.isAfter(date))
          .lastOrNull
          ?.percent,
  ];
  return values.fold(0.0, (sum, value) => sum + value) / values.length;
}

double? _overallGain(
  Map<String, dynamic>? expected,
  Muscle? muscle,
  List<ExerciseStrength> exercises,
) {
  final known = expected?['strengthGainPercent']?[muscle?.label ?? 'All'];
  if (known is num) return known.toDouble();
  if (known is Map) {
    return double.parse((known['shown'] as String).replaceAll('%', ''));
  }
  final gains = [for (final exercise in exercises) ?exercise.gainPercent];
  if (gains.isEmpty) return null;
  return gains.fold(0.0, (sum, gain) => sum + gain) / gains.length;
}

// policy: allow-public-api the strength of the sample insights.
StrengthReport sampleStrength(
  SampleData data,
  Map<String, dynamic>? expected, {
  required Timeframe frame,
  Muscle? muscle,
}) {
  final all = [
    for (final exercise in data.exercises)
      ?_strengthOf(data, exercise, frame, expected),
  ];
  final shown = [
    for (final strength in all)
      if (muscle == null || strength.exercise.main == muscle) strength,
  ]..sort((a, b) => (b.gainPercent ?? -1e9).compareTo(a.gainPercent ?? -1e9));
  return StrengthReport(
    muscle: muscle,
    exercises: List.unmodifiable(shown),
    together: _together(shown),
    gainPercent: _overallGain(expected, muscle, shown),
    musclesWithData: Set.unmodifiable({
      for (final strength in all)
        if (strength.gainPercent != null) ?strength.exercise.main,
    }),
  );
}

// policy: allow-public-api one exercise of the sample insights.
ExerciseReport sampleExercise(SampleData data, String id, Timeframe frame) {
  final sessions = List<ExerciseSession>.unmodifiable([
    for (final (workout, past) in _sessions(data, id))
      ExerciseSession(
        workout: workout,
        sets: past.sets,
        best: _best(past.sets),
        oneRepMaxKg: _oneRepMax(_best(past.sets)),
        inFrame: daysAgo(workout.startedAt, data.today) < frame.blocks * 7,
      ),
  ]);
  final exercise = data.exercises.firstWhere((e) => e.id == id);
  if (sessions.isEmpty) {
    return ExerciseReport(exercise: exercise, sessions: sessions);
  }

  final before = sessions.lastWhere(
    (s) => !s.inFrame,
    orElse: () => sessions.first,
  );
  return ExerciseReport(
    exercise: exercise,
    sessions: sessions,
    gainKg: sessions.length < 2
        ? null
        : sessions.last.oneRepMaxKg - before.oneRepMaxKg,
    bestKg: sessions
        .expand((s) => s.sets)
        .fold<double>(0, (best, set) => set.kg > best ? set.kg : best),
  );
}
