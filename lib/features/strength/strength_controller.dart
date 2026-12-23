import 'package:flutter/foundation.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';

/// What the strength page is showing: the filter, one curve or all of them,
/// and the exercise that stands out.
class StrengthController extends ChangeNotifier {
  StrengthController({Muscle? muscle}) : _muscle = muscle;

  Muscle? _muscle;
  var _split = false;
  String? _chosen;

  Muscle? get muscle => _muscle;
  bool get split => _split;

  /// The exercise that stands out, else the one with the largest gain.
  ExerciseStrength? chosenOf(StrengthReport report) {
    final exercises = report.exercises;
    for (final strength in exercises) {
      if (strength.exercise.id == _chosen) return strength;
    }
    return exercises.isEmpty ? null : exercises.first;
  }

  void showMuscle(Muscle? muscle) {
    _muscle = muscle;
    _chosen = null;
    notifyListeners();
  }

  /// A second tap on a muscle of the figure clears it.
  void toggleMuscle(Muscle muscle) =>
      showMuscle(_muscle == muscle ? null : muscle);

  void showSplit(bool split) {
    _split = split;
    notifyListeners();
  }

  void choose(String exerciseId) {
    _chosen = exerciseId;
    notifyListeners();
  }
}
