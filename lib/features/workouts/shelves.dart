import '../../domain/plan.dart';

/// A folder with its workouts.
typedef Shelf = ({PlanFolder folder, List<WorkoutPlan> plans});

/// The workouts outside of folders, and the folders.
typedef Shelves = ({List<WorkoutPlan> loose, List<Shelf> folders});

/// A new place for a workout or a folder.
sealed class Move {
  const Move(this.id, this.before);
  final String id;

  /// What it goes before, null for the end.
  final String? before;
}

class PlanMove extends Move {
  const PlanMove(super.id, super.before, {this.folderId});

  /// Null outside of folders.
  final String? folderId;
}

class FolderMove extends Move {
  const FolderMove(super.id, super.before);
}

/// Everything in the order it is listed. [move] is one that is not stored yet.
/// Once it is stored it changes nothing.
Shelves shelvesOf(
  List<WorkoutPlan> plans,
  List<PlanFolder> folders, [
  Move? move,
]) {
  final listed = move is FolderMove
      ? _moved(folders, move, (folder) => folder.id)
      : folders;
  final known = {for (final folder in folders) folder.id};
  final target = move is PlanMove ? move.folderId : null;
  final goes = known.contains(target) ? target : null;
  List<WorkoutPlan> inside(String? id) {
    final own = [
      for (final plan in plans)
        if ((known.contains(plan.folderId) ? plan.folderId : null) == id ||
            move is PlanMove && plan.id == move.id && id == goes)
          plan,
    ];
    if (move is! PlanMove) return own;
    if (id != goes) return own..removeWhere((plan) => plan.id == move.id);
    return _moved(own, move, (plan) => plan.id);
  }

  return (
    loose: inside(null),
    folders: [
      for (final folder in listed) (folder: folder, plans: inside(folder.id)),
    ],
  );
}

List<T> _moved<T>(List<T> items, Move move, String Function(T item) idOf) {
  final from = items.indexWhere((item) => idOf(item) == move.id);
  if (from < 0) return items;
  final order = [...items];
  final moved = order.removeAt(from);
  final to = order.indexWhere((item) => idOf(item) == move.before);
  return order..insert(to < 0 ? order.length : to, moved);
}
