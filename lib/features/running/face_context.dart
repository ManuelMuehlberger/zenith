import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import 'card_sizes.dart';
import 'new_best.dart';
import 'running_controller.dart';

/// What a sheet of the workout page changes.
enum ValueKind { weight, reps, level }

/// The open sheet: one value of one set.
class ValuePick {
  const ValuePick({
    required this.exerciseId,
    required this.setId,
    required this.kind,
  });
  final String exerciseId;
  final String setId;
  final ValueKind kind;
}

/// The set whose row is open: a coming one, which then has fields, or the one
/// with the fields, which then has the small line. [up] and [logged] are how
/// it was when it was opened.
typedef OpenRow = ({String setId, bool up, bool logged});

/// What the faces of the card are built from.
class FaceContext {
  const FaceContext({
    required this.controller,
    required this.sizes,
    required this.room,
    required this.pick,
    required this.onPick,
    required this.onOptions,
    required this.onOpen,
    required this.unfolded,
    required this.onUnfold,
    required this.onToggle,
    required this.onClose,
    required this.onRemove,
    required this.onAddSet,
    this.open,
    this.best,
  });
  final RunningController controller;
  final CardSizes sizes;

  /// The height the card may have.
  final double room;

  /// Null while no sheet is open.
  final ValuePick? pick;
  final ValueChanged<ValuePick> onPick;
  final ValueChanged<String> onOptions;

  /// Opens the page of the exercise of this id in the workout.
  final ValueChanged<String> onOpen;

  /// The exercises whose folded sets were opened.
  final Set<String> unfolded;
  final ValueChanged<String> onUnfold;

  /// The id of the set whose row is open.
  final String? open;
  final void Function(SessionExercise, SessionSet) onToggle;

  /// Closes the open row.
  final VoidCallback onClose;

  /// Removes the set of this id from the exercise of this id.
  final void Function(String exerciseId, String setId) onRemove;

  /// Adds a set to the exercise of this id and opens it.
  final ValueChanged<String> onAddSet;

  /// The new best of the running break.
  final BreakBest? best;

  /// The set that has the fields: the corrected one, else the first open one,
  /// else the last one, which can then be corrected.
  SessionSet? activeSet(SessionExercise exercise) =>
      controller.activeSet(exercise) ?? exercise.sets.lastOrNull;

  /// An explicit correction still needs a way back to the next open set.
  bool needsButton(SessionExercise exercise, SessionSet set) =>
      set.logged == null ||
      controller.correctingIn(exercise) != null ||
      controller.session.draftOf(set) != null;

  /// How [set] would be opened now.
  OpenRow rowOf(SessionExercise exercise, SessionSet set) => (
    setId: set.id,
    up: activeSet(exercise)?.id == set.id,
    logged: set.logged != null,
  );

  bool picks(SessionSet set, ValueKind kind) =>
      pick?.setId == set.id && pick?.kind == kind;
}
