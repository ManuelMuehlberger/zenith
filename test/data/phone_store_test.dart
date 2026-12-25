import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/data/phone_store.dart';
import 'package:zenith/domain/insights.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a backup is still known at the next start', () async {
    final at = DateTime(2026, 12, 3, 19, 4);
    final store = StoredPhoneStore(now: () => at);
    await store.load();
    expect(store.lastBackup, isNull);

    await store.noteBackup();
    expect(store.lastBackup, at);

    final next = StoredPhoneStore();
    await next.load();
    expect(next.lastBackup, at);
  });

  test('the chosen timeframe is still there at the next start', () async {
    final store = StoredPhoneStore();
    await store.load();
    expect(store.timeframe, isNull);

    await store.chooseTimeframe(Timeframe.months6);

    final next = StoredPhoneStore();
    await next.load();
    expect(next.timeframe, Timeframe.months6);
  });

  test('an unknown timeframe counts as none', () async {
    SharedPreferences.setMockInitialValues({
      StoredPhoneStore.timeframeKey: 'weeks99',
    });
    final store = StoredPhoneStore();
    await store.load();

    expect(store.timeframe, isNull);
  });

  test('clearing forgets both', () async {
    final store = StoredPhoneStore();
    await store.noteBackup();
    await store.chooseTimeframe(Timeframe.all);

    await StoredPhoneStore.erase();
    await store.load();

    expect(store.lastBackup, isNull);
    expect(store.timeframe, isNull);
  });
}
