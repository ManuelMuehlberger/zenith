import 'calendar.dart';
import 'history.dart';
import 'muscle.dart';

// Pure functions, no clock and no store.

/// How much of a body the Volume tile of Home shows (VO9): both sides whole,
/// or one side of the upper body or of the legs, close.
enum VolumeView { whole, front, back, legs, legsBack }

/// What the Volume tile shows. [partSets] are the sets of the last 7 days whose
/// main muscle is in the part shown, 0 for the whole body.
typedef VolumeFocus = ({VolumeView view, int partSets});

const VolumeFocus wholeBody = (view: VolumeView.whole, partSets: 0);

const _legs = {Muscle.quads, Muscle.hamstrings, Muscle.glutes, Muscle.calves};

/// The muscles of each side. Shoulders and forearms are seen from both and
/// count for none.
const _front = {Muscle.chest, Muscle.biceps, Muscle.core, Muscle.quads};
const _back = {
  Muscle.back,
  Muscle.triceps,
  Muscle.hamstrings,
  Muscle.glutes,
  Muscle.calves,
};

/// How much of a day has to be in one part for a close view, in tenths.
const _closeTenths = 7;

/// The view follows the latest day with strength sets within the last 7 days
/// (VO9). Its sets count by main muscle, as VO1 counts them.
VolumeFocus volumeFocus(List<PastWorkout> history, DateTime today) {
  final days = <int, Map<Muscle, int>>{};
  for (final workout in history) {
    final age = daysBetween(workout.startedAt, today);
    if (age < 0 || age >= 7) continue;
    for (final done in workout.exercises) {
      // Cardio has no main muscle.
      final muscle = done.exercise.main;
      if (muscle == null || done.sets.isEmpty) continue;
      final day = days.putIfAbsent(age, () => {});
      day[muscle] = (day[muscle] ?? 0) + done.sets.length;
    }
  }
  if (days.isEmpty) return wholeBody;
  final latest = days[days.keys.reduce((a, b) => a < b ? a : b)]!;
  final all = _sets(latest, (_) => true);
  final isLegs = _sets(latest, _legs.contains) * 10 >= all * _closeTenths;
  final isUpper =
      _sets(latest, (m) => !_legs.contains(m)) * 10 >= all * _closeTenths;
  if (!isLegs && !isUpper) return wholeBody;
  bool inPart(Muscle muscle) => _legs.contains(muscle) == isLegs;
  final isBack =
      _sets(latest, (m) => inPart(m) && _back.contains(m)) >
      _sets(latest, (m) => inPart(m) && _front.contains(m));
  final view = switch ((isLegs, isBack)) {
    (false, false) => VolumeView.front,
    (false, true) => VolumeView.back,
    (true, false) => VolumeView.legs,
    (true, true) => VolumeView.legsBack,
  };
  return (
    view: view,
    partSets: days.values.fold(0, (sum, day) => sum + _sets(day, inPart)),
  );
}

int _sets(Map<Muscle, int> day, bool Function(Muscle muscle) counts) => day
    .entries
    .where((entry) => counts(entry.key))
    .fold(0, (sum, entry) => sum + entry.value);
