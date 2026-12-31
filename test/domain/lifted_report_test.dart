import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/lifted_report.dart';
import 'package:zenith/domain/muscle.dart';

import '../helpers/lifted.dart';

void main() {
  test('adds up the exercises of the timeframe, the most weight first', () {
    final report = liftedOf(Timeframe.days7, [
      lifted(0, {bench: 100, squat: 150}),
      lifted(6, {bench: 80}),
      lifted(7, {row: 500}),
    ]);
    expect(
      [for (final one in report.exercises) (one.exercise.name, one.kg)],
      [('Bench press', 180), ('Squat', 150)],
    );
    expect(report.kg, 330);
    expect(report.layerKg(MountainLayer.legs), 150);
    expect(report.layerKg(MountainLayer.back), 0);
    expect(report.workouts, hasLength(2));
    expect(report.parts(), [80, 250]);
    expect(report.parts((one) => one.id == 'Squat'), [150]);
    expect(report.long, isFalse);
    expect(report.trend, isEmpty);
    expect(report.periods, isEmpty);
  });

  test('an exercise without a muscle belongs to arms and core', () {
    expect(layerOf(lift('Own', null)), MountainLayer.arms);
    expect(layerOf(curl), MountainLayer.arms);
    expect(layerOf(squat), MountainLayer.legs);
  });

  test('help on an assisted machine is not lifted', () {
    const help = ExerciseInfo(
      id: 'assisted-pull-up',
      name: 'Assisted pull-up',
      kind: ExerciseKind.strength,
      main: Muscle.back,
      helpers: [],
      equipment: Equipment.machine,
    );
    final report = liftedOf(Timeframe.days7, [
      lifted(0, {bench: 100, help: 40}),
      lifted(1, {help: 40}),
    ]);
    expect(report.kg, 100);
    expect([for (final one in report.exercises) one.exercise], [bench]);
    expect(report.layerKg(MountainLayer.back), 0);
    expect(report.parts(), [100]);
    expect(report.workouts, hasLength(1));
  });

  test('is empty without weight', () {
    for (final frame in Timeframe.values) {
      final report = liftedOf(frame, []);
      expect((report.kg, report.change), (0, null));
      expect(report.exercises, isEmpty);
      expect(report.trend, isEmpty);
      expect(report.parts(), isEmpty);
    }
  });

  test('counts each month of the longer timeframes', () {
    final report = liftedOf(Timeframe.all, [
      lifted(0, {bench: 100}),
      lifted(21, {bench: 90}),
      lifted(22, {bench: 80, row: 10}),
      lifted(60, {bench: 70}),
    ]);
    expect(report.from, DateTime(2026, 10, 23));
    expect(
      [for (final one in report.periods) (one.period.from.month, one.kg)],
      [(10, 70), (11, 90), (12, 190)],
    );
    expect(report.periods.last.days, hasLength(2));
  });

  test('the trend keeps the weight and bridges a week without a workout', () {
    final report = liftedOf(Timeframe.months6, [
      for (var ago = 0; ago < 182; ago += 3)
        if (ago < 80 || ago > 88) lifted(ago, {bench: 300}),
    ]);
    final chest = report.trend[MountainLayer.chest.index];
    expect(chest, hasLength(trendSteps));
    // 300 kg every 3 days are 700 kg a week.
    expect(chest.first, closeTo(700, 80));
    expect(chest[trendSteps ~/ 4], closeTo(700, 30));
    expect(chest.reduce((a, b) => a < b ? a : b), greaterThan(450));
    expect(
      report.trend[MountainLayer.legs.index].every((kg) => kg == 0),
      isTrue,
    );
  });

  test('compares the last 4 weeks with the first 4', () {
    int? change(int days, double before, double now) =>
        liftedOf(Timeframe.months6, [
          lifted(days, {bench: before}),
          lifted(1, {bench: now}),
        ]).change;
    expect(change(120, 100, 150), 50);
    expect(change(120, 200, 150), -25);
    expect(change(83, 100, 150), 50);
    expect(change(82, 100, 150), isNull);
    // Nothing in the last weeks says nothing about the trend.
    expect(
      liftedOf(Timeframe.months6, [
        lifted(120, {bench: 100}),
        lifted(50, {bench: 100}),
      ]).change,
      isNull,
    );
  });
}
