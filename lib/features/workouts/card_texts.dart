import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';

/// The two columns of an exercise on an open card: `4 × 8` and `62.5 kg`, in
/// the words of the wording table. With [topReps] the reps are a range.
({String sets, String weight}) exerciseColumns(
  List<SetEntry> sets,
  WeightUnit unit, {
  int? topReps,
}) {
  if (sets.isEmpty) return (sets: '', weight: '');
  sets = shownSets(sets);
  if (sets.any((set) => set.seconds > 0)) {
    return (sets: setsText(sets, unit, planned: true), weight: '');
  }
  if (sets.map((set) => weightText(set.kg, unit)).toSet().length > 1) {
    final top = sets.map((set) => set.kg).reduce((a, b) => a > b ? a : b);
    return (
      sets: countText(sets.length, 'set'),
      weight: 'up to ${weightText(top, unit)}',
    );
  }
  final bare = [
    for (final set in sets) SetEntry.strength(reps: set.reps, kg: 0),
  ];
  final kg = sets.first.kg;
  return (
    sets: setsText(bare, unit, topReps: topReps),
    weight: kg == 0 ? '' : weightText(kg, unit),
  );
}
