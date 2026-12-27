import '../../domain/muscle.dart';
import '../../domain/strength_rings.dart';
import '../../domain/wording.dart';
import '../../ui/charts.dart';

/// The big words of the card and the small ones below them.
typedef RingHeadline = ({String value, String note});

/// For all muscles, or for [muscle] alone.
RingHeadline ringHeadline(StrengthRings data, [Muscle? muscle]) {
  final done = data.exercises.any(
    (e) => muscle == null || e.exercise.main == muscle,
  );
  final about = muscle == null ? '' : '${muscle.label}, ';
  if (!done) return _withoutWeight(data, muscle, about);
  if (data.isFirst) {
    return (
      value: 'Your start',
      note: muscle?.label ?? 'more rings will grow around it',
    );
  }
  final gain = data.gainPercent(muscle);
  return gain == null
      ? (value: 'New', note: '${about}nothing to compare yet')
      : (value: percentText(gain), note: '${about}against the last 8 weeks');
}

/// Nothing with weight: not trained at all, or only without weight.
RingHeadline _withoutWeight(StrengthRings data, Muscle? muscle, String about) {
  final trained = data.muscles.any(
    (m) => m.trained && (muscle == null || m.muscle == muscle),
  );
  if (!trained) return (value: 'Not trained', note: '${about}last 7 days');
  return (
    value: 'Trained',
    note: muscle == null
        ? 'without weight, last 7 days'
        : '${about}without weight',
  );
}

/// `Chest, plus 4%, new best` or `Core, not trained`.
String ringLabel(StrengthRings data, Muscle muscle) {
  final ring = data.muscles.firstWhere((m) => m.muscle == muscle);
  final name = muscle.label;
  if (!ring.trained) return '$name, not trained';
  final gain = data.isFirst ? null : data.gainPercent(muscle);
  final change = gain == null
      ? 'trained'
      : percentText(
          gain,
        ).replaceFirst('+', 'plus ').replaceFirst('−', 'minus ').toLowerCase();
  return [
    name,
    change,
    if (ring.dot == RingDot.newBest) 'new best',
    if (ring.dot == RingDot.greatJump) 'great jump',
  ].join(', ');
}

/// The place of [muscle] around the rings.
int? ringPlace(Muscle? muscle) =>
    muscle == null ? null : ringMuscles.indexOf(muscle);
