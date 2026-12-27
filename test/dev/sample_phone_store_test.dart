import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_phone_store.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/domain/insights.dart';

void main() {
  test('notes the day of a backup and says so', () async {
    var now = DateTime(2026, 12, 22);
    final store = SamplePhoneStore(() => now);
    var told = 0;
    store.addListener(() => told++);

    expect(store.lastBackup, isNull);
    await store.noteBackup();

    expect(store.lastBackup, now);
    expect(told, 1);
  });

  test('keeps the chosen timeframe', () async {
    final store = SamplePhoneStore(DateTime.now);
    expect(store.timeframe, isNull);

    await store.chooseTimeframe(Timeframe.all);

    expect(store.timeframe, Timeframe.all);
  });

  test('keeps the chosen appearance and says so', () async {
    final store = SamplePhoneStore(DateTime.now);
    var told = 0;
    store.addListener(() => told++);
    expect(store.appearance, Appearance.automatic);

    await store.chooseAppearance(Appearance.dark);

    expect(store.appearance, Appearance.dark);
    expect(told, 1);
  });

  test('vibrates on touch until switched off, and says so', () async {
    final store = SamplePhoneStore(DateTime.now);
    var told = 0;
    store.addListener(() => told++);
    expect(store.vibratesOnTouch, isTrue);

    await store.chooseVibration(false);

    expect(store.vibratesOnTouch, isFalse);
    expect(told, 1);
  });
}
