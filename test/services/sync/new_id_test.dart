import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/new_id.dart';

void main() {
  test('ids are 16 letters and digits, and never the same', () {
    final ids = [for (var i = 0; i < 1000; i++) newSyncId()];
    expect(ids.toSet(), hasLength(1000));
    expect(ids, everyElement(matches(RegExp(r'^[0-9a-z]{16}$'))));
  });
}
