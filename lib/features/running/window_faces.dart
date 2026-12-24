import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/session.dart';
import 'break_face.dart';
import 'card_face.dart';
import 'cardio_face.dart';
import 'face_context.dart';
import 'strength_face.dart';

/// What the card holds for each exercise, and after the last one.
List<CardFace> windowFaces(
  FaceContext face,
  List<SessionExercise> exercises, {
  required RestTimer? rest,
  required VoidCallback onAdd,
  required VoidCallback onFinish,
}) => [
  for (final exercise in exercises) _faceOf(face, exercise, rest),
  if (exercises.isEmpty)
    emptyFace(face, onAdd: onAdd)
  else
    allDoneFace(face, onFinish: onFinish),
];

CardFace _faceOf(FaceContext face, SessionExercise exercise, RestTimer? rest) {
  final set = face.activeSet(exercise);
  final picked = set != null && face.pick?.setId == set.id;
  if (rest != null) {
    // The weight of the next set can be changed ahead.
    return picked && face.pick?.kind == ValueKind.weight
        ? pickFace(
            face,
            exercise,
            set,
            resting: BreakButtons(controller: face.controller),
          )
        : breakFace(face, exercise, rest);
  }
  if (exercise.exercise.kind == ExerciseKind.cardio) {
    return cardioFace(face, exercise);
  }
  return picked ? pickFace(face, exercise, set) : setsFace(face, exercise);
}
