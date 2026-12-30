import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/session.dart';
import 'break_face.dart';
import 'card_face.dart';
import 'card_sizes.dart';
import 'cardio_face.dart';
import 'face_context.dart';
import 'running_controller.dart';
import 'strength_face.dart';

/// What the card holds for each exercise, and after the last one.
List<CardFace> windowFaces(
  FaceContext face,
  List<SessionExercise> exercises, {
  required RestTimer? rest,
  required String? restId,
  required VoidCallback onAdd,
  required VoidCallback onFinish,
}) => [
  for (final exercise in exercises)
    _faceOf(face, exercise, exercise.id == restId ? rest : null),
  if (exercises.isEmpty)
    emptyFace(face, onAdd: onAdd)
  else
    allDoneFace(face, onFinish: onFinish),
];

/// The least height of the card of [exercise] that shows its open set whole.
double leastCard(
  CardSizes sizes,
  RunningController controller,
  SessionExercise exercise,
) => exercise.exercise.kind == ExerciseKind.cardio
    ? leastCardioCard(sizes, controller, exercise)
    : leastSetsCard(sizes, controller, exercise);

CardFace _faceOf(FaceContext face, SessionExercise exercise, RestTimer? rest) {
  final up = face.controller.activeSet(exercise);
  // The set of the open sheet, which can be a coming one.
  final set = exercise.sets.where((s) => s.id == face.pick?.setId).firstOrNull;
  if (rest != null) {
    // The weight of the next set can be changed ahead.
    return set != null &&
            set.id == up?.id &&
            face.pick?.kind == ValueKind.weight
        ? pickFace(face, exercise, set)
        : breakFace(face, exercise, rest);
  }
  if (exercise.exercise.kind == ExerciseKind.cardio) {
    return cardioFace(face, exercise);
  }
  return set != null ? pickFace(face, exercise, set) : setsFace(face, exercise);
}
