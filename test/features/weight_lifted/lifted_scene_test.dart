import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/weight_lifted/lifted_scene.dart';

import '../../helpers/lifted.dart';
import 'lifted_harness.dart';

void main() {
  test('names what is chosen', () {
    final week = liftedScene(Timeframe.days7, [
      lifted(1, {bench: 300, squat: 700}),
    ]);
    expect(
      (week.title, week.number, week.line),
      ('Last 7 days', '1,000', 'from 1 workout'),
    );
    final block = week.picked(const BlockPick('Bench press'));
    expect(
      (block.title, block.number, block.line),
      ('Bench press', '300', '30% of the weight'),
    );
    final legs = week.picked(const RowPick(MountainLayer.legs));
    expect((legs.title, legs.number), ('Legs', '700'));
    expect(week.spoken, contains('Chest, shoulders 300'));

    final long = liftedScene(Timeframe.all, liftedMonths);
    expect(long.title, 'Since July 2026');
    expect(long.line, startsWith('+'));
    final month = long.picked(const PeriodPick(1));
    expect((month.title, month.line), ('August 2026', 'from 6 workouts'));
    expect(liftedScene(Timeframe.days7, []).number, '0');
  });
}
