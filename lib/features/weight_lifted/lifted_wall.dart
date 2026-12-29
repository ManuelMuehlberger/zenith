import 'dart:math';
import 'dart:ui';

import '../../domain/insights.dart';
import '../../domain/lifted_report.dart';

/// The room between two blocks, their sides stand in it.
const wallGap = 13.0;

/// More would only be crumbs.
const _mostInRow = 5;

/// The least share of a row a block is drawn with.
const _leastShare = 0.09;

/// The least share of the wall a row is drawn with.
const _leastRow = 0.1;

/// One exercise in the wall, or the last few of a row together.
class WallBlock {
  const WallBlock({
    required this.id,
    required this.layer,
    required this.rect,
    required this.inRow,
    this.exercises = const [],
  });

  final String id;
  final MountainLayer layer;

  /// Its face. Without height where nothing was lifted for the layer.
  final Rect rect;

  /// Its place in the row from 0 to 1, without gaps. The row bends into a layer
  /// of the hill with every block at the same place.
  final Rect inRow;
  final List<LiftedExercise> exercises;

  double get kg => exercises.fold(0, (sum, one) => sum + one.kg);
}

/// A row for each layer, legs at the bottom as in the mountain, and in it a
/// block for each exercise, the more weight the larger. [wall] holds the gap
/// after the last block too.
List<WallBlock> wallBlocks(LiftedReport report, Rect wall) {
  final kg = [for (final layer in MountainLayer.values) report.layerKg(layer)];
  final heights = _atLeast(kg, _leastRow);
  final blocks = <WallBlock>[];
  var bottom = wall.bottom;
  for (final layer in MountainLayer.values) {
    final height = heights[layer.index] * wall.height;
    final row = Rect.fromLTRB(wall.left, bottom - height, wall.right, bottom);
    bottom -= height;
    blocks.addAll(height == 0 ? [_none(layer, row)] : _row(report, layer, row));
  }
  return blocks;
}

WallBlock _none(MountainLayer layer, Rect row) => WallBlock(
  id: 'none-${layer.name}',
  layer: layer,
  rect: Rect.fromLTRB(row.left, row.top, row.right - wallGap, row.top),
  inRow: const Rect.fromLTRB(0, 0, 1, 1),
);

/// The shares of [amounts], none that is there below [least].
List<double> _atLeast(List<double> amounts, double least) {
  final sum = amounts.fold(0.0, (a, b) => a + b);
  if (sum == 0) return List.filled(amounts.length, 0);
  final shares = [
    for (final amount in amounts) amount == 0 ? 0.0 : max(least, amount / sum),
  ];
  final all = shares.fold(0.0, (a, b) => a + b);
  return [for (final share in shares) share / all];
}

List<WallBlock> _row(LiftedReport report, MountainLayer layer, Rect row) {
  final own = [
    for (final one in report.exercises)
      if (one.layer == layer) [one],
  ];
  if (own.length > _mostInRow) {
    final rest = own.sublist(_mostInRow - 1).expand((one) => one).toList();
    own
      ..removeRange(_mostInRow - 1, own.length)
      ..add(rest);
  }
  final shares = _atLeast([
    for (final some in own) some.fold(0, (sum, one) => sum + one.kg),
  ], _leastShare);
  final places = <Rect>[];
  _split(shares, row, places);
  return [
    for (final (i, place) in places.indexed)
      WallBlock(
        id: own[i].length == 1
            ? own[i].first.exercise.id
            : 'rest-${layer.name}',
        layer: layer,
        exercises: own[i],
        rect: Rect.fromLTRB(
          place.left,
          place.top,
          max(place.left, place.right - wallGap),
          max(place.top, place.bottom - wallGap),
        ),
        inRow: Rect.fromLTRB(
          (place.left - row.left) / row.width,
          (place.top - row.top) / row.height,
          (place.right - row.left) / row.width,
          (place.bottom - row.top) / row.height,
        ),
      ),
  ];
}

/// Cuts [room] in two again and again, across its longer side.
void _split(List<double> shares, Rect room, List<Rect> out) {
  if (shares.length == 1) {
    out.add(room);
    return;
  }
  final all = shares.fold(0.0, (a, b) => a + b);
  var count = 1;
  var first = shares.first;
  while (count < shares.length - 1 && first + shares[count] / 2 < all / 2) {
    first += shares[count++];
  }
  final part = first / all;
  final (a, b) = room.width > room.height * 1.7
      ? (
          Rect.fromLTWH(room.left, room.top, room.width * part, room.height),
          Rect.fromLTRB(
            room.left + room.width * part,
            room.top,
            room.right,
            room.bottom,
          ),
        )
      : (
          Rect.fromLTWH(room.left, room.top, room.width, room.height * part),
          Rect.fromLTRB(
            room.left,
            room.top + room.height * part,
            room.right,
            room.bottom,
          ),
        );
  _split(shares.sublist(0, count), a, out);
  _split(shares.sublist(count), b, out);
}
