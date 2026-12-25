import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/data/health_memory.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('is the same after a restart, and gone when erased', () async {
    expect(await HealthMemory.read(), isNull);
    await HealthMemory(
      since: DateTime(2026, 12, 22),
      older: {'a'},
      written: {'b': 7},
      token: 'next',
    ).save();

    final read = (await HealthMemory.read())!;

    expect(read.since, DateTime(2026, 12, 22));
    expect(read.older, {'a'});
    expect(read.written, {'b': 7});
    expect(read.token, 'next');
    await HealthMemory.erase();
    expect(await HealthMemory.read(), isNull);
  });

  test('is off when it cannot be read', () async {
    SharedPreferences.setMockInitialValues({HealthMemory.key: '{"since": '});

    expect(await HealthMemory.read(), isNull);
  });
}
