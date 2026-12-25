import 'profile.dart';
import 'weight_step.dart';

/// The dumbbells of a gym in one unit: every [low] up to [turnOf], every [high]
/// above it up to [heaviest], and the odd ones in [own].
class Dumbbells {
  const Dumbbells({
    required this.low,
    required this.high,
    required this.heaviest,
    this.own = const [],
  });

  /// What most gyms have.
  factory Dumbbells.usual(WeightUnit unit) => unit == WeightUnit.kg
      ? const Dumbbells(low: 1, high: 2, heaviest: 50)
      : const Dumbbells(low: 2.5, high: 5, heaviest: 100);

  /// From the numbers that [stored] gives, or the usual ones.
  factory Dumbbells.of(List<double> stored, WeightUnit unit) {
    if (stored.length < 3 || stored.take(3).any((size) => size <= 0)) {
      return Dumbbells.usual(unit);
    }
    return Dumbbells(
      low: stored[0],
      high: stored[1],
      heaviest: stored[2],
      own: List.unmodifiable(stored.skip(3).where((size) => size > 0)),
    );
  }

  final double low;
  final double high;
  final double heaviest;

  /// Sizes that were added by hand, lightest first.
  final List<double> own;

  List<double> get stored => [low, high, heaviest, ...own];

  /// Where the larger steps begin.
  static double turnOf(WeightUnit unit) => unit == WeightUnit.kg ? 10 : 25;

  /// The steps to choose from, below and above [turnOf].
  static (List<double>, List<double>) stepsOf(WeightUnit unit) =>
      unit == WeightUnit.kg
      ? (const [1, 2], const [2, 2.5])
      : (const [2.5, 5], const [5, 10]);

  /// The bounds of [heaviest] and its step.
  static (double, double, double) boundsOf(WeightUnit unit) =>
      unit == WeightUnit.kg ? (20, 80, 10) : (50, 200, 10);

  Dumbbells copyWith({
    double? low,
    double? high,
    double? heaviest,
    List<double>? own,
  }) => Dumbbells(
    low: low ?? this.low,
    high: high ?? this.high,
    heaviest: heaviest ?? this.heaviest,
    own: own ?? this.own,
  );

  Dumbbells withOwn(double size) =>
      copyWith(own: {...own, size}.toList()..sort());

  Dumbbells withoutOwn(double size) => copyWith(
    own: [
      for (final other in own)
        if (other != size) other,
    ],
  );

  /// All sizes, lightest first.
  List<double> sizes(WeightUnit unit) {
    final turn = turnOf(unit);
    final all = {...own};
    for (var i = 1; i * low <= turn; i++) {
      all.add(i * low);
    }
    for (var i = 1; turn + i * high <= heaviest; i++) {
      all.add(turn + i * high);
    }
    return all.toList()..sort();
  }

  /// What minus, plus and the wheel stop at. Above the heaviest one it goes on
  /// in the larger steps, so that no weight is out of reach.
  StepGrid grid(WeightUnit unit) => _SizeGrid(sizes(unit), low, high);
}

/// A grid with its values in a list.
class _SizeGrid extends StepGrid {
  _SizeGrid(this.sizes, super.step, double after)
    : super(from: sizes.last, coarse: after);
  final List<double> sizes;

  @override
  double stepAt(double value) {
    for (final size in sizes) {
      if (size > value) {
        final below = sizes.lastWhere(
          (other) => other <= value,
          orElse: () => 0,
        );
        return size - below;
      }
    }
    return coarse;
  }

  @override
  double positionOf(double value) {
    if (value >= from) return sizes.length + (value - from) / coarse;
    var place = 0;
    while (sizes[place] <= value) {
      place++;
    }
    final below = place == 0 ? 0.0 : sizes[place - 1];
    return place + (value - below) / (sizes[place] - below);
  }

  @override
  double valueAt(double position) {
    final double value;
    if (position >= sizes.length) {
      value = from + (position - sizes.length) * coarse;
    } else if (position <= 0) {
      value = position * sizes.first;
    } else {
      final place = position.floor();
      final below = place == 0 ? 0.0 : sizes[place - 1];
      value = below + (position - place) * (sizes[place] - below);
    }
    return (value * 1000).round() / 1000;
  }

  @override
  bool operator ==(Object other) =>
      other is _SizeGrid && other.sizes.join(',') == sizes.join(',');

  @override
  int get hashCode => Object.hashAll(sizes);
}
