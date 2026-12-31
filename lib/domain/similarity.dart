import 'dart:math';

import 'exercise.dart';

/// One exercise switched out for another during a workout.
// policy: allow-public-api what the order of replacements learns from.
class ExerciseSwitch {
  const ExerciseSwitch({
    required this.from,
    required this.to,
    required this.at,
  });
  final String from;
  final String to;
  final DateTime at;
}

/// In how many workouts an exercise was, and when last.
// policy: allow-public-api what the order of replacements knows of a habit.
typedef ExerciseUse = ({int count, DateTime last});

/// The same main muscle, which counts by far the most.
const _sameMain = 100.0;

/// All helping muscles in common, less in proportion. A third of the main one.
const _sameHelpers = 30.0;

/// The main muscle of one only helps in the other: related, but far less.
const _mainAmongHelpers = 15.0;

/// Much the same to set up, but it says little about what is trained.
const _sameEquipment = 8.0;

/// The same words in the name, less in proportion. Between exercises with the
/// same muscles the plain one comes before its variants.
const _sameName = 6.0;

/// Words that say what it is done with, which [_sameEquipment] and
/// [_seenEquipment] judge.
const _notTheMovement = {
  'bar',
  'barbell',
  'bodyweight',
  'cable',
  'dumbbell',
  'kettlebell',
  'machine',
  'rope',
  'smith',
  'with',
};

/// What each exercise further up with the same equipment takes off, so that
/// the first ones differ: often the bench or the machine is just taken. The
/// exercise that is replaced counts as the first.
const _seenEquipment = 9.0;
const _mostSeen = 2;

/// A habit, which decides between exercises that replace about as well.
const _oftenDone = 10.0;
const _oftenAt = 20;
const _latelyDone = 6.0;
const _latelyHalfLife = Duration(days: 60);

/// One switch stays below a same main muscle, so that alone it cannot lift an
/// unrelated exercise over a good one. Two or three recent ones can.
const _switchedFor = 85.0;

/// The other direction says a little about the pair as well.
const _switchedBack = 0.25;
const _switchHalfLife = Duration(days: 90);

/// All [others], the one that replaces [exercise] best first. What is known
/// about the muscles and the equipment counts, and what [switches] and [uses]
/// tell about the person. An exercise that shares no muscle only moves up by
/// real switches. Deleted exercises must not be among [others].
List<ExerciseInfo> rankedBySimilarity(
  ExerciseInfo exercise,
  Iterable<ExerciseInfo> others, {
  required DateTime now,
  Iterable<ExerciseSwitch> switches = const [],
  Map<String, ExerciseUse> uses = const {},
}) {
  final learned = <String, double>{};
  for (final made in switches) {
    final weight = _switchedFor * _faded(now, made.at, _switchHalfLife);
    if (made.from == exercise.id) {
      learned[made.to] = (learned[made.to] ?? 0) + weight;
    } else if (made.to == exercise.id) {
      learned[made.from] = (learned[made.from] ?? 0) + weight * _switchedBack;
    }
  }

  double indexOf(ExerciseInfo other) {
    var index = likeness(exercise, other);
    if (index > 0) {
      index +=
          _habit(uses[other.id], now) + _sameName * _alikeName(exercise, other);
    }
    return index + (learned[other.id] ?? 0);
  }

  final rated = [
    for (final other in others)
      if (other.id != exercise.id) (other: other, index: indexOf(other)),
  ];
  int count(ExerciseInfo other) => uses[other.id]?.count ?? 0;
  rated.sort((a, b) {
    var order = b.index.compareTo(a.index);
    if (order == 0) order = count(b.other).compareTo(count(a.other));
    return order != 0 ? order : a.other.name.compareTo(b.other.name);
  });
  return List.unmodifiable(_varied(exercise, rated));
}

typedef _Rated = ({ExerciseInfo other, double index});

/// [rated] with those for the same muscle in turns by their equipment, once for
/// the same part and once for the other parts, as [groupedByPart] shows them.
/// They share the places they had, so the others stay where they are.
List<ExerciseInfo> _varied(ExerciseInfo exercise, List<_Rated> rated) {
  bool hasMuscle(_Rated entry) =>
      exercise.main != null && entry.other.main == exercise.main;
  bool hasPart(_Rated entry) => entry.other.part == exercise.part;
  final muscle = rated.where(hasMuscle);
  final part = _inTurns(exercise, muscle.where(hasPart)).iterator;
  final rest = _inTurns(
    exercise,
    muscle.where((entry) => !hasPart(entry)),
  ).iterator;
  ExerciseInfo next(Iterator<ExerciseInfo> group) =>
      (group..moveNext()).current;
  return [
    for (final entry in rated)
      if (hasMuscle(entry)) next(hasPart(entry) ? part : rest) else entry.other,
  ];
}

/// Each time the best one left, less for equipment that came before.
List<ExerciseInfo> _inTurns(ExerciseInfo exercise, Iterable<_Rated> group) {
  final waiting = group.toList();
  final seen = {exercise.equipment: 1};
  double left(_Rated entry) =>
      entry.index -
      _seenEquipment * min(seen[entry.other.equipment] ?? 0, _mostSeen);

  final order = <ExerciseInfo>[];
  while (waiting.isNotEmpty) {
    // The first of equals, as they are in order.
    final best = waiting.reduce((a, b) => left(b) > left(a) ? b : a);
    waiting.remove(best);
    order.add(best.other);
    seen.update(best.other.equipment, (count) => count + 1, ifAbsent: () => 1);
  }
  return order;
}

/// How many words of the movement two names share, from 0 to 1.
double _alikeName(ExerciseInfo a, ExerciseInfo b) {
  final mine = _movement(a.name);
  final theirs = _movement(b.name);
  final all = mine.union(theirs).length;
  return all == 0 ? 0 : mine.intersection(theirs).length / all;
}

Set<String> _movement(String name) => {
  for (final word in name.toLowerCase().split(RegExp('[^a-z]+')))
    if (word.isNotEmpty && !_notTheMovement.contains(word)) word,
};

/// [ranked] in three groups for an exercise with a part, each in the order it
/// had: the same part first, then the same muscle, then the rest.
({
  List<ExerciseInfo> samePart,
  List<ExerciseInfo> sameMuscle,
  List<ExerciseInfo> others,
})
groupedByPart(ExerciseInfo exercise, Iterable<ExerciseInfo> ranked) {
  final samePart = <ExerciseInfo>[];
  final sameMuscle = <ExerciseInfo>[];
  final others = <ExerciseInfo>[];
  for (final other in ranked) {
    final group = other.main != exercise.main
        ? others
        : (other.part == exercise.part ? samePart : sameMuscle);
    group.add(other);
  }
  return (samePart: samePart, sameMuscle: sameMuscle, others: others);
}

/// How alike two exercises are by muscles and equipment, 0 when they share
/// nothing. Cardio is only like cardio.
// policy: allow-public-api what a new exercise learns from.
double likeness(ExerciseInfo a, ExerciseInfo b) {
  final cardio = a.kind == ExerciseKind.cardio;
  if (cardio != (b.kind == ExerciseKind.cardio)) return 0;
  var score = cardio || a.main != null && a.main == b.main ? _sameMain : 0.0;
  final mine = a.helpers.toSet();
  final theirs = b.helpers.toSet();
  final all = mine.union(theirs).length;
  if (all > 0) score += _sameHelpers * mine.intersection(theirs).length / all;
  if (theirs.contains(a.main)) score += _mainAmongHelpers;
  if (mine.contains(b.main)) score += _mainAmongHelpers;
  if (score > 0 && a.equipment == b.equipment) score += _sameEquipment;
  return score;
}

double _habit(ExerciseUse? use, DateTime now) => use == null
    ? 0
    : _oftenDone * min(use.count, _oftenAt) / _oftenAt +
          _latelyDone * _faded(now, use.last, _latelyHalfLife);

/// 1 now, half after [halfLife]. A time ahead of the clock counts as now.
double _faded(DateTime now, DateTime then, Duration halfLife) {
  final age = now.difference(then);
  if (age.isNegative) return 1;
  return pow(0.5, age.inSeconds / halfLife.inSeconds).toDouble();
}
