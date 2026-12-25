import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_phone_store.dart';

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
}
