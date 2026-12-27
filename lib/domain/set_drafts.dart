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

  static bool _same(SetEntry? a, SetEntry? b) =>
      a?.reps == b?.reps &&
      a?.kg == b?.kg &&
      a?.seconds == b?.seconds &&
      a?.level == b?.level;
}
