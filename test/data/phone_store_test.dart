import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/data/phone_store.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/services/start_screen_service.dart';

class _StartScreen extends StartScreenService {
  final shown = <Appearance>[];

  @override
  Future<void> show(Appearance appearance) async => shown.add(appearance);
}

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

  test('the chosen appearance is known at the next start', () async {
    final store = StoredPhoneStore();
    await store.load();
    expect(store.appearance, Appearance.automatic);
    var told = 0;
    store.addListener(() => told++);

    await store.chooseAppearance(Appearance.dark);
    expect(store.appearance, Appearance.dark);
    expect(told, 1);

    expect(await StoredPhoneStore.readAppearance(), Appearance.dark);
    final next = StoredPhoneStore();
    await next.load();
    expect(next.appearance, Appearance.dark);
  });

  test('the start screen gets the appearance, also at each start', () async {
    final start = _StartScreen();
    final store = StoredPhoneStore(startScreen: start);
    await store.load();
    await store.chooseAppearance(Appearance.dark);
    await StoredPhoneStore(startScreen: start).load();

    expect(start.shown, [
      Appearance.automatic,
      Appearance.dark,
      Appearance.dark,
    ]);
  });

  test('an appearance that cannot be read follows the phone', () async {
    for (final stored in ['sepia', 7]) {
      SharedPreferences.setMockInitialValues({
        StoredPhoneStore.appearanceKey: stored,
      });
      expect(await StoredPhoneStore.readAppearance(), Appearance.automatic);
    }
  });

  test('clearing forgets everything', () async {
    final store = StoredPhoneStore();
    await store.noteBackup();
    await store.chooseTimeframe(Timeframe.all);
    await store.chooseAppearance(Appearance.light);

    await StoredPhoneStore.erase();
    await store.load();

    expect(store.lastBackup, isNull);
    expect(store.timeframe, isNull);
    expect(store.appearance, Appearance.automatic);
  });

  test('the vibration switch is kept, and forgotten on erase', () async {
    final store = StoredPhoneStore();
    await store.load();
    expect(store.vibratesOnTouch, isTrue);

    await store.chooseVibration(false);
    final next = StoredPhoneStore();
    await next.load();
    expect(next.vibratesOnTouch, isFalse);

    await StoredPhoneStore.erase();
    await next.load();
    expect(next.vibratesOnTouch, isTrue);
  });
}
