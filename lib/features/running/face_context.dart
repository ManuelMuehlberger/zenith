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

  /// The new best of the running break.
  final BreakBest? best;

  /// The set that has the fields: the corrected one, else the first open one,
  /// else the last one, which can then be corrected.
  SessionSet? activeSet(SessionExercise exercise) =>
      controller.activeSet(exercise) ?? exercise.sets.lastOrNull;

  bool picks(SessionSet set, ValueKind kind) =>
      pick?.setId == set.id && pick?.kind == kind;
}
