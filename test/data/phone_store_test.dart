import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/data/phone_store.dart';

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

  test('clearing forgets it', () async {
    final store = StoredPhoneStore();
    await store.noteBackup();

    await StoredPhoneStore.erase();
    await store.load();

    expect(store.lastBackup, isNull);
  });
}
