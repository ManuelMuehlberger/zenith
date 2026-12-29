import 'dart:math';
import 'dart:typed_data';

// The ripples of the card "Weight lifted" and how they give way to the
// letters. Plain numbers only, worked out once for each new picture.

/// A rectangle of ink: of a letter, or of one step of its side.
typedef LetterInk = ({double left, double top, double right, double bottom});

/// A ripple: rings around [x], [y] up to [radius].
typedef Drop = ({double x, double y, double radius});

/// The distance from one ring to the next, and the width of its line.
const ringPitch = 11.0;

/// The side of a cell of the field.
const _cell = 3.0;

/// The field reaches this far beyond the card.
const _margin = 45.0;

/// The softness of the letters that the ripples feel.
const _sigma = 13.0;

/// How far the ripples give way.
const _push = 62.0;

/// Where the rings are moved to: a soft picture of the letters, whose slope
/// pushes the water away.
// policy: allow-public-api the ripples of "Weight lifted" and their tests.
class LetterField {
  LetterField(List<LetterInk> ink, this.width, this.height)
    : _columns = ((width + _margin * 2) / _cell).ceil() + 1,
      _rows = ((height + _margin * 2) / _cell).ceil() + 1 {
    _soft = Float32List(_columns * _rows);
    ink.forEach(_fill);
    // Three boxes are close to a Gauss.
    final reach = (_sigma / _cell).round();
    for (var i = 0; i < 3; i++) {
      _blur(reach, _columns, _rows, 1, _columns);
      _blur(reach, _rows, _columns, _columns, 1);
    }
  }

  final double width;
  final double height;
  final int _columns;
  final int _rows;
  late Float32List _soft;

  void _fill(LetterInk ink) {
    int cell(double at, int count) =>
        ((at + _margin) / _cell).round().clamp(0, count - 1);
    for (var row = cell(ink.top, _rows); row < cell(ink.bottom, _rows); row++) {
      _soft.fillRange(
        row * _columns + cell(ink.left, _columns),
        row * _columns + cell(ink.right, _columns),
        1,
      );
    }
  }

  /// A running mean along [length] cells, [step] apart, for each of [lines]
  /// lines that start [stride] apart.
  void _blur(int reach, int length, int lines, int step, int stride) {
    final out = Float32List(_soft.length);
    final size = reach * 2 + 1;
    for (var line = 0; line < lines; line++) {
      final start = line * stride;
      var sum = 0.0;
      for (var i = 0; i < reach && i < length; i++) {
        sum += _soft[start + i * step];
      }
      for (var i = 0; i < length; i++) {
        if (i + reach < length) sum += _soft[start + (i + reach) * step];
        if (i > reach) sum -= _soft[start + (i - reach - 1) * step];
        out[start + i * step] = sum / size;
      }
    }
    _soft = out;
  }

  /// How much of the soft letters is at [x], [y], from 0 to 1.
  double at(double x, double y) {
    final u = (x + _margin) / _cell;
    final v = (y + _margin) / _cell;
    if (u < 0 || v < 0 || u >= _columns - 1 || v >= _rows - 1) return 0;
    final column = u.toInt();
    final row = v.toInt();
    final i = row * _columns + column;
    final fx = u - column;
    final top = _soft[i] + (_soft[i + 1] - _soft[i]) * fx;
    final bottom =
        _soft[i + _columns] +
        (_soft[i + _columns + 1] - _soft[i + _columns]) * fx;
    return top + (bottom - top) * (v - row);
  }

  /// The point of the card that shows what still water has at [x], [y].
  (double, double) moved(double x, double y) {
    var px = x;
    var py = y;
    // The place is not known before it is moved, so it is closed in on.
    for (var i = 0; i < 3; i++) {
      final gx = at(px + 3, py) - at(px - 3, py);
      final gy = at(px, py + 3) - at(px, py - 3);
      px = x - gx * _push;
      py = y - gy * _push;
    }
    return (px, py);
  }
}

/// The closed line of one ring, as x and y in turn, moved by [field]. Null for
/// a ring that does not reach the card.
// policy: allow-public-api the ripples of "Weight lifted" and their tests.
Float32List? ringLoop(LetterField field, Drop drop, double radius) {
  final width = field.width;
  final height = field.height;
  double gap(double at, double end) => max(0, max(-at, at - end));
  double far(double at, double end) => max(at.abs(), (end - at).abs());
  final nearest = _length(gap(drop.x, width), gap(drop.y, height));
  if (radius < nearest - _margin) return null;
  // A ring around the whole card only counts for what it encloses.
  final around = radius > _length(far(drop.x, width), far(drop.y, height)) + 30;
  final points = around
      ? 32
      : (radius * 2 * pi / 5).ceil().clamp(16, 320).toInt();
  final loop = Float32List(points * 2);
  for (var i = 0; i < points; i++) {
    final angle = i * 2 * pi / points;
    final x = drop.x + radius * cos(angle);
    final y = drop.y + radius * sin(angle);
    final (px, py) = around ? (x, y) : field.moved(x, y);
    loop[i * 2] = px;
    loop[i * 2 + 1] = py;
  }
  return loop;
}

double _length(double x, double y) => sqrt(x * x + y * y);

/// The radii of a drop from the outside in. Filled where an odd number of them
/// is around, they make bands as wide as half the pitch.
// policy: allow-public-api the ripples of "Weight lifted" and their tests.
List<double> ringRadii(double radius) => [
  for (var r = radius; r > 3; r -= ringPitch) ...[
    r,
    if (r > ringPitch / 2) r - ringPitch / 2,
  ],
];

/// One drop for each of [parts], the more weight the larger, the newest last.
// policy: allow-public-api the ripples of "Weight lifted" and their tests.
List<Drop> liftedDrops(
  List<double> parts, {
  required double width,
  required double height,
  double top = 0,
}) {
  const reach = [230.0, 170.0, 140.0, 118.0, 100.0];
  final count = parts.length;
  if (count == 0) return const [];
  final most = parts.reduce(max);
  return [
    for (final (i, kg) in parts.indexed)
      (
        x: count == 1 ? width * 0.68 : 40 + (width - 80) * i / (count - 1),
        y:
            top +
            height *
                (count == 1
                    ? 0.62
                    : i.isOdd
                    ? 0.7
                    : 0.32),
        radius:
            reach[min(count, reach.length) - 1] *
            pow(kg / most, 1 / 3).toDouble(),
      ),
  ];
}
