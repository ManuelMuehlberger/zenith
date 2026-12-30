import 'plan.dart';
import 'session.dart';

/// Values that were changed for a set and not logged yet. One holds as long as
/// the set stays as it was then: a changed plan or a logged set drops it.
// policy: allow-public-api what both session stores keep in memory.
class SetDrafts {
  final Map<String, ({SessionSet over, SetEntry entry})> _drafts = {};

  SetEntry? of(SessionSet set) {
    final draft = _drafts[set.id];
    if (draft == null) return null;
    final over = draft.over;
    final same =
        _same(over.planned, set.planned) && _same(over.logged, set.logged);
    return same ? draft.entry : null;
  }

  /// Null forgets the values of [set].
  void keep(SessionSet set, SetEntry? entry) {
    if (entry == null || _same(entry, set.logged)) {
      _drafts.remove(set.id);
    } else {
      _drafts[set.id] = (over: set, entry: entry);
    }
  }

  /// For an exercise that leaves the workout.
  void drop(Iterable<SessionSet> sets) {
    for (final set in sets) {
      _drafts.remove(set.id);
    }
  }

  void clear() => _drafts.clear();

  /// Those of sets that are not logged, to be kept over a restart. A logged set
  /// that is corrected takes nothing over.
  Map<String, dynamic> toJson() => {
    for (final MapEntry(:key, :value) in _drafts.entries)
      if (value.over.logged == null)
        key: [_values(value.over.planned), _values(value.entry)],
  };

  /// Takes up what [toJson] gave. A set that meanwhile is logged, planned
  /// otherwise or gone takes none of it.
  void restore(Map<String, dynamic> kept, Iterable<SessionSet> sets) {
    for (final set in sets) {
      if (kept[set.id] case [final List over, final List entry]) {
        if (set.logged != null || !_same(_entry(over), set.planned)) continue;
        _drafts[set.id] = (over: set, entry: _entry(entry));
      }
    }
  }

  static List<Object> _values(SetEntry entry) => [
    entry.reps,
    entry.kg,
    entry.seconds,
    entry.level,
    entry.kind.name,
  ];

  static SetEntry _entry(List values) => SetEntry(
    reps: values[0] as int,
    kg: (values[1] as num).toDouble(),
    seconds: values[2] as int,
    level: values[3] as int,
    kind: SetKind.values.byName(values[4] as String),
  );

  static bool _same(SetEntry? a, SetEntry? b) =>
      a?.reps == b?.reps &&
      a?.kg == b?.kg &&
      a?.seconds == b?.seconds &&
      a?.level == b?.level;
}
