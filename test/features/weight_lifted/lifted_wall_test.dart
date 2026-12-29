import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/weight_lifted/lifted_wall.dart';

import '../../helpers/lifted.dart';

const _wall = Rect.fromLTWH(11, 200, 346, 352);

void main() {
  test('blocks stand in rows, the more weight the larger, none touching', () {
    final blocks = wallBlocks(
      liftedOf(Timeframe.days7, [
        lifted(1, {bench: 400, squat: 500, row: 300, curl: 5}),
        lifted(2, {lift('Fly', Muscle.chest): 100}),
      ]),
      _wall,
    );
    expect(blocks, hasLength(5));
    Rect of(String id) => blocks.singleWhere((one) => one.id == id).rect;
    expect(of('Squat').top, greaterThan(of('Row').bottom));
    expect(of('Row').top, greaterThan(of('Bench press').bottom));
    expect(of('Bench press').top, greaterThan(of('Curl').bottom));
    expect(of('Bench press').width, greaterThan(of('Fly').width * 2));
    // Little weight can still be seen and touched.
    expect(of('Curl').height, greaterThan(18));
    for (final a in blocks) {
      expect(_wall.expandToInclude(a.rect), _wall);
      for (final b in blocks) {
        if (a != b) expect(a.rect.overlaps(b.rect), isFalse);
      }
    }
  });

  test('the last few exercises of a row share a block', () {
    final blocks = wallBlocks(
      liftedOf(Timeframe.days7, [
        lifted(1, {
          for (var i = 0; i < 9; i++) lift('Lift $i', Muscle.chest): 10.0 + i,
        }),
      ]),
      _wall,
    );
    final chest = blocks.where((one) => one.layer == MountainLayer.chest);
    expect(chest, hasLength(5));
    expect(chest.last.exercises, hasLength(5));
    expect(chest.last.kg, 10 + 11 + 12 + 13 + 14);
    // The other layers are there without height, so that they can grow.
    expect(blocks.where((one) => one.rect.height == 0), hasLength(3));
  });
}
