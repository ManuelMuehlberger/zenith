import 'package:flutter/foundation.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';

const _onFront = {Muscle.chest, Muscle.core, Muscle.biceps, Muscle.quads};
const _onBack = {Muscle.back, Muscle.triceps, Muscle.hamstrings, Muscle.glutes};

/// What the volume page is showing: the unit, the filter, the chosen week and
/// the side of the figure.
class VolumeController extends ChangeNotifier {
  VolumeController({Muscle? muscle}) : _muscle = muscle {
    _face(muscle);
  }

  Muscle? _muscle;
  int? _block;
  var _unit = VolumeUnit.sets;
  var _side = FigureSide.front;

  Muscle? get muscle => _muscle;

  /// 0 is the oldest week of the chart. Null is the whole timeframe.
  int? get block => _block;
  VolumeUnit get unit => _unit;
  FigureSide get side => _side;

  /// A row may name a muscle that cannot be seen, so the figure turns to it.
  void chooseRow(Muscle muscle) {
    _toggle(muscle);
    if (_muscle != null) _face(muscle);
    notifyListeners();
  }

  /// A tapped muscle is in sight already, so the figure stays.
  void chooseOnFigure(Muscle muscle) {
    _toggle(muscle);
    notifyListeners();
  }

  void showAll() {
    _muscle = null;
    notifyListeners();
  }

  void chooseBlock(int? block) {
    _block = block;
    notifyListeners();
  }

  void chooseUnit(VolumeUnit unit) {
    _unit = unit;
    notifyListeners();
  }

  void turn() {
    _side = _side == FigureSide.front ? FigureSide.back : FigureSide.front;
    notifyListeners();
  }

  void _toggle(Muscle muscle) => _muscle = _muscle == muscle ? null : muscle;

  /// Shoulders, forearms and calves show on both sides.
  void _face(Muscle? muscle) {
    if (_onFront.contains(muscle)) _side = FigureSide.front;
    if (_onBack.contains(muscle)) _side = FigureSide.back;
  }
}
