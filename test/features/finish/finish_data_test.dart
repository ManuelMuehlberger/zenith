import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/finish/finish_data.dart';

import 'finish_harness.dart';

void main() {
  test('reads the running workout once', () {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: TestClock().call,
    );

    final data = FinishData.read(stores)!;

    expect(data.date, 'Tuesday 22 December');
    expect(data.since, 'Change since 16 Dec');
    expect((data.isFirst, data.weeklyGoal), (false, 3));
    expect((data.todayKg, data.startKg), (null, 78.4));
    expect(data.liftedAfter(0), '0');
    expect(data.liftedAfter(1), '500');
    expect(data.liftedAfter(data.workout.setCount), '2,258');
  });

  test('is nothing without a running workout', () {
    expect(FinishData.read(SampleStores()), isNull);
  });

  test('starts the body weight at 70 kg without any entry', () async {
    final stores = SampleStores(variant: SampleVariant.empty);
    await stores.session.startEmpty();

    final data = FinishData.read(stores)!;

    expect((data.isFirst, data.startKg), (true, 70));
    expect(data.since, isNull);
  });
}
