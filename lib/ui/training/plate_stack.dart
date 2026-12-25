import 'dart:math';

/// One plate on its way to its place, or away from it.
// policy: allow-public-api shared by the drawings of plates
class StackedPlate {
  StackedPlate(this.weight, this.wide);
  final double weight;

  /// How much room it takes on the bar.
  final double wide;

  /// From 0, not there yet, to 1.
  double grown = 0;
  bool leaves = false;

  /// Where its middle is, counted from the inside.
  double middle = 0;

  /// [grown] with a soft start and end.
  double get size => grown * grown * (3 - 2 * grown);
}

/// The plates of one side. They sort themselves, the heaviest inside: a new one
/// opens its own gap between the others, and a gap closes when one leaves.
// policy: allow-public-api shared by the drawings of plates
class PlateStack {
  PlateStack({required this.wide, required this.room});

  /// The width of a plate of this weight.
  final double Function(double weight) wide;

  /// The length for plates. More of them get thinner to fit.
  final double room;

  final _all = <StackedPlate>[];

  /// From the inside out, with those that are leaving.
  Iterable<StackedPlate> get all => _all;

  /// How thick the plates are drawn, below 1 when there are many.
  double get thick => _thick;
  var _thick = 1.0;

  /// Where the outermost plate ends.
  double get end => _end;
  var _end = 0.0;

  /// How far the clip is on: it comes with the first plate and leaves with the
  /// last one.
  double get clipped =>
      _all.fold(0, (most, plate) => max(most, min(1, plate.size)));

  static const _gap = .015;

  /// Shows [load], at once when [still].
  void show(List<double> load, {bool still = false}) {
    for (final weight in {...load, for (final plate in _all) plate.weight}) {
      final there = [
        for (final plate in _all)
          if (plate.weight == weight && !plate.leaves) plate,
      ];
      final more = load.where((other) => other == weight).length - there.length;
      for (final plate in there.reversed.take(max(0, -more))) {
        plate.leaves = true;
      }
      for (var i = 0; i < more; i++) {
        final lighter = _all.indexWhere((plate) => plate.weight < weight);
        _all.insert(
          lighter < 0 ? _all.length : lighter,
          StackedPlate(weight, wide(weight)),
        );
      }
    }
    if (still) {
      _all.removeWhere((plate) => plate.leaves);
      for (final plate in _all) {
        plate.grown = 1;
      }
    }
    _place();
  }

  /// Goes [share] of the way that is left. False once everything is in place.
  bool step(double share) {
    var moves = false;
    for (final plate in _all) {
      final left = (plate.leaves ? 0 : 1) - plate.grown;
      if (left.abs() < .004) {
        plate.grown += left;
      } else {
        plate.grown += left * share;
        moves = true;
      }
    }
    _all.removeWhere((plate) => plate.leaves && plate.grown < .02);
    _place();
    return moves;
  }

  void _place() {
    var sum = 0.0;
    for (final plate in _all) {
      sum += (plate.wide + _gap) * plate.size;
    }
    _thick = sum > room ? room / sum : 1;
    _end = 0;
    for (final plate in _all) {
      final width = (plate.wide + _gap) * plate.size * _thick;
      plate.middle = _end + width / 2;
      _end += width;
    }
  }

  /// The place of [plate] in the load, or null when it is leaving.
  int? placeOf(StackedPlate plate) {
    if (plate.leaves) return null;
    return _all.where((other) => !other.leaves).toList().indexOf(plate);
  }
}
