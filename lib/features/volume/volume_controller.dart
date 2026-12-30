import 'package:flutter/foundation.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';

const _onFront = {Muscle.chest, Muscle.core, Muscle.biceps, Muscle.quads};
const _onBack = {Muscle.back, Muscle.triceps, Muscle.hamstrings, Muscle.glutes};

/// The parts that are seen from behind, the others from the front.
const _partsOnBack = {
  MusclePart.lats,
  MusclePart.middleBack,
  MusclePart.lowerBack,
  MusclePart.traps,
  MusclePart.rearShoulders,
};

/// What the volume page is showing: the unit, the filter, the chosen week and
/// the side of the figure.
class VolumeController extends ChangeNotifier {
  VolumeController({Muscle? muscle}) : _muscle = muscle {
    _face(muscle);
  }

  Muscle? _muscle;
  MusclePart? _part;
  int? _block;
  var _unit = VolumeUnit.reps;
  var _side = FigureSide.front;

  Muscle? get muscle => _muscle;

  /// The chosen part of [muscle], null for the whole of it.
  MusclePart? get part => _part;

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

  /// A second tap goes back to the whole muscle. From a row the figure turns
  /// to the side where the part is seen.
  void choosePart(MusclePart part) {
    _togglePart(part);
    _side = _partsOnBack.contains(part) ? FigureSide.back : FigureSide.front;
    notifyListeners();
  }

  /// A part tapped on the figure is in sight already.
  void choosePartOnFigure(MusclePart part) {
    _togglePart(part);
    notifyListeners();
  }

  void showAll() {
    _muscle = null;
    _part = null;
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

  void _toggle(Muscle muscle) {
    _muscle = _muscle == muscle ? null : muscle;
    _part = null;
  }

  void _togglePart(MusclePart part) {
    _muscle = part.muscle;
    _part = _part == part ? null : part;
  }

  /// Shoulders, forearms and calves show on both sides.
  void _face(Muscle? muscle) {
    if (_onFront.contains(muscle)) _side = FigureSide.front;
    if (_onBack.contains(muscle)) _side = FigureSide.back;
  }
}
