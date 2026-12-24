/// An exercise that is being moved. All exercises are then a list of rows
/// under the finger. See `lift` and `haul` in `workout.html`.
class MoveOrder {
  MoveOrder({
    required this.from,
    required double rowTop,
    required this.rowSlot,
    required this.count,
    required this.lowest,
  }) : to = from,
       top = rowTop,
       _listTop = rowTop - from * rowSlot;

  /// The place it was picked up at.
  int from;
  final double rowSlot;
  final int count;

  /// Finished exercises stay above.
  final int lowest;

  /// Where it goes when let go.
  int to;

  /// The top of the moved row.
  double top;

  /// The top of the first row. The list scrolls by moving it.
  double _listTop;

  /// False once it was let go.
  var held = true;

  /// The finger moved the row by [delta]. True when it changes places.
  bool drag(double delta) {
    top += delta;
    return _place();
  }

  /// Scrolls the list at the edges of a window [height] high. [way] is the last
  /// direction of the finger. True when the row changes places.
  bool scroll(double height, double way) {
    const step = 5.0;
    final bottom = _listTop + count * rowSlot;
    if (top > height - 124 && way > 0 && bottom > height - 64) {
      _listTop -= step;
    } else if (top < 30 && way < 0 && _listTop < 12) {
      _listTop += step;
    } else {
      return false;
    }
    return _place();
  }

  /// Moves it to place [index], as far as it may go.
  bool moveTo(int index) {
    final next = index.clamp(lowest, count - 1);
    if (next == to) return false;
    to = next;
    return true;
  }

  bool _place() => moveTo(((top - _listTop) / rowSlot).round());

  void letGo() {
    held = false;
    top = _listTop + to * rowSlot;
  }

  /// The store has moved it: the rows are now in its order, with the moved one
  /// at [place].
  void stored(int place) {
    from = to = place;
    top = _listTop + place * rowSlot;
  }

  /// The top of the slot of row [i], or of "Add exercise" at [count].
  double topOf(int i) {
    if (i == count) return _listTop + count * rowSlot;
    if (i == from) return top;
    var slot = i;
    if (i < from && i >= to) slot = i + 1;
    if (i > from && i <= to) slot = i - 1;
    return _listTop + slot * rowSlot;
  }
}
