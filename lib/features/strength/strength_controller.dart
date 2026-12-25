import 'package:flutter/foundation.dart';

import '../../domain/muscle.dart';

/// What the strength page is showing: the muscle, one exercise alone, only the
/// average, and waves or figure.
class StrengthController extends ChangeNotifier {
  StrengthController({Muscle? muscle}) : _muscle = muscle;

  Muscle? _muscle;
  String? _picked;
  var _overallOnly = false;
  var _figure = false;

  Muscle? get muscle => _muscle;

  /// The id of the exercise that is shown alone.
  String? get picked => _picked;

  /// The waves are faded and only the hill stays.
  bool get overallOnly => _overallOnly;

  /// The body figure in place of the waves.
  bool get figure => _figure;

  void showMuscle(Muscle? muscle) {
    _muscle = muscle;
    _picked = null;
    _overallOnly = false;
    notifyListeners();
  }

  /// A second tap on a muscle of the figure clears it.
  void toggleMuscle(Muscle muscle) =>
      showMuscle(_muscle == muscle ? null : muscle);

  /// Shows one exercise alone, a second time everything comes back.
  void toggleExercise(String id) {
    _picked = _picked == id ? null : id;
    _overallOnly = false;
    _figure = false;
    notifyListeners();
  }

  void close() {
    _picked = null;
    notifyListeners();
  }

  void toggleOverall() {
    _overallOnly = !_overallOnly;
    _picked = null;
    notifyListeners();
  }

  void toggleFigure() {
    _figure = !_figure;
    notifyListeners();
  }
}
