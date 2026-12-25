import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/history/history_data.dart';

import 'history_harness.dart';

void main() {
  test('has the months newest first, from this one to the first', () {
    final data = HistoryData.read(sampleStores());

    expect(data.months.first.month, DateTime(2026, 12));
    expect(data.months.first.workouts, hasLength(9));
    expect(data.months.last.workouts, isNotEmpty);
    expect(data.report, isNotNull);
  });

  test('keeps months without a workout, also across the new year', () {
    final stores = sampleStores(SampleVariant.empty, DateTime(2027, 2, 3));
    add(stores, id: 'old', at: DateTime(2026, 11, 30, 23, 50));

    final data = HistoryData.read(stores);

    expect(
      [for (final month in data.months) month.month],
      [
        DateTime(2027, 2),
        DateTime(2027),
        DateTime(2026, 12),
        DateTime(2026, 11),
      ],
    );
    expect(data.months[1].workouts, isEmpty);
    expect(data.months.last.workouts.single.id, 'old');
  });

  test('shows the running month and no report without workouts', () {
    final data = HistoryData.read(sampleStores(SampleVariant.empty));

    expect(data.months.single.workouts, isEmpty);
    expect(data.report, isNull);
  });

  test('knows the workouts to choose from and their months', () {
    final stores = sampleStores();
    final data = HistoryData.read(stores);
    final history = stores.history.workouts;

    expect(data.groups.length, greaterThan(1));
    expect(
      data.groups.fold(0, (sum, group) => sum + group.times),
      history.length,
    );
    expect(data.groupOf(null), isNull);
    expect(data.groupOf('gone'), isNull);

    final run = add(stores, id: 'run', at: DateTime(2026, 11, 3));
    final with1 = HistoryData.read(stores);
    final group = with1.groupOf(run.id)!;
    expect(group.times, 1);
    final months = with1.monthsOf(group);
    expect(months.single.month, DateTime(2026, 11));
    expect(months.single.workouts.single.id, 'run');
  });
}
