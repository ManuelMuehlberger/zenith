import 'plan.dart';

// What a warm-up or a wind-down is, and what of them counts. Everything that
// reads sets asks here.

/// The kind of a strength set, in the order it is chosen from. Cardio has only
/// [normal] ones. The names are stored.
// policy: allow-public-api named wherever a set is shown or stored.
enum SetKind {
  warmUp('Warm-up'),
  normal('Set'),
  windDown('Wind-down');

  const SetKind(this.label);
  final String label;

  /// Whether it is among the number of sets, the volume of a muscle, the weight
  /// lifted and the pieces of a cover.
  bool get isCounted => this != warmUp;

  /// Whether it says how strong someone is: estimated max, strength pages, new
  /// bests, great jumps, medals for a weight, "Best 80 kg" and the weight an
  /// exercise starts with.
  bool get isMeasured => this == normal;

  /// What is stored, [normal] for nothing and for a name not known.
  static SetKind read(Object? name) => values.asNameMap()[name] ?? normal;
}

/// The sets that count, see [SetKind.isCounted].
List<SetEntry> countedSets(Iterable<SetEntry> sets) => [
  for (final set in sets)
    if (set.kind.isCounted) set,
];

/// The reps of [sets] together.
int repsOf(Iterable<SetEntry> sets) =>
    sets.fold(0, (sum, set) => sum + set.reps);

/// The sets that are measured, see [SetKind.isMeasured].
List<SetEntry> measuredSets(Iterable<SetEntry> sets) => [
  for (final set in sets)
    if (set.kind.isMeasured) set,
];

/// What a short text such as `4 × 8, 80 kg` is about: the normal sets. Without
/// one it is about what counts, and with warm-ups alone about those.
List<SetEntry> shownSets(List<SetEntry> sets) {
  final normal = measuredSets(sets);
  if (normal.isNotEmpty) return normal;
  final counted = countedSets(sets);
  return counted.isEmpty ? sets : counted;
}

/// Which one of its kind the set at [index] is, from 1.
int setNumber(List<SetKind> kinds, int index) =>
    kinds.take(index + 1).where((kind) => kind == kinds[index]).length;

/// `Set 2`, `Warm-up`, or `Warm-up 2` where there are several.
String setName(List<SetKind> kinds, int index) {
  final kind = kinds[index];
  final alone = kinds.where((other) => other == kind).length == 1;
  return kind != SetKind.normal && alone
      ? kind.label
      : '${kind.label} ${setNumber(kinds, index)}';
}

/// `Set 2 of 4`, `Warm-up` or `Wind-down`.
String setPlace(List<SetKind> kinds, int index) {
  final kind = kinds[index];
  if (kind != SetKind.normal) return kind.label;
  final normal = kinds.where((other) => other == SetKind.normal).length;
  return 'Set ${setNumber(kinds, index)} of $normal';
}

/// What the button of the set at [index] is about: `set 2`, `warm-up` or
/// `wind-down`.
String setWords(List<SetKind> kinds, int index) =>
    kinds[index] == SetKind.normal
    ? 'set ${setNumber(kinds, index)}'
    : kinds[index].label.toLowerCase();

/// The set of [last] that goes with the one at [index]: of the same kind, and
/// as many of that kind before it. Null if there was none.
SetEntry? sameSetOf(List<SetEntry> last, List<SetKind> kinds, int index) => last
    .where((set) => set.kind == kinds[index])
    .elementAtOrNull(setNumber(kinds, index) - 1);

/// Where a further normal set goes: after the last normal one, else before the
/// first wind-down.
int placeOfNewSet(List<SetKind> kinds) {
  final last = kinds.lastIndexOf(SetKind.normal);
  if (last >= 0) return last + 1;
  final windDown = kinds.indexOf(SetKind.windDown);
  return windDown < 0 ? kinds.length : windDown;
}

/// Where a set of [kind] joins an exercise of a running workout, which holds
/// sets of [kinds], [open] where not logged: a further normal one as
/// [placeOfNewSet], a warm-up before the first open normal set, else before the
/// first open one, a wind-down at the end.
int placeOfAddedSet(
  List<SetKind> kinds,
  SetKind kind, {
  required List<bool> open,
}) {
  if (kind == SetKind.normal) return placeOfNewSet(kinds);
  if (kind == SetKind.windDown) return kinds.length;
  for (var i = 0; i < kinds.length; i++) {
    if (open[i] && kinds[i] == SetKind.normal) return i;
  }
  final first = open.indexOf(true);
  return first < 0 ? kinds.length : first;
}

/// [sets] with one more normal set, like the last normal one. Without any it is
/// like [fallback].
List<SetEntry> withNewSet(List<SetEntry> sets, {required SetEntry fallback}) {
  final kinds = [for (final set in sets) set.kind];
  final like = measuredSets(sets).lastOrNull ?? sets.lastOrNull ?? fallback;
  return List.unmodifiable(
    [...sets]
      ..insert(placeOfNewSet(kinds), like.copyWith(kind: SetKind.normal)),
  );
}
