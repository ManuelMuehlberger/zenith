import 'dart:math';

/// Where the card stands at the first exercise, which no row is above.
const firstTop = 12.0;

/// Between the top of the window and the row above the card.
const _above = 8.0;

/// The margin of a row inside its slot, above and below.
const rowInset = 4.0;

/// How much smaller the card is half way between two exercises, per exercise.
const _shrink = 0.09;

/// The parts of the window that do not depend on the position.
class WindowShape {
  const WindowShape({
    required this.cards,
    required this.rowSlot,
    required this.addSlot,
    this.coverSpace = 0,
    this.lift = 0,
    this.taller = const [],
    this.raised = const [],
  });

  /// The height of the card for each exercise, and for "All sets done" after
  /// the last one.
  final List<double> cards;

  /// The height of an exercise row with its margins.
  final double rowSlot;

  /// How much taller each exercise row is than [rowSlot] while it is away from
  /// the card. In the card it is not.
  final List<double> taller;

  /// How far each card stands higher than the others, over the row above it,
  /// so that its open set fits.
  final List<double> raised;

  /// The height of "Add exercise".
  final double addSlot;

  /// The room of the large cover above the first card.
  final double coverSpace;

  /// How far the card and the rows stand higher, to leave room below the card.
  final double lift;

  int get exercises => cards.length - 1;

  /// The slot of row [i], [away] exercises from the card.
  double _slot(int i, double away) => i >= exercises
      ? addSlot
      : rowSlot + (i < taller.length ? taller[i] * min(1, away) : 0);

  double _top(int i) =>
      (i == 0 ? firstTop : restTop(_slot(i - 1, 1))) -
      (i < raised.length ? raised[i] : 0);
}

/// The top of the card while a row is above it.
double restTop(double rowSlot) => _above + rowSlot;

/// Everything that moves, for one position. See `renderVals` in `workout.html`.
class WindowPlaces {
  /// [heightShift] and [topShift] are what is left of an animated change.
  factory WindowPlaces.at(
    WindowShape shape,
    double position, {
    double heightShift = 0,
    double topShift = 0,
  }) {
    final end = shape.exercises;
    final index = (position - 1).clamp(0.0, end.toDouble());
    final cover = position.clamp(0.0, 1.0);
    final k = min((index + 1e-6).floor(), end);
    final next = min(k + 1, end);
    final part = (index - k).clamp(0.0, 1.0);
    double between(double a, double b) => a + (b - a) * part;

    final slots = [
      for (var i = 0; i <= end; i++) shape._slot(i, (i - index).abs()),
    ];
    final above = <double>[0];
    for (final slot in slots) {
      above.add(above.last + slot);
    }
    final passed = above[k] + part * slots[k];
    final slot = between(slots[k], slots[next]);
    final height = between(shape.cards[k], shape.cards[next]) + heightShift;
    final top =
        between(shape._top(k), shape._top(next)) +
        topShift -
        shape.lift +
        (k == 0 ? shape.coverSpace * (1 - cover) : 0);
    return WindowPlaces._(
      index: index,
      cover: cover,
      cardTop: top,
      cardHeight: height,
      scale: 1 - _shrink * min(0.5, (position - position.round()).abs()),
      rows: [
        for (var i = 0; i <= end; i++)
          i <= k
              ? top + above[i] - passed
              : top + height + above[i] - passed - slot,
      ],
      slots: slots,
    );
  }

  const WindowPlaces._({
    required this.index,
    required this.cover,
    required this.cardTop,
    required this.cardHeight,
    required this.scale,
    required this.rows,
    required this.slots,
  });

  /// The exercise in the window, between two while one rolls in.
  final double index;

  /// 0 with the large cover, 1 with it in the header.
  final double cover;
  final double cardTop;
  final double cardHeight;
  final double scale;

  /// The top of the slot of each exercise row, and of "Add exercise" last.
  final List<double> rows;

  /// The height of each of these slots.
  final List<double> slots;

  /// How far the content for exercise [i] is moved inside the card.
  double faceShift(int i) => (i - index) * cardHeight;

  /// True when the content for exercise [i] can be seen in the card.
  bool showsFace(int i) => (i - index).abs() < 1;
}
